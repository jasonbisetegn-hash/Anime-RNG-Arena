--!strict
-- Levels, experience, rewards, daily streaks, roll milestones and rebirth on a player's data table.
-- Pure: time and multipliers are passed in.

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

local GameConfig = import("Config/Game")

local P = GameConfig.Progression
local DAY = 86400

export type Reward = { Coins: number?, Shards: number?, Tokens: number?, XP: number? }

local Progression = {}

function Progression.xpToNext(level: number): number
	return math.floor(P.BaseXP * P.Growth ^ (level - 1) + 0.5)
end

-- Permanent multiplier for coins and XP from rebirths.
function Progression.rebirthMultiplier(data: any): number
	return 1 + data.Rebirths * GameConfig.Rebirth.Bonus
end

-- Adds XP (already multiplied). Returns the levels gained and the coins awarded for them.
function Progression.addXP(data: any, amount: number): (number, number)
	if amount <= 0 or data.Level >= P.MaxLevel then
		return 0, 0
	end
	data.XP += math.floor(amount)
	local gained, coins = 0, 0
	while data.Level < P.MaxLevel and data.XP >= Progression.xpToNext(data.Level) do
		data.XP -= Progression.xpToNext(data.Level)
		data.Level += 1
		gained += 1
		coins += math.ceil(P.LevelUpCoins * data.Level / 5)
	end
	if data.Level >= P.MaxLevel then
		data.XP = 0
	end
	data.Coins += coins
	return gained, coins
end

-- Applies a reward. Coins and XP are multiplied by `multiplier` (rebirth, VIP, boosts); shards and
-- tokens never are. Returns the coins and XP actually granted and the levels gained.
function Progression.grant(data: any, reward: Reward, multiplier: number?): (number, number, number)
	local m = multiplier or 1
	local coins = math.floor((reward.Coins or 0) * m)
	local xp = math.floor((reward.XP or 0) * m)
	data.Coins += coins
	data.Shards += reward.Shards or 0
	data.RollTokens += reward.Tokens or 0
	local levels = 0
	if xp > 0 then
		levels = Progression.addXP(data, xp)
	end
	return coins, xp, levels
end

-- Daily rewards ---------------------------------------------------------------------------------

function Progression.dayIndex(now: number): number
	return math.floor(now / DAY)
end

-- Whether today's reward can be claimed, and which streak day (1-7) it would be.
function Progression.dailyStatus(data: any, now: number): (boolean, number)
	local today = Progression.dayIndex(now)
	local last = data.Daily.LastDay
	if last == today then
		return false, data.Daily.Streak
	end
	local streak = if last == today - 1 then data.Daily.Streak + 1 else 1
	return true, math.min(streak, #GameConfig.Daily.Rewards)
end

-- Seconds until the next daily reward can be claimed.
function Progression.dailyResetIn(now: number): number
	return (Progression.dayIndex(now) + 1) * DAY - now
end

function Progression.claimDaily(data: any, now: number): (Reward?, number?)
	local ok, day = Progression.dailyStatus(data, now)
	if not ok then
		return nil, nil
	end
	data.Daily.LastDay = Progression.dayIndex(now)
	data.Daily.Streak = day
	return GameConfig.Daily.Rewards[day], day
end

-- Roll milestones ---------------------------------------------------------------------------------

-- Every milestone reached and not yet claimed; marks them claimed. The caller grants them.
function Progression.takeMilestones(data: any): { any }
	local reached = {}
	for _, milestone in GameConfig.Roll.Milestones do
		local key = tostring(milestone.Rolls)
		if data.Stats.TotalRolls >= milestone.Rolls and not data.Milestones[key] then
			data.Milestones[key] = true
			table.insert(reached, milestone)
		end
	end
	return reached
end

function Progression.nextMilestone(data: any): any?
	for _, milestone in GameConfig.Roll.Milestones do
		if not data.Milestones[tostring(milestone.Rolls)] then
			return milestone
		end
	end
	return nil
end

-- Rebirth -----------------------------------------------------------------------------------------

function Progression.rebirthLevel(data: any): number
	return GameConfig.Rebirth.BaseLevel + data.Rebirths * GameConfig.Rebirth.LevelStep
end

-- Resets level, XP and coins for a permanent bonus. Powers, shards, tokens and stats are kept.
function Progression.rebirth(data: any): (boolean, string?)
	local need = Progression.rebirthLevel(data)
	if data.Level < need then
		return false, `Reach level {need} to rebirth.`
	end
	data.Rebirths += 1
	data.Level = 1
	data.XP = 0
	data.Coins = GameConfig.Economy.StartCoins
	data.Shards += GameConfig.Rebirth.ShardReward
	return true, nil
end

return Progression
