--!nonstrict
-- Small UI toolkit: every screen is built from these so styling stays consistent.
-- (nonstrict: dynamic Instance property assignment does not type-check cleanly in strict mode.)

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Theme = require(script.Parent:WaitForChild("Theme"))

local Components = {}

local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

-- Creates an instance, assigns props (Parent last) and parents children to it.
function Components.make(className: string, props: { [string]: any }?, children: { Instance }?)
	local instance = Instance.new(className)
	local parent = nil
	if props then
		for key, value in props do
			if key == "Parent" then
				parent = value
			else
				instance[key] = value
			end
		end
	end
	if children then
		for _, child in children do
			child.Parent = instance
		end
	end
	if parent then
		instance.Parent = parent
	end
	return instance
end

local make = Components.make

function Components.corner(radius: number?)
	return make("UICorner", { CornerRadius = UDim.new(0, radius or Theme.Radius) })
end

function Components.stroke(color: Color3?, thickness: number?)
	return make("UIStroke", {
		Color = color or Theme.Stroke,
		Thickness = thickness or 2,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

function Components.padding(pixels: number)
	local p = UDim.new(0, pixels)
	return make("UIPadding", { PaddingTop = p, PaddingBottom = p, PaddingLeft = p, PaddingRight = p })
end

local function merge(defaults: { [string]: any }, overrides: { [string]: any }?)
	local result = table.clone(defaults)
	if overrides then
		for key, value in overrides do
			result[key] = value
		end
	end
	return result
end

function Components.label(props: { [string]: any }?)
	return make(
		"TextLabel",
		merge({
			BackgroundTransparency = 1,
			Font = Theme.Font,
			TextColor3 = Theme.Text,
			TextSize = 18,
			TextWrapped = true,
			Size = UDim2.new(1, 0, 0, 24),
		}, props)
	)
end

function Components.panel(props: { [string]: any }?, children: { Instance }?)
	local frame = make("Frame", merge({ BackgroundColor3 = Theme.Panel, BorderSizePixel = 0 }, props), children)
	Components.corner().Parent = frame
	Components.stroke().Parent = frame
	return frame
end

-- Styled button. props: Text, Color, TextColor, TextSize, Size, Position, AnchorPoint, LayoutOrder, Parent, OnClick.
function Components.button(props: { [string]: any })
	local color = props.Color or Theme.PanelLight
	local hover = color:Lerp(Color3.new(1, 1, 1), 0.12)
	local button = make("TextButton", {
		AutoButtonColor = false,
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		Text = props.Text or "",
		Font = Theme.FontBold,
		TextSize = props.TextSize or 26,
		TextColor3 = props.TextColor or Theme.Text,
		Size = props.Size or UDim2.fromOffset(200, 56),
		Position = props.Position or UDim2.new(),
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		LayoutOrder = props.LayoutOrder or 0,
		Name = props.Name or "Button",
	}, {
		Components.corner(14),
		Components.stroke(color:Lerp(Color3.new(0, 0, 0), 0.35), 2),
	})
	local info = TweenInfo.new(0.12)
	button.MouseEnter:Connect(function()
		TweenService:Create(button, info, { BackgroundColor3 = hover }):Play()
	end)
	button.MouseLeave:Connect(function()
		TweenService:Create(button, info, { BackgroundColor3 = color }):Play()
	end)
	if props.OnClick then
		button.Activated:Connect(props.OnClick)
	end
	button.Parent = props.Parent
	return button
end

-- A ScreenGui whose "Root" frame is scaled so layouts authored at Theme.DesignSize fit any screen.
function Components.screen(name: string, displayOrder: number)
	local gui = make("ScreenGui", {
		Name = name,
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = displayOrder,
		Enabled = false,
	})
	local root = make("Frame", {
		Name = "Root",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Parent = gui,
	})
	local scale = make("UIScale", { Parent = root })

	local function fit()
		local camera = Workspace.CurrentCamera
		if camera == nil then
			return
		end
		local viewport = camera.ViewportSize
		local factor = math.clamp(math.min(viewport.X / Theme.DesignSize.X, viewport.Y / Theme.DesignSize.Y), 0.4, 1.6)
		scale.Scale = factor
		root.Size = UDim2.fromScale(1 / factor, 1 / factor)
	end
	fit()
	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(fit)
	if Workspace.CurrentCamera then
		Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	end

	gui.Parent = playerGui
	return gui, root
end

-- Centred modal window with a dimmed backdrop, title and red close button (as in the reference UI).
-- Returns window, content frame and a close function.
function Components.modal(root: Instance, title: string, size: Vector2, onClose: (() -> ())?)
	local backdrop = make("TextButton", {
		Name = "Modal",
		AutoButtonColor = false,
		Text = "",
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.45,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 10,
		Parent = root,
	})
	local window = Components.panel({
		Name = "Window",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(size.X, size.Y),
		ZIndex = 11,
		Parent = backdrop,
	})
	Components.label({
		Text = title,
		Font = Theme.FontBold,
		TextSize = 34,
		Size = UDim2.new(1, -120, 0, 56),
		Position = UDim2.fromOffset(60, 10),
		ZIndex = 12,
		Parent = window,
	})
	local content = make("Frame", {
		Name = "Content",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(24, 76),
		Size = UDim2.new(1, -48, 1, -96),
		ZIndex = 12,
		Parent = window,
	})
	local closed = false
	local function close()
		if closed then
			return
		end
		closed = true
		backdrop:Destroy()
		if onClose then
			onClose()
		end
	end
	Components.button({
		Text = "X",
		Color = Theme.Red,
		TextSize = 24,
		Size = UDim2.fromOffset(48, 44),
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 14),
		Parent = window,
		OnClick = close,
	}).ZIndex =
		13
	return window, content, close
end

-- Caption + value box, as used by the Town and Profile panels.
function Components.statBox(parent: Instance, caption: string, value: string, order: number)
	local box = Components.panel({
		Name = caption,
		BackgroundColor3 = Theme.PanelLight,
		LayoutOrder = order,
		Parent = parent,
	})
	Components.label({
		Name = "Caption",
		Text = caption,
		TextSize = 14,
		TextColor3 = Theme.Muted,
		Size = UDim2.new(1, -16, 0, 18),
		Position = UDim2.fromOffset(8, 6),
		Parent = box,
	})
	Components.label({
		Name = "Value",
		Text = value,
		Font = Theme.FontBold,
		TextSize = 20,
		TextWrapped = false,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Size = UDim2.new(1, -16, 0, 28),
		Position = UDim2.fromOffset(8, 26),
		Parent = box,
	})
	return box
end

-- Confirmation dialogue. onConfirm runs only if the player presses the confirm button.
function Components.confirm(root: Instance, title: string, message: string, confirmText: string, onConfirm: () -> ())
	local _, content, close = Components.modal(root, title, Vector2.new(560, 300))
	Components.label({
		Text = message,
		TextSize = 20,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		Size = UDim2.new(1, 0, 0, 110),
		Parent = content,
	})
	Components.button({
		Text = "Cancel",
		Color = Theme.PanelLight,
		TextSize = 22,
		Size = UDim2.fromOffset(200, 56),
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, 0),
		Parent = content,
		OnClick = close,
	})
	Components.button({
		Text = confirmText,
		Color = Theme.Red,
		TextSize = 22,
		Size = UDim2.fromOffset(240, 56),
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, 0, 1, 0),
		Parent = content,
		OnClick = function()
			close()
			onConfirm()
		end,
	})
end

-- Animated "Loading..." text. Returns the label and a stop function.
function Components.loading(parent: Instance, text: string)
	local label = Components.label({
		Name = "Loading",
		Text = text,
		TextSize = 22,
		TextColor3 = Theme.Muted,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -40, 0, 30),
		Parent = parent,
	})
	local running = true
	task.spawn(function()
		local dots = 0
		while running and label.Parent do
			dots = (dots % 3) + 1
			label.Text = text .. string.rep(".", dots)
			task.wait(0.4)
		end
	end)
	return label, function()
		running = false
		label:Destroy()
	end
end

local toastGui, toastRoot
local toastCount = 0
-- Short notification at the top of the screen. kind: "info" | "success" | "warning" | "error".
function Components.toast(text: string, kind: string?)
	if toastGui == nil then
		toastGui, toastRoot = Components.screen("Notifications", 100)
		toastGui.Enabled = true
		make("UIListLayout", {
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 8),
			SortOrder = Enum.SortOrder.LayoutOrder,
			Parent = toastRoot,
		})
		make("UIPadding", { PaddingTop = UDim.new(0, 24), Parent = toastRoot })
	end
	local colors =
		{ info = Theme.Blue, success = Theme.Green, warning = Theme.Orange, error = Theme.Red, rare = Theme.Gold }
	local accent = colors[kind or "info"] or Theme.Blue
	toastCount += 1
	local toast = Components.panel({
		Size = UDim2.fromOffset(560, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Theme.Panel,
		LayoutOrder = toastCount,
		Parent = toastRoot,
	})
	toast:FindFirstChildOfClass("UIStroke").Color = accent
	Components.padding(12).Parent = toast
	Components.label({
		Text = text,
		TextSize = 18,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
		Parent = toast,
	})
	task.delay(4, function()
		toast:Destroy()
	end)
end

return Components
