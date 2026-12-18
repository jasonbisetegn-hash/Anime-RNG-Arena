--!strict
-- Tunable game rules. Server code reads these; clients read them for display only.

return table.freeze({
	Name = "Anime RNG Arena",
	Tagline = "ROLL. UNLOCK. FIGHT. ASCEND.",
	Version = "0.1.1",

	-- Temporary startup diagnostics: prints service order, map build and spawning to Output.
	-- Set BootLog = false once Studio play-testing has confirmed startup.
	Debug = {
		BootLog = true,
	},

	Data = {
		StoreName = "ARA_PlayerData_v1",
		KeyPrefix = "Player_",
		ForceMockInStudio = false, -- true = never touch real DataStores from Studio
		AutosaveInterval = 90,
		SessionLockTimeout = 900, -- a lock older than this (crashed server) can be reclaimed
		LockAttempts = 5,
		LockRetryDelay = 4,
		RequestRetries = 3,
		ShutdownTimeout = 25,
		HistorySize = 20,
		ReceiptMemory = 100, -- recent purchase ids kept to refuse duplicate grants
	},

	-- Requests per player per remote: bucket of Capacity refilled at PerSecond.
	RateLimits = {
		Default = { Capacity = 8, PerSecond = 2 },
		Roll = { Capacity = 6, PerSecond = 3 },
		Action = { Capacity = 12, PerSecond = 8 },
	},

	Roll = {
		CoinCost = 50,
		MultiCount = 10, -- "Roll x10" costs MultiCount single rolls
		LuckyCost = 40, -- shards: one roll guaranteed Rare or better
		LuckyFloor = "Rare",
		-- Pity: after Rolls rolls in a row without this rarity or better, the next roll is guaranteed
		-- to be this rarity or better (drawn with the normal odds among those rarities).
		Pity = {
			{ Rarity = "Epic", Rolls = 50 },
			{ Rarity = "Legendary", Rolls = 200 },
			{ Rarity = "Mythical", Rolls = 1000 },
		},
		-- One-time rewards for total rolls.
		Milestones = {
			{ Rolls = 10, Coins = 150, Shards = 0, Tokens = 0 },
			{ Rolls = 25, Coins = 0, Shards = 20, Tokens = 0 },
			{ Rolls = 50, Coins = 300, Shards = 0, Tokens = 2 },
			{ Rolls = 100, Coins = 0, Shards = 60, Tokens = 3 },
			{ Rolls = 250, Coins = 1000, Shards = 100, Tokens = 5 },
			{ Rolls = 500, Coins = 2000, Shards = 250, Tokens = 10 },
			{ Rolls = 1000, Coins = 5000, Shards = 600, Tokens = 20 },
		},
	},

	Economy = {
		StartCoins = 500,
		PassiveCoins = 10, -- every PassiveSeconds while in the game
		PassiveSeconds = 60,
		KillCoins = 30,
		KillXP = 40,
		RoundWinCoins = 200,
		RoundWinXP = 150,
		RoundPlayCoins = 25, -- everyone who landed a hit in the round
		BoostMultiplier = 2, -- coin boost product
	},

	Progression = {
		BaseXP = 100, -- XP needed for level 2; grows by Growth per level
		Growth = 1.18,
		MaxLevel = 100,
		LevelUpCoins = 40, -- times the new level / 5, rounded up
	},

	Rebirth = {
		BaseLevel = 25, -- level needed for the first rebirth; +LevelStep each rebirth
		LevelStep = 10,
		Bonus = 0.1, -- +10% coins and XP per rebirth (permanent)
		ShardReward = 50,
	},

	Daily = {
		-- Day 1..7 of a streak; day 7 repeats. A missed day restarts at day 1.
		Rewards = {
			{ Coins = 100, Shards = 0, Tokens = 0 },
			{ Coins = 150, Shards = 5, Tokens = 0 },
			{ Coins = 200, Shards = 0, Tokens = 1 },
			{ Coins = 250, Shards = 10, Tokens = 0 },
			{ Coins = 300, Shards = 0, Tokens = 2 },
			{ Coins = 400, Shards = 20, Tokens = 0 },
			{ Coins = 600, Shards = 30, Tokens = 3 },
		},
	},

	Equip = {
		BaseSlots = 3,
		PassSlots = 1, -- extra slot from the game pass
	},

	Combat = {
		MaxHealth = 100,
		Basic = { Damage = 6, Range = 9, Arc = 90, Cooldown = 0.45, Knockback = 12 },
		Dodge = { Cooldown = 2.2, Invulnerable = 0.35, Distance = 22 },
		RespawnTime = 4,
		KillCreditSeconds = 12, -- last attacker within this time gets the kill
		RangeSlack = 4, -- extra studs allowed for movement between client and server
		SafeRegen = 25, -- health per second inside the lobby
	},

	Round = {
		Duration = 180,
		Intermission = 12,
	},

	-- World layout. The arena is a disc at Arena.Center; the lobby (safe zone) sits to the south.
	World = {
		ArenaCenter = { 0, 0, 0 },
		ArenaRadius = 95,
		LobbyCenter = { 0, 0, -150 },
		LobbySize = { 110, 70 }, -- X by Z
		KillY = -60,
	},
})
