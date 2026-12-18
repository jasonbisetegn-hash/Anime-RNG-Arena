--!nonstrict
-- Power icon and card visuals shared by the roll reveal, inventory and ability bar. Uses the
-- power's uploaded Icon when it has one, otherwise its glyph on a rarity gradient.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Powers = require(Config:WaitForChild("Powers"))
local Rarities = require(Config:WaitForChild("Rarities"))

local Components = require(script.Parent:WaitForChild("Components"))
local Theme = require(script.Parent:WaitForChild("Theme"))

local make = Components.make

local PowerCard = {}

function PowerCard.color(rarityId: string): Color3
	return Theme.Rarity[rarityId] or Theme.Grey
end

-- Square icon. locked = silhouette for powers not yet owned.
function PowerCard.icon(parent: Instance, powerId: string, size: number, locked: boolean?)
	local power = Powers.ById[powerId]
	local color = PowerCard.color(power.Rarity)
	local frame = make("Frame", {
		Name = "Icon",
		Size = UDim2.fromOffset(size, size),
		BackgroundColor3 = if locked then Theme.PanelLight else color,
		BorderSizePixel = 0,
		Parent = parent,
	})
	Components.corner(math.floor(size * 0.18)).Parent = frame
	if not locked then
		make("UIGradient", {
			Rotation = 120,
			Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.25), color:Lerp(Color3.new(0, 0, 0), 0.55)),
			Parent = frame,
		})
		local stroke = Components.stroke(color:Lerp(Color3.new(1, 1, 1), 0.4), math.max(1, math.floor(size / 40)))
		stroke.Parent = frame
	end
	if power.Icon ~= "" and not locked then
		make("ImageLabel", {
			BackgroundTransparency = 1,
			Image = power.Icon,
			Size = UDim2.fromScale(0.9, 0.9),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			ScaleType = Enum.ScaleType.Fit,
			Parent = frame,
		})
	else
		Components.label({
			Text = if locked then "?" else power.Glyph,
			Font = Theme.FontBlack,
			TextScaled = true,
			TextColor3 = if locked then Theme.Muted else Color3.new(1, 1, 1),
			TextStrokeTransparency = if locked then 1 else 0.4,
			Size = UDim2.fromScale(0.7, 0.7),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Parent = frame,
		})
	end
	return frame
end

function PowerCard.rarityName(rarityId: string): string
	return Rarities.ById[rarityId].Name
end

-- One line describing how a power hits.
function PowerCard.shape(power: any): string
	if power.Kind == "Melee" then
		return `Melee · {power.Range} studs · {power.Arc}° arc`
	elseif power.Kind == "Projectile" then
		return `Projectile · {power.Range} studs` .. (if power.Pierce then " · pierces" else "")
	elseif power.Kind == "Dash" then
		return `Dash · {power.Range} studs · hits along the path`
	elseif power.Kind == "Burst" then
		return `Burst · {power.Radius} stud radius around you`
	end
	return `Blast · up to {power.Range} studs away · {power.Radius} stud radius`
end

return PowerCard
