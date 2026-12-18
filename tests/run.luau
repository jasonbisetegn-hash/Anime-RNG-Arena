--!strict
-- Minimal dependency-free test runner for Lune. Run from the project root: lune run tests/run
-- Add each spec module's name to SPEC_NAMES. A spec returns { [testName]: () -> () }; a test fails by erroring.
-- Only pure modules (no Roblox services at require time) can be tested here.
local process = require("@lune/process")

-- Set ARA_TEST_TRACE=1 to print each test before it runs (finds a test that never returns).
local TRACE = process.env.ARA_TEST_TRACE == "1"

-- Spec modules, loaded in this order (tests/Unit/<Name>.spec.luau).
local SPEC_NAMES = {
	"Config",
	"Rng",
	"Collection",
	"Progression",
	"CombatRules",
	"Data",
}

-- Keep per-test diagnostics on the same stream as results. PowerShell converts
-- each native stderr line to a separate error record when capturing CI output.
local function trace(text: string)
	if TRACE then
		print(text)
	end
end

local SPECS: { [string]: { [string]: () -> () } } = {}
for _, name in SPEC_NAMES do
	trace(`LOAD {name}`)
	SPECS[name] = (require :: any)(`./Unit/{name}.spec`)
end
trace("specs loaded")

local passed, failed = 0, 0
for _, specName in SPEC_NAMES do
	-- Luau dictionary iteration order can vary between runs. Sort within each suite
	-- so the last trace and its predecessors can be reproduced on another machine.
	local names = {}
	for name in SPECS[specName] do
		table.insert(names, name)
	end
	table.sort(names)
	for _, testName in names do
		local test = SPECS[specName][testName]
		trace(`RUN {specName} > {testName}`)
		local ok, err = pcall(test)
		if ok then
			passed += 1
		else
			failed += 1
			print(`FAIL {specName} > {testName}: {err}`)
		end
	end
end

print(`{passed} passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
