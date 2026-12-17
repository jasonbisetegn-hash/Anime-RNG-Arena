--!strict
-- Visual identity: dark panels, strong accents, rarity colours from Config/Rarities.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Rarities = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Rarities"))

local rarity: { [string]: Color3 } = {}
for _, entry in Rarities.List do
	rarity[entry.Id] = Color3.fromRGB(entry.Color[1], entry.Color[2], entry.Color[3])
end

return table.freeze({
	Font = Enum.Font.GothamMedium,
	FontBold = Enum.Font.GothamBold,
	FontBlack = Enum.Font.GothamBlack,

	Radius = 12,
	DesignSize = Vector2.new(1280, 720), -- layouts are authored at this size and scaled to the screen

	Background = Color3.fromRGB(12, 10, 20),
	Panel = Color3.fromRGB(24, 20, 38),
	PanelLight = Color3.fromRGB(38, 32, 58),
	Stroke = Color3.fromRGB(86, 70, 130),
	Text = Color3.fromRGB(244, 240, 255),
	TextDark = Color3.fromRGB(20, 16, 30),
	Muted = Color3.fromRGB(160, 150, 190),

	Accent = Color3.fromRGB(150, 90, 255),
	Cyan = Color3.fromRGB(60, 220, 255),
	Orange = Color3.fromRGB(255, 140, 40),
	Green = Color3.fromRGB(70, 210, 120),
	Red = Color3.fromRGB(230, 60, 80),
	Blue = Color3.fromRGB(70, 140, 255),
	Purple = Color3.fromRGB(150, 90, 255),
	Gold = Color3.fromRGB(255, 196, 70),
	Grey = Color3.fromRGB(100, 96, 120),

	Coin = Color3.fromRGB(255, 205, 70),
	Shard = Color3.fromRGB(120, 230, 255),
	Token = Color3.fromRGB(255, 120, 200),

	Rarity = table.freeze(rarity),
})
