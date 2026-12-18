--!strict
-- Equipping, unequipping and converting duplicate powers into shards.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Collection = require(Shared:WaitForChild("Collection"))
local Net = require(Shared:WaitForChild("Net"))
local Powers = require(Shared:WaitForChild("Config"):WaitForChild("Powers"))

local InventoryService = {}

local services: any

local function respond(player: Player, done: boolean, err: string?): any
	if not done then
		return { Ok = false, Error = err }
	end
	services.EconomyService.Publish(player)
	return { Ok = true, Snapshot = services.EconomyService.Snapshot(player) }
end

local function equip(player: Player, powerId: any): any
	local data = services.PlayerDataService.Get(player)
	if data == nil then
		return { Ok = false, Error = "Your data is still loading." }
	end
	local done, err = Collection.equip(data, powerId, services.EconomyService.Slots(player))
	return respond(player, done, err)
end

local function unequip(player: Player, powerId: any): any
	local data = services.PlayerDataService.Get(player)
	if data == nil then
		return { Ok = false, Error = "Your data is still loading." }
	end
	local done, err = Collection.unequip(data, powerId)
	return respond(player, done, err)
end

-- powerId: one power, or nil for every power up to maxRank (1-7).
local function convert(player: Player, powerId: any, maxRank: any): any
	local data = services.PlayerDataService.Get(player)
	if data == nil then
		return { Ok = false, Error = "Your data is still loading." }
	end
	if powerId ~= nil and (type(powerId) ~= "string" or Powers.ById[powerId] == nil) then
		return { Ok = false, Error = "Unknown power." }
	end
	local rank = if type(maxRank) == "number" then math.clamp(math.floor(maxRank), 1, 7) else 7
	local shards, copies = Collection.convert(data, powerId, rank)
	if copies == 0 then
		return { Ok = false, Error = "No duplicates to convert." }
	end
	services.EconomyService.Notify(
		player,
		`Converted {copies} duplicate{if copies == 1 then "" else "s"} into {shards} shards.`,
		"success"
	)
	return respond(player, true, nil)
end

function InventoryService.Init(all: any)
	services = all
end

function InventoryService.Start()
	services.RemoteService.Handle(Net.Functions.Equip, equip)
	services.RemoteService.Handle(Net.Functions.Unequip, unequip)
	services.RemoteService.Handle(Net.Functions.Convert, convert)
end

return InventoryService
