--!strict
-- Server entry point: requires, initialises, then starts every service in ORDER.
-- ArenaService comes first so the map exists before anything else runs (including DataStore calls,
-- which can yield). SpawnService comes last so characters load only after the map is built and
-- every service has connected its player and character handlers.
-- Each service runs in its own xpcall: a failing service is reported and skipped instead of
-- stopping every service after it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Game"))
local Services = ServerScriptService:WaitForChild("Server"):WaitForChild("Services")

local ORDER: { string } = {
	"ArenaService",
	"RemoteService",
	"PlayerDataService",
	"MonetizationService",
	"EconomyService",
	"RollService",
	"InventoryService",
	"CombatService",
	"RoundService",
	"LeaderboardService",
	"SpawnService",
}

local function log(message: string)
	if GameConfig.Debug.BootLog then
		print(`[Boot] {message}`)
	end
end

local services: { [string]: any } = {}
local failed: { [string]: boolean } = {}

local function run(stage: string, name: string, fn: () -> ())
	local started = os.clock()
	log(`{stage} {name}...`)
	local ok, err = xpcall(fn, debug.traceback)
	if ok then
		log(`{stage} {name} ok ({math.round((os.clock() - started) * 1000)} ms)`)
	else
		failed[name] = true
		warn(`[Boot] {stage} {name} FAILED: {err}`)
	end
end

log(`starting Anime RNG Arena {GameConfig.Version}`)
for _, name in ORDER do
	run("require", name, function()
		services[name] = require(Services:WaitForChild(name)) :: any
	end)
end
for _, name in ORDER do
	local service = services[name]
	if not failed[name] and service.Init then
		run("Init", name, function()
			service.Init(services)
		end)
	end
end
for _, name in ORDER do
	local service = services[name]
	if not failed[name] and service.Start then
		run("Start", name, function()
			service.Start()
		end)
	end
end

local count = 0
for _ in failed do
	count += 1
end
if count == 0 then
	print("[Anime RNG Arena] server ready")
else
	warn(`[Anime RNG Arena] server started with {count} failed service(s); see the [Boot] warnings above`)
end
