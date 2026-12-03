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
			eventItem = current.item,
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

-- Diamond Dust: little ice flakes drift down
local function spawnSnow()
	for _ = 1, 4 do
		local flake = Instance.new("Part")
		flake.Shape = Enum.PartType.Ball
		flake.Size = Vector3.new(0.6, 0.6, 0.6)
		flake.Material = Enum.Material.Neon
		flake.Color = Color3.fromRGB(200, 240, 255)
		flake.Anchored = true
		flake.CanCollide = false
		flake.CanQuery = false
		flake.CanTouch = false
		local target = Vector3.new(math.random(-120, 120), 0, math.random(-170, 170))
		flake.Position = target + Vector3.new(0, 45, 0)
		flake.Parent = workspace
		TweenService:Create(flake, TweenInfo.new(4, Enum.EasingStyle.Linear), { Position = target }):Play()
		Debris:AddItem(flake, 4)
	end
end

-- Decorations ------------------------------------------------------------------------
-- Each event puts themed props along both sides of the walkway while it's on.

local decorFolder: Folder? = nil

local function dpart(size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.Parent = decorFolder
	return p
end

local function floatText(adornee: BasePart, text: string, color: Color3, size: number)
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromScale(size, size * 0.5)
	bb.LightInfluence = 0
	bb.MaxDistance = 200
	bb.Parent = adornee
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.Text = text
	label.TextColor3 = color
	label.TextStrokeTransparency = 0
	label.Parent = bb
end

local BALL = Enum.PartType.Ball
local NEON = Enum.Material.Neon
local RAINBOW = {
	Color3.fromRGB(255, 80, 80), Color3.fromRGB(255, 170, 60), Color3.fromRGB(255, 230, 80),
	Color3.fromRGB(90, 230, 110), Color3.fromRGB(80, 160, 255), Color3.fromRGB(180, 100, 255),
}

local function prop(kind: string, base: CFrame, i: number)
	local function up(y: number): CFrame
		return base * CFrame.new(0, y, 0)
	end
	if kind == "gold" then
		dpart(Vector3.new(1.6, 8, 1.6), up(4), Color3.fromRGB(255, 200, 50), Enum.Material.Foil)
		local orb = dpart(Vector3.new(2.4, 2.4, 2.4), up(9.2), Color3.fromRGB(255, 220, 90), NEON, BALL)
		local sparkles = Instance.new("Sparkles")
		sparkles.SparkleColor = Color3.fromRGB(255, 210, 60)
		sparkles.Parent = orb
	elseif kind == "disco" or kind == "rainbow" then
		dpart(Vector3.new(0.5, 10, 0.5), up(5), Color3.fromRGB(60, 60, 70), Enum.Material.Metal)
		local isDisco = kind == "disco"
		local ball = dpart(Vector3.new(3, 3, 3), up(11), if isDisco then Color3.fromRGB(230, 230, 240) else RAINBOW[i % #RAINBOW + 1], if isDisco then Enum.Material.Foil else NEON, BALL)
		local light = Instance.new("PointLight")
		light.Color = RAINBOW[i % #RAINBOW + 1]
		light.Range = 22
		light.Brightness = 3
		light.Parent = ball
		if not isDisco then
			for j, c in RAINBOW do
				dpart(Vector3.new(1, 1, 1), up(12.8 + j * 0.7) * CFrame.Angles(0, j, 0) * CFrame.new(1.4, 0, 0), c, NEON, BALL)
			end
		end
	elseif kind == "crystal" or kind == "ice" then
		local isCrystal = kind == "crystal"
		local color = if isCrystal then Color3.fromRGB(170, 90, 255) else Color3.fromRGB(170, 230, 255)
		local mat = if isCrystal then NEON else Enum.Material.Ice
		dpart(Vector3.new(1.6, 6, 1.6), up(3) * CFrame.Angles(0, 0, math.rad(8)), color, mat)
		dpart(Vector3.new(1.2, 4, 1.2), up(2) * CFrame.new(1.4, 0, 0.5) * CFrame.Angles(0, 0, math.rad(-20)), color, mat)
		dpart(Vector3.new(1, 3, 1), up(1.5) * CFrame.new(-1.3, 0, -0.4) * CFrame.Angles(math.rad(15), 0, math.rad(22)), color, mat)
		if isCrystal then
			local fire = Instance.new("Fire")
			fire.Color = Color3.fromRGB(170, 90, 255)
			fire.SecondaryColor = Color3.fromRGB(80, 200, 255)
			fire.Parent = dpart(Vector3.new(1, 1, 1), up(6.5), color, NEON, BALL)
		end
	elseif kind == "clover" then
		dpart(Vector3.new(0.6, 6, 0.6), up(3), Color3.fromRGB(60, 140, 60), Enum.Material.Grass)
		for _, o in { Vector3.new(-1.2, 0, 0), Vector3.new(1.2, 0, 0), Vector3.new(0, 1.2, 0), Vector3.new(0, -1.2, 0) } do
			dpart(Vector3.new(2.4, 2.4, 0.6), up(7.5) * CFrame.new(o), Color3.fromRGB(90, 220, 100), Enum.Material.Grass, BALL)
		end
	elseif kind == "money" then
		for j = 0, 3 do
			dpart(Vector3.new(3, 0.8, 1.6), up(0.4 + j * 0.8) * CFrame.Angles(0, j * 0.4, 0), Color3.fromRGB(90, 210, 110), NEON)
		end
		floatText(dpart(Vector3.new(1, 1, 1), up(5), Color3.fromRGB(90, 210, 110), NEON, BALL), "💵", Color3.new(1, 1, 1), 4)
	elseif kind == "2x" or kind == "sale" then
		dpart(Vector3.new(0.5, 8, 0.5), up(4), Color3.fromRGB(60, 60, 70), Enum.Material.Metal)
		local board = dpart(Vector3.new(1, 1, 1), up(9), Color3.new(1, 1, 1), NEON, BALL)
		board.Transparency = 1
		local isCash = kind == "2x"
		floatText(board, if isCash then "💰 2X CASH" else "🏷 SALE -40%", if isCash then Color3.fromRGB(255, 230, 90) else Color3.fromRGB(255, 90, 90), 10)
	elseif kind == "speed" then
		for j = 0, 2 do
			local arrowBase = up(0.25) * CFrame.new(0, 0, j * 4 - 4)
			dpart(Vector3.new(0.8, 0.2, 4), arrowBase * CFrame.new(-1.2, 0, 0) * CFrame.Angles(0, math.rad(-35), 0), Color3.fromRGB(90, 220, 255), NEON)
			dpart(Vector3.new(0.8, 0.2, 4), arrowBase * CFrame.new(1.2, 0, 0) * CFrame.Angles(0, math.rad(35), 0), Color3.fromRGB(90, 220, 255), NEON)
		end
	elseif kind == "storm" then
		for j, o in { Vector3.new(-3, 0, 0), Vector3.new(0, 1, 0), Vector3.new(3, 0, 0), Vector3.new(0, -0.5, 2) } do
			local g = 60 + j * 8
			dpart(Vector3.new(6, 6, 6), up(24) * CFrame.new(o), Color3.fromRGB(g, g, g + 15), Enum.Material.SmoothPlastic, BALL)
		end
		dpart(Vector3.new(0.5, 8, 0.3), up(17) * CFrame.Angles(0, 0, math.rad(20)), Color3.fromRGB(255, 240, 90), NEON)
		dpart(Vector3.new(0.5, 6, 0.3), up(11) * CFrame.new(1.2, 0, 0) * CFrame.Angles(0, 0, math.rad(-25)), Color3.fromRGB(255, 240, 90), NEON)
	end
end

local function clearDecor()
	if decorFolder then
		decorFolder:Destroy()
		decorFolder = nil
	end
end

local function buildDecor(kind: string?)
	clearDecor()
	if not kind then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "EventDecor"
	folder.Parent = workspace
	decorFolder = folder
	local i = 0
	for _, x in { -21, 21 } do
		for _, z in { -140, -95, -50, 50, 95, 140 } do
			i += 1
			local ok, err = pcall(prop, kind, CFrame.new(x, 0, z), i)
			if not ok then
				warn("[Events] decor: " .. tostring(err))
			end
		end
	end
end

-- Big sign under the FURNITURE HEIST title: countdown to the next event.
local signLabels: { TextLabel } = {}
local nextEventAt = 0

local function buildSign()
	local board = Instance.new("Part")
	board.Name = "EventTimerSign"
	board.Anchored = true
	board.CanCollide = false
	board.Size = Vector3.new(24, 4.5, 1)
	board.CFrame = CFrame.new(0, 17.5, 0)
	board.Color = Color3.fromRGB(35, 25, 60)
	board.Material = Enum.Material.SmoothPlastic
	board.Parent = workspace:FindFirstChild("Map") or workspace
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 30
		gui.LightInfluence = 0
		gui.Parent = board
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.FredokaOne
		label.TextScaled = true
		label.TextColor3 = Color3.fromRGB(255, 230, 120)
		label.TextStrokeTransparency = 0
		label.Text = "⏰ NEXT EVENT SOON"
		label.Parent = gui
		table.insert(signLabels, label)
	end
end

local function clock(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	local h, m, sec = seconds // 3600, (seconds // 60) % 60, seconds % 60
	if h > 0 then
		return ("%d:%02d:%02d"):format(h, m, sec)
	end
	return ("%d:%02d"):format(m, sec)
end

local function updateSign()
	local t = workspace:GetServerTimeNow()
	local text, color
	if current then
		local endsAt = workspace:GetAttribute("EventEndsAt") or t
		text = "🌟 " .. string.upper(current.name) .. " — " .. clock(endsAt - t) .. " left"
		color = current.color
	else
		text = "⏰ NEXT EVENT IN " .. clock(nextEventAt - t)
		color = Color3.fromRGB(255, 230, 120)
	end
	for _, label in signLabels do
		label.Text = text
		label.TextColor3 = color
	end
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
	local itemText = if ev.item and Config.Items[ev.item] then " Look out for the " .. Config.Items[ev.item].name .. "!" else ""
	notify(nil, "🌟 " .. string.upper(ev.name) .. "! " .. ev.description .. itemText, ev.color)
	buildDecor(ev.decor)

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
		elseif ev.effect == "snow" then
			spawnSnow()
		end
		task.wait(0.4)
	end

	if activeToken == token then
		activeToken = nil
		current = nil
		restoreLighting()
		clearDecor()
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
	local ok, err = pcall(buildSign)
	if not ok then
		warn("[Events] sign: " .. tostring(err))
	end

	-- One event every EVENT_MIN_GAP..EVENT_MAX_GAP seconds (2 hours by default)
	task.spawn(function()
		while true do
			nextEventAt = workspace:GetServerTimeNow() + math.random(Config.EVENT_MIN_GAP, Config.EVENT_MAX_GAP)
			workspace:SetAttribute("NextEventAt", nextEventAt)
			while workspace:GetServerTimeNow() < nextEventAt do
				task.wait(1)
			end
			if not current then
				Events.trigger(nil)
			end
			task.wait(1)
			while current do
				task.wait(1)
			end
		end
	end)

	task.spawn(function()
		while true do
			pcall(updateSign)
			task.wait(1)
		end
	end)
end

return Events
