--!strict
local Assert = require("./Assert")
local GameConfig = require("../../src/shared/Config/Game")
local Progression = require("../../src/shared/Progression")
local Template = require("../../src/server/Data/Template")

local DAY = 86400

return {
	["experience levels up and pays coins"] = function()
		local data = Template.new(1, 0)
		local start = data.Coins
		local gained = Progression.addXP(data, Progression.xpToNext(1) + 5)
		Assert.eq(gained, 1)
		Assert.eq(data.Level, 2)
		Assert.eq(data.XP, 5)
		Assert.truthy(data.Coins > start, "level-up coins")
	end,
	["a large grant can gain several levels"] = function()
		local data = Template.new(1, 0)
		local _, _, levels = Progression.grant(data, { XP = 2000 })
		Assert.truthy(levels >= 5, "several levels")
	end,
	["multipliers apply to coins and XP only"] = function()
		local data = Template.new(1, 0)
		data.Coins = 0
		local coins = Progression.grant(data, { Coins = 100, Shards = 10, Tokens = 1 }, 1.5)
		Assert.eq(coins, 150)
		Assert.eq(data.Shards, 10)
		Assert.eq(data.RollTokens, 1)
	end,
	["daily rewards build a streak and reset after a missed day"] = function()
		local data = Template.new(1, 0)
		local now = 100 * DAY + 50
		local reward, day = Progression.claimDaily(data, now)
		Assert.eq(day, 1)
		Assert.eq(reward.Coins, GameConfig.Daily.Rewards[1].Coins)
		Assert.eq((Progression.claimDaily(data, now + 60)), nil, "once a day")
		local _, day2 = Progression.claimDaily(data, now + DAY)
		Assert.eq(day2, 2)
		local _, day3 = Progression.claimDaily(data, now + 3 * DAY)
		Assert.eq(day3, 1, "missed a day")
	end,
	["the streak caps at the last reward"] = function()
		local data = Template.new(1, 0)
		local now = 10 * DAY
		for i = 1, 9 do
			local _, day = Progression.claimDaily(data, now + (i - 1) * DAY)
			Assert.eq(day, math.min(i, 7), `day {i}`)
		end
	end,
	["milestones are granted once"] = function()
		local data = Template.new(1, 0)
		data.Stats.TotalRolls = 60
		local reached = Progression.takeMilestones(data)
		Assert.eq(#reached, 3)
		Assert.eq(#Progression.takeMilestones(data), 0)
		Assert.eq(Progression.nextMilestone(data).Rolls, 100)
	end,
	["rebirth needs the level and keeps powers"] = function()
		local data = Template.new(1, 0)
		data.Powers.WindStrike = 2
		Assert.eq((Progression.rebirth(data)), false)
		data.Level = GameConfig.Rebirth.BaseLevel
		data.Coins = 99999
		Assert.eq((Progression.rebirth(data)), true)
		Assert.eq(data.Level, 1)
		Assert.eq(data.Coins, GameConfig.Economy.StartCoins)
		Assert.eq(data.Powers.WindStrike, 2)
		Assert.eq(data.Rebirths, 1)
		Assert.near(Progression.rebirthMultiplier(data), 1.1, 1e-9)
		Assert.eq(Progression.rebirthLevel(data), GameConfig.Rebirth.BaseLevel + GameConfig.Rebirth.LevelStep)
	end,
}
