--[[
	Furniture catalog. Every item is built from simple parts at runtime, so the
	game needs no uploaded meshes. Positions are relative to the floor center
	of the item (y = 0 is the floor). Items face -Z (their "front").
]]

local C = Color3.fromRGB
local M = Enum.Material
local V = Vector3.new

local function P(size: Vector3, pos: Vector3, color: Color3, material: Enum.Material?, extra: { [string]: any }?)
	local p: { [string]: any } = {
		size = size,
		pos = pos,
		color = color,
		material = material or M.SmoothPlastic,
	}
	if extra then
		for k, v in extra do
			p[k] = v
		end
	end
	return p
end

local BALL = { shape = "Ball" }

local Items = {}

Items.order = {
	"PlasticChair", "FloorLamp", "PottedCactus", "BeanBag", "MiniFridge",
	"LavaLamp", "Bookshelf", "GamingChair", "ArcadeMachine",
	"NeonSign", "DiscoBall", "Aquarium", "Jukebox",
	"GrandPiano", "CanopyBed", "PopcornMachine",
	"Chandelier", "HotTub", "WaterfallWall",
	"GoldenToilet", "RoyalThrone", "DragonEggLamp",
	"SpacePodBed", "InfinityCouch", "BlackHoleBeanbag", "UnicornBed",
	-- Event items: only drop on the conveyor during their event
	"BargainBin", "ConveyorCouch", "SunsetSofa", "LuckyCloverChair", "DiscoDanceFloor",
	"RocketChair", "TwinATM", "MeteorRockLamp", "IceThrone", "MoneyVault",
	"RainbowSlide", "StormCloudBed",
	-- Admin only: never drops and never comes from crates. Spawn it with /give item or /drop.
	"AdminGamingDesk",
}

Items.defs = {
	-- COMMON ---------------------------------------------------------------
	PlasticChair = {
		name = "Plastic Chair", rarity = "Common", price = 25, income = 1,
		parts = {
			P(V(3, 0.4, 3), V(0, 2, 0), C(240, 240, 240)),
			P(V(3, 3, 0.4), V(0, 3.7, 1.3), C(240, 240, 240)),
			P(V(0.3, 2, 0.3), V(-1.2, 1, -1.2), C(215, 215, 215)),
			P(V(0.3, 2, 0.3), V(1.2, 1, -1.2), C(215, 215, 215)),
			P(V(0.3, 2, 0.3), V(-1.2, 1, 1.2), C(215, 215, 215)),
			P(V(0.3, 2, 0.3), V(1.2, 1, 1.2), C(215, 215, 215)),
		},
	},
	FloorLamp = {
		name = "Floor Lamp", rarity = "Common", price = 60, income = 2,
		parts = {
			P(V(2, 0.3, 2), V(0, 0.15, 0), C(60, 60, 70), M.Metal),
			P(V(0.3, 6, 0.3), V(0, 3.3, 0), C(60, 60, 70), M.Metal),
			P(V(1, 1, 1), V(0, 6.3, 0), C(255, 230, 140), M.Neon, BALL),
			P(V(2.4, 1.6, 2.4), V(0, 7, 0), C(250, 235, 210), M.Fabric),
		},
	},
	BeanBag = {
		name = "Bean Bag", rarity = "Common", price = 120, income = 4,
		parts = {
			P(V(4, 4, 4), V(0, 1.8, 0), C(255, 140, 60), M.Fabric, BALL),
			P(V(2.8, 2.8, 2.8), V(0, 3.3, 1.1), C(255, 150, 70), M.Fabric, BALL),
		},
	},

	-- UNCOMMON -------------------------------------------------------------
	LavaLamp = {
		name = "Lava Lamp", rarity = "Uncommon", price = 250, income = 7,
		parts = {
			P(V(1.6, 1, 1.6), V(0, 0.5, 0), C(190, 190, 200), M.Metal),
			P(V(1.3, 3.6, 1.3), V(0, 2.8, 0), C(255, 80, 170), M.Glass, { transparency = 0.35 }),
			P(V(0.8, 0.8, 0.8), V(0, 1.9, 0), C(255, 160, 40), M.Neon, BALL),
			P(V(0.6, 0.6, 0.6), V(0.1, 3.4, 0), C(255, 160, 40), M.Neon, BALL),
			P(V(1, 0.6, 1), V(0, 4.9, 0), C(190, 190, 200), M.Metal),
		},
	},
	Bookshelf = {
		name = "Bookshelf", rarity = "Uncommon", price = 400, income = 10,
		parts = {
			P(V(6, 7, 0.3), V(0, 3.5, 1.2), C(120, 80, 50), M.Wood),
			P(V(0.3, 7, 2), V(-2.85, 3.5, 0.4), C(120, 80, 50), M.Wood),
			P(V(0.3, 7, 2), V(2.85, 3.5, 0.4), C(120, 80, 50), M.Wood),
			P(V(5.4, 0.3, 2), V(0, 0.15, 0.4), C(120, 80, 50), M.Wood),
			P(V(5.4, 0.3, 2), V(0, 2.4, 0.4), C(120, 80, 50), M.Wood),
			P(V(5.4, 0.3, 2), V(0, 4.7, 0.4), C(120, 80, 50), M.Wood),
			P(V(5.4, 0.3, 2), V(0, 6.85, 0.4), C(120, 80, 50), M.Wood),
			P(V(0.5, 1.7, 1.4), V(-2, 1.15, 0.4), C(200, 60, 60)),
			P(V(0.5, 1.5, 1.4), V(-1.4, 1.05, 0.4), C(60, 120, 200)),
			P(V(0.5, 1.7, 1.4), V(0.9, 1.15, 0.4), C(80, 170, 90)),
			P(V(0.5, 1.6, 1.4), V(-0.6, 3.4, 0.4), C(230, 190, 60)),
			P(V(0.5, 1.7, 1.4), V(1.6, 3.45, 0.4), C(150, 80, 190)),
			P(V(0.5, 1.5, 1.4), V(-1.8, 5.6, 0.4), C(60, 180, 190)),
		},
	},
	GamingChair = {
		name = "Gaming Chair", rarity = "Uncommon", price = 750, income = 18,
		parts = {
			P(V(3, 0.4, 3), V(0, 0.3, 0), C(30, 30, 35), M.Metal),
			P(V(0.5, 1.5, 0.5), V(0, 1.2, 0), C(30, 30, 35), M.Metal),
			P(V(3.2, 0.6, 3.2), V(0, 2.2, 0), C(220, 40, 60)),
			P(V(3.2, 4.2, 0.6), V(0, 4.6, 1.3), C(220, 40, 60)),
			P(V(1, 4.2, 0.7), V(0, 4.6, 1.3), C(30, 30, 35)),
			P(V(0.4, 1, 2.5), V(-1.8, 3, 0.2), C(30, 30, 35)),
			P(V(0.4, 1, 2.5), V(1.8, 3, 0.2), C(30, 30, 35)),
		},
	},

	-- RARE -----------------------------------------------------------------
	NeonSign = {
		name = "Neon 'Vibes' Sign", rarity = "Rare", price = 2500, income = 45,
		parts = {
			P(V(0.3, 2.5, 0.3), V(-2.5, 1.25, 0), C(40, 40, 50), M.Metal),
			P(V(0.3, 2.5, 0.3), V(2.5, 1.25, 0), C(40, 40, 50), M.Metal),
			P(V(6, 3.2, 0.4), V(0, 4, 0), C(25, 20, 40)),
			P(V(5.2, 0.3, 0.2), V(0, 5.3, -0.3), C(255, 70, 200), M.Neon),
			P(V(5.2, 0.3, 0.2), V(0, 2.7, -0.3), C(70, 220, 255), M.Neon),
			P(V(1.4, 1.4, 1.4), V(0, 4, -0.3), C(255, 50, 80), M.Neon, BALL),
		},
	},
	Aquarium = {
		name = "Aquarium", rarity = "Rare", price = 4000, income = 70,
		parts = {
			P(V(6, 2, 3), V(0, 1, 0), C(90, 60, 40), M.Wood),
			P(V(5.6, 0.3, 2.6), V(0, 2.15, 0), C(230, 210, 150), M.Sand),
			P(V(6, 3.5, 3), V(0, 3.75, 0), C(180, 230, 255), M.Glass, { transparency = 0.6 }),
			P(V(5.6, 2.9, 2.6), V(0, 3.6, 0), C(60, 170, 255), M.Glass, { transparency = 0.5 }),
			P(V(0.7, 0.7, 0.7), V(-1, 3.6, 0), C(255, 130, 30), M.Neon, BALL),
			P(V(0.6, 0.6, 0.6), V(1.3, 4.2, 0.4), C(255, 230, 60), M.Neon, BALL),
		},
	},

	-- EPIC -----------------------------------------------------------------
	GrandPiano = {
		name = "Grand Piano", rarity = "Epic", price = 15000, income = 220,
		parts = {
			P(V(0.5, 2.2, 0.5), V(-2, 1.1, -2), C(20, 20, 20)),
			P(V(0.5, 2.2, 0.5), V(2, 1.1, -2), C(20, 20, 20)),
			P(V(0.5, 2.2, 0.5), V(0, 1.1, 2.6), C(20, 20, 20)),
			P(V(5, 1.6, 6), V(0, 3, 0.3), C(15, 15, 18)),
			P(V(5, 0.3, 1), V(0, 3, -3.1), C(245, 245, 245)),
			P(V(5, 0.2, 5.6), V(0, 4.6, 0.9), C(15, 15, 18), nil, { rot = V(-25, 0, 0) }),
		},
	},
	CanopyBed = {
		name = "Canopy Bed", rarity = "Epic", price = 25000, income = 340,
		parts = {
			P(V(6, 1.2, 7), V(0, 0.9, 0), C(110, 70, 45), M.Wood),
			P(V(5.6, 0.8, 6.6), V(0, 1.9, 0), C(250, 250, 250), M.Fabric),
			P(V(5.7, 0.3, 4), V(0, 2.4, -1.2), C(255, 160, 200), M.Fabric),
			P(V(2, 0.6, 1.2), V(-1.4, 2.6, 2.6), C(255, 255, 255), M.Fabric),
			P(V(2, 0.6, 1.2), V(1.4, 2.6, 2.6), C(255, 255, 255), M.Fabric),
			P(V(0.4, 7, 0.4), V(-2.8, 3.5, -3.3), C(110, 70, 45), M.Wood),
			P(V(0.4, 7, 0.4), V(2.8, 3.5, -3.3), C(110, 70, 45), M.Wood),
			P(V(0.4, 7, 0.4), V(-2.8, 3.5, 3.3), C(110, 70, 45), M.Wood),
			P(V(0.4, 7, 0.4), V(2.8, 3.5, 3.3), C(110, 70, 45), M.Wood),
			P(V(6, 0.3, 7), V(0, 7.1, 0), C(255, 160, 200), M.Fabric),
		},
	},

	-- LEGENDARY ------------------------------------------------------------
	Chandelier = {
		name = "Crystal Chandelier", rarity = "Legendary", price = 90000, income = 1000,
		parts = {
			P(V(2.5, 0.4, 2.5), V(0, 0.2, 0), C(220, 180, 60), M.Metal),
			P(V(0.4, 5, 0.4), V(0, 2.7, 0), C(220, 180, 60), M.Metal),
			P(V(5, 0.25, 0.25), V(0, 5.1, 0), C(220, 180, 60), M.Metal),
			P(V(0.25, 0.25, 5), V(0, 5.1, 0), C(220, 180, 60), M.Metal),
			P(V(1.6, 1.6, 1.6), V(0, 5.6, 0), C(220, 240, 255), M.Glass, BALL),
			P(V(0.6, 0.6, 0.6), V(-2.3, 5.5, 0), C(255, 230, 140), M.Neon, BALL),
			P(V(0.6, 0.6, 0.6), V(2.3, 5.5, 0), C(255, 230, 140), M.Neon, BALL),
			P(V(0.6, 0.6, 0.6), V(0, 5.5, -2.3), C(255, 230, 140), M.Neon, BALL),
			P(V(0.6, 0.6, 0.6), V(0, 5.5, 2.3), C(255, 230, 140), M.Neon, BALL),
			P(V(0.4, 1.2, 0.4), V(-2.3, 4.4, 0), C(200, 230, 255), M.Glass),
			P(V(0.4, 1.2, 0.4), V(2.3, 4.4, 0), C(200, 230, 255), M.Glass),
			P(V(0.4, 1.2, 0.4), V(0, 4.4, -2.3), C(200, 230, 255), M.Glass),
			P(V(0.4, 1.2, 0.4), V(0, 4.4, 2.3), C(200, 230, 255), M.Glass),
		},
	},
	HotTub = {
		name = "Hot Tub", rarity = "Legendary", price = 150000, income = 1600,
		parts = {
			P(V(7, 2.5, 7), V(0, 1.25, 0), C(130, 90, 60), M.WoodPlanks),
			P(V(6, 0.3, 6), V(0, 2.45, 0), C(80, 220, 255), M.Neon, { transparency = 0.25 }),
			P(V(0.6, 0.6, 0.6), V(-1.5, 2.7, 1), C(255, 255, 255), M.SmoothPlastic, BALL),
			P(V(0.5, 0.5, 0.5), V(1.2, 2.7, -1.6), C(255, 255, 255), M.SmoothPlastic, BALL),
			P(V(0.7, 0.7, 0.7), V(0.4, 2.7, 1.8), C(255, 255, 255), M.SmoothPlastic, BALL),
			P(V(1, 1, 1), V(2.6, 3, 2.6), C(255, 220, 60), M.SmoothPlastic, BALL), -- rubber duck
		},
	},

	-- MYTHIC ---------------------------------------------------------------
	GoldenToilet = {
		name = "Golden Toilet", rarity = "Mythic", price = 600000, income = 5000,
		parts = {
			P(V(1.8, 2, 2.4), V(0, 1, 0), C(255, 205, 60), M.Foil),
			P(V(2.6, 0.6, 3.2), V(0, 2.2, -0.2), C(255, 205, 60), M.Foil),
			P(V(2.4, 0.2, 3), V(0, 2.6, -0.2), C(255, 225, 120), M.Foil),
			P(V(2.6, 2.6, 1), V(0, 3.3, 1.5), C(255, 205, 60), M.Foil),
			P(V(0.6, 0.2, 0.3), V(-0.9, 4.1, 0.95), C(240, 240, 240), M.Metal),
			P(V(0.8, 0.8, 0.8), V(0, 4.9, 1.5), C(120, 220, 255), M.Neon, BALL),
		},
	},
	RoyalThrone = {
		name = "Royal Throne", rarity = "Mythic", price = 1000000, income = 8000,
		parts = {
			P(V(4, 1, 4), V(0, 0.5, 0), C(230, 180, 50), M.Foil),
			P(V(3.4, 1, 3.4), V(0, 1.5, 0), C(170, 20, 40), M.Fabric),
			P(V(3.4, 6, 0.6), V(0, 4, 1.6), C(230, 180, 50), M.Foil),
			P(V(2.6, 4.4, 0.2), V(0, 3.8, 1.25), C(170, 20, 40), M.Fabric),
			P(V(0.6, 1.4, 3.4), V(-1.9, 2.7, 0), C(230, 180, 50), M.Foil),
			P(V(0.6, 1.4, 3.4), V(1.9, 2.7, 0), C(230, 180, 50), M.Foil),
			P(V(0.8, 0.8, 0.8), V(0, 7.4, 1.6), C(255, 40, 80), M.Neon, BALL),
			P(V(0.6, 0.6, 0.6), V(-1.3, 7, 1.6), C(60, 140, 255), M.Neon, BALL),
			P(V(0.6, 0.6, 0.6), V(1.3, 7, 1.6), C(60, 255, 140), M.Neon, BALL),
		},
	},

	-- SECRET ---------------------------------------------------------------
	SpacePodBed = {
		name = "Space Pod Bed", rarity = "Secret", price = 5000000, income = 35000,
		parts = {
			P(V(6.5, 0.3, 6.5), V(0, 0.15, 0), C(140, 60, 255), M.Neon),
			P(V(6, 1, 4), V(0, 0.8, 0), C(240, 240, 250), M.Metal),
			P(V(4.4, 0.6, 3), V(0, 1.6, 0), C(120, 200, 255), M.Neon),
			P(V(5, 5, 5), V(0, 2.4, 0), C(150, 220, 255), M.Glass, { shape = "Ball", transparency = 0.6 }),
			P(V(0.7, 0.7, 0.7), V(0, 5.3, 0), C(255, 80, 80), M.Neon, BALL),
		},
	},
	InfinityCouch = {
		name = "Infinity Couch", rarity = "Secret", price = 12000000, income = 80000,
		parts = {
			P(V(7, 1.2, 3), V(0, 1.2, 0), C(20, 15, 35)),
			P(V(3.3, 0.6, 2.6), V(-1.7, 2.1, -0.1), C(120, 60, 255), M.Neon),
			P(V(3.3, 0.6, 2.6), V(1.7, 2.1, -0.1), C(255, 60, 200), M.Neon),
			P(V(7, 2.6, 0.8), V(0, 2.8, 1.1), C(20, 15, 35)),
			P(V(0.8, 1.8, 3), V(-3.5, 1.8, 0), C(20, 15, 35)),
			P(V(0.8, 1.8, 3), V(3.5, 1.8, 0), C(20, 15, 35)),
			P(V(1.4, 1.4, 1.4), V(-0.9, 5.6, 0), C(80, 230, 255), M.Neon, BALL),
			P(V(1.4, 1.4, 1.4), V(0.9, 5.6, 0), C(255, 80, 230), M.Neon, BALL),
		},
	},

	-- NEW FURNITURE --------------------------------------------------------
	PottedCactus = {
		name = "Potted Cactus", rarity = "Common", price = 40, income = 1.5,
		parts = {
			P(V(2, 1.6, 2), V(0, 0.8, 0), C(200, 110, 70), M.Slate),
			P(V(1, 3.6, 1), V(0, 3.2, 0), C(80, 170, 80), M.Grass),
			P(V(0.7, 1.6, 0.7), V(-0.8, 3.6, 0), C(80, 170, 80), M.Grass),
			P(V(0.7, 1.4, 0.7), V(0.8, 4, 0), C(80, 170, 80), M.Grass),
			P(V(0.5, 0.5, 0.5), V(0, 5.2, 0), C(255, 120, 180), M.SmoothPlastic, BALL),
		},
	},
	MiniFridge = {
		name = "Mini Fridge", rarity = "Common", price = 90, income = 3,
		parts = {
			P(V(2.6, 3.4, 2.4), V(0, 1.7, 0), C(235, 240, 245), M.SmoothPlastic),
			P(V(2.4, 0.08, 0.1), V(0, 2.3, -1.22), C(180, 190, 200), M.Metal),
			P(V(0.2, 1.2, 0.2), V(0.9, 1.6, -1.3), C(180, 190, 200), M.Metal),
			P(V(0.8, 0.6, 0.1), V(-0.5, 2.9, -1.25), C(255, 110, 110), M.SmoothPlastic),
		},
	},
	ArcadeMachine = {
		name = "Arcade Machine", rarity = "Uncommon", price = 1200, income = 25,
		parts = {
			P(V(3, 6.5, 2.6), V(0, 3.25, 0.2), C(40, 30, 90)),
			P(V(2.4, 1.8, 0.2), V(0, 4.6, -1.15), C(60, 255, 180), M.Neon),
			P(V(3, 0.6, 1.4), V(0, 3.2, -1.4), C(30, 25, 60)),
			P(V(0.4, 0.6, 0.4), V(-0.6, 3.7, -1.5), C(255, 60, 60), M.Neon, BALL),
			P(V(0.4, 0.4, 0.4), V(0.4, 3.6, -1.5), C(60, 160, 255), M.Neon, BALL),
			P(V(3.1, 0.8, 2.7), V(0, 6.2, 0.2), C(255, 80, 200), M.Neon),
		},
	},
	DiscoBall = {
		name = "Disco Ball", rarity = "Rare", price = 3200, income = 55,
		parts = {
			P(V(2.2, 0.3, 2.2), V(0, 0.15, 0), C(50, 50, 60), M.Metal),
			P(V(0.3, 4.5, 0.3), V(0, 2.5, 0), C(180, 180, 190), M.Metal),
			P(V(3, 3, 3), V(0, 6, 0), C(220, 225, 235), M.Foil, { shape = "Ball", reflectance = 0.6 }),
			P(V(0.6, 0.6, 0.6), V(1.3, 6.4, -0.6), C(255, 80, 200), M.Neon, BALL),
			P(V(0.6, 0.6, 0.6), V(-1.2, 5.6, -0.7), C(80, 200, 255), M.Neon, BALL),
		},
	},
	Jukebox = {
		name = "Jukebox", rarity = "Rare", price = 6000, income = 95,
		parts = {
			P(V(4, 5, 2.4), V(0, 2.5, 0), C(170, 40, 40), M.Wood),
			P(V(4.2, 2, 2.6), V(0, 5.6, 0), C(255, 170, 60), M.Neon, BALL),
			P(V(3, 1.4, 0.2), V(0, 3.2, -1.25), C(150, 230, 255), M.Glass, { transparency = 0.3 }),
			P(V(3.4, 0.3, 0.2), V(0, 1.6, -1.25), C(255, 220, 90), M.Neon),
			P(V(3.4, 0.3, 0.2), V(0, 4.3, -1.25), C(255, 90, 200), M.Neon),
		},
	},
	PopcornMachine = {
		name = "Popcorn Machine", rarity = "Epic", price = 35000, income = 450,
		parts = {
			P(V(3.6, 2.6, 3), V(0, 1.3, 0), C(200, 30, 40)),
			P(V(3.4, 3.4, 2.8), V(0, 4.3, 0), C(220, 240, 255), M.Glass, { transparency = 0.4 }),
			P(V(3, 1.4, 2.4), V(0, 3.4, 0), C(255, 240, 180), M.Sand),
			P(V(3.8, 0.8, 3.2), V(0, 6.4, 0), C(200, 30, 40)),
			P(V(1.2, 1, 1.2), V(0, 7.2, 0), C(255, 210, 60), M.Neon),
		},
	},
	WaterfallWall = {
		name = "Waterfall Wall", rarity = "Legendary", price = 220000, income = 2200,
		parts = {
			P(V(6.5, 1, 3), V(0, 0.5, 0), C(120, 120, 130), M.Slate),
			P(V(6.5, 7.5, 1), V(0, 4.25, 1), C(110, 110, 120), M.Slate),
			P(V(5.5, 6.8, 0.3), V(0, 4.4, 0.4), C(80, 200, 255), M.Neon, { transparency = 0.35 }),
			P(V(6, 0.3, 2.4), V(0, 1.1, -0.2), C(70, 170, 255), M.Glass, { transparency = 0.2 }),
			P(V(1, 1, 1), V(-2.2, 1.5, -0.8), C(90, 170, 90), M.Grass, BALL),
			P(V(0.8, 0.8, 0.8), V(2.3, 1.4, -0.9), C(90, 170, 90), M.Grass, BALL),
		},
	},
	DragonEggLamp = {
		name = "Dragon Egg Lamp", rarity = "Mythic", price = 1600000, income = 12000,
		parts = {
			P(V(3.6, 1, 3.6), V(0, 0.5, 0), C(60, 40, 30), M.Slate),
			P(V(0.6, 1.4, 0.6), V(-1.2, 1.6, 0), C(230, 170, 50), M.Foil),
			P(V(0.6, 1.4, 0.6), V(1.2, 1.6, 0), C(230, 170, 50), M.Foil),
			P(V(3.4, 3.4, 3.4), V(0, 3.6, 0), C(255, 90, 30), M.Neon, BALL),
			P(V(2.6, 2.6, 2.6), V(0, 5, 0), C(255, 150, 40), M.Neon, BALL),
			P(V(1, 1, 1), V(0, 6.4, 0), C(255, 230, 120), M.Neon, BALL),
		},
	},
	BlackHoleBeanbag = {
		name = "Black Hole Beanbag", rarity = "Secret", price = 25000000, income = 150000,
		parts = {
			P(V(7, 0.2, 7), V(0, 0.1, 0), C(150, 60, 255), M.Neon, { transparency = 0.3 }),
			P(V(4.4, 4.4, 4.4), V(0, 2.2, 0), C(5, 5, 10), M.SmoothPlastic, BALL),
			P(V(3, 3, 3), V(0, 3.6, 1.1), C(5, 5, 10), M.SmoothPlastic, BALL),
			P(V(5.4, 0.2, 5.4), V(0, 2.4, 0), C(255, 140, 40), M.Neon, { rot = V(15, 0, 10), transparency = 0.2 }),
			P(V(0.6, 0.6, 0.6), V(2.2, 5, 0), C(255, 255, 255), M.Neon, BALL),
		},
	},
	UnicornBed = {
		name = "Rainbow Unicorn Bed", rarity = "Secret", price = 40000000, income = 220000,
		parts = {
			P(V(6, 1.2, 7), V(0, 0.9, 0), C(255, 255, 255), M.Foil),
			P(V(5.6, 0.8, 6.6), V(0, 1.9, 0), C(255, 200, 240), M.Fabric),
			P(V(5.7, 0.3, 1.2), V(0, 2.4, -2.6), C(255, 80, 80), M.Neon),
			P(V(5.7, 0.3, 1.2), V(0, 2.4, -1.4), C(255, 200, 60), M.Neon),
			P(V(5.7, 0.3, 1.2), V(0, 2.4, -0.2), C(80, 255, 120), M.Neon),
			P(V(5.7, 0.3, 1.2), V(0, 2.4, 1), C(80, 160, 255), M.Neon),
			P(V(6, 4, 0.6), V(0, 3.5, 3.3), C(255, 255, 255), M.Foil),
			P(V(0.6, 2.6, 0.6), V(0, 6.6, 3.3), C(255, 215, 90), M.Neon, { rot = V(-15, 0, 0) }),
		},
	},
	-- ADMIN ITEM -----------------------------------------------------------------
	AdminGamingDesk = {
		name = "Admin Gaming Desk", rarity = "Admin", adminOnly = true, price = 100000000, income = 500000,
		parts = {
			-- Desk
			P(V(7.4, 0.4, 3), V(0, 3, 1.4), C(18, 18, 24), M.Metal),
			P(V(0.4, 2.8, 3), V(-3.5, 1.4, 1.4), C(18, 18, 24), M.Metal),
			P(V(0.4, 2.8, 3), V(3.5, 1.4, 1.4), C(18, 18, 24), M.Metal),
			P(V(7.4, 0.15, 0.15), V(0, 3.22, -0.1), C(0, 255, 90), M.Neon),
			P(V(0.12, 2.6, 0.12), V(-3.5, 1.4, -0.1), C(0, 255, 90), M.Neon),
			P(V(0.12, 2.6, 0.12), V(3.5, 1.4, -0.1), C(0, 255, 90), M.Neon),
			-- Main monitor
			P(V(0.4, 1.2, 0.4), V(0, 3.8, 2.3), C(30, 30, 36), M.Metal),
			P(V(4.4, 2.7, 0.3), V(0, 5.3, 2.3), C(10, 10, 14), M.Metal),
			P(V(4.1, 2.4, 0.05), V(0, 5.3, 2.12), C(5, 25, 12), M.SmoothPlastic, {
				text = "ADMIN PANEL\n> /give 1m\n> /fly  /speed\n> /kick  /take\nACCESS: OWNER",
			}),
			-- Side monitors, angled in
			P(V(2.6, 1.9, 0.3), V(-3.3, 4.9, 1.7), C(10, 10, 14), M.Metal, { rot = V(0, 25, 0) }),
			P(V(2.4, 1.7, 0.05), V(-3.37, 4.9, 1.53), C(5, 25, 12), M.SmoothPlastic, {
				rot = V(0, 25, 0),
				text = "ACCESS\nGRANTED",
			}),
			P(V(2.6, 1.9, 0.3), V(3.3, 4.9, 1.7), C(10, 10, 14), M.Metal, { rot = V(0, -25, 0) }),
			P(V(2.4, 1.7, 0.05), V(3.37, 4.9, 1.53), C(5, 25, 12), M.SmoothPlastic, {
				rot = V(0, -25, 0),
				text = "01001000\n10110101\n11010010",
			}),
			-- Keyboard, mouse, PC tower
			P(V(2.8, 0.15, 0.9), V(0, 3.28, 0.7), C(25, 25, 30)),
			P(V(2.8, 0.05, 0.05), V(0, 3.3, 0.24), C(0, 255, 90), M.Neon),
			P(V(0.45, 0.15, 0.65), V(2, 3.28, 0.7), C(25, 25, 30)),
			P(V(1.3, 2.6, 2.4), V(2.3, 1.3, 1.6), C(15, 15, 20), M.Metal),
			P(V(0.1, 2.2, 0.1), V(2.3, 1.3, 0.38), C(0, 255, 90), M.Neon),
			-- Gaming chair (back faces you)
			P(V(2.2, 0.3, 2.2), V(0, 0.15, -1.8), C(20, 20, 24), M.Metal),
			P(V(0.4, 1.6, 0.4), V(0, 1.1, -1.8), C(40, 40, 46), M.Metal),
			P(V(2.6, 0.6, 2.4), V(0, 2.2, -1.8), C(15, 15, 18), M.Fabric),
			P(V(2.6, 3.4, 0.5), V(0, 4.1, -2.9), C(15, 15, 18), M.Fabric),
			P(V(0.5, 3.2, 0.1), V(0, 4.1, -3.17), C(0, 255, 90), M.Neon),
			P(V(1.8, 0.8, 0.5), V(0, 6.2, -2.9), C(15, 15, 18), M.Fabric),
		},
	},

	-- EVENT ITEMS (event = the event they drop in) ------------------------------
	BargainBin = {
		name = "Bargain Bin", rarity = "Epic", event = "Clearance Sale", price = 30000, income = 400,
		parts = {
			P(V(4, 3, 4), V(0, 1.5, 0), C(200, 40, 40), M.Metal),
			P(V(3.6, 0.6, 3.6), V(0, 3.1, 0), C(255, 220, 60), M.SmoothPlastic),
			P(V(1, 1, 1), V(-0.8, 3.6, 0.5), C(90, 160, 255), M.SmoothPlastic, BALL),
			P(V(1.2, 0.8, 0.8), V(0.9, 3.6, -0.4), C(120, 220, 120)),
			P(V(3, 1.4, 0.2), V(0, 1.8, -2.05), C(255, 255, 255), M.Neon),
		},
	},
	ConveyorCouch = {
		name = "Conveyor Couch", rarity = "Epic", event = "Fast Belt", price = 40000, income = 500,
		parts = {
			P(V(6, 0.8, 3), V(0, 0.4, 0), C(45, 45, 58), M.DiamondPlate),
			P(V(5.6, 1.2, 2.6), V(0, 1.4, 0), C(255, 170, 40), M.Fabric),
			P(V(5.6, 2.4, 0.8), V(0, 2.8, 1), C(255, 170, 40), M.Fabric),
			P(V(0.4, 0.4, 3.1), V(-3, 0.6, 0), C(255, 80, 200), M.Neon),
			P(V(0.4, 0.4, 3.1), V(3, 0.6, 0), C(80, 220, 255), M.Neon),
		},
	},
	SunsetSofa = {
		name = "Sunset Sofa", rarity = "Legendary", event = "Golden Hour", price = 180000, income = 1900,
		parts = {
			P(V(6, 1.4, 3), V(0, 1, 0), C(255, 150, 60), M.Fabric),
			P(V(6, 2.6, 0.8), V(0, 2.6, 1.1), C(255, 110, 70), M.Fabric),
			P(V(0.8, 2, 3), V(-3, 1.6, 0), C(255, 190, 70), M.Fabric),
			P(V(0.8, 2, 3), V(3, 1.6, 0), C(255, 190, 70), M.Fabric),
			P(V(0.3, 2.4, 2.4), V(0, 4.6, 1.3), C(255, 220, 90), M.Neon, { shape = "Cylinder", rot = V(0, 90, 0) }),
		},
	},
	LuckyCloverChair = {
		name = "Lucky Clover Chair", rarity = "Legendary", event = "Luck Rush", price = 160000, income = 1700,
		parts = {
			P(V(0.6, 2, 0.6), V(0, 1, 0), C(60, 140, 60), M.Wood),
			P(V(3.4, 0.6, 3.4), V(0, 2.3, 0), C(80, 200, 90), M.Grass),
			P(V(2, 2, 0.6), V(-0.9, 3.8, 1.3), C(90, 220, 100), M.Grass, BALL),
			P(V(2, 2, 0.6), V(0.9, 3.8, 1.3), C(90, 220, 100), M.Grass, BALL),
			P(V(2, 2, 0.6), V(-0.9, 5.4, 1.3), C(90, 220, 100), M.Grass, BALL),
			P(V(2, 2, 0.6), V(0.9, 5.4, 1.3), C(90, 220, 100), M.Grass, BALL),
			P(V(0.6, 0.6, 0.6), V(0, 4.6, 0.9), C(255, 230, 90), M.Neon, BALL),
		},
	},
	DiscoDanceFloor = {
		name = "Disco Dance Floor", rarity = "Legendary", event = "Disco Night", price = 200000, income = 2100,
		parts = {
			P(V(2.8, 0.4, 2.8), V(-1.5, 0.2, -1.5), C(255, 80, 200), M.Neon),
			P(V(2.8, 0.4, 2.8), V(1.5, 0.2, -1.5), C(80, 220, 255), M.Neon),
			P(V(2.8, 0.4, 2.8), V(-1.5, 0.2, 1.5), C(255, 230, 80), M.Neon),
			P(V(2.8, 0.4, 2.8), V(1.5, 0.2, 1.5), C(120, 255, 120), M.Neon),
			P(V(0.3, 5, 0.3), V(0, 2.9, 0), C(200, 200, 210), M.Metal),
			P(V(1.8, 1.8, 1.8), V(0, 5.6, 0), C(230, 230, 240), M.Foil, BALL),
		},
	},
	RocketChair = {
		name = "Rocket Chair", rarity = "Legendary", event = "Speed Frenzy", price = 210000, income = 2200,
		parts = {
			P(V(5, 2.6, 2.6), V(0, 3, 0), C(235, 235, 245), M.Metal, { shape = "Cylinder", rot = V(0, 0, 90) }),
			P(V(2, 2, 2), V(0, 5.8, 0), C(220, 50, 60), M.SmoothPlastic, BALL),
			P(V(2.2, 0.5, 1.6), V(0, 2.6, -1.5), C(60, 60, 80)),
			P(V(0.4, 2, 1.6), V(-1.6, 1.2, 0), C(220, 50, 60)),
			P(V(0.4, 2, 1.6), V(1.6, 1.2, 0), C(220, 50, 60)),
			P(V(1.6, 0.6, 1.6), V(0, 0.3, 0), C(255, 150, 40), M.Neon),
		},
	},
	TwinATM = {
		name = "Twin ATM", rarity = "Legendary", event = "Double Income", price = 250000, income = 2600,
		parts = {
			P(V(2.4, 5, 2), V(-1.4, 2.5, 0), C(60, 70, 90), M.Metal),
			P(V(2.4, 5, 2), V(1.4, 2.5, 0), C(60, 70, 90), M.Metal),
			P(V(1.8, 1.2, 0.2), V(-1.4, 3.6, -1.05), C(90, 220, 255), M.Neon),
			P(V(1.8, 1.2, 0.2), V(1.4, 3.6, -1.05), C(90, 220, 255), M.Neon),
			P(V(1.4, 0.3, 0.2), V(-1.4, 2.3, -1.05), C(120, 255, 140), M.Neon),
			P(V(1.4, 0.3, 0.2), V(1.4, 2.3, -1.05), C(120, 255, 140), M.Neon),
			P(V(5.4, 0.6, 2.2), V(0, 5.3, 0), C(255, 210, 60), M.Neon),
		},
	},
	MeteorRockLamp = {
		name = "Meteor Rock Lamp", rarity = "Mythic", event = "Meteor Shower", price = 900000, income = 7000,
		parts = {
			P(V(3.6, 0.8, 3.6), V(0, 0.4, 0), C(40, 35, 50), M.Slate),
			P(V(3.2, 3.2, 3.2), V(0, 2.6, 0), C(80, 60, 100), M.Slate, BALL),
			P(V(1.2, 1.2, 1.2), V(-1, 3.6, -1), C(170, 90, 255), M.Neon, BALL),
			P(V(0.9, 0.9, 0.9), V(1.1, 2.4, -1.2), C(120, 200, 255), M.Neon, BALL),
			P(V(1, 1, 1), V(0.6, 4.1, 0.6), C(255, 120, 60), M.Neon, BALL),
		},
	},
	IceThrone = {
		name = "Ice Throne", rarity = "Mythic", event = "Diamond Dust", price = 1100000, income = 8500,
		parts = {
			P(V(4, 1.6, 3.6), V(0, 0.8, 0), C(170, 230, 255), M.Ice),
			P(V(3.4, 0.8, 3), V(0, 2, 0), C(200, 245, 255), M.Glass, { transparency = 0.2 }),
			P(V(4, 6, 0.8), V(0, 4.4, 1.4), C(170, 230, 255), M.Ice),
			P(V(0.8, 2.2, 0.8), V(-1.6, 8.3, 1.4), C(150, 230, 255), M.Neon, { rot = V(0, 45, 0) }),
			P(V(0.8, 2.6, 0.8), V(0, 8.5, 1.4), C(150, 230, 255), M.Neon, { rot = V(0, 45, 0) }),
			P(V(0.8, 2.2, 0.8), V(1.6, 8.3, 1.4), C(150, 230, 255), M.Neon, { rot = V(0, 45, 0) }),
		},
	},
	MoneyVault = {
		name = "Money Vault", rarity = "Mythic", event = "Money Rain", price = 1200000, income = 9500,
		parts = {
			P(V(5, 5, 4), V(0, 2.5, 0.3), C(110, 115, 125), M.DiamondPlate),
			P(V(0.4, 3.4, 3.4), V(0, 2.7, -1.9), C(150, 155, 165), M.Metal, { shape = "Cylinder", rot = V(0, 90, 0) }),
			P(V(0.4, 2.4, 0.3), V(0, 2.7, -2.15), C(255, 210, 60), M.Foil),
			P(V(2.4, 0.4, 0.3), V(0, 2.7, -2.15), C(255, 210, 60), M.Foil),
			P(V(2.4, 0.6, 1.2), V(-1.2, 5.3, 0), C(90, 220, 110), M.Neon),
			P(V(2.4, 0.6, 1.2), V(1, 5.9, 0.4), C(90, 220, 110), M.Neon),
		},
	},
	RainbowSlide = {
		name = "Rainbow Slide", rarity = "Mythic", event = "Rainbow Party", price = 1400000, income = 11000,
		parts = {
			P(V(2, 6, 2), V(0, 3, 2), C(255, 255, 255), M.Foil),
			P(V(1.6, 0.3, 6.5), V(0, 3.2, -0.6), C(255, 80, 80), M.Neon, { rot = V(-42, 0, 0) }),
			P(V(0.3, 0.6, 6.5), V(-0.9, 3.4, -0.6), C(255, 210, 60), M.Neon, { rot = V(-42, 0, 0) }),
			P(V(0.3, 0.6, 6.5), V(0.9, 3.4, -0.6), C(80, 160, 255), M.Neon, { rot = V(-42, 0, 0) }),
			P(V(2.4, 0.4, 2.4), V(0, 6.2, 2), C(120, 255, 120), M.Neon),
		},
	},
	StormCloudBed = {
		name = "Storm Cloud Bed", rarity = "Mythic", event = "Secret Storm", price = 2000000, income = 15000,
		parts = {
			P(V(3, 3, 3), V(-1.6, 2.2, 0), C(90, 90, 110), M.SmoothPlastic, BALL),
			P(V(3.6, 3.6, 3.6), V(0.4, 2.6, 0.4), C(110, 110, 130), M.SmoothPlastic, BALL),
			P(V(3, 3, 3), V(2, 2.1, -0.5), C(90, 90, 110), M.SmoothPlastic, BALL),
			P(V(5.6, 0.6, 3.6), V(0.2, 3.2, -0.2), C(220, 220, 240), M.Fabric),
			P(V(0.4, 2.6, 0.2), V(-0.6, 1, -1.8), C(255, 240, 90), M.Neon, { rot = V(0, 0, 25) }),
			P(V(0.4, 2, 0.2), V(1.4, 1, -1.8), C(255, 240, 90), M.Neon, { rot = V(0, 0, -25) }),
		},
	},
}

return Items
