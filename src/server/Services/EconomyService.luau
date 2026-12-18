--!strict
-- Player-facing state: the snapshot clients render, rewards with multipliers, passive income, daily
-- rewards, roll milestones, rebirth, the tutorial reward and leaderstats.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Collection = require(Shared:WaitForChild("Collection"))
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("Game"))
local Monetization = require(Shared:WaitForChild("Config"):WaitForChild("Monetization"))
local Net = require(Shared:WaitForChild("Net"))
local Progression = require(Shared:WaitForChild("Progression"))
local Rng = require(Shared:WaitForChild("Rng"))

local EconomyService = {}

local services: any
local sessionStart: { [Player]: number } = {}

local TUTORIAL_COINS = 150

local function now(): number
	return os.time()
end

function EconomyService.Notify(player: Player, text: string, kind: string?)
	services.RemoteService.Fire(Net.Events.Notify, player, text, kind or "info")
end

-- Equipment slots: base plus the game pass.
function EconomyService.Slots(player: Player): number
	local slots = GameConfig.Equip.BaseSlots
	if services.MonetizationService.Owns(player, "ExtraSlot") then
		slots += GameConfig.Equip.PassSlots
	end
	return slots
end

-- Coins and XP multiplier: rebirths, VIP and an active coin boost (coins only).
function EconomyService.Multipliers(player: Player, data: any): (number, number)
	local rebirth = Progression.rebirthMultiplier(data)
	local coins = rebirth
	if services.MonetizationService.Owns(player, "VIP") then
		coins *= Monetization.Passes.VIP.CoinMultiplier
	end
	if data.Boosts.CoinsUntil > now() then
		coins *= GameConfig.Economy.BoostMultiplier
	end
	return coins, rebirth
end

function EconomyService.Snapshot(player: Player): any?
	local data = services.PlayerDataService.Get(player)
	if data == nil then
		return nil
	end
	local canClaim, day = Progression.dailyStatus(data, now())
	local coinMult, xpMult = EconomyService.Multipliers(player, data)
	local owned, total = Collection.progress(data)
	return {
		Coins = data.Coins,
		Shards = data.Shards,
		RollTokens = data.RollTokens,
		Level = data.Level,
		XP = data.XP,
		XPNext = Progression.xpToNext(data.Level),
		Rebirths = data.Rebirths,
		RebirthLevel = Progression.rebirthLevel(data),
		CoinMultiplier = coinMult,
		XPMultiplier = xpMult,
		Powers = table.clone(data.Powers),
		Equipped = table.clone(data.Equipped),
		Slots = EconomyService.Slots(player),
		Owned = owned,
		TotalPowers = total,
		Pity = Rng.pityStatus(data.Pity, GameConfig.Roll.Pity),
		History = table.clone(data.History),
		Stats = table.clone(data.Stats),
		ByRarity = table.clone(data.Stats.ByRarity),
		Daily = {
			CanClaim = canClaim,
			Day = day,
			Streak = data.Daily.Streak,
			ResetIn = Progression.dailyResetIn(now()),
		},
		NextMilestone = Progression.nextMilestone(data),
		BoostUntil = data.Boosts.CoinsUntil,
		Passes = {
			VIP = services.MonetizationService.Owns(player, "VIP"),
			ExtraSlot = services.MonetizationService.Owns(player, "ExtraSlot"),
			Nameplate = services.MonetizationService.Owns(player, "Nameplate"),
		},
		TutorialDone = data.Tutorial.Done,
		Persistent = services.PlayerDataService.IsPersistent(),
		ServerTime = now(),
	}
end

local function updateStats(player: Player, data: any)
	local stats = player:FindFirstChild("leaderstats")
	if stats and stats:FindFirstChild("Level") then
		(stats:FindFirstChild("Kills") :: IntValue).Value = data.Stats.Kills;
		(stats:FindFirstChild("Wins") :: IntValue).Value = data.Stats.Wins;
		(stats:FindFirstChild("Level") :: IntValue).Value = data.Level
	end
	player:SetAttribute("Level", data.Level)
	player:SetAttribute("Rebirths", data.Rebirths)
end

function EconomyService.Publish(player: Player)
	local snapshot = EconomyService.Snapshot(player)
	if snapshot then
		services.RemoteService.Fire(Net.Events.ProfileUpdated, player, snapshot)
		updateStats(player, services.PlayerDataService.Get(player))
	end
end

-- Grants a reward with the player's multipliers and announces level-ups. Returns coins granted.
function EconomyService.Reward(player: Player, reward: Progression.Reward, quiet: boolean?): number
	local data = services.PlayerDataService.Get(player)
	if data == nil then
		return 0
	end
	local coinMult, xpMult = EconomyService.Multipliers(player, data)
	local before = data.Level
	local coins = math.floor((reward.Coins or 0) * coinMult)
	local xp = math.floor((reward.XP or 0) * xpMult)
	Progression.grant(data, { Coins = coins, XP = xp, Shards = reward.Shards, Tokens = reward.Tokens })
	if data.Level > before then
		EconomyService.Notify(player, `Level up! You are now level {data.Level}.`, "success")
	elseif not quiet and coins > 0 then
		EconomyService.Notify(player, `+{coins} coins`, "success")
	end
	EconomyService.Publish(player)
	return coins
end

-- Grants every newly reached roll milestone.
function EconomyService.CheckMilestones(player: Player)
	local data = services.PlayerDataService.Get(player)
	if data == nil then
		return
	end
	for _, milestone in Progression.takeMilestones(data) do
		Progression.grant(data, { Coins = milestone.Coins, Shards = milestone.Shards, Tokens = milestone.Tokens })
		local parts = {}
		if milestone.Coins > 0 then
			table.insert(parts, `{milestone.Coins} coins`)
		end
		if milestone.Shards > 0 then
			table.insert(parts, `{milestone.Shards} shards`)
		end
		if milestone.Tokens > 0 then
			table.insert(parts, `{milestone.Tokens} roll tokens`)
		end
		EconomyService.Notify(
			player,
			`Milestone: {milestone.Rolls} rolls! You earned {table.concat(parts, ", ")}.`,
			"success"
		)
	end
end

local function rewardText(reward: any): string
	local parts = {}
	if (reward.Coins or 0) > 0 then
		table.insert(parts, `{reward.Coins} coins`)
	end
	if (reward.Shards or 0) > 0 then
		table.insert(parts, `{reward.Shards} shards`)
	end
	if (reward.Tokens or 0) > 0 then
		table.insert(parts, `{reward.Tokens} roll tokens`)
	end
	return table.concat(parts, ", ")
end

local function ok(player: Player, extra: any?): any
	local response = extra or {}
	response.Ok = true
	response.Snapshot = EconomyService.Snapshot(player)
	return response
end

local function claimDaily(player: Player): any
	local data = services.PlayerDataService.Get(player)
	if data == nil then
		return { Ok = false, Error = "Your data is still loading." }
	end
	local reward, day = Progression.claimDaily(data, now())
	if reward == nil then
		return { Ok = false, Error = "Come back tomorrow for your next reward." }
	end
	EconomyService.Reward(player, reward, true)
	EconomyService.Notify(player, `Day {day} reward: {rewardText(reward)}!`, "success")
	return ok(player, { Day = day })
end

local function rebirth(player: Player): any
	local data = services.PlayerDataService.Get(player)
	if data == nil then
		return { Ok = false, Error = "Your data is still loading." }
	end
	local done, err = Progression.rebirth(data)
	if not done then
		return { Ok = false, Error = err }
	end
	EconomyService.Notify(
		player,
		`Rebirth {data.Rebirths}! Permanent +{math.floor(data.Rebirths * GameConfig.Rebirth.Bonus * 100 + 0.5)}% coins and XP.`,
		"success"
	)
	task.spawn(services.PlayerDataService.Save, player)
	EconomyService.Publish(player)
	return ok(player)
end

local function completeTutorial(player: Player): any
	local data = services.PlayerDataService.Get(player)
	if data == nil or data.Tutorial.Done then
		return { Ok = false, Error = "Nothing to complete." }
	end
	-- Only once the player has actually rolled; the rest of the tutorial is client guidance.
	if data.Stats.TotalRolls < 1 then
		return { Ok = false, Error = "Roll your first power first." }
	end
	data.Tutorial.Done = true
	EconomyService.Reward(player, { Coins = TUTORIAL_COINS, XP = 50 }, true)
	EconomyService.Notify(player, `Tutorial complete! +{TUTORIAL_COINS} coins.`, "success")
	return ok(player)
end

function EconomyService.Init(all: any)
	services = all
	-- Registered here, before PlayerDataService starts loading anyone.
	services.PlayerDataService.OnLoaded(function(player: Player, data: any)
		sessionStart[player] = os.clock()
		Collection.repairEquipped(data, EconomyService.Slots(player))
		EconomyService.Publish(player)
		local canClaim = Progression.dailyStatus(data, now())
		if canClaim then
			EconomyService.Notify(player, "Your daily reward is ready! Open Daily to claim it.", "info")
		end
	end)
	services.PlayerDataService.OnBeforeSave(function(player: Player, data: any)
		local started = sessionStart[player]
		if started then
			local elapsed = os.clock() - started
			data.Stats.PlaySeconds += math.floor(elapsed)
			sessionStart[player] = started + math.floor(elapsed)
		end
	end)
end

function EconomyService.Start()
	local remotes = services.RemoteService
	remotes.Handle(Net.Functions.GetProfile, function(player: Player)
		local snapshot = EconomyService.Snapshot(player)
		if snapshot == nil then
			return { Ok = false, Error = "Loading" }
		end
		return { Ok = true, Snapshot = snapshot }
	end)
	remotes.Handle(Net.Functions.ClaimDaily, claimDaily)
	remotes.Handle(Net.Functions.Rebirth, rebirth)
	remotes.Handle(Net.Functions.CompleteTutorial, completeTutorial)

	local function leaderstats(player: Player)
		if player:FindFirstChild("leaderstats") then
			return
		end
		local stats = Instance.new("Folder")
		stats.Name = "leaderstats"
		for _, name in { "Kills", "Wins", "Level" } do
			local value = Instance.new("IntValue")
			value.Name = name
			value.Parent = stats
		end
		stats.Parent = player
	end
	Players.PlayerAdded:Connect(leaderstats)
	for _, player in Players:GetPlayers() do
		leaderstats(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		task.defer(function()
			sessionStart[player] = nil
		end)
	end)

	-- Passive income for everyone in the game.
	task.spawn(function()
		while true do
			task.wait(GameConfig.Economy.PassiveSeconds)
			for _, player in Players:GetPlayers() do
				if services.PlayerDataService.Get(player) then
					EconomyService.Reward(player, { Coins = GameConfig.Economy.PassiveCoins }, true)
				end
			end
		end
	end)
	Workspace:SetAttribute("GameVersion", GameConfig.Version)
end

return EconomyService
