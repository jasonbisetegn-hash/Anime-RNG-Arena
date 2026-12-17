--!strict
-- Owned powers, equipped slots and duplicate conversion, applied to a player's data table.
-- Pure: the server calls these after validating the request; the client uses the read helpers.

local function import(path: string): any
	if script ~= nil then
		local node: any = script.Parent
		for part in string.gmatch(path, "[^/]+") do
			node = node:WaitForChild(part)
		end
		return require(node)
	end
	return (require :: any)(`./{path}`)
end

local Powers = import("Config/Powers")
local Rarities = import("Config/Rarities")

local Collection = {}

function Collection.count(data: any, powerId: string): number
	return data.Powers[powerId] or 0
end

-- Adds one copy. Returns true when it is the first copy.
function Collection.add(data: any, powerId: string): boolean
	local isNew = (data.Powers[powerId] or 0) == 0
	data.Powers[powerId] = (data.Powers[powerId] or 0) + 1
	return isNew
end

function Collection.isEquipped(data: any, powerId: string): boolean
	return table.find(data.Equipped, powerId) ~= nil
end

function Collection.equip(data: any, powerId: any, slots: number): (boolean, string?)
	if type(powerId) ~= "string" or Powers.ById[powerId] == nil then
		return false, "Unknown power."
	end
	if Collection.count(data, powerId) <= 0 then
		return false, "You don't own that power."
	end
	if Collection.isEquipped(data, powerId) then
		return false, "Already equipped."
	end
	if #data.Equipped >= slots then
		return false, `All {slots} slots are full. Unequip a power first.`
	end
	table.insert(data.Equipped, powerId)
	return true, nil
end

function Collection.unequip(data: any, powerId: any): (boolean, string?)
	local index = if type(powerId) == "string" then table.find(data.Equipped, powerId) else nil
	if index == nil then
		return false, "That power isn't equipped."
	end
	table.remove(data.Equipped, index)
	return true, nil
end

-- Drops equipped entries that are unknown, unowned, duplicated or beyond the slot count.
function Collection.repairEquipped(data: any, slots: number)
	local kept = {}
	for _, id in data.Equipped do
		if #kept < slots and Powers.ById[id] and Collection.count(data, id) > 0 and table.find(kept, id) == nil then
			table.insert(kept, id)
		end
	end
	data.Equipped = kept
end

function Collection.duplicates(data: any, powerId: string): number
	return math.max(0, Collection.count(data, powerId) - 1)
end

-- Converts every copy beyond the first into shards. powerId = nil converts all powers whose rank is
-- at most maxRank (default: every rarity). Returns shards gained and copies converted.
function Collection.convert(data: any, powerId: string?, maxRank: number?): (number, number)
	local shards, copies = 0, 0
	for id, count in data.Powers do
		local power = Powers.ById[id]
		if power and (powerId == nil or id == powerId) and count > 1 then
			local rarity = Rarities.ById[power.Rarity]
			if powerId ~= nil or rarity.Rank <= (maxRank or math.huge) then
				local extra = count - 1
				data.Powers[id] = 1
				shards += extra * rarity.Shards
				copies += extra
			end
		end
	end
	data.Shards += shards
	return shards, copies
end

export type Entry = { Id: string, Count: number, Rank: number, Equipped: boolean }

-- Owned powers for display: filter = rarity id or nil for all; sort = "Rarity" (best first) or "Name".
function Collection.list(data: any, filter: string?, sort: string?): { Entry }
	local list: { Entry } = {}
	for _, power in Powers.List do
		local count = Collection.count(data, power.Id)
		if count > 0 and (filter == nil or power.Rarity == filter) then
			table.insert(list, {
				Id = power.Id,
				Count = count,
				Rank = Rarities.ById[power.Rarity].Rank,
				Equipped = Collection.isEquipped(data, power.Id),
			})
		end
	end
	table.sort(list, function(a, b)
		if sort == "Name" then
			return Powers.ById[a.Id].Name < Powers.ById[b.Id].Name
		end
		if a.Rank ~= b.Rank then
			return a.Rank > b.Rank
		end
		return Powers.ById[a.Id].Name < Powers.ById[b.Id].Name
	end)
	return list
end

-- Number of distinct powers owned and the total that exist.
function Collection.progress(data: any): (number, number)
	local owned = 0
	for _, power in Powers.List do
		if Collection.count(data, power.Id) > 0 then
			owned += 1
		end
	end
	return owned, #Powers.List
end

return Collection
