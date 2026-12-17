--!strict
local Assert = require("./Assert")
local CombatRules = require("../../src/shared/CombatRules")
local Powers = require("../../src/shared/Config/Powers")

local function v(x: number, y: number, z: number): any
	return { X = x, Y = y, Z = z }
end

local ORIGIN = v(0, 0, 0)
local NORTH = v(0, 0, 1)

local function ids(list: { any }): string
	return table.concat(list, ",")
end

return {
	["aim is normalised and invalid aims are refused"] = function()
		local aim = CombatRules.aim(v(3, 5, 4)) :: any
		Assert.near(aim.X, 0.6, 1e-9)
		Assert.eq(aim.Y, 0)
		Assert.eq(CombatRules.aim(v(0, 1, 0)), nil, "straight up")
		Assert.eq(CombatRules.aim(v(0 / 0, 0, 1)), nil, "NaN")
		Assert.eq(CombatRules.aim(v(math.huge, 0, 1)), nil, "infinite")
		Assert.eq(CombatRules.aim("north"), nil, "wrong type")
	end,
	["melee hits within range and arc only"] = function()
		local spec = Powers.ById.StoneFist -- range 10, arc 80
		local hits = CombatRules.targets(spec, ORIGIN, NORTH, {
			{ Id = "front", Position = v(0, 0, 8) },
			{ Id = "behind", Position = v(0, 0, -8) },
			{ Id = "far", Position = v(0, 0, 20) },
			{ Id = "side", Position = v(8, 0, 1) },
		})
		Assert.eq(ids(hits), "front")
	end,
	["a single projectile hits the nearest target in its lane"] = function()
		local spec = Powers.ById.WindStrike -- range 40, width 5
		local hits = CombatRules.targets(spec, ORIGIN, NORTH, {
			{ Id = "far", Position = v(0, 0, 30) },
			{ Id = "near", Position = v(1, 0, 12) },
			{ Id = "wide", Position = v(10, 0, 10) },
		})
		Assert.eq(ids(hits), "near")
	end,
	["piercing projectiles and dashes hit the whole lane in order"] = function()
		local spec = Powers.ById.FlameWheel
		local hits = CombatRules.targets(spec, ORIGIN, NORTH, {
			{ Id = "b", Position = v(0, 0, 30) },
			{ Id = "a", Position = v(1, 0, 10) },
			{ Id = "out", Position = v(0, 0, 80) },
		})
		Assert.eq(ids(hits), "a,b")
		local dash = CombatRules.targets(Powers.ById.QuickDash, ORIGIN, NORTH, {
			{ Id = "a", Position = v(0, 0, 20) },
			{ Id = "b", Position = v(0, 0, 5) },
		})
		Assert.eq(ids(dash), "b,a")
	end,
	["bursts hit everyone around the user"] = function()
		local spec = Powers.ById.FlameBurst -- radius 11
		local hits = CombatRules.targets(spec, ORIGIN, NORTH, {
			{ Id = "in", Position = v(-9, 0, 0) },
			{ Id = "out", Position = v(20, 0, 0) },
		})
		Assert.eq(ids(hits), "in")
	end,
	["blasts land at the aimed distance, clamped to range"] = function()
		local spec = Powers.ById.StormBreaker -- range 35, radius 12
		local center = CombatRules.blastCenter(ORIGIN, NORTH, spec, 500)
		Assert.eq(center.Z, 35)
		local hits = CombatRules.targets(spec, ORIGIN, NORTH, {
			{ Id = "target", Position = v(0, 0, 20) },
			{ Id = "self-side", Position = v(0, 0, 2) },
		}, 20)
		Assert.eq(ids(hits), "target")
	end,
	["vertical separation prevents melee through floors"] = function()
		local hits = CombatRules.targets(Powers.ById.StoneFist, ORIGIN, NORTH, {
			{ Id = "above", Position = v(0, 20, 5) },
		})
		Assert.eq(#hits, 0)
	end,
	["the lobby is a safe zone"] = function()
		local world = { LobbyCenter = { 0, 6, -150 }, LobbySize = { 110, 70 } }
		Assert.eq(CombatRules.inLobby(v(10, 8, -150), world), true)
		Assert.eq(CombatRules.inLobby(v(0, 3, 0), world), false)
		Assert.eq(CombatRules.inLobby(v(0, -20, -150), world), false, "below the lobby")
	end,
	["cooldowns allow only a little jitter"] = function()
		Assert.eq(CombatRules.ready(nil, 3, 0), true)
		Assert.eq(CombatRules.ready(10, 3, 12.5), false)
		Assert.eq(CombatRules.ready(10, 3, 12.95), true)
	end,
	["knockback pushes away from the source"] = function()
		local push = CombatRules.knockback(ORIGIN, v(0, 0, 5), 40)
		Assert.near(push.Z, 40, 1e-9)
		Assert.truthy(push.Y > 0, "lift")
	end,
}
