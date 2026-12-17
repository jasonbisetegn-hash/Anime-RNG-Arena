--!strict
-- Names of every remote. The server creates them in ReplicatedStorage.Remotes; clients wait for them.
-- Client -> server calls are RemoteFunctions returning { Ok: boolean, Error: string?, ... }.
return table.freeze({
	FolderName = "Remotes",
	Functions = table.freeze({
		GetProfile = "GetProfile",
		Roll = "Roll", -- (mode: "Coins" | "Token" | "Lucky", count: number)
		Equip = "Equip", -- (powerId)
		Unequip = "Unequip", -- (powerId)
		Convert = "Convert", -- (powerId?, maxRank?)
		ClaimDaily = "ClaimDaily",
		Rebirth = "Rebirth",
		CompleteTutorial = "CompleteTutorial",
	}),
	Events = table.freeze({
		ProfileUpdated = "ProfileUpdated", -- server -> client: snapshot
		Notify = "Notify", -- server -> client: (text, kind)
		CombatFx = "CombatFx", -- server -> all: (data)
		Killfeed = "Killfeed", -- server -> all: (killer, victim, powerName)
	}),
	ClientEvents = table.freeze({
		Action = "Action", -- ("Basic", aim) | ("Ability", slot, aim, distance) | ("Dodge")
	}),
})
