--[[
	Builds furniture models out of parts, applies mutation looks, and adds the
	floating name/rarity/income label.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local ItemBuilder = {}

local COSMIC_A = Color3.fromRGB(60, 20, 120)
local COSMIC_B = Color3.fromRGB(80, 220, 255)

local function applyMutation(part: BasePart, mutation: string, index: number)
	if mutation == "Gold" then
		part.Color = Color3.fromRGB(255, 200, 45)
		part.Material = Enum.Material.Foil
		part.Reflectance = 0.15
	elseif mutation == "Diamond" then
		part.Color = Color3.fromRGB(165, 235, 255)
		part.Material = Enum.Material.Glass
		part.Transparency = math.max(part.Transparency, 0.2)
		part.Reflectance = 0.3
	elseif mutation == "Rainbow" then
		if part.Material ~= Enum.Material.Neon then
			part.Material = Enum.Material.SmoothPlastic
		end
	elseif mutation == "Cosmic" then
		part.Color = COSMIC_A:Lerp(COSMIC_B, (index % 4) / 3)
		part.Material = if index % 2 == 0 then Enum.Material.Neon else Enum.Material.SmoothPlastic
	end
end

local function textLabel(parent: Instance, text: string, color: Color3, order: number, height: number)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.new(1, 0, height, 0)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.Text = text
	label.TextColor3 = color
	label.TextStrokeTransparency = 0
	label.LayoutOrder = order
	label.Parent = parent
	return label
end

--[[
	opts:
		price: number?   -- show a price line (conveyor items)
		noLabel: boolean? -- skip the billboard (carried items)
]]
function ItemBuilder.build(itemId: string, mutation: string?, opts: { [string]: any }?): Model
	local options = opts or {}
	local mut = mutation or "None"
	local def = Config.Items[itemId]
	assert(def, "Unknown item " .. tostring(itemId))

	local model = Instance.new("Model")
	model.Name = def.name
	model:SetAttribute("ItemId", itemId)
	model:SetAttribute("Mutation", mut)

	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.new(4, 0.2, 4)
	root.CFrame = CFrame.new()
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanTouch = false
	root.CanQuery = false
	root.Parent = model
	model.PrimaryPart = root

	local top = 0
	for index, pd in def.parts do
		local part = Instance.new("Part")
		part.Name = "Piece"
		part.Anchored = true
		part.Size = pd.size
		part.Color = pd.color
		part.Material = pd.material
		part.Transparency = pd.transparency or 0
		part.Reflectance = pd.reflectance or 0
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		if pd.shape == "Ball" then
			part.Shape = Enum.PartType.Ball
		elseif pd.shape == "Cylinder" then
			part.Shape = Enum.PartType.Cylinder
		end
		local rot = pd.rot or Vector3.zero
		part.CFrame = CFrame.new(pd.pos) * CFrame.Angles(math.rad(rot.X), math.rad(rot.Y), math.rad(rot.Z))
		applyMutation(part, mut, index)
		if pd.text then
			-- Glowing text on the front of the part (monitor screens)
			local gui = Instance.new("SurfaceGui")
			gui.Face = Enum.NormalId.Front
			gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			gui.PixelsPerStud = 60
			gui.LightInfluence = 0
			gui.Parent = part
			local screen = Instance.new("TextLabel")
			screen.Size = UDim2.fromScale(1, 1)
			screen.BackgroundColor3 = Color3.fromRGB(0, 12, 4)
			screen.Font = Enum.Font.Code
			screen.TextScaled = true
			screen.TextColor3 = Color3.fromRGB(0, 255, 90)
			screen.TextXAlignment = Enum.TextXAlignment.Left
			screen.Text = pd.text
			screen.Parent = gui
		end
		part.Parent = model
		top = math.max(top, pd.pos.Y + pd.size.Y / 2)
	end

	-- Glowing rarity ring under the item, plus a light for Rare and above
	local rarityIndex = Config.rarityIndex(def.rarity)
	local rarityColor = if def.rarity == "Secret" then Color3.new(1, 1, 1) else Config.Rarities[def.rarity].color
	local ring = Instance.new("Part")
	ring.Name = "RarityRing"
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.12, 7.4, 7.4)
	ring.CFrame = CFrame.new(0, 0.06, 0) * CFrame.Angles(0, 0, math.rad(90))
	ring.Color = rarityColor
	ring.Material = Enum.Material.Neon
	ring.Transparency = if rarityIndex >= 3 then 0.25 else 0.6
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.Parent = model

	if rarityIndex >= 3 then
		local light = Instance.new("PointLight")
		light.Color = rarityColor
		light.Range = 6 + rarityIndex * 2
		light.Brightness = 0.6 + rarityIndex * 0.25
		light.Shadows = false
		light.Parent = root
	end
	if rarityIndex >= 5 then
		local aura = Instance.new("ParticleEmitter")
		aura.Color = ColorSequence.new(rarityColor)
		aura.LightEmission = 1
		aura.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) })
		aura.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
		aura.Lifetime = NumberRange.new(1.2, 2)
		aura.Speed = NumberRange.new(1.5, 3)
		aura.SpreadAngle = Vector2.new(30, 30)
		aura.EmissionDirection = Enum.NormalId.Top
		aura.Rate = 6 + (rarityIndex - 5) * 6
		aura.Parent = root
		model:SetAttribute("Showcase", true) -- clients slowly spin these
	end

	if mut == "Rainbow" then
		CollectionService:AddTag(model, "RainbowItem")
	end
	if mut ~= "None" then
		local sparkles = Instance.new("Sparkles")
		sparkles.SparkleColor = Config.Mutations[mut].color
		sparkles.Parent = root
	end

	local attachment = Instance.new("Attachment")
	attachment.Name = "PromptAttachment"
	attachment.Position = Vector3.new(0, math.max(top * 0.5, 1.5), 0)
	attachment.Parent = root

	model:SetAttribute("Height", top)

	if not options.noLabel then
		local hasPrice = options.price ~= nil
		local bb = Instance.new("BillboardGui")
		bb.Name = "Label"
		bb.Size = UDim2.fromOffset(200, if hasPrice then 96 else 76)
		bb.StudsOffsetWorldSpace = Vector3.new(0, top + 2.6, 0)
		bb.MaxDistance = 80
		bb.LightInfluence = 0
		bb.Adornee = root
		bb.Parent = root

		local layout = Instance.new("UIListLayout")
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		layout.VerticalAlignment = Enum.VerticalAlignment.Bottom
		layout.Parent = bb

		local rarity = Config.Rarities[def.rarity]
		local lines = if hasPrice then 5 else 4
		local h = 1 / lines
		if mut ~= "None" then
			textLabel(bb, "✦ " .. string.upper(mut) .. " ✦", Config.Mutations[mut].color, 1, h)
		end
		textLabel(bb, def.name, Color3.new(1, 1, 1), 2, h)
		local rarityLabel = textLabel(bb, if def.event then "⭐ " .. def.rarity .. " • EVENT" else def.rarity, rarity.color, 3, h)
		if def.rarity == "Secret" then
			rarityLabel.TextStrokeColor3 = Color3.new(1, 1, 1)
			rarityLabel.TextStrokeTransparency = 0
		end
		textLabel(bb, Config.money(Config.itemIncome(itemId, mut)) .. "/s", Color3.fromRGB(110, 255, 120), 4, h)
		if hasPrice then
			local priceLine = textLabel(bb, Config.money(options.price), Color3.fromRGB(255, 230, 80), 5, h)
			priceLine.Name = "PriceLine"
		end
	end

	return model
end

return ItemBuilder
