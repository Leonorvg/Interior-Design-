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

function Plots.freeSlotCount(player: Player): number
	local ps = owners[player]
	if not ps then
		return 0
	end
	local n = 0
	for i = 1, Config.SLOTS_PER_PLOT do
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
	fx(player, "buy", ps.plot.slots[index].pad.Position, Config.Items[itemId].rarity)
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
	setWalkSpeed(thief, Config.CARRY_WALKSPEED)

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
	fx(thief, "buy", tps.plot.slots[index].pad.Position, Config.Items[carry.itemId].rarity)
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
	fx(ps.player, "cash", amount, ps.plot.slots[index].collect.Position)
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

function Plots.init(plots, notifyFn, fxFn)
	plotList = plots
	notify = notifyFn
	fx = fxFn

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
