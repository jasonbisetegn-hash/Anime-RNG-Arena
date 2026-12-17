--!strict
-- Tiny assertion helpers shared by the specs.
local Assert = {}

function Assert.eq(actual: any, expected: any, label: string?)
	if actual ~= expected then
		error(`{label or "value"}: expected {tostring(expected)}, got {tostring(actual)}`, 2)
	end
end

function Assert.near(actual: number, expected: number, tolerance: number, label: string?)
	if math.abs(actual - expected) > tolerance then
		error(`{label or "value"}: expected {expected} ± {tolerance}, got {actual}`, 2)
	end
end

function Assert.truthy(value: any, label: string?)
	if not value then
		error(`{label or "value"} should be truthy`, 2)
	end
end

-- Deterministic integer generator (Park-Miller; products stay exact in doubles) so statistical tests are reproducible.
function Assert.seeded(seed: number): (number, number) -> number
	local state = seed % 2147483646 + 1
	return function(min: number, max: number): number
		state = (state * 48271) % 2147483647
		return min + math.floor((state - 1) / 2147483646 * (max - min + 1))
	end
end

return Assert
