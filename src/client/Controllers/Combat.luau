--!nonstrict
-- Combat input and the ability bar. Keyboard/mouse: click = basic attack, 1-4 = powers, Q = dodge.
-- Touch: on-screen ATTACK and DODGE buttons, tap a power on the bar. Gamepad: R2, X/Y/B/A, L2.
-- The client sends only intents and an aim direction; cooldowns shown here mirror the server's.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatRules = require(Shared:WaitForChild("CombatRules"))
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("Game"))
local Net = require(Shared:WaitForChild("Net"))
local Powers = require(Shared:WaitForChild("Config"):WaitForChild("Powers"))

local UI = script.Parent.Parent:WaitForChild("UI")
local Components = require(UI:WaitForChild("Components"))
local PowerCard = require(UI:WaitForChild("PowerCard"))
local State = require(script.Parent:WaitForChild("State"))
local Theme = require(UI:WaitForChild("Theme"))

local make = Components.make
local player = Players.LocalPlayer
local Combat = GameConfig.Combat

local CombatController = {}

local bar
local slotsUi = {} -- [slot] = { frame, shade, powerId }
local lastUsed = {} -- [key] = os.clock()
local lastLobbyWarning = 0
local usedHooks = {}

local function root(): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid == nil or humanoid.Health <= 0 then
		return nil
	end
	return character:FindFirstChild("HumanoidRootPart")
end

-- Aim direction and distance: towards the mouse on desktop, along the camera on touch/gamepad.
local function aim(): (Vector3?, number?)
	local r = root()
	if r == nil then
		return nil, nil
	end
	local camera = Workspace.CurrentCamera
	if UserInputService.MouseEnabled and not UserInputService.TouchEnabled then
		local mouse = UserInputService:GetMouseLocation()
		local ray = camera:ViewportPointToRay(mouse.X, mouse.Y)
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { player.Character }
		local hit = Workspace:Raycast(ray.Origin, ray.Direction * 500, params)
		local point = if hit then hit.Position else ray.Origin + ray.Direction * 120
		local flat = Vector3.new(point.X - r.Position.X, 0, point.Z - r.Position.Z)
		if flat.Magnitude > 1 then
			return flat.Unit, flat.Magnitude
		end
	end
	local look = camera.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 0.05 then
		flat = r.CFrame.LookVector
	end
	return flat.Unit, nil
end

local function blocked(r: BasePart, quiet: boolean?): boolean
	if CombatRules.inLobby(r.Position) then
		if not quiet and os.clock() - lastLobbyWarning > 3 then
			lastLobbyWarning = os.clock()
			Components.toast("No fighting in the safe zone. Cross the bridge to the arena!", "warning")
		end
		return true
	end
	return false
end

local function face(r: BasePart, direction: Vector3)
	r.CFrame = CFrame.lookAt(r.Position, r.Position + direction)
end

local function lunge(r: BasePart, direction: Vector3, distance: number, seconds: number)
	local attachment = Instance.new("Attachment")
	attachment.Parent = r
	local mover = Instance.new("LinearVelocity")
	mover.Attachment0 = attachment
	mover.MaxForce = 1e6
	mover.VectorVelocity = direction * (distance / seconds)
	mover.RelativeTo = Enum.ActuatorRelativeTo.World
	mover.Parent = r
	task.delay(seconds, function()
		mover:Destroy()
		attachment:Destroy()
	end)
end

local function basic()
	local r = root()
	if r == nil or blocked(r, true) then
		return
	end
	local now = os.clock()
	if not CombatRules.ready(lastUsed.Basic, Combat.Basic.Cooldown, now) then
		return
	end
	local direction = aim()
	if direction == nil then
		return
	end
	lastUsed.Basic = now
	face(r, direction)
	State.Fire(Net.ClientEvents.Action, "Basic", direction)
end

local function useSlot(slot: number)
	local s = State.Snapshot
	local r = root()
	if s == nil or r == nil or blocked(r) then
		return
	end
	local powerId = s.Equipped[slot]
	local power = powerId and Powers.ById[powerId]
	if power == nil then
		return
	end
	local now = os.clock()
	if not CombatRules.ready(lastUsed[power.Id], power.Cooldown, now) then
		return
	end
	local direction, distance = aim()
	if direction == nil then
		return
	end
	lastUsed[power.Id] = now
	face(r, direction)
	State.Fire(Net.ClientEvents.Action, "Ability", slot, direction, distance)
	if power.Kind == "Dash" then
		lunge(r, direction, power.Range, 0.2)
	end
	for _, hook in usedHooks do
		task.spawn(hook, power.Id)
	end
end

local function dodge()
	local r = root()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if r == nil or humanoid == nil then
		return
	end
	local now = os.clock()
	if not CombatRules.ready(lastUsed.Dodge, Combat.Dodge.Cooldown, now) then
		return
	end
	lastUsed.Dodge = now
	local direction = humanoid.MoveDirection
	if direction.Magnitude < 0.1 then
		direction = -r.CFrame.LookVector
	end
	direction = Vector3.new(direction.X, 0, direction.Z).Unit
	State.Fire(Net.ClientEvents.Action, "Dodge")
	lunge(r, direction, Combat.Dodge.Distance, 0.18)
end

-- Runs (powerId) when the local player uses a power (used by the tutorial).
function CombatController.OnUsed(hook)
	table.insert(usedHooks, hook)
end

local function renderBar()
	local s = State.Snapshot
	for _, child in bar:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	table.clear(slotsUi)
	if s == nil then
		return
	end
	for slot = 1, s.Slots do
		local powerId = s.Equipped[slot]
		local frame = make("TextButton", {
			Text = "",
			AutoButtonColor = false,
			Size = UDim2.fromOffset(84, 84),
			BackgroundColor3 = Theme.Panel,
			LayoutOrder = slot,
			Parent = bar,
		})
		Components.corner(14).Parent = frame
		Components.stroke(if powerId then PowerCard.color(Powers.ById[powerId].Rarity) else Theme.Stroke, 2).Parent =
			frame
		if powerId then
			local icon = PowerCard.icon(frame, powerId, 64)
			icon.AnchorPoint = Vector2.new(0.5, 0.5)
			icon.Position = UDim2.fromScale(0.5, 0.5)
		else
			Components.label({
				Text = "+",
				TextSize = 30,
				TextColor3 = Theme.Muted,
				Size = UDim2.fromScale(1, 1),
				Parent = frame,
			})
		end
		Components.label({
			Text = tostring(slot),
			Font = Theme.FontBlack,
			TextSize = 14,
			TextColor3 = Theme.Text,
			TextStrokeTransparency = 0.3,
			Position = UDim2.fromOffset(6, 4),
			Size = UDim2.fromOffset(14, 14),
			ZIndex = 3,
			Parent = frame,
		})
		local shade = make("Frame", {
			Name = "Cooldown",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(0, 1),
			Size = UDim2.fromScale(1, 0),
			BackgroundColor3 = Color3.new(0, 0, 0),
			BackgroundTransparency = 0.35,
			ZIndex = 2,
			Parent = frame,
		})
		Components.corner(14).Parent = shade
		frame.Activated:Connect(function()
			useSlot(slot)
		end)
		slotsUi[slot] = { frame = frame, shade = shade, powerId = powerId }
	end
end

local function touchButton(parent, text, color, size, position, onPress)
	local button = Components.button({
		Text = text,
		Color = color,
		TextSize = 20,
		Size = UDim2.fromOffset(size, size),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = position,
		Parent = parent,
	})
	button:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(1, 0)
	button.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch then
			onPress()
		end
	end)
	return button
end

function CombatController.Init(hudRoot)
	bar = make("Frame", {
		Name = "AbilityBar",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -18),
		Size = UDim2.fromOffset(4 * 92, 84),
		Parent = hudRoot,
	})
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Padding = UDim.new(0, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = bar,
	})
	State.Changed:Connect(renderBar)
	renderBar()

	if UserInputService.TouchEnabled then
		local pad = make("Frame", {
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -30, 1, -150),
			Size = UDim2.fromOffset(220, 200),
			Parent = hudRoot,
		})
		touchButton(pad, "ATTACK", Theme.Red, 110, UDim2.fromScale(0.62, 0.6), basic)
		touchButton(pad, "DODGE", Theme.Blue, 70, UDim2.fromScale(0.15, 0.85), dodge)
	end

	ContextActionService:BindAction("ARA_Basic", function(_, inputState)
		if inputState == Enum.UserInputState.Begin then
			basic()
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.ButtonR2)
	ContextActionService:BindAction("ARA_Dodge", function(_, inputState)
		if inputState == Enum.UserInputState.Begin then
			dodge()
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.Q, Enum.KeyCode.ButtonL2)
	local keys = {
		{ Enum.KeyCode.One, Enum.KeyCode.ButtonX },
		{ Enum.KeyCode.Two, Enum.KeyCode.ButtonY },
		{ Enum.KeyCode.Three, Enum.KeyCode.ButtonB },
		{ Enum.KeyCode.Four, Enum.KeyCode.DPadUp },
	}
	for slot, codes in keys do
		ContextActionService:BindAction(`ARA_Slot{slot}`, function(_, inputState)
			if inputState == Enum.UserInputState.Begin then
				useSlot(slot)
			end
			return Enum.ContextActionResult.Sink
		end, false, table.unpack(codes))
	end
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			basic()
		end
	end)

	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		for _, ui in slotsUi do
			local power = ui.powerId and Powers.ById[ui.powerId]
			if power then
				local used = lastUsed[power.Id]
				local left = if used then math.max(0, power.Cooldown - (now - used)) else 0
				ui.shade.Size = UDim2.fromScale(1, left / power.Cooldown)
			end
		end
	end)
end

return CombatController
