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
