--!nonstrict
-- Smaller windows: Shop (passes and products), Daily rewards, and Profile (stats and rebirth).

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("Game"))
local Monetization = require(Shared:WaitForChild("Config"):WaitForChild("Monetization"))
local Net = require(Shared:WaitForChild("Net"))
local Rarities = require(Shared:WaitForChild("Config"):WaitForChild("Rarities"))

local UI = script.Parent.Parent:WaitForChild("UI")
local Components = require(UI:WaitForChild("Components"))
local State = require(script.Parent:WaitForChild("State"))
local Theme = require(UI:WaitForChild("Theme"))

local make = Components.make
local player = Players.LocalPlayer

local Menus = {}

local hudRoot
local openWindow -- { close, render }

local function open(title, size, build)
	if openWindow then
		openWindow.close()
	end
	local _, content, close = Components.modal(hudRoot, title, size, function()
		openWindow = nil
	end)
	local entry = { close = close }
	entry.render = function()
		for _, child in content:GetChildren() do
			child:Destroy()
		end
		build(content)
	end
	openWindow = entry
	entry.render()
end

local function grid(parent, cell)
	local frame = make("ScrollingFrame", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 6,
		Parent = parent,
	})
	make("UIGridLayout", {
		CellSize = cell,
		CellPadding = UDim2.fromOffset(12, 12),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = frame,
	})
	return frame
end

-- Shop -----------------------------------------------------------------------------------------------

local function shopCard(parent, order, item, kind, ownedNow)
	local card = Components.panel({ BackgroundColor3 = Theme.PanelLight, LayoutOrder = order, Parent = parent })
	Components.padding(12).Parent = card
	Components.label({
		Text = item.Name,
		Font = Theme.FontBlack,
		TextSize = 20,
		TextXAlignment = Enum.TextXAlignment.Left,
		Size = UDim2.new(1, 0, 0, 26),
		Parent = card,
	})
	Components.label({
		Text = (if kind == "Pass" then "GAME PASS · " else "") .. item.Description,
		TextSize = 14,
		TextColor3 = Theme.Muted,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		Position = UDim2.fromOffset(0, 30),
		Size = UDim2.new(1, 0, 0, 60),
		Parent = card,
	})
	local available = item.Id ~= 0
	Components.button({
		Text = if ownedNow then "OWNED" elseif available then "BUY" else "COMING SOON",
		Color = if ownedNow then Theme.Grey elseif available then Theme.Green else Theme.Grey,
		TextSize = 16,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, 0),
		Size = UDim2.new(1, 0, 0, 40),
		Parent = card,
		OnClick = function()
			if ownedNow or not available then
				return
			end
			if kind == "Pass" then
				MarketplaceService:PromptGamePassPurchase(player, item.Id)
			else
				MarketplaceService:PromptProductPurchase(player, item.Id)
			end
		end,
	})
end

function Menus.Shop()
	open("Shop", Vector2.new(980, 600), function(content)
		local s = State.Snapshot
		local note = Components.label({
			Text = "Roll tokens give normal rolls with the published odds. Nothing in the shop changes roll odds or damage.",
			TextSize = 14,
			TextColor3 = Theme.Muted,
			TextXAlignment = Enum.TextXAlignment.Left,
			Size = UDim2.new(1, 0, 0, 20),
			Parent = content,
		})
		note.LayoutOrder = 0
		local holder = make("Frame", {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(0, 30),
			Size = UDim2.new(1, 0, 1, -30),
			Parent = content,
		})
		local list = grid(holder, UDim2.fromOffset(292, 160))
		local order = 0
		for _, key in { "VIP", "ExtraSlot", "Nameplate" } do
			order += 1
			shopCard(list, order, Monetization.Passes[key], "Pass", s and s.Passes[key])
		end
		for _, key in { "Rolls10", "Rolls50", "Shards100", "CoinBoost" } do
			order += 1
			shopCard(list, order, Monetization.Products[key], "Product", false)
		end
	end)
end

-- Daily ----------------------------------------------------------------------------------------------

local function formatDuration(seconds)
	seconds = math.max(0, math.floor(seconds))
	return string.format("%d:%02d:%02d", seconds // 3600, (seconds // 60) % 60, seconds % 60)
end

function Menus.Daily()
	open("Daily Rewards", Vector2.new(980, 460), function(content)
		local s = State.Snapshot
		if s == nil then
			return
		end
		local row = make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 220), Parent = content })
		make("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, 10),
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Parent = row,
		})
		for day, reward in GameConfig.Daily.Rewards do
			local current = s.Daily.CanClaim and day == s.Daily.Day
			local claimed = (s.Daily.CanClaim and day < s.Daily.Day) or (not s.Daily.CanClaim and day <= s.Daily.Streak)
			local card = Components.panel({
				Size = UDim2.fromOffset(118, 200),
				BackgroundColor3 = if current then Theme.Stroke else Theme.PanelLight,
				Parent = row,
			})
			card:FindFirstChildOfClass("UIStroke").Color = if current then Theme.Gold else Theme.Stroke
			Components.label({
				Text = `DAY {day}`,
				Font = Theme.FontBlack,
				TextSize = 18,
				Position = UDim2.fromOffset(0, 10),
				Parent = card,
			})
			local lines = {}
			if reward.Coins > 0 then
				table.insert(lines, `{reward.Coins} coins`)
			end
			if reward.Shards > 0 then
				table.insert(lines, `{reward.Shards} shards`)
			end
			if reward.Tokens > 0 then
				table.insert(lines, `{reward.Tokens} token{if reward.Tokens == 1 then "" else "s"}`)
			end
			Components.label({
				Text = table.concat(lines, "\n"),
				TextSize = 15,
				Position = UDim2.fromOffset(6, 50),
				Size = UDim2.new(1, -12, 0, 80),
				Parent = card,
			})
			Components.label({
				Text = if claimed then "CLAIMED" elseif current then "TODAY" else "",
				Font = Theme.FontBlack,
				TextSize = 14,
				TextColor3 = if claimed then Theme.Green else Theme.Gold,
				Position = UDim2.new(0, 0, 1, -34),
				Parent = card,
			})
		end
		Components.button({
			Text = if s.Daily.CanClaim
				then `CLAIM DAY {s.Daily.Day}`
				else `NEXT REWARD IN {formatDuration(s.Daily.ResetIn)}`,
			Color = if s.Daily.CanClaim then Theme.Green else Theme.Grey,
			TextSize = 20,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 240),
			Size = UDim2.fromOffset(360, 56),
			Parent = content,
			OnClick = function()
				if not s.Daily.CanClaim then
					return
				end
				local response = State.Invoke(Net.Functions.ClaimDaily)
				if not response.Ok then
					Components.toast(response.Error or "Couldn't claim.", "error")
				end
				if openWindow then
					openWindow.render()
				end
			end,
		})
		Components.label({
			Text = "Claim every day to build your streak. Missing a day starts again at day 1.",
			TextSize = 14,
			TextColor3 = Theme.Muted,
			Position = UDim2.fromOffset(0, 310),
			Parent = content,
		})
	end)
end

-- Profile --------------------------------------------------------------------------------------------

function Menus.Profile()
	open("Profile", Vector2.new(860, 560), function(content)
		local s = State.Snapshot
		if s == nil then
			return
		end
		local left = make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(0.5, -10, 1, 0), Parent = content })
		make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = left })
		local order = 0
		local function line(text, color)
			order += 1
			Components.label({
				Text = text,
				TextSize = 16,
				TextColor3 = color or Theme.Text,
				TextXAlignment = Enum.TextXAlignment.Left,
				LayoutOrder = order,
				Parent = left,
			})
		end
		line(`{player.DisplayName}  ·  Level {s.Level}`, Theme.Gold)
		line(`Kills {s.Stats.Kills}  ·  Deaths {s.Stats.Deaths}  ·  Round wins {s.Stats.Wins}`)
		line(`Total rolls {s.Stats.TotalRolls}  ·  Collection {s.Owned}/{s.TotalPowers}`)
		line(`Play time {math.floor(s.Stats.PlaySeconds / 60)} min`)
		line("Rolls by rarity:", Theme.Muted)
		for _, rarity in Rarities.List do
			line(`   {rarity.Name}: {s.ByRarity[rarity.Id] or 0}`, Theme.Rarity[rarity.Id])
		end

		local right = Components.panel({
			BackgroundColor3 = Theme.PanelLight,
			Position = UDim2.new(0.5, 10, 0, 0),
			Size = UDim2.new(0.5, -10, 1, 0),
			Parent = content,
		})
		Components.padding(16).Parent = right
		Components.label({
			Text = "REBIRTH",
			Font = Theme.FontBlack,
			TextSize = 26,
			TextColor3 = Theme.Accent,
			Size = UDim2.new(1, 0, 0, 32),
			Parent = right,
		})
		local bonus = math.floor(GameConfig.Rebirth.Bonus * 100 + 0.5)
		Components.label({
			Text = `Reset your level, XP and coins for a permanent +{bonus}% coins and XP and {GameConfig.Rebirth.ShardReward} shards.\n\nYou keep every power, shard, token and stat.\n\nRebirths: {s.Rebirths} (current bonus +{math.floor(
				(s.XPMultiplier - 1) * 100 + 0.5
			)}%)`,
			TextSize = 15,
			TextColor3 = Theme.Muted,
			TextYAlignment = Enum.TextYAlignment.Top,
			Position = UDim2.fromOffset(0, 44),
			Size = UDim2.new(1, 0, 0, 200),
			Parent = right,
		})
		local ready = s.Level >= s.RebirthLevel
		Components.button({
			Text = if ready then "REBIRTH" else `REACH LEVEL {s.RebirthLevel}`,
			Color = if ready then Theme.Accent else Theme.Grey,
			TextSize = 20,
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 0, 1, 0),
			Size = UDim2.new(1, 0, 0, 52),
			Parent = right,
			OnClick = function()
				if not ready then
					return
				end
				Components.confirm(
					hudRoot,
					"Rebirth?",
					"Your level, XP and coins reset. Powers and shards stay.",
					"Rebirth",
					function()
						local response = State.Invoke(Net.Functions.Rebirth)
						if not response.Ok then
							Components.toast(response.Error or "Couldn't rebirth.", "error")
						end
					end
				)
			end,
		})
	end)
end

function Menus.Init(root)
	hudRoot = root
	State.Changed:Connect(function()
		if openWindow then
			openWindow.render()
		end
	end)
end

return Menus
