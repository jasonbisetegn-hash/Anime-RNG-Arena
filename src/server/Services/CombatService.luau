--!strict
-- Server-authoritative combat. Clients send intents (basic attack, ability slot, dodge) with an aim
-- direction; the server checks state and cooldowns, finds targets from its own positions with
-- CombatRules, applies damage and knockback, credits kills and broadcasts the visuals.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatRules = require(Shared:WaitForChild("CombatRules"))
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("Game"))
local Net = require(Shared:WaitForChild("Net"))
local Powers = require(Shared:WaitForChild("Config"):WaitForChild("Powers"))

local Combat = GameConfig.Combat

local CombatService = {}

type State = {
	Cooldowns: { [string]: number },
	DodgeUntil: number,
	LastHitBy: { Player: Player, At: number, Power: string }?,
}

local services: any
local states: { [Player]: State } = {}
local killHooks: { (Player, Player) -> () } = {}
local hitHooks: { (Player) -> () } = {}

local function state(player: Player): State
	local s = states[player]
	if s == nil then
		s = { Cooldowns = {}, DodgeUntil = 0, LastHitBy = nil }
		states[player] = s
	end
	return s
end

local function alive(model: Model?): (Humanoid?, BasePart?)
	if model == nil then
		return nil, nil
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if humanoid == nil or root == nil or humanoid.Health <= 0 then
		return nil, nil
	end
	return humanoid, root
end

-- Everything that can be hit by `attacker`: other living players outside the lobby, and dummies.
local function candidates(attacker: Player): { CombatRules.Candidate }
	local list = {}
	for _, player in Players:GetPlayers() do
		if player ~= attacker then
			local humanoid, root = alive(player.Character)
			if humanoid and root and not CombatRules.inLobby(root.Position) then
				table.insert(list, { Id = player.Character, Position = root.Position })
			end
		end
	end
	for _, dummy in CollectionService:GetTagged("Dummy") do
		local humanoid, root = alive(dummy :: Model)
		if humanoid and root then
			table.insert(list, { Id = dummy, Position = root.Position })
		end
	end
	return list
end

local function push(root: BasePart, velocity: Vector3)
	if root.Anchored then
		return
	end
	local attachment = Instance.new("Attachment")
	attachment.Parent = root
	local mover = Instance.new("LinearVelocity")
	mover.Attachment0 = attachment
	mover.MaxForce = 1e5
	mover.VectorVelocity = velocity
	mover.RelativeTo = Enum.ActuatorRelativeTo.World
	mover.Parent = root
	task.delay(0.18, function()
		mover:Destroy()
		attachment:Destroy()
	end)
end

-- Applies damage from `attacker` to every hit model. Returns { position, damage } for the visuals.
local function applyHits(
	attacker: Player,
	hits: { any },
	damage: number,
	knockback: number,
	from: Vector3,
	powerName: string
)
	local shown = {}
	for _, model in hits do
		local humanoid, root = alive(model)
		if humanoid and root then
			local victim = Players:GetPlayerFromCharacter(model)
			local protected = model:FindFirstChildOfClass("ForceField") ~= nil
			local dodging = victim ~= nil and state(victim).DodgeUntil > os.clock()
			if not protected and not dodging then
				humanoid:TakeDamage(damage)
				if victim then
					state(victim).LastHitBy = { Player = attacker, At = os.clock(), Power = powerName }
				end
				local v = CombatRules.knockback(from, root.Position, knockback)
				push(root, Vector3.new(v.X, v.Y, v.Z))
				table.insert(shown, { Position = root.Position, Damage = damage })
				for _, hook in hitHooks do
					task.spawn(hook, attacker)
				end
			else
				table.insert(shown, { Position = root.Position, Damage = 0 })
			end
		end
	end
	return shown
end

local function attackerRoot(player: Player): BasePart?
	if services.PlayerDataService.Get(player) == nil then
		return nil
	end
	local humanoid, root = alive(player.Character)
	if humanoid == nil or root == nil or CombatRules.inLobby(root.Position) then
		return nil
	end
	return root
end

local function basic(player: Player, aimValue: any)
	local root = attackerRoot(player)
	local aim = CombatRules.aim(aimValue)
	local s = state(player)
	local now = os.clock()
	if root == nil or aim == nil or not CombatRules.ready(s.Cooldowns.__basic, Combat.Basic.Cooldown, now) then
		return
	end
	s.Cooldowns.__basic = now
	local spec = { Kind = "Melee", Range = Combat.Basic.Range, Arc = Combat.Basic.Arc }
	local hits = CombatRules.targets(spec, root.Position, aim, candidates(player))
	-- A basic attack hits only the nearest target.
	local first = if hits[1] then { hits[1] } else {}
	local shown = applyHits(player, first, Combat.Basic.Damage, Combat.Basic.Knockback, root.Position, "Strike")
	services.RemoteService.FireAll(Net.Events.CombatFx, {
		Type = "Basic",
		UserId = player.UserId,
		Origin = root.Position,
		Aim = Vector3.new(aim.X, 0, aim.Z),
		Hits = shown,
	})
end

local function ability(player: Player, slot: any, aimValue: any, distance: any)
	local data = services.PlayerDataService.Get(player)
	local root = attackerRoot(player)
	local aim = CombatRules.aim(aimValue)
	if data == nil or root == nil or aim == nil or type(slot) ~= "number" then
		return
	end
	local powerId = data.Equipped[math.floor(slot)]
	local power = powerId and Powers.ById[powerId]
	if power == nil then
		return
	end
	local s = state(player)
	local now = os.clock()
	if not CombatRules.ready(s.Cooldowns[power.Id], power.Cooldown, now) then
		return
	end
	s.Cooldowns[power.Id] = now
	local origin = root.Position
	local hits = CombatRules.targets(power, origin, aim, candidates(player), distance)
	local shown = applyHits(player, hits, power.Damage, power.Knockback, origin, power.Name)
	local center = if power.Kind == "Blast" then CombatRules.blastCenter(origin, aim, power, distance) else nil
	services.RemoteService.FireAll(Net.Events.CombatFx, {
		Type = "Ability",
		UserId = player.UserId,
		PowerId = power.Id,
		Origin = origin,
		Aim = Vector3.new(aim.X, 0, aim.Z),
		Center = if center then Vector3.new(center.X, center.Y, center.Z) else nil,
		Hits = shown,
	})
end

local function dodge(player: Player)
	local humanoid = alive(player.Character)
	local s = state(player)
	local now = os.clock()
	if humanoid == nil or not CombatRules.ready(s.Cooldowns.__dodge, Combat.Dodge.Cooldown, now) then
		return
	end
	s.Cooldowns.__dodge = now
	s.DodgeUntil = now + Combat.Dodge.Invulnerable
	services.RemoteService.FireAll(Net.Events.CombatFx, { Type = "Dodge", UserId = player.UserId })
end

local function onAction(player: Player, kind: any, a: any, b: any, c: any)
	if kind == "Basic" then
		basic(player, a)
	elseif kind == "Ability" then
		ability(player, a, b, c)
	elseif kind == "Dodge" then
		dodge(player)
	end
end

local function onDied(player: Player)
	local victimState = state(player)
	local credit = victimState.LastHitBy
	victimState.LastHitBy = nil
	local victimData = services.PlayerDataService.Get(player)
	if victimData then
		victimData.Stats.Deaths += 1
	end
	local killer = credit and credit.Player
	if credit == nil or killer == nil or killer.Parent == nil or os.clock() - credit.At > Combat.KillCreditSeconds then
		services.RemoteService.FireAll(Net.Events.Killfeed, nil, player.DisplayName, nil)
		return
	end
	local killerData = services.PlayerDataService.Get(killer)
	if killerData then
		killerData.Stats.Kills += 1
		services.EconomyService.Reward(
			killer,
			{ Coins = GameConfig.Economy.KillCoins, XP = GameConfig.Economy.KillXP },
			true
		)
		services.EconomyService.Notify(killer, `You defeated {player.DisplayName}!`, "success")
	end
	services.RemoteService.FireAll(Net.Events.Killfeed, killer.DisplayName, player.DisplayName, credit.Power)
	for _, hook in killHooks do
		task.spawn(hook, killer, player)
	end
end

local function setupCharacter(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if humanoid == nil then
		return
	end
	humanoid.MaxHealth = Combat.MaxHealth
	humanoid.Health = Combat.MaxHealth
	humanoid.BreakJointsOnDeath = false
	state(player).LastHitBy = nil
	humanoid.Died:Connect(function()
		onDied(player)
	end)
end

-- Runs (killer, victim) after every credited kill.
function CombatService.OnKill(hook: (Player, Player) -> ())
	table.insert(killHooks, hook)
end

-- Runs (attacker) whenever a player lands damage.
function CombatService.OnHit(hook: (Player) -> ())
	table.insert(hitHooks, hook)
end

function CombatService.Init(all: any)
	services = all
end

function CombatService.Start()
	services.RemoteService.HandleEvent(Net.ClientEvents.Action, onAction)
	local function watch(player: Player)
		player.CharacterAdded:Connect(function(character)
			setupCharacter(player, character)
		end)
		if player.Character then
			task.spawn(setupCharacter, player, player.Character)
		end
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
	end)
	-- Health regenerates only inside the lobby (the safe zone).
	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed < 0.5 then
			return
		end
		for _, player in Players:GetPlayers() do
			local humanoid, root = alive(player.Character)
			if humanoid and root and CombatRules.inLobby(root.Position) and humanoid.Health < humanoid.MaxHealth then
				humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + Combat.SafeRegen * elapsed)
			end
		end
		elapsed = 0
	end)
end

return CombatService
