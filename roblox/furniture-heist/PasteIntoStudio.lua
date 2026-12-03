-- Furniture Heist installer / updater.
-- Replaces ONLY the game's scripts (Shared, Server and the client scripts).
-- Anything you built yourself in Workspace is kept.
-- Easiest: paste the one-line command from README.md into Studio's Command Bar.
local function folder(name, parent)
	local old = parent:FindFirstChild(name)
	if old then old:Destroy() end
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end
local function make(class, name, parent, source)
	local old = parent:FindFirstChild(name)
	if old and old:IsA("LuaSourceContainer") then old:Destroy() end
	local s = Instance.new(class)
	s.Name = name
	s.Source = source
	s.Parent = parent
end
pcall(function() workspace.StreamingEnabled = false end)
pcall(function() game:GetService("Lighting").Technology = Enum.Technology.Future end)
local shared = folder("Shared", game:GetService("ReplicatedStorage"))
local server = folder("Server", game:GetService("ServerScriptService"))
local client = game:GetService("StarterPlayer"):WaitForChild("StarterPlayerScripts")
-- Older versions kept the client scripts in a "Client" folder; remove it so nothing runs twice.
local oldClient = client:FindFirstChild("Client")
if oldClient then oldClient:Destroy() end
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
Config.SLOTS_PER_PLOT = 10 -- slots on each floor of a room
Config.START_SLOTS = 10 -- furniture spots you start with
Config.SLOTS_PER_REBIRTH = 1 -- extra spots each rebirth (new floors are added when one fills up)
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
Config.WALK_TO_ROOM_SPEED = 9 -- studs / second a bought item walks to its room (others can snipe it)

-- Rebirth (each rebirth also unlocks one more furniture spot)
Config.REBIRTH_BASE = 250000
Config.REBIRTH_GROWTH = 4
Config.REBIRTH_BONUS = 0.5 -- +50% income per rebirth
Config.MAX_REBIRTHS = 30 -- 10 + 30 = 40 spots = 4 full floors
Config.FLOOR_HEIGHT = 11.3 -- studs between floors

-- Upgrades (bought with cash, kept after rebirth)
Config.UpgradeOrder = { "Speed", "Income", "Lock", "Bat", "Carry" }
Config.Upgrades = {
	Speed = { name = "Walk Speed", icon = "👟", desc = "+1 walk speed", max = 10, base = 2500, growth = 2.2 },
	Income = { name = "Income Boost", icon = "💸", desc = "+10% income", max = 10, base = 10000, growth = 2.5 },
	Lock = { name = "Longer Lock", icon = "🔒", desc = "+5s base lock", max = 6, base = 5000, growth = 2.4 },
	Bat = { name = "Bonk Power", icon = "🏏", desc = "+2 bonk range", max = 5, base = 7500, growth = 2.6 },
	Carry = { name = "Sneaky Thief", icon = "🦹", desc = "+1.5 speed carrying loot", max = 5, base = 6000, growth = 2.5 },
}

function Config.upgradeCost(key: string, level: number): number
	local u = Config.Upgrades[key]
	return math.floor(u.base * u.growth ^ level)
end

-- Lucky crates: roll a random piece of furniture with these rarity weights
Config.CrateOrder = { "Basic", "Golden", "Cosmic" }
Config.Crates = {
	Basic = {
		name = "Basic Crate", price = 2500, color = Color3.fromRGB(170, 120, 70),
		weights = { Common = 55, Uncommon = 30, Rare = 12, Epic = 3 }, mutBoost = 1,
	},
	Golden = {
		name = "Golden Crate", price = 75000, color = Color3.fromRGB(255, 200, 60),
		weights = { Rare = 45, Epic = 35, Legendary = 17, Mythic = 3 }, mutBoost = 1.5,
	},
	Cosmic = {
		name = "Cosmic Crate", price = 2500000, color = Color3.fromRGB(160, 90, 255),
		weights = { Legendary = 55, Mythic = 38, Secret = 7 }, mutBoost = 2,
	},
}

-- Robux Game Passes. Create them on create.roblox.com (your game > Monetization
-- > Passes), then paste each pass ID here. 0 = not set up yet ("Coming soon").
Config.GamePassOrder = { "DoubleCash", "VIP", "FastWalk", "LuckyCrates" }
Config.GamePasses = {
	DoubleCash = { id = 0, name = "2x Cash", icon = "💰", desc = "Earn double money forever" },
	VIP = { id = 0, name = "VIP", icon = "👑", desc = "VIP tag, +25% income and gold name" },
	FastWalk = { id = 0, name = "Fast Walk", icon = "⚡", desc = "+6 walk speed" },
	LuckyCrates = { id = 0, name = "Lucky Crates", icon = "🍀", desc = "Much better crate luck" },
}

-- Index rewards: cash for each new discovery, plus a bonus for collecting
-- every piece of furniture at least once.
Config.INDEX_REWARD_RATE = 0.2 -- 20% of the item's price for a new discovery
Config.INDEX_COMPLETE_BONUS = 0.25 -- +25% income when every item is found

-- Music: add Roblox audio IDs (numbers) from the Toolbox > Audio tab.
-- Example: Config.MUSIC = { 1234567890, 9876543210 }
Config.MUSIC = {}

-- Weather / admin-style global events
Config.EVENT_MIN_GAP = 7200 -- 2 hours between events (admins can start one any time with /event)
Config.EVENT_MAX_GAP = 7200
Config.EVENT_ITEM_CHANCE = 0.12 -- chance each conveyor drop is the event's special item

Config.RarityOrder = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Secret" }
Config.Rarities = {
	Common = { weight = 50, color = Color3.fromRGB(205, 205, 205) },
	Uncommon = { weight = 25, color = Color3.fromRGB(90, 220, 110) },
	Rare = { weight = 13, color = Color3.fromRGB(70, 160, 255) },
	Epic = { weight = 7, color = Color3.fromRGB(190, 90, 255) },
	Legendary = { weight = 3.5, color = Color3.fromRGB(255, 190, 40) },
	Mythic = { weight = 1.2, color = Color3.fromRGB(255, 70, 90) },
	Secret = { weight = 0.3, color = Color3.fromRGB(30, 30, 30) },
	-- Not in RarityOrder, so it never drops: only admins can spawn it.
	Admin = { weight = 0, color = Color3.fromRGB(0, 255, 90) },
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
		item = "SunsetSofa",
		decor = "gold",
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
		item = "DiscoDanceFloor",
		decor = "disco",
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
		item = "MeteorRockLamp",
		decor = "crystal",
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
		item = "LuckyCloverChair",
		decor = "clover",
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
		name = "Money Rain",
		item = "MoneyVault",
		decor = "money",
		description = "Cash is falling from the sky! Grab it!",
		duration = 60,
		color = Color3.fromRGB(110, 255, 130),
		mods = {},
		lighting = {
			Ambient = Color3.fromRGB(90, 140, 90),
		},
		effect = "moneyrain",
	},
	{
		name = "Double Income",
		item = "TwinATM",
		decor = "2x",
		description = "All furniture earns 2x cash!",
		duration = 90,
		color = Color3.fromRGB(255, 230, 90),
		mods = { incomeMult = 2 },
		lighting = {
			Brightness = 4,
		},
	},
	{
		name = "Speed Frenzy",
		item = "RocketChair",
		decor = "speed",
		description = "Everyone runs super fast!",
		duration = 60,
		color = Color3.fromRGB(90, 220, 255),
		mods = { speedBonus = 12 },
		lighting = {
			Ambient = Color3.fromRGB(80, 130, 160),
		},
	},
	{
		name = "Secret Storm",
		item = "StormCloudBed",
		decor = "storm",
		description = "Mythic and Secret drops are 5x more likely!",
		duration = 60,
		color = Color3.fromRGB(40, 40, 40),
		mods = { secretLuck = 5 },
		lighting = {
			ClockTime = 22,
			Ambient = Color3.fromRGB(40, 40, 60),
			OutdoorAmbient = Color3.fromRGB(60, 60, 80),
		},
		effect = "meteors",
	},
	{
		name = "Clearance Sale",
		item = "BargainBin",
		decor = "sale",
		description = "Everything on the conveyor is 40% off!",
		duration = 60,
		color = Color3.fromRGB(255, 90, 90),
		mods = { priceMult = 0.6, spawnMult = 0.7 },
		lighting = {},
	},
	{
		name = "Rainbow Party",
		item = "RainbowSlide",
		decor = "rainbow",
		description = "Rainbow mutations are 6x more likely!",
		duration = 90,
		color = Color3.fromRGB(255, 120, 220),
		mods = { mutBoost = { Rainbow = 6 } },
		lighting = {
			Ambient = Color3.fromRGB(150, 100, 160),
		},
		effect = "disco",
	},
	{
		name = "Diamond Dust",
		item = "IceThrone",
		decor = "ice",
		description = "Diamond mutations are 6x more likely!",
		duration = 90,
		color = Color3.fromRGB(150, 230, 255),
		mods = { mutBoost = { Diamond = 6 } },
		lighting = {
			ClockTime = 9,
			Ambient = Color3.fromRGB(120, 160, 200),
			OutdoorAmbient = Color3.fromRGB(170, 210, 240),
		},
		effect = "snow",
	},
	{
		name = "Fast Belt",
		item = "ConveyorCouch",
		decor = "speed",
		description = "The conveyor drops furniture 3x faster!",
		duration = 60,
		color = Color3.fromRGB(255, 170, 40),
		mods = { spawnMult = 0.33 },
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
	-- Event and admin items never drop normally (or from crates)
	if not Items.defs[id].event and not Items.defs[id].adminOnly then
		table.insert(Config.ItemsByRarity[Items.defs[id].rarity], id)
	end
end

-- Furniture spots you have after this many rebirths
function Config.slotCount(rebirths: number): number
	return Config.START_SLOTS + Config.SLOTS_PER_REBIRTH * math.max(0, rebirths)
end

-- How many floors above the ground floor those spots need
function Config.extraFloors(rebirths: number): number
	return math.max(0, math.ceil(Config.slotCount(rebirths) / Config.SLOTS_PER_PLOT) - 1)
end

function Config.rarityIndex(rarity: string): number
	if rarity == "Admin" then
		return #Config.RarityOrder + 1
	end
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

local SUFFIXES = { "", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc" }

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
]=])
make("ModuleScript", "Admin", server, [=[
-- Admin chat commands. Only admins can use them:
--   - the game's owner (or the owner of the group that owns it)
--   - anyone listed in ADMINS below
--   - everyone while testing in Roblox Studio
--
-- Commands (type /cmds in chat to see them in-game):
--   /give 1m                      give yourself $1,000,000
--   /give 500k Bob                give Bob $500,000
--   /give item InfinityCouch      give yourself an item
--   /give item HotTub Rainbow Bob give Bob a Rainbow Hot Tub
--   /give rebirth 2               give yourself 2 rebirths
--   /event Meteor Shower          start an event (/event for a random one)
--   /drop InfinityCouch Cosmic    put an item on the conveyor
--   /give pass VIP [name]         give a Game Pass perk for this session
--   /fly [name]                   turn flying on/off
--   /speed 50 [name]              set walk speed (/speed off to reset)
--   /tp Bob  /bring Bob           teleport to Bob / bring Bob to you
--   /announce Hello everyone!     big message on everyone's screen
--   /take Bob all                 remove all of Bob's furniture
--   /take Bob HotTub [Mutation]   remove Bob's Hot Tubs
--   /kick Bob [reason]            kick a player
--   /reset Bob                    wipe Bob's progress (careful!)
--   /cmds                         show this list
--
-- To add it to a game: put this ModuleScript (named Admin) in the same folder
-- as the Main script, and add these two lines at the bottom of Main:
-- 	local Admin = require(script.Parent.Admin)
-- 	Admin.init(notify)

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Data = require(script.Parent.Data)
local Plots = require(script.Parent.Plots)
local Events = require(script.Parent.Events)
local Conveyor = require(script.Parent.Conveyor)

local Admin = {}

-- Extra admins: Roblox usernames in quotes, or user ID numbers.
-- Example: local ADMINS = { "MyUsername", "MyFriend", 12345678 }
local ADMINS = {}

local RED = Color3.fromRGB(255, 90, 90)
local GREEN = Color3.fromRGB(110, 255, 130)
local BLUE = Color3.fromRGB(120, 200, 255)

local notify: (Player?, string, Color3?) -> () = function() end

local HELP = {
	"/give 1m  — give yourself cash (1k, 5m, 2b...)",
	"/give 500k Name  — give a player cash",
	"/give item ItemName [Mutation] [Name]  — give furniture",
	"/give rebirth 1 [Name]  — give rebirths",
	"/event [Event Name]  — start an event",
	"/drop ItemName [Mutation]  — drop on the conveyor",
	"/give pass VIP [Name]  — give a pass perk (this session)",
	"/fly [Name]  — fly on/off (WASD/joystick + camera)",
	"/speed 50 [Name]  — walk speed (/speed off)",
	"/tp Name  /bring Name  — teleport",
	"/announce text  — big message for everyone",
	"/take Name all  /take Name ItemName  — remove someone's furniture",
	"/kick Name [reason]  /reset Name  — kick / wipe progress",
}

local announceRemote: RemoteEvent? = nil

local groupRankCache: { [Player]: number } = {}

local function isAdmin(player: Player): boolean
	if RunService:IsStudio() then
		return true
	end
	for _, entry in ADMINS do
		if entry == player.UserId or (type(entry) == "string" and string.lower(entry) == string.lower(player.Name)) then
			return true
		end
	end
	if game.CreatorType == Enum.CreatorType.User then
		return player.UserId == game.CreatorId
	end
	-- Group-owned game: the group owner (rank 255) is an admin
	local rank = groupRankCache[player]
	if rank == nil then
		local ok, result = pcall(function()
			return player:GetRankInGroup(game.CreatorId)
		end)
		rank = if ok then result else 0
		groupRankCache[player] = rank
	end
	return rank >= 255
end

-- "1500", "1.5k", "2m", "3b", "1e6"
local function parseAmount(text: string?): number?
	if not text then
		return nil
	end
	local number, suffix = string.match(string.lower(text), "^([%d%.e%+]+)(%a*)$")
	local value = tonumber(number)
	if not value then
		return nil
	end
	local mult = ({ [""] = 1, k = 1e3, m = 1e6, b = 1e9, t = 1e12, qa = 1e15 })[suffix]
	if not mult then
		return nil
	end
	return value * mult
end

local function findPlayer(caller: Player, text: string?): Player?
	if not text or text == "" or string.lower(text) == "me" then
		return caller
	end
	local needle = string.lower(text)
	for _, p in Players:GetPlayers() do
		if string.lower(p.Name) == needle or string.lower(p.DisplayName) == needle then
			return p
		end
	end
	for _, p in Players:GetPlayers() do
		if string.sub(string.lower(p.Name), 1, #needle) == needle or string.sub(string.lower(p.DisplayName), 1, #needle) == needle then
			return p
		end
	end
	return nil
end

-- Accepts the item key ("InfinityCouch") or its name with/without spaces ("infinity couch").
local function findItem(text: string?): string?
	if not text then
		return nil
	end
	local needle = string.lower((string.gsub(text, "[%s'_%-]", "")))
	for _, id in Config.ItemOrder do
		local name = string.lower((string.gsub(Config.Items[id].name, "[%s'_%-]", "")))
		if string.lower(id) == needle or name == needle then
			return id
		end
	end
	for _, id in Config.ItemOrder do
		if string.find(string.lower(id), needle, 1, true) then
			return id
		end
	end
	return nil
end

-- Exact name match only (no guessing from part of a word).
local function exactItem(text: string): string?
	local needle = string.lower((string.gsub(text, "[%s'_%-]", "")))
	for _, id in Config.ItemOrder do
		local name = string.lower((string.gsub(Config.Items[id].name, "[%s'_%-]", "")))
		if string.lower(id) == needle or name == needle then
			return id
		end
	end
	return nil
end

-- Reads an item name that may have spaces ("disco dance floor") starting at
-- args[start]. Returns the item and the index of the next unused word.
local function itemFromArgs(args: { string }, start: number): (string?, number)
	for j = #args, start, -1 do
		local id = exactItem(table.concat(args, " ", start, j))
		if id then
			return id, j + 1
		end
	end
	return findItem(args[start]), start + 1
end

local function findMutation(text: string?): string?
	if not text then
		return nil
	end
	for name in Config.Mutations do
		if string.lower(name) == string.lower(text) then
			return name
		end
	end
	return nil
end

local function words(text: string): { string }
	local list = {}
	for w in string.gmatch(text, "%S+") do
		table.insert(list, w)
	end
	return list
end

local function run(caller: Player, message: string)
	local args = words(string.sub(message, 2))
	local command = string.lower(table.remove(args, 1) or "")
	if command == "" then
		return
	end
	if not isAdmin(caller) then
		notify(caller, "Only the game owner can use admin commands.", RED)
		return
	end

	if command == "cmds" or command == "help" then
		for _, line in HELP do
			notify(caller, line, BLUE)
		end

	elseif command == "give" then
		local kind = string.lower(args[1] or "")
		if kind == "item" then
			local itemId, nxt = itemFromArgs(args, 2)
			if not itemId then
				notify(caller, "Unknown item. Try e.g. /give item InfinityCouch", RED)
				return
			end
			local mut = findMutation(args[nxt])
			local target = findPlayer(caller, if mut then args[nxt + 1] else args[nxt])
			if not target then
				notify(caller, "Couldn't find that player.", RED)
				return
			end
			if Plots.addItem(target, itemId, mut or "None") then
				notify(caller, "Gave " .. Config.itemLabel(itemId, mut) .. " to " .. target.DisplayName, GREEN)
			else
				notify(caller, target.DisplayName .. "'s room is full!", RED)
			end
		elseif kind == "rebirth" or kind == "rebirths" then
			local count = math.floor(tonumber(args[2]) or 1)
			local target = findPlayer(caller, if tonumber(args[2]) then args[3] else args[2])
			local data = target and Data.get(target)
			if not target or not data then
				notify(caller, "Couldn't find that player.", RED)
				return
			end
			data.rebirths = math.clamp(data.rebirths + count, 0, Config.MAX_REBIRTHS)
			Data.refreshFull(target)
			Plots.setFloors(target, Data.floors(target))
			notify(caller, ("%s now has %d rebirth(s)"):format(target.DisplayName, data.rebirths), GREEN)
		elseif kind == "pass" then
			local key = nil
			for k in Config.GamePasses do
				if string.lower(k) == string.lower(args[2] or "") then
					key = k
				end
			end
			local target = findPlayer(caller, args[3])
			local data = target and Data.get(target)
			if not key or not target or not data then
				notify(caller, "Try: /give pass VIP  (passes: DoubleCash, VIP, FastWalk, LuckyCrates)", RED)
				return
			end
			data.passes[key] = true
			Data.refreshFull(target)
			notify(caller, "Gave the " .. Config.GamePasses[key].name .. " perk to " .. target.DisplayName, GREEN)
		else
			-- /give <amount> [player]  or  /give cash <amount> [player]
			local amountText, nameText = args[1], args[2]
			if kind == "cash" or kind == "money" then
				amountText, nameText = args[2], args[3]
			end
			local amount = parseAmount(amountText)
			if not amount then
				notify(caller, "Try: /give 1m  or  /give 500k PlayerName", RED)
				return
			end
			local target = findPlayer(caller, nameText)
			if not target then
				notify(caller, "Couldn't find that player.", RED)
				return
			end
			Data.addCash(target, amount)
			notify(caller, "Gave " .. Config.money(amount) .. " to " .. target.DisplayName, GREEN)
		end

	elseif command == "event" then
		Events.trigger(if #args > 0 then table.concat(args, " ") else nil)

	elseif command == "drop" then
		local itemId, nxt = itemFromArgs(args, 1)
		Conveyor.spawn(itemId, findMutation(args[nxt]))
		if args[1] and not itemId then
			notify(caller, "Unknown item, dropped a random one instead.", RED)
		end

	elseif command == "fly" then
		local target = findPlayer(caller, args[1])
		if not target then
			notify(caller, "Couldn't find that player.", RED)
			return
		end
		local on = not target:GetAttribute("AdminFly")
		target:SetAttribute("AdminFly", on)
		notify(target, if on then "🕊 Fly ON! Move with WASD / joystick, aim with the camera. Jump = up." else "Fly OFF.", BLUE)

	elseif command == "speed" then
		local value = tonumber(args[1])
		local target = findPlayer(caller, args[2])
		if not target then
			notify(caller, "Couldn't find that player.", RED)
			return
		end
		if value and value > 0 then
			target:SetAttribute("AdminSpeed", math.clamp(value, 1, 300))
			notify(caller, target.DisplayName .. "'s speed is now " .. math.clamp(value, 1, 300), GREEN)
		else
			target:SetAttribute("AdminSpeed", nil)
			notify(caller, target.DisplayName .. "'s speed is back to normal.", GREEN)
		end
		Plots.applySpeed(target)

	elseif command == "tp" or command == "bring" then
		local other = findPlayer(caller, args[1])
		if not other or other == caller then
			notify(caller, "Couldn't find that player.", RED)
			return
		end
		local from = if command == "tp" then caller else other
		local to = if command == "tp" then other else caller
		if from.Character and to.Character then
			from.Character:PivotTo(to.Character:GetPivot() * CFrame.new(0, 0, 4))
		end

	elseif command == "announce" then
		local text = table.concat(args, " ")
		if text == "" then
			notify(caller, "Try: /announce Hello everyone!", RED)
			return
		end
		if announceRemote then
			announceRemote:FireAllClients(text, caller.DisplayName)
		end

	elseif command == "take" then
		-- /take Name all   or   /take Name ItemName [Mutation]
		local target = if args[1] then findPlayer(caller, args[1]) else nil
		local what = string.lower(args[2] or "")
		if not target or what == "" then
			notify(caller, "Try: /take Name all  or  /take Name HotTub", RED)
			return
		end
		local itemId, mut = nil, nil
		if what ~= "all" then
			local nxt
			itemId, nxt = itemFromArgs(args, 2)
			mut = findMutation(args[nxt])
			if not itemId then
				notify(caller, "Unknown item. Try e.g. /take Name HotTub  or  /take Name all", RED)
				return
			end
		end
		local n = Plots.takeItems(target, itemId, mut)
		notify(caller, ("Took %d furniture from %s"):format(n, target.DisplayName), GREEN)
		if n > 0 then
			notify(target, "An admin removed " .. n .. " furniture from your room.", RED)
		end

	elseif command == "kick" then
		local target = findPlayer(caller, args[1])
		if not target or not args[1] then
			notify(caller, "Couldn't find that player.", RED)
			return
		end
		local reason = if #args > 1 then table.concat(args, " ", 2) else "Kicked by an admin."
		target:Kick(reason)
		notify(caller, "Kicked " .. target.DisplayName, GREEN)

	elseif command == "reset" then
		local target = findPlayer(caller, args[1])
		local data = target and Data.get(target)
		if not target or not data or not args[1] then
			notify(caller, "Type the name: /reset PlayerName  (wipes ALL their progress)", RED)
			return
		end
		data.cash = Config.START_CASH
		data.rebirths = 0
		data.upgrades = {}
		data.index = {}
		Plots.clearItems(target)
		Plots.resetFloors(target)
		Data.refreshFull(target)
		Plots.teleportHome(target)
		notify(caller, "Reset " .. target.DisplayName .. "'s progress.", GREEN)
		notify(target, "Your progress was reset by an admin.", RED)

	else
		notify(caller, "Unknown command. Type /cmds for the list.", RED)
	end
end

function Admin.init(notifyFn)
	notify = notifyFn
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if remotes then
		local announce = remotes:FindFirstChild("Announce") or Instance.new("RemoteEvent")
		announce.Name = "Announce"
		announce.Parent = remotes
		announceRemote = announce :: RemoteEvent
	end
	local newChat = TextChatService.ChatVersion == Enum.ChatVersion.TextChatService

	-- New chat: "/" commands only work when they live in the TextChatCommands folder.
	if newChat then
		local holder = TextChatService:FindFirstChild("TextChatCommands")
		if not holder then
			holder = Instance.new("Folder")
			holder.Name = "TextChatCommands"
			holder.Parent = TextChatService
		end
		for _, name in { "give", "event", "drop", "cmds", "fly", "speed", "tp", "bring", "announce", "kick", "reset", "take" } do
			local command = Instance.new("TextChatCommand")
			command.Name = "Admin_" .. name
			command.PrimaryAlias = "/" .. name
			command.Parent = holder
			command.Triggered:Connect(function(source: TextSource, text: string)
				local player = Players:GetPlayerByUserId(source.UserId)
				if player then
					run(player, text)
				end
			end)
		end
	end

	-- Backup: ";give 1m" (and "/give 1m" in the old chat) work as normal chat messages.
	local function hook(player: Player)
		player.Chatted:Connect(function(message)
			local first = string.sub(message, 1, 1)
			if first == ";" or (first == "/" and not newChat) then
				run(player, message)
			end
		end)
	end
	Players.PlayerAdded:Connect(hook)
	for _, player in Players:GetPlayers() do
		hook(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		groupRankCache[player] = nil
	end)
	print("[Admin] Commands ready: type /cmds or ;cmds in chat")
end

return Admin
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
local Data = require(script.Parent.Data)

local Combat = {}

local notify: (Player?, string, Color3?) -> () = function() end
local fx: (Player, string, any, any) -> () = function() end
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
				if offset.Magnitude <= Data.bonkRange(player) and offset.Magnitude > 0
					and root.CFrame.LookVector:Dot(offset.Unit) > 0.2 then
					knockback(oroot, offset)
					fx(player, "bonk", oroot.Position, nil)
					fx(other, "bonk", oroot.Position, nil)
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

function Combat.init(notifyFn, fxFn)
	notify = notifyFn
	fx = fxFn
	Players.PlayerRemoving:Connect(function(player)
		lastSwing[player] = nil
	end)
end

return Combat
]=])
make("ModuleScript", "Conveyor", server, [=[
--[[
	The drop conveyor: rolls random furniture (rarity + mutation) and slides it
	down the belt. When someone buys a piece it hops off the belt and walks
	slowly to the buyer's room. Until it arrives, anyone else can buy it out
	from under them ("snipe" it); the previous buyer gets their money back.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local ItemBuilder = require(script.Parent.ItemBuilder)
local World = require(script.Parent.World)
local Events = require(script.Parent.Events)
local Data = require(script.Parent.Data)
local Plots = require(script.Parent.Plots)

local Conveyor = {}

local RED = Color3.fromRGB(255, 90, 90)
local GREEN = Color3.fromRGB(110, 255, 130)
local GOLD = Color3.fromRGB(255, 210, 80)

local folder: Folder
local items = {} -- every piece on the belt or walking to a room
local notify: (Player?, string, Color3?) -> () = function() end
local fx: (Player, string, any, any) -> () = function() end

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
		if i >= 6 then
			w *= mods.secretLuck or 1
		end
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

-- How many walking items are already headed to this player's room.
local function incomingCount(player: Player): number
	local n = 0
	for _, e in items do
		if e.buyer == player and not e.done then
			n += 1
		end
	end
	return n
end

local function setPriceLine(entry, text: string, color: Color3)
	local root = entry.model.PrimaryPart
	local bb = root and root:FindFirstChild("Label")
	local line = bb and bb:FindFirstChild("PriceLine")
	if line and line:IsA("TextLabel") then
		line.Text = text
		line.TextColor3 = color
	end
end

-- Route: step off the belt, walk along the walkway, through the door, into the room.
local function buildRoute(entry, plot)
	local pos = entry.position
	local side = if plot.cf.Position.X >= 0 then 1 else -1
	local door = (plot.cf * CFrame.new(0, 0, -34)).Position
	local inside = (plot.cf * CFrame.new(0, 0, -20)).Position
	local y = World.BELT_Y
	return {
		Vector3.new(side * 16, y, pos.Z),
		Vector3.new(side * 16, y, door.Z),
		Vector3.new(door.X, y, door.Z),
		Vector3.new(inside.X, y, inside.Z),
	}
end

local function finish(entry)
	entry.done = true
	if entry.model then
		entry.model:Destroy()
	end
end

local function tryBuy(player: Player, entry)
	if entry.done then
		return
	end
	if entry.buyer == player then
		notify(player, "That's already yours — it's walking to your room!", GOLD)
		return
	end
	local data = Data.get(player)
	if not data or not Plots.getPlot(player) then
		return
	end
	if data.cash < entry.price then
		notify(player, "Not enough cash! You need " .. Config.money(entry.price), RED)
		return
	end
	if Plots.freeSlotCount(player) - incomingCount(player) <= 0 then
		notify(player, "Your room is full! Sell something first.", RED)
		return
	end

	local label = Config.itemLabel(entry.itemId, entry.mut)
	local previous = entry.buyer
	Data.addCash(player, -entry.price)
	if previous and previous.Parent then
		Data.addCash(previous, entry.price)
		notify(previous, "😱 " .. player.DisplayName .. " sniped your " .. label .. "! You got your " .. Config.money(entry.price) .. " back.", RED)
		notify(player, "You sniped " .. previous.DisplayName .. "'s " .. label .. "! Walking to your room...", GREEN)
	else
		notify(player, "Bought " .. label .. "! It's walking to your room...", GREEN)
	end
	fx(player, "buy", entry.position, Config.Items[entry.itemId].rarity)

	entry.buyer = player
	entry.route = buildRoute(entry, Plots.getPlot(player))
	entry.waypoint = 1
	entry.model:SetAttribute("BuyerId", player.UserId)
	setPriceLine(entry, "→ " .. player.DisplayName .. " (snipe " .. Config.money(entry.price) .. ")", Color3.fromRGB(255, 150, 90))

	local prompt = entry.prompt
	if prompt then
		prompt.ActionText = "Snipe " .. Config.money(entry.price)
	end
end

local function arrive(entry)
	local buyer = entry.buyer
	finish(entry)
	if not buyer or not buyer.Parent then
		return
	end
	if Plots.addItem(buyer, entry.itemId, entry.mut) then
		notify(buyer, Config.itemLabel(entry.itemId, entry.mut) .. " arrived in your room!", GREEN)
	else
		Data.addCash(buyer, entry.price)
		notify(buyer, "Your room was full, so you got " .. Config.money(entry.price) .. " back.", RED)
	end
end

function Conveyor.spawn(itemId: string?, mutation: string?)
	local mods = Events.mods()
	local id, mut
	if itemId and Config.Items[itemId] then
		id, mut = itemId, mutation or "None"
	else
		id, mut = Conveyor.roll(mods)
		-- During an event, sometimes drop its special item instead
		if mods.eventItem and Config.Items[mods.eventItem] and math.random() < Config.EVENT_ITEM_CHANCE then
			id = mods.eventItem
		end
	end
	if not Config.Mutations[mut] then
		mut = "None"
	end

	local def = Config.Items[id]
	local price = math.max(1, math.floor(Config.itemPrice(id, mut) * (mods.priceMult or 1)))
	local model = ItemBuilder.build(id, mut, { price = price })
	local start = Vector3.new(0, World.BELT_Y, World.BELT_START_Z)
	model:PivotTo(beltCFrame(start.Z))
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false -- moving furniture shouldn't shove players around
		end
	end

	local entry = {
		model = model,
		position = start,
		itemId = id,
		mut = mut,
		price = price,
		buyer = nil :: Player?,
		route = nil,
		waypoint = 1,
		done = false,
		prompt = nil :: ProximityPrompt?,
	}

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
		tryBuy(player, entry)
	end)
	entry.prompt = prompt

	model.Parent = folder
	table.insert(items, entry)

	local rarityIndex = Config.rarityIndex(def.rarity)
	if def.adminOnly then
		notify(nil, "🖥 AN ADMIN SPAWNED THE " .. string.upper(Config.itemLabel(id, mut)) .. "! GRAB IT!", Config.Rarities.Admin.color)
	elseif def.event then
		notify(nil, "⭐ EVENT ITEM: " .. Config.itemLabel(id, mut) .. " is on the conveyor!", Config.Rarities[def.rarity].color)
	elseif rarityIndex >= 6 or mut == "Rainbow" or mut == "Cosmic" then
		notify(nil, "‼ A " .. string.upper(def.rarity) .. " " .. Config.itemLabel(id, mut) .. " is on the conveyor!", Config.Rarities[def.rarity].color)
	end
end

local function step(dt: number)
	local t = os.clock()
	for i = #items, 1, -1 do
		local e = items[i]
		if e.done or not e.model.Parent then
			e.done = true
			table.remove(items, i)
		elseif e.buyer == nil then
			-- Still on the belt
			local z = e.position.Z + Config.BELT_SPEED * dt
			if z > World.BELT_END_Z then
				finish(e)
				table.remove(items, i)
			else
				e.position = Vector3.new(0, World.BELT_Y, z)
				e.model:PivotTo(beltCFrame(z))
			end
		elseif not e.buyer.Parent or not Plots.getPlot(e.buyer) then
			-- Buyer left the game
			finish(e)
			table.remove(items, i)
		else
			-- Walking to the buyer's room
			local target = e.route[e.waypoint]
			local offset = target - e.position
			local move = Config.WALK_TO_ROOM_SPEED * dt
			local dir = if offset.Magnitude > 0.001 then offset.Unit else Vector3.new(0, 0, 1)
			if offset.Magnitude <= move then
				e.position = target
				e.waypoint += 1
				if e.waypoint > #e.route then
					arrive(e)
					table.remove(items, i)
					continue
				end
			else
				e.position += dir * move
			end
			local hop = math.abs(math.sin(t * 9)) * 0.6
			local flat = Vector3.new(dir.X, 0, dir.Z)
			local facing = if flat.Magnitude > 0.01 then flat.Unit else Vector3.new(0, 0, 1)
			local pos = e.position + Vector3.new(0, hop, 0)
			e.model:PivotTo(CFrame.lookAt(pos, pos + facing))
		end
	end
end

function Conveyor.start(notifyFn, fxFn)
	notify = notifyFn
	fx = fxFn

	folder = Instance.new("Folder")
	folder.Name = "Conveyor"
	folder.Parent = workspace

	RunService.Heartbeat:Connect(step)

	Players.PlayerRemoving:Connect(function(player)
		for _, e in items do
			if e.buyer == player then
				finish(e)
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
local HttpService = game:GetService("HttpService")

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
		upgrades = {},
		index = {},
		settings = { music = true, sfx = true, effects = true, labels = true },
		tutorialDone = false,
		passes = {}, -- filled in by the Shop (not saved; checked with Roblox each join)
		noSave = failed,
	}
	if type(saved) == "table" then
		data.cash = tonumber(saved.cash) or data.cash
		data.rebirths = math.clamp(tonumber(saved.rebirths) or 0, 0, Config.MAX_REBIRTHS)
		if type(saved.items) == "table" then
			data.items = saved.items
		end
		if type(saved.upgrades) == "table" then
			for k, v in saved.upgrades do
				if Config.Upgrades[k] and type(v) == "number" then
					data.upgrades[k] = math.clamp(math.floor(v), 0, Config.Upgrades[k].max)
				end
			end
		end
		if type(saved.index) == "table" then
			for k, v in saved.index do
				if v == true and type(k) == "string" then
					data.index[k] = true
				end
			end
		end
		if type(saved.settings) == "table" then
			for k, v in saved.settings do
				if type(v) == "boolean" and data.settings[k] ~= nil then
					data.settings[k] = v
				end
			end
		end
		data.tutorialDone = saved.tutorialDone == true
	end

	profiles[player] = data
	setupLeaderstats(player)
	Data.refreshFull(player)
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
		upgrades = data.upgrades,
		index = data.index,
		settings = data.settings,
		tutorialDone = data.tutorialDone,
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

-- Upgrades, passes and bonuses ------------------------------------------------------

function Data.upgradeLevel(player: Player, key: string): number
	local data = profiles[player]
	return if data then (data.upgrades[key] or 0) else 0
end

function Data.hasPass(player: Player, key: string): boolean
	local data = profiles[player]
	return data ~= nil and data.passes[key] == true
end

-- Extra floors above the ground floor (built when the spots need them).
function Data.floors(player: Player): number
	local data = profiles[player]
	return if data then Config.extraFloors(data.rebirths) else 0
end

-- Furniture spots unlocked (10 + 1 per rebirth).
function Data.slots(player: Player): number
	local data = profiles[player]
	return Config.slotCount(if data then data.rebirths else 0)
end

function Data.indexComplete(player: Player): boolean
	local data = profiles[player]
	if not data then
		return false
	end
	local found = {}
	for k in data.index do
		local id = string.match(k, "^([^|]+)")
		if id then
			found[id] = true
		end
	end
	for _, id in Config.ItemOrder do
		if not found[id] and not Config.Items[id].adminOnly then
			return false
		end
	end
	return true
end

-- Total income multiplier (events are applied separately by Plots).
function Data.multiplier(player: Player): number
	local data = profiles[player]
	if not data then
		return 1
	end
	local mult = Config.multiplier(data.rebirths)
	mult *= 1 + 0.1 * (data.upgrades.Income or 0)
	if data.passes.DoubleCash then
		mult *= 2
	end
	if data.passes.VIP then
		mult *= 1.25
	end
	if Data.indexComplete(player) then
		mult *= 1 + Config.INDEX_COMPLETE_BONUS
	end
	return mult
end

function Data.walkSpeed(player: Player): number
	local speed = Config.NORMAL_WALKSPEED + Data.upgradeLevel(player, "Speed")
	if Data.hasPass(player, "FastWalk") then
		speed += 6
	end
	return speed
end

function Data.carrySpeed(player: Player): number
	return Config.CARRY_WALKSPEED + 1.5 * Data.upgradeLevel(player, "Carry")
end

function Data.lockDuration(player: Player): number
	return Config.LOCK_DURATION + 5 * Data.upgradeLevel(player, "Lock")
end

function Data.bonkRange(player: Player): number
	return Config.BONK_RANGE + 2 * Data.upgradeLevel(player, "Bat")
end

-- Index: remember every item + mutation a player has owned.
-- Returns true the first time they get it.
function Data.discover(player: Player, itemId: string, mutation: string): boolean
	local data = profiles[player]
	if not data then
		return false
	end
	local k = itemId .. "|" .. (mutation or "None")
	if data.index[k] then
		return false
	end
	data.index[k] = true
	Data.refreshFull(player)
	return true
end

-- Everything the client shows: call after rebirths, upgrades, passes, index changes.
function Data.refreshFull(player: Player)
	local data = profiles[player]
	if not data then
		return
	end
	player:SetAttribute("Multiplier", math.floor(Data.multiplier(player) * 100) / 100)
	player:SetAttribute("RebirthCost", Config.rebirthCost(data.rebirths))
	player:SetAttribute("MaxRebirths", Config.MAX_REBIRTHS)

	local indexKeys = {}
	for k in data.index do
		table.insert(indexKeys, k)
	end
	player:SetAttribute("IndexJson", HttpService:JSONEncode(indexKeys))
	player:SetAttribute("UpgradesJson", HttpService:JSONEncode(data.upgrades))
	player:SetAttribute("SettingsJson", HttpService:JSONEncode(data.settings))
	local passList = {}
	for k, v in data.passes do
		if v then
			table.insert(passList, k)
		end
	end
	player:SetAttribute("PassesJson", HttpService:JSONEncode(passList))
	player:SetAttribute("VIP", data.passes.VIP == true)
	player:SetAttribute("TutorialDone", data.tutorialDone)
	Data.refresh(player)
end

-- Cheap update for cash changes (runs very often).
function Data.refresh(player: Player)
	local data = profiles[player]
	if not data then
		return
	end
	player:SetAttribute("Cash", data.cash)
	player:SetAttribute("Rebirths", data.rebirths)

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
make("ModuleScript", "Decor", server, [=[
--[[
	Visual polish: lighting and post-processing, grass ground and ponds, the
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

-- Ground is a flat grass part whose top is exactly y = 0, so every floor,
-- path and pad (all at y >= 0) always sits on top of it. Terrain is left
-- alone, so anything you sculpt with Studio's terrain tools stays.
local function setupGround()
	groundPart()
	local map = workspace:FindFirstChild("Map") or workspace
	for _, x in { -172, 172 } do
		part(map, Vector3.new(36, 1, 52), CFrame.new(x, -0.45, -60), Color3.fromRGB(235, 215, 165), Enum.Material.Sand)
		part(map, Vector3.new(28, 1, 44), CFrame.new(x, -0.4, -60), Color3.fromRGB(70, 170, 220), Enum.Material.Glass, {
			Transparency = 0.15,
			Reflectance = 0.25,
		})
	end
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
	try("ground", setupGround)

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

local Players = game:GetService("Players")

local Config = require(ReplicatedStorage.Shared.Config)
local Data = require(script.Parent.Data)

local Events = {}

local DEFAULT_MODS = { mutBoost = {}, luck = 1, priceMult = 1, spawnMult = 1, incomeMult = 1, speedBonus = 0, secretLuck = 1 }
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
			incomeMult = m.incomeMult or 1,
			speedBonus = m.speedBonus or 0,
			secretLuck = m.secretLuck or 1,
			eventItem = current.item,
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

-- Money Rain: cash bills fall around the map; touch one to grab it.
local function spawnCash()
	local target = Vector3.new(math.random(-90, 90), 0.6, math.random(-150, 150))
	local bill = Instance.new("Part")
	bill.Name = "CashBill"
	bill.Size = Vector3.new(2.4, 0.3, 1.2)
	bill.Color = Color3.fromRGB(90, 220, 110)
	bill.Material = Enum.Material.Neon
	bill.Anchored = true
	bill.CanCollide = false
	bill.CanQuery = false
	bill.CFrame = CFrame.new(target + Vector3.new(0, 70, 0)) * CFrame.Angles(0, math.random() * 6, 0)
	local label = Instance.new("BillboardGui")
	label.Size = UDim2.fromOffset(40, 40)
	label.StudsOffset = Vector3.new(0, 1.5, 0)
	label.MaxDistance = 80
	label.Parent = bill
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Text = "💵"
	text.TextScaled = true
	text.Parent = label
	bill.Parent = workspace

	TweenService:Create(bill, TweenInfo.new(2.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		CFrame = CFrame.new(target) * CFrame.Angles(0, math.random() * 6, 0),
	}):Play()

	local taken = false
	bill.Touched:Connect(function(hit)
		if taken then
			return
		end
		local model = hit:FindFirstAncestorOfClass("Model")
		local player = model and Players:GetPlayerFromCharacter(model)
		if player then
			taken = true
			local rate = player:GetAttribute("IncomeRate") or 0
			local amount = math.floor(math.max(250, rate * 10))
			Data.addCash(player, amount)
			notify(player, "💵 +" .. Config.money(amount), Color3.fromRGB(110, 255, 130))
			bill:Destroy()
		end
	end)
	Debris:AddItem(bill, 14)
end

-- Diamond Dust: little ice flakes drift down
local function spawnSnow()
	for _ = 1, 4 do
		local flake = Instance.new("Part")
		flake.Shape = Enum.PartType.Ball
		flake.Size = Vector3.new(0.6, 0.6, 0.6)
		flake.Material = Enum.Material.Neon
		flake.Color = Color3.fromRGB(200, 240, 255)
		flake.Anchored = true
		flake.CanCollide = false
		flake.CanQuery = false
		flake.CanTouch = false
		local target = Vector3.new(math.random(-120, 120), 0, math.random(-170, 170))
		flake.Position = target + Vector3.new(0, 45, 0)
		flake.Parent = workspace
		TweenService:Create(flake, TweenInfo.new(4, Enum.EasingStyle.Linear), { Position = target }):Play()
		Debris:AddItem(flake, 4)
	end
end

-- Decorations ------------------------------------------------------------------------
-- Each event puts themed props along both sides of the walkway while it's on.

local decorFolder: Folder? = nil

local function dpart(size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.Parent = decorFolder
	return p
end

local function floatText(adornee: BasePart, text: string, color: Color3, size: number)
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromScale(size, size * 0.5)
	bb.LightInfluence = 0
	bb.MaxDistance = 200
	bb.Parent = adornee
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.Text = text
	label.TextColor3 = color
	label.TextStrokeTransparency = 0
	label.Parent = bb
end

local BALL = Enum.PartType.Ball
local NEON = Enum.Material.Neon
local RAINBOW = {
	Color3.fromRGB(255, 80, 80), Color3.fromRGB(255, 170, 60), Color3.fromRGB(255, 230, 80),
	Color3.fromRGB(90, 230, 110), Color3.fromRGB(80, 160, 255), Color3.fromRGB(180, 100, 255),
}

local function prop(kind: string, base: CFrame, i: number)
	local function up(y: number): CFrame
		return base * CFrame.new(0, y, 0)
	end
	if kind == "gold" then
		dpart(Vector3.new(1.6, 8, 1.6), up(4), Color3.fromRGB(255, 200, 50), Enum.Material.Foil)
		local orb = dpart(Vector3.new(2.4, 2.4, 2.4), up(9.2), Color3.fromRGB(255, 220, 90), NEON, BALL)
		local sparkles = Instance.new("Sparkles")
		sparkles.SparkleColor = Color3.fromRGB(255, 210, 60)
		sparkles.Parent = orb
	elseif kind == "disco" or kind == "rainbow" then
		dpart(Vector3.new(0.5, 10, 0.5), up(5), Color3.fromRGB(60, 60, 70), Enum.Material.Metal)
		local isDisco = kind == "disco"
		local ball = dpart(Vector3.new(3, 3, 3), up(11), if isDisco then Color3.fromRGB(230, 230, 240) else RAINBOW[i % #RAINBOW + 1], if isDisco then Enum.Material.Foil else NEON, BALL)
		local light = Instance.new("PointLight")
		light.Color = RAINBOW[i % #RAINBOW + 1]
		light.Range = 22
		light.Brightness = 3
		light.Parent = ball
		if not isDisco then
			for j, c in RAINBOW do
				dpart(Vector3.new(1, 1, 1), up(12.8 + j * 0.7) * CFrame.Angles(0, j, 0) * CFrame.new(1.4, 0, 0), c, NEON, BALL)
			end
		end
	elseif kind == "crystal" or kind == "ice" then
		local isCrystal = kind == "crystal"
		local color = if isCrystal then Color3.fromRGB(170, 90, 255) else Color3.fromRGB(170, 230, 255)
		local mat = if isCrystal then NEON else Enum.Material.Ice
		dpart(Vector3.new(1.6, 6, 1.6), up(3) * CFrame.Angles(0, 0, math.rad(8)), color, mat)
		dpart(Vector3.new(1.2, 4, 1.2), up(2) * CFrame.new(1.4, 0, 0.5) * CFrame.Angles(0, 0, math.rad(-20)), color, mat)
		dpart(Vector3.new(1, 3, 1), up(1.5) * CFrame.new(-1.3, 0, -0.4) * CFrame.Angles(math.rad(15), 0, math.rad(22)), color, mat)
		if isCrystal then
			local fire = Instance.new("Fire")
			fire.Color = Color3.fromRGB(170, 90, 255)
			fire.SecondaryColor = Color3.fromRGB(80, 200, 255)
			fire.Parent = dpart(Vector3.new(1, 1, 1), up(6.5), color, NEON, BALL)
		end
	elseif kind == "clover" then
		dpart(Vector3.new(0.6, 6, 0.6), up(3), Color3.fromRGB(60, 140, 60), Enum.Material.Grass)
		for _, o in { Vector3.new(-1.2, 0, 0), Vector3.new(1.2, 0, 0), Vector3.new(0, 1.2, 0), Vector3.new(0, -1.2, 0) } do
			dpart(Vector3.new(2.4, 2.4, 0.6), up(7.5) * CFrame.new(o), Color3.fromRGB(90, 220, 100), Enum.Material.Grass, BALL)
		end
	elseif kind == "money" then
		for j = 0, 3 do
			dpart(Vector3.new(3, 0.8, 1.6), up(0.4 + j * 0.8) * CFrame.Angles(0, j * 0.4, 0), Color3.fromRGB(90, 210, 110), NEON)
		end
		floatText(dpart(Vector3.new(1, 1, 1), up(5), Color3.fromRGB(90, 210, 110), NEON, BALL), "💵", Color3.new(1, 1, 1), 4)
	elseif kind == "2x" or kind == "sale" then
		dpart(Vector3.new(0.5, 8, 0.5), up(4), Color3.fromRGB(60, 60, 70), Enum.Material.Metal)
		local board = dpart(Vector3.new(1, 1, 1), up(9), Color3.new(1, 1, 1), NEON, BALL)
		board.Transparency = 1
		local isCash = kind == "2x"
		floatText(board, if isCash then "💰 2X CASH" else "🏷 SALE -40%", if isCash then Color3.fromRGB(255, 230, 90) else Color3.fromRGB(255, 90, 90), 10)
	elseif kind == "speed" then
		for j = 0, 2 do
			local arrowBase = up(0.25) * CFrame.new(0, 0, j * 4 - 4)
			dpart(Vector3.new(0.8, 0.2, 4), arrowBase * CFrame.new(-1.2, 0, 0) * CFrame.Angles(0, math.rad(-35), 0), Color3.fromRGB(90, 220, 255), NEON)
			dpart(Vector3.new(0.8, 0.2, 4), arrowBase * CFrame.new(1.2, 0, 0) * CFrame.Angles(0, math.rad(35), 0), Color3.fromRGB(90, 220, 255), NEON)
		end
	elseif kind == "storm" then
		for j, o in { Vector3.new(-3, 0, 0), Vector3.new(0, 1, 0), Vector3.new(3, 0, 0), Vector3.new(0, -0.5, 2) } do
			local g = 60 + j * 8
			dpart(Vector3.new(6, 6, 6), up(24) * CFrame.new(o), Color3.fromRGB(g, g, g + 15), Enum.Material.SmoothPlastic, BALL)
		end
		dpart(Vector3.new(0.5, 8, 0.3), up(17) * CFrame.Angles(0, 0, math.rad(20)), Color3.fromRGB(255, 240, 90), NEON)
		dpart(Vector3.new(0.5, 6, 0.3), up(11) * CFrame.new(1.2, 0, 0) * CFrame.Angles(0, 0, math.rad(-25)), Color3.fromRGB(255, 240, 90), NEON)
	end
end

local function clearDecor()
	if decorFolder then
		decorFolder:Destroy()
		decorFolder = nil
	end
end

local function buildDecor(kind: string?)
	clearDecor()
	if not kind then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "EventDecor"
	folder.Parent = workspace
	decorFolder = folder
	local i = 0
	for _, x in { -21, 21 } do
		for _, z in { -140, -95, -50, 50, 95, 140 } do
			i += 1
			local ok, err = pcall(prop, kind, CFrame.new(x, 0, z), i)
			if not ok then
				warn("[Events] decor: " .. tostring(err))
			end
		end
	end
end

-- Big sign under the FURNITURE HEIST title: countdown to the next event.
local signLabels: { TextLabel } = {}
local nextEventAt = 0

local function buildSign()
	local board = Instance.new("Part")
	board.Name = "EventTimerSign"
	board.Anchored = true
	board.CanCollide = false
	board.Size = Vector3.new(24, 4.5, 1)
	board.CFrame = CFrame.new(0, 17.5, 0)
	board.Color = Color3.fromRGB(35, 25, 60)
	board.Material = Enum.Material.SmoothPlastic
	board.Parent = workspace:FindFirstChild("Map") or workspace
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 30
		gui.LightInfluence = 0
		gui.Parent = board
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.FredokaOne
		label.TextScaled = true
		label.TextColor3 = Color3.fromRGB(255, 230, 120)
		label.TextStrokeTransparency = 0
		label.Text = "⏰ NEXT EVENT SOON"
		label.Parent = gui
		table.insert(signLabels, label)
	end
end

local function clock(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	local h, m, sec = seconds // 3600, (seconds // 60) % 60, seconds % 60
	if h > 0 then
		return ("%d:%02d:%02d"):format(h, m, sec)
	end
	return ("%d:%02d"):format(m, sec)
end

local function updateSign()
	local t = workspace:GetServerTimeNow()
	local text, color
	if current then
		local endsAt = workspace:GetAttribute("EventEndsAt") or t
		text = "🌟 " .. string.upper(current.name) .. " — " .. clock(endsAt - t) .. " left"
		color = current.color
	else
		text = "⏰ NEXT EVENT IN " .. clock(nextEventAt - t)
		color = Color3.fromRGB(255, 230, 120)
	end
	for _, label in signLabels do
		label.Text = text
		label.TextColor3 = color
	end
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
	local itemText = if ev.item and Config.Items[ev.item] then " Look out for the " .. Config.Items[ev.item].name .. "!" else ""
	notify(nil, "🌟 " .. string.upper(ev.name) .. "! " .. ev.description .. itemText, ev.color)
	buildDecor(ev.decor)

	local endsAt = os.clock() + ev.duration
	local hue = 0
	while os.clock() < endsAt and activeToken == token do
		if ev.effect == "disco" then
			hue = (hue + 0.07) % 1
			Lighting.Ambient = Color3.fromHSV(hue, 0.75, 0.75)
		elseif ev.effect == "meteors" then
			spawnMeteor()
		elseif ev.effect == "moneyrain" then
			for _ = 1, 2 do
				spawnCash()
			end
		elseif ev.effect == "snow" then
			spawnSnow()
		end
		task.wait(0.4)
	end

	if activeToken == token then
		activeToken = nil
		current = nil
		restoreLighting()
		clearDecor()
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
	local ok, err = pcall(buildSign)
	if not ok then
		warn("[Events] sign: " .. tostring(err))
	end

	-- One event every EVENT_MIN_GAP..EVENT_MAX_GAP seconds (2 hours by default)
	task.spawn(function()
		while true do
			nextEventAt = workspace:GetServerTimeNow() + math.random(Config.EVENT_MIN_GAP, Config.EVENT_MAX_GAP)
			workspace:SetAttribute("NextEventAt", nextEventAt)
			while workspace:GetServerTimeNow() < nextEventAt do
				task.wait(1)
			end
			if not current then
				Events.trigger(nil)
			end
			task.wait(1)
			while current do
				task.wait(1)
			end
		end
	end)

	task.spawn(function()
		while true do
			pcall(updateSign)
			task.wait(1)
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
]=])
make("Script", "Leaderboards", server, [=[
-- Global leaderboards: Most Money, Most Rebirths and Most Time Played.
-- Shows three big boards at the far end of the conveyor (top 10 of all
-- time, refreshed every minute) and adds "Time" to the player list.
--
-- Drop-in: this is a normal Script. Put it in ServerScriptService > Server
-- next to Main. It reads each player's Cash and Rebirths attributes, so it
-- needs no changes anywhere else.
--
-- Saving needs DataStores: in Studio turn on
-- Game Settings > Security > Enable Studio Access to API Services.

local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")

local REFRESH_SECONDS = 60
local TOP = 10

-- Number formatting (kept here so this script works on its own)
local SUFFIXES = { "", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc" }
local function short(n: number): string
	n = math.floor(n)
	local v, i = math.abs(n), 1
	while v >= 1000 and i < #SUFFIXES do
		v /= 1000
		i += 1
	end
	if i == 1 then
		return tostring(n)
	end
	local text = (string.gsub(string.format("%.1f", v), "%.0$", ""))
	return text .. SUFFIXES[i]
end

local function formatTime(seconds: number): string
	seconds = math.floor(seconds)
	local d = seconds // 86400
	local h = (seconds % 86400) // 3600
	local m = (seconds % 3600) // 60
	if d > 0 then
		return ("%dd %dh"):format(d, h)
	elseif h > 0 then
		return ("%dh %dm"):format(h, m)
	end
	return ("%dm"):format(m)
end

-- Ordered stores only hold whole numbers up to ~9 quintillion, so money is
-- stored as log10(cash) * 1e9 (still sorts correctly, decoded for display).
local function encodeMoney(cash: number): number
	return math.floor(math.log10(math.max(cash, 1)) * 1e9)
end
local function decodeMoney(value: number): number
	return 10 ^ (value / 1e9)
end

local BOARDS = {
	{ key = "Money", title = "💰 MOST MONEY", color = Color3.fromRGB(255, 210, 70), x = -32 },
	{ key = "Rebirths", title = "♻️ MOST REBIRTHS", color = Color3.fromRGB(255, 150, 60), x = 0 },
	{ key = "Time", title = "⏱️ MOST TIME PLAYED", color = Color3.fromRGB(110, 210, 255), x = 32 },
}

local stores = {}
local timeStore: DataStore? = nil
local storesOk = pcall(function()
	for _, board in BOARDS do
		stores[board.key] = DataStoreService:GetOrderedDataStore("FurnitureHeist_Top" .. board.key)
	end
	timeStore = DataStoreService:GetDataStore("FurnitureHeist_TimePlayed")
end)

-- Time played ---------------------------------------------------------------------

local timeData: { [Player]: { saved: number, joined: number, loaded: boolean } } = {}

local function totalTime(player: Player): number
	local t = timeData[player]
	if not t then
		return 0
	end
	return t.saved + (os.clock() - t.joined)
end

local function saveTime(player: Player)
	local t = timeData[player]
	if not t or not t.loaded or not timeStore then
		return
	end
	local total = math.floor(totalTime(player))
	pcall(function()
		(timeStore :: DataStore):SetAsync("player_" .. player.UserId, total, { player.UserId })
	end)
end

local function onPlayerAdded(player: Player)
	local entry = { saved = 0, joined = os.clock(), loaded = false }
	timeData[player] = entry
	if timeStore then
		local ok, value = pcall(function()
			return (timeStore :: DataStore):GetAsync("player_" .. player.UserId)
		end)
		entry.loaded = ok -- if loading failed, never overwrite their real time
		if ok and type(value) == "number" then
			entry.saved = value
		end
	end

	-- Add "Time" to the player list next to Cash and Rebirths
	local stats = player:WaitForChild("leaderstats", 30)
	if stats and player.Parent then
		local timeValue = Instance.new("StringValue")
		timeValue.Name = "Time"
		timeValue.Value = formatTime(totalTime(player))
		timeValue.Parent = stats
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end

Players.PlayerRemoving:Connect(function(player)
	saveTime(player)
	timeData[player] = nil
end)

game:BindToClose(function()
	for _, player in Players:GetPlayers() do
		saveTime(player)
	end
end)

-- Keep the player-list Time ticking
task.spawn(function()
	while true do
		task.wait(30)
		for player in timeData do
			local stats = player:FindFirstChild("leaderstats")
			local value = stats and stats:FindFirstChild("Time")
			if value and value:IsA("StringValue") then
				value.Value = formatTime(totalTime(player))
			end
		end
	end
end)

-- Boards in the world ----------------------------------------------------------------

local folder = workspace:FindFirstChild("Leaderboards")
if folder then
	folder:Destroy()
end
folder = Instance.new("Folder")
folder.Name = "Leaderboards"
folder.Parent = workspace

local function newPart(size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = folder
	return p
end

local function textLabel(parent: Instance, text: string, color: Color3, size: UDim2, order: number, align: Enum.TextXAlignment?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = size
	l.Font = Enum.Font.FredokaOne
	l.TextScaled = true
	l.Text = text
	l.TextColor3 = color
	l.TextXAlignment = align or Enum.TextXAlignment.Center
	l.LayoutOrder = order
	l.Parent = parent
	return l
end

local RANK_COLORS = {
	Color3.fromRGB(255, 215, 0),
	Color3.fromRGB(210, 220, 230),
	Color3.fromRGB(215, 140, 80),
}

local boardRows = {}

for _, board in BOARDS do
	local base = CFrame.new(board.x, 0, 188)
	local dark = Color3.fromRGB(35, 25, 60)
	newPart(Vector3.new(1.5, 6, 1.5), base * CFrame.new(-9, 3, 0.5), dark, Enum.Material.Metal)
	newPart(Vector3.new(1.5, 6, 1.5), base * CFrame.new(9, 3, 0.5), dark, Enum.Material.Metal)
	local panel = newPart(Vector3.new(24, 30, 1), base * CFrame.new(0, 21, 0), dark, Enum.Material.SmoothPlastic)
	newPart(Vector3.new(24.6, 0.6, 1.4), base * CFrame.new(0, 36.2, 0), board.color, Enum.Material.Neon)
	newPart(Vector3.new(24.6, 0.6, 1.4), base * CFrame.new(0, 5.8, 0), board.color, Enum.Material.Neon)

	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 25
	gui.LightInfluence = 0
	gui.Parent = panel

	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = dark
	frame.Parent = gui
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 20)
	padding.PaddingRight = UDim.new(0, 20)
	padding.PaddingTop = UDim.new(0, 14)
	padding.Parent = frame
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 6)
	layout.Parent = frame

	textLabel(frame, board.title, board.color, UDim2.new(1, 0, 0.1, 0), 0)
	local status = textLabel(frame, "Loading...", Color3.fromRGB(200, 200, 220), UDim2.new(1, 0, 0.04, 0), 1)

	local rows = {}
	for i = 1, TOP do
		local row = Instance.new("Frame")
		row.BackgroundColor3 = Color3.fromRGB(55, 42, 90)
		row.BackgroundTransparency = if i % 2 == 0 then 0.5 else 0.2
		row.Size = UDim2.new(1, 0, 0.074, 0)
		row.LayoutOrder = 1 + i
		row.Parent = frame
		local rankColor = RANK_COLORS[i] or Color3.new(1, 1, 1)
		local rank = textLabel(row, "#" .. i, rankColor, UDim2.new(0.14, 0, 0.8, 0), 0)
		rank.Position = UDim2.fromScale(0.01, 0.1)
		local name = textLabel(row, "", Color3.new(1, 1, 1), UDim2.new(0.52, 0, 0.7, 0), 0, Enum.TextXAlignment.Left)
		name.Position = UDim2.fromScale(0.17, 0.15)
		local value = textLabel(row, "", board.color, UDim2.new(0.3, 0, 0.7, 0), 0, Enum.TextXAlignment.Right)
		value.Position = UDim2.fromScale(0.68, 0.15)
		rows[i] = { name = name, value = value }
	end
	boardRows[board.key] = { rows = rows, status = status }
end

-- Updating ------------------------------------------------------------------------

local nameCache: { [number]: string } = {}
local function nameOf(userId: number): string
	if nameCache[userId] then
		return nameCache[userId]
	end
	local player = Players:GetPlayerByUserId(userId)
	local name = player and player.Name
	if not name then
		local ok, result = pcall(function()
			return Players:GetNameFromUserIdAsync(userId)
		end)
		name = if ok then result else "Player"
	end
	nameCache[userId] = name :: string
	return name :: string
end

local function displayValue(key: string, value: number): string
	if key == "Money" then
		return "$" .. short(decodeMoney(value))
	elseif key == "Time" then
		return formatTime(value)
	end
	return short(value)
end

local function writeScores()
	for _, player in Players:GetPlayers() do
		local storeKey = tostring(player.UserId)
		local cash = player:GetAttribute("Cash")
		local rebirths = player:GetAttribute("Rebirths")
		if type(cash) == "number" then
			pcall(function()
				stores.Money:SetAsync(storeKey, encodeMoney(cash))
			end)
		end
		if type(rebirths) == "number" then
			pcall(function()
				stores.Rebirths:SetAsync(storeKey, math.floor(rebirths))
			end)
		end
		local t = timeData[player]
		if t and t.loaded then
			pcall(function()
				stores.Time:SetAsync(storeKey, math.floor(totalTime(player)))
			end)
		end
	end
end

local function readBoards()
	for _, board in BOARDS do
		local ui = boardRows[board.key]
		local ok, page = pcall(function()
			return stores[board.key]:GetSortedAsync(false, TOP):GetCurrentPage()
		end)
		if not ok then
			ui.status.Text = "Needs API access to load"
			continue
		end
		ui.status.Text = "All-time top " .. TOP .. " • updates every minute"
		for i = 1, TOP do
			local entry = page[i]
			local row = ui.rows[i]
			if entry then
				row.name.Text = nameOf(tonumber(entry.key) or 0)
				row.value.Text = displayValue(board.key, entry.value)
			else
				row.name.Text = "—"
				row.value.Text = ""
			end
		end
	end
end

if not storesOk then
	for _, board in BOARDS do
		boardRows[board.key].status.Text = "Leaderboards unavailable"
	end
	return
end

task.spawn(function()
	task.wait(10) -- let everyone's data load first
	while true do
		writeScores()
		readBoards()
		for player in timeData do
			task.spawn(saveTime, player)
		end
		task.wait(REFRESH_SECONDS)
	end
end)
]=])
make("Script", "Main", server, [=[
--[[
	Furniture Heist — server entry point.
	Wires the world, bases, conveyor, events, combat and saving together.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local World = require(script.Parent.World)
local Data = require(script.Parent.Data)
local Plots = require(script.Parent.Plots)
local Events = require(script.Parent.Events)
local Conveyor = require(script.Parent.Conveyor)
local Combat = require(script.Parent.Combat)
local Decor = require(script.Parent.Decor)
local Admin = require(script.Parent.Admin)
local Shop = require(script.Parent.Shop)
local Trade = require(script.Parent.Trade)

-- We spawn characters ourselves, once each player's room is ready.
Players.CharacterAutoLoads = false

local RED = Color3.fromRGB(255, 90, 90)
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

local fxRemote = Instance.new("RemoteEvent")
fxRemote.Name = "Fx"
fxRemote.Parent = remotes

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

-- Sounds, floating numbers and particles for one player.
local function fx(target: Player, kind: string, a: any, b: any)
	if target and target.Parent then
		fxRemote:FireClient(target, kind, a, b)
	end
end

-- World ---------------------------------------------------------------------------

local plots = World.build()
local decorOk, decorErr = pcall(Decor.apply, plots)
if not decorOk then
	warn("[Main] Decorations failed, game continues without them: " .. tostring(decorErr))
end
Plots.init(plots, notify, fx)
Events.start(notify)
Combat.init(notify, fx)

Conveyor.start(notify, fx)
Admin.init(notify)
Shop.init(notify, fx)
Trade.init(notify)

-- Players -------------------------------------------------------------------------

local function onCharacter(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if not humanoid then
		return
	end
	Plots.applySpeed(player)
	humanoid.Died:Connect(function()
		Plots.dropCarry(player, "died")
		task.delay(Players.RespawnTime, function()
			if player.Parent then
				player:LoadCharacter()
			end
		end)
	end)

	player:WaitForChild("Backpack", 10)
	Combat.giveBat(player)
end

local function onPlayerAdded(player: Player)
	local existingCharacter = player.Character
	player.CharacterAdded:Connect(function(character)
		onCharacter(player, character)
	end)

	local data = Data.load(player)
	if not player.Parent then
		return
	end
	Shop.checkPasses(player)
	local ps = Plots.claim(player, data.items)
	if ps then
		player.RespawnLocation = ps.plot.spawn
	else
		local lobby = workspace:FindFirstChild("LobbySpawn", true)
		if lobby and lobby:IsA("SpawnLocation") then
			player.RespawnLocation = lobby
		end
	end

	if player.Character then
		Plots.teleportHome(player)
	else
		player:LoadCharacter()
	end

	if ps then
		notify(player, "Welcome to " .. Config.GAME_NAME .. "! Buy furniture from the conveyor to earn cash.", GOLD)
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
	if data.rebirths >= Config.MAX_REBIRTHS then
		return false, "You're at MAX rebirth (" .. Config.MAX_REBIRTHS .. ")! 👑"
	end

	Trade.cancelFor(player)
	data.rebirths += 1
	data.cash = Config.START_CASH
	Plots.clearItems(player)
	Data.refreshFull(player)
	Plots.setFloors(player, Data.floors(player))
	fx(player, "rebirth", nil, nil)

	local mult = Config.multiplier(data.rebirths)
	notify(nil, "♻ " .. player.DisplayName .. " rebirthed! Now earning x" .. mult .. " income with " .. Data.slots(player) .. " furniture spots!", GOLD)
	local extra = if Data.floors(player) > Config.extraFloors(data.rebirths - 1)
		then " A new floor opened — use the blue UP pad!" else ""
	return true, "Rebirthed! Income x" .. mult .. " and +1 furniture spot." .. extra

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
local Events = require(script.Parent.Events)

local Plots = {}

local RED = Color3.fromRGB(255, 90, 90)
local GREEN = Color3.fromRGB(110, 255, 130)
local GOLD = Color3.fromRGB(255, 210, 80)

local plotList = {}
local owners: { [Player]: any } = {} -- player -> base state
local carries: { [Player]: any } = {} -- thief -> carried item
local fullWarned: { [Player]: number } = {}
local notify: (Player?, string, Color3?) -> () = function() end
local fx: (Player, string, any, any) -> () = function() end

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

-- Walk speed comes from upgrades, passes, events, carrying loot and /speed.
function Plots.applySpeed(player: Player)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum then
		return
	end
	local bonus = Events.mods().speedBonus or 0
	local adminSpeed = player:GetAttribute("AdminSpeed")
	local target
	if type(adminSpeed) == "number" then
		target = adminSpeed
	elseif carries[player] then
		target = Data.carrySpeed(player) + bonus * 0.5
	else
		target = Data.walkSpeed(player) + bonus
	end
	if hum.WalkSpeed ~= target then
		hum.WalkSpeed = target
	end
end

local function setWalkSpeed(player: Player, _speed: number?)
	Plots.applySpeed(player)
end

local function isLocked(ps): boolean
	return now() < ps.lockedUntil
end

-- Slots -----------------------------------------------------------------------

-- Spots this player has unlocked (10 + 1 per rebirth).
local function unlockedCount(ps): number
	return math.min(Data.slots(ps.player), #ps.plot.slots)
end

function Plots.freeSlot(player: Player): number?
	local ps = owners[player]
	if not ps then
		return nil
	end
	for i = 1, unlockedCount(ps) do
		if ps.slots[i] == nil then
			return i
		end
	end
	return nil
end

function Plots.freeSlotCount(player: Player): number
	local ps = owners[player]
	if not ps then
		return 0
	end
	local n = 0
	for i = 1, unlockedCount(ps) do
		if ps.slots[i] == nil then
			n += 1
		end
	end
	return n
end

function Plots.getPlot(player: Player)
	local ps = owners[player]
	return if ps then ps.plot else nil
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

local function setSlot(ps, index: number, itemId: string, mut: string, silent: boolean?)
	ps.slots[index] = { itemId = itemId, mut = mut, stored = 0, stolen = false, model = nil }
	spawnSlotModel(ps, index)

	-- Index: first time owning this item + mutation gives a cash reward
	local player = ps.player
	if Data.discover(player, itemId, mut) and not silent then
		local reward = math.max(10, math.floor(Config.itemPrice(itemId, mut) * Config.INDEX_REWARD_RATE))
		Data.addCash(player, reward)
		notify(player, "📖 New in your Index: " .. Config.itemLabel(itemId, mut) .. "! +" .. Config.money(reward), Color3.fromRGB(150, 200, 255))
		if Data.indexComplete(player) and not ps.indexAnnounced then
			ps.indexAnnounced = true
			notify(nil, "🏆 " .. player.DisplayName .. " found EVERY piece of furniture! (+25% income)", GOLD)
		end
	end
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
	fx(player, "buy", ps.plot.slots[index].pad.Position, Config.Items[itemId].rarity)
	Plots.tutorialEvent(player, "arrived", index)
	return true
end

-- Trading helpers ------------------------------------------------------------------

-- Every item in a player's room: { {slot, id, mut}, ... }
function Plots.inventory(player: Player): { any }
	local ps = owners[player]
	local list = {}
	if not ps then
		return list
	end
	for i = 1, #ps.plot.slots do
		local slot = ps.slots[i]
		if slot and not slot.stolen then
			table.insert(list, { slot = i, id = slot.itemId, mut = slot.mut })
		end
	end
	return list
end

-- The item in a slot, if it's there and not being stolen right now.
function Plots.slotItem(player: Player, index: number): (string?, string?)
	local ps = owners[player]
	local slot = ps and ps.slots[index]
	if slot and not slot.stolen then
		return slot.itemId, slot.mut
	end
	return nil, nil
end

function Plots.removeSlot(player: Player, index: number)
	local ps = owners[player]
	if ps and ps.slots[index] then
		clearSlot(ps, index)
	end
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
	Plots.setFloors(player, Data.floors(player))

	for _, entry in savedItems do
		if type(entry) == "table" and Config.Items[entry.id] then
			local mut = if Config.Mutations[entry.mut] then entry.mut else "None"
			local index = tonumber(entry.slot)
			if not index or index < 1 or index > unlockedCount(ps) or ps.slots[index] then
				index = Plots.freeSlot(player)
			end
			if index then
				setSlot(ps, index, entry.id, mut, true)
			end
		end
	end

	-- Tutorial for brand new players
	local data = Data.get(player)
	if data and not data.tutorialDone and (#savedItems > 0 or data.rebirths > 0) then
		data.tutorialDone = true -- returning player from before the tutorial existed
		player:SetAttribute("TutorialDone", true)
	end
	if data and not data.tutorialDone then
		Plots.setTutorial(player, 1)
	end

	return ps
end

-- Floors: one extra floor (10 more slots) per rebirth ---------------------------------

local elevatorCooldown: { [Player]: number } = {}

local function wireCollect(plot, index: number)
	plot.slots[index].collect.Touched:Connect(function(hit)
		local player = playerFromHit(hit)
		local ps = player and owners[player]
		if ps and ps.plot == plot then
			Plots.collect(ps, index)
		end
	end)
end

local function wireElevator(plot, pad: BasePart)
	pad.Touched:Connect(function(hit)
		local player = playerFromHit(hit)
		if not player then
			return
		end
		local t = os.clock()
		if t - (elevatorCooldown[player] or 0) < 1 then
			return
		end
		local target = pad:GetAttribute("TargetFloor")
		local char = player.Character
		if type(target) == "number" and char and (target == 0 or plot.floors[target]) then
			elevatorCooldown[player] = t
			char:PivotTo(World.elevatorArrival(plot, target))
		end
	end)
end

function Plots.setFloors(player: Player, count: number)
	local ps = owners[player]
	if not ps then
		return
	end
	local plot = ps.plot
	count = math.clamp(count, 0, Config.MAX_REBIRTHS)
	for level = #plot.floors + 1, count do
		local firstNew = #plot.slots + 1
		local pads = World.buildFloor(plot, level)
		table.insert(pads, World.buildUpPad(plot, level))
		for i = firstNew, #plot.slots do
			wireCollect(plot, i)
		end
		for _, pad in pads do
			wireElevator(plot, pad)
		end
	end
	player:SetAttribute("Floors", #plot.floors + 1)

	-- Locked spots are grey and say which rebirth unlocks them
	local unlocked = unlockedCount(ps)
	for i, parts in plot.slots do
		local locked = i > unlocked
		parts.pad.Color = if locked then Color3.fromRGB(120, 120, 130) else Color3.fromRGB(250, 245, 235)
		parts.pad.Material = if locked then Enum.Material.SmoothPlastic else Enum.Material.Marble
		parts.collect.Transparency = if locked then 0.85 else 0.15
		if locked then
			local need = math.ceil((i - Config.START_SLOTS) / Config.SLOTS_PER_REBIRTH)
			parts.label.Text = "🔒 Rebirth " .. need
		elseif not ps.slots[i] then
			parts.label.Text = ""
		end
	end
end

-- Puts every spot back to normal (when the owner leaves).
local function resetSlotLooks(plot)
	for _, parts in plot.slots do
		parts.pad.Color = Color3.fromRGB(250, 245, 235)
		parts.pad.Material = Enum.Material.Marble
		parts.collect.Transparency = 0.15
		parts.label.Text = ""
	end
end

-- Admin /reset: remove every upper floor.
function Plots.resetFloors(player: Player)
	local ps = owners[player]
	if ps then
		World.clearFloors(ps.plot)
		Plots.setFloors(player, 0)
	end
end


-- Tutorial ------------------------------------------------------------------------------

function Plots.setTutorial(player: Player, step: number?)
	local ps = owners[player]
	player:SetAttribute("TutorialStep", step)
	if not step or not ps then
		player:SetAttribute("TutorialTarget", nil)
		return
	end
	local plot = ps.plot
	if step == 1 then
		player:SetAttribute("TutorialTarget", Vector3.new(0, 4, plot.cf.Position.Z))
	elseif step == 3 then
		player:SetAttribute("TutorialTarget", plot.lockPad.Position + Vector3.new(0, 2, 0))
	end
end

function Plots.finishTutorial(player: Player, skipped: boolean?)
	local data = Data.get(player)
	if not data or data.tutorialDone then
		return
	end
	data.tutorialDone = true
	Plots.setTutorial(player, nil)
	player:SetAttribute("TutorialDone", true)
	if not skipped then
		Data.addCash(player, 500)
		notify(player, "🎓 Tutorial complete! Here's $500. Now go get rich!", GOLD)
	end
end

function Plots.tutorialEvent(player: Player, event: string, index: number?)
	local step = player:GetAttribute("TutorialStep")
	local ps = owners[player]
	if not step or not ps then
		return
	end
	if step == 1 and event == "arrived" and index then
		Plots.setTutorial(player, 2)
		player:SetAttribute("TutorialTarget", ps.plot.slots[index].collect.Position + Vector3.new(0, 2, 0))
	elseif step == 2 and event == "collected" then
		Plots.setTutorial(player, 3)
	elseif step == 3 and event == "locked" then
		Plots.finishTutorial(player)
	end
end

function Plots.serialize(player: Player): { any }
	local ps = owners[player]
	local list = {}
	if not ps then
		return list
	end
	for i = 1, #ps.plot.slots do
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
			setWalkSpeed(thief)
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
	for i = 1, #ps.plot.slots do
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
	World.clearFloors(plot)
	resetSlotLooks(plot)
	plot.owner = nil
	plot.signLabel.Text = "Empty Room"
	plot.model:SetAttribute("Locked", false)
	plot.barrier.Transparency = 1
	plot.lockLabel.Text = "🔒 LOCK BASE"
	owners[player] = nil
	fullWarned[player] = nil
	elevatorCooldown[player] = nil
	if player.RespawnLocation == plot.spawn then
		player.RespawnLocation = nil
	end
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
	fx(player, "cash", value, ps.plot.slots[index].pad.Position)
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
	setWalkSpeed(thief)

	fx(ps.player, "alarm", nil, nil)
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
	setWalkSpeed(thief)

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
	setWalkSpeed(thief)

	local vps = carry.victimPs
	local vslot = vps.slots[carry.index]
	if owners[carry.victim] == vps and vslot and vslot.stolen then
		clearSlot(vps, carry.index)
	end

	setSlot(tps, index, carry.itemId, carry.mut)
	fx(thief, "buy", tps.plot.slots[index].pad.Position, Config.Items[carry.itemId].rarity)
	local label = Config.itemLabel(carry.itemId, carry.mut)
	notify(nil, "🦹 " .. thief.DisplayName .. " stole a " .. label .. " from " .. carry.victim.DisplayName .. "!", GOLD)
end

-- Income, collecting, locking -----------------------------------------------------

function Plots.tick(dt: number)
	for player, ps in owners do
		local mult = Data.multiplier(player) * (Events.mods().incomeMult or 1)
		local rate = 0
		for i = 1, #ps.plot.slots do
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

function Plots.collect(ps, index: number)
	local slot = ps.slots[index]
	if not slot or slot.stored < 1 then
		return
	end
	local amount = math.floor(slot.stored)
	slot.stored -= amount
	Data.addCash(ps.player, amount)
	fx(ps.player, "cash", amount, ps.plot.slots[index].collect.Position)
	ps.plot.slots[index].label.Text = Config.money(slot.stored)
	Plots.tutorialEvent(ps.player, "collected")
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

	for _, player in Players:GetPlayers() do
		Plots.applySpeed(player)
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

function Plots.init(plots, notifyFn, fxFn)
	plotList = plots
	notify = notifyFn
	fx = fxFn

	for _, plot in plotList do
		for index in plot.slots do
			wireCollect(plot, index)
		end

		plot.lockPad.Touched:Connect(function(hit)
			local player = playerFromHit(hit)
			local ps = player and owners[player]
			if ps and ps.plot == plot and not isLocked(ps) then
				local duration = Data.lockDuration(player)
				ps.lockedUntil = now() + duration
				notify(player, ("Base locked for %d seconds!"):format(duration), GREEN)
				updateLocksAndHeists()
				Plots.tutorialEvent(player, "locked")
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

-- Admin /take: remove furniture from someone's room. itemId nil = everything.
function Plots.takeItems(player: Player, itemId: string?, mut: string?): number
	local ps = owners[player]
	if not ps then
		return 0
	end
	cancelHeistsAgainst(ps)
	local n = 0
	for i = 1, #ps.plot.slots do
		local slot = ps.slots[i]
		if slot and (itemId == nil or slot.itemId == itemId) and (mut == nil or slot.mut == mut) then
			clearSlot(ps, i)
			n += 1
		end
	end
	return n
end

return Plots
]=])
make("ModuleScript", "Shop", server, [=[
-- Shop: upgrades, lucky crates, Robux Game Passes and player settings.
-- The client talks to it through the "Shop" RemoteFunction:
--   Shop:InvokeServer("upgrade", "Speed")
--   Shop:InvokeServer("crate", "Golden")
--   Shop:InvokeServer("settings", "music", false)
--   Shop:InvokeServer("skipTutorial")
-- Game Pass purchases are prompted on the client and checked here.

local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Data = require(script.Parent.Data)
local Plots = require(script.Parent.Plots)

local Shop = {}

local GOLD = Color3.fromRGB(255, 210, 80)

local notify: (Player?, string, Color3?) -> () = function() end
local fx: (Player, string, any, any) -> () = function() end
local lastCall: { [Player]: number } = {}

-- Crates ---------------------------------------------------------------------------

local function rollCrate(crate, lucky: boolean): (string, string)
	local list = {}
	local total = 0
	for _, rarity in Config.RarityOrder do
		local w = crate.weights[rarity]
		if w and #Config.ItemsByRarity[rarity] > 0 then
			if lucky then
				w *= 1 + 0.6 * (Config.rarityIndex(rarity) - 1)
			end
			table.insert(list, { rarity = rarity, weight = w })
			total += w
		end
	end
	local pick = math.random() * total
	local rarity = list[#list].rarity
	for _, entry in list do
		pick -= entry.weight
		if pick <= 0 then
			rarity = entry.rarity
			break
		end
	end
	local pool = Config.ItemsByRarity[rarity]
	local itemId = pool[math.random(1, #pool)]

	local mut = "None"
	local boost = crate.mutBoost * (if lucky then 1.5 else 1)
	for _, m in Config.MutationOrder do
		if math.random() < Config.Mutations[m].chance * boost then
			mut = m
			break
		end
	end
	return itemId, mut
end

local function buyCrate(player: Player, key: string)
	local crate = Config.Crates[key]
	local data = Data.get(player)
	if not crate or not data then
		return false, "Unknown crate."
	end
	if data.cash < crate.price then
		return false, "You need " .. Config.money(crate.price) .. " for this crate."
	end
	if Plots.freeSlotCount(player) <= 0 then
		return false, "Your room is full! Sell something first."
	end
	Data.addCash(player, -crate.price)
	local itemId, mut = rollCrate(crate, Data.hasPass(player, "LuckyCrates"))
	Plots.addItem(player, itemId, mut)
	local label = Config.itemLabel(itemId, mut)
	local rarity = Config.Items[itemId].rarity
	if Config.rarityIndex(rarity) >= 5 then
		notify(nil, "🎁 " .. player.DisplayName .. " opened a " .. crate.name .. " and got a " .. string.upper(rarity) .. " " .. label .. "!", Config.Rarities[rarity].color)
	end
	return true, "You got: " .. label .. "!", itemId, mut
end

-- Upgrades -------------------------------------------------------------------------

local function buyUpgrade(player: Player, key: string)
	local upgrade = Config.Upgrades[key]
	local data = Data.get(player)
	if not upgrade or not data then
		return false, "Unknown upgrade."
	end
	local level = data.upgrades[key] or 0
	if level >= upgrade.max then
		return false, upgrade.name .. " is already MAX!"
	end
	local cost = Config.upgradeCost(key, level)
	if data.cash < cost then
		return false, "You need " .. Config.money(cost) .. "."
	end
	data.upgrades[key] = level + 1
	Data.addCash(player, -cost)
	Data.refreshFull(player)
	Plots.applySpeed(player)
	fx(player, "buy", nil, "Rare")
	return true, upgrade.name .. " is now level " .. (level + 1) .. "!"
end

-- Game Passes -------------------------------------------------------------------------

local function addVipTag(player: Player)
	local char = player.Character
	local head = char and char:FindFirstChild("Head")
	if not head or head:FindFirstChild("VipTag") then
		return
	end
	local bb = Instance.new("BillboardGui")
	bb.Name = "VipTag"
	bb.Size = UDim2.fromOffset(90, 28)
	bb.StudsOffset = Vector3.new(0, 2.6, 0)
	bb.MaxDistance = 60
	bb.Parent = head
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.Text = "👑 VIP"
	label.TextColor3 = Color3.fromRGB(255, 215, 70)
	label.TextStrokeTransparency = 0
	label.Parent = bb
end

local function grantPass(player: Player, key: string)
	local data = Data.get(player)
	if not data then
		return
	end
	data.passes[key] = true
	Data.refreshFull(player)
	Plots.applySpeed(player)
	if key == "VIP" then
		addVipTag(player)
	end
end

local function passKeyFromId(id: number): string?
	for key, pass in Config.GamePasses do
		if pass.id ~= 0 and pass.id == id then
			return key
		end
	end
	return nil
end

function Shop.checkPasses(player: Player)
	for key, pass in Config.GamePasses do
		if pass.id ~= 0 then
			local ok, owns = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, pass.id)
			end)
			if ok and owns then
				grantPass(player, key)
			end
		end
	end
end

-- Remote ------------------------------------------------------------------------------

local function handle(player: Player, action: any, key: any, value: any)
	local t = os.clock()
	if t - (lastCall[player] or 0) < 0.15 then
		return false, "Slow down!"
	end
	lastCall[player] = t
	if type(action) ~= "string" then
		return false, "?"
	end

	if action == "upgrade" and type(key) == "string" then
		return buyUpgrade(player, key)
	elseif action == "crate" and type(key) == "string" then
		return buyCrate(player, key)
	elseif action == "settings" and type(key) == "string" and type(value) == "boolean" then
		local data = Data.get(player)
		if data and data.settings[key] ~= nil then
			data.settings[key] = value
			Data.refreshFull(player)
			return true, "Saved"
		end
		return false, "?"
	elseif action == "skipTutorial" then
		Plots.finishTutorial(player, true)
		return true, "Tutorial skipped"
	end
	return false, "?"
end

function Shop.init(notifyFn, fxFn)
	notify = notifyFn
	fx = fxFn

	local remote = Instance.new("RemoteFunction")
	remote.Name = "Shop"
	remote.Parent = ReplicatedStorage:WaitForChild("Remotes")
	remote.OnServerInvoke = function(player, action, key, value)
		local ok, a, b, c, d = pcall(handle, player, action, key, value)
		if not ok then
			warn("[Shop] " .. tostring(a))
			return false, "Something went wrong."
		end
		return a, b, c, d
	end

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		if not purchased then
			return
		end
		local key = passKeyFromId(passId)
		if key then
			grantPass(player, key)
			notify(player, "Thanks for buying " .. Config.GamePasses[key].name .. "! ❤", GOLD)
			notify(nil, "💎 " .. player.DisplayName .. " just got " .. Config.GamePasses[key].name .. "!", GOLD)
		end
	end)

	local function hook(player: Player)
		player.CharacterAdded:Connect(function()
			task.wait(1)
			if Data.hasPass(player, "VIP") then
				addVipTag(player)
			end
		end)
	end
	Players.PlayerAdded:Connect(hook)
	for _, player in Players:GetPlayers() do
		hook(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		lastCall[player] = nil
	end)
end

return Shop
]=])
make("ModuleScript", "Trade", server, [=[
-- Trading between two players.
-- Flow: A sends a request -> B accepts -> both pick furniture from their room
-- -> both press Ready -> 3 second countdown -> the items swap rooms.
-- Changing an offer un-readies both players, so nobody can be tricked.
--
-- Client -> server ("Trade" RemoteEvent):
--   "request", userId     "respond", userId, accept
--   "offer", slotIndex    "ready", bool        "cancel"
-- Server -> client:
--   "request", userId, name     "state", table     "closed", reason

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Plots = require(script.Parent.Plots)

local Trade = {}

local MAX_OFFER = 8
local REQUEST_TIMEOUT = 25

local GREEN = Color3.fromRGB(110, 255, 130)
local RED = Color3.fromRGB(255, 90, 90)

local remote: RemoteEvent
local notify: (Player?, string, Color3?) -> () = function() end
local sessions: { [Player]: any } = {} -- player -> session
local requests: { [Player]: { [Player]: number } } = {} -- target -> { from -> time }

local function other(session, player: Player): Player
	return if session.a == player then session.b else session.a
end

local function offerList(session, player: Player)
	local list = {}
	for slot, item in session.offers[player] do
		table.insert(list, { slot = slot, id = item.id, mut = item.mut })
	end
	table.sort(list, function(x, y)
		return x.slot < y.slot
	end)
	return list
end

local function sendState(session)
	for _, p in { session.a, session.b } do
		local o = other(session, p)
		remote:FireClient(p, "state", {
			partner = o.DisplayName,
			partnerId = o.UserId,
			inventory = Plots.inventory(p),
			mine = offerList(session, p),
			theirs = offerList(session, o),
			myReady = session.ready[p] == true,
			theirReady = session.ready[o] == true,
			countdown = session.countdown,
		})
	end
end

local function close(session, reason: string)
	if sessions[session.a] == session then
		sessions[session.a] = nil
	end
	if sessions[session.b] == session then
		sessions[session.b] = nil
	end
	session.closed = true
	for _, p in { session.a, session.b } do
		if p.Parent then
			remote:FireClient(p, "closed", reason)
		end
	end
end

local function count(t): number
	local n = 0
	for _ in t do
		n += 1
	end
	return n
end

local function execute(session)
	local a, b = session.a, session.b
	-- Every offered item must still be exactly where it was
	for _, p in { a, b } do
		for slot, item in session.offers[p] do
			local id, mut = Plots.slotItem(p, slot)
			if id ~= item.id or mut ~= item.mut then
				close(session, "An item changed (sold or stolen) — trade cancelled.")
				return
			end
		end
	end
	local na, nb = count(session.offers[a]), count(session.offers[b])
	if Plots.freeSlotCount(a) + na < nb then
		close(session, a.DisplayName .. "'s room doesn't have enough space.")
		return
	end
	if Plots.freeSlotCount(b) + nb < na then
		close(session, b.DisplayName .. "'s room doesn't have enough space.")
		return
	end

	for slot in session.offers[a] do
		Plots.removeSlot(a, slot)
	end
	for slot in session.offers[b] do
		Plots.removeSlot(b, slot)
	end
	for _, item in session.offers[a] do
		Plots.addItem(b, item.id, item.mut)
	end
	for _, item in session.offers[b] do
		Plots.addItem(a, item.id, item.mut)
	end
	close(session, "done")
	notify(a, "🤝 Trade with " .. b.DisplayName .. " complete!", GREEN)
	notify(b, "🤝 Trade with " .. a.DisplayName .. " complete!", GREEN)
end

local function unready(session)
	session.ready = {}
	session.countdown = nil
	session.token = nil
end

local function maybeStart(session)
	if not (session.ready[session.a] and session.ready[session.b]) then
		return
	end
	if count(session.offers[session.a]) + count(session.offers[session.b]) == 0 then
		session.ready = {}
		return
	end
	local token = {}
	session.token = token
	task.spawn(function()
		for n = 3, 1, -1 do
			if session.token ~= token or session.closed then
				return
			end
			session.countdown = n
			sendState(session)
			task.wait(1)
		end
		if session.token == token and not session.closed then
			execute(session)
		end
	end)
end

local function onEvent(player: Player, action: any, arg1: any, arg2: any)
	if type(action) ~= "string" then
		return
	end

	if action == "request" then
		local target = if type(arg1) == "number" then Players:GetPlayerByUserId(arg1) else nil
		if not target or target == player then
			return
		end
		if sessions[player] then
			notify(player, "Finish your current trade first.", RED)
			return
		end
		if sessions[target] then
			notify(player, target.DisplayName .. " is already trading.", RED)
			return
		end
		requests[target] = requests[target] or {}
		local last = requests[target][player]
		if last and os.clock() - last < REQUEST_TIMEOUT then
			notify(player, "You already asked " .. target.DisplayName .. ". Wait for an answer!", RED)
			return
		end
		requests[target][player] = os.clock()
		remote:FireClient(target, "request", player.UserId, player.DisplayName)
		notify(player, "Trade request sent to " .. target.DisplayName .. "!", GREEN)

	elseif action == "respond" then
		local from = if type(arg1) == "number" then Players:GetPlayerByUserId(arg1) else nil
		local pending = requests[player]
		local sentAt = from and pending and pending[from]
		if pending and from then
			pending[from] = nil
		end
		if not from or not sentAt or os.clock() - sentAt > REQUEST_TIMEOUT then
			return
		end
		if arg2 ~= true then
			notify(from, player.DisplayName .. " declined your trade.", RED)
			return
		end
		if sessions[player] or sessions[from] then
			notify(player, "One of you is already trading.", RED)
			return
		end
		local session = { a = from, b = player, offers = { [from] = {}, [player] = {} }, ready = {} }
		sessions[from] = session
		sessions[player] = session
		sendState(session)

	elseif action == "offer" then
		local session = sessions[player]
		local slot = tonumber(arg1)
		if not session or not slot or session.countdown then
			return
		end
		local offers = session.offers[player]
		if offers[slot] then
			offers[slot] = nil
		else
			local id, mut = Plots.slotItem(player, slot)
			if not id then
				return
			end
			if count(offers) >= MAX_OFFER then
				notify(player, "You can offer up to " .. MAX_OFFER .. " items.", RED)
				return
			end
			offers[slot] = { id = id, mut = mut }
		end
		unready(session)
		sendState(session)

	elseif action == "ready" then
		local session = sessions[player]
		if not session then
			return
		end
		if arg1 == true then
			session.ready[player] = true
			sendState(session)
			maybeStart(session)
		else
			unready(session)
			sendState(session)
		end

	elseif action == "cancel" then
		local session = sessions[player]
		if session then
			close(session, player.DisplayName .. " cancelled the trade.")
		end
	end
end

function Trade.init(notifyFn)
	notify = notifyFn
	remote = Instance.new("RemoteEvent")
	remote.Name = "Trade"
	remote.Parent = ReplicatedStorage:WaitForChild("Remotes")
	remote.OnServerEvent:Connect(function(player, action, arg1, arg2)
		local ok, err = pcall(onEvent, player, action, arg1, arg2)
		if not ok then
			warn("[Trade] " .. tostring(err))
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		local session = sessions[player]
		if session then
			close(session, player.DisplayName .. " left the game.")
		end
		requests[player] = nil
		for _, list in requests do
			list[player] = nil
		end
	end)
end

-- Cancel trades when someone rebirths (their items are wiped).
function Trade.cancelFor(player: Player)
	local session = sessions[player]
	if session then
		close(session, "Trade cancelled.")
	end
end

return Trade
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
	local shine = Instance.new("UIGradient")
	shine.Rotation = 90
	shine.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(185, 185, 185))
	shine.Parent = b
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
cashFrame.Size = UDim2.fromOffset(170, 48)
cashFrame.BackgroundColor3 = DARK
cashFrame.BackgroundTransparency = 0.15
cashFrame.Parent = gui
corner(cashFrame, 12)
stroke(cashFrame, Color3.fromRGB(255, 210, 80), 2)
local cashGradient = Instance.new("UIGradient")
cashGradient.Rotation = 90
cashGradient.Color = ColorSequence.new(Color3.fromRGB(80, 60, 130), Color3.fromRGB(30, 22, 50))
cashGradient.Parent = cashFrame
local cashScale = Instance.new("UIScale")
cashScale.Parent = cashFrame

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
eventFrame.Position = UDim2.new(0.5, 0, 0, 62)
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

-- (The Panels script adds Shop / Index / Trade / Settings buttons to this list.)
local side = Instance.new("Frame")
side.Name = "Side"
side.BackgroundTransparency = 1
side.AnchorPoint = Vector2.new(0, 0.5)
side.Position = UDim2.new(0, 10, 0.5, 0)
side.Size = UDim2.fromOffset(120, 320)
side.Parent = gui
local sideLayout = Instance.new("UIListLayout")
sideLayout.Padding = UDim.new(0, 8)
sideLayout.SortOrder = Enum.SortOrder.LayoutOrder
sideLayout.Parent = side

local homeButton = button(side, "🏠 Home", Color3.fromRGB(80, 160, 255), { Size = UDim2.fromOffset(120, 42), LayoutOrder = 1 })
local rebirthButton = button(side, "♻ Rebirth", Color3.fromRGB(255, 150, 50), { Size = UDim2.fromOffset(120, 42), LayoutOrder = 2 })

-- Toasts ---------------------------------------------------------------------------------------

local toastHolder = Instance.new("Frame")
toastHolder.BackgroundTransparency = 1
toastHolder.AnchorPoint = Vector2.new(0.5, 0)
toastHolder.Position = UDim2.new(0.5, 0, 0, 128)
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
	if rebirths >= Config.MAX_REBIRTHS then
		panelInfo.Text = ("👑 MAX REBIRTH (%d/%d)!\nYou have %d furniture spots. Amazing!"):format(rebirths, Config.MAX_REBIRTHS, Config.slotCount(rebirths))
		return
	end
	panelInfo.Text = ("Rebirth %d/%d • Cost: %s\nIncome x%s + 1 more furniture spot\nYour cash and furniture will reset!"):format(rebirths + 1, Config.MAX_REBIRTHS, Config.money(cost), tostring(nextMult))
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

local lastCash = player:GetAttribute("Cash") or 0
local function refreshStats()
	local cash = player:GetAttribute("Cash") or 0
	cashLabel.Text = "💰 " .. Config.money(cash)
	if cash > lastCash then
		cashScale.Scale = 1.12
		TweenService:Create(cashScale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end
	lastCash = cash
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

-- Hide the Buy/Snipe prompt on furniture that's already walking to *your* room.
task.spawn(function()
	local conveyorFolder = workspace:WaitForChild("Conveyor")
	local function watchBuy(inst: Instance)
		if inst:IsA("ProximityPrompt") and inst:GetAttribute("PromptType") == "Buy" then
			local model = inst:FindFirstAncestorOfClass("Model")
			if not model then
				return
			end
			local function refresh()
				inst.Enabled = model:GetAttribute("BuyerId") ~= player.UserId
			end
			model:GetAttributeChangedSignal("BuyerId"):Connect(refresh)
			refresh()
		end
	end
	conveyorFolder.DescendantAdded:Connect(watchBuy)
	for _, d in conveyorFolder:GetDescendants() do
		watchBuy(d)
	end
end)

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

-- Sounds & effects ---------------------------------------------------------------------------------

local Debris = game:GetService("Debris")
local SoundService = game:GetService("SoundService")

local SOUNDS = {
	cash = { id = "rbxasset://sounds/electronicpingshort.wav", speed = 1.5, volume = 0.35 },
	buy = { id = "rbxasset://sounds/electronicpingshort.wav", speed = 1.1, volume = 0.6 },
	alarm = { id = "rbxasset://sounds/electronicpingshort.wav", speed = 0.55, volume = 0.9 },
	rebirth = { id = "rbxasset://sounds/electronicpingshort.wav", speed = 0.8, volume = 0.8 },
	bonk = { id = "rbxasset://sounds/swordslash.wav", speed = 1, volume = 0.8 },
}

local HttpService = game:GetService("HttpService")
local function setting(key: string): boolean
	local raw = player:GetAttribute("SettingsJson")
	if type(raw) ~= "string" then
		return true
	end
	local ok, s = pcall(function()
		return HttpService:JSONDecode(raw)
	end)
	return not (ok and type(s) == "table" and s[key] == false)
end

local function playSound(name: string)
	local info = SOUNDS[name]
	if not info or not setting("sfx") then
		return
	end
	local sound = Instance.new("Sound")
	sound.SoundId = info.id
	sound.PlaybackSpeed = info.speed
	sound.Volume = info.volume
	sound.Parent = SoundService
	sound:Play()
	Debris:AddItem(sound, 3)
end

local fxFolder = Instance.new("Folder")
fxFolder.Name = "LocalFx"
fxFolder.Parent = workspace

local function anchorAt(position: Vector3): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.new(0.2, 0.2, 0.2)
	p.Position = position
	p.Parent = fxFolder
	return p
end

local function floatingText(position: Vector3, text: string, color: Color3)
	local anchor = anchorAt(position + Vector3.new(0, 3, 0))
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(160, 44)
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.Parent = anchor
	local l = label(bb, {
		Size = UDim2.fromScale(1, 1),
		Text = text,
		TextColor3 = color,
	})
	local info = TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(anchor, info, { Position = anchor.Position + Vector3.new(0, 5, 0) }):Play()
	TweenService:Create(l, info, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	Debris:AddItem(anchor, 1.2)
end

local function burst(position: Vector3, color: Color3, count: number)
	local anchor = anchorAt(position + Vector3.new(0, 1, 0))
	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
	emitter.LightEmission = 0.8
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0) })
	emitter.Lifetime = NumberRange.new(0.6, 1.2)
	emitter.Speed = NumberRange.new(10, 22)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Acceleration = Vector3.new(0, -30, 0)
	emitter.Rate = 0
	emitter.Parent = anchor
	emitter:Emit(count)
	Debris:AddItem(anchor, 2)
end

local flash = Instance.new("Frame")
flash.Size = UDim2.fromScale(1, 1)
flash.BackgroundColor3 = Color3.fromRGB(255, 30, 60)
flash.BackgroundTransparency = 1
flash.ZIndex = 0
flash.Parent = gui

local function screenFlash(times: number)
	task.spawn(function()
		for _ = 1, times do
			flash.BackgroundTransparency = 0.6
			TweenService:Create(flash, TweenInfo.new(0.3), { BackgroundTransparency = 1 }):Play()
			task.wait(0.35)
		end
	end)
end

local function cameraShake()
	local camera = workspace.CurrentCamera
	task.spawn(function()
		for _ = 1, 6 do
			camera.CFrame *= CFrame.Angles(math.rad(math.random(-10, 10) / 10), math.rad(math.random(-10, 10) / 10), 0)
			RunService.RenderStepped:Wait()
		end
	end)
end

Remotes:WaitForChild("Fx").OnClientEvent:Connect(function(kind: string, a: any, b: any)
	if not setting("effects") then
		if kind == "cash" or kind == "buy" or kind == "bonk" or kind == "rebirth" then
			playSound(kind)
		elseif kind == "alarm" then
			playSound("alarm")
		end
		return
	end
	if kind == "cash" then
		playSound("cash")
		if typeof(a) == "number" and typeof(b) == "Vector3" then
			floatingText(b, "+" .. Config.money(a), Color3.fromRGB(120, 255, 140))
		end
	elseif kind == "buy" then
		playSound("buy")
		if typeof(a) == "Vector3" then
			local rarity = Config.Rarities[b or "Common"] or Config.Rarities.Common
			local color = if b == "Secret" then Color3.new(1, 1, 1) else rarity.color
			burst(a, color, 25 + Config.rarityIndex(b or "Common") * 10)
		end
	elseif kind == "bonk" then
		playSound("bonk")
		cameraShake()
		if typeof(a) == "Vector3" then
			burst(a, Color3.fromRGB(255, 230, 90), 18)
			floatingText(a, "BONK!", Color3.fromRGB(255, 230, 90))
		end
	elseif kind == "alarm" then
		screenFlash(3)
		task.spawn(function()
			for _ = 1, 3 do
				playSound("alarm")
				task.wait(0.35)
			end
		end)
	elseif kind == "rebirth" then
		playSound("rebirth")
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root then
			burst((root :: BasePart).Position, Color3.fromRGB(255, 180, 60), 80)
		end
	end
end)

-- Moving arrows on the conveyor (local only, so it's smooth and costs no network) ----------------

do
	local BELT_START, BELT_END, BELT_Y, SPACING = -168, 168, 1.02, 10
	local arrows = {}
	local colors = { Color3.fromRGB(255, 90, 210), Color3.fromRGB(90, 220, 255) }
	local count = math.floor((BELT_END - BELT_START) / SPACING)
	for i = 0, count - 1 do
		local parts = {}
		for _, s in { -1, 1 } do
			local arm = Instance.new("Part")
			arm.Anchored = true
			arm.CanCollide = false
			arm.CanQuery = false
			arm.CanTouch = false
			arm.Material = Enum.Material.Neon
			arm.Color = colors[i % 2 + 1]
			arm.Transparency = 0.3
			arm.Size = Vector3.new(0.7, 0.04, 5.6)
			arm.Parent = fxFolder
			local mid = Vector3.new(s * 2.4, 0, -1.4)
			local offset = CFrame.lookAt(mid, Vector3.new(s * 4.8, 0, -2.8))
			table.insert(parts, { part = arm, offset = offset })
		end
		table.insert(arrows, { z = BELT_START + i * SPACING, parts = parts })
	end
	RunService.RenderStepped:Connect(function(dt)
		for _, arrow in arrows do
			arrow.z += Config.BELT_SPEED * dt
			if arrow.z > BELT_END then
				arrow.z -= count * SPACING
			end
			local base = CFrame.new(0, BELT_Y, arrow.z)
			for _, p in arrow.parts do
				p.part.CFrame = base * p.offset
			end
		end
	end)
end

-- Legendary+ furniture slowly spins on its pedestal ----------------------------------------------

do
	local showcase: { [Model]: CFrame } = {}
	local function track(inst: Instance)
		if inst:IsA("Model") and inst:GetAttribute("Showcase") then
			-- Wait a moment so all of the model's parts have arrived.
			task.delay(0.2, function()
				if inst.Parent and inst.PrimaryPart then
					showcase[inst] = inst:GetPivot()
				end
			end)
		end
	end
	plotsFolder.DescendantAdded:Connect(track)
	for _, d in plotsFolder:GetDescendants() do
		track(d)
	end
	RunService.RenderStepped:Connect(function()
		local angle = os.clock() * 0.8
		for model, base in showcase do
			if model.Parent then
				model:PivotTo(base * CFrame.Angles(0, angle, 0))
			else
				showcase[model] = nil
			end
		end
	end)
end
]=])
make("LocalScript", "Panels", client, [=[
-- Furniture Heist — menus.
-- Shop (upgrades, lucky crates, game passes), Index, Trading, Settings,
-- music, the tutorial arrow, admin fly and big announcements.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local FONT = Enum.Font.FredokaOne
local DARK = Color3.fromRGB(30, 26, 45)
local DARK2 = Color3.fromRGB(48, 42, 70)
local GREEN = Color3.fromRGB(90, 200, 90)
local RED = Color3.fromRGB(210, 70, 80)
local GOLD = Color3.fromRGB(255, 200, 70)
local GREY = Color3.fromRGB(110, 110, 120)

local MUTATIONS = { "None", "Gold", "Diamond", "Rainbow", "Cosmic" }

-- Helpers ----------------------------------------------------------------------------

local function decode(attr: string, fallback: any): any
	local raw = player:GetAttribute(attr)
	if type(raw) ~= "string" then
		return fallback
	end
	local ok, result = pcall(function()
		return HttpService:JSONDecode(raw)
	end)
	return if ok and result ~= nil then result else fallback
end

local function setting(key: string): boolean
	local s = decode("SettingsJson", {})
	return s[key] ~= false
end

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
	pad.PaddingTop = UDim.new(0, 4)
	pad.PaddingBottom = UDim.new(0, 4)
	pad.PaddingLeft = UDim.new(0, 6)
	pad.PaddingRight = UDim.new(0, 6)
	pad.Parent = b
	b.Parent = parent
	return b
end

local function clear(frame: Instance)
	for _, c in frame:GetChildren() do
		if not c:IsA("UIListLayout") and not c:IsA("UIGridLayout") and not c:IsA("UIPadding") then
			c:Destroy()
		end
	end
end

local function scroller(parent: Instance, props: { [string]: any }): ScrollingFrame
	local s = Instance.new("ScrollingFrame")
	s.BackgroundTransparency = 1
	s.BorderSizePixel = 0
	s.ScrollBarThickness = 8
	s.CanvasSize = UDim2.new()
	s.AutomaticCanvasSize = Enum.AutomaticSize.Y
	s.ScrollingDirection = Enum.ScrollingDirection.Y
	for k, v in props do
		(s :: any)[k] = v
	end
	s.Parent = parent
	return s
end

local function list(parent: Instance, padding: number)
	local l = Instance.new("UIListLayout")
	l.Padding = UDim.new(0, padding)
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Parent = parent
	return l
end

local function row(parent: Instance, height: number, order: number): Frame
	local f = Instance.new("Frame")
	f.Size = UDim2.new(1, -12, 0, height)
	f.BackgroundColor3 = DARK2
	f.LayoutOrder = order
	corner(f, 10)
	f.Parent = parent
	return f
end

local function rarityColor(rarity: string): Color3
	return if rarity == "Secret" then Color3.new(1, 1, 1) else Config.Rarities[rarity].color
end

-- Screen + windows -------------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "FurnitureHeistMenus"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 5
gui.Parent = playerGui

local function toast(text: string, ok: boolean?)
	-- Reuse the server's toast style by asking the HUD: simplest is our own small popup.
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 1)
	f.Position = UDim2.new(0.5, 0, 1, -150)
	f.Size = UDim2.fromOffset(420, 40)
	f.BackgroundColor3 = DARK
	f.BackgroundTransparency = 0.1
	f.ZIndex = 20
	corner(f, 10)
	label(f, {
		Size = UDim2.new(1, -16, 1, -8),
		Position = UDim2.fromOffset(8, 4),
		Text = text,
		ZIndex = 21,
		TextColor3 = if ok == false then Color3.fromRGB(255, 110, 110) else Color3.fromRGB(130, 255, 140),
	})
	f.Parent = gui
	task.delay(2.2, function()
		f:Destroy()
	end)
end

local windows: { [string]: Frame } = {}
local renderers: { [string]: () -> () } = {}
local openName: string? = nil

local function makeWindow(name: string, title: string, accent: Color3): Frame
	local w = Instance.new("Frame")
	w.Name = name
	w.AnchorPoint = Vector2.new(0.5, 0.5)
	w.Position = UDim2.fromScale(0.5, 0.52)
	w.Size = UDim2.fromScale(0.92, 0.78)
	w.BackgroundColor3 = DARK
	w.Visible = false
	w.Parent = gui
	corner(w, 18)
	stroke(w, accent, 4)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(620, 440)
	limit.Parent = w

	label(w, {
		Size = UDim2.new(1, -80, 0, 40),
		Position = UDim2.fromOffset(16, 8),
		Text = title,
		TextColor3 = accent,
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	local close = button(w, "X", RED, {
		Size = UDim2.fromOffset(44, 40),
		Position = UDim2.new(1, -54, 0, 8),
	})
	close.Activated:Connect(function()
		w.Visible = false
		openName = nil
	end)

	local body = Instance.new("Frame")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.Position = UDim2.fromOffset(12, 56)
	body.Size = UDim2.new(1, -24, 1, -66)
	body.Parent = w

	windows[name] = w
	return w
end

local function openWindow(name: string)
	for n, w in windows do
		w.Visible = (n == name) and not (openName == name)
	end
	openName = if openName == name then nil else name
	if openName and renderers[name] then
		renderers[name]()
	end
end

local function rerender(name: string)
	if openName == name and renderers[name] then
		renderers[name]()
	end
end

-- Side buttons (added under the Home / Rebirth buttons) -----------------------------------------

local hud = playerGui:WaitForChild("FurnitureHeistHUD", 20)
local side = hud and hud:FindFirstChild("Side")
if not side then
	side = Instance.new("Frame")
	side.BackgroundTransparency = 1
	side.AnchorPoint = Vector2.new(0, 0.5)
	side.Position = UDim2.new(0, 10, 0.5, 0)
	side.Size = UDim2.fromOffset(120, 300)
	side.Parent = gui
	list(side, 8)
end
local function sideButton(text: string, color: Color3, order: number, name: string)
	local b = button(side :: Instance, text, color, { Size = UDim2.fromOffset(120, 42), LayoutOrder = order })
	b.Activated:Connect(function()
		openWindow(name)
	end)
	return b
end
sideButton("🛒 Shop", Color3.fromRGB(80, 200, 120), 10, "Shop")
sideButton("📖 Index", Color3.fromRGB(150, 110, 255), 11, "Index")
sideButton("🤝 Trade", Color3.fromRGB(255, 120, 180), 12, "Trade")
sideButton("⚙ Settings", Color3.fromRGB(120, 130, 150), 13, "Settings")

local ShopRemote = Remotes:WaitForChild("Shop") :: RemoteFunction
local TradeRemote = Remotes:WaitForChild("Trade") :: RemoteEvent

-- Crate opening popup -----------------------------------------------------------------------------

local function crateReveal(crateKey: string, itemId: string, mut: string)
	local crate = Config.Crates[crateKey]
	local pop = Instance.new("Frame")
	pop.AnchorPoint = Vector2.new(0.5, 0.5)
	pop.Position = UDim2.fromScale(0.5, 0.5)
	pop.Size = UDim2.fromOffset(340, 190)
	pop.BackgroundColor3 = DARK
	pop.ZIndex = 30
	pop.Parent = gui
	corner(pop, 18)
	stroke(pop, crate.color, 5)
	label(pop, { Size = UDim2.new(1, -20, 0, 36), Position = UDim2.fromOffset(10, 10), Text = "🎁 " .. crate.name, TextColor3 = crate.color, ZIndex = 31 })
	local name = label(pop, { Size = UDim2.new(1, -20, 0, 50), Position = UDim2.fromOffset(10, 60), Text = "...", ZIndex = 31 })
	local rar = label(pop, { Size = UDim2.new(1, -20, 0, 30), Position = UDim2.fromOffset(10, 115), Text = "", ZIndex = 31 })
	task.spawn(function()
		-- Spin through random furniture, then reveal
		for i = 1, 14 do
			local id = Config.ItemOrder[math.random(1, #Config.ItemOrder)]
			name.Text = Config.Items[id].name
			name.TextColor3 = rarityColor(Config.Items[id].rarity)
			task.wait(0.05 + i * 0.012)
		end
		local def = Config.Items[itemId]
		name.Text = Config.itemLabel(itemId, mut)
		name.TextColor3 = if mut ~= "None" then Config.Mutations[mut].color else rarityColor(def.rarity)
		rar.Text = string.upper(def.rarity) .. "  •  " .. Config.money(Config.itemIncome(itemId, mut)) .. "/s"
		rar.TextColor3 = rarityColor(def.rarity)
		pop.Size = UDim2.fromOffset(300, 170)
		TweenService:Create(pop, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Size = UDim2.fromOffset(360, 200) }):Play()
		task.wait(2.6)
		pop:Destroy()
	end)
end

-- Shop window ---------------------------------------------------------------------------------------

local shopWindow = makeWindow("Shop", "🛒 SHOP", Color3.fromRGB(110, 230, 140))
local shopTab = "Upgrades"
do
	local body = shopWindow:FindFirstChild("Body") :: Frame
	local tabs = Instance.new("Frame")
	tabs.BackgroundTransparency = 1
	tabs.Size = UDim2.new(1, 0, 0, 38)
	tabs.Parent = body
	local tl = Instance.new("UIListLayout")
	tl.FillDirection = Enum.FillDirection.Horizontal
	tl.Padding = UDim.new(0, 8)
	tl.Parent = tabs
	local content = scroller(body, { Position = UDim2.fromOffset(0, 46), Size = UDim2.new(1, 0, 1, -46) })
	list(content, 8)

	local tabButtons = {}
	for i, name in { "Upgrades", "Crates", "Passes" } do
		local icon = ({ Upgrades = "⬆ ", Crates = "🎁 ", Passes = "💎 " })[name]
		local b = button(tabs, icon .. name, DARK2, { Size = UDim2.new(0.32, -6, 1, 0), LayoutOrder = i })
		tabButtons[name] = b
		b.Activated:Connect(function()
			shopTab = name
			renderers.Shop()
		end)
	end

	local busy = false
	local function call(...)
		if busy then
			return false
		end
		busy = true
		local ok, msg, a, b = ShopRemote:InvokeServer(...)
		busy = false
		return ok, msg, a, b
	end

	renderers.Shop = function()
		for name, b in tabButtons do
			b.BackgroundColor3 = if name == shopTab then Color3.fromRGB(80, 170, 110) else DARK2
		end
		clear(content)
		local cash = player:GetAttribute("Cash") or 0

		if shopTab == "Upgrades" then
			local levels = decode("UpgradesJson", {})
			for i, key in Config.UpgradeOrder do
				local u = Config.Upgrades[key]
				local level = levels[key] or 0
				local r = row(content, 64, i)
				label(r, { Size = UDim2.new(0.6, -10, 0, 32), Position = UDim2.fromOffset(10, 4), Text = u.icon .. " " .. u.name .. "  (" .. level .. "/" .. u.max .. ")", TextXAlignment = Enum.TextXAlignment.Left })
				label(r, { Size = UDim2.new(0.6, -10, 0, 22), Position = UDim2.fromOffset(10, 36), Text = u.desc .. " per level", TextColor3 = Color3.fromRGB(200, 200, 220), TextXAlignment = Enum.TextXAlignment.Left })
				local maxed = level >= u.max
				local cost = if maxed then 0 else Config.upgradeCost(key, level)
				local b = button(r, if maxed then "MAX" else Config.money(cost), if maxed then GREY elseif cash >= cost then GREEN else RED, {
					Size = UDim2.new(0.38, -10, 0, 48),
					Position = UDim2.new(0.62, 0, 0, 8),
				})
				b.Activated:Connect(function()
					if maxed then
						return
					end
					local ok, msg = call("upgrade", key)
					if msg then
						toast(msg, ok)
					end
					task.wait(0.1)
					rerender("Shop")
				end)
			end

		elseif shopTab == "Crates" then
			local passes = decode("PassesJson", {})
			local lucky = table.find(passes, "LuckyCrates") ~= nil
			for i, key in Config.CrateOrder do
				local c = Config.Crates[key]
				local r = row(content, 84, i)
				stroke(r, c.color, 2)
				label(r, { Size = UDim2.new(0.6, -10, 0, 34), Position = UDim2.fromOffset(10, 4), Text = "🎁 " .. c.name, TextColor3 = c.color, TextXAlignment = Enum.TextXAlignment.Left })
				local odds = {}
				local total = 0
				for _, w in c.weights do
					total += w
				end
				for _, rarity in Config.RarityOrder do
					if c.weights[rarity] then
						table.insert(odds, rarity .. " " .. math.floor(c.weights[rarity] / total * 100 + 0.5) .. "%")
					end
				end
				label(r, {
					Size = UDim2.new(0.6, -10, 0, 40),
					Position = UDim2.fromOffset(10, 40),
					Text = table.concat(odds, " • ") .. (if lucky then "  🍀 LUCKY!" else ""),
					TextColor3 = Color3.fromRGB(210, 210, 230),
					TextWrapped = true,
					TextXAlignment = Enum.TextXAlignment.Left,
				})
				local b = button(r, "Open " .. Config.money(c.price), if cash >= c.price then GREEN else RED, {
					Size = UDim2.new(0.38, -10, 0, 56),
					Position = UDim2.new(0.62, 0, 0, 14),
				})
				b.Activated:Connect(function()
					local ok, msg, itemId, mut = call("crate", key)
					if ok and itemId then
						crateReveal(key, itemId, mut)
					elseif msg then
						toast(msg, false)
					end
					task.wait(0.1)
					rerender("Shop")
				end)
			end

		else -- Passes
			local owned = decode("PassesJson", {})
			for i, key in Config.GamePassOrder do
				local p = Config.GamePasses[key]
				local r = row(content, 64, i)
				label(r, { Size = UDim2.new(0.6, -10, 0, 32), Position = UDim2.fromOffset(10, 4), Text = p.icon .. " " .. p.name, TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left })
				label(r, { Size = UDim2.new(0.6, -10, 0, 22), Position = UDim2.fromOffset(10, 36), Text = p.desc, TextColor3 = Color3.fromRGB(200, 200, 220), TextXAlignment = Enum.TextXAlignment.Left })
				local has = table.find(owned, key) ~= nil
				local text = if has then "Owned ✓" elseif p.id == 0 then "Coming soon" else "Buy (Robux)"
				local b = button(r, text, if has then GREY elseif p.id == 0 then GREY else Color3.fromRGB(70, 170, 70), {
					Size = UDim2.new(0.38, -10, 0, 48),
					Position = UDim2.new(0.62, 0, 0, 8),
				})
				b.Activated:Connect(function()
					if not has and p.id ~= 0 then
						MarketplaceService:PromptGamePassPurchase(player, p.id)
					end
				end)
			end
		end
	end
	player:GetAttributeChangedSignal("UpgradesJson"):Connect(function()
		rerender("Shop")
	end)
	player:GetAttributeChangedSignal("PassesJson"):Connect(function()
		rerender("Shop")
	end)
end

-- Index window -----------------------------------------------------------------------------------------

local indexWindow = makeWindow("Index", "📖 INDEX", Color3.fromRGB(170, 130, 255))
do
	local body = indexWindow:FindFirstChild("Body") :: Frame
	local header = label(body, {
		Size = UDim2.new(1, 0, 0, 30),
		Text = "",
		TextColor3 = Color3.fromRGB(220, 210, 255),
	})
	local grid = scroller(body, { Position = UDim2.fromOffset(0, 36), Size = UDim2.new(1, 0, 1, -36) })
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromOffset(104, 92)
	layout.CellPadding = UDim2.fromOffset(8, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = grid

	renderers.Index = function()
		clear(grid)
		local found = {}
		for _, k in decode("IndexJson", {}) do
			found[k] = true
		end
		local items = 0
		local total = 0
		for i, id in Config.ItemOrder do
			local def = Config.Items[id]
			local any = false
			for _, m in MUTATIONS do
				if found[id .. "|" .. m] then
					any = true
					total += 1
				end
			end
			if any then
				items += 1
			end
			local cell = Instance.new("Frame")
			cell.BackgroundColor3 = if any then DARK2 else Color3.fromRGB(35, 35, 40)
			cell.LayoutOrder = i
			corner(cell, 10)
			stroke(cell, if any then rarityColor(def.rarity) else GREY, 2)
			cell.Parent = grid
			label(cell, {
				Size = UDim2.new(1, -8, 0, 36),
				Position = UDim2.fromOffset(4, 4),
				Text = if any then def.name else "???",
				TextWrapped = true,
				TextColor3 = if any then Color3.new(1, 1, 1) else GREY,
			})
			label(cell, {
				Size = UDim2.new(1, -8, 0, 18),
				Position = UDim2.fromOffset(4, 42),
				Text = if def.adminOnly then "🖥 ADMIN ONLY" elseif def.event then "⭐ " .. def.event else def.rarity,
				TextColor3 = rarityColor(def.rarity),
			})
			-- One dot per mutation: lit up when you've owned that version
			for j, m in MUTATIONS do
				local dot = Instance.new("Frame")
				dot.Size = UDim2.fromOffset(14, 14)
				dot.Position = UDim2.new(0, 6 + (j - 1) * 19, 1, -22)
				dot.BackgroundColor3 = if found[id .. "|" .. m] then (if m == "None" then Color3.fromRGB(230, 230, 230) else Config.Mutations[m].color) else Color3.fromRGB(60, 60, 70)
				corner(dot, 7)
				dot.Parent = cell
			end
		end
		local needed = 0
		local have = 0
		for _, id in Config.ItemOrder do
			if not Config.Items[id].adminOnly then
				needed += 1
				for _, m in MUTATIONS do
					if found[id .. "|" .. m] then
						have += 1
						break
					end
				end
			end
		end
		local bonus = if have >= needed then "  ✅ +25% income!" else "  (find them all for +25% income)"
		header.Text = ("Found %d / %d furniture • %d versions"):format(have, needed, total) .. bonus
	end
	player:GetAttributeChangedSignal("IndexJson"):Connect(function()
		rerender("Index")
	end)
end

-- Trade window -----------------------------------------------------------------------------------------

local tradeWindow = makeWindow("Trade", "🤝 TRADE", Color3.fromRGB(255, 130, 190))
local tradeState: any = nil
do
	local body = tradeWindow:FindFirstChild("Body") :: Frame

	local function itemButton(parent: Instance, item, order: number, selected: boolean, onClick: (() -> ())?)
		local def = Config.Items[item.id]
		local b = button(parent, Config.itemLabel(item.id, item.mut), if selected then Color3.fromRGB(70, 160, 90) else DARK2, {
			Size = UDim2.new(1, -10, 0, 36),
			LayoutOrder = order,
			TextColor3 = if item.mut ~= "None" then Config.Mutations[item.mut].color else rarityColor(def.rarity),
		})
		if onClick then
			b.Activated:Connect(onClick)
		else
			b.AutoButtonColor = false
		end
	end

	renderers.Trade = function()
		clear(body)
		if not tradeState then
			label(body, { Size = UDim2.new(1, 0, 0, 30), Text = "Pick a player to trade with:", TextColor3 = Color3.fromRGB(230, 220, 255) })
			local s = scroller(body, { Position = UDim2.fromOffset(0, 38), Size = UDim2.new(1, 0, 1, -38) })
			list(s, 6)
			local n = 0
			for _, p in Players:GetPlayers() do
				if p ~= player then
					n += 1
					local r = row(s, 48, n)
					label(r, { Size = UDim2.new(0.6, -10, 1, -12), Position = UDim2.fromOffset(10, 6), Text = p.DisplayName, TextXAlignment = Enum.TextXAlignment.Left })
					local b = button(r, "Send request", Color3.fromRGB(230, 100, 160), { Size = UDim2.new(0.38, -10, 1, -10), Position = UDim2.new(0.62, 0, 0, 5) })
					b.Activated:Connect(function()
						TradeRemote:FireServer("request", p.UserId)
					end)
				end
			end
			if n == 0 then
				label(s, { Size = UDim2.new(1, 0, 0, 30), Text = "Nobody else is here yet. Invite a friend!", TextColor3 = GREY })
			end
			return
		end

		local st = tradeState
		label(body, {
			Size = UDim2.new(1, 0, 0, 28),
			Text = if st.countdown then ("Trading in %d..."):format(st.countdown) else "Trading with " .. st.partner .. " — tap your items to offer them",
			TextColor3 = if st.countdown then GOLD else Color3.fromRGB(230, 220, 255),
		})

		-- Left: your room (tap to offer). Right: what they offer.
		local left = scroller(body, { Position = UDim2.fromOffset(0, 58), Size = UDim2.new(0.5, -6, 1, -120) })
		list(left, 4)
		local right = scroller(body, { Position = UDim2.new(0.5, 6, 0, 58), Size = UDim2.new(0.5, -6, 1, -120) })
		list(right, 4)
		label(body, { Size = UDim2.new(0.5, -6, 0, 24), Position = UDim2.fromOffset(0, 32), Text = "Your room" .. (if st.myReady then " ✅" else ""), TextColor3 = Color3.fromRGB(150, 255, 170) })
		label(body, { Size = UDim2.new(0.5, -6, 0, 24), Position = UDim2.new(0.5, 6, 0, 32), Text = st.partner .. " offers" .. (if st.theirReady then " ✅" else ""), TextColor3 = Color3.fromRGB(255, 180, 220) })

		local offered = {}
		for _, item in st.mine do
			offered[item.slot] = true
		end
		for i, item in st.inventory do
			itemButton(left, item, i, offered[item.slot] == true, function()
				TradeRemote:FireServer("offer", item.slot)
			end)
		end
		if #st.inventory == 0 then
			label(left, { Size = UDim2.new(1, 0, 0, 30), Text = "(your room is empty)", TextColor3 = GREY })
		end
		for i, item in st.theirs do
			itemButton(right, item, i, true, nil)
		end
		if #st.theirs == 0 then
			label(right, { Size = UDim2.new(1, 0, 0, 30), Text = "(nothing yet)", TextColor3 = GREY })
		end

		local ready = button(body, if st.myReady then "Not ready" else "✅ Ready", if st.myReady then Color3.fromRGB(200, 150, 60) else GREEN, {
			Size = UDim2.new(0.5, -6, 0, 50),
			Position = UDim2.new(0, 0, 1, -54),
		})
		ready.Activated:Connect(function()
			TradeRemote:FireServer("ready", not st.myReady)
		end)
		local cancel = button(body, "Cancel trade", RED, {
			Size = UDim2.new(0.5, -6, 0, 50),
			Position = UDim2.new(0.5, 6, 1, -54),
		})
		cancel.Activated:Connect(function()
			TradeRemote:FireServer("cancel")
		end)
	end

	-- Incoming request popup
	local function showRequest(fromId: number, fromName: string)
		local pop = Instance.new("Frame")
		pop.AnchorPoint = Vector2.new(1, 0)
		pop.Position = UDim2.new(1, -12, 0, 90)
		pop.Size = UDim2.fromOffset(280, 120)
		pop.BackgroundColor3 = DARK
		pop.ZIndex = 25
		pop.Parent = gui
		corner(pop, 14)
		stroke(pop, Color3.fromRGB(255, 130, 190), 3)
		label(pop, { Size = UDim2.new(1, -16, 0, 50), Position = UDim2.fromOffset(8, 6), Text = "🤝 " .. fromName .. " wants to trade!", TextWrapped = true, ZIndex = 26 })
		local yes = button(pop, "Accept", GREEN, { Size = UDim2.new(0.5, -12, 0, 44), Position = UDim2.new(0, 8, 1, -52), ZIndex = 26 })
		local no = button(pop, "No", RED, { Size = UDim2.new(0.5, -12, 0, 44), Position = UDim2.new(0.5, 4, 1, -52), ZIndex = 26 })
		yes.Activated:Connect(function()
			TradeRemote:FireServer("respond", fromId, true)
			pop:Destroy()
		end)
		no.Activated:Connect(function()
			TradeRemote:FireServer("respond", fromId, false)
			pop:Destroy()
		end)
		task.delay(20, function()
			if pop.Parent then
				pop:Destroy()
			end
		end)
	end

	TradeRemote.OnClientEvent:Connect(function(kind: string, a: any, b: any)
		if kind == "request" then
			showRequest(a, b)
		elseif kind == "state" then
			tradeState = a
			if openName ~= "Trade" then
				openWindow("Trade")
			else
				rerender("Trade")
			end
		elseif kind == "closed" then
			tradeState = nil
			if a ~= "done" then
				toast(tostring(a), false)
			end
			rerender("Trade")
		end
	end)
	Players.PlayerAdded:Connect(function()
		rerender("Trade")
	end)
	Players.PlayerRemoving:Connect(function()
		task.defer(rerender, "Trade")
	end)
end

-- Settings window + music ---------------------------------------------------------------------------

local music = Instance.new("Sound")
music.Name = "Music"
music.Volume = 0.35
music.Parent = SoundService
local songIndex = 0

local function playNextSong()
	if #Config.MUSIC == 0 or not setting("music") then
		music:Stop()
		return
	end
	songIndex = songIndex % #Config.MUSIC + 1
	local id = Config.MUSIC[songIndex]
	music.SoundId = if type(id) == "number" then "rbxassetid://" .. id else tostring(id)
	music:Play()
end
music.Ended:Connect(playNextSong)

local function updateMusic()
	if setting("music") then
		if not music.IsPlaying then
			playNextSong()
		end
	else
		music:Stop()
	end
end

-- Hide or show the floating name tags on furniture
local function applyLabels()
	local show = setting("labels")
	for _, folderName in { "Plots", "Conveyor" } do
		local f = workspace:FindFirstChild(folderName)
		if f then
			for _, d in f:GetDescendants() do
				if d:IsA("BillboardGui") and d.Name == "Label" then
					d.Enabled = show
				end
			end
		end
	end
end
workspace.DescendantAdded:Connect(function(d)
	if d:IsA("BillboardGui") and d.Name == "Label" and not setting("labels") then
		d.Enabled = false
	end
end)

local settingsWindow = makeWindow("Settings", "⚙ SETTINGS", Color3.fromRGB(170, 180, 200))
do
	local body = settingsWindow:FindFirstChild("Body") :: Frame
	local s = scroller(body, { Size = UDim2.fromScale(1, 1) })
	list(s, 8)
	local OPTIONS = {
		{ key = "music", name = "🎵 Music" },
		{ key = "sfx", name = "🔊 Sound effects" },
		{ key = "effects", name = "✨ Effects (sparkles, shake)" },
		{ key = "labels", name = "🏷 Furniture name tags" },
	}
	renderers.Settings = function()
		clear(s)
		for i, opt in OPTIONS do
			local r = row(s, 52, i)
			label(r, { Size = UDim2.new(0.62, -10, 1, -14), Position = UDim2.fromOffset(10, 7), Text = opt.name, TextXAlignment = Enum.TextXAlignment.Left })
			local on = setting(opt.key)
			local b = button(r, if on then "ON" else "OFF", if on then GREEN else RED, { Size = UDim2.new(0.36, -10, 1, -12), Position = UDim2.new(0.64, 0, 0, 6) })
			b.Activated:Connect(function()
				ShopRemote:InvokeServer("settings", opt.key, not on)
			end)
		end
		if #Config.MUSIC == 0 then
			label(s, { Size = UDim2.new(1, -12, 0, 26), LayoutOrder = 20, Text = "(No songs added yet — the owner can add them in Config.MUSIC)", TextColor3 = GREY })
		end
		local tut = button(s, if player:GetAttribute("TutorialDone") then "Tutorial finished ✓" else "Skip tutorial", DARK2, { Size = UDim2.new(1, -12, 0, 44), LayoutOrder = 30 })
		tut.Activated:Connect(function()
			ShopRemote:InvokeServer("skipTutorial")
		end)
	end
	player:GetAttributeChangedSignal("SettingsJson"):Connect(function()
		updateMusic()
		applyLabels()
		rerender("Settings")
	end)
	player:GetAttributeChangedSignal("TutorialDone"):Connect(function()
		rerender("Settings")
	end)
end
task.delay(3, function()
	updateMusic()
	applyLabels()
end)

-- Shop updates when cash changes (prices turn green when you can afford them)
do
	local last = 0
	player:GetAttributeChangedSignal("Cash"):Connect(function()
		if openName == "Shop" and os.clock() - last > 1 then
			last = os.clock()
			rerender("Shop")
		end
	end)
end

-- Tutorial --------------------------------------------------------------------------------------------

do
	local STEPS = {
		"Step 1/3: Buy furniture from the conveyor! 🛋",
		"Step 2/3: Walk over the green pad to collect your cash! 💵",
		"Step 3/3: Step on the red pad to lock your base! 🔒",
	}
	local banner = Instance.new("Frame")
	banner.AnchorPoint = Vector2.new(0.5, 1)
	banner.Position = UDim2.new(0.5, 0, 1, -16)
	banner.Size = UDim2.fromOffset(520, 52)
	banner.BackgroundColor3 = Color3.fromRGB(60, 120, 230)
	banner.Visible = false
	banner.Parent = gui
	corner(banner, 14)
	stroke(banner, Color3.new(1, 1, 1), 3)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(520, 52)
	limit.Parent = banner
	local text = label(banner, { Size = UDim2.new(1, -110, 1, -12), Position = UDim2.fromOffset(10, 6) })
	local skip = button(banner, "Skip", Color3.fromRGB(90, 90, 110), { Size = UDim2.fromOffset(84, 40), Position = UDim2.new(1, -92, 0, 6) })
	skip.Activated:Connect(function()
		ShopRemote:InvokeServer("skipTutorial")
	end)

	-- Bouncing arrow + glowing line to the target
	local marker = Instance.new("Part")
	marker.Anchored = true
	marker.CanCollide = false
	marker.CanQuery = false
	marker.CanTouch = false
	marker.Transparency = 1
	marker.Size = Vector3.new(1, 1, 1)
	local markerAttach = Instance.new("Attachment")
	markerAttach.Parent = marker
	local arrow = Instance.new("BillboardGui")
	arrow.Size = UDim2.fromOffset(70, 70)
	arrow.AlwaysOnTop = true
	arrow.Parent = marker
	label(arrow, { Size = UDim2.fromScale(1, 1), Text = "⬇", TextColor3 = Color3.fromRGB(255, 230, 80) })
	local beam = Instance.new("Beam")
	beam.Attachment1 = markerAttach
	beam.Color = ColorSequence.new(Color3.fromRGB(255, 230, 80))
	beam.Width0 = 0.6
	beam.Width1 = 0.6
	beam.FaceCamera = true
	beam.LightEmission = 1
	beam.Transparency = NumberSequence.new(0.3)
	beam.TextureSpeed = 2
	beam.Parent = marker
	local charAttach: Attachment? = nil

	RunService.RenderStepped:Connect(function()
		local step = player:GetAttribute("TutorialStep")
		local target = player:GetAttribute("TutorialTarget")
		if type(step) ~= "number" or not STEPS[step] then
			banner.Visible = false
			marker.Parent = nil
			return
		end
		banner.Visible = true
		text.Text = STEPS[step]
		if typeof(target) == "Vector3" then
			marker.Parent = workspace
			marker.Position = target + Vector3.new(0, 3 + math.abs(math.sin(os.clock() * 4)) * 1.5, 0)
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if root and (not charAttach or charAttach.Parent ~= root) then
				charAttach = Instance.new("Attachment")
				charAttach.Parent = root
			end
			beam.Attachment0 = charAttach
		else
			marker.Parent = nil
		end
	end)
end

-- Admin fly -----------------------------------------------------------------------------------------------

do
	local controls = nil
	pcall(function()
		local module = require(player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule", 5) :: ModuleScript) :: any
		controls = module:GetControls()
	end)
	local velocity: BodyVelocity? = nil
	local gyro: BodyGyro? = nil
	local SPEED = 70

	local function stopFly()
		if velocity then
			velocity:Destroy()
			velocity = nil
		end
		if gyro then
			gyro:Destroy()
			gyro = nil
		end
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.PlatformStand = false
		end
	end

	RunService.RenderStepped:Connect(function()
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not player:GetAttribute("AdminFly") or not root or not hum then
			if velocity then
				stopFly()
			end
			return
		end
		if not velocity or velocity.Parent ~= root then
			stopFly()
			velocity = Instance.new("BodyVelocity")
			velocity.MaxForce = Vector3.new(1e6, 1e6, 1e6)
			velocity.Velocity = Vector3.zero
			velocity.Parent = root
			gyro = Instance.new("BodyGyro")
			gyro.MaxTorque = Vector3.new(1e6, 1e6, 1e6)
			gyro.P = 3e4
			gyro.Parent = root
		end
		hum.PlatformStand = true
		local camera = workspace.CurrentCamera
		local move = if controls then controls:GetMoveVector() else Vector3.zero
		local dir = camera.CFrame:VectorToWorldSpace(move)
		if UserInputService:IsKeyDown(Enum.KeyCode.Space) or hum.Jump then
			dir += Vector3.new(0, 1, 0)
		end
		if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.Q) then
			dir -= Vector3.new(0, 1, 0)
		end
		;(velocity :: BodyVelocity).Velocity = if dir.Magnitude > 0.01 then dir.Unit * SPEED else Vector3.zero
		local look = camera.CFrame.LookVector
		;(gyro :: BodyGyro).CFrame = CFrame.lookAt(root.Position, root.Position + Vector3.new(look.X, 0, look.Z))
	end)
end

-- Announcements (/announce) ---------------------------------------------------------------------------

task.spawn(function()
	local remote = Remotes:WaitForChild("Announce", 30) :: RemoteEvent?
	if not remote then
		return
	end
	remote.OnClientEvent:Connect(function(text: string, from: string)
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0)
		f.Position = UDim2.new(0.5, 0, 0, 90)
		f.Size = UDim2.new(0.8, 0, 0, 100)
		f.BackgroundColor3 = Color3.fromRGB(200, 60, 90)
		f.ZIndex = 40
		f.Parent = gui
		corner(f, 16)
		stroke(f, Color3.new(1, 1, 1), 4)
		local limit = Instance.new("UISizeConstraint")
		limit.MaxSize = Vector2.new(700, 100)
		limit.Parent = f
		label(f, { Size = UDim2.new(1, -20, 0, 26), Position = UDim2.fromOffset(10, 6), Text = "📢 " .. tostring(from) .. " says:", TextColor3 = Color3.fromRGB(255, 230, 120), ZIndex = 41 })
		label(f, { Size = UDim2.new(1, -20, 0, 56), Position = UDim2.fromOffset(10, 36), Text = tostring(text), TextWrapped = true, ZIndex = 41 })
		task.delay(7, function()
			f:Destroy()
		end)
	end)
end)
]=])
print("✅ Furniture Heist updated! Press Play to try it, then File > Publish to Roblox.")
