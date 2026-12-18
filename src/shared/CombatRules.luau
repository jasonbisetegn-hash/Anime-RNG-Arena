--!strict
-- Server-side hit rules. Pure geometry on tables with X, Y and Z (Roblox Vector3 values work too),
-- so the same rules run in the game and in tests. The server always uses its own positions; the
-- client only supplies an aim direction (and, for Blast, a distance), which is validated here.

local function import(path: string): any
	if script ~= nil then
		local node: any = script.Parent
		for part in string.gmatch(path, "[^/]+") do
			node = node:WaitForChild(part)
		end
		return require(node)
	end
	return (require :: any)(`./{path}`)
end

local GameConfig = import("Config/Game")

export type Vec = { X: number, Y: number, Z: number }
export type Candidate = { Id: any, Position: Vec }
export type Spec = {
	Kind: string,
	Range: number,
	Width: number?,
	Arc: number?,
	Radius: number?,
	Pierce: boolean?,
}

local BODY = 2.5 -- target body radius added to every hit shape

local CombatRules = {}

local function finite(n: any): boolean
	return type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge
end

-- A unit vector on the horizontal plane from a client-supplied direction, or nil if invalid.
function CombatRules.aim(value: any): Vec?
	if typeof(value) ~= "Vector3" and type(value) ~= "table" then
		return nil
	end
	local x, z = (value :: any).X, (value :: any).Z
	if not finite(x) or not finite(z) then
		return nil
	end
	local length = math.sqrt(x * x + z * z)
	if length < 0.05 then
		return nil
	end
	return { X = x / length, Y = 0, Z = z / length }
end

local function sub(a: Vec, b: Vec): Vec
	return { X = a.X - b.X, Y = a.Y - b.Y, Z = a.Z - b.Z }
end

local function length(v: Vec): number
	return math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
end

-- True when `position` is inside the lobby (safe zone).
function CombatRules.inLobby(position: Vec, world: any?): boolean
	local w = world or GameConfig.World
	local c, size = w.LobbyCenter, w.LobbySize
	return math.abs(position.X - c[1]) <= size[1] / 2
		and math.abs(position.Z - c[3]) <= size[2] / 2
		and position.Y > c[2] - 8
end

-- Where a Blast lands: `distance` (client wish) clamped to the power's range along the aim.
function CombatRules.blastCenter(origin: Vec, aim: Vec, spec: Spec, distance: any): Vec
	local d = if finite(distance) then math.clamp(distance, 4, spec.Range) else spec.Range
	return { X = origin.X + aim.X * d, Y = origin.Y, Z = origin.Z + aim.Z * d }
end

-- Candidates hit by `spec` used at `origin` towards `aim`, nearest first.
function CombatRules.targets(spec: Spec, origin: Vec, aim: Vec, candidates: { Candidate }, distance: any?): { any }
	local hits: { { Id: any, Order: number } } = {}
	for _, candidate in candidates do
		local offset = sub(candidate.Position, origin)
		local flat = { X = offset.X, Y = 0, Z = offset.Z }
		local flatDistance = length(flat)
		local vertical = math.abs(offset.Y)
		local order: number? = nil
		if spec.Kind == "Melee" then
			local reach = spec.Range + BODY
			if flatDistance <= reach and vertical <= 8 then
				local along = flat.X * aim.X + flat.Z * aim.Z
				local angle = if flatDistance < 0.001
					then 0
					else math.deg(math.acos(math.clamp(along / flatDistance, -1, 1)))
				if flatDistance <= BODY or angle <= (spec.Arc or 90) / 2 then
					order = flatDistance
				end
			end
		elseif spec.Kind == "Projectile" or spec.Kind == "Dash" then
			local along = flat.X * aim.X + flat.Z * aim.Z
			if along >= -BODY and along <= spec.Range + BODY and vertical <= 10 then
				local side = math.abs(flat.X * aim.Z - flat.Z * aim.X)
				if side <= (spec.Width or 4) / 2 + BODY then
					order = along
				end
			end
		elseif spec.Kind == "Burst" then
			if length(offset) <= (spec.Radius or 0) + BODY then
				order = length(offset)
			end
		elseif spec.Kind == "Blast" then
			local center = CombatRules.blastCenter(origin, aim, spec, distance)
			local fromCenter = sub(candidate.Position, center)
			fromCenter.Y = math.max(0, math.abs(fromCenter.Y) - 6) -- forgiving vertically
			if length(fromCenter) <= (spec.Radius or 0) + BODY then
				order = length(fromCenter)
			end
		end
		if order then
			table.insert(hits, { Id = candidate.Id, Order = order })
		end
	end
	table.sort(hits, function(a, b)
		return a.Order < b.Order
	end)
	local ids = {}
	for _, hit in hits do
		table.insert(ids, hit.Id)
		if spec.Kind == "Projectile" and not spec.Pierce then
			break
		end
	end
	return ids
end

-- Cooldown check with a small allowance for network jitter.
function CombatRules.ready(lastUsed: number?, cooldown: number, now: number): boolean
	return lastUsed == nil or now - lastUsed >= cooldown - 0.1
end

-- Knockback velocity (horizontal push plus a little lift) away from `from`.
function CombatRules.knockback(from: Vec, to: Vec, strength: number): Vec
	local dx, dz = to.X - from.X, to.Z - from.Z
	local d = math.sqrt(dx * dx + dz * dz)
	if d < 0.01 then
		dx, dz, d = 0, 1, 1
	end
	return { X = dx / d * strength, Y = math.min(30, strength * 0.35), Z = dz / d * strength }
end

return CombatRules
