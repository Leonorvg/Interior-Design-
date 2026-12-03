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
