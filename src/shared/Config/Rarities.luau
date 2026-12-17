--!strict
-- Rarity tiers, lowest first. Weights are in units of 0.001% (they total 100,000 = 100%), so the
-- odds shown to players are exactly the odds used by the server. Rng.validate checks the total.

export type Rarity = {
	Id: string,
	Name: string,
	Rank: number,
	Weight: number,
	Color: { number }, -- RGB 0-255
	Shards: number, -- shards per converted duplicate
}

local list: { Rarity } = {
	{ Id = "Common", Name = "Common", Rank = 1, Weight = 50000, Color = { 168, 176, 190 }, Shards = 1 },
	{ Id = "Uncommon", Name = "Uncommon", Rank = 2, Weight = 25000, Color = { 88, 214, 122 }, Shards = 2 },
	{ Id = "Rare", Name = "Rare", Rank = 3, Weight = 14000, Color = { 64, 156, 255 }, Shards = 4 },
	{ Id = "Epic", Name = "Epic", Rank = 4, Weight = 7000, Color = { 176, 92, 255 }, Shards = 10 },
	{ Id = "Legendary", Name = "Legendary", Rank = 5, Weight = 3000, Color = { 255, 176, 32 }, Shards = 25 },
	{ Id = "Mythical", Name = "Mythical", Rank = 6, Weight = 900, Color = { 255, 64, 96 }, Shards = 75 },
	{ Id = "Celestial", Name = "Celestial", Rank = 7, Weight = 100, Color = { 120, 255, 240 }, Shards = 250 },
}

local byId: { [string]: Rarity } = {}
for _, rarity in list do
	byId[rarity.Id] = rarity
end

return table.freeze({
	List = list,
	ById = byId,
	TotalWeight = 100000,
})
