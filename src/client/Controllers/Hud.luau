--!nonstrict
-- Always-on HUD: currencies and level, menu buttons, round timer, objective line, killfeed, and the
-- VIP chat tag. Windows are opened through the callbacks passed to Init.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Net = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net"))

local UI = script.Parent.Parent:WaitForChild("UI")
local Components = require(UI:WaitForChild("Components"))
local State = require(script.Parent:WaitForChild("State"))
local Theme = require(UI:WaitForChild("Theme"))

local make = Components.make

local Hud = {}

local root
local values = {}
local xpFill, levelLabel, roundLabel, leaderLabel, objectiveFrame, objectiveLabel, boostLabel, testLabel
local dailyDot
local feed

local function short(n: number): string
	if n >= 1e6 then
		return string.format("%.1fM", n / 1e6)
	elseif n >= 1e4 then
		return string.format("%.1fK", n / 1e3)
	end
	return tostring(n)
end

local function pill(parent, order, color, glyph, name)
	local frame = Components.panel({
		Name = name,
		Size = UDim2.fromOffset(150, 40),
		BackgroundColor3 = Theme.Panel,
		LayoutOrder = order,
		Parent = parent,
	})
	local badge = make("Frame", {
		Size = UDim2.fromOffset(30, 30),
		Position = UDim2.fromOffset(5, 5),
		BackgroundColor3 = color,
		Parent = frame,
	})
	Components.corner(15).Parent = badge
	Components.label({
		Text = glyph,
		Font = Theme.FontBlack,
		TextSize = 16,
		TextColor3 = Theme.TextDark,
		Size = UDim2.fromScale(1, 1),
		Parent = badge,
	})
	values[name] = Components.label({
		Text = "0",
		Font = Theme.FontBlack,
		TextSize = 20,
		TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.fromOffset(42, 0),
		Size = UDim2.new(1, -46, 1, 0),
		Parent = frame,
	})
end

local function bump(label)
	label.TextSize = 24
	TweenService:Create(label, TweenInfo.new(0.25, Enum.EasingStyle.Back), { TextSize = 20 }):Play()
end

local function render(s)
	for _, key in { "Coins", "Shards", "RollTokens" } do
		local text = short(s[key])
		if values[key].Text ~= text then
			values[key].Text = text
			bump(values[key])
		end
	end
	levelLabel.Text = `LV {s.Level}` .. (if s.Rebirths > 0 then ` · R{s.Rebirths}` else "")
	TweenService:Create(xpFill, TweenInfo.new(0.3), { Size = UDim2.fromScale(math.clamp(s.XP / s.XPNext, 0, 1), 1) })
		:Play()
	dailyDot.Visible = s.Daily.CanClaim
	local boostLeft = s.BoostUntil - s.ServerTime
	boostLabel.Visible = boostLeft > 0
	testLabel.Visible = not s.Persistent
end

local function menuButton(parent, order, text, color, onClick)
	return Components.button({
		Text = text,
		Color = color,
		TextSize = 18,
		Size = UDim2.fromOffset(120, 46),
		LayoutOrder = order,
		Parent = parent,
		OnClick = onClick,
	})
end

local function formatTime(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

local function killfeed(killer, victim, powerName)
	local text = if killer
		then `{killer}  ⚔  {victim}` .. (if powerName then `  ({powerName})` else "")
		else `{victim} was defeated`
	local entry = Components.panel({
		Size = UDim2.fromOffset(300, 30),
		BackgroundColor3 = Theme.Panel,
		BackgroundTransparency = 0.25,
		Parent = feed,
	})
	Components.label({
		Text = text,
		TextSize = 15,
		Font = Theme.FontBold,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Size = UDim2.new(1, -16, 1, 0),
		Position = UDim2.fromOffset(8, 0),
		Parent = entry,
	})
	task.delay(6, function()
		entry:Destroy()
	end)
end

function Hud.Root()
	return root
end

-- Shows (or hides, with nil) the objective line under the round timer.
function Hud.SetObjective(text: string?)
	objectiveFrame.Visible = text ~= nil
	if text then
		objectiveLabel.Text = text
	end
end

function Hud.Init(windows)
	local gui
	gui, root = Components.screen("Hud", 5)
	gui.Enabled = true

	-- Currencies and level (top left).
	local top = make("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(16, 14),
		Size = UDim2.fromOffset(500, 40),
		Parent = root,
	})
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = top,
	})
	pill(top, 1, Theme.Coin, "C", "Coins")
	pill(top, 2, Theme.Shard, "S", "Shards")
	pill(top, 3, Theme.Token, "T", "RollTokens")

	local level = Components.panel({
		Position = UDim2.fromOffset(16, 60),
		Size = UDim2.fromOffset(466, 26),
		BackgroundColor3 = Theme.Panel,
		Parent = root,
	})
	local bar = make("Frame", {
		Position = UDim2.fromOffset(96, 7),
		Size = UDim2.new(1, -106, 0, 12),
		BackgroundColor3 = Theme.Background,
		Parent = level,
	})
	Components.corner(6).Parent = bar
	xpFill = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Theme.Accent, Parent = bar })
	Components.corner(6).Parent = xpFill
	make("UIGradient", { Color = ColorSequence.new(Theme.Accent, Theme.Cyan), Parent = xpFill })
	levelLabel = Components.label({
		Text = "LV 1",
		Font = Theme.FontBlack,
		TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.fromOffset(10, 0),
		Size = UDim2.fromOffset(86, 26),
		Parent = level,
	})
	boostLabel = Components.label({
		Text = "2x COINS ACTIVE",
		Font = Theme.FontBlack,
		TextSize = 14,
		TextColor3 = Theme.Coin,
		TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.fromOffset(18, 90),
		Size = UDim2.fromOffset(200, 18),
		Visible = false,
		Parent = root,
	})
	testLabel = Components.label({
		Text = "Studio test mode: progress is not saved",
		TextSize = 13,
		TextColor3 = Theme.Orange,
		TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.fromOffset(18, 108),
		Size = UDim2.fromOffset(320, 18),
		Visible = false,
		Parent = root,
	})

	-- Menu (left).
	local menu = make("Frame", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 16, 0.5, 0),
		Size = UDim2.fromOffset(120, 300),
		Parent = root,
	})
	make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = menu })
	menuButton(menu, 1, "ROLL", Theme.Gold, windows.Roll).TextColor3 = Theme.TextDark
	menuButton(menu, 2, "POWERS", Theme.Accent, windows.Inventory)
	menuButton(menu, 3, "SHOP", Theme.Blue, windows.Shop)
	local daily = menuButton(menu, 4, "DAILY", Theme.Green, windows.Daily)
	menuButton(menu, 5, "PROFILE", Theme.PanelLight, windows.Profile)
	dailyDot = make("Frame", {
		Size = UDim2.fromOffset(16, 16),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -4, 0, 4),
		BackgroundColor3 = Theme.Red,
		Visible = false,
		Parent = daily,
	})
	Components.corner(8).Parent = dailyDot

	-- Round timer and objective (top centre).
	local round = Components.panel({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 14),
		Size = UDim2.fromOffset(300, 54),
		BackgroundColor3 = Theme.Panel,
		Parent = root,
	})
	roundLabel = Components.label({
		Text = "",
		Font = Theme.FontBlack,
		TextSize = 20,
		Position = UDim2.fromOffset(0, 4),
		Size = UDim2.new(1, 0, 0, 26),
		Parent = round,
	})
	leaderLabel = Components.label({
		Text = "",
		TextSize = 14,
		TextColor3 = Theme.Muted,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.fromOffset(8, 28),
		Size = UDim2.new(1, -16, 0, 20),
		Parent = round,
	})
	objectiveFrame = Components.panel({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 76),
		Size = UDim2.fromOffset(520, 40),
		BackgroundColor3 = Theme.Panel,
		Visible = false,
		Parent = root,
	})
	objectiveFrame:FindFirstChildOfClass("UIStroke").Color = Theme.Gold
	objectiveLabel = Components.label({
		Text = "",
		Font = Theme.FontBold,
		TextSize = 17,
		TextColor3 = Theme.Gold,
		Size = UDim2.new(1, -20, 1, 0),
		Position = UDim2.fromOffset(10, 0),
		Parent = objectiveFrame,
	})

	-- Killfeed (top right).
	feed = make("Frame", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -16, 0, 14),
		Size = UDim2.fromOffset(300, 200),
		Parent = root,
	})
	make("UIListLayout", {
		Padding = UDim.new(0, 4),
		HorizontalAlignment = Enum.HorizontalAlignment.Right,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = feed,
	})

	State.Changed:Connect(render)
	if State.Snapshot then
		render(State.Snapshot)
	end
	State.Event(Net.Events.Notify):Connect(function(text, kind)
		Components.toast(text, kind)
	end)
	State.Event(Net.Events.Killfeed):Connect(killfeed)

	task.spawn(function()
		while true do
			local ends = Workspace:GetAttribute("RoundEndsAt")
			local stateName = Workspace:GetAttribute("RoundState")
			if ends then
				local left = ends - Workspace:GetServerTimeNow()
				roundLabel.Text = if stateName == "Fight"
					then `ROUND  {formatTime(left)}`
					else `NEXT ROUND IN {formatTime(left)}`
				local leader = Workspace:GetAttribute("RoundLeader")
				leaderLabel.Text = if leader and leader ~= "" then `Leader: {leader}` else "Most kills wins the round"
			end
			task.wait(0.25)
		end
	end)

	-- VIP chat tag.
	TextChatService.OnIncomingMessage = function(message)
		local properties = Instance.new("TextChatMessageProperties")
		local source = message.TextSource
		local sender = source and Players:GetPlayerByUserId(source.UserId)
		if sender and sender:GetAttribute("VIP") then
			properties.PrefixText = `<font color="#FFC446">[VIP]</font> {message.PrefixText}`
		end
		return properties
	end
end

return Hud
