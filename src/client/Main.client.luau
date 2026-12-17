--!nonstrict
-- Client entry point: starts state, HUD, windows, combat, effects, onboarding and station prompts.
local ProximityPromptService = game:GetService("ProximityPromptService")

local Controllers = script.Parent:WaitForChild("Controllers")
local Combat = require(Controllers:WaitForChild("Combat"))
local Effects = require(Controllers:WaitForChild("Effects"))
local Hud = require(Controllers:WaitForChild("Hud"))
local Inventory = require(Controllers:WaitForChild("Inventory"))
local Menus = require(Controllers:WaitForChild("Menus"))
local Onboarding = require(Controllers:WaitForChild("Onboarding"))
local Roll = require(Controllers:WaitForChild("Roll"))
local State = require(Controllers:WaitForChild("State"))

local windows = {
	Roll = function()
		Roll.Open()
	end,
	Inventory = function()
		Inventory.Open()
	end,
	Shop = Menus.Shop,
	Daily = Menus.Daily,
	Profile = Menus.Profile,
}

State.Start()
Hud.Init(windows)
local root = Hud.Root()
Roll.Init(root)
Inventory.Init(root)
Menus.Init(root)
Combat.Init(root)
Effects.Init()
Onboarding.Init(Hud, Combat)

-- Lobby stations open their window.
ProximityPromptService.PromptTriggered:Connect(function(prompt)
	local opens = prompt:GetAttribute("Opens")
	local open = opens and windows[opens]
	if open then
		open()
	end
end)
