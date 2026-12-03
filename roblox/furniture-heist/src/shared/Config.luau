--[[
	Tuning knobs and shared helpers. Used by both server and client.
]]

local Items = require(script.Parent.Items)

local Config = {}

Config.GAME_NAME = "Furniture Heist"
Config.DATASTORE_NAME = "FurnitureHeist_v1"

-- Who can use admin commands like /give 1m (the game's owner always can).
-- Add Roblox usernames in quotes, or user ID numbers, e.g. { "MyUsername", 12345678 }
Config.ADMINS = {}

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
Config.WALK_TO_ROOM_SPEED = 9 -- studs / second a bought item walks to its room (others can snipe it)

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
