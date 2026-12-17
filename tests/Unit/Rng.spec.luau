--!strict
local Assert = require("./Assert")
local GameConfig = require("../../src/shared/Config/Game")
local Powers = require("../../src/shared/Config/Powers")
local Rarities = require("../../src/shared/Config/Rarities")
local Rng = require("../../src/shared/Rng")

local NO_PITY = {}

return {
	["rarity frequencies match the published odds"] = function()
		local rand = Assert.seeded(12345)
		local counts = {}
		local n = 200000
		for _ = 1, n do
			local rarity = Rng.rollRarity(rand)
			counts[rarity.Id] = (counts[rarity.Id] or 0) + 1
		end
		for _, rarity in Rarities.List do
			local expected = rarity.Weight / Rarities.TotalWeight
			local observed = (counts[rarity.Id] or 0) / n
			-- 5 standard deviations: a correct engine essentially never fails this.
			local sd = math.sqrt(expected * (1 - expected) / n)
			Assert.near(observed, expected, 5 * sd + 1e-4, rarity.Id)
		end
	end,
	["every integer maps to exactly one rarity"] = function()
		local counts = {}
		local value = 0
		local function sweep(_min: number, _max: number): number
			value += 1
			return value
		end
		for _ = 1, Rarities.TotalWeight do
			local rarity = Rng.rollRarity(sweep)
			counts[rarity.Id] = (counts[rarity.Id] or 0) + 1
		end
		for _, rarity in Rarities.List do
			Assert.eq(counts[rarity.Id], rarity.Weight, rarity.Id)
		end
	end,
	["a floor removes lower rarities and keeps relative odds"] = function()
		local odds = Rng.odds(Rarities.ById.Epic.Rank)
		Assert.eq(#odds, 4)
		local total = 0
		for _, entry in odds do
			total += entry.Percent
		end
		Assert.near(total, 100, 1e-9, "total")
		Assert.near(odds[1].Percent, 7000 / 11000 * 100, 1e-9, "Epic share")
		local rand = Assert.seeded(7)
		for _ = 1, 2000 do
			Assert.truthy(Rng.rollRarity(rand, 4).Rank >= 4, "floor respected")
		end
	end,
	["the power is drawn from the rolled rarity"] = function()
		local rand = Assert.seeded(99)
		for _ = 1, 500 do
			local result = Rng.roll({}, NO_PITY, rand)
			Assert.eq(Powers.ById[result.PowerId].Rarity, result.Rarity)
		end
	end,
	["pity guarantees Epic or better on the 50th roll without one"] = function()
		local rules = GameConfig.Roll.Pity
		local pity = {}
		local alwaysCommon = function(min: number, _max: number): number
			return min
		end
		for i = 1, 49 do
			local result = Rng.roll(pity, rules, alwaysCommon)
			Assert.eq(result.Rarity, "Common", `roll {i}`)
		end
		local result = Rng.roll(pity, rules, alwaysCommon)
		Assert.eq(result.Rarity, "Epic", "50th roll")
		Assert.eq(result.Guaranteed, "Epic")
		Assert.eq(pity.Epic, 0, "epic pity reset")
		Assert.eq(pity.Legendary, 50, "legendary pity keeps counting")
	end,
	["a natural high roll resets lower pity counters"] = function()
		local rules = GameConfig.Roll.Pity
		local pity = { Epic = 30, Legendary = 30, Mythical = 30 }
		Rng.advancePity(pity, rules, Rarities.ById.Legendary.Rank)
		Assert.eq(pity.Epic, 0)
		Assert.eq(pity.Legendary, 0)
		Assert.eq(pity.Mythical, 31)
	end,
	["the highest due pity rule wins"] = function()
		local rules = GameConfig.Roll.Pity
		local floor, name = Rng.pityFloor({ Epic = 49, Legendary = 199 }, rules)
		Assert.eq(name, "Legendary")
		Assert.eq(floor, Rarities.ById.Legendary.Rank)
	end,
	["pity status counts down to one"] = function()
		local status = Rng.pityStatus({ Epic = 49 }, GameConfig.Roll.Pity)
		Assert.eq(status[1].Left, 1)
		Assert.eq(status[2].Left, 200)
	end,
	["a lucky roll floor is not reported as pity"] = function()
		local result = Rng.roll({}, GameConfig.Roll.Pity, Assert.seeded(3), Rarities.ById.Rare.Rank)
		Assert.truthy(result.Rank >= 3, "rare or better")
		Assert.eq(result.Guaranteed, nil)
	end,
}
