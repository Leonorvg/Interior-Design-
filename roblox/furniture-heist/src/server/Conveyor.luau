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
