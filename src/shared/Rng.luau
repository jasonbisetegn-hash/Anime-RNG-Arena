--!strict
-- The roll engine. Pure: the caller passes the random source, so the server uses Random.new() and
-- tests use a seeded generator. Odds come only from Config/Rarities; pity never changes the odds
-- between eligible rarities, it only removes the ones below the guaranteed floor.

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

export type RandInt = (min: number, max: number) -> number
export type PityRule = { Rarity: string, Rolls: number }
export type Result = { PowerId: string, Rarity: string, Rank: number, Guaranteed: string? }

local Rng = {}

-- Checks the configuration: weights total 100%, ranks ascend, every rarity has a power and every
-- power names a real rarity. Returns ok, message.
function Rng.validate(): (boolean, string?)
	local total = 0
	for i, rarity in Rarities.List do
		if rarity.Rank ~= i then
			return false, `rarity {rarity.Id} has rank {rarity.Rank}, expected {i}`
		end
		if rarity.Weight <= 0 or rarity.Weight ~= math.floor(rarity.Weight) then
			return false, `rarity {rarity.Id} needs a positive whole weight`
		end
		total += rarity.Weight
		if Powers.ByRarity[rarity.Id] == nil or #Powers.ByRarity[rarity.Id] == 0 then
			return false, `rarity {rarity.Id} has no powers`
		end
	end
	if total ~= Rarities.TotalWeight then
		return false, `weights total {total}, expected {Rarities.TotalWeight}`
	end
	for _, power in Powers.List do
		if Rarities.ById[power.Rarity] == nil then
			return false, `power {power.Id} has unknown rarity {power.Rarity}`
		end
	end
	return true, nil
end

-- Odds for each rarity at or above floorRank, as percentages that total 100.
function Rng.odds(floorRank: number?): { { Id: string, Name: string, Percent: number } }
	local floor = floorRank or 1
	local total = 0
	for _, rarity in Rarities.List do
		if rarity.Rank >= floor then
			total += rarity.Weight
		end
	end
	local list = {}
	for _, rarity in Rarities.List do
		if rarity.Rank >= floor then
			table.insert(list, { Id = rarity.Id, Name = rarity.Name, Percent = rarity.Weight / total * 100 })
		end
	end
	return list
end

-- Formats a percentage for display without hiding small odds (0.1%, not 0%).
function Rng.formatPercent(percent: number): string
	local text = if percent >= 10
		then string.format("%.1f", percent)
		elseif percent >= 1 then string.format("%.2f", percent)
		else string.format("%.3f", percent)
	text = string.gsub(text, "%.?0+$", "")
	return text .. "%"
end

function Rng.rollRarity(rand: RandInt, floorRank: number?): any
	local floor = floorRank or 1
	local total = 0
	for _, rarity in Rarities.List do
		if rarity.Rank >= floor then
			total += rarity.Weight
		end
	end
	local pick = rand(1, total)
	for _, rarity in Rarities.List do
		if rarity.Rank >= floor then
			pick -= rarity.Weight
			if pick <= 0 then
				return rarity
			end
		end
	end
	return Rarities.List[#Rarities.List]
end

function Rng.pickPower(rarityId: string, rand: RandInt): any
	local pool = Powers.ByRarity[rarityId]
	return pool[rand(1, #pool)]
end

-- The guaranteed floor (rank) for the next roll given the pity counters, and the rule's rarity.
function Rng.pityFloor(pity: { [string]: number }, rules: { PityRule }): (number, string?)
	local floor, name = 1, nil
	for _, rule in rules do
		local rank = Rarities.ById[rule.Rarity].Rank
		if (pity[rule.Rarity] or 0) + 1 >= rule.Rolls and rank > floor then
			floor, name = rank, rule.Rarity
		end
	end
	return floor, name
end

-- After a roll of `rank`: counters for rarities at or below it reset, the others count up.
function Rng.advancePity(pity: { [string]: number }, rules: { PityRule }, rank: number)
	for _, rule in rules do
		if rank >= Rarities.ById[rule.Rarity].Rank then
			pity[rule.Rarity] = 0
		else
			pity[rule.Rarity] = (pity[rule.Rarity] or 0) + 1
		end
	end
end

-- Rolls one power. `minRank` is an extra floor (e.g. the shard Lucky Roll). Updates `pity`.
function Rng.roll(pity: { [string]: number }, rules: { PityRule }, rand: RandInt, minRank: number?): Result
	local pityRank, pityName = Rng.pityFloor(pity, rules)
	local floor = math.max(pityRank, minRank or 1)
	local rarity = Rng.rollRarity(rand, floor)
	local power = Rng.pickPower(rarity.Id, rand)
	Rng.advancePity(pity, rules, rarity.Rank)
	return {
		PowerId = power.Id,
		Rarity = rarity.Id,
		Rank = rarity.Rank,
		Guaranteed = if pityRank > (minRank or 1) and pityRank > 1 then pityName else nil,
	}
end

-- Rolls left before each pity rule triggers (1 = the next roll is guaranteed).
function Rng.pityStatus(pity: { [string]: number }, rules: { PityRule }): { { Rarity: string, Left: number } }
	local list = {}
	for _, rule in rules do
		table.insert(list, { Rarity = rule.Rarity, Left = math.max(1, rule.Rolls - (pity[rule.Rarity] or 0)) })
	end
	return list
end

return Rng
