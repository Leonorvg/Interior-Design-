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
