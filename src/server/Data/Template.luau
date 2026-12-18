--!strict
-- Shape of saved player data, schema migrations and repair of loaded data.
-- To change the saved shape: add the field to `new` (and `reconcile` fills it for old saves); for
-- anything that is not purely additive, bump LATEST and add a step to STEPS with a test.
-- Never edit a step once it has shipped.

local function shared(path: string): any
	if script ~= nil then
		local node: any = (game :: any):GetService("ReplicatedStorage"):WaitForChild("Shared")
		for part in string.gmatch(path, "[^/]+") do
			node = node:WaitForChild(part)
		end
		return require(node)
	end
	return (require :: any)(`../../shared/{path}`)
end

local GameConfig = shared("Config/Game")
local Powers = shared("Config/Powers")

local LATEST = 1

local STEPS: { [number]: (any) -> any } = {
	-- 0 -> 1: first version stamp.
	[1] = function(data)
		return data
	end,
}

local Template = {}
Template.Latest = LATEST

function Template.new(userId: number, now: number): any
	return {
		SchemaVersion = LATEST,
		UserId = userId,
		CreatedAt = now,
		LastJoinAt = now,
		JoinCount = 0,
		Coins = GameConfig.Economy.StartCoins,
		Shards = 0,
		RollTokens = 0,
		Level = 1,
		XP = 0,
		Rebirths = 0,
		Powers = {}, -- [powerId] = copies owned
		Equipped = {}, -- power ids, in slot order
		Pity = {}, -- [rarityId] = rolls since that rarity or better
		History = {}, -- latest rolls first: { PowerId, Rarity, At }
		Milestones = {}, -- ["<rolls>"] = true once claimed
		Stats = {
			TotalRolls = 0,
			ByRarity = {}, -- [rarityId] = count
			Kills = 0,
			Deaths = 0,
			Wins = 0,
			BestRank = 0,
			PlaySeconds = 0,
		},
		Daily = { LastDay = -1, Streak = 0 },
		Boosts = { CoinsUntil = 0 },
		Receipts = {}, -- recent purchase ids (newest last), for duplicate protection
		Tutorial = { Done = false },
	}
end

local function number(value: any, default: number, min: number?): number
	if type(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then
		return default
	end
	return math.max(min or -math.huge, value)
end

-- Fills fields missing from older saves and repairs invalid values. Never removes known data.
function Template.reconcile(data: any, userId: number, now: number): any
	local fresh = Template.new(userId, now)
	for key, value in fresh do
		if data[key] == nil then
			data[key] = value
		elseif type(value) == "table" and type(data[key]) == "table" then
			for inner, default in value do
				if data[key][inner] == nil then
					data[key][inner] = default
				end
			end
		end
	end
	data.Coins = math.floor(number(data.Coins, 0, 0))
	data.Shards = math.floor(number(data.Shards, 0, 0))
	data.RollTokens = math.floor(number(data.RollTokens, 0, 0))
	data.Level = math.floor(number(data.Level, 1, 1))
	data.XP = math.floor(number(data.XP, 0, 0))
	data.Rebirths = math.floor(number(data.Rebirths, 0, 0))
	-- Keep counts of powers that no longer exist (they may return), but drop invalid counts.
	for id, count in data.Powers do
		if type(id) ~= "string" or type(count) ~= "number" or count < 1 then
			data.Powers[id] = nil
		end
	end
	if type(data.Equipped) ~= "table" then
		data.Equipped = {}
	end
	local kept = {}
	for _, id in data.Equipped do
		if type(id) == "string" and Powers.ById[id] and (data.Powers[id] or 0) > 0 and not table.find(kept, id) then
			table.insert(kept, id)
		end
	end
	data.Equipped = kept
	return data
end

-- Returns migrated data, or nil and a reason. Data from a newer schema is refused so an older
-- server can never overwrite it.
function Template.migrate(data: any): (any, string?)
	if type(data) ~= "table" then
		return nil, "data is not a table"
	end
	local version = data.SchemaVersion or 0
	if type(version) ~= "number" then
		return nil, "invalid schema version"
	end
	if version > LATEST then
		return nil, `data schema {version} is newer than this server ({LATEST})`
	end
	while version < LATEST do
		local step = STEPS[version + 1]
		if step == nil then
			return nil, `missing migration step {version + 1}`
		end
		data = step(data)
		version += 1
		data.SchemaVersion = version
	end
	return data, nil
end

-- Purchase receipts: true if this purchase id was already granted.
function Template.hasReceipt(data: any, purchaseId: string): boolean
	return table.find(data.Receipts, purchaseId) ~= nil
end

function Template.addReceipt(data: any, purchaseId: string, memory: number)
	table.insert(data.Receipts, purchaseId)
	while #data.Receipts > memory do
		table.remove(data.Receipts, 1)
	end
end

return Template
