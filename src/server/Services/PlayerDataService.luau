--!strict
-- Loads, autosaves and releases each player's data with a DataStore session lock so two servers can
-- never write the same player at once. Failed or partial loads never save, so valid data is never
-- overwritten. Other services read and mutate data via Get() and are notified through hooks.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Game"))
local dataFolder = script.Parent.Parent:WaitForChild("Data")
local SessionLock = require(dataFolder:WaitForChild("SessionLock"))
local StoreAdapter = require(dataFolder:WaitForChild("StoreAdapter"))
local Template = require(dataFolder:WaitForChild("Template"))

local DataConfig = GameConfig.Data

type Profile = {
	Player: Player,
	Key: string,
	Data: any,
	Active: boolean, -- false once released or the lock was lost; inactive profiles never save
	Saving: boolean,
}

local PlayerDataService = {}

local store: StoreAdapter.Store
local session: SessionLock.Session
local profiles: { [Player]: Profile } = {}
local releasing: { [number]: boolean } = {} -- userIds whose release save is still in flight
local loadedHooks: { (Player, any) -> () } = {}
local beforeSaveHooks: { (Player, any) -> () } = {}
local releaseHooks: { (Player) -> () } = {}

local function keyFor(userId: number): string
	return `{DataConfig.KeyPrefix}{userId}`
end

-- Runs one UpdateAsync with retries and exponential backoff. Returns false if every attempt errored.
local function update(key: string, transform: StoreAdapter.Transform): boolean
	for attempt = 1, DataConfig.RequestRetries do
		local ok, err = pcall(function()
			store:Update(key, transform)
		end)
		if ok then
			return true
		end
		warn(`[Data] UpdateAsync {key} attempt {attempt} failed: {err}`)
		if attempt < DataConfig.RequestRetries then
			task.wait(2 ^ attempt)
		end
	end
	return false
end

local function kick(player: Player, message: string)
	if player.Parent then
		player:Kick(message)
	end
end

local function runHooks(hooks: { any }, ...: any)
	for _, hook in hooks do
		local ok, err = pcall(hook, ...)
		if not ok then
			warn(`[Data] hook failed: {err}`)
		end
	end
end

-- Writes the profile. `release` also frees the session lock. Returns true if the write landed.
local function save(profile: Profile, release: boolean): boolean
	while profile.Saving do
		task.wait(0.1)
	end
	if not profile.Active then
		return false
	end
	profile.Saving = true
	runHooks(beforeSaveHooks, profile.Player, profile.Data)

	local userId = profile.Player.UserId
	local status: SessionLock.CommitStatus? = nil
	local ok = update(profile.Key, function(old)
		local newValue, commitStatus = SessionLock.commit(old, session, profile.Data, os.time(), release)
		status = commitStatus
		if newValue == nil then
			return nil
		end
		return newValue, { userId }
	end)
	profile.Saving = false

	if ok and status == "lost" then
		profile.Active = false
		warn(`[Data] Session lock lost for {userId}; this server will no longer save them.`)
		kick(profile.Player, "Your data was opened on another server. Please rejoin.")
		return false
	end
	if release then
		profile.Active = false
	end
	return ok and status == "saved"
end

local function load(player: Player)
	local userId = player.UserId
	local key = keyFor(userId)

	-- A quick rejoin on this server must wait for its own release save to land first.
	while releasing[userId] and player.Parent do
		task.wait(0.25)
	end

	local status: SessionLock.AcquireStatus = "locked"
	local loaded: any = nil
	for attempt = 1, DataConfig.LockAttempts do
		local ok = update(key, function(old)
			local newValue, acquireStatus = SessionLock.acquire(old, session, os.time(), DataConfig.SessionLockTimeout)
			status = acquireStatus
			if newValue == nil then
				return nil
			end
			loaded = newValue.Data
			return newValue, { userId }
		end)
		if not ok then
			kick(player, "Roblox data servers are unavailable right now. Please rejoin in a minute.")
			return
		end
		if status ~= "locked" or not player.Parent then
			break
		end
		if attempt < DataConfig.LockAttempts then
			task.wait(DataConfig.LockRetryDelay)
		end
	end

	if status == "locked" then
		kick(player, "Your data is still being saved by another server. Please rejoin in a minute.")
		return
	end

	local now = os.time()
	local raw = loaded or Template.new(userId, now)
	local data, migrateErr = Template.migrate(raw)

	-- Holds the lock but can't use the data: hand the lock back without touching the stored data.
	local function abandon(message: string)
		update(key, function(old)
			local stored = old
			if type(stored) ~= "table" then
				return nil
			end
			local newValue = SessionLock.commit(stored, session, stored.Data, os.time(), true)
			return newValue, { userId }
		end)
		kick(player, message)
	end

	if data == nil then
		warn(`[Data] Refusing data for {userId}: {migrateErr}`)
		abandon("This server is out of date for your save. Please rejoin.")
		return
	end
	if not player.Parent then
		abandon("")
		return
	end

	data = Template.reconcile(data, userId, now)
	data.LastJoinAt = now
	data.JoinCount += 1

	local profile: Profile = { Player = player, Key = key, Data = data, Active = true, Saving = false }
	profiles[player] = profile
	if status == "reclaimed" then
		warn(`[Data] Reclaimed a stale session lock for {userId}.`)
	end
	player:SetAttribute("DataLoaded", true)
	runHooks(loadedHooks, player, data)
end

local function release(player: Player)
	local profile = profiles[player]
	if profile == nil or releasing[player.UserId] then
		return
	end
	local userId = player.UserId
	releasing[userId] = true
	runHooks(releaseHooks, player)
	save(profile, true)
	profiles[player] = nil
	releasing[userId] = nil
end

function PlayerDataService.Init()
	store = StoreAdapter.open(DataConfig.StoreName, DataConfig.ForceMockInStudio)
	local jobId = if game.JobId ~= "" then game.JobId else `studio-{HttpService:GenerateGUID(false)}`
	session = { JobId = jobId, PlaceId = game.PlaceId }
end

function PlayerDataService.Start()
	Players.PlayerAdded:Connect(load)
	Players.PlayerRemoving:Connect(release)
	for _, player in Players:GetPlayers() do
		task.spawn(load, player)
	end

	task.spawn(function()
		while true do
			task.wait(DataConfig.AutosaveInterval)
			for _, profile in profiles do
				if profile.Active then
					task.spawn(save, profile, false)
					task.wait(0.2) -- spread requests across the interval
				end
			end
		end
	end)

	game:BindToClose(function()
		for player in profiles do
			task.spawn(release, player)
		end
		local deadline = os.clock() + DataConfig.ShutdownTimeout
		while (next(profiles) ~= nil or next(releasing) ~= nil) and os.clock() < deadline do
			task.wait(0.25)
		end
	end)
end

-- The player's live data table, or nil while loading or after release. Mutate it in place.
function PlayerDataService.Get(player: Player): any?
	local profile = profiles[player]
	if profile and profile.Active then
		return profile.Data
	end
	return nil
end

-- Saves now without releasing (after rare rolls and purchases). Returns true if the write landed.
function PlayerDataService.Save(player: Player): boolean
	local profile = profiles[player]
	if profile == nil then
		return false
	end
	return save(profile, false)
end

function PlayerDataService.IsPersistent(): boolean
	return store.IsPersistent
end

function PlayerDataService.OnLoaded(hook: (Player, any) -> ())
	table.insert(loadedHooks, hook)
end

-- Runs just before every save; use it to flush in-memory state (e.g. play time) into the data.
function PlayerDataService.OnBeforeSave(hook: (Player, any) -> ())
	table.insert(beforeSaveHooks, hook)
end

-- Runs when the player is leaving, before the final save.
function PlayerDataService.OnRelease(hook: (Player) -> ())
	table.insert(releaseHooks, hook)
end

return PlayerDataService
