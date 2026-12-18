--!nocheck
-- Boot smoke test. Run from the project root after `rojo build`: lune run tests/Boot.luau
-- Loads build/AnimeRNGArena.rbxl, runs the real server entry script (Main) with Lune's Roblox
-- instance library, and checks what a Studio play-test depends on:
--   * the place file turns off automatic character loading;
--   * every service requires, initialises and starts without an error;
--   * the map (World folder) is built before any character is loaded;
--   * every SpawnLocation stands on a solid floor;
--   * a joining player gets a character only after the world exists;
--   * no script writes a property that Roblox refuses to game scripts (see RESTRICTED).
-- Roblox-only services (DataStores, MarketplaceService, tweens, signals) are stubbed. Instance
-- properties are real: setting an unknown property or a wrong type fails here as in Studio.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local PLACE = process.args[1] or "build/AnimeRNGArena.rbxl"
local Vector3 = roblox.Vector3

local failures = {}
local function check(condition: boolean, message: string)
	if condition then
		print(`  ok   {message}`)
	else
		print(`  FAIL {message}`)
		table.insert(failures, message)
	end
end

local place = roblox.deserializePlace(fs.readFile(PLACE))
local Workspace = place:GetService("Workspace")

-- Signals: handlers run immediately; errors are collected (fake players are not full Players).
local handlerErrors = {}
local function signal()
	local handlers = {}
	return {
		Connect = function(_, fn)
			table.insert(handlers, fn)
			return { Disconnect = function() end, Connected = true }
		end,
		Once = function(_, fn)
			table.insert(handlers, fn)
			return { Disconnect = function() end }
		end,
		Wait = function() end,
		Fire = function(_, ...)
			for _, fn in handlers do
				local ok, err = pcall(fn, ...)
				if not ok then
					table.insert(handlerErrors, tostring(err))
				end
			end
		end,
	}
end

roblox.implementMethod("Instance", "WaitForChild", function(self, name, timeout)
	local child = self:FindFirstChild(name)
	if child == nil and timeout == nil then
		error(`Infinite yield: {self:GetFullName()}:WaitForChild("{name}")`)
	end
	return child
end)
roblox.implementMethod("Instance", "GetAttributeChangedSignal", function()
	return signal()
end)
roblox.implementProperty("RemoteFunction", "OnServerInvoke", function() end, function() end)
roblox.implementProperty("RemoteEvent", "OnServerEvent", function()
	return signal()
end)

-- Axis-aligned solid blocks under a point, highest first: enough for the flat lobby and bridge.
local function floorBelow(point, ignore)
	local best = nil
	for _, part in Workspace:GetDescendants() do
		if part:IsA("BasePart") and part ~= ignore and part.CanCollide and part.Shape == roblox.Enum.PartType.Block then
			local c, s = part.CFrame.Position, part.Size
			local top = c.Y + s.Y / 2
			local inside = math.abs(point.X - c.X) <= s.X / 2 and math.abs(point.Z - c.Z) <= s.Z / 2
			if inside and top <= point.Y and (best == nil or top > best.Top) then
				best = { Part = part, Top = top }
			end
		end
	end
	return best
end
roblox.implementMethod("Workspace", "Raycast", function(_, origin, direction, params)
	local ignore = params and params.FilterDescendantsInstances and params.FilterDescendantsInstances[1]
	local hit = floorBelow(origin, ignore)
	if hit and origin.Y - hit.Top <= -direction.Y then
		return { Instance = hit.Part, Position = Vector3.new(origin.X, hit.Top, origin.Z) }
	end
	return nil
end)

local log = {}
local function record(kind, ...)
	local parts = {}
	for i = 1, select("#", ...) do
		table.insert(parts, tostring((select(i, ...))))
	end
	local line = table.concat(parts, " ")
	table.insert(log, { Kind = kind, Text = line })
	if process.env.ARA_TEST_TRACE == "1" then
		print(`    {kind}: {line}`)
	end
end

local loads = {}
local Players = {
	Name = "Players",
	CharacterAutoLoads = true,
	RespawnTime = 5,
	PlayerAdded = signal(),
	PlayerRemoving = signal(),
	GetPlayers = function()
		return {}
	end,
	CreateHumanoidModelFromDescription = function()
		error("not available in the boot test")
	end,
}
local stubs = {
	Players = Players,
	RunService = {
		IsStudio = function()
			return true
		end,
		Heartbeat = signal(),
		Stepped = signal(),
	},
	DataStoreService = {
		GetDataStore = function()
			error("You must publish this place to the web to access DataStore.")
		end,
		GetOrderedDataStore = function()
			error("You must publish this place to the web to access DataStore.")
		end,
	},
	MarketplaceService = {
		UserOwnsGamePassAsync = function()
			return false
		end,
		PromptGameProductPurchase = function() end,
		PromptGamePassPurchase = function() end,
		PromptGamePassPurchaseFinished = signal(),
		PromptProductPurchaseFinished = signal(),
	},
	TweenService = {
		Create = function()
			return { Play = function() end, Cancel = function() end }
		end,
	},
	CollectionService = {
		AddTag = function() end,
		GetTagged = function()
			return {}
		end,
		HasTag = function()
			return false
		end,
	},
	HttpService = {
		GenerateGUID = function()
			return "boot-test"
		end,
	},
}
local game = {
	JobId = "",
	PlaceId = 0,
	BindToClose = function() end,
	GetService = function(_, name)
		return stubs[name] or place:GetService(name)
	end,
}

local cache = {}
local makeEnv
local function compile(scriptInstance)
	return luau.load(scriptInstance.Source, {
		debugName = scriptInstance:GetFullName(),
		environment = makeEnv(scriptInstance),
	})
end
local function requireModule(module)
	if cache[module] == nil then
		cache[module] = table.pack(compile(module)())
	end
	return table.unpack(cache[module], 1, cache[module].n)
end
makeEnv = function(scriptInstance)
	return {
		game = game,
		script = scriptInstance,
		require = requireModule,
		workspace = Workspace,
		Instance = roblox.Instance,
		Vector3 = Vector3,
		Vector2 = roblox.Vector2,
		CFrame = roblox.CFrame,
		Color3 = roblox.Color3,
		Enum = roblox.Enum,
		UDim = roblox.UDim,
		UDim2 = roblox.UDim2,
		ColorSequence = roblox.ColorSequence,
		ColorSequenceKeypoint = roblox.ColorSequenceKeypoint,
		NumberSequence = roblox.NumberSequence,
		NumberSequenceKeypoint = roblox.NumberSequenceKeypoint,
		NumberRange = roblox.NumberRange,
		TweenInfo = {
			new = function()
				return {}
			end,
		},
		RaycastParams = {
			new = function()
				return {}
			end,
		},
		Random = {
			new = function()
				return {
					NextNumber = function()
						return 0.5
					end,
					NextInteger = function(_, low)
						return low
					end,
				}
			end,
		},
		-- Background loops (autosave, rounds, leaderboards) are not run.
		task = {
			spawn = function() end,
			defer = function() end,
			delay = function() end,
			wait = function()
				return 0
			end,
		},
		print = function(...)
			record("print", ...)
		end,
		warn = function(...)
			record("warn", ...)
		end,
	}
end

local function indexOf(pattern: string): number?
	for i, entry in log do
		if string.find(entry.Text, pattern, 1, true) then
			return i
		end
	end
	return nil
end

-- Properties that a game Script may not write in Roblox (Lune does not enforce this, so it is checked
-- here). Writing one fails at runtime, e.g. "The current thread cannot write 'FallenPartsDestroyHeight'
-- (lacking capability PluginOrOpenCloud)", which stopped the map from being built in 0.1.0.
local RESTRICTED = { "FallenPartsDestroyHeight", "StreamingEnabled", "SignalBehavior", "StreamingTargetRadius" }

print("Boot smoke test")
local writes = {}
for _, folder in { "src/server", "src/shared", "src/client", "src/character" } do
	local function scan(path: string)
		for _, name in fs.readDir(path) do
			local full = `{path}/{name}`
			if fs.isDir(full) then
				scan(full)
			elseif string.sub(name, -5) == ".luau" then
				local lineNumber = 0
				for line in string.gmatch(fs.readFile(full) .. "\n", "([^\n]*)\n") do
					lineNumber += 1
					local code = string.gsub(line, "%-%-.*$", "")
					for _, property in RESTRICTED do
						if string.find(code, `[%.%]"']{property}["%]]?%s*=[^=]`) then
							table.insert(writes, `{full}:{lineNumber} writes {property}`)
						end
					end
				end
			end
		end
	end
	scan(folder)
end
for _, write in writes do
	print(`       {write}`)
end
check(#writes == 0, `no source file writes a restricted property ({table.concat(RESTRICTED, ", ")})`)

local function readProperty(instance, property: string): string
	local ok, value = pcall(function()
		return instance[property]
	end)
	return if ok then tostring(value) else "<unset>"
end
local fallenBefore = readProperty(Workspace, "FallenPartsDestroyHeight")
local placePlayers = place:FindFirstChildOfClass("Players")
check(
	placePlayers ~= nil and placePlayers.CharacterAutoLoads == false,
	"place file sets Players.CharacterAutoLoads = false"
)

local main = place:GetService("ServerScriptService"):FindFirstChild("Server"):FindFirstChild("Main")
local ok, err = pcall(compile(main))
check(ok, `Main runs to the end{if ok then "" else ": " .. tostring(err)}`)
for _, entry in log do
	if entry.Kind == "warn" and string.find(entry.Text, "FAILED", 1, true) then
		print(`       {entry.Text}`)
	end
end
check(indexOf("FAILED") == nil, "no service failed to require, Init or Start")
check(indexOf("[Anime RNG Arena] server ready") ~= nil, "server reports ready")
check(Players.CharacterAutoLoads == false, "SpawnService turns off automatic character loading")
check(
	readProperty(Workspace, "FallenPartsDestroyHeight") == fallenBefore,
	"startup does not change Workspace.FallenPartsDestroyHeight"
)

local worldDone = indexOf("[Arena] world ready")
local dataInit = indexOf("[Boot] Init PlayerDataService...")
check(
	worldDone ~= nil and dataInit ~= nil and worldDone < dataInit,
	"map is built before PlayerDataService initialises"
)

local world = Workspace:FindFirstChild("World")
local partCount, spawns = 0, {}
if world then
	for _, child in world:GetDescendants() do
		if child:IsA("BasePart") then
			partCount += 1
		end
		if child:IsA("SpawnLocation") then
			table.insert(spawns, child)
		end
	end
end
check(partCount >= 100, `World folder holds the map ({partCount} parts)`)
for _, name in { "LobbyFloor", "Bridge", "ArenaFloor", "Roll Altar", "Leaderboard" } do
	check(world ~= nil and world:FindFirstChild(name) ~= nil, `World contains {name}`)
end
check(#spawns == 3, `three lobby SpawnLocations ({#spawns})`)
for _, spawn in spawns do
	local position = spawn.CFrame.Position
	local bottom = position.Y - spawn.Size.Y / 2
	local floor = floorBelow(Vector3.new(position.X, bottom + 0.01, position.Z), spawn)
	check(
		floor ~= nil and bottom - floor.Top <= 0.05,
		`{spawn.Name} at {position} stands on {if floor then floor.Part.Name else "nothing"}`
	)
end
check(indexOf("without a floor") == nil, "in-game spawn floor check passes")

-- A player joining after startup gets exactly one character, and only after the world exists.
local player = {
	Name = "BootTester",
	DisplayName = "BootTester",
	UserId = 1,
	Parent = Players,
	Character = nil,
	CharacterAdded = signal(),
	CharacterRemoving = signal(),
	GetAttribute = function()
		return nil
	end,
	SetAttribute = function() end,
	GetAttributeChangedSignal = function()
		return signal()
	end,
	Kick = function() end,
	IsA = function()
		return false
	end,
	LoadCharacter = function()
		table.insert(loads, { WorldExists = Workspace:FindFirstChild("World") ~= nil })
	end,
}
Players.PlayerAdded:Fire(player)
check(#loads == 1, `joining player gets one LoadCharacter call ({#loads})`)
check(loads[1] ~= nil and loads[1].WorldExists, "character is loaded after the world exists")

-- Other services' PlayerAdded handlers may error on this simplified player; listed for information only.
for _, message in handlerErrors do
	print(`  info handler error with the test player: {message}`)
end

if #failures > 0 then
	print(`Boot smoke test: {#failures} check(s) failed`)
	process.exit(1)
end
print("Boot smoke test passed")
