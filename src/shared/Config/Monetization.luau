--!strict
-- Game passes and developer products. Id 0 = not created yet: the shop shows it as unavailable and
-- nothing can be bought. To enable one, create it on the Creator Dashboard and paste its id here.
-- Rewards are granted only by the server (MonetizationService). Nothing sold changes roll odds.

return table.freeze({
	Passes = {
		VIP = {
			Id = 0,
			Name = "VIP",
			Description = "+25% coins from every source, a VIP chat tag and a gold nameplate.",
			CoinMultiplier = 1.25,
		},
		ExtraSlot = {
			Id = 0,
			Name = "Extra Power Slot",
			Description = "Equip a 4th power.",
		},
		Nameplate = {
			Id = 0,
			Name = "Premium Nameplate",
			Description = "An animated rainbow nameplate above your head.",
		},
	},
	Products = {
		Rolls10 = {
			Id = 0,
			Name = "10 Roll Tokens",
			Description = "10 normal rolls (same odds as coin rolls).",
			Tokens = 10,
		},
		Rolls50 = {
			Id = 0,
			Name = "50 Roll Tokens",
			Description = "50 normal rolls (same odds as coin rolls).",
			Tokens = 50,
		},
		Shards100 = {
			Id = 0,
			Name = "100 Shards",
			Description = "Shards for Lucky Rolls (Rare or better).",
			Shards = 100,
		},
		CoinBoost = {
			Id = 0,
			Name = "2x Coins (30 min)",
			Description = "Double coins from every source for 30 minutes. Stacks by adding time.",
			BoostMinutes = 30,
		},
	},
})
