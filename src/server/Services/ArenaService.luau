--!strict
-- Builds the world when the server starts: lighting, the safe lobby with its stations, the bridge,
-- the arena with cover and boundaries, spawn points and training dummies. Also adds nameplates.
-- Everything is made from parts in code so the place file stays empty and reviewable.
-- Main runs this service's Init before any other service, and SpawnService only loads characters
-- once Ready() is true, so nobody spawns before the floor exists.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("Game"))

local World = GameConfig.World

local ArenaService = {}

local root: Folder
local ready = false

local function log(message: string)
	if GameConfig.Debug.BootLog then
		print(`[Arena] {message}`)
	end
end

local PALETTE = {
	Floor = Color3.fromRGB(38, 34, 54),
	FloorDark = Color3.fromRGB(26, 23, 38),
	Lobby = Color3.fromRGB(52, 48, 72),
	Stone = Color3.fromRGB(70, 64, 92),
	Accent = Color3.fromRGB(150, 90, 255),
	Accent2 = Color3.fromRGB(60, 220, 255),
	Gold = Color3.fromRGB(255, 196, 70),
}

local function part(props: { [string]: any }): BasePart
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for key, value in props do
		if key ~= "Parent" then
			(p :: any)[key] = value
		end
	end
	p.Parent = props.Parent or root
	return p
end

local function vec(t: { number }): Vector3
	return Vector3.new(t[1], t[2], t[3])
end

local function billboard(adornee: BasePart, text: string, color: Color3, offset: number)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(260, 60)
	gui.StudsOffsetWorldSpace = Vector3.new(0, offset, 0)
	gui.AlwaysOnTop = false
	gui.MaxDistance = 140
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.Text = text
	label.TextColor3 = color
	label.TextStrokeTransparency = 0.2
	label.Parent = gui
	gui.Parent = adornee
end

local function lighting()
	Lighting.ClockTime = 18.4
	Lighting.Brightness = 2
	Lighting.Ambient = Color3.fromRGB(70, 60, 95)
	Lighting.OutdoorAmbient = Color3.fromRGB(120, 105, 150)
	Lighting.EnvironmentDiffuseScale = 0.6
	Lighting.EnvironmentSpecularScale = 0.6
	local atmosphere = Instance.new("Atmosphere")
	atmosphere.Density = 0.32
	atmosphere.Offset = 0.2
	atmosphere.Color = Color3.fromRGB(190, 150, 230)
	atmosphere.Decay = Color3.fromRGB(110, 70, 150)
	atmosphere.Glare = 0.4
	atmosphere.Haze = 1.6
	atmosphere.Parent = Lighting
	local bloom = Instance.new("BloomEffect")
	bloom.Intensity = 0.7
	bloom.Size = 30
	bloom.Threshold = 1.4
	bloom.Parent = Lighting
	local grade = Instance.new("ColorCorrectionEffect")
	grade.Saturation = 0.15
	grade.Contrast = 0.08
	grade.TintColor = Color3.fromRGB(255, 245, 255)
	grade.Parent = Lighting
	local rays = Instance.new("SunRaysEffect")
	rays.Intensity = 0.06
	rays.Parent = Lighting
end

local function ring(center: Vector3, radius: number, count: number, build: (CFrame, number) -> ())
	for i = 0, count - 1 do
		local angle = i / count * math.pi * 2
		local position = center + Vector3.new(math.sin(angle) * radius, 0, math.cos(angle) * radius)
		build(CFrame.lookAt(position, center), angle)
	end
end

local function spin(object: BasePart, seconds: number)
	local tween = TweenService:Create(
		object,
		TweenInfo.new(seconds, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1),
		{ CFrame = object.CFrame * CFrame.Angles(0, math.pi, 0) }
	)
	tween:Play()
end

local function bob(object: BasePart, height: number, seconds: number)
	TweenService:Create(
		object,
		TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
		{ Position = object.CFrame.Position + Vector3.new(0, height, 0) }
	):Play()
end

local function arena()
	local center = vec(World.ArenaCenter)
	local radius = World.ArenaRadius
	part({
		Name = "ArenaFloor",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(6, radius * 2, radius * 2),
		CFrame = CFrame.new(center - Vector3.new(0, 3, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.Floor,
		Material = Enum.Material.Slate,
	})
	-- Concentric glowing circles and the central seal.
	for i, r in { radius * 0.32, radius * 0.66 } do
		part({
			Name = "Circle",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.2, r * 2 + 2, r * 2 + 2),
			CFrame = CFrame.new(center + Vector3.new(0, 0.02 + i * 0.01, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = PALETTE.Accent,
			Material = Enum.Material.Neon,
			Transparency = 0.35,
			CanCollide = false,
			CanQuery = false,
		})
		part({
			Name = "CircleInner",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.22, r * 2, r * 2),
			CFrame = CFrame.new(center + Vector3.new(0, 0.03 + i * 0.01, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = PALETTE.Floor,
			Material = Enum.Material.Slate,
			CanCollide = false,
			CanQuery = false,
		})
	end
	local seal = part({
		Name = "Seal",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.3, 14, 14),
		CFrame = CFrame.new(center + Vector3.new(0, 0.1, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = PALETTE.Accent2,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
	})
	local light = Instance.new("PointLight")
	light.Color = PALETTE.Accent2
	light.Range = 30
	light.Brightness = 2
	light.Parent = seal

	-- Rim with a gap at the bridge (south), glowing trim, and invisible walls.
	ring(center, radius + 1, 48, function(cf, angle)
		local southGap = math.abs(angle - math.pi) < 0.14
		if southGap then
			return
		end
		local width = (radius + 1) * 2 * math.pi / 48 + 0.6
		part({
			Name = "Rim",
			Size = Vector3.new(width, 3, 3),
			CFrame = cf + Vector3.new(0, 1.5, 0),
			Color = PALETTE.Stone,
			Material = Enum.Material.Slate,
		})
		part({
			Name = "RimGlow",
			Size = Vector3.new(width, 0.4, 3.2),
			CFrame = cf + Vector3.new(0, 3.2, 0),
			Color = PALETTE.Accent,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
		})
		part({
			Name = "Boundary",
			Size = Vector3.new(width, 80, 2),
			CFrame = cf + Vector3.new(0, 40, 0) + cf.LookVector * -1.5,
			Transparency = 1,
			CanQuery = false,
		})
	end)

	-- Cover: four pillars with floating crystals and four low walls.
	ring(center, radius * 0.45, 4, function(cf)
		local pillar = part({
			Name = "Pillar",
			Size = Vector3.new(8, 26, 8),
			CFrame = cf + Vector3.new(0, 13, 0),
			Color = PALETTE.Stone,
			Material = Enum.Material.Slate,
		})
		part({
			Name = "PillarBand",
			Size = Vector3.new(8.4, 1, 8.4),
			CFrame = pillar.CFrame + Vector3.new(0, 9, 0),
			Color = PALETTE.Accent,
			Material = Enum.Material.Neon,
			CanCollide = false,
		})
		local crystal = part({
			Name = "Crystal",
			Size = Vector3.new(3, 5, 3),
			CFrame = pillar.CFrame * CFrame.new(0, 17, 0) * CFrame.Angles(math.rad(45), 0, math.rad(45)),
			Color = PALETTE.Accent2,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
		})
		spin(crystal, 6)
	end)
	ring(center, radius * 0.72, 4, function(cf)
		part({
			Name = "CoverWall",
			Size = Vector3.new(18, 6, 3),
			CFrame = cf * CFrame.Angles(0, math.rad(45), 0) + Vector3.new(0, 3, 0),
			Color = PALETTE.Stone,
			Material = Enum.Material.Slate,
		})
	end)
	-- Floating lanterns around the arena for atmosphere.
	ring(center, radius + 14, 12, function(cf, angle)
		if math.abs(angle - math.pi) < 0.3 then
			return
		end
		local lantern = part({
			Name = "Lantern",
			Size = Vector3.new(3, 4, 3),
			CFrame = cf + Vector3.new(0, 18 + (angle * 7) % 6, 0),
			Color = PALETTE.Gold,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
		})
		local glow = Instance.new("PointLight")
		glow.Color = PALETTE.Gold
		glow.Range = 18
		glow.Parent = lantern
		bob(lantern, 2, 3 + angle % 2)
	end)
end

local function station(name: string, position: Vector3, color: Color3, opens: string, actionText: string)
	local base = part({
		Name = name,
		Size = Vector3.new(10, 2, 10),
		CFrame = CFrame.new(position + Vector3.new(0, 1, 0)),
		Color = PALETTE.Stone,
		Material = Enum.Material.Slate,
	})
	part({
		Name = name .. "Trim",
		Size = Vector3.new(10.4, 0.4, 10.4),
		CFrame = base.CFrame + Vector3.new(0, 1.1, 0),
		Color = color,
		Material = Enum.Material.Neon,
		CanCollide = false,
	})
	local core = part({
		Name = name .. "Core",
		Size = Vector3.new(3.5, 5, 3.5),
		CFrame = CFrame.new(position + Vector3.new(0, 7, 0)) * CFrame.Angles(math.rad(45), 0, math.rad(45)),
		Color = color,
		Material = Enum.Material.Neon,
		CanCollide = false,
	})
	spin(core, 5)
	local glow = Instance.new("PointLight")
	glow.Color = color
	glow.Range = 16
	glow.Brightness = 1.5
	glow.Parent = core
	billboard(base, name, color, 11)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = actionText
	prompt.ObjectText = name
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("Opens", opens)
	prompt.Parent = base
	return base
end

local leaderboardSurface: SurfaceGui? = nil

local function lobby()
	local c = vec(World.LobbyCenter)
	local sx, sz = World.LobbySize[1], World.LobbySize[2]
	part({
		Name = "LobbyFloor",
		Size = Vector3.new(sx, 6, sz),
		CFrame = CFrame.new(c - Vector3.new(0, 3, 0)),
		Color = PALETTE.Lobby,
		Material = Enum.Material.Marble,
	})
	-- Border trim and walls (open to the north, towards the arena).
	for _, side in { { 0, -1 }, { -1, 0 }, { 1, 0 }, { 0, 1 } } do
		local alongX = side[2] ~= 0
		local length = if alongX then sx else sz
		local offset = Vector3.new(side[1] * sx / 2, 0, side[2] * sz / 2)
		local isNorth = side[2] == 1
		if isNorth then
			for _, half in { -1, 1 } do
				local segment = (length - 20) / 2
				part({
					Name = "LobbyWall",
					Size = Vector3.new(segment, 4, 2),
					CFrame = CFrame.new(c + offset + Vector3.new(half * (10 + segment / 2), 2, 0)),
					Color = PALETTE.Stone,
					Material = Enum.Material.Slate,
				})
			end
		else
			part({
				Name = "LobbyWall",
				Size = if alongX then Vector3.new(length, 10, 2) else Vector3.new(2, 10, length),
				CFrame = CFrame.new(c + offset + Vector3.new(0, 5, 0)),
				Color = PALETTE.Stone,
				Material = Enum.Material.Slate,
			})
			part({
				Name = "LobbyWallGlow",
				Size = if alongX then Vector3.new(length, 0.5, 2.2) else Vector3.new(2.2, 0.5, length),
				CFrame = CFrame.new(c + offset + Vector3.new(0, 10.2, 0)),
				Color = PALETTE.Accent2,
				Material = Enum.Material.Neon,
				CanCollide = false,
			})
		end
	end
	-- Safe-zone line at the entrance.
	local gate = part({
		Name = "SafeLine",
		Size = Vector3.new(20, 0.2, 1.5),
		CFrame = CFrame.new(c + Vector3.new(0, 0.05, sz / 2 - 1)),
		Color = Color3.fromRGB(90, 255, 160),
		Material = Enum.Material.Neon,
		CanCollide = false,
	})
	billboard(gate, "SAFE ZONE  ·  ARENA AHEAD", Color3.fromRGB(140, 255, 190), 8)

	-- Bridge to the arena.
	local arenaEdge = World.ArenaCenter[3] - World.ArenaRadius
	local lobbyEdge = c.Z + sz / 2
	local bridgeLength = arenaEdge - lobbyEdge + 6
	part({
		Name = "Bridge",
		Size = Vector3.new(18, 6, bridgeLength),
		CFrame = CFrame.new(0, -3, (arenaEdge + lobbyEdge) / 2),
		Color = PALETTE.FloorDark,
		Material = Enum.Material.Slate,
	})
	for _, x in { -9.5, 9.5 } do
		part({
			Name = "BridgeRail",
			Size = Vector3.new(1, 3, bridgeLength),
			CFrame = CFrame.new(x, 1.5, (arenaEdge + lobbyEdge) / 2),
			Color = PALETTE.Accent,
			Material = Enum.Material.Neon,
		})
	end

	-- Spawn points at the back of the lobby.
	for i = -1, 1 do
		local spawn = Instance.new("SpawnLocation")
		spawn.Name = "LobbySpawn"
		spawn.Anchored = true
		spawn.Size = Vector3.new(8, 1, 8)
		spawn.CFrame = CFrame.new(c + Vector3.new(i * 14, 0.5, -sz / 2 + 12))
		spawn.Color = PALETTE.Accent
		spawn.Material = Enum.Material.Neon
		spawn.Transparency = 0.5
		spawn.Duration = 0
		spawn.Neutral = true
		spawn.CanCollide = false
		local decal = spawn:FindFirstChildOfClass("Decal")
		if decal then
			decal:Destroy()
		end
		spawn.Parent = root
	end

	-- Stations.
	station("Roll Altar", c + Vector3.new(-28, 0, 6), Color3.fromRGB(255, 196, 70), "Roll", "Roll powers")
	station("Power Collection", c + Vector3.new(28, 0, 6), Color3.fromRGB(150, 90, 255), "Inventory", "View powers")
	station("Shop", c + Vector3.new(-40, 0, -18), Color3.fromRGB(60, 220, 255), "Shop", "Open shop")
	station("Daily Rewards", c + Vector3.new(40, 0, -18), Color3.fromRGB(90, 255, 160), "Daily", "Claim reward")

	-- Leaderboard board on the back wall.
	local board = part({
		Name = "Leaderboard",
		Size = Vector3.new(26, 16, 1),
		CFrame = CFrame.new(c + Vector3.new(0, 9, -sz / 2 + 2)),
		Color = PALETTE.FloorDark,
		Material = Enum.Material.SmoothPlastic,
	})
	local surface = Instance.new("SurfaceGui")
	surface.Name = "Board"
	surface.Face = Enum.NormalId.Back
	surface.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	surface.PixelsPerStud = 30
	surface.LightInfluence = 0
	surface.Parent = board
	leaderboardSurface = surface -- Back face = +Z, facing into the lobby
end

-- Training dummies that can be hit for practice (no rewards).
local function dummies()
	local center = vec(World.ArenaCenter)
	for i, offset in { Vector3.new(-22, 0, -55), Vector3.new(0, 0, -62), Vector3.new(22, 0, -55) } do
		local home = center + offset
		local function spawnDummy()
			local ok, model = pcall(function()
				local description = Instance.new("HumanoidDescription")
				description.HeadColor = Color3.fromRGB(200, 180, 140)
				description.TorsoColor = Color3.fromRGB(120, 90, 60)
				description.LeftArmColor = description.HeadColor
				description.RightArmColor = description.HeadColor
				description.LeftLegColor = description.TorsoColor
				description.RightLegColor = description.TorsoColor
				return Players:CreateHumanoidModelFromDescription(description, Enum.HumanoidRigType.R15)
			end)
			if not ok or model == nil then
				warn(`[Arena] Could not create a training dummy: {model}`)
				return
			end
			local dummy = model :: Model
			dummy.Name = `Training Dummy {i}`
			local humanoid = dummy:FindFirstChildOfClass("Humanoid") :: Humanoid
			humanoid.MaxHealth = 250
			humanoid.Health = 250
			humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Subject
			humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOn
			humanoid.NameDisplayDistance = 60
			local rootPart = dummy:FindFirstChild("HumanoidRootPart") :: BasePart
			dummy:PivotTo(CFrame.lookAt(home + Vector3.new(0, 3, 0), center + Vector3.new(0, 3, 0)))
			rootPart.Anchored = true
			CollectionService:AddTag(dummy, "Dummy")
			dummy.Parent = root
			local lastHealth = humanoid.Health
			local lastHit = os.clock()
			humanoid.HealthChanged:Connect(function(health)
				if health < lastHealth then
					lastHit = os.clock()
				end
				lastHealth = health
			end)
			task.spawn(function()
				while dummy.Parent and humanoid.Health > 0 do
					task.wait(1)
					if os.clock() - lastHit > 4 and humanoid.Health < humanoid.MaxHealth then
						humanoid.Health = humanoid.MaxHealth
					end
				end
			end)
			humanoid.Died:Connect(function()
				task.wait(3)
				dummy:Destroy()
				spawnDummy()
			end)
		end
		spawnDummy()
	end
end

-- Nameplate with level, rebirths and pass styles.
local function nameplate(player: Player, character: Model)
	local head = character:WaitForChild("Head", 10) :: BasePart?
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if head == nil or humanoid == nil then
		return
	end
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	local gui = Instance.new("BillboardGui")
	gui.Name = "Nameplate"
	gui.Size = UDim2.fromOffset(220, 54)
	gui.StudsOffset = Vector3.new(0, 2.6, 0)
	gui.MaxDistance = 120
	gui.LightInfluence = 0
	local name = Instance.new("TextLabel")
	name.Name = "PlayerName"
	name.BackgroundTransparency = 1
	name.Size = UDim2.new(1, 0, 0.58, 0)
	name.Font = Enum.Font.GothamBlack
	name.TextScaled = true
	name.TextStrokeTransparency = 0.3
	name.Parent = gui
	local info = Instance.new("TextLabel")
	info.Name = "Info"
	info.BackgroundTransparency = 1
	info.Position = UDim2.fromScale(0, 0.6)
	info.Size = UDim2.new(1, 0, 0.4, 0)
	info.Font = Enum.Font.GothamBold
	info.TextScaled = true
	info.TextColor3 = Color3.fromRGB(200, 200, 220)
	info.TextStrokeTransparency = 0.4
	info.Parent = gui
	local gradient = Instance.new("UIGradient")
	gradient.Enabled = false
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 90, 120)),
		ColorSequenceKeypoint.new(0.33, Color3.fromRGB(255, 220, 90)),
		ColorSequenceKeypoint.new(0.66, Color3.fromRGB(90, 230, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 120, 255)),
	})
	gradient.Parent = name
	local function refresh()
		local vip = player:GetAttribute("VIP") == true
		local premium = player:GetAttribute("PremiumNameplate") == true
		name.Text = (if vip then "[VIP] " else "") .. player.DisplayName
		name.TextColor3 = if premium then Color3.new(1, 1, 1) elseif vip then PALETTE.Gold else Color3.new(1, 1, 1)
		gradient.Enabled = premium
		local rebirths = player:GetAttribute("Rebirths") or 0
		info.Text = `Lv {player:GetAttribute("Level") or 1}`
			.. (if rebirths > 0 then `  ·  Rebirth {rebirths}` else "")
	end
	refresh()
	for _, attribute in { "Level", "Rebirths", "VIP", "PremiumNameplate" } do
		player:GetAttributeChangedSignal(attribute):Connect(refresh)
	end
	gui.Adornee = head
	gui.Parent = head
end

function ArenaService.Leaderboard(): SurfaceGui?
	return leaderboardSurface
end

-- True once the lobby, bridge, arena and spawn points have been built.
function ArenaService.Ready(): boolean
	return ready
end

-- Casts down from each spawn point and returns the spawns with no solid floor directly beneath them.
local function checkSpawns(): { string }
	local problems = {}
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	for _, spawn in root:GetChildren() do
		if spawn:IsA("SpawnLocation") then
			params.FilterDescendantsInstances = { spawn }
			local position = spawn.CFrame.Position
			local hit = Workspace:Raycast(position + Vector3.new(0, 3, 0), Vector3.new(0, -10, 0), params)
			if hit == nil or not hit.Instance.CanCollide then
				table.insert(problems, `{spawn.Name} at {position}`)
			else
				log(`{spawn.Name} at {position} stands on {hit.Instance.Name} (floor y {hit.Position.Y})`)
			end
		end
	end
	return problems
end

function ArenaService.Init()
	local started = os.clock()
	root = Instance.new("Folder")
	root.Name = "World"
	root.Parent = Workspace
	-- Workspace.FallenPartsDestroyHeight cannot be written by game scripts (Roblox requires the
	-- Plugin or Open Cloud capability). SpawnService enforces World.KillY instead.
	lighting()
	log("lighting done")
	arena()
	log(`arena done ({#root:GetChildren()} parts so far)`)
	lobby()
	log(`lobby, bridge and spawns done ({#root:GetChildren()} parts)`)
	local problems = checkSpawns()
	if #problems > 0 then
		warn(`[Arena] Spawn points without a floor beneath them: {table.concat(problems, "; ")}`)
	end
	ready = true
	log(`world ready in {math.round((os.clock() - started) * 1000)} ms`)
end

function ArenaService.Start()
	task.spawn(dummies)
	local function watch(player: Player)
		player.CharacterAdded:Connect(function(character)
			nameplate(player, character)
		end)
		if player.Character then
			task.spawn(nameplate, player, player.Character)
		end
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
end

return ArenaService
