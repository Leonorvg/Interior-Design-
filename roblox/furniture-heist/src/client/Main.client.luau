--[[
	Furniture Heist — client HUD.
	Cash/income display, event banner, carry warning, toasts, rebirth panel,
	prompt filtering (Sell on your items, Steal on others'), rainbow animation.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local CollectionService = game:GetService("CollectionService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local FONT = Enum.Font.FredokaOne
local DARK = Color3.fromRGB(30, 26, 45)

-- UI helpers -------------------------------------------------------------------------

local function corner(parent: Instance, radius: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or 12)
	c.Parent = parent
end

local function stroke(parent: Instance, color: Color3?, thickness: number?)
	local s = Instance.new("UIStroke")
	s.Color = color or Color3.new(0, 0, 0)
	s.Thickness = thickness or 3
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
end

local function label(parent: Instance, props: { [string]: any }): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = FONT
	l.TextScaled = true
	l.TextColor3 = Color3.new(1, 1, 1)
	l.TextStrokeTransparency = 0
	for k, v in props do
		(l :: any)[k] = v
	end
	l.Parent = parent
	return l
end

local function button(parent: Instance, text: string, color: Color3, props: { [string]: any }): TextButton
	local b = Instance.new("TextButton")
	b.Font = FONT
	b.TextScaled = true
	b.Text = text
	b.TextColor3 = Color3.new(1, 1, 1)
	b.TextStrokeTransparency = 0
	b.BackgroundColor3 = color
	b.AutoButtonColor = true
	for k, v in props do
		(b :: any)[k] = v
	end
	corner(b)
	stroke(b)
	local shine = Instance.new("UIGradient")
	shine.Rotation = 90
	shine.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(185, 185, 185))
	shine.Parent = b
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 6)
	pad.PaddingBottom = UDim.new(0, 6)
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 8)
	pad.Parent = b
	b.Parent = parent
	return b
end

local gui = Instance.new("ScreenGui")
gui.Name = "FurnitureHeistHUD"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = playerGui

-- Cash panel ---------------------------------------------------------------------------

local cashFrame = Instance.new("Frame")
cashFrame.AnchorPoint = Vector2.new(0.5, 0)
cashFrame.Position = UDim2.new(0.5, 0, 0, 8)
cashFrame.Size = UDim2.fromOffset(170, 48)
cashFrame.BackgroundColor3 = DARK
cashFrame.BackgroundTransparency = 0.15
cashFrame.Parent = gui
corner(cashFrame, 12)
stroke(cashFrame, Color3.fromRGB(255, 210, 80), 2)
local cashGradient = Instance.new("UIGradient")
cashGradient.Rotation = 90
cashGradient.Color = ColorSequence.new(Color3.fromRGB(80, 60, 130), Color3.fromRGB(30, 22, 50))
cashGradient.Parent = cashFrame
local cashScale = Instance.new("UIScale")
cashScale.Parent = cashFrame

local cashLabel = label(cashFrame, {
	Size = UDim2.new(1, -16, 0.62, 0),
	Position = UDim2.fromOffset(8, 4),
	TextColor3 = Color3.fromRGB(255, 225, 90),
	Text = "$0",
})
local rateLabel = label(cashFrame, {
	Size = UDim2.new(1, -16, 0.3, 0),
	Position = UDim2.new(0, 8, 0.64, 0),
	TextColor3 = Color3.fromRGB(120, 255, 140),
	Text = "+$0/s",
})

-- Event banner ---------------------------------------------------------------------------

local eventFrame = Instance.new("Frame")
eventFrame.AnchorPoint = Vector2.new(0.5, 0)
eventFrame.Position = UDim2.new(0.5, 0, 0, 62)
eventFrame.Size = UDim2.fromOffset(420, 58)
eventFrame.BackgroundColor3 = DARK
eventFrame.BackgroundTransparency = 0.1
eventFrame.Visible = false
eventFrame.Parent = gui
corner(eventFrame, 14)
local eventStroke = Instance.new("UIStroke")
eventStroke.Thickness = 3
eventStroke.Parent = eventFrame

local eventTitle = label(eventFrame, {
	Size = UDim2.new(1, -16, 0.55, 0),
	Position = UDim2.fromOffset(8, 3),
})
local eventDesc = label(eventFrame, {
	Size = UDim2.new(1, -16, 0.38, 0),
	Position = UDim2.new(0, 8, 0.58, 0),
	TextColor3 = Color3.fromRGB(230, 230, 230),
})

-- Carry warning ------------------------------------------------------------------------------

local carryFrame = Instance.new("Frame")
carryFrame.AnchorPoint = Vector2.new(0.5, 1)
carryFrame.Position = UDim2.new(0.5, 0, 1, -110)
carryFrame.Size = UDim2.fromOffset(460, 50)
carryFrame.BackgroundColor3 = Color3.fromRGB(200, 40, 70)
carryFrame.Visible = false
carryFrame.Parent = gui
corner(carryFrame, 14)
stroke(carryFrame)
local carryLabel = label(carryFrame, {
	Size = UDim2.new(1, -16, 1, -10),
	Position = UDim2.fromOffset(8, 5),
})

-- Side buttons --------------------------------------------------------------------------------

-- (The Panels script adds Shop / Index / Trade / Settings buttons to this list.)
local side = Instance.new("Frame")
side.Name = "Side"
side.BackgroundTransparency = 1
side.AnchorPoint = Vector2.new(0, 0.5)
side.Position = UDim2.new(0, 10, 0.5, 0)
side.Size = UDim2.fromOffset(120, 320)
side.Parent = gui
local sideLayout = Instance.new("UIListLayout")
sideLayout.Padding = UDim.new(0, 8)
sideLayout.SortOrder = Enum.SortOrder.LayoutOrder
sideLayout.Parent = side

local homeButton = button(side, "🏠 Home", Color3.fromRGB(80, 160, 255), { Size = UDim2.fromOffset(120, 42), LayoutOrder = 1 })
local rebirthButton = button(side, "♻ Rebirth", Color3.fromRGB(255, 150, 50), { Size = UDim2.fromOffset(120, 42), LayoutOrder = 2 })

-- Toasts ---------------------------------------------------------------------------------------

local toastHolder = Instance.new("Frame")
toastHolder.BackgroundTransparency = 1
toastHolder.AnchorPoint = Vector2.new(0.5, 0)
toastHolder.Position = UDim2.new(0.5, 0, 0, 128)
toastHolder.Size = UDim2.fromOffset(520, 220)
toastHolder.Parent = gui
local toastLayout = Instance.new("UIListLayout")
toastLayout.Padding = UDim.new(0, 6)
toastLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
toastLayout.SortOrder = Enum.SortOrder.LayoutOrder
toastLayout.Parent = toastHolder

local toastCount = 0
local function toast(text: string, color: Color3?)
	toastCount += 1
	local frame = Instance.new("Frame")
	frame.Size = UDim2.new(1, 0, 0, 36)
	frame.BackgroundColor3 = DARK
	frame.BackgroundTransparency = 0.2
	frame.LayoutOrder = toastCount
	corner(frame, 10)
	local line = label(frame, {
		Size = UDim2.new(1, -16, 1, -8),
		Position = UDim2.fromOffset(8, 4),
		Text = text,
		TextColor3 = color or Color3.new(1, 1, 1),
	})
	frame.Parent = toastHolder

	local children = toastHolder:GetChildren()
	local frames = {}
	for _, c in children do
		if c:IsA("Frame") then
			table.insert(frames, c)
		end
	end
	if #frames > 5 then
		table.sort(frames, function(a, b)
			return a.LayoutOrder < b.LayoutOrder
		end)
		frames[1]:Destroy()
	end

	task.delay(3.5, function()
		if frame.Parent then
			local info = TweenInfo.new(0.4)
			TweenService:Create(frame, info, { BackgroundTransparency = 1 }):Play()
			TweenService:Create(line, info, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
			task.wait(0.45)
			frame:Destroy()
		end
	end)
end

Remotes:WaitForChild("Notify").OnClientEvent:Connect(toast)

-- Rebirth panel --------------------------------------------------------------------------------

local panel = Instance.new("Frame")
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.fromScale(0.5, 0.5)
panel.Size = UDim2.fromOffset(380, 250)
panel.BackgroundColor3 = DARK
panel.Visible = false
panel.Parent = gui
corner(panel, 18)
stroke(panel, Color3.fromRGB(255, 150, 50), 4)

label(panel, {
	Size = UDim2.new(1, -24, 0, 44),
	Position = UDim2.fromOffset(12, 10),
	Text = "♻ REBIRTH",
	TextColor3 = Color3.fromRGB(255, 180, 80),
})
local panelInfo = label(panel, {
	Size = UDim2.new(1, -32, 0, 100),
	Position = UDim2.fromOffset(16, 60),
	TextScaled = true,
	TextWrapped = true,
})
local confirmButton = button(panel, "Rebirth!", Color3.fromRGB(90, 200, 90), {
	Size = UDim2.fromOffset(160, 50),
	Position = UDim2.new(0, 20, 1, -70),
})
local closeButton = button(panel, "Close", Color3.fromRGB(200, 70, 80), {
	Size = UDim2.fromOffset(160, 50),
	Position = UDim2.new(1, -180, 1, -70),
})

local function refreshPanel()
	local rebirths = player:GetAttribute("Rebirths") or 0
	local cost = player:GetAttribute("RebirthCost") or Config.rebirthCost(rebirths)
	local nextMult = Config.multiplier(rebirths + 1)
	if rebirths >= Config.MAX_REBIRTHS then
		panelInfo.Text = ("👑 MAX REBIRTH (%d/%d)!\nYou have %d furniture spots. Amazing!"):format(rebirths, Config.MAX_REBIRTHS, Config.slotCount(rebirths))
		return
	end
	panelInfo.Text = ("Rebirth %d/%d • Cost: %s\nIncome x%s + 1 more furniture spot\nYour cash and furniture will reset!"):format(rebirths + 1, Config.MAX_REBIRTHS, Config.money(cost), tostring(nextMult))
end

rebirthButton.Activated:Connect(function()
	refreshPanel()
	panel.Visible = not panel.Visible
end)
closeButton.Activated:Connect(function()
	panel.Visible = false
end)
local rebirthBusy = false
confirmButton.Activated:Connect(function()
	if rebirthBusy then
		return
	end
	rebirthBusy = true
	local ok, message = Remotes:WaitForChild("Rebirth"):InvokeServer()
	rebirthBusy = false
	toast(message or "", if ok then Color3.fromRGB(110, 255, 130) else Color3.fromRGB(255, 90, 90))
	if ok then
		panel.Visible = false
	end
end)

homeButton.Activated:Connect(function()
	Remotes:WaitForChild("GoHome"):FireServer()
end)

-- Stat updates ----------------------------------------------------------------------------------

local lastCash = player:GetAttribute("Cash") or 0
local function refreshStats()
	local cash = player:GetAttribute("Cash") or 0
	cashLabel.Text = "💰 " .. Config.money(cash)
	if cash > lastCash then
		cashScale.Scale = 1.12
		TweenService:Create(cashScale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end
	lastCash = cash
	local mult = player:GetAttribute("Multiplier") or 1
	local rate = Config.money(player:GetAttribute("IncomeRate") or 0) .. "/s"
	rateLabel.Text = if mult > 1 then ("+%s  (x%s)"):format(rate, tostring(mult)) else "+" .. rate
	if panel.Visible then
		refreshPanel()
	end
end

local function refreshCarry()
	local carrying = player:GetAttribute("Carrying")
	carryFrame.Visible = carrying ~= nil
	if carrying then
		carryLabel.Text = "🏃 Carrying " .. carrying .. " — get back to your base!"
	end
end

for _, attr in { "Cash", "IncomeRate", "Multiplier", "Rebirths", "RebirthCost" } do
	player:GetAttributeChangedSignal(attr):Connect(refreshStats)
end
player:GetAttributeChangedSignal("Carrying"):Connect(refreshCarry)
refreshStats()
refreshCarry()

-- Prompt filtering -------------------------------------------------------------------------------
-- The server creates both a Sell and a Steal prompt on every placed item and
-- validates everything; here we only hide the one that doesn't apply to you.

local plotsFolder = workspace:WaitForChild("Plots")
local stealPrompts: { [ProximityPrompt]: boolean } = {}

local function refreshPrompt(prompt: ProximityPrompt)
	local kind = prompt:GetAttribute("PromptType")
	if kind ~= "Steal" and kind ~= "Sell" then
		return
	end
	local model = prompt:FindFirstAncestorOfClass("Model")
	if not model then
		return
	end
	local mine = model:GetAttribute("OwnerUserId") == player.UserId
	if kind == "Sell" then
		prompt.Enabled = mine
	else
		local plot = plotsFolder:FindFirstChild(model:GetAttribute("PlotId") or "")
		local locked = plot and plot:GetAttribute("Locked")
		prompt.Enabled = not mine and not locked and player:GetAttribute("Carrying") == nil
	end
end

local function refreshAllSteal()
	for prompt in stealPrompts do
		if prompt.Parent then
			refreshPrompt(prompt)
		else
			stealPrompts[prompt] = nil
		end
	end
end

local function watchPrompt(inst: Instance)
	if inst:IsA("ProximityPrompt") then
		if inst:GetAttribute("PromptType") == "Steal" then
			stealPrompts[inst] = true
			inst.AncestryChanged:Connect(function(_, parent)
				if parent == nil then
					stealPrompts[inst] = nil
				end
			end)
		end
		refreshPrompt(inst)
	end
end

plotsFolder.DescendantAdded:Connect(watchPrompt)
for _, d in plotsFolder:GetDescendants() do
	watchPrompt(d)
end

local function watchPlot(plot: Instance)
	plot:GetAttributeChangedSignal("Locked"):Connect(refreshAllSteal)
end
plotsFolder.ChildAdded:Connect(watchPlot)
for _, plot in plotsFolder:GetChildren() do
	watchPlot(plot)
end
player:GetAttributeChangedSignal("Carrying"):Connect(refreshAllSteal)

-- Hide the Buy/Snipe prompt on furniture that's already walking to *your* room.
task.spawn(function()
	local conveyorFolder = workspace:WaitForChild("Conveyor")
	local function watchBuy(inst: Instance)
		if inst:IsA("ProximityPrompt") and inst:GetAttribute("PromptType") == "Buy" then
			local model = inst:FindFirstAncestorOfClass("Model")
			if not model then
				return
			end
			local function refresh()
				inst.Enabled = model:GetAttribute("BuyerId") ~= player.UserId
			end
			model:GetAttributeChangedSignal("BuyerId"):Connect(refresh)
			refresh()
		end
	end
	conveyorFolder.DescendantAdded:Connect(watchBuy)
	for _, d in conveyorFolder:GetDescendants() do
		watchBuy(d)
	end
end)

-- Event banner + rainbow animation ---------------------------------------------------------------

local rainbowParts: { [Model]: { BasePart } } = {}

local function addRainbow(model: Instance)
	if not model:IsA("Model") then
		return
	end
	local parts = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "Root" then
			table.insert(parts, d)
		end
	end
	rainbowParts[model] = parts
end

CollectionService:GetInstanceAddedSignal("RainbowItem"):Connect(addRainbow)
CollectionService:GetInstanceRemovedSignal("RainbowItem"):Connect(function(model)
	rainbowParts[model :: Model] = nil
end)
for _, model in CollectionService:GetTagged("RainbowItem") do
	addRainbow(model)
end

local bannerAccum = 0
RunService.RenderStepped:Connect(function(dt)
	local t = os.clock()
	for model, parts in rainbowParts do
		if not model.Parent then
			rainbowParts[model] = nil
		else
			for i, part in parts do
				part.Color = Color3.fromHSV((t * 0.35 + i * 0.08) % 1, 0.75, 1)
			end
		end
	end

	bannerAccum += dt
	if bannerAccum < 0.2 then
		return
	end
	bannerAccum = 0

	local eventName = workspace:GetAttribute("ActiveEvent")
	if eventName then
		local color = workspace:GetAttribute("EventColor") or Color3.new(1, 1, 1)
		local endsAt = workspace:GetAttribute("EventEndsAt") or 0
		local remaining = math.max(0, math.floor(endsAt - workspace:GetServerTimeNow()))
		eventFrame.Visible = true
		eventStroke.Color = color
		eventTitle.TextColor3 = color
		eventTitle.Text = ("🌟 %s — %d:%02d"):format(string.upper(eventName), remaining // 60, remaining % 60)
		eventDesc.Text = workspace:GetAttribute("EventDescription") or ""
	else
		eventFrame.Visible = false
	end
end)

-- Sounds & effects ---------------------------------------------------------------------------------

local Debris = game:GetService("Debris")
local SoundService = game:GetService("SoundService")

local SOUNDS = {
	cash = { id = "rbxasset://sounds/electronicpingshort.wav", speed = 1.5, volume = 0.35 },
	buy = { id = "rbxasset://sounds/electronicpingshort.wav", speed = 1.1, volume = 0.6 },
	alarm = { id = "rbxasset://sounds/electronicpingshort.wav", speed = 0.55, volume = 0.9 },
	rebirth = { id = "rbxasset://sounds/electronicpingshort.wav", speed = 0.8, volume = 0.8 },
	bonk = { id = "rbxasset://sounds/swordslash.wav", speed = 1, volume = 0.8 },
}

local HttpService = game:GetService("HttpService")
local function setting(key: string): boolean
	local raw = player:GetAttribute("SettingsJson")
	if type(raw) ~= "string" then
		return true
	end
	local ok, s = pcall(function()
		return HttpService:JSONDecode(raw)
	end)
	return not (ok and type(s) == "table" and s[key] == false)
end

local function playSound(name: string)
	local info = SOUNDS[name]
	if not info or not setting("sfx") then
		return
	end
	local sound = Instance.new("Sound")
	sound.SoundId = info.id
	sound.PlaybackSpeed = info.speed
	sound.Volume = info.volume
	sound.Parent = SoundService
	sound:Play()
	Debris:AddItem(sound, 3)
end

local fxFolder = Instance.new("Folder")
fxFolder.Name = "LocalFx"
fxFolder.Parent = workspace

local function anchorAt(position: Vector3): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.new(0.2, 0.2, 0.2)
	p.Position = position
	p.Parent = fxFolder
	return p
end

local function floatingText(position: Vector3, text: string, color: Color3)
	local anchor = anchorAt(position + Vector3.new(0, 3, 0))
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(160, 44)
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.Parent = anchor
	local l = label(bb, {
		Size = UDim2.fromScale(1, 1),
		Text = text,
		TextColor3 = color,
	})
	local info = TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(anchor, info, { Position = anchor.Position + Vector3.new(0, 5, 0) }):Play()
	TweenService:Create(l, info, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	Debris:AddItem(anchor, 1.2)
end

local function burst(position: Vector3, color: Color3, count: number)
	local anchor = anchorAt(position + Vector3.new(0, 1, 0))
	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
	emitter.LightEmission = 0.8
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0) })
	emitter.Lifetime = NumberRange.new(0.6, 1.2)
	emitter.Speed = NumberRange.new(10, 22)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Acceleration = Vector3.new(0, -30, 0)
	emitter.Rate = 0
	emitter.Parent = anchor
	emitter:Emit(count)
	Debris:AddItem(anchor, 2)
end

local flash = Instance.new("Frame")
flash.Size = UDim2.fromScale(1, 1)
flash.BackgroundColor3 = Color3.fromRGB(255, 30, 60)
flash.BackgroundTransparency = 1
flash.ZIndex = 0
flash.Parent = gui

local function screenFlash(times: number)
	task.spawn(function()
		for _ = 1, times do
			flash.BackgroundTransparency = 0.6
			TweenService:Create(flash, TweenInfo.new(0.3), { BackgroundTransparency = 1 }):Play()
			task.wait(0.35)
		end
	end)
end

local function cameraShake()
	local camera = workspace.CurrentCamera
	task.spawn(function()
		for _ = 1, 6 do
			camera.CFrame *= CFrame.Angles(math.rad(math.random(-10, 10) / 10), math.rad(math.random(-10, 10) / 10), 0)
			RunService.RenderStepped:Wait()
		end
	end)
end

Remotes:WaitForChild("Fx").OnClientEvent:Connect(function(kind: string, a: any, b: any)
	if not setting("effects") then
		if kind == "cash" or kind == "buy" or kind == "bonk" or kind == "rebirth" then
			playSound(kind)
		elseif kind == "alarm" then
			playSound("alarm")
		end
		return
	end
	if kind == "cash" then
		playSound("cash")
		if typeof(a) == "number" and typeof(b) == "Vector3" then
			floatingText(b, "+" .. Config.money(a), Color3.fromRGB(120, 255, 140))
		end
	elseif kind == "buy" then
		playSound("buy")
		if typeof(a) == "Vector3" then
			local rarity = Config.Rarities[b or "Common"] or Config.Rarities.Common
			local color = if b == "Secret" then Color3.new(1, 1, 1) else rarity.color
			burst(a, color, 25 + Config.rarityIndex(b or "Common") * 10)
		end
	elseif kind == "bonk" then
		playSound("bonk")
		cameraShake()
		if typeof(a) == "Vector3" then
			burst(a, Color3.fromRGB(255, 230, 90), 18)
			floatingText(a, "BONK!", Color3.fromRGB(255, 230, 90))
		end
	elseif kind == "alarm" then
		screenFlash(3)
		task.spawn(function()
			for _ = 1, 3 do
				playSound("alarm")
				task.wait(0.35)
			end
		end)
	elseif kind == "rebirth" then
		playSound("rebirth")
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root then
			burst((root :: BasePart).Position, Color3.fromRGB(255, 180, 60), 80)
		end
	end
end)

-- Moving arrows on the conveyor (local only, so it's smooth and costs no network) ----------------

do
	local BELT_START, BELT_END, BELT_Y, SPACING = -168, 168, 1.02, 10
	local arrows = {}
	local colors = { Color3.fromRGB(255, 90, 210), Color3.fromRGB(90, 220, 255) }
	local count = math.floor((BELT_END - BELT_START) / SPACING)
	for i = 0, count - 1 do
		local parts = {}
		for _, s in { -1, 1 } do
			local arm = Instance.new("Part")
			arm.Anchored = true
			arm.CanCollide = false
			arm.CanQuery = false
			arm.CanTouch = false
			arm.Material = Enum.Material.Neon
			arm.Color = colors[i % 2 + 1]
			arm.Transparency = 0.3
			arm.Size = Vector3.new(0.7, 0.04, 5.6)
			arm.Parent = fxFolder
			local mid = Vector3.new(s * 2.4, 0, -1.4)
			local offset = CFrame.lookAt(mid, Vector3.new(s * 4.8, 0, -2.8))
			table.insert(parts, { part = arm, offset = offset })
		end
		table.insert(arrows, { z = BELT_START + i * SPACING, parts = parts })
	end
	RunService.RenderStepped:Connect(function(dt)
		for _, arrow in arrows do
			arrow.z += Config.BELT_SPEED * dt
			if arrow.z > BELT_END then
				arrow.z -= count * SPACING
			end
			local base = CFrame.new(0, BELT_Y, arrow.z)
			for _, p in arrow.parts do
				p.part.CFrame = base * p.offset
			end
		end
	end)
end

-- Legendary+ furniture slowly spins on its pedestal ----------------------------------------------

do
	local showcase: { [Model]: CFrame } = {}
	local function track(inst: Instance)
		if inst:IsA("Model") and inst:GetAttribute("Showcase") then
			-- Wait a moment so all of the model's parts have arrived.
			task.delay(0.2, function()
				if inst.Parent and inst.PrimaryPart then
					showcase[inst] = inst:GetPivot()
				end
			end)
		end
	end
	plotsFolder.DescendantAdded:Connect(track)
	for _, d in plotsFolder:GetDescendants() do
		track(d)
	end
	RunService.RenderStepped:Connect(function()
		local angle = os.clock() * 0.8
		for model, base in showcase do
			if model.Parent then
				model:PivotTo(base * CFrame.Angles(0, angle, 0))
			else
				showcase[model] = nil
			end
		end
	end)
end
