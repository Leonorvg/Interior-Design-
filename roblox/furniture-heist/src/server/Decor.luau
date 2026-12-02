--[[
	Visual polish: lighting and post-processing, terrain grass and ponds, the
	big title sign, lamp posts, gardens, and per-room decorations.
]]

local Lighting = game:GetService("Lighting")

local World = require(script.Parent.World)

local Decor = {}

local part = World.part

local function clearClass(parent: Instance, className: string)
	for _, child in parent:GetChildren() do
		if child.ClassName == className then
			child:Destroy()
		end
	end
end

local function setupLighting()
	Lighting.ClockTime = 14.5
	Lighting.Brightness = 3
	Lighting.Ambient = Color3.fromRGB(95, 95, 115)
	Lighting.OutdoorAmbient = Color3.fromRGB(145, 145, 165)
	Lighting.EnvironmentDiffuseScale = 1
	Lighting.EnvironmentSpecularScale = 1
	Lighting.GlobalShadows = true
	Lighting.ShadowSoftness = 0.25

	for _, className in { "Sky", "Atmosphere", "BloomEffect", "ColorCorrectionEffect", "SunRaysEffect", "DepthOfFieldEffect" } do
		clearClass(Lighting, className)
	end

	local sky = Instance.new("Sky")
	sky.SunAngularSize = 14
	sky.MoonAngularSize = 9
	sky.StarCount = 4000
	sky.Parent = Lighting

	local atmosphere = Instance.new("Atmosphere")
	atmosphere.Density = 0.3
	atmosphere.Offset = 0.2
	atmosphere.Color = Color3.fromRGB(210, 195, 255)
	atmosphere.Decay = Color3.fromRGB(120, 110, 160)
	atmosphere.Glare = 0.4
	atmosphere.Haze = 1.2
	atmosphere.Parent = Lighting

	local bloom = Instance.new("BloomEffect")
	bloom.Intensity = 0.7
	bloom.Size = 28
	bloom.Threshold = 1.2
	bloom.Parent = Lighting

	local color = Instance.new("ColorCorrectionEffect")
	color.Saturation = 0.18
	color.Contrast = 0.08
	color.Brightness = 0.02
	color.TintColor = Color3.fromRGB(255, 250, 245)
	color.Parent = Lighting

	local rays = Instance.new("SunRaysEffect")
	rays.Intensity = 0.06
	rays.Spread = 0.7
	rays.Parent = Lighting
end

local function groundPart()
	local map = workspace:FindFirstChild("Map") or workspace
	part(map, Vector3.new(440, 1, 440), CFrame.new(0, -0.5, 0), Color3.fromRGB(105, 190, 85), Enum.Material.Grass)
end

local function setupTerrain()
	local terrain = workspace:FindFirstChildOfClass("Terrain")
	if not terrain then
		groundPart()
		return
	end
	terrain:Clear()
	terrain:SetMaterialColor(Enum.Material.Grass, Color3.fromRGB(105, 190, 85))
	terrain:SetMaterialColor(Enum.Material.Sand, Color3.fromRGB(235, 215, 165))
	terrain:FillBlock(CFrame.new(0, -4, 0), Vector3.new(440, 8, 440), Enum.Material.Grass)

	-- Two ponds out past the trees
	for _, x in { -172, 172 } do
		terrain:FillBlock(CFrame.new(x, -2, -60), Vector3.new(36, 4, 52), Enum.Material.Sand)
		terrain:FillBlock(CFrame.new(x, -2, -60), Vector3.new(28, 4, 44), Enum.Material.Water)
	end
	terrain.WaterColor = Color3.fromRGB(70, 170, 220)
	terrain.WaterTransparency = 0.6
	terrain.WaterWaveSize = 0.1
end

local function signFace(adornee: BasePart, face: Enum.NormalId, text: string)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 30
	gui.LightInfluence = 0
	gui.Brightness = 2
	gui.Parent = adornee

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Color3.fromRGB(35, 25, 60)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.Text = text
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Parent = gui

	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 120, 220)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 230, 120)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(110, 220, 255)),
	})
	gradient.Parent = label

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 4
	stroke.Color = Color3.fromRGB(20, 10, 40)
	stroke.Parent = label

	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0.08, 0)
	padding.PaddingBottom = UDim.new(0.08, 0)
	padding.Parent = label
end

local function titleSign(map: Instance)
	local dark = Color3.fromRGB(35, 25, 60)
	for _, x in { -13, 13 } do
		part(map, Vector3.new(2, 27, 2), CFrame.new(x, 13.5, 0), dark, Enum.Material.Metal)
		part(map, Vector3.new(2.4, 27, 0.4), CFrame.new(x, 13.5, -1.2), Color3.fromRGB(255, 90, 210), Enum.Material.Neon)
		part(map, Vector3.new(2.4, 27, 0.4), CFrame.new(x, 13.5, 1.2), Color3.fromRGB(90, 220, 255), Enum.Material.Neon)
	end
	local beam = part(map, Vector3.new(30, 8, 2), CFrame.new(0, 25, 0), dark)
	signFace(beam, Enum.NormalId.Front, "FURNITURE HEIST")
	signFace(beam, Enum.NormalId.Back, "FURNITURE HEIST")
	part(map, Vector3.new(30.6, 0.5, 2.4), CFrame.new(0, 29.2, 0), Color3.fromRGB(255, 230, 120), Enum.Material.Neon)
	part(map, Vector3.new(30.6, 0.5, 2.4), CFrame.new(0, 20.8, 0), Color3.fromRGB(255, 230, 120), Enum.Material.Neon)
end

local function lampPost(parent: Instance, position: Vector3)
	local base = CFrame.new(position)
	local metal = Color3.fromRGB(45, 40, 60)
	part(parent, Vector3.new(1.4, 0.6, 1.4), base * CFrame.new(0, 0.3, 0), metal, Enum.Material.Metal)
	part(parent, Vector3.new(0.5, 9, 0.5), base * CFrame.new(0, 4.8, 0), metal, Enum.Material.Metal)
	part(parent, Vector3.new(1.8, 0.3, 1.8), base * CFrame.new(0, 10.6, 0), metal, Enum.Material.Metal)
	local lantern = part(parent, Vector3.new(1.3, 1.5, 1.3), base * CFrame.new(0, 9.7, 0), Color3.fromRGB(255, 220, 150), Enum.Material.Neon)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 210, 150)
	light.Range = 20
	light.Brightness = 1.4
	light.Shadows = false
	light.Parent = lantern
end

local FLOWER_COLORS = {
	Color3.fromRGB(255, 110, 150),
	Color3.fromRGB(255, 220, 90),
	Color3.fromRGB(190, 120, 255),
	Color3.fromRGB(255, 255, 255),
	Color3.fromRGB(255, 150, 70),
}

local function gardens(map: Instance)
	local seed = 0
	for _, side in { -1, 1 } do
		for _, z in { -140, -70, 0, 70, 140 } do
			for x = 34, 86, 4.5 do
				seed += 1
				part(map, Vector3.new(4.2, 4.2, 4.2), CFrame.new(side * x, 0.9, z), Color3.fromRGB(70, 150, 70), Enum.Material.Grass, {
					Shape = Enum.PartType.Ball,
				})
				part(map, Vector3.new(0.9, 0.9, 0.9), CFrame.new(side * x + ((seed % 3) - 1) * 0.8, 3.1, z + ((seed % 2) * 2 - 1) * 0.7), FLOWER_COLORS[seed % #FLOWER_COLORS + 1], Enum.Material.SmoothPlastic, {
					Shape = Enum.PartType.Ball,
				})
			end
		end
	end
end

local function plant(parent: Instance, cf: CFrame)
	part(parent, Vector3.new(2.2, 2.4, 2.4), cf * CFrame.new(0, 1.1, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(200, 110, 80), Enum.Material.Slate, {
		Shape = Enum.PartType.Cylinder,
	})
	part(parent, Vector3.new(3.4, 3.4, 3.4), cf * CFrame.new(0, 3.5, 0), Color3.fromRGB(80, 170, 80), Enum.Material.Grass, {
		Shape = Enum.PartType.Ball,
	})
	part(parent, Vector3.new(2.4, 2.4, 2.4), cf * CFrame.new(0.7, 4.9, 0.4), Color3.fromRGB(95, 190, 95), Enum.Material.Grass, {
		Shape = Enum.PartType.Ball,
	})
end

local function floorLamp(parent: Instance, cf: CFrame, color: Color3)
	part(parent, Vector3.new(1.6, 0.3, 1.6), cf * CFrame.new(0, 0.15, 0), Color3.fromRGB(50, 45, 60), Enum.Material.Metal)
	part(parent, Vector3.new(0.35, 7, 0.35), cf * CFrame.new(0, 3.6, 0), Color3.fromRGB(50, 45, 60), Enum.Material.Metal)
	local bulb = part(parent, Vector3.new(1.8, 1.8, 1.8), cf * CFrame.new(0, 7.6, 0), color, Enum.Material.Neon, {
		Shape = Enum.PartType.Ball,
	})
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 22
	light.Brightness = 1.2
	light.Parent = bulb
end

local function decoratePlot(plot)
	local model = plot.model
	local cf = plot.cf
	local accent = model:GetAttribute("Accent") or Color3.fromRGB(255, 190, 220)

	-- Path and welcome mat outside the door
	part(model, Vector3.new(14, 0.3, 8), cf * CFrame.new(0, -0.05, -34), Color3.fromRGB(226, 212, 190), Enum.Material.Pavement)
	part(model, Vector3.new(8, 0.12, 3), cf * CFrame.new(0, 0.15, -32), Color3.fromRGB(150, 90, 60), Enum.Material.Fabric)

	-- Glowing door frame
	for _, x in { -7.25, 7.25 } do
		part(model, Vector3.new(0.5, 10, 0.5), cf * CFrame.new(x, 5, -30.25), accent, Enum.Material.Neon)
	end

	-- Rug in the entryway
	part(model, Vector3.new(15, 0.08, 11), cf * CFrame.new(0, 0.04, -19), Color3.fromRGB(250, 245, 235), Enum.Material.Fabric)
	part(model, Vector3.new(13.6, 0.1, 9.6), cf * CFrame.new(0, 0.06, -19), accent:Lerp(Color3.new(0, 0, 0), 0.35), Enum.Material.Fabric)

	-- Plants and lamps
	plant(model, cf * CFrame.new(-24.5, 0, -26.5))
	plant(model, cf * CFrame.new(24.5, 0, -27))
	plant(model, cf * CFrame.new(-24.5, 0, 26.5))
	plant(model, cf * CFrame.new(24.5, 0, 26.5))
	floorLamp(model, cf * CFrame.new(-10, 0, 26), Color3.fromRGB(255, 215, 160))
	floorLamp(model, cf * CFrame.new(10, 0, 26), Color3.fromRGB(255, 215, 160))
end

-- Each step is protected: a decoration failing must never stop the game.
local function try(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if not ok then
		warn("[Decor] " .. name .. " failed: " .. tostring(err))
	end
	return ok
end

function Decor.apply(plots)
	try("lighting", setupLighting)
	if not try("terrain", setupTerrain) then
		try("ground", groundPart)
	end

	local map = workspace:FindFirstChild("Map") or workspace
	try("title sign", function()
		titleSign(map)
	end)
	try("lamp posts", function()
		for _, side in { -1, 1 } do
			for z = -150, 150, 30 do
				if z ~= 0 then
					lampPost(map, Vector3.new(side * 23, 0.2, z))
				end
			end
		end
	end)
	try("gardens", function()
		gardens(map)
	end)
	for _, plot in plots do
		try("room " .. plot.id, function()
			decoratePlot(plot)
		end)
	end
end

return Decor
