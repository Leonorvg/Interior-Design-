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
