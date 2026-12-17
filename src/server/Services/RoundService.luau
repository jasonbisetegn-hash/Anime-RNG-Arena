--!strict
-- Timed arena rounds. During a round, kills are counted; when it ends the top killer (ties share)
-- wins and everyone who landed a hit gets a participation reward. Round state is published as
-- Workspace attributes (RoundState, RoundEndsAt, RoundLeader) for the HUD.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("Config"):WaitForChild("Game"))

local Round = GameConfig.Round
local Economy = GameConfig.Economy

local RoundService = {}

local services: any
local kills: { [Player]: number } = {}
local fought: { [Player]: boolean } = {}

local function leader(): (number, { Player })
	local best, leaders = 0, {}
	for player, count in kills do
		if player.Parent then
			if count > best then
				best, leaders = count, { player }
			elseif count == best and count > 0 then
				table.insert(leaders, player)
			end
		end
	end
	return best, leaders
end

local function publishLeader()
	local best, leaders = leader()
	if best == 0 then
		Workspace:SetAttribute("RoundLeader", "")
	else
		local names = {}
		for _, player in leaders do
			table.insert(names, player.DisplayName)
		end
		Workspace:SetAttribute("RoundLeader", `{table.concat(names, ", ")} ({best})`)
	end
end

local function finish()
	local best, winners = leader()
	for player in fought do
		if player.Parent and table.find(winners, player) == nil then
			services.EconomyService.Reward(player, { Coins = Economy.RoundPlayCoins, XP = 20 }, true)
		end
	end
	if best > 0 then
		local names = {}
		for _, player in winners do
			local data = services.PlayerDataService.Get(player)
			if data then
				data.Stats.Wins += 1
				services.EconomyService.Reward(player, { Coins = Economy.RoundWinCoins, XP = Economy.RoundWinXP }, true)
			end
			table.insert(names, player.DisplayName)
		end
		for _, player in Players:GetPlayers() do
			services.EconomyService.Notify(
				player,
				`Round over! {table.concat(names, " and ")} won with {best} kill{if best == 1 then "" else "s"}.`,
				"rare"
			)
		end
	else
		for _, player in Players:GetPlayers() do
			services.EconomyService.Notify(player, "Round over! No one scored a kill.", "info")
		end
	end
	table.clear(kills)
	table.clear(fought)
	publishLeader()
end

function RoundService.Init(all: any)
	services = all
end

function RoundService.Start()
	services.CombatService.OnKill(function(killer: Player)
		if Workspace:GetAttribute("RoundState") == "Fight" then
			kills[killer] = (kills[killer] or 0) + 1
			publishLeader()
		end
	end)
	services.CombatService.OnHit(function(attacker: Player)
		fought[attacker] = true
	end)
	Players.PlayerRemoving:Connect(function(player)
		kills[player] = nil
		fought[player] = nil
		publishLeader()
	end)
	task.spawn(function()
		while true do
			Workspace:SetAttribute("RoundState", "Fight")
			Workspace:SetAttribute("RoundEndsAt", Workspace:GetServerTimeNow() + Round.Duration)
			publishLeader()
			task.wait(Round.Duration)
			local ok, err = pcall(finish)
			if not ok then
				warn(`[Round] finish failed: {err}`)
			end
			Workspace:SetAttribute("RoundState", "Intermission")
			Workspace:SetAttribute("RoundEndsAt", Workspace:GetServerTimeNow() + Round.Intermission)
			task.wait(Round.Intermission)
		end
	end)
end

return RoundService
