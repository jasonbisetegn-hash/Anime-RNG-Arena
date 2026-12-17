--!strict
local Assert = require("./Assert")
local Collection = require("../../src/shared/Collection")
local Template = require("../../src/server/Data/Template")

local function fresh(): any
	return Template.new(1, 0)
end

return {
	["adding reports new and duplicate copies"] = function()
		local data = fresh()
		Assert.eq(Collection.add(data, "WindStrike"), true)
		Assert.eq(Collection.add(data, "WindStrike"), false)
		Assert.eq(Collection.count(data, "WindStrike"), 2)
		Assert.eq(Collection.duplicates(data, "WindStrike"), 1)
	end,
	["equipping respects ownership, duplicates and the slot limit"] = function()
		local data = fresh()
		Assert.eq((Collection.equip(data, "WindStrike", 3)), false, "not owned")
		for _, id in { "WindStrike", "FlameBurst", "StoneFist", "QuickDash" } do
			Collection.add(data, id)
		end
		Assert.eq((Collection.equip(data, "NotAPower", 3)), false, "unknown")
		Assert.eq((Collection.equip(data, 42, 3)), false, "not a string")
		Assert.eq((Collection.equip(data, "WindStrike", 3)), true)
		Assert.eq((Collection.equip(data, "WindStrike", 3)), false, "twice")
		Collection.equip(data, "FlameBurst", 3)
		Collection.equip(data, "StoneFist", 3)
		Assert.eq((Collection.equip(data, "QuickDash", 3)), false, "full")
		Assert.eq((Collection.equip(data, "QuickDash", 4)), true, "pass slot")
		Assert.eq((Collection.unequip(data, "FlameBurst")), true)
		Assert.eq((Collection.unequip(data, "FlameBurst")), false)
		Assert.eq(#data.Equipped, 3)
	end,
	["converting keeps one copy and pays shards by rarity"] = function()
		local data = fresh()
		for _ = 1, 3 do
			Collection.add(data, "WindStrike") -- Common: 1 shard each
		end
		for _ = 1, 2 do
			Collection.add(data, "DragonSurge") -- Rare: 4 shards each
		end
		local shards, copies = Collection.convert(data, "WindStrike")
		Assert.eq(shards, 2)
		Assert.eq(copies, 2)
		Assert.eq(Collection.count(data, "WindStrike"), 1)
		shards = Collection.convert(data)
		Assert.eq(shards, 4)
		Assert.eq(data.Shards, 6)
		Assert.eq(Collection.count(data, "DragonSurge"), 1)
	end,
	["bulk conversion can stop at a rarity"] = function()
		local data = fresh()
		Collection.add(data, "WindStrike")
		Collection.add(data, "WindStrike")
		Collection.add(data, "VoidExplosion")
		Collection.add(data, "VoidExplosion")
		local shards = Collection.convert(data, nil, 2)
		Assert.eq(shards, 1)
		Assert.eq(Collection.count(data, "VoidExplosion"), 2, "epic kept")
	end,
	["list sorts best rarity first and filters"] = function()
		local data = fresh()
		Collection.add(data, "WindStrike")
		Collection.add(data, "CosmicOverlord")
		Collection.add(data, "FrostBlade")
		local list = Collection.list(data)
		Assert.eq(list[1].Id, "CosmicOverlord")
		Assert.eq(list[3].Id, "WindStrike")
		Assert.eq(#Collection.list(data, "Uncommon"), 1)
		local owned, total = Collection.progress(data)
		Assert.eq(owned, 3)
		Assert.eq(total, 25)
	end,
	["repair drops unowned, unknown and excess equipped powers"] = function()
		local data = fresh()
		Collection.add(data, "WindStrike")
		Collection.add(data, "FlameBurst")
		data.Equipped = { "WindStrike", "Ghost", "WindStrike", "SparkShot", "FlameBurst" }
		Collection.repairEquipped(data, 3)
		Assert.eq(#data.Equipped, 2)
		Assert.eq(data.Equipped[2], "FlameBurst")
	end,
}
