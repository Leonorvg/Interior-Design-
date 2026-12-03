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
