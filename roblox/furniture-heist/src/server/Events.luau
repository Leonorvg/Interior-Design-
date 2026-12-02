--[[
	Server-wide "weather" events that boost mutations, luck or prices for a
	short time. Clients read workspace attributes to show a banner.
]]

local Lighting = game:GetService("Lighting")
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local Events = {}

local DEFAULT_MODS = { mutBoost = {}, luck = 1, priceMult = 1, spawnMult = 1 }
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
