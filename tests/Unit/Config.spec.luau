--!strict
local Assert = require("./Assert")
local GameConfig = require("../../src/shared/Config/Game")
local Powers = require("../../src/shared/Config/Powers")
local Rarities = require("../../src/shared/Config/Rarities")
local Rng = require("../../src/shared/Rng")

local KINDS = { Melee = true, Projectile = true, Dash = true, Burst = true, Blast = true }

return {
	["configuration validates"] = function()
		local ok, err = Rng.validate()
		Assert.truthy(ok, err)
	end,
	["weights total exactly 100 percent"] = function()
		local total = 0
		for _, rarity in Rarities.List do
			total += rarity.Weight
		end
		Assert.eq(total, 100000)
	end,
	["published odds match the brief"] = function()
		local expected = {
			Common = 50,
			Uncommon = 25,
			Rare = 14,
			Epic = 7,
			Legendary = 3,
			Mythical = 0.9,
			Celestial = 0.1,
		}
		for _, entry in Rng.odds() do
			Assert.near(entry.Percent, expected[entry.Id], 1e-9, entry.Id)
		end
	end,
	["there are 25 powers with complete definitions"] = function()
		Assert.eq(#Powers.List, 25)
		local seen = {}
		for _, power in Powers.List do
			Assert.truthy(not seen[power.Id], `duplicate id {power.Id}`)
			seen[power.Id] = true
			Assert.truthy(KINDS[power.Kind], `{power.Id} kind`)
			Assert.truthy(power.Name ~= "" and power.Description ~= "" and power.Glyph ~= "", power.Id)
			Assert.truthy(power.Damage > 0 and power.Cooldown > 0, `{power.Id} damage/cooldown`)
			Assert.truthy(type(power.Icon) == "string" and type(power.Animation) == "string", power.Id)
			Assert.truthy(power.Effect and power.Effect.Style and #power.Effect.Color == 3, `{power.Id} effect`)
			if power.Kind == "Burst" or power.Kind == "Blast" then
				Assert.truthy((power.Radius or 0) > 0, `{power.Id} radius`)
			end
			if power.Kind ~= "Burst" then
				Assert.truthy(power.Range > 0, `{power.Id} range`)
			end
		end
	end,
	["pity rules name real rarities in ascending order"] = function()
		local last = 0
		for _, rule in GameConfig.Roll.Pity do
			local rarity = Rarities.ById[rule.Rarity]
			Assert.truthy(rarity, rule.Rarity)
			Assert.truthy(rarity.Rank > last, "ascending")
			last = rarity.Rank
		end
	end,
	["percentages format without hiding small odds"] = function()
		Assert.eq(Rng.formatPercent(50), "50%")
		Assert.eq(Rng.formatPercent(14), "14%")
		Assert.eq(Rng.formatPercent(0.9), "0.9%")
		Assert.eq(Rng.formatPercent(0.1), "0.1%")
		Assert.eq(Rng.formatPercent(1.25), "1.25%")
		Assert.eq(Rng.formatPercent(33.333), "33.3%")
	end,
}
