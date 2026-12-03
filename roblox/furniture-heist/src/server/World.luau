--[[
	Builds the whole map from parts: grass, the central drop conveyor, eight
	player bases ("rooms") along both sides of it, and some trees.
]]

local World = {}

World.BELT_Y = 1
World.BELT_START_Z = -165
World.BELT_END_Z = 165

local PLOT_HALF_X = 28
local PLOT_HALF_Z = 30

local PLOT_COLORS = {
	Color3.fromRGB(255, 190, 200),
	Color3.fromRGB(190, 220, 255),
	Color3.fromRGB(200, 245, 200),
	Color3.fromRGB(255, 230, 170),
	Color3.fromRGB(225, 200, 255),
	Color3.fromRGB(255, 205, 170),
	Color3.fromRGB(180, 240, 235),
	Color3.fromRGB(240, 240, 190),
}

local function part(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, props: { [string]: any }?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if props then
		for k, v in props do
			(p :: any)[k] = v
		end
	end
	p.Parent = parent
	return p
end

local function billboard(adornee: BasePart, size: UDim2, offset: Vector3, text: string, color: Color3): TextLabel
	local bb = Instance.new("BillboardGui")
	bb.Size = size
	bb.StudsOffsetWorldSpace = offset
	bb.MaxDistance = 90
	bb.LightInfluence = 0
	bb.Adornee = adornee
	bb.Parent = adornee

	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.Text = text
	label.TextColor3 = color
	label.TextStrokeTransparency = 0
	label.Parent = bb
	return label
end

local function surfaceText(adornee: BasePart, text: string, color: Color3, bg: Color3): TextLabel
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	gui.Parent = adornee

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = bg
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.Text = text
	label.TextColor3 = color
	label.TextStrokeTransparency = 0.3
	label.Parent = gui
	return label
end

local GLASS = Color3.fromRGB(190, 225, 255)
local FLOOR_HEIGHT = 11.3 -- keep in sync with Config.FLOOR_HEIGHT
local SLOTS_PER_FLOOR = 10

-- A wall with a band of windows between y = 4 and y = 8 (relative to `cf`).
local function windowWall(model: Instance, cf: CFrame, wallColor: Color3, trim: Color3, length: number, alongX: boolean, offset: number, pillars: { number }, pillarWidth: number, windows: { number }, windowWidth: number)
	local function place(size: Vector3, along: number, y: number, c: Color3, mat: Enum.Material?, props: { [string]: any }?)
		local pos = if alongX then Vector3.new(along, y, offset) else Vector3.new(offset, y, along)
		local sz = if alongX then size else Vector3.new(size.Z, size.Y, size.X)
		return part(model, sz, cf * CFrame.new(pos), c, mat, props)
	end
	place(Vector3.new(length, 4, 1), 0, 2, wallColor)
	place(Vector3.new(length, 2, 1), 0, 9, wallColor)
	for _, at in pillars do
		place(Vector3.new(pillarWidth, 4, 1), at, 6, wallColor)
	end
	for _, at in windows do
		place(Vector3.new(windowWidth, 4, 0.3), at, 6, GLASS, Enum.Material.Glass, { Transparency = 0.55 })
		place(Vector3.new(windowWidth, 0.3, 1.6), at, 4.1, trim)
	end
end

-- Back + side walls, wall trim and the roof with a skylight. `cf` is the floor's origin.
local function shell(model: Instance, cf: CFrame, color: Color3, wallColor: Color3, trim: Color3)
	windowWall(model, cf, wallColor, trim, 56, true, 29.5, { -25.5, -8.5, 8.5, 25.5 }, 5, { -17, 0, 17 }, 12)
	windowWall(model, cf, wallColor, trim, 60, false, -27.5, { -28.4, -14.2, 0, 14.2, 28.4 }, 3.2, { -21.3, -7.1, 7.1, 21.3 }, 11)
	windowWall(model, cf, wallColor, trim, 60, false, 27.5, { -28.4, -14.2, 0, 14.2, 28.4 }, 3.2, { -21.3, -7.1, 7.1, 21.3 }, 11)
	part(model, Vector3.new(57, 0.6, 1.4), cf * CFrame.new(0, 10.3, 29.5), trim)
	part(model, Vector3.new(1.4, 0.6, 61), cf * CFrame.new(-27.5, 10.3, 0), trim)
	part(model, Vector3.new(1.4, 0.6, 61), cf * CFrame.new(27.5, 10.3, 0), trim)

	local roofColor = color:Lerp(Color3.fromRGB(60, 50, 70), 0.55)
	part(model, Vector3.new(16.5, 0.8, 61), cf * CFrame.new(-20.25, 10.9, 0), roofColor)
	part(model, Vector3.new(16.5, 0.8, 61), cf * CFrame.new(20.25, 10.9, 0), roofColor)
	part(model, Vector3.new(24, 0.8, 15.5), cf * CFrame.new(0, 10.9, -22.75), roofColor)
	part(model, Vector3.new(24, 0.8, 15.5), cf * CFrame.new(0, 10.9, 22.75), roofColor)
	part(model, Vector3.new(24, 0.3, 30), cf * CFrame.new(0, 10.9, 0), GLASS, Enum.Material.Glass, {
		Transparency = 0.6,
		Name = "Skylight",
	})
end

-- 10 display pads with a collect button in front of each one.
local function buildSlots(model: Instance, cf: CFrame, color: Color3, firstIndex: number, slots)
	local xs = { -20, -10, 0, 10, 20 }
	local rows = { -6, 12 }
	for r, z in rows do
		for c, x in xs do
			local index = firstIndex + (r - 1) * #xs + c - 1
			part(model, Vector3.new(8.8, 0.3, 8.8), cf * CFrame.new(x, 0.15, z), color:Lerp(Color3.new(0, 0, 0), 0.25))
			local pad = part(model, Vector3.new(8, 0.4, 8), cf * CFrame.new(x, 0.2, z), Color3.fromRGB(250, 245, 235), Enum.Material.Marble, {
				Name = "Slot" .. index,
			})
			local collect = part(model, Vector3.new(5, 0.8, 4), cf * CFrame.new(x, 0.4, z + 6.5), Color3.fromRGB(70, 230, 110), Enum.Material.Neon, {
				Name = "Collect" .. index,
				Transparency = 0.15,
			})
			local label = billboard(collect, UDim2.fromOffset(110, 34), Vector3.new(0, 2.2, 0), "", Color3.fromRGB(120, 255, 140))
			slots[index] = { pad = pad, collect = collect, label = label }
		end
	end
end

-- Elevator pads: step on one to go up or down a floor.
local function elevatorPad(model: Instance, cf: CFrame, x: number, up: boolean, target: number)
	local pad = part(model, Vector3.new(5, 0.4, 5), cf * CFrame.new(x, 0.2, -24), if up then Color3.fromRGB(90, 200, 255) else Color3.fromRGB(255, 170, 80), Enum.Material.Neon, {
		Name = if up then "ElevatorUp" else "ElevatorDown",
		Transparency = 0.2,
	})
	pad:SetAttribute("TargetFloor", target)
	billboard(pad, UDim2.fromOffset(120, 36), Vector3.new(0, 2.5, 0), if up then "⬆ UP" else "⬇ DOWN", Color3.new(1, 1, 1))
	return pad
end

-- Origin of a floor (0 = ground floor).
function World.floorCFrame(plot, level: number): CFrame
	return plot.cf * CFrame.new(0, level * FLOOR_HEIGHT, 0)
end

-- Where to put someone arriving on a floor by elevator.
function World.elevatorArrival(plot, level: number): CFrame
	return World.floorCFrame(plot, level) * CFrame.new(-17.5, 3.5, -17)
end

-- Adds floor `level` (1, 2, 3...) on top of a room. Returns the new elevator pads.
function World.buildFloor(plot, level: number): { BasePart }
	local color = plot.model:GetAttribute("Accent") :: Color3
	local wallColor = color
	local trim = color:Lerp(Color3.new(1, 1, 1), 0.5)
	local cf = World.floorCFrame(plot, level)

	local model = Instance.new("Model")
	model.Name = "Floor" .. level

	-- Cover the skylight below so this floor is solid, then a wooden floor on top
	part(model, Vector3.new(24, 0.25, 30), cf * CFrame.new(0, -0.125, 0), color:Lerp(Color3.fromRGB(60, 50, 70), 0.55))
	part(model, Vector3.new(55, 0.1, 59), cf * CFrame.new(0, 0.05, 0), Color3.fromRGB(225, 200, 170), Enum.Material.WoodPlanks)

	shell(model, cf, color, wallColor, trim)
	-- Upper floors have a window wall at the front instead of a door
	windowWall(model, cf, wallColor, trim, 56, true, -29.5, { -25.5, -8.5, 8.5, 25.5 }, 5, { -17, 0, 17 }, 12)
	part(model, Vector3.new(57, 0.6, 1.4), cf * CFrame.new(0, 10.3, -29.5), trim)

	-- Floor number on the outside
	local sign = part(model, Vector3.new(10, 2.4, 0.4), cf * CFrame.new(0, 6, -30.3), Color3.fromRGB(40, 35, 55))
	surfaceText(sign, "FLOOR " .. (level + 1), Color3.new(1, 1, 1), Color3.fromRGB(40, 35, 55))

	buildSlots(model, cf, color, level * SLOTS_PER_FLOOR + 1, plot.slots)

	local pads = { elevatorPad(model, cf, -14, false, level - 1) }
	model.Parent = plot.model
	plot.floors[level] = model
	return pads
end

-- Adds an UP pad on the floor below `level` so people can reach it.
function World.buildUpPad(plot, level: number): BasePart
	local below = if level - 1 == 0 then plot.model else plot.floors[level - 1]
	return elevatorPad(below, World.floorCFrame(plot, level - 1), -21, true, level)
end

-- Removes every upper floor (when the owner leaves).
function World.clearFloors(plot)
	for level, model in plot.floors do
		model:Destroy()
		plot.floors[level] = nil
	end
	for i = #plot.slots, SLOTS_PER_FLOOR + 1, -1 do
		plot.slots[i] = nil
	end
	for _, d in plot.model:GetChildren() do
		if d.Name == "ElevatorUp" then
			d:Destroy()
		end
	end
end

local function buildPlot(parent: Instance, id: number, cf: CFrame, color: Color3)
	local model = Instance.new("Model")
	model.Name = "Plot" .. id
	model:SetAttribute("Locked", false)
	model:SetAttribute("Accent", color)

	local wallColor = color
	local trim = color:Lerp(Color3.new(1, 1, 1), 0.5)

	part(model, Vector3.new(PLOT_HALF_X * 2, 1, PLOT_HALF_Z * 2), cf * CFrame.new(0, -0.5, 0), Color3.fromRGB(225, 200, 170), Enum.Material.WoodPlanks)

	-- Walls, roof and skylight (the front wall has a 14-stud doorway facing the conveyor)
	shell(model, cf, color, wallColor, trim)
	part(model, Vector3.new(21, 10, 1), cf * CFrame.new(-17.5, 5, -29.5), wallColor)
	part(model, Vector3.new(21, 10, 1), cf * CFrame.new(17.5, 5, -29.5), wallColor)

	-- Sign above the door (sticks out a little so floors above don't cover it)
	local sign = part(model, Vector3.new(16, 3.2, 1), cf * CFrame.new(0, 11.8, -30.4), Color3.fromRGB(40, 35, 55))
	local signLabel = surfaceText(sign, "Empty Room", Color3.new(1, 1, 1), Color3.fromRGB(40, 35, 55))

	-- Laser barrier shown while the base is locked
	local barrier = part(model, Vector3.new(14, 10, 0.4), cf * CFrame.new(0, 5, -29.5), Color3.fromRGB(255, 40, 70), Enum.Material.Neon, {
		CanCollide = false,
		CanTouch = false,
		CanQuery = false,
		Transparency = 1,
		Name = "Barrier",
	})

	local slots = {}
	buildSlots(model, cf, color, 1, slots)

	-- Lock pad
	local lockPad = part(model, Vector3.new(6, 0.4, 6), cf * CFrame.new(20, 0.2, -21), Color3.fromRGB(255, 70, 90), Enum.Material.Neon, {
		Name = "LockPad",
		Transparency = 0.3,
	})
	local lockLabel = billboard(lockPad, UDim2.fromOffset(160, 40), Vector3.new(0, 3, 0), "🔒 LOCK BASE", Color3.new(1, 1, 1))

	-- Players spawn straight into their own room
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "RoomSpawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(6, 0.2, 6)
	spawn.CFrame = cf * CFrame.new(0, 0.1, 23)
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.CanQuery = false
	spawn.Duration = 0
	spawn.Neutral = true
	spawn.Parent = model

	local itemsFolder = Instance.new("Folder")
	itemsFolder.Name = "Items"
	itemsFolder.Parent = model

	model.Parent = parent

	return {
		id = id,
		model = model,
		cf = cf,
		slots = slots,
		floors = {} :: { [number]: Model },
		lockPad = lockPad,
		lockLabel = lockLabel,
		barrier = barrier,
		signLabel = signLabel,
		itemsFolder = itemsFolder,
		spawn = spawn,
		owner = nil :: Player?,
	}
end

World.part = part
World.surfaceText = surfaceText

function World.isInside(plot, position: Vector3): boolean
	local lp = plot.cf:PointToObjectSpace(position)
	return math.abs(lp.X) <= PLOT_HALF_X and math.abs(lp.Z) <= PLOT_HALF_Z and lp.Y > -5 and lp.Y < (#plot.floors + 1) * FLOOR_HEIGHT + 14
end

function World.homeCFrame(plot): CFrame
	return plot.cf * CFrame.new(0, 3.5, 24)
end

function World.outsideCFrame(plot): CFrame
	return plot.cf * CFrame.new(0, 3.5, -40)
end

function World.build()
	for _, name in { "Baseplate", "SpawnLocation", "Map", "Plots" } do
		local existing = workspace:FindFirstChild(name)
		if existing then
			existing:Destroy()
		end
	end

	local map = Instance.new("Folder")
	map.Name = "Map"
	map.Parent = workspace

	-- Ground and walkway
	-- (The grass ground is created in Decor.luau.)
	part(map, Vector3.new(50, 0.2, 360), CFrame.new(0, 0.1, 0), Color3.fromRGB(226, 212, 190), Enum.Material.Pavement)

	-- Conveyor
	local beltLength = World.BELT_END_Z - World.BELT_START_Z + 10
	part(map, Vector3.new(14, 1, beltLength), CFrame.new(0, 0.5, 0), Color3.fromRGB(45, 45, 58), Enum.Material.DiamondPlate)
	part(map, Vector3.new(1, 1.6, beltLength), CFrame.new(-7.5, 0.8, 0), Color3.fromRGB(255, 80, 200), Enum.Material.Neon)
	part(map, Vector3.new(1, 1.6, beltLength), CFrame.new(7.5, 0.8, 0), Color3.fromRGB(80, 220, 255), Enum.Material.Neon)

	-- Arches at both ends of the conveyor
	for _, info in { { z = World.BELT_START_Z - 3, text = "✨ FURNITURE DROPS ✨" }, { z = World.BELT_END_Z + 3, text = "LAST CHANCE!" } } do
		part(map, Vector3.new(2, 14, 2), CFrame.new(-9, 7, info.z), Color3.fromRGB(60, 50, 80))
		part(map, Vector3.new(2, 14, 2), CFrame.new(9, 7, info.z), Color3.fromRGB(60, 50, 80))
		local top = part(map, Vector3.new(20, 3.5, 2), CFrame.new(0, 15.5, info.z) * CFrame.Angles(0, math.pi, 0), Color3.fromRGB(60, 50, 80))
		surfaceText(top, info.text, Color3.fromRGB(255, 230, 120), Color3.fromRGB(60, 50, 80))
		local back = part(map, Vector3.new(20, 3.5, 0.1), CFrame.new(0, 15.5, info.z - 1.05), Color3.fromRGB(60, 50, 80))
		surfaceText(back, info.text, Color3.fromRGB(255, 230, 120), Color3.fromRGB(60, 50, 80))
	end

	-- Lobby spawn (players are moved to their own base right away)
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "LobbySpawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(12, 1, 12)
	spawn.CFrame = CFrame.new(0, 0.5, -188)
	spawn.Color = Color3.fromRGB(226, 212, 190)
	spawn.Material = Enum.Material.Pavement
	spawn.Duration = 0
	spawn.Parent = map

	-- Trees
	for _, x in { -130, 130 } do
		for z = -160, 160, 40 do
			local jitter = ((z * 7 + x) % 11) - 5
			local base = CFrame.new(x + jitter, 0, z)
			part(map, Vector3.new(2, 9, 2), base * CFrame.new(0, 4.5, 0), Color3.fromRGB(110, 75, 45), Enum.Material.Wood)
			part(map, Vector3.new(10, 10, 10), base * CFrame.new(0, 11, 0), Color3.fromRGB(80, 170, 80), Enum.Material.Grass, {
				Shape = Enum.PartType.Ball,
			})
		end
	end

	-- Boundary: a wooden fence you can see, plus a tall invisible wall so
	-- nobody can jump or fall off the edge of the map.
	local EDGE = 205
	local wood = Color3.fromRGB(150, 105, 65)
	for _, info in {
		{ pos = Vector3.new(0, 0, -EDGE), alongX = true },
		{ pos = Vector3.new(0, 0, EDGE), alongX = true },
		{ pos = Vector3.new(-EDGE, 0, 0), alongX = false },
		{ pos = Vector3.new(EDGE, 0, 0), alongX = false },
	} do
		local length = EDGE * 2 + 2
		local railSize = if info.alongX then Vector3.new(length, 0.6, 0.6) else Vector3.new(0.6, 0.6, length)
		part(map, railSize, CFrame.new(info.pos + Vector3.new(0, 2, 0)), wood, Enum.Material.WoodPlanks)
		part(map, railSize, CFrame.new(info.pos + Vector3.new(0, 4.2, 0)), wood, Enum.Material.WoodPlanks)
		for d = -EDGE, EDGE, 10 do
			local offset = if info.alongX then Vector3.new(d, 2.75, 0) else Vector3.new(0, 2.75, d)
			part(map, Vector3.new(1, 5.5, 1), CFrame.new(info.pos + offset), wood:Lerp(Color3.new(0, 0, 0), 0.2), Enum.Material.Wood)
		end
		local wallSize = if info.alongX then Vector3.new(length, 120, 2) else Vector3.new(2, 120, length)
		part(map, wallSize, CFrame.new(info.pos + Vector3.new(0, 60, 0)), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, {
			Name = "InvisibleWall",
			Transparency = 1,
		})
	end

	-- Plots: four on each side of the conveyor, facing it
	local plotsFolder = Instance.new("Folder")
	plotsFolder.Name = "Plots"
	plotsFolder.Parent = workspace

	local plots = {}
	local id = 0
	for _, side in { -1, 1 } do
		for _, z in { -105, -35, 35, 105 } do
			id += 1
			local center = Vector3.new(side * 60, 0.2, z)
			local cf = CFrame.lookAt(center, Vector3.new(0, 0.2, z))
			plots[id] = buildPlot(plotsFolder, id, cf, PLOT_COLORS[id])
		end
	end

	return plots
end

return World
