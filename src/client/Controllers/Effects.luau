--!nonstrict
-- Visual effects for combat, drawn locally on every client from the server's CombatFx events:
-- a distinct shape per power style, coloured by the power, caster arm motion, damage numbers and
-- a little camera shake for big hits. Purely cosmetic: no gameplay is decided here.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Powers = require(Shared:WaitForChild("Config"):WaitForChild("Powers"))
local Rarities = require(Shared:WaitForChild("Config"):WaitForChild("Rarities"))

local State = require(script.Parent:WaitForChild("State"))

local player = Players.LocalPlayer

local Effects = {}

local folder: Folder
local originalC0: { [Motor6D]: CFrame } = setmetatable({}, { __mode = "k" }) :: any

local function rgb(t)
	return Color3.fromRGB(t[1], t[2], t[3])
end

local function neon(props): BasePart
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	for key, value in props do
		p[key] = value
	end
	p.Parent = folder
	return p
end

local function fade(part: BasePart, seconds: number, goal, style)
	goal = goal or {}
	goal.Transparency = 1
	TweenService:Create(part, TweenInfo.new(seconds, style or Enum.EasingStyle.Quad), goal):Play()
	Debris:AddItem(part, seconds + 0.05)
end

local function ground(position: Vector3): Vector3
	return Vector3.new(position.X, position.Y - 2.6, position.Z)
end

-- Shapes ---------------------------------------------------------------------------------------------

local function burstSphere(center: Vector3, radius: number, color: Color3, seconds: number)
	local ball = neon({
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * 2,
		CFrame = CFrame.new(center),
		Color = color,
		Transparency = 0.15,
	})
	fade(ball, seconds, { Size = Vector3.one * radius * 2 })
end

local function disc(center: Vector3, radius: number, color: Color3, seconds: number, linger: number?)
	local d = neon({
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.4, 2, 2),
		CFrame = CFrame.new(ground(center) + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = color,
		Transparency = 0.2,
	})
	TweenService:Create(d, TweenInfo.new(seconds * 0.4), { Size = Vector3.new(0.4, radius * 2, radius * 2) }):Play()
	task.delay(linger or 0, function()
		fade(d, seconds)
	end)
end

local function column(base: Vector3, height: number, width: number, color: Color3, seconds: number)
	local c = neon({
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(height, width, width),
		CFrame = CFrame.new(base + Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = color,
		Transparency = 0.1,
	})
	fade(c, seconds, { Size = Vector3.new(height, width * 0.2, width * 0.2) })
end

local function beam(origin: Vector3, direction: Vector3, length: number, width: number, color: Color3, accent: Color3)
	local center = origin + direction * (length / 2)
	local cf = CFrame.lookAt(center, center + direction)
	local outer = neon({ Size = Vector3.new(width, width, length), CFrame = cf, Color = color, Transparency = 0.2 })
	local inner = neon({ Size = Vector3.new(width * 0.4, width * 0.4, length), CFrame = cf, Color = accent })
	fade(outer, 0.5, { Size = Vector3.new(width * 1.6, width * 1.6, length) })
	fade(inner, 0.35)
end

local function projectile(origin: Vector3, target: Vector3, style: string, size: number, color: Color3, accent: Color3)
	local distance = (target - origin).Magnitude
	local seconds = math.clamp(distance / 200, 0.08, 0.5)
	local direction = if distance > 0.01 then (target - origin).Unit else Vector3.zAxis
	local shapes = {}
	if style == "Shards" then
		for i = -1, 1 do
			local offset = Vector3.new(direction.Z, 0, -direction.X) * i * 2
			table.insert(
				shapes,
				neon({
					Size = Vector3.new(0.5, 0.5, size * 2),
					CFrame = CFrame.lookAt(origin + offset, origin + offset + direction),
					Color = color,
				})
			)
		end
	elseif style == "Wheel" then
		table.insert(
			shapes,
			neon({
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(0.8, size * 1.6, size * 1.6),
				CFrame = CFrame.lookAt(origin, origin + direction) * CFrame.Angles(0, math.rad(90), 0),
				Color = color,
			})
		)
	elseif style == "Crescent" then
		table.insert(
			shapes,
			neon({
				Size = Vector3.new(size * 1.6, 0.4, 1.2),
				CFrame = CFrame.lookAt(origin, origin + direction),
				Color = color,
			})
		)
	else -- Bolt
		local ball = neon({
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * size * 1.4,
			CFrame = CFrame.new(origin),
			Color = color,
		})
		local a0 = Instance.new("Attachment")
		a0.Position = Vector3.new(0, size * 0.4, 0)
		a0.Parent = ball
		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(0, -size * 0.4, 0)
		a1.Parent = ball
		local trail = Instance.new("Trail")
		trail.Attachment0 = a0
		trail.Attachment1 = a1
		trail.Color = ColorSequence.new(accent, color)
		trail.Transparency = NumberSequence.new(0.2, 1)
		trail.Lifetime = 0.25
		trail.LightEmission = 1
		trail.Parent = ball
		table.insert(shapes, ball)
	end
	for _, shape in shapes do
		local goal = shape.CFrame + (target - origin)
		if style == "Wheel" then
			goal = goal * CFrame.Angles(math.rad(720), 0, 0)
		end
		TweenService:Create(shape, TweenInfo.new(seconds, Enum.EasingStyle.Linear), { CFrame = goal }):Play()
		task.delay(seconds, function()
			fade(shape, 0.15)
		end)
	end
	task.delay(seconds, function()
		burstSphere(target, size * 2.5, accent, 0.3)
	end)
end

local function fan(origin: Vector3, direction: Vector3, range: number, arc: number, color: Color3, accent: Color3)
	local blades = 7
	for i = 0, blades - 1 do
		local angle = math.rad(-arc / 2 + arc * i / (blades - 1))
		local d = CFrame.fromAxisAngle(Vector3.yAxis, angle):VectorToWorldSpace(direction)
		local center = origin + d * (range / 2)
		local blade = neon({
			Size = Vector3.new(0.3, 0.3, range),
			CFrame = CFrame.lookAt(center, center + d),
			Color = if i % 2 == 0 then color else accent,
			Transparency = 0.1,
		})
		fade(blade, 0.28, { Size = Vector3.new(0.05, 0.05, range * 1.1) })
	end
end

local function afterimages(origin: Vector3, direction: Vector3, range: number, color: Color3)
	for i = 0, 5 do
		local position = origin + direction * (range * i / 5)
		local ghost = neon({
			Size = Vector3.new(2, 5, 1),
			CFrame = CFrame.lookAt(position, position + direction),
			Color = color,
			Transparency = 0.35 + i * 0.05,
		})
		task.delay(i * 0.03, function()
			fade(ghost, 0.35)
		end)
	end
end

-- Caster motion (procedural, R15) --------------------------------------------------------------------

local POSES = {
	Punch = { Right = CFrame.Angles(math.rad(90), 0, 0), Left = nil },
	Thrust = { Right = CFrame.Angles(math.rad(90), 0, 0), Left = nil },
	Swing = { Right = CFrame.Angles(math.rad(60), 0, math.rad(-70)), Left = nil },
	Cast = { Right = CFrame.Angles(math.rad(80), 0, 0), Left = CFrame.Angles(math.rad(80), 0, 0) },
	Slam = { Right = CFrame.Angles(math.rad(160), 0, 0), Left = CFrame.Angles(math.rad(160), 0, 0) },
	Dash = { Right = CFrame.Angles(math.rad(-40), 0, 0), Left = CFrame.Angles(math.rad(-40), 0, 0) },
}

local function pose(character: Model?, name: string)
	local spec = POSES[name]
	if character == nil or spec == nil then
		return
	end
	for side, rotation in { Right = spec.Right, Left = spec.Left } do
		local arm = character:FindFirstChild(`{side}UpperArm`)
		local motor = arm and arm:FindFirstChild(`{side}Shoulder`)
		if rotation and motor and motor:IsA("Motor6D") then
			local base = originalC0[motor] or motor.C0
			originalC0[motor] = base
			local out = TweenService:Create(motor, TweenInfo.new(0.08), { C0 = base * rotation })
			out:Play()
			task.delay(0.25, function()
				if motor.Parent then
					TweenService:Create(motor, TweenInfo.new(0.2), { C0 = base }):Play()
				end
			end)
		end
	end
end

-- Damage numbers and shake ---------------------------------------------------------------------------

local function damageNumber(position: Vector3, amount: number, color: Color3)
	local anchor =
		neon({ Size = Vector3.one * 0.1, CFrame = CFrame.new(position + Vector3.new(0, 3, 0)), Transparency = 1 })
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(120, 50)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.Text = if amount > 0 then tostring(amount) else "DODGED"
	label.TextColor3 = if amount > 0 then color else Color3.fromRGB(180, 180, 200)
	label.TextStrokeTransparency = 0.2
	label.Parent = gui
	gui.Parent = anchor
	TweenService:Create(anchor, TweenInfo.new(0.8), { CFrame = anchor.CFrame + Vector3.new(0, 4, 0) }):Play()
	TweenService:Create(label, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		TextTransparency = 1,
		TextStrokeTransparency = 1,
	}):Play()
	Debris:AddItem(anchor, 0.9)
end

local function shake(strength: number)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid == nil then
		return
	end
	task.spawn(function()
		for i = 1, 8 do
			local s = strength * (1 - i / 8)
			humanoid.CameraOffset = Vector3.new((math.random() - 0.5) * s, (math.random() - 0.5) * s, 0)
			task.wait(0.03)
		end
		humanoid.CameraOffset = Vector3.zero
	end)
end

local function nearLocal(position: Vector3, distance: number): boolean
	local character = player.Character
	local r = character and character:FindFirstChild("HumanoidRootPart")
	return r ~= nil and (r.Position - position).Magnitude < distance
end

-- Event ----------------------------------------------------------------------------------------------

local function onFx(data)
	local caster = Players:GetPlayerByUserId(data.UserId)
	local character = caster and caster.Character
	if data.Type == "Dodge" then
		local r = character and character:FindFirstChild("HumanoidRootPart")
		if r then
			afterimages(r.Position, -r.CFrame.LookVector, 6, Color3.fromRGB(200, 220, 255))
		end
		return
	end
	local origin: Vector3 = data.Origin
	local direction: Vector3 = data.Aim
	if data.Type == "Basic" then
		pose(character, "Punch")
		fan(origin, direction, 8, 70, Color3.fromRGB(240, 240, 255), Color3.fromRGB(180, 200, 255))
		for _, hit in data.Hits do
			damageNumber(hit.Position, hit.Damage, Color3.fromRGB(255, 255, 255))
		end
		return
	end
	local power = Powers.ById[data.PowerId]
	if power == nil then
		return
	end
	local fx = power.Effect
	local color, accent = rgb(fx.Color), rgb(fx.Accent)
	local rank = Rarities.ById[power.Rarity].Rank
	pose(character, power.Animation)
	local style = fx.Style
	if style == "Bolt" or style == "Shards" or style == "Wheel" or style == "Crescent" then
		local target = origin + direction * power.Range
		if not power.Pierce and data.Hits[1] then
			target = data.Hits[1].Position
		end
		projectile(origin, target, style, fx.Size, color, accent)
	elseif style == "Beam" then
		beam(origin, direction, power.Range, fx.Size, color, accent)
	elseif style == "Trail" then
		afterimages(origin, direction, power.Range, color)
	elseif style == "Slash" or style == "Wave" or style == "Spark" then
		fan(origin, direction, power.Range, power.Arc or 90, color, accent)
		if style == "Wave" then
			disc(origin + direction * power.Range * 0.5, power.Range * 0.6, color, 0.5)
		elseif style == "Spark" then
			burstSphere(origin + direction * power.Range * 0.7, 4, accent, 0.25)
		end
	elseif style == "Nova" or style == "Domain" or style == "Pillar" or style == "Galaxy" then
		local radius = power.Radius or fx.Size
		burstSphere(origin, radius, color, 0.45)
		if style == "Domain" or style == "Galaxy" then
			disc(origin, radius, accent, 0.7, 0.5)
		end
		if style == "Pillar" or style == "Galaxy" then
			column(ground(origin), 60, 8, accent, 0.8)
		end
		if style == "Galaxy" then
			for i = 1, 8 do
				local angle = i / 8 * math.pi * 2
				local position = origin + Vector3.new(math.cos(angle), 0.3, math.sin(angle)) * radius * 0.7
				burstSphere(position, 4, if i % 2 == 0 then color else accent, 0.6)
			end
		end
	elseif style == "Strike" or style == "Shatter" then
		local center: Vector3 = data.Center or (origin + direction * power.Range)
		column(ground(center), 80, 3 + rank, accent, 0.4)
		task.delay(0.08, function()
			burstSphere(center, power.Radius or fx.Size, color, 0.45)
			disc(center, power.Radius or fx.Size, color, 0.5)
		end)
		if style == "Shatter" then
			for i = 1, 10 do
				local angle = i / 10 * math.pi * 2
				local shard = neon({
					Size = Vector3.new(1, 3, 1),
					CFrame = CFrame.new(center),
					Color = if i % 2 == 0 then color else accent,
				})
				fade(shard, 0.6, {
					CFrame = CFrame.new(
						center + Vector3.new(math.cos(angle), 0.4, math.sin(angle)) * (power.Radius or 20)
					) * CFrame.Angles(angle, angle, 0),
				})
			end
		end
	end
	for _, hit in data.Hits do
		damageNumber(hit.Position, hit.Damage, color)
	end
	if rank >= 4 and nearLocal(origin, 60) then
		shake(0.4 + (rank - 4) * 0.25)
	end
end

function Effects.Init()
	folder = Instance.new("Folder")
	folder.Name = "LocalEffects"
	folder.Parent = Workspace
	State.Event(Net.Events.CombatFx):Connect(function(data)
		local ok, err = pcall(onFx, data)
		if not ok then
			warn(`[Effects] {err}`)
		end
	end)
end

return Effects
