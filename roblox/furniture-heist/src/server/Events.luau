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
		elseif ev.effect == "moneyrain" then
			for _ = 1, 2 do
				spawnCash()
			end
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
