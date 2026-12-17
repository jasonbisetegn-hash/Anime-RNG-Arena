--!nonstrict
-- Power collection: equipped slots, every power (locked ones as silhouettes), rarity filter and
-- sort, an inspect panel with stats, equip/unequip and duplicate conversion.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Powers = require(Shared:WaitForChild("Config"):WaitForChild("Powers"))
local Rarities = require(Shared:WaitForChild("Config"):WaitForChild("Rarities"))

local UI = script.Parent.Parent:WaitForChild("UI")
local Components = require(UI:WaitForChild("Components"))
local PowerCard = require(UI:WaitForChild("PowerCard"))
local State = require(script.Parent:WaitForChild("State"))
local Theme = require(UI:WaitForChild("Theme"))

local make = Components.make

local Inventory = {}

local hudRoot
local window -- { slots, filters, grid, inspect, header, filter, sort, selected, close }

local function clear(frame)
	for _, child in frame:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

local function count(id)
	local s = State.Snapshot
	return if s then s.Powers[id] or 0 else 0
end

local function isEquipped(id)
	local s = State.Snapshot
	return s ~= nil and table.find(s.Equipped, id) ~= nil
end

local render

local function act(name, ...)
	local response = State.Invoke(name, ...)
	if not response.Ok then
		Components.toast(response.Error or "Couldn't do that.", "error")
	end
	render()
end

local function stat(parent, order, caption, value)
	local row = make(
		"Frame",
		{ BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 22), LayoutOrder = order, Parent = parent }
	)
	Components.label({
		Text = caption,
		TextSize = 15,
		TextColor3 = Theme.Muted,
		TextXAlignment = Enum.TextXAlignment.Left,
		Size = UDim2.fromScale(0.5, 1),
		Parent = row,
	})
	Components.label({
		Text = value,
		Font = Theme.FontBold,
		TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Right,
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromScale(0.5, 1),
		Parent = row,
	})
end

local function renderInspect()
	local panel = window.inspect
	clear(panel)
	local id = window.selected
	if id == nil then
		Components.label({
			Text = "Select a power to see its stats.",
			TextColor3 = Theme.Muted,
			Size = UDim2.new(1, 0, 0, 60),
			Parent = panel,
		})
		return
	end
	local power = Powers.ById[id]
	local owned = count(id)
	local color = PowerCard.color(power.Rarity)
	local icon = PowerCard.icon(panel, id, 110, owned == 0)
	icon.LayoutOrder = 1
	Components.label({
		Text = if owned > 0 then power.Name else "???",
		Font = Theme.FontBlack,
		TextSize = 22,
		LayoutOrder = 2,
		Size = UDim2.new(1, 0, 0, 28),
		Parent = panel,
	})
	Components.label({
		Text = string.upper(PowerCard.rarityName(power.Rarity)),
		Font = Theme.FontBlack,
		TextSize = 15,
		TextColor3 = color,
		LayoutOrder = 3,
		Size = UDim2.new(1, 0, 0, 20),
		Parent = panel,
	})
	if owned == 0 then
		Components.label({
			Text = "Not discovered yet. Keep rolling!",
			TextColor3 = Theme.Muted,
			TextSize = 15,
			LayoutOrder = 4,
			Size = UDim2.new(1, 0, 0, 40),
			Parent = panel,
		})
		return
	end
	Components.label({
		Text = power.Description,
		TextSize = 14,
		TextColor3 = Theme.Muted,
		LayoutOrder = 4,
		Size = UDim2.new(1, 0, 0, 40),
		Parent = panel,
	})
	stat(panel, 5, "Damage", tostring(power.Damage))
	stat(panel, 6, "Cooldown", `{power.Cooldown}s`)
	stat(panel, 7, "Knockback", tostring(power.Knockback))
	Components.label({
		Text = PowerCard.shape(power),
		TextSize = 13,
		TextColor3 = Theme.Cyan,
		LayoutOrder = 8,
		Size = UDim2.new(1, 0, 0, 34),
		Parent = panel,
	})
	stat(panel, 9, "Copies owned", tostring(owned))
	local equipped = isEquipped(id)
	Components.button({
		Text = if equipped then "UNEQUIP" else "EQUIP",
		Color = if equipped then Theme.Red else Theme.Green,
		TextSize = 18,
		Size = UDim2.new(1, 0, 0, 44),
		LayoutOrder = 10,
		Parent = panel,
		OnClick = function()
			act(if equipped then Net.Functions.Unequip else Net.Functions.Equip, id)
		end,
	})
	local rarity = Rarities.ById[power.Rarity]
	if owned > 1 then
		Components.button({
			Text = `CONVERT {owned - 1} → {(owned - 1) * rarity.Shards} SHARDS`,
			Color = Theme.Shard,
			TextColor = Theme.TextDark,
			TextSize = 14,
			Size = UDim2.new(1, 0, 0, 40),
			LayoutOrder = 11,
			Parent = panel,
			OnClick = function()
				act(Net.Functions.Convert, id)
			end,
		})
	end
end

local function renderSlots()
	local s = State.Snapshot
	clear(window.slots)
	if s == nil then
		return
	end
	for i = 1, s.Slots do
		local id = s.Equipped[i]
		local slot = Components.panel({
			Size = UDim2.fromOffset(170, 64),
			BackgroundColor3 = Theme.PanelLight,
			LayoutOrder = i,
			Parent = window.slots,
		})
		Components.label({
			Text = tostring(i),
			Font = Theme.FontBlack,
			TextSize = 14,
			TextColor3 = Theme.Muted,
			Position = UDim2.fromOffset(6, 4),
			Size = UDim2.fromOffset(14, 14),
			Parent = slot,
		})
		if id and Powers.ById[id] then
			local icon = PowerCard.icon(slot, id, 48)
			icon.Position = UDim2.fromOffset(22, 8)
			Components.label({
				Text = Powers.ById[id].Name,
				Font = Theme.FontBold,
				TextSize = 14,
				TextXAlignment = Enum.TextXAlignment.Left,
				Position = UDim2.fromOffset(76, 0),
				Size = UDim2.new(1, -80, 1, 0),
				Parent = slot,
			})
		else
			Components.label({
				Text = "Empty slot",
				TextSize = 14,
				TextColor3 = Theme.Muted,
				Size = UDim2.fromScale(1, 1),
				Parent = slot,
			})
		end
	end
end

local function renderGrid()
	clear(window.grid)
	local list = {}
	for _, power in Powers.List do
		if window.filter == nil or power.Rarity == window.filter then
			table.insert(list, power)
		end
	end
	table.sort(list, function(a, b)
		local ownedA, ownedB = count(a.Id) > 0, count(b.Id) > 0
		if ownedA ~= ownedB then
			return ownedA
		end
		if window.sort == "Name" then
			return a.Name < b.Name
		end
		local ra, rb = Rarities.ById[a.Rarity].Rank, Rarities.ById[b.Rarity].Rank
		if ra ~= rb then
			return ra > rb
		end
		return a.Name < b.Name
	end)
	for i, power in list do
		local owned = count(power.Id)
		local cell = Components.make("TextButton", {
			Text = "",
			AutoButtonColor = false,
			BackgroundColor3 = if window.selected == power.Id then Theme.Stroke else Theme.PanelLight,
			LayoutOrder = i,
			Parent = window.grid,
		})
		Components.corner(10).Parent = cell
		Components.stroke(if owned > 0 then PowerCard.color(power.Rarity) else Theme.Stroke, 2).Parent = cell
		local icon = PowerCard.icon(cell, power.Id, 72, owned == 0)
		icon.AnchorPoint = Vector2.new(0.5, 0)
		icon.Position = UDim2.new(0.5, 0, 0, 8)
		Components.label({
			Text = if owned > 0 then power.Name else "???",
			Font = Theme.FontBold,
			TextSize = 13,
			Position = UDim2.fromOffset(4, 84),
			Size = UDim2.new(1, -8, 0, 32),
			Parent = cell,
		})
		if owned > 1 then
			Components.label({
				Text = `x{owned}`,
				Font = Theme.FontBlack,
				TextSize = 14,
				TextColor3 = Theme.Gold,
				TextXAlignment = Enum.TextXAlignment.Right,
				Position = UDim2.new(1, -40, 0, 4),
				Size = UDim2.fromOffset(34, 16),
				Parent = cell,
			})
		end
		if isEquipped(power.Id) then
			Components.label({
				Text = "EQUIPPED",
				Font = Theme.FontBlack,
				TextSize = 11,
				TextColor3 = Theme.Green,
				Position = UDim2.fromOffset(4, 4),
				Size = UDim2.fromOffset(70, 14),
				TextXAlignment = Enum.TextXAlignment.Left,
				Parent = cell,
			})
		end
		cell.Activated:Connect(function()
			window.selected = power.Id
			render()
		end)
	end
end

local function renderFilters()
	clear(window.filters)
	local function chip(order, text, value, color)
		local selected = window.filter == value
		Components.button({
			Text = text,
			Color = if selected then color else Theme.PanelLight,
			TextColor = if selected then Theme.TextDark else color,
			TextSize = 13,
			Size = UDim2.fromOffset(86, 30),
			LayoutOrder = order,
			Parent = window.filters,
			OnClick = function()
				window.filter = value
				render()
			end,
		})
	end
	chip(0, "ALL", nil, Theme.Text)
	for _, rarity in Rarities.List do
		chip(rarity.Rank, string.upper(rarity.Name), rarity.Id, Theme.Rarity[rarity.Id])
	end
	Components.button({
		Text = if window.sort == "Name" then "SORT: NAME" else "SORT: RARITY",
		TextSize = 13,
		Size = UDim2.fromOffset(110, 30),
		LayoutOrder = 20,
		Parent = window.filters,
		OnClick = function()
			window.sort = if window.sort == "Name" then "Rarity" else "Name"
			render()
		end,
	})
end

function render()
	if window == nil then
		return
	end
	local s = State.Snapshot
	window.header.Text = if s then `Collected {s.Owned} / {s.TotalPowers}  ·  {s.Shards} shards` else ""
	renderSlots()
	renderFilters()
	renderGrid()
	renderInspect()
end

function Inventory.Open(selected)
	if window then
		window.close()
	end
	local _, content, close = Components.modal(hudRoot, "Powers", Vector2.new(1120, 650), function()
		window = nil
	end)
	local header = Components.label({
		Text = "",
		Font = Theme.FontBold,
		TextSize = 16,
		TextColor3 = Theme.Muted,
		TextXAlignment = Enum.TextXAlignment.Left,
		Size = UDim2.new(1, -300, 0, 20),
		Parent = content,
	})
	Components.button({
		Text = "CONVERT ALL DUPLICATES (UP TO EPIC)",
		Color = Theme.Shard,
		TextColor = Theme.TextDark,
		TextSize = 13,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, -6),
		Size = UDim2.fromOffset(290, 32),
		Parent = content,
		OnClick = function()
			Components.confirm(
				hudRoot,
				"Convert duplicates?",
				"Every extra copy of Common to Epic powers becomes shards. One copy of each is kept. Legendary and rarer copies are never converted here.",
				"Convert",
				function()
					act(Net.Functions.Convert, nil, Rarities.ById.Epic.Rank)
				end
			)
		end,
	})
	local slots = make("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 30),
		Size = UDim2.new(1, -300, 0, 64),
		Parent = content,
	})
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = slots,
	})
	local filters = make("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 104),
		Size = UDim2.new(1, -300, 0, 30),
		Parent = content,
	})
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 4),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = filters,
	})
	local grid = make("ScrollingFrame", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 144),
		Size = UDim2.new(1, -300, 1, -144),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 6,
		Parent = content,
	})
	make("UIGridLayout", {
		CellSize = UDim2.fromOffset(118, 124),
		CellPadding = UDim2.fromOffset(8, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = grid,
	})
	local inspect = make("Frame", {
		BackgroundColor3 = Theme.PanelLight,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 30),
		Size = UDim2.new(0, 284, 1, -30),
		Parent = content,
	})
	Components.corner(12).Parent = inspect
	Components.padding(12).Parent = inspect
	make("UIListLayout", {
		Padding = UDim.new(0, 6),
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = inspect,
	})
	window = {
		header = header,
		slots = slots,
		filters = filters,
		grid = grid,
		inspect = inspect,
		filter = nil,
		sort = "Rarity",
		selected = selected,
		close = close,
	}
	render()
end

function Inventory.Init(root)
	hudRoot = root
	State.Changed:Connect(function()
		if window then
			render()
		end
	end)
end

return Inventory
