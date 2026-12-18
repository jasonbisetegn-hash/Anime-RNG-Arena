--!strict
-- Server entry point: initialises then starts every service in ORDER.
local ServerScriptService = game:GetService("ServerScriptService")

local Services = ServerScriptService:WaitForChild("Server"):WaitForChild("Services")

local ORDER: { string } = {
	"RemoteService",
	"PlayerDataService",
	"MonetizationService",
	"EconomyService",
	"RollService",
	"InventoryService",
	"ArenaService",
	"CombatService",
	"RoundService",
	"LeaderboardService",
}

local services: { [string]: any } = {}
for _, name in ORDER do
	services[name] = require(Services:WaitForChild(name)) :: any
end
for _, name in ORDER do
	if services[name].Init then
		services[name].Init(services)
	end
end
for _, name in ORDER do
	if services[name].Start then
		services[name].Start()
	end
end
print("[Anime RNG Arena] server ready")
