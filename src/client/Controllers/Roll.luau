--!nonstrict
-- The roll window: roll buttons, the spinning reel and rarity reveal, exact odds, pity progress,
-- milestones and history. The reel is decoration: the result is decided by the server before the
-- animation starts, and the reel always stops on it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("Game"))
local Net = require(Shared:WaitForChild("Net"))
local Powers = require(Shared:WaitForChild("Config"):WaitForChild("Powers"))
local Rarities = require(Shared:WaitForChild("Config"):WaitForChild("Rarities"))
local Rng = require(Shared:WaitForChild("Rng"))

local UI = script.Parent.Parent:WaitForChild("UI")
local Components = require(UI:WaitForChild("Components"))
local PowerCard = require(UI:WaitForChild("PowerCard"))
local State = require(script.Parent:WaitForChild("State"))
local Theme = require(UI:WaitForChild("Theme"))

local make = Components.make
local RollConfig = GameConfig.Roll

local Roll = {}

local hudRoot
local window -- { stage, side, buttons, rolling, auto, fast, close }
local cosmeticRandom = Random.new()

local function clear(frame)
	for _, child in frame:GetChildren() do
		if
			not child:IsA("UIListLayout")
			and not child:IsA("UIPadding")
			and not child:IsA("UICorner")
			and not child:IsA("UIStroke")
		then
			child:Destroy()
		end
	end
end

local function tween(object, seconds, props, style)
	local t = TweenService:Create(object, TweenInfo.new(seconds, style or Enum.EasingStyle.Quad), props)
	t:Play()
	return t
end

-- A large card for the reveal stage.
local function bigCard(parent, powerId, extra)
	local power = Powers.ById[powerId]
	local color = PowerCard.color(power.Rarity)
	local card = Components.panel({
		Name = "Card",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(250, 300),
		BackgroundColor3 = Theme.Background,
		Parent = parent,
	})
	card:FindFirstChildOfClass("UIStroke").Color = color
	card:FindFirstChildOfClass("UIStroke").Thickness = 3
	local icon = PowerCard.icon(card, powerId, 150)
	icon.AnchorPoint = Vector2.new(0.5, 0)
	icon.Position = UDim2.new(0.5, 0, 0, 22)
	Components.label({
		Text = power.Name,
		Font = Theme.FontBlack,
		TextSize = 24,
		Position = UDim2.fromOffset(10, 184),
		Size = UDim2.new(1, -20, 0, 30),
		Parent = card,
	})
	Components.label({
		Text = string.upper(PowerCard.rarityName(power.Rarity)),
		Font = Theme.FontBlack,
		TextSize = 18,
		TextColor3 = color,
		Position = UDim2.fromOffset(10, 214),
		Size = UDim2.new(1, -20, 0, 24),
		Parent = card,
	})
	if extra then
		Components.label({
			Text = extra,
			Font = Theme.FontBold,
			TextSize = 15,
			TextColor3 = Theme.Muted,
			Position = UDim2.fromOffset(10, 244),
			Size = UDim2.new(1, -20, 0, 44),
			Parent = card,
		})
	end
	return card
end

local function randomPowerId(): string
	local rarity = Rng.rollRarity(function(min, max)
		return cosmeticRandom:NextInteger(min, max)
	end)
	local pool = Powers.ByRarity[rarity.Id]
	return pool[cosmeticRandom:NextInteger(1, #pool)].Id
end

-- Burst of rays behind the revealed card, coloured by rarity; bigger for rarer results.
local function flash(stage, rarityId)
	local rank = Rarities.ById[rarityId].Rank
	local color = PowerCard.color(rarityId)
	local glow = make("Frame", {
		Name = "Glow",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(60, 60),
		BackgroundColor3 = color,
		BackgroundTransparency = 0.2,
		ZIndex = 0,
		Parent = stage,
	})
	Components.corner(999).Parent = glow
	local size = 220 + rank * 70
	tween(glow, 0.45, { Size = UDim2.fromOffset(size, size), BackgroundTransparency = 0.75 }, Enum.EasingStyle.Back)
	for i = 1, 4 + rank * 2 do
		local ray = make("Frame", {
			Name = "Ray",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(8, 10),
			Rotation = i * (360 / (4 + rank * 2)),
			BackgroundColor3 = color:Lerp(Color3.new(1, 1, 1), 0.3),
			BackgroundTransparency = 0.3,
			BorderSizePixel = 0,
			ZIndex = 0,
			Parent = stage,
		})
		tween(ray, 0.5, { Size = UDim2.fromOffset(6, size * 1.3), BackgroundTransparency = 0.85 })
	end
	if rarityId == "Celestial" or rarityId == "Mythical" then
		local gradient = make("UIGradient", {
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 90, 140)),
				ColorSequenceKeypoint.new(0.5, Color3.fromRGB(120, 255, 240)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 120, 255)),
			}),
			Parent = glow,
		})
		tween(gradient, 3, { Rotation = 360 }, Enum.EasingStyle.Linear)
	end
end

-- Spins the reel and stops on `result`. Rarer results spin longer (suspense).
local function reveal(stage, result, fast)
	clear(stage)
	local rank = Rarities.ById[result.Rarity].Rank
	local spins = if fast then 4 else 14 + math.min(rank, 5) * 3
	local delay = if fast then 0.03 else 0.045
	for i = 1, spins do
		clear(stage)
		local card = bigCard(stage, randomPowerId())
		card.Size = UDim2.fromOffset(210, 252)
		task.wait(delay)
		delay *= if fast then 1 else 1.09
		if i == spins - 2 and rank >= 5 and not fast then
			-- Suspense: dim the stage before a top-tier reveal.
			tween(stage, 0.4, { BackgroundColor3 = Color3.new(0, 0, 0) })
			task.wait(0.5)
		end
	end
	clear(stage)
	stage.BackgroundColor3 = Theme.Background
	flash(stage, result.Rarity)
	local notes = {}
	if result.New then
		table.insert(notes, "NEW!")
	else
		table.insert(notes, "Duplicate (convert it into shards)")
	end
	if result.Guaranteed then
		table.insert(notes, `Pity: guaranteed {result.Guaranteed} or better`)
	end
	local card = bigCard(stage, result.PowerId, table.concat(notes, "\n"))
	card.Size = UDim2.fromOffset(150, 180)
	tween(card, 0.35, { Size = UDim2.fromOffset(250, 300) }, Enum.EasingStyle.Back)
end

-- Ten results: small cards appear one after another; the best one is highlighted.
local function revealMany(stage, results, fast)
	clear(stage)
	local grid = make("Frame", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(560, 300),
		Parent = stage,
	})
	make("UIGridLayout", {
		CellSize = UDim2.fromOffset(104, 140),
		CellPadding = UDim2.fromOffset(8, 10),
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = grid,
	})
	local bestIndex, bestRank = 1, 0
	for i, result in results do
		local rank = Rarities.ById[result.Rarity].Rank
		if rank > bestRank then
			bestIndex, bestRank = i, rank
		end
	end
	for i, result in results do
		local power = Powers.ById[result.PowerId]
		local cell = Components.panel({ BackgroundColor3 = Theme.Background, LayoutOrder = i, Parent = grid })
		local stroke = cell:FindFirstChildOfClass("UIStroke")
		stroke.Color = PowerCard.color(result.Rarity)
		stroke.Thickness = if i == bestIndex then 4 else 2
		local icon = PowerCard.icon(cell, result.PowerId, 70)
		icon.AnchorPoint = Vector2.new(0.5, 0)
		icon.Position = UDim2.new(0.5, 0, 0, 10)
		Components.label({
			Text = power.Name,
			Font = Theme.FontBold,
			TextSize = 12,
			Position = UDim2.fromOffset(4, 84),
			Size = UDim2.new(1, -8, 0, 30),
			Parent = cell,
		})
		Components.label({
			Text = if result.New then "NEW" else PowerCard.rarityName(result.Rarity),
			Font = Theme.FontBlack,
			TextSize = 12,
			TextColor3 = if result.New then Theme.Gold else PowerCard.color(result.Rarity),
			Position = UDim2.fromOffset(4, 114),
			Size = UDim2.new(1, -8, 0, 18),
			Parent = cell,
		})
		cell.BackgroundTransparency = 1
		tween(cell, 0.2, { BackgroundTransparency = 0 })
		task.wait(if fast then 0.04 else (if i == bestIndex and bestRank >= 4 then 0.5 else 0.14))
	end
end

local function sideSection(parent, order, title)
	Components.label({
		Text = title,
		Font = Theme.FontBlack,
		TextSize = 14,
		TextColor3 = Theme.Accent,
		TextXAlignment = Enum.TextXAlignment.Left,
		Size = UDim2.new(1, 0, 0, 22),
		LayoutOrder = order,
		Parent = parent,
	})
end

local function sideRow(parent, order, left, right, color)
	local row = make("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 20),
		LayoutOrder = order,
		Parent = parent,
	})
	Components.label({
		Text = left,
		TextSize = 15,
		TextColor3 = color or Theme.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Size = UDim2.new(0.68, 0, 1, 0),
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = row,
	})
	Components.label({
		Text = right,
		Font = Theme.FontBold,
		TextSize = 15,
		TextColor3 = color or Theme.Text,
		TextXAlignment = Enum.TextXAlignment.Right,
		Position = UDim2.fromScale(0.68, 0),
		Size = UDim2.new(0.32, 0, 1, 0),
		Parent = row,
	})
end

local function renderSide()
	if window == nil then
		return
	end
	local side = window.side
	clear(side)
	local s = State.Snapshot
	local order = 0
	local function nextOrder()
		order += 1
		return order
	end
	sideSection(side, nextOrder(), "ODDS PER ROLL")
	for _, entry in Rng.odds() do
		sideRow(side, nextOrder(), entry.Name, Rng.formatPercent(entry.Percent), Theme.Rarity[entry.Id])
	end
	sideSection(side, nextOrder(), "PITY (GUARANTEED WITHIN)")
	if s then
		for _, pity in s.Pity do
			sideRow(
				side,
				nextOrder(),
				`{pity.Rarity} or better`,
				`{pity.Left} roll{if pity.Left == 1 then "" else "s"}`,
				Theme.Rarity[pity.Rarity]
			)
		end
		sideSection(side, nextOrder(), "YOUR ROLLS")
		sideRow(side, nextOrder(), "Total rolls", tostring(s.Stats.TotalRolls))
		sideRow(side, nextOrder(), "Collection", `{s.Owned} / {s.TotalPowers}`)
		if s.NextMilestone then
			local m = s.NextMilestone
			local parts = {}
			if m.Coins > 0 then
				table.insert(parts, `{m.Coins}c`)
			end
			if m.Shards > 0 then
				table.insert(parts, `{m.Shards}s`)
			end
			if m.Tokens > 0 then
				table.insert(parts, `{m.Tokens}t`)
			end
			sideRow(side, nextOrder(), `Next milestone: {m.Rolls}`, table.concat(parts, " "), Theme.Gold)
		end
		sideSection(side, nextOrder(), "RECENT")
		for i = 1, math.min(6, #s.History) do
			local entry = s.History[i]
			local power = Powers.ById[entry.PowerId]
			sideRow(
				side,
				nextOrder(),
				if power then power.Name else entry.PowerId,
				entry.Rarity,
				Theme.Rarity[entry.Rarity]
			)
		end
	end
	sideRow(side, nextOrder(), "Lucky Roll odds: Rare or better, same ratios", "", Theme.Muted)
end

local function renderButtons()
	if window == nil or State.Snapshot == nil then
		return
	end
	local s = State.Snapshot
	window.buttons.Single.Text = `ROLL  ·  {RollConfig.CoinCost} C`
	window.buttons.Multi.Text = `ROLL x{RollConfig.MultiCount}  ·  {RollConfig.CoinCost * RollConfig.MultiCount} C`
	window.buttons.Token.Text = `USE TOKEN  ·  {s.RollTokens} left`
	window.buttons.Lucky.Text = `LUCKY ROLL  ·  {RollConfig.LuckyCost} S`
	window.buttons.Auto.Text = if window.auto then "AUTO: ON" else "AUTO: OFF"
	window.buttons.Fast.Text = if window.fast then "FAST: ON" else "FAST: OFF"
end

local function doRoll(mode, count)
	if window == nil or window.rolling then
		return false
	end
	window.rolling = true
	local response = State.Invoke(Net.Functions.Roll, mode, count)
	if not response.Ok then
		window.rolling = false
		Components.toast(response.Error or "Couldn't roll.", "error")
		return false
	end
	local stage = window.stage
	if #response.Results == 1 then
		reveal(stage, response.Results[1], window.fast)
	else
		revealMany(stage, response.Results, window.fast)
	end
	if window then
		window.rolling = false
		renderSide()
		renderButtons()
	end
	return true
end

local function autoLoop()
	while window and window.auto do
		if not doRoll("Coins", 1) then
			if window then
				window.auto = false
				renderButtons()
			end
			break
		end
		task.wait(0.6)
	end
end

function Roll.Open()
	if window then
		window.close()
	end
	local _, content, close = Components.modal(hudRoot, "Roll Powers", Vector2.new(1040, 640), function()
		if window then
			window.auto = false
		end
		window = nil
	end)
	local stage = make("Frame", {
		Name = "Stage",
		BackgroundColor3 = Theme.Background,
		Size = UDim2.fromOffset(640, 380),
		ClipsDescendants = true,
		Parent = content,
	})
	Components.corner(16).Parent = stage
	Components.stroke(Theme.Stroke, 2).Parent = stage
	Components.label({
		Text = "Press ROLL to discover a power",
		Font = Theme.FontBold,
		TextSize = 22,
		TextColor3 = Theme.Muted,
		Size = UDim2.fromScale(1, 1),
		Parent = stage,
	})
	local side = make("ScrollingFrame", {
		Name = "Side",
		BackgroundColor3 = Theme.PanelLight,
		Position = UDim2.fromOffset(660, 0),
		Size = UDim2.new(1, -660, 1, 0),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 6,
		BorderSizePixel = 0,
		Parent = content,
	})
	Components.corner(12).Parent = side
	Components.padding(12).Parent = side
	make("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder, Parent = side })

	local buttons = {}
	local row = make("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 392),
		Size = UDim2.fromOffset(640, 130),
		Parent = content,
	})
	make("UIGridLayout", {
		CellSize = UDim2.fromOffset(316, 56),
		CellPadding = UDim2.fromOffset(8, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = row,
	})
	local function add(key, order, color, onClick, textColor)
		buttons[key] = Components.button({
			Text = key,
			Color = color,
			TextColor = textColor,
			TextSize = 20,
			LayoutOrder = order,
			Parent = row,
			OnClick = onClick,
		})
	end
	add("Single", 1, Theme.Gold, function()
		task.spawn(doRoll, "Coins", 1)
	end, Theme.TextDark)
	add("Multi", 2, Theme.Orange, function()
		task.spawn(doRoll, "Coins", RollConfig.MultiCount)
	end)
	add("Token", 3, Theme.Token, function()
		task.spawn(doRoll, "Token", 1)
	end)
	add("Lucky", 4, Theme.Shard, function()
		task.spawn(doRoll, "Lucky", 1)
	end, Theme.TextDark)
	local toggles = make("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 530),
		Size = UDim2.fromOffset(640, 40),
		Parent = content,
	})
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 8),
		Parent = toggles,
	})
	buttons.Auto = Components.button({
		Text = "AUTO",
		TextSize = 16,
		Size = UDim2.fromOffset(150, 40),
		Parent = toggles,
		OnClick = function()
			window.auto = not window.auto
			renderButtons()
			if window.auto then
				task.spawn(autoLoop)
			end
		end,
	})
	buttons.Fast = Components.button({
		Text = "FAST",
		TextSize = 16,
		Size = UDim2.fromOffset(150, 40),
		Parent = toggles,
		OnClick = function()
			window.fast = not window.fast
			renderButtons()
		end,
	})
	window = {
		stage = stage,
		side = side,
		buttons = buttons,
		rolling = false,
		auto = false,
		fast = false,
		close = close,
	}
	renderSide()
	renderButtons()
end

function Roll.Init(root)
	hudRoot = root
	State.Changed:Connect(function()
		if window and not window.rolling then
			renderSide()
			renderButtons()
		end
	end)
end

return Roll
