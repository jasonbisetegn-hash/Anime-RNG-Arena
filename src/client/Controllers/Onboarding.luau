--!nonstrict
-- First-session guide: an objective line and a glowing beam to the next place to go.
--   1. Roll your first power at the Roll Altar.
--   2. Cross the bridge into the arena.
--   3. Use a power (1-4, or tap it) on a training dummy or a player.
-- The server grants the tutorial reward once (it checks the player has rolled).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatRules = require(Shared:WaitForChild("CombatRules"))
local Net = require(Shared:WaitForChild("Net"))

local State = require(script.Parent:WaitForChild("State"))

local player = Players.LocalPlayer

local Onboarding = {}

local usedPower = false
local completing = false
local guide -- { beam, a0, a1 }

local function target(name: string): BasePart?
	local world = Workspace:FindFirstChild("World")
	return world and world:FindFirstChild(name)
end

local function point(part: BasePart?)
	local character = player.Character
	local r = character and character:FindFirstChild("HumanoidRootPart")
	if part == nil or r == nil then
		if guide then
			guide.beam.Enabled = false
		end
		return
	end
	if guide == nil or guide.a0.Parent ~= r then
		if guide then
			guide.beam:Destroy()
			guide.a0:Destroy()
			guide.a1:Destroy()
		end
		local a0 = Instance.new("Attachment")
		a0.Parent = r
		local a1 = Instance.new("Attachment")
		local beam = Instance.new("Beam")
		beam.Attachment0 = a0
		beam.Attachment1 = a1
		beam.Width0 = 1.2
		beam.Width1 = 1.2
		beam.FaceCamera = true
		beam.LightEmission = 1
		beam.Color = ColorSequence.new(Color3.fromRGB(255, 210, 90))
		beam.Transparency = NumberSequence.new(0.3)
		beam.TextureSpeed = 2
		beam.Parent = r
		guide = { beam = beam, a0 = a0, a1 = a1 }
	end
	guide.a1.Parent = part
	guide.beam.Enabled = true
end

local function step(hud)
	local s = State.Snapshot
	if s == nil or s.TutorialDone then
		hud.SetObjective(nil)
		point(nil)
		return false
	end
	local character = player.Character
	local r = character and character:FindFirstChild("HumanoidRootPart")
	if s.Stats.TotalRolls == 0 then
		hud.SetObjective("1/3  Follow the light to the Roll Altar and roll your first power")
		point(target("Roll Altar"))
	elseif r and CombatRules.inLobby(r.Position) and not usedPower then
		hud.SetObjective("2/3  Cross the bridge into the arena")
		point(target("Bridge"))
	elseif not usedPower then
		hud.SetObjective("3/3  Press 1 (or tap your power) to hit a training dummy")
		point(nil)
	elseif not completing then
		completing = true
		point(nil)
		task.spawn(function()
			local response = State.Invoke(Net.Functions.CompleteTutorial)
			if not response.Ok then
				completing = false
			end
		end)
	end
	return true
end

function Onboarding.Init(hud, combat)
	combat.OnUsed(function()
		usedPower = true
	end)
	task.spawn(function()
		while true do
			local active = step(hud)
			task.wait(if active then 0.5 else 3)
		end
	end)
end

return Onboarding
