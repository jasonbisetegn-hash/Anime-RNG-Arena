--!strict
-- Rolling powers. Every roll is decided here with the server's random generator and the published
-- odds (Rng); the client only plays the reveal for the results it is sent.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Collection = require(Shared:WaitForChild("Collection"))
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("Game"))
local Net = require(Shared:WaitForChild("Net"))
local Powers = require(Shared:WaitForChild("Config"):WaitForChild("Powers"))
local Rarities = require(Shared:WaitForChild("Config"):WaitForChild("Rarities"))
local Rng = require(Shared:WaitForChild("Rng"))

local RollConfig = GameConfig.Roll

local RollService = {}

local services: any
local random = Random.new()
local busy: { [Player]: boolean } = {}

local function randInt(min: number, max: number): number
	return random:NextInteger(min, max)
end

local ANNOUNCE_RANK = Rarities.ById.Legendary.Rank -- server-wide announcement from this rarity
local SAVE_RANK = Rarities.ById.Epic.Rank -- save immediately after rolling this rarity or better

-- Charges for `count` rolls of `mode`. Returns the extra floor rank (Lucky) or an error.
local function charge(data: any, mode: any, count: number): (boolean, string?, number?)
	if mode == "Coins" then
		local cost = RollConfig.CoinCost * count
		if data.Coins < cost then
			return false, `You need {cost} coins.`, nil
		end
		data.Coins -= cost
		return true, nil, nil
	elseif mode == "Token" then
		if data.RollTokens < count then
			return false, `You need {count} roll token{if count == 1 then "" else "s"}.`, nil
		end
		data.RollTokens -= count
		return true, nil, nil
	elseif mode == "Lucky" then
		local cost = RollConfig.LuckyCost * count
		if data.Shards < cost then
			return false, `You need {cost} shards.`, nil
		end
		data.Shards -= cost
		return true, nil, Rarities.ById[RollConfig.LuckyFloor].Rank
	end
	return false, "Unknown roll type.", nil
end

local function roll(player: Player, mode: any, count: any): any
	if busy[player] then
		return { Ok = false, Error = "Rolling..." }
	end
	local data = services.PlayerDataService.Get(player)
	if data == nil then
		return { Ok = false, Error = "Your data is still loading." }
	end
	if count ~= 1 and count ~= RollConfig.MultiCount then
		return { Ok = false, Error = "Invalid roll count." }
	end
	if mode == "Lucky" and count ~= 1 then
		return { Ok = false, Error = "Lucky Rolls are one at a time." }
	end
	busy[player] = true
	local charged, err, floor = charge(data, mode, count)
	if not charged then
		busy[player] = nil
		return { Ok = false, Error = err }
	end

	local slots = services.EconomyService.Slots(player)
	local results = {}
	local best = 0
	for _ = 1, count do
		local result = Rng.roll(data.Pity, RollConfig.Pity, randInt, floor)
		local isNew = Collection.add(data, result.PowerId)
		if isNew and #data.Equipped < slots then
			Collection.equip(data, result.PowerId, slots)
		end
		data.Stats.TotalRolls += 1
		data.Stats.ByRarity[result.Rarity] = (data.Stats.ByRarity[result.Rarity] or 0) + 1
		data.Stats.BestRank = math.max(data.Stats.BestRank, result.Rank)
		table.insert(data.History, 1, { PowerId = result.PowerId, Rarity = result.Rarity, At = os.time() })
		while #data.History > GameConfig.Data.HistorySize do
			table.remove(data.History)
		end
		best = math.max(best, result.Rank)
		table.insert(results, {
			PowerId = result.PowerId,
			Rarity = result.Rarity,
			New = isNew,
			Guaranteed = result.Guaranteed,
		})
		if result.Rank >= ANNOUNCE_RANK then
			local power = Powers.ById[result.PowerId]
			for _, other in Players:GetPlayers() do
				services.RemoteService.Fire(
					Net.Events.Notify,
					other,
					`{player.DisplayName} rolled {power.Name} ({result.Rarity})!`,
					"rare"
				)
			end
		end
	end
	services.EconomyService.CheckMilestones(player)
	busy[player] = nil
	if best >= SAVE_RANK then
		task.spawn(services.PlayerDataService.Save, player)
	end
	services.EconomyService.Publish(player)
	return { Ok = true, Results = results, Snapshot = services.EconomyService.Snapshot(player) }
end

function RollService.Init(all: any)
	services = all
	local ok, err = Rng.validate()
	assert(ok, `[Roll] Invalid rarity or power configuration: {err}`)
end

function RollService.Start()
	services.RemoteService.Handle(Net.Functions.Roll, roll)
	Players.PlayerRemoving:Connect(function(player)
		busy[player] = nil
	end)
end

return RollService
