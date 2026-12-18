--!strict
-- Controlled character spawning. Automatic loading is off (default.project.json sets
-- Players.CharacterAutoLoads = false, and Init repeats it), so no character exists before the world
-- does. Start runs last in Main's ORDER: by then ArenaService has built the map and every other
-- service has connected its CharacterAdded handlers. Respawns are scheduled here too, because
-- Roblox only respawns automatically while CharacterAutoLoads is on.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Game"))

local SpawnService = {}

local services: any
local pending: { [Player]: boolean } = {} -- a spawn is already queued or running

local function log(message: string)
	if GameConfig.Debug.BootLog then
		print(`[Spawn] {message}`)
	end
end

local function spawnCharacter(player: Player)
	if pending[player] or player.Parent ~= Players then
		return
	end
	pending[player] = true
	log(`loading character for {player.Name}`)
	local ok, err = pcall(function()
		player:LoadCharacter()
	end)
	pending[player] = nil
	if not ok then
		warn(`[Spawn] Could not load a character for {player.Name}: {err}`)
	end
end

local function respawnLater(player: Player, character: Model)
	task.delay(GameConfig.Combat.RespawnTime, function()
		-- Skip if the player left or already has a newer character.
		if player.Parent == Players and (player.Character == nil or player.Character == character) then
			spawnCharacter(player)
		end
	end)
end

local function watchCharacter(player: Player, character: Model)
	local scheduled = false
	local function schedule()
		if not scheduled then
			scheduled = true
			respawnLater(player, character)
		end
	end
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if humanoid then
		humanoid.Died:Connect(schedule)
	end
	-- A character removed without dying (e.g. destroyed below Workspace.FallenPartsDestroyHeight).
	character.AncestryChanged:Connect(function()
		if character.Parent == nil then
			schedule()
		end
	end)
	if GameConfig.Debug.BootLog then
		local root = character:WaitForChild("HumanoidRootPart", 10) :: BasePart?
		if root then
			log(`{player.Name} spawned at {root.Position}`)
		end
	end
end

local function onPlayer(player: Player)
	player.CharacterAdded:Connect(function(character)
		watchCharacter(player, character)
	end)
	spawnCharacter(player)
end

function SpawnService.Init(all: any)
	services = all
	Players.CharacterAutoLoads = false
	Players.RespawnTime = GameConfig.Combat.RespawnTime
end

function SpawnService.Start()
	-- Never spawn into an empty world: if the map failed to build, say so instead.
	if not services.ArenaService.Ready() then
		warn("[Spawn] The world was not built, so characters will not spawn. See the ArenaService error above.")
		return
	end
	Players.PlayerAdded:Connect(onPlayer)
	Players.PlayerRemoving:Connect(function(player)
		pending[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayer, player)
	end
	log(`spawning enabled ({#Players:GetPlayers()} player(s) already in the server)`)
end

return SpawnService
