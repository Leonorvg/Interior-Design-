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
cashFrame.Size = UDim2.fromOffset(260, 74)
cashFrame.BackgroundColor3 = DARK
cashFrame.BackgroundTransparency = 0.15
cashFrame.Parent = gui
corner(cashFrame, 16)
stroke(cashFrame, Color3.fromRGB(255, 210, 80), 3)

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
eventFrame.Position = UDim2.new(0.5, 0, 0, 90)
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

local side = Instance.new("Frame")
side.BackgroundTransparency = 1
side.AnchorPoint = Vector2.new(0, 0.5)
side.Position = UDim2.new(0, 10, 0.5, 0)
side.Size = UDim2.fromOffset(130, 130)
side.Parent = gui
local sideLayout = Instance.new("UIListLayout")
sideLayout.Padding = UDim.new(0, 10)
sideLayout.Parent = side

local homeButton = button(side, "🏠 Home", Color3.fromRGB(80, 160, 255), { Size = UDim2.fromOffset(130, 52) })
local rebirthButton = button(side, "♻ Rebirth", Color3.fromRGB(255, 150, 50), { Size = UDim2.fromOffset(130, 52) })

-- Toasts ---------------------------------------------------------------------------------------

local toastHolder = Instance.new("Frame")
toastHolder.BackgroundTransparency = 1
toastHolder.AnchorPoint = Vector2.new(0.5, 0)
toastHolder.Position = UDim2.new(0.5, 0, 0, 156)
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
	panelInfo.Text = ("Cost: %s\nIncome becomes x%s\nYour cash and furniture will reset!"):format(Config.money(cost), tostring(nextMult))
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

local function refreshStats()
	cashLabel.Text = Config.money(player:GetAttribute("Cash") or 0)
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
