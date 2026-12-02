-- Furniture Heist installer.
-- 1) In Roblox Studio open a new Baseplate place.
-- 2) View tab -> Command Bar.
-- 3) Paste this whole file into the Command Bar and press Enter.
-- 4) Press Play!
local function folder(name, parent)
	local old = parent:FindFirstChild(name)
	if old then old:Destroy() end
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end
local function make(class, name, parent, source)
	local s = Instance.new(class)
	s.Name = name
	s.Source = source
	s.Parent = parent
end
local shared = folder("Shared", game:GetService("ReplicatedStorage"))
local server = folder("Server", game:GetService("ServerScriptService"))
local client = folder("Client", game:GetService("StarterPlayer"):WaitForChild("StarterPlayerScripts"))
make("ModuleScript", "Config", shared, [=[
--[[
	Tuning knobs and shared helpers. Used by both server and client.
]]

local Items = require(script.Parent.Items)

local Config = {}

Config.GAME_NAME = "Furniture Heist"
Config.DATASTORE_NAME = "FurnitureHeist_v1"

-- Economy
Config.START_CASH = 100
Config.SLOTS_PER_PLOT = 10
Config.SELL_RATE = 0.5 -- sell for 50% of the item's value

-- Bases
Config.LOCK_DURATION = 45 -- seconds a base stays locked after pressing the lock pad

-- Stealing
Config.STEAL_HOLD = 1.5 -- seconds to hold the Steal prompt
Config.NORMAL_WALKSPEED = 18
Config.CARRY_WALKSPEED = 11
Config.BONK_RANGE = 8
Config.BONK_COOLDOWN = 0.8

-- Conveyor
Config.BELT_SPEED = 7 -- studs / second
Config.BELT_SPAWN_INTERVAL = 2.5 -- seconds between drops

-- Rebirth
Config.REBIRTH_BASE = 250000
Config.REBIRTH_GROWTH = 4
Config.REBIRTH_BONUS = 0.5 -- +50% income per rebirth

-- Weather / admin-style global events
Config.EVENT_MIN_GAP = 150
Config.EVENT_MAX_GAP = 270

Config.RarityOrder = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Secret" }
Config.Rarities = {
	Common = { weight = 50, color = Color3.fromRGB(205, 205, 205) },
	Uncommon = { weight = 25, color = Color3.fromRGB(90, 220, 110) },
	Rare = { weight = 13, color = Color3.fromRGB(70, 160, 255) },
	Epic = { weight = 7, color = Color3.fromRGB(190, 90, 255) },
	Legendary = { weight = 3.5, color = Color3.fromRGB(255, 190, 40) },
	Mythic = { weight = 1.2, color = Color3.fromRGB(255, 70, 90) },
	Secret = { weight = 0.3, color = Color3.fromRGB(30, 30, 30) },
}

-- Checked rarest-first; the first one that rolls wins.
Config.MutationOrder = { "Cosmic", "Rainbow", "Diamond", "Gold" }
Config.Mutations = {
	None = { mult = 1, chance = 0, color = Color3.fromRGB(255, 255, 255) },
	Gold = { mult = 2, chance = 0.06, color = Color3.fromRGB(255, 205, 50) },
	Diamond = { mult = 3, chance = 0.02, color = Color3.fromRGB(150, 230, 255) },
	Rainbow = { mult = 5, chance = 0.008, color = Color3.fromRGB(255, 120, 220) },
	Cosmic = { mult = 10, chance = 0.002, color = Color3.fromRGB(160, 90, 255) },
}

Config.Events = {
	{
		name = "Golden Hour",
		description = "Gold mutations are 6x more likely!",
		duration = 90,
		color = Color3.fromRGB(255, 190, 60),
		mods = { mutBoost = { Gold = 6 } },
		lighting = {
			ClockTime = 17.6,
			Ambient = Color3.fromRGB(150, 100, 50),
			OutdoorAmbient = Color3.fromRGB(200, 140, 80),
		},
	},
	{
		name = "Disco Night",
		description = "Rainbow mutations are 8x more likely!",
		duration = 90,
		color = Color3.fromRGB(255, 90, 220),
		mods = { mutBoost = { Rainbow = 8 } },
		lighting = {
			ClockTime = 0,
			OutdoorAmbient = Color3.fromRGB(110, 60, 150),
		},
		effect = "disco",
	},
	{
		name = "Meteor Shower",
		description = "Cosmic mutations are 10x more likely!",
		duration = 75,
		color = Color3.fromRGB(150, 90, 255),
		mods = { mutBoost = { Cosmic = 10, Diamond = 2 } },
		lighting = {
			ClockTime = 21,
			Ambient = Color3.fromRGB(70, 40, 110),
			OutdoorAmbient = Color3.fromRGB(90, 60, 140),
		},
		effect = "meteors",
	},
	{
		name = "Luck Rush",
		description = "Rare+ furniture drops 3x more often!",
		duration = 90,
		color = Color3.fromRGB(90, 255, 140),
		mods = { luck = 3 },
		lighting = {
			Ambient = Color3.fromRGB(70, 140, 90),
			OutdoorAmbient = Color3.fromRGB(110, 190, 130),
		},
	},
	{
		name = "Clearance Sale",
		description = "Everything on the conveyor is 40% off!",
		duration = 60,
		color = Color3.fromRGB(255, 90, 90),
		mods = { priceMult = 0.6, spawnMult = 0.7 },
		lighting = {},
	},
}

-- Items --------------------------------------------------------------------

Config.Items = Items.defs
Config.ItemOrder = Items.order
Config.ItemsByRarity = {}
for _, rarity in Config.RarityOrder do
	Config.ItemsByRarity[rarity] = {}
end
for _, id in Items.order do
	table.insert(Config.ItemsByRarity[Items.defs[id].rarity], id)
end

function Config.rarityIndex(rarity: string): number
	return table.find(Config.RarityOrder, rarity) or 1
end

function Config.itemPrice(itemId: string, mutation: string?): number
	local def = Config.Items[itemId]
	local mut = Config.Mutations[mutation or "None"] or Config.Mutations.None
	return def.price * mut.mult
end

function Config.itemIncome(itemId: string, mutation: string?): number
	local def = Config.Items[itemId]
	local mut = Config.Mutations[mutation or "None"] or Config.Mutations.None
	return def.income * mut.mult
end

function Config.sellValue(itemId: string, mutation: string?): number
	return math.floor(Config.itemPrice(itemId, mutation) * Config.SELL_RATE)
end

function Config.itemLabel(itemId: string, mutation: string?): string
	local name = Config.Items[itemId].name
	if mutation and mutation ~= "None" then
		return mutation .. " " .. name
	end
	return name
end

function Config.rebirthCost(rebirths: number): number
	return Config.REBIRTH_BASE * Config.REBIRTH_GROWTH ^ rebirths
end

function Config.multiplier(rebirths: number): number
	return 1 + Config.REBIRTH_BONUS * rebirths
end

-- Formatting -----------------------------------------------------------------

local SUFFIXES = { "", "K", "M", "B", "T", "Qa", "Qi", "Sx" }

function Config.short(n: number): string
	n = math.floor(n)
	local v = math.abs(n)
	local i = 1
	while v >= 1000 and i < #SUFFIXES do
		v /= 1000
		i += 1
	end
	if i == 1 then
		return tostring(n)
	end
	local sign = if n < 0 then "-" else ""
	local text = string.format("%.1f", v)
	text = (string.gsub(text, "%.0$", ""))
	return sign .. text .. SUFFIXES[i]
end

function Config.money(n: number): string
	return "$" .. Config.short(n)
end

return Config
]=])
make("ModuleScript", "Items", shared, [=[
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
	"PlasticChair", "FloorLamp", "BeanBag",
	"LavaLamp", "Bookshelf", "GamingChair",
	"NeonSign", "Aquarium",
	"GrandPiano", "CanopyBed",
	"Chandelier", "HotTub",
	"GoldenToilet", "RoyalThrone",
	"SpacePodBed", "InfinityCouch",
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
}

return Items
]=])
make("ModuleScript", "Combat", server, [=[
--[[
	The Bonk Bat: knocks players back and makes thieves drop what they're
	carrying (the item flies back to its owner's base).
]]

local Players = game:GetService("Players")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Plots = require(script.Parent.Plots)

local Combat = {}

local notify: (Player?, string, Color3?) -> () = function() end
local lastSwing: { [Player]: number } = {}

local BASE_GRIP = CFrame.new(0, -1.6, 0)
local SWING_GRIP = BASE_GRIP * CFrame.Angles(math.rad(-80), 0, 0)

local function knockback(root: BasePart, direction: Vector3)
	local flat = Vector3.new(direction.X, 0, direction.Z)
	if flat.Magnitude < 0.01 then
		flat = Vector3.new(0, 0, 1)
	end
	local bv = Instance.new("BodyVelocity")
	bv.MaxForce = Vector3.new(1e6, 1e6, 1e6)
	bv.Velocity = flat.Unit * 55 + Vector3.new(0, 28, 0)
	bv.Parent = root
	Debris:AddItem(bv, 0.2)
end

local function swing(tool: Tool)
	local char = tool.Parent
	local player = char and Players:GetPlayerFromCharacter(char)
	if not player then
		return
	end
	local t = os.clock()
	if t - (lastSwing[player] or 0) < Config.BONK_COOLDOWN then
		return
	end
	lastSwing[player] = t

	tool.Grip = SWING_GRIP
	task.delay(0.18, function()
		tool.Grip = BASE_GRIP
	end)

	local root = (char :: Model):FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end

	for _, other in Players:GetPlayers() do
		if other ~= player and other.Character then
			local oroot = other.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local ohum = other.Character:FindFirstChildOfClass("Humanoid")
			if oroot and ohum and ohum.Health > 0 then
				local offset = oroot.Position - root.Position
				if offset.Magnitude <= Config.BONK_RANGE and offset.Magnitude > 0
					and root.CFrame.LookVector:Dot(offset.Unit) > 0.2 then
					knockback(oroot, offset)
					if Plots.isCarrying(other) then
						Plots.dropCarry(other, "bonk")
						notify(player, "BONK! You stopped " .. other.DisplayName .. "'s heist!", Color3.fromRGB(110, 255, 130))
					end
				end
			end
		end
	end
end

local function makeBat(): Tool
	local tool = Instance.new("Tool")
	tool.Name = "Bonk Bat"
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	tool.Grip = BASE_GRIP

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.5, 4, 0.5)
	handle.Color = Color3.fromRGB(170, 120, 70)
	handle.Material = Enum.Material.Wood
	handle.CanCollide = false
	handle.Massless = true
	handle.Parent = tool

	local head = Instance.new("Part")
	head.Name = "Head"
	head.Shape = Enum.PartType.Ball
	head.Size = Vector3.new(1.6, 1.6, 1.6)
	head.Color = Color3.fromRGB(255, 90, 150)
	head.Material = Enum.Material.SmoothPlastic
	head.CanCollide = false
	head.Massless = true
	head.CFrame = handle.CFrame * CFrame.new(0, 2, 0)
	head.Parent = tool

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = handle
	weld.Part1 = head
	weld.Parent = head

	tool.Activated:Connect(function()
		swing(tool)
	end)
	return tool
end

function Combat.giveBat(player: Player)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if backpack and not backpack:FindFirstChild("Bonk Bat") then
		makeBat().Parent = backpack
	end
end

function Combat.init(notifyFn)
	notify = notifyFn
	Players.PlayerRemoving:Connect(function(player)
		lastSwing[player] = nil
	end)
end

return Combat
]=])
make("ModuleScript", "Conveyor", server, [=[
--[[
	The drop conveyor: rolls random furniture (rarity + mutation), slides it
	down the belt, and lets players buy it with a prompt.
]]

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local ItemBuilder = require(script.Parent.ItemBuilder)
local World = require(script.Parent.World)
local Events = require(script.Parent.Events)

local Conveyor = {}

local folder: Folder
local beltItems = {}
local onBuy: (Player, any) -> boolean = function()
	return false
end
local notify: (Player?, string, Color3?) -> () = function() end

-- Belt items face -X so their fronts are visible from the walkway.
local FACING = CFrame.Angles(0, math.pi / 2, 0)

local function beltCFrame(z: number): CFrame
	return CFrame.new(0, World.BELT_Y, z) * FACING
end

function Conveyor.roll(mods): (string, string)
	local luck = mods.luck or 1
	local weights = {}
	local total = 0
	for i, rarity in Config.RarityOrder do
		local w = Config.Rarities[rarity].weight * (if i >= 3 then luck else 1)
		weights[i] = w
		total += w
	end

	local pick = math.random() * total
	local rarity = Config.RarityOrder[#Config.RarityOrder]
	for i, r in Config.RarityOrder do
		pick -= weights[i]
		if pick <= 0 then
			rarity = r
			break
		end
	end

	local pool = Config.ItemsByRarity[rarity]
	local itemId = pool[math.random(1, #pool)]

	local mut = "None"
	for _, m in Config.MutationOrder do
		local boost = (mods.mutBoost and mods.mutBoost[m]) or 1
		if math.random() < Config.Mutations[m].chance * boost then
			mut = m
			break
		end
	end

	return itemId, mut
end

function Conveyor.spawn(itemId: string?, mutation: string?)
	local mods = Events.mods()
	local id, mut
	if itemId and Config.Items[itemId] then
		id, mut = itemId, mutation or "None"
	else
		id, mut = Conveyor.roll(mods)
	end
	if not Config.Mutations[mut] then
		mut = "None"
	end

	local def = Config.Items[id]
	local price = math.max(1, math.floor(Config.itemPrice(id, mut) * (mods.priceMult or 1)))
	local model = ItemBuilder.build(id, mut, { price = price })
	model:PivotTo(beltCFrame(World.BELT_START_Z))

	local entry = { model = model, z = World.BELT_START_Z, itemId = id, mut = mut, price = price, sold = false }

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "BuyPrompt"
	prompt.ActionText = "Buy " .. Config.money(price)
	prompt.ObjectText = Config.itemLabel(id, mut)
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("PromptType", "Buy")
	prompt.Parent = (model.PrimaryPart :: BasePart):FindFirstChild("PromptAttachment")
	prompt.Triggered:Connect(function(player)
		if entry.sold then
			return
		end
		if onBuy(player, entry) then
			entry.sold = true
			model:Destroy()
		end
	end)

	model.Parent = folder
	table.insert(beltItems, entry)

	local rarityIndex = Config.rarityIndex(def.rarity)
	if rarityIndex >= 6 or mut == "Rainbow" or mut == "Cosmic" then
		notify(nil, "‼ A " .. string.upper(def.rarity) .. " " .. Config.itemLabel(id, mut) .. " is on the conveyor!", Config.Rarities[def.rarity].color)
	end
end

function Conveyor.start(buyFn, notifyFn)
	onBuy = buyFn
	notify = notifyFn

	folder = Instance.new("Folder")
	folder.Name = "Conveyor"
	folder.Parent = workspace

	RunService.Heartbeat:Connect(function(dt)
		for i = #beltItems, 1, -1 do
			local e = beltItems[i]
			if e.sold or not e.model.Parent then
				table.remove(beltItems, i)
			else
				e.z += Config.BELT_SPEED * dt
				if e.z > World.BELT_END_Z then
					e.model:Destroy()
					table.remove(beltItems, i)
				else
					e.model:PivotTo(beltCFrame(e.z))
				end
			end
		end
	end)

	task.spawn(function()
		while true do
			Conveyor.spawn(nil, nil)
			task.wait(Config.BELT_SPAWN_INTERVAL * (Events.mods().spawnMult or 1))
		end
	end)
end

return Conveyor
]=])
make("ModuleScript", "Data", server, [=[
--[[
	Player profiles: cash, rebirths and owned furniture, saved with DataStores.
	If a load fails we refuse to save for that session so we never overwrite
	real progress with an empty profile.
]]

local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local Data = {}

local profiles: { [Player]: any } = {}
local store: DataStore? = nil

do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(Config.DATASTORE_NAME)
	end)
	if ok then
		store = result
	else
		warn("[Data] DataStores unavailable, progress will not save:", result)
	end
end

local function key(player: Player): string
	return "player_" .. player.UserId
end

local function setupLeaderstats(player: Player)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"

	local cash = Instance.new("StringValue")
	cash.Name = "Cash"
	cash.Value = "$0"
	cash.Parent = stats

	local rebirths = Instance.new("IntValue")
	rebirths.Name = "Rebirths"
	rebirths.Parent = stats

	stats.Parent = player
end

function Data.load(player: Player)
	local saved = nil
	local failed = false

	if store then
		for attempt = 1, 3 do
			local ok, result = pcall(function()
				return (store :: DataStore):GetAsync(key(player))
			end)
			if ok then
				saved = result
				failed = false
				break
			end
			failed = true
			warn(("[Data] Load attempt %d failed for %s: %s"):format(attempt, player.Name, tostring(result)))
			-- Studio without API access will never succeed; don't keep retrying.
			if string.find(tostring(result), "403") or string.find(tostring(result), "not allowed") then
				break
			end
			task.wait(1)
		end
	end

	local data = {
		cash = Config.START_CASH,
		rebirths = 0,
		items = {},
		noSave = failed,
	}
	if type(saved) == "table" then
		data.cash = tonumber(saved.cash) or data.cash
		data.rebirths = tonumber(saved.rebirths) or 0
		if type(saved.items) == "table" then
			data.items = saved.items
		end
	end

	profiles[player] = data
	setupLeaderstats(player)
	Data.refresh(player)
	return data
end

function Data.save(player: Player, items: { any }?)
	local data = profiles[player]
	if not data then
		return
	end
	if items then
		data.items = items
	end
	if not store or data.noSave then
		return
	end

	local payload = {
		cash = data.cash,
		rebirths = data.rebirths,
		items = data.items,
		savedAt = os.time(),
	}
	for attempt = 1, 3 do
		local ok, err = pcall(function()
			(store :: DataStore):SetAsync(key(player), payload, { player.UserId })
		end)
		if ok then
			return
		end
		warn(("[Data] Save attempt %d failed for %s: %s"):format(attempt, player.Name, tostring(err)))
		task.wait(1)
	end
end

function Data.get(player: Player)
	return profiles[player]
end

function Data.remove(player: Player)
	profiles[player] = nil
end

function Data.multiplier(player: Player): number
	local data = profiles[player]
	return if data then Config.multiplier(data.rebirths) else 1
end

function Data.refresh(player: Player)
	local data = profiles[player]
	if not data then
		return
	end
	player:SetAttribute("Cash", data.cash)
	player:SetAttribute("Rebirths", data.rebirths)
	player:SetAttribute("Multiplier", Config.multiplier(data.rebirths))
	player:SetAttribute("RebirthCost", Config.rebirthCost(data.rebirths))

	local stats = player:FindFirstChild("leaderstats")
	if stats then
		local cash = stats:FindFirstChild("Cash") :: StringValue?
		local rebirths = stats:FindFirstChild("Rebirths") :: IntValue?
		if cash then
			cash.Value = Config.money(data.cash)
		end
		if rebirths then
			rebirths.Value = data.rebirths
		end
	end
end

function Data.addCash(player: Player, amount: number)
	local data = profiles[player]
	if not data then
		return
	end
	data.cash = math.max(0, data.cash + amount)
	Data.refresh(player)
end

return Data
]=])
make("ModuleScript", "Events", server, [=[
--[[
	Server-wide "weather" events that boost mutations, luck or prices for a
	short time. Clients read workspace attributes to show a banner.
]]

local Lighting = game:GetService("Lighting")
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local Events = {}

local DEFAULT_MODS = { mutBoost = {}, luck = 1, priceMult = 1, spawnMult = 1 }
local current = nil
local activeToken = nil
local notify: (Player?, string, Color3?) -> () = function() end
local originalLighting: { [string]: any } = {}

local LIGHTING_KEYS = { "ClockTime", "Ambient", "OutdoorAmbient", "Brightness" }

function Events.mods()
	if current then
		local m = current.mods
		return {
			mutBoost = m.mutBoost or {},
			luck = m.luck or 1,
			priceMult = m.priceMult or 1,
			spawnMult = m.spawnMult or 1,
		}
	end
	return DEFAULT_MODS
end

local function restoreLighting()
	for key, value in originalLighting do
		(Lighting :: any)[key] = value
	end
end

local function spawnMeteor()
	local target = Vector3.new(math.random(-150, 150), 0, math.random(-170, 170))
	local meteor = Instance.new("Part")
	meteor.Shape = Enum.PartType.Ball
	meteor.Size = Vector3.new(4, 4, 4)
	meteor.Material = Enum.Material.Neon
	meteor.Color = Color3.fromRGB(180, 110, 255)
	meteor.Anchored = true
	meteor.CanCollide = false
	meteor.CanQuery = false
	meteor.CanTouch = false
	meteor.Position = target + Vector3.new(40, 180, 0)
	local fire = Instance.new("Fire")
	fire.Color = Color3.fromRGB(170, 90, 255)
	fire.SecondaryColor = Color3.fromRGB(80, 200, 255)
	fire.Size = 8
	fire.Parent = meteor
	meteor.Parent = workspace

	local tween = TweenService:Create(meteor, TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = target })
	tween.Completed:Connect(function()
		local boom = Instance.new("Explosion")
		boom.Position = target
		boom.BlastPressure = 0
		boom.BlastRadius = 6
		boom.DestroyJointRadiusPercent = 0
		boom.Parent = workspace
		meteor:Destroy()
	end)
	tween:Play()
	Debris:AddItem(meteor, 3)
end

local function runEvent(ev)
	local token = {}
	activeToken = token
	current = ev

	restoreLighting()
	for key, value in ev.lighting or {} do
		(Lighting :: any)[key] = value
	end

	workspace:SetAttribute("ActiveEvent", ev.name)
	workspace:SetAttribute("EventDescription", ev.description)
	workspace:SetAttribute("EventColor", ev.color)
	workspace:SetAttribute("EventEndsAt", workspace:GetServerTimeNow() + ev.duration)
	notify(nil, "🌟 " .. string.upper(ev.name) .. "! " .. ev.description, ev.color)

	local endsAt = os.clock() + ev.duration
	local hue = 0
	while os.clock() < endsAt and activeToken == token do
		if ev.effect == "disco" then
			hue = (hue + 0.07) % 1
			Lighting.Ambient = Color3.fromHSV(hue, 0.75, 0.75)
		elseif ev.effect == "meteors" then
			spawnMeteor()
		end
		task.wait(0.4)
	end

	if activeToken == token then
		activeToken = nil
		current = nil
		restoreLighting()
		workspace:SetAttribute("ActiveEvent", nil)
		workspace:SetAttribute("EventDescription", nil)
		workspace:SetAttribute("EventColor", nil)
		workspace:SetAttribute("EventEndsAt", nil)
		notify(nil, ev.name .. " has ended.", Color3.fromRGB(220, 220, 220))
	end
end

-- Start a specific event by name (or a random one). Used by the scheduler
-- and by the Studio test commands.
function Events.trigger(name: string?)
	local chosen = nil
	if name then
		for _, ev in Config.Events do
			if string.lower(ev.name) == string.lower(name) then
				chosen = ev
			end
		end
	end
	chosen = chosen or Config.Events[math.random(1, #Config.Events)]
	task.spawn(runEvent, chosen)
end

function Events.start(notifyFn)
	notify = notifyFn
	for _, key in LIGHTING_KEYS do
		originalLighting[key] = (Lighting :: any)[key]
	end
	task.spawn(function()
		while true do
			task.wait(math.random(Config.EVENT_MIN_GAP, Config.EVENT_MAX_GAP))
			if not current then
				Events.trigger(nil)
			end
		end
	end)
end

return Events
]=])
make("ModuleScript", "ItemBuilder", server, [=[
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
		part.Parent = model
		top = math.max(top, pd.pos.Y + pd.size.Y / 2)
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
		local rarityLabel = textLabel(bb, def.rarity, rarity.color, 3, h)
		if def.rarity == "Secret" then
			rarityLabel.TextStrokeColor3 = Color3.new(1, 1, 1)
			rarityLabel.TextStrokeTransparency = 0
		end
		textLabel(bb, Config.money(Config.itemIncome(itemId, mut)) .. "/s", Color3.fromRGB(110, 255, 120), 4, h)
		if hasPrice then
			textLabel(bb, Config.money(options.price), Color3.fromRGB(255, 230, 80), 5, h)
		end
	end

	return model
end

return ItemBuilder
]=])
make("Script", "Main", server, [=[
--[[
	Furniture Heist — server entry point.
	Wires the world, bases, conveyor, events, combat and saving together.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local World = require(script.Parent.World)
local Data = require(script.Parent.Data)
local Plots = require(script.Parent.Plots)
local Events = require(script.Parent.Events)
local Conveyor = require(script.Parent.Conveyor)
local Combat = require(script.Parent.Combat)

local RED = Color3.fromRGB(255, 90, 90)
local GREEN = Color3.fromRGB(110, 255, 130)
local GOLD = Color3.fromRGB(255, 210, 80)

-- Remotes -------------------------------------------------------------------------

local remotes = Instance.new("Folder")
remotes.Name = "Remotes"

local notifyRemote = Instance.new("RemoteEvent")
notifyRemote.Name = "Notify"
notifyRemote.Parent = remotes

local homeRemote = Instance.new("RemoteEvent")
homeRemote.Name = "GoHome"
homeRemote.Parent = remotes

local rebirthRemote = Instance.new("RemoteFunction")
rebirthRemote.Name = "Rebirth"
rebirthRemote.Parent = remotes

remotes.Parent = ReplicatedStorage

local function notify(target: Player?, text: string, color: Color3?)
	if target then
		if target.Parent then
			notifyRemote:FireClient(target, text, color)
		end
	else
		notifyRemote:FireAllClients(text, color)
	end
end

-- World ---------------------------------------------------------------------------

local plots = World.build()
Plots.init(plots, notify)
Events.start(notify)
Combat.init(notify)

local function onBuy(player: Player, entry): boolean
	local data = Data.get(player)
	if not data or not Plots.hasPlot(player) then
		return false
	end
	if data.cash < entry.price then
		notify(player, "Not enough cash! You need " .. Config.money(entry.price), RED)
		return false
	end
	if not Plots.freeSlot(player) then
		notify(player, "Your base is full! Sell something first.", RED)
		return false
	end
	Data.addCash(player, -entry.price)
	Plots.addItem(player, entry.itemId, entry.mut)
	notify(player, "Bought " .. Config.itemLabel(entry.itemId, entry.mut) .. "!", GREEN)
	return true
end

Conveyor.start(onBuy, notify)

-- Players -------------------------------------------------------------------------

local function onCharacter(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if not humanoid then
		return
	end
	humanoid.WalkSpeed = Config.NORMAL_WALKSPEED
	humanoid.Died:Connect(function()
		Plots.dropCarry(player, "died")
	end)

	player:WaitForChild("Backpack", 10)
	Combat.giveBat(player)

	if character:WaitForChild("HumanoidRootPart", 10) then
		task.wait(0.1)
		Plots.teleportHome(player)
	end
end

local function handleCommand(player: Player, message: string)
	-- Test helpers, only active in Roblox Studio.
	if not RunService:IsStudio() then
		return
	end
	local cmd, arg = string.match(message, "^!(%w+)%s*(.*)$")
	if cmd == "cash" then
		Data.addCash(player, tonumber(arg) or 1e6)
	elseif cmd == "event" then
		Events.trigger(if arg ~= "" then arg else nil)
	elseif cmd == "drop" then
		local id, mut = string.match(arg, "^(%w+)%s*(%w*)$")
		Conveyor.spawn(id, if mut and mut ~= "" then mut else nil)
	end
end

local function onPlayerAdded(player: Player)
	local existingCharacter = player.Character
	player.CharacterAdded:Connect(function(character)
		onCharacter(player, character)
	end)
	player.Chatted:Connect(function(message)
		handleCommand(player, message)
	end)

	local data = Data.load(player)
	if not player.Parent then
		return
	end
	local ps = Plots.claim(player, data.items)
	if ps then
		notify(player, "Welcome to " .. Config.GAME_NAME .. "! Buy furniture from the conveyor to earn cash.", GOLD)
		if player.Character then
			Plots.teleportHome(player)
		end
	else
		notify(player, "Every room is taken on this server — try another server!", RED)
	end
	if data.noSave then
		notify(player, "⚠ Couldn't load your save. Progress this session won't be saved.", RED)
	end

	-- Characters that spawned before we connected CharacterAdded
	if existingCharacter and player.Character == existingCharacter then
		task.spawn(onCharacter, player, existingCharacter)
	end
end

local function onPlayerRemoving(player: Player)
	Plots.dropCarry(player, "left")
	-- Players who never got a room keep their previously saved items.
	local items = if Plots.hasPlot(player) then Plots.serialize(player) else nil
	Plots.release(player)
	Data.save(player, items)
	Data.remove(player)
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end

game:BindToClose(function()
	local pending = 0
	for _, player in Players:GetPlayers() do
		if not Plots.hasPlot(player) then
			continue -- already being saved by PlayerRemoving
		end
		pending += 1
		task.spawn(function()
			Data.save(player, Plots.serialize(player))
			pending -= 1
		end)
	end
	local deadline = os.clock() + 25
	while pending > 0 and os.clock() < deadline do
		task.wait(0.1)
	end
end)

-- Remotes -------------------------------------------------------------------------

homeRemote.OnServerEvent:Connect(function(player)
	if Plots.isCarrying(player) then
		notify(player, "You can't teleport while carrying loot!", RED)
		return
	end
	Plots.teleportHome(player)
end)

rebirthRemote.OnServerInvoke = function(player: Player)
	local data = Data.get(player)
	if not data then
		return false, "Still loading..."
	end
	local cost = Config.rebirthCost(data.rebirths)
	if data.cash < cost then
		return false, "You need " .. Config.money(cost) .. " to rebirth."
	end
	if Plots.isCarrying(player) then
		return false, "You can't rebirth while carrying loot!"
	end

	data.rebirths += 1
	data.cash = Config.START_CASH
	Plots.clearItems(player)
	Data.refresh(player)

	local mult = Config.multiplier(data.rebirths)
	notify(nil, "♻ " .. player.DisplayName .. " rebirthed! Now earning x" .. mult .. " income.", GOLD)
	return true, "Rebirthed! Income is now x" .. mult
end

-- Loops ---------------------------------------------------------------------------

task.spawn(function()
	while true do
		task.wait(1)
		Plots.tick(1)
	end
end)

task.spawn(function()
	while true do
		task.wait(120)
		for _, player in Players:GetPlayers() do
			if Plots.hasPlot(player) then
				task.spawn(Data.save, player, Plots.serialize(player))
			end
		end
	end
end)
]=])
make("ModuleScript", "Plots", server, [=[
--[[
	Player bases: claiming, placing furniture in slots, passive income,
	collecting, selling, locking, and stealing from other players.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Data = require(script.Parent.Data)
local ItemBuilder = require(script.Parent.ItemBuilder)
local World = require(script.Parent.World)

local Plots = {}

local RED = Color3.fromRGB(255, 90, 90)
local GREEN = Color3.fromRGB(110, 255, 130)
local GOLD = Color3.fromRGB(255, 210, 80)

local plotList = {}
local owners: { [Player]: any } = {} -- player -> base state
local carries: { [Player]: any } = {} -- thief -> carried item
local fullWarned: { [Player]: number } = {}
local notify: (Player?, string, Color3?) -> () = function() end

local function now(): number
	return workspace:GetServerTimeNow()
end

local function playerFromHit(hit: BasePart): Player?
	local model = hit:FindFirstAncestorOfClass("Model")
	if model then
		return Players:GetPlayerFromCharacter(model)
	end
	return nil
end

local function liveRoot(player: Player): BasePart?
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return nil
	end
	return char:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function setWalkSpeed(player: Player, speed: number)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.WalkSpeed = speed
	end
end

local function isLocked(ps): boolean
	return now() < ps.lockedUntil
end

-- Slots -----------------------------------------------------------------------

function Plots.freeSlot(player: Player): number?
	local ps = owners[player]
	if not ps then
		return nil
	end
	for i = 1, Config.SLOTS_PER_PLOT do
		if ps.slots[i] == nil then
			return i
		end
	end
	return nil
end

local function spawnSlotModel(ps, index: number)
	local slot = ps.slots[index]
	local pad = ps.plot.slots[index].pad
	local def = Config.Items[slot.itemId]

	local model = ItemBuilder.build(slot.itemId, slot.mut)
	model:PivotTo(pad.CFrame * CFrame.new(0, pad.Size.Y / 2, 0))
	model:SetAttribute("OwnerUserId", ps.player.UserId)
	model:SetAttribute("PlotId", ps.plot.model.Name)
	model:SetAttribute("SlotIndex", index)

	local attachment = (model.PrimaryPart :: BasePart):FindFirstChild("PromptAttachment")

	local steal = Instance.new("ProximityPrompt")
	steal.Name = "StealPrompt"
	steal.ActionText = "Steal"
	steal.ObjectText = Config.itemLabel(slot.itemId, slot.mut)
	steal.HoldDuration = Config.STEAL_HOLD
	steal.MaxActivationDistance = 10
	steal.RequiresLineOfSight = false
	steal:SetAttribute("PromptType", "Steal")
	steal.Parent = attachment
	steal.Triggered:Connect(function(thief)
		Plots.trySteal(thief, ps, index, model)
	end)

	local sell = Instance.new("ProximityPrompt")
	sell.Name = "SellPrompt"
	sell.ActionText = "Sell for " .. Config.money(Config.sellValue(slot.itemId, slot.mut))
	sell.ObjectText = def.name
	sell.HoldDuration = 0.75
	sell.MaxActivationDistance = 10
	sell.RequiresLineOfSight = false
	sell:SetAttribute("PromptType", "Sell")
	sell.Parent = attachment
	sell.Triggered:Connect(function(player)
		Plots.trySell(player, ps, index, model)
	end)

	model.Parent = ps.plot.itemsFolder
	slot.model = model
end

local function setSlot(ps, index: number, itemId: string, mut: string)
	ps.slots[index] = { itemId = itemId, mut = mut, stored = 0, stolen = false, model = nil }
	spawnSlotModel(ps, index)
end

local function clearSlot(ps, index: number)
	local slot = ps.slots[index]
	if slot and slot.model then
		slot.model:Destroy()
	end
	ps.slots[index] = nil
	ps.plot.slots[index].label.Text = ""
end

function Plots.addItem(player: Player, itemId: string, mut: string): boolean
	local ps = owners[player]
	local index = Plots.freeSlot(player)
	if not ps or not index then
		return false
	end
	setSlot(ps, index, itemId, mut)
	return true
end

-- Claim / release ---------------------------------------------------------------

function Plots.claim(player: Player, savedItems: { any })
	local plot = nil
	for _, p in plotList do
		if p.owner == nil then
			plot = p
			break
		end
	end
	if not plot then
		return nil
	end

	plot.owner = player
	plot.signLabel.Text = player.DisplayName .. "'s Room"
	local ps = { player = player, plot = plot, slots = {}, lockedUntil = 0 }
	owners[player] = ps
	player:SetAttribute("PlotId", plot.model.Name)

	for _, entry in savedItems do
		if type(entry) == "table" and Config.Items[entry.id] then
			local mut = if Config.Mutations[entry.mut] then entry.mut else "None"
			local index = tonumber(entry.slot)
			if not index or index < 1 or index > Config.SLOTS_PER_PLOT or ps.slots[index] then
				index = Plots.freeSlot(player)
			end
			if index then
				setSlot(ps, index, entry.id, mut)
			end
		end
	end

	return ps
end

function Plots.serialize(player: Player): { any }
	local ps = owners[player]
	local list = {}
	if not ps then
		return list
	end
	for i = 1, Config.SLOTS_PER_PLOT do
		local slot = ps.slots[i]
		if slot and not slot.stolen then
			table.insert(list, { id = slot.itemId, mut = slot.mut, slot = i })
		end
	end
	return list
end

-- Cancel any heists where this player is the victim (they left or rebirthed).
local function cancelHeistsAgainst(ps)
	for thief, carry in carries do
		if carry.victimPs == ps then
			carries[thief] = nil
			carry.model:Destroy()
			setWalkSpeed(thief, Config.NORMAL_WALKSPEED)
			thief:SetAttribute("Carrying", nil)
			notify(thief, "The owner is gone — the item vanished!", RED)
		end
	end
end

function Plots.clearItems(player: Player)
	local ps = owners[player]
	if not ps then
		return
	end
	cancelHeistsAgainst(ps)
	for i = 1, Config.SLOTS_PER_PLOT do
		clearSlot(ps, i)
	end
end

function Plots.release(player: Player)
	Plots.dropCarry(player, "left")
	local ps = owners[player]
	if not ps then
		return
	end
	Plots.clearItems(player)
	local plot = ps.plot
	plot.owner = nil
	plot.signLabel.Text = "Empty Room"
	plot.model:SetAttribute("Locked", false)
	plot.barrier.Transparency = 1
	plot.lockLabel.Text = "🔒 LOCK BASE"
	owners[player] = nil
	fullWarned[player] = nil
end

function Plots.hasPlot(player: Player): boolean
	return owners[player] ~= nil
end

function Plots.teleportHome(player: Player)
	local ps = owners[player]
	local char = player.Character
	if ps and char then
		char:PivotTo(World.homeCFrame(ps.plot))
	end
end

-- Selling -----------------------------------------------------------------------

function Plots.trySell(player: Player, ps, index: number, model: Model)
	if ps.player ~= player or owners[player] ~= ps then
		return
	end
	local slot = ps.slots[index]
	if not slot or slot.model ~= model or slot.stolen then
		return
	end
	local value = Config.sellValue(slot.itemId, slot.mut) + math.floor(slot.stored)
	local label = Config.itemLabel(slot.itemId, slot.mut)
	clearSlot(ps, index)
	Data.addCash(player, value)
	notify(player, "Sold " .. label .. " for " .. Config.money(value), GOLD)
end

-- Stealing ----------------------------------------------------------------------

function Plots.isCarrying(player: Player): boolean
	return carries[player] ~= nil
end

function Plots.trySteal(thief: Player, ps, index: number, model: Model)
	if thief == ps.player or owners[ps.player] ~= ps then
		return
	end
	local slot = ps.slots[index]
	if not slot or slot.model ~= model or slot.stolen then
		return
	end
	if isLocked(ps) then
		notify(thief, "This base is locked!", RED)
		return
	end
	if carries[thief] then
		notify(thief, "You're already carrying something!", RED)
		return
	end
	if not owners[thief] then
		return
	end
	if not Plots.freeSlot(thief) then
		notify(thief, "Your base is full — sell something first!", RED)
		return
	end
	local root = liveRoot(thief)
	if not root then
		return
	end

	-- Take it off the victim's display
	slot.stolen = true
	slot.model:Destroy()
	slot.model = nil

	-- Build a smaller copy and weld it above the thief's head
	local carried = ItemBuilder.build(slot.itemId, slot.mut, { noLabel = true })
	carried:ScaleTo(0.55)
	carried:PivotTo(root.CFrame * CFrame.new(0, 2.6, 0))
	local carriedRoot = carried.PrimaryPart :: BasePart
	for _, d in carried:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			d.Massless = true
			if d ~= carriedRoot then
				local weld = Instance.new("WeldConstraint")
				weld.Part0 = carriedRoot
				weld.Part1 = d
				weld.Parent = d
			end
		end
	end
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = carriedRoot
	weld.Parent = carriedRoot
	carried.Parent = workspace
	for _, d in carried:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = false
		end
	end

	local label = Config.itemLabel(slot.itemId, slot.mut)
	carries[thief] = {
		victim = ps.player,
		victimPs = ps,
		index = index,
		itemId = slot.itemId,
		mut = slot.mut,
		model = carried,
	}
	thief:SetAttribute("Carrying", label)
	setWalkSpeed(thief, Config.CARRY_WALKSPEED)

	notify(ps.player, "⚠ " .. thief.DisplayName .. " is stealing your " .. label .. "! Bonk them!", RED)
	notify(thief, "Got it! Run back to your base!", GREEN)
end

function Plots.dropCarry(thief: Player, reason: string?)
	local carry = carries[thief]
	if not carry then
		return
	end
	carries[thief] = nil
	carry.model:Destroy()
	thief:SetAttribute("Carrying", nil)
	setWalkSpeed(thief, Config.NORMAL_WALKSPEED)

	local ps = carry.victimPs
	local slot = ps.slots[carry.index]
	if owners[carry.victim] == ps and slot and slot.stolen then
		slot.stolen = false
		spawnSlotModel(ps, carry.index)
		local label = Config.itemLabel(carry.itemId, carry.mut)
		notify(carry.victim, "Your " .. label .. " was saved!", GREEN)
		if reason ~= "left" then
			notify(thief, "You dropped the " .. label .. "!", RED)
		end
	end
end

local function deliver(thief: Player, carry)
	local tps = owners[thief]
	local index = Plots.freeSlot(thief)
	if not tps or not index then
		local last = fullWarned[thief] or 0
		if os.clock() - last > 4 then
			fullWarned[thief] = os.clock()
			notify(thief, "Your base is full! Sell something to drop this off.", RED)
		end
		return
	end

	carries[thief] = nil
	carry.model:Destroy()
	thief:SetAttribute("Carrying", nil)
	setWalkSpeed(thief, Config.NORMAL_WALKSPEED)

	local vps = carry.victimPs
	local vslot = vps.slots[carry.index]
	if owners[carry.victim] == vps and vslot and vslot.stolen then
		clearSlot(vps, carry.index)
	end

	setSlot(tps, index, carry.itemId, carry.mut)
	local label = Config.itemLabel(carry.itemId, carry.mut)
	notify(nil, "🦹 " .. thief.DisplayName .. " stole a " .. label .. " from " .. carry.victim.DisplayName .. "!", GOLD)
end

-- Income, collecting, locking -----------------------------------------------------

function Plots.tick(dt: number)
	for player, ps in owners do
		local mult = Data.multiplier(player)
		local rate = 0
		for i = 1, Config.SLOTS_PER_PLOT do
			local slot = ps.slots[i]
			if slot and not slot.stolen then
				local income = Config.itemIncome(slot.itemId, slot.mut) * mult
				rate += income
				slot.stored += income * dt
				ps.plot.slots[i].label.Text = Config.money(slot.stored)
			end
		end
		player:SetAttribute("IncomeRate", rate)
	end
end

local function collect(ps, index: number)
	local slot = ps.slots[index]
	if not slot or slot.stored < 1 then
		return
	end
	local amount = math.floor(slot.stored)
	slot.stored -= amount
	Data.addCash(ps.player, amount)
	ps.plot.slots[index].label.Text = Config.money(slot.stored)
end

local function updateLocksAndHeists()
	local t = now()
	for _, ps in owners do
		local plot = ps.plot
		local locked = t < ps.lockedUntil
		if plot.model:GetAttribute("Locked") ~= locked then
			plot.model:SetAttribute("Locked", locked)
			plot.barrier.Transparency = if locked then 0.45 else 1
			if not locked then
				notify(ps.player, "Your base is unlocked!", RED)
			end
		end
		if locked then
			plot.lockLabel.Text = ("🔒 LOCKED %ds"):format(math.ceil(ps.lockedUntil - t))
			-- Push intruders out
			for _, other in Players:GetPlayers() do
				if other ~= ps.player then
					local root = liveRoot(other)
					if root and World.isInside(plot, root.Position) then
						(other.Character :: Model):PivotTo(World.outsideCFrame(plot))
					end
				end
			end
		else
			plot.lockLabel.Text = "🔒 LOCK BASE"
		end
	end

	for thief, carry in carries do
		local root = liveRoot(thief)
		local tps = owners[thief]
		if not root then
			Plots.dropCarry(thief, "died")
		elseif tps and World.isInside(tps.plot, root.Position) then
			deliver(thief, carry)
		end
	end
end

function Plots.init(plots, notifyFn)
	plotList = plots
	notify = notifyFn

	for _, plot in plotList do
		for index, slotParts in plot.slots do
			slotParts.collect.Touched:Connect(function(hit)
				local player = playerFromHit(hit)
				local ps = player and owners[player]
				if ps and ps.plot == plot then
					collect(ps, index)
				end
			end)
		end

		plot.lockPad.Touched:Connect(function(hit)
			local player = playerFromHit(hit)
			local ps = player and owners[player]
			if ps and ps.plot == plot and not isLocked(ps) then
				ps.lockedUntil = now() + Config.LOCK_DURATION
				notify(player, ("Base locked for %d seconds!"):format(Config.LOCK_DURATION), GREEN)
				updateLocksAndHeists()
			end
		end)
	end

	task.spawn(function()
		while true do
			task.wait(0.2)
			updateLocksAndHeists()
		end
	end)
end

return Plots
]=])
make("ModuleScript", "World", server, [=[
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

local function buildPlot(parent: Instance, id: number, cf: CFrame, color: Color3)
	local model = Instance.new("Model")
	model.Name = "Plot" .. id
	model:SetAttribute("Locked", false)

	local wallColor = color
	local trim = color:Lerp(Color3.new(1, 1, 1), 0.5)

	part(model, Vector3.new(PLOT_HALF_X * 2, 1, PLOT_HALF_Z * 2), cf * CFrame.new(0, -0.5, 0), Color3.fromRGB(225, 200, 170), Enum.Material.WoodPlanks)

	-- Walls (front wall has a 14-stud doorway facing the conveyor)
	part(model, Vector3.new(56, 10, 1), cf * CFrame.new(0, 5, 29.5), wallColor)
	part(model, Vector3.new(1, 10, 60), cf * CFrame.new(-27.5, 5, 0), wallColor)
	part(model, Vector3.new(1, 10, 60), cf * CFrame.new(27.5, 5, 0), wallColor)
	part(model, Vector3.new(21, 10, 1), cf * CFrame.new(-17.5, 5, -29.5), wallColor)
	part(model, Vector3.new(21, 10, 1), cf * CFrame.new(17.5, 5, -29.5), wallColor)
	-- Trim along the top of the walls
	part(model, Vector3.new(57, 0.6, 1.4), cf * CFrame.new(0, 10.3, 29.5), trim)
	part(model, Vector3.new(1.4, 0.6, 61), cf * CFrame.new(-27.5, 10.3, 0), trim)
	part(model, Vector3.new(1.4, 0.6, 61), cf * CFrame.new(27.5, 10.3, 0), trim)

	-- Sign above the door
	local sign = part(model, Vector3.new(16, 3.2, 1), cf * CFrame.new(0, 11.8, -29.5), Color3.fromRGB(40, 35, 55))
	local signLabel = surfaceText(sign, "Empty Room", Color3.new(1, 1, 1), Color3.fromRGB(40, 35, 55))

	-- Laser barrier shown while the base is locked
	local barrier = part(model, Vector3.new(14, 10, 0.4), cf * CFrame.new(0, 5, -29.5), Color3.fromRGB(255, 40, 70), Enum.Material.Neon, {
		CanCollide = false,
		CanTouch = false,
		CanQuery = false,
		Transparency = 1,
		Name = "Barrier",
	})

	-- Display slots with a collect button behind each one
	local slots = {}
	local xs = { -20, -10, 0, 10, 20 }
	local rows = { -6, 12 }
	for r, z in rows do
		for c, x in xs do
			local index = (r - 1) * #xs + c
			local pad = part(model, Vector3.new(8, 0.4, 8), cf * CFrame.new(x, 0.2, z), Color3.fromRGB(250, 245, 235), Enum.Material.Marble, {
				Name = "Slot" .. index,
			})
			local collect = part(model, Vector3.new(5, 0.4, 4), cf * CFrame.new(x, 0.2, z + 6.5), Color3.fromRGB(70, 230, 110), Enum.Material.Neon, {
				Name = "Collect" .. index,
				Transparency = 0.6,
			})
			local label = billboard(collect, UDim2.fromOffset(110, 34), Vector3.new(0, 2.2, 0), "", Color3.fromRGB(120, 255, 140))
			slots[index] = { pad = pad, collect = collect, label = label }
		end
	end

	-- Lock pad
	local lockPad = part(model, Vector3.new(6, 0.4, 6), cf * CFrame.new(20, 0.2, -21), Color3.fromRGB(255, 70, 90), Enum.Material.Neon, {
		Name = "LockPad",
		Transparency = 0.3,
	})
	local lockLabel = billboard(lockPad, UDim2.fromOffset(160, 40), Vector3.new(0, 3, 0), "🔒 LOCK BASE", Color3.new(1, 1, 1))

	local itemsFolder = Instance.new("Folder")
	itemsFolder.Name = "Items"
	itemsFolder.Parent = model

	model.Parent = parent

	return {
		id = id,
		model = model,
		cf = cf,
		slots = slots,
		lockPad = lockPad,
		lockLabel = lockLabel,
		barrier = barrier,
		signLabel = signLabel,
		itemsFolder = itemsFolder,
		owner = nil :: Player?,
	}
end

function World.isInside(plot, position: Vector3): boolean
	local lp = plot.cf:PointToObjectSpace(position)
	return math.abs(lp.X) <= PLOT_HALF_X and math.abs(lp.Z) <= PLOT_HALF_Z and lp.Y > -5 and lp.Y < 25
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
	part(map, Vector3.new(420, 1, 420), CFrame.new(0, -0.5, 0), Color3.fromRGB(110, 190, 90), Enum.Material.Grass)
	part(map, Vector3.new(50, 0.2, 360), CFrame.new(0, 0.1, 0), Color3.fromRGB(235, 225, 205), Enum.Material.Concrete)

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
	spawn.Color = Color3.fromRGB(255, 220, 120)
	spawn.Material = Enum.Material.Neon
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

	local lighting = game:GetService("Lighting")
	lighting.ClockTime = 14
	lighting.Brightness = 2.5
	lighting.Ambient = Color3.fromRGB(110, 110, 120)
	lighting.OutdoorAmbient = Color3.fromRGB(150, 150, 160)

	return plots
end

return World
]=])
make("LocalScript", "Main", client, [=[
--[[
	Furniture Heist — client HUD.
	Cash/income display, event banner, carry warning, toasts, rebirth panel,
	prompt filtering (Sell on your items, Steal on others'), rainbow animation.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local CollectionService = game:GetService("CollectionService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local FONT = Enum.Font.FredokaOne
local DARK = Color3.fromRGB(30, 26, 45)

-- UI helpers -------------------------------------------------------------------------

local function corner(parent: Instance, radius: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or 12)
	c.Parent = parent
end

local function stroke(parent: Instance, color: Color3?, thickness: number?)
	local s = Instance.new("UIStroke")
	s.Color = color or Color3.new(0, 0, 0)
	s.Thickness = thickness or 3
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
end

local function label(parent: Instance, props: { [string]: any }): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = FONT
	l.TextScaled = true
	l.TextColor3 = Color3.new(1, 1, 1)
	l.TextStrokeTransparency = 0
	for k, v in props do
		(l :: any)[k] = v
	end
	l.Parent = parent
	return l
end

local function button(parent: Instance, text: string, color: Color3, props: { [string]: any }): TextButton
	local b = Instance.new("TextButton")
	b.Font = FONT
	b.TextScaled = true
	b.Text = text
	b.TextColor3 = Color3.new(1, 1, 1)
	b.TextStrokeTransparency = 0
	b.BackgroundColor3 = color
	b.AutoButtonColor = true
	for k, v in props do
		(b :: any)[k] = v
	end
	corner(b)
	stroke(b)
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 6)
	pad.PaddingBottom = UDim.new(0, 6)
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 8)
	pad.Parent = b
	b.Parent = parent
	return b
end

local gui = Instance.new("ScreenGui")
gui.Name = "FurnitureHeistHUD"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = playerGui

-- Cash panel ---------------------------------------------------------------------------

local cashFrame = Instance.new("Frame")
cashFrame.AnchorPoint = Vector2.new(0.5, 0)
cashFrame.Position = UDim2.new(0.5, 0, 0, 8)
cashFrame.Size = UDim2.fromOffset(260, 74)
cashFrame.BackgroundColor3 = DARK
cashFrame.BackgroundTransparency = 0.15
cashFrame.Parent = gui
corner(cashFrame, 16)
stroke(cashFrame, Color3.fromRGB(255, 210, 80), 3)

local cashLabel = label(cashFrame, {
	Size = UDim2.new(1, -16, 0.62, 0),
	Position = UDim2.fromOffset(8, 4),
	TextColor3 = Color3.fromRGB(255, 225, 90),
	Text = "$0",
})
local rateLabel = label(cashFrame, {
	Size = UDim2.new(1, -16, 0.3, 0),
	Position = UDim2.new(0, 8, 0.64, 0),
	TextColor3 = Color3.fromRGB(120, 255, 140),
	Text = "+$0/s",
})

-- Event banner ---------------------------------------------------------------------------

local eventFrame = Instance.new("Frame")
eventFrame.AnchorPoint = Vector2.new(0.5, 0)
eventFrame.Position = UDim2.new(0.5, 0, 0, 90)
eventFrame.Size = UDim2.fromOffset(420, 58)
eventFrame.BackgroundColor3 = DARK
eventFrame.BackgroundTransparency = 0.1
eventFrame.Visible = false
eventFrame.Parent = gui
corner(eventFrame, 14)
local eventStroke = Instance.new("UIStroke")
eventStroke.Thickness = 3
eventStroke.Parent = eventFrame

local eventTitle = label(eventFrame, {
	Size = UDim2.new(1, -16, 0.55, 0),
	Position = UDim2.fromOffset(8, 3),
})
local eventDesc = label(eventFrame, {
	Size = UDim2.new(1, -16, 0.38, 0),
	Position = UDim2.new(0, 8, 0.58, 0),
	TextColor3 = Color3.fromRGB(230, 230, 230),
})

-- Carry warning ------------------------------------------------------------------------------

local carryFrame = Instance.new("Frame")
carryFrame.AnchorPoint = Vector2.new(0.5, 1)
carryFrame.Position = UDim2.new(0.5, 0, 1, -110)
carryFrame.Size = UDim2.fromOffset(460, 50)
carryFrame.BackgroundColor3 = Color3.fromRGB(200, 40, 70)
carryFrame.Visible = false
carryFrame.Parent = gui
corner(carryFrame, 14)
stroke(carryFrame)
local carryLabel = label(carryFrame, {
	Size = UDim2.new(1, -16, 1, -10),
	Position = UDim2.fromOffset(8, 5),
})

-- Side buttons --------------------------------------------------------------------------------

local side = Instance.new("Frame")
side.BackgroundTransparency = 1
side.AnchorPoint = Vector2.new(0, 0.5)
side.Position = UDim2.new(0, 10, 0.5, 0)
side.Size = UDim2.fromOffset(130, 130)
side.Parent = gui
local sideLayout = Instance.new("UIListLayout")
sideLayout.Padding = UDim.new(0, 10)
sideLayout.Parent = side

local homeButton = button(side, "🏠 Home", Color3.fromRGB(80, 160, 255), { Size = UDim2.fromOffset(130, 52) })
local rebirthButton = button(side, "♻ Rebirth", Color3.fromRGB(255, 150, 50), { Size = UDim2.fromOffset(130, 52) })

-- Toasts ---------------------------------------------------------------------------------------

local toastHolder = Instance.new("Frame")
toastHolder.BackgroundTransparency = 1
toastHolder.AnchorPoint = Vector2.new(0.5, 0)
toastHolder.Position = UDim2.new(0.5, 0, 0, 156)
toastHolder.Size = UDim2.fromOffset(520, 220)
toastHolder.Parent = gui
local toastLayout = Instance.new("UIListLayout")
toastLayout.Padding = UDim.new(0, 6)
toastLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
toastLayout.SortOrder = Enum.SortOrder.LayoutOrder
toastLayout.Parent = toastHolder

local toastCount = 0
local function toast(text: string, color: Color3?)
	toastCount += 1
	local frame = Instance.new("Frame")
	frame.Size = UDim2.new(1, 0, 0, 36)
	frame.BackgroundColor3 = DARK
	frame.BackgroundTransparency = 0.2
	frame.LayoutOrder = toastCount
	corner(frame, 10)
	local line = label(frame, {
		Size = UDim2.new(1, -16, 1, -8),
		Position = UDim2.fromOffset(8, 4),
		Text = text,
		TextColor3 = color or Color3.new(1, 1, 1),
	})
	frame.Parent = toastHolder

	local children = toastHolder:GetChildren()
	local frames = {}
	for _, c in children do
		if c:IsA("Frame") then
			table.insert(frames, c)
		end
	end
	if #frames > 5 then
		table.sort(frames, function(a, b)
			return a.LayoutOrder < b.LayoutOrder
		end)
		frames[1]:Destroy()
	end

	task.delay(3.5, function()
		if frame.Parent then
			local info = TweenInfo.new(0.4)
			TweenService:Create(frame, info, { BackgroundTransparency = 1 }):Play()
			TweenService:Create(line, info, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
			task.wait(0.45)
			frame:Destroy()
		end
	end)
end

Remotes:WaitForChild("Notify").OnClientEvent:Connect(toast)

-- Rebirth panel --------------------------------------------------------------------------------

local panel = Instance.new("Frame")
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.fromScale(0.5, 0.5)
panel.Size = UDim2.fromOffset(380, 250)
panel.BackgroundColor3 = DARK
panel.Visible = false
panel.Parent = gui
corner(panel, 18)
stroke(panel, Color3.fromRGB(255, 150, 50), 4)

label(panel, {
	Size = UDim2.new(1, -24, 0, 44),
	Position = UDim2.fromOffset(12, 10),
	Text = "♻ REBIRTH",
	TextColor3 = Color3.fromRGB(255, 180, 80),
})
local panelInfo = label(panel, {
	Size = UDim2.new(1, -32, 0, 100),
	Position = UDim2.fromOffset(16, 60),
	TextScaled = true,
	TextWrapped = true,
})
local confirmButton = button(panel, "Rebirth!", Color3.fromRGB(90, 200, 90), {
	Size = UDim2.fromOffset(160, 50),
	Position = UDim2.new(0, 20, 1, -70),
})
local closeButton = button(panel, "Close", Color3.fromRGB(200, 70, 80), {
	Size = UDim2.fromOffset(160, 50),
	Position = UDim2.new(1, -180, 1, -70),
})

local function refreshPanel()
	local rebirths = player:GetAttribute("Rebirths") or 0
	local cost = player:GetAttribute("RebirthCost") or Config.rebirthCost(rebirths)
	local nextMult = Config.multiplier(rebirths + 1)
	panelInfo.Text = ("Cost: %s\nIncome becomes x%s\nYour cash and furniture will reset!"):format(Config.money(cost), tostring(nextMult))
end

rebirthButton.Activated:Connect(function()
	refreshPanel()
	panel.Visible = not panel.Visible
end)
closeButton.Activated:Connect(function()
	panel.Visible = false
end)
local rebirthBusy = false
confirmButton.Activated:Connect(function()
	if rebirthBusy then
		return
	end
	rebirthBusy = true
	local ok, message = Remotes:WaitForChild("Rebirth"):InvokeServer()
	rebirthBusy = false
	toast(message or "", if ok then Color3.fromRGB(110, 255, 130) else Color3.fromRGB(255, 90, 90))
	if ok then
		panel.Visible = false
	end
end)

homeButton.Activated:Connect(function()
	Remotes:WaitForChild("GoHome"):FireServer()
end)

-- Stat updates ----------------------------------------------------------------------------------

local function refreshStats()
	cashLabel.Text = Config.money(player:GetAttribute("Cash") or 0)
	local mult = player:GetAttribute("Multiplier") or 1
	local rate = Config.money(player:GetAttribute("IncomeRate") or 0) .. "/s"
	rateLabel.Text = if mult > 1 then ("+%s  (x%s)"):format(rate, tostring(mult)) else "+" .. rate
	if panel.Visible then
		refreshPanel()
	end
end

local function refreshCarry()
	local carrying = player:GetAttribute("Carrying")
	carryFrame.Visible = carrying ~= nil
	if carrying then
		carryLabel.Text = "🏃 Carrying " .. carrying .. " — get back to your base!"
	end
end

for _, attr in { "Cash", "IncomeRate", "Multiplier", "Rebirths", "RebirthCost" } do
	player:GetAttributeChangedSignal(attr):Connect(refreshStats)
end
player:GetAttributeChangedSignal("Carrying"):Connect(refreshCarry)
refreshStats()
refreshCarry()

-- Prompt filtering -------------------------------------------------------------------------------
-- The server creates both a Sell and a Steal prompt on every placed item and
-- validates everything; here we only hide the one that doesn't apply to you.

local plotsFolder = workspace:WaitForChild("Plots")
local stealPrompts: { [ProximityPrompt]: boolean } = {}

local function refreshPrompt(prompt: ProximityPrompt)
	local kind = prompt:GetAttribute("PromptType")
	if kind ~= "Steal" and kind ~= "Sell" then
		return
	end
	local model = prompt:FindFirstAncestorOfClass("Model")
	if not model then
		return
	end
	local mine = model:GetAttribute("OwnerUserId") == player.UserId
	if kind == "Sell" then
		prompt.Enabled = mine
	else
		local plot = plotsFolder:FindFirstChild(model:GetAttribute("PlotId") or "")
		local locked = plot and plot:GetAttribute("Locked")
		prompt.Enabled = not mine and not locked and player:GetAttribute("Carrying") == nil
	end
end

local function refreshAllSteal()
	for prompt in stealPrompts do
		if prompt.Parent then
			refreshPrompt(prompt)
		else
			stealPrompts[prompt] = nil
		end
	end
end

local function watchPrompt(inst: Instance)
	if inst:IsA("ProximityPrompt") then
		if inst:GetAttribute("PromptType") == "Steal" then
			stealPrompts[inst] = true
			inst.AncestryChanged:Connect(function(_, parent)
				if parent == nil then
					stealPrompts[inst] = nil
				end
			end)
		end
		refreshPrompt(inst)
	end
end

plotsFolder.DescendantAdded:Connect(watchPrompt)
for _, d in plotsFolder:GetDescendants() do
	watchPrompt(d)
end

local function watchPlot(plot: Instance)
	plot:GetAttributeChangedSignal("Locked"):Connect(refreshAllSteal)
end
plotsFolder.ChildAdded:Connect(watchPlot)
for _, plot in plotsFolder:GetChildren() do
	watchPlot(plot)
end
player:GetAttributeChangedSignal("Carrying"):Connect(refreshAllSteal)

-- Event banner + rainbow animation ---------------------------------------------------------------

local rainbowParts: { [Model]: { BasePart } } = {}

local function addRainbow(model: Instance)
	if not model:IsA("Model") then
		return
	end
	local parts = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "Root" then
			table.insert(parts, d)
		end
	end
	rainbowParts[model] = parts
end

CollectionService:GetInstanceAddedSignal("RainbowItem"):Connect(addRainbow)
CollectionService:GetInstanceRemovedSignal("RainbowItem"):Connect(function(model)
	rainbowParts[model :: Model] = nil
end)
for _, model in CollectionService:GetTagged("RainbowItem") do
	addRainbow(model)
end

local bannerAccum = 0
RunService.RenderStepped:Connect(function(dt)
	local t = os.clock()
	for model, parts in rainbowParts do
		if not model.Parent then
			rainbowParts[model] = nil
		else
			for i, part in parts do
				part.Color = Color3.fromHSV((t * 0.35 + i * 0.08) % 1, 0.75, 1)
			end
		end
	end

	bannerAccum += dt
	if bannerAccum < 0.2 then
		return
	end
	bannerAccum = 0

	local eventName = workspace:GetAttribute("ActiveEvent")
	if eventName then
		local color = workspace:GetAttribute("EventColor") or Color3.new(1, 1, 1)
		local endsAt = workspace:GetAttribute("EventEndsAt") or 0
		local remaining = math.max(0, math.floor(endsAt - workspace:GetServerTimeNow()))
		eventFrame.Visible = true
		eventStroke.Color = color
		eventTitle.TextColor3 = color
		eventTitle.Text = ("🌟 %s — %d:%02d"):format(string.upper(eventName), remaining // 60, remaining % 60)
		eventDesc.Text = workspace:GetAttribute("EventDescription") or ""
	else
		eventFrame.Visible = false
	end
end)
]=])
print("Furniture Heist installed! Press Play to try it.")
