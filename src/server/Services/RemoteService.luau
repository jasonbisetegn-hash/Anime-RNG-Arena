--!strict
-- Creates every remote listed in Shared.Net and guards client calls: per-player rate limits,
-- error isolation and a consistent Response shape. Handlers must still validate their arguments.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("Game"))
local Net = require(Shared:WaitForChild("Net"))
local RateLimiter = require(Shared:WaitForChild("RateLimiter"))

type Handler = (Player, ...any) -> any

local RemoteService = {}

local folder: Folder
local functions: { [string]: RemoteFunction } = {}
local events: { [string]: RemoteEvent } = {}
local clientEvents: { [string]: RemoteEvent } = {}
local limiters: { [string]: RateLimiter.RateLimiter } = {}

local function limiterFor(name: string): RateLimiter.RateLimiter
	local limiter = limiters[name]
	if limiter == nil then
		local rule = (GameConfig.RateLimits :: any)[name] or GameConfig.RateLimits.Default
		limiter = RateLimiter.new(rule.Capacity, rule.PerSecond)
		limiters[name] = limiter
	end
	return limiter
end

function RemoteService.Init()
	folder = Instance.new("Folder")
	folder.Name = Net.FolderName
	for _, name in Net.Functions do
		local remote = Instance.new("RemoteFunction")
		remote.Name = name
		remote.Parent = folder
		functions[name] = remote
		-- Until a handler is bound, answer instead of leaving the client hanging.
		remote.OnServerInvoke = function()
			return { Ok = false, Error = "Not available yet." }
		end
	end
	for _, name in Net.Events do
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = folder
		events[name] = remote
	end
	for _, name in Net.ClientEvents do
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = folder
		clientEvents[name] = remote
	end
	folder.Parent = ReplicatedStorage
end

function RemoteService.Start()
	Players.PlayerRemoving:Connect(function(player)
		for _, limiter in limiters do
			limiter:forget(`{player.UserId}:`)
		end
	end)
end

-- Binds a RemoteFunction. The handler returns a Response table; thrown errors become a generic failure.
function RemoteService.Handle(name: string, handler: Handler)
	local remote = functions[name]
	assert(remote, `Unknown remote function {name}`)
	local limiter = limiterFor(name)
	remote.OnServerInvoke = function(player: Player, ...: any)
		if not limiter:allow(`{player.UserId}:{name}`) then
			return { Ok = false, Error = "You're doing that too quickly." }
		end
		local ok, result = pcall(handler, player, ...)
		if not ok then
			warn(`[Remote] {name} failed for {player.UserId}: {result}`)
			return { Ok = false, Error = "Something went wrong. Please try again." }
		end
		return result
	end
end

-- Binds a client -> server RemoteEvent. Calls over the rate limit are dropped silently.
function RemoteService.HandleEvent(name: string, handler: (Player, ...any) -> ())
	local remote = clientEvents[name]
	assert(remote, `Unknown client event {name}`)
	local limiter = limiterFor(name)
	remote.OnServerEvent:Connect(function(player: Player, ...: any)
		if not limiter:allow(`{player.UserId}:{name}`) then
			return
		end
		local ok, err = pcall(handler, player, ...)
		if not ok then
			warn(`[Remote] {name} failed for {player.UserId}: {err}`)
		end
	end)
end

-- Sends a server -> client event to every player.
function RemoteService.FireAll(name: string, ...: any)
	local remote = events[name]
	assert(remote, `Unknown remote event {name}`)
	remote:FireAllClients(...)
end

function RemoteService.Fire(name: string, player: Player, ...: any)
	local remote = events[name]
	assert(remote, `Unknown remote event {name}`)
	if player.Parent then
		remote:FireClient(player, ...)
	end
end

return RemoteService
