--!strict
-- Game passes and developer products. Products are granted only in ProcessReceipt: the purchase id
-- is recorded in the player's data and saved before Roblox is told it was granted, so a receipt is
-- never granted twice and never lost. Pass ownership is checked with Roblox and cached.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("Game"))
local Monetization = require(Shared:WaitForChild("Config"):WaitForChild("Monetization"))
local Template = require(ServerScriptService:WaitForChild("Server"):WaitForChild("Data"):WaitForChild("Template"))

local MonetizationService = {}

local services: any
local owned: { [Player]: { [string]: boolean } } = {}

local productById: { [number]: string } = {}
for key, product in Monetization.Products do
	if product.Id ~= 0 then
		productById[product.Id] = key
	end
end

function MonetizationService.Owns(player: Player, key: string): boolean
	local passes = owned[player]
	return passes ~= nil and passes[key] == true
end

local function applyPasses(player: Player)
	player:SetAttribute("VIP", MonetizationService.Owns(player, "VIP"))
	player:SetAttribute("PremiumNameplate", MonetizationService.Owns(player, "Nameplate"))
	if services.PlayerDataService.Get(player) then
		services.EconomyService.Publish(player)
	end
end

local function refreshPasses(player: Player)
	local passes = owned[player] or {}
	owned[player] = passes
	for key, pass in Monetization.Passes do
		if pass.Id ~= 0 and not passes[key] then
			local ok, result = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, pass.Id)
			end)
			passes[key] = ok and result == true
		end
	end
	applyPasses(player)
end

-- Applies a product to data. Returns a description for the confirmation message.
local function grant(data: any, key: string): string
	local product = (Monetization.Products :: any)[key]
	if product.Tokens then
		data.RollTokens += product.Tokens
		return `{product.Tokens} roll tokens`
	elseif product.Shards then
		data.Shards += product.Shards
		return `{product.Shards} shards`
	elseif product.BoostMinutes then
		data.Boosts.CoinsUntil = math.max(data.Boosts.CoinsUntil, os.time()) + product.BoostMinutes * 60
		return `2x coins for {product.BoostMinutes} minutes`
	end
	error(`product {key} has no reward`)
end

local function processReceipt(receipt: any): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	local key = productById[receipt.ProductId]
	if player == nil or key == nil then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local data = services.PlayerDataService.Get(player)
	if data == nil then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local purchaseId = tostring(receipt.PurchaseId)
	if Template.hasReceipt(data, purchaseId) then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	local before = {
		RollTokens = data.RollTokens,
		Shards = data.Shards,
		CoinsUntil = data.Boosts.CoinsUntil,
	}
	local description = grant(data, key)
	Template.addReceipt(data, purchaseId, GameConfig.Data.ReceiptMemory)
	if not services.PlayerDataService.Save(player) then
		-- Not saved: undo, so the retry Roblox makes later grants it exactly once.
		data.RollTokens = before.RollTokens
		data.Shards = before.Shards
		data.Boosts.CoinsUntil = before.CoinsUntil
		local index = table.find(data.Receipts, purchaseId)
		if index then
			table.remove(data.Receipts, index)
		end
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	services.EconomyService.Notify(player, `Thank you! You received {description}.`, "success")
	services.EconomyService.Publish(player)
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

function MonetizationService.Init(all: any)
	services = all
end

function MonetizationService.Start()
	MarketplaceService.ProcessReceipt = processReceipt
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		if not purchased then
			return
		end
		for key, pass in Monetization.Passes do
			if pass.Id == passId then
				owned[player] = owned[player] or {}
				owned[player][key] = true
				applyPasses(player)
				services.EconomyService.Notify(player, `Thank you! {pass.Name} is now active.`, "success")
			end
		end
	end)
	Players.PlayerAdded:Connect(function(player)
		task.spawn(refreshPasses, player)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(refreshPasses, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		task.defer(function()
			owned[player] = nil
		end)
	end)
end

return MonetizationService
