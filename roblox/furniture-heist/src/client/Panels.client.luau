-- Furniture Heist — menus.
-- Shop (upgrades, lucky crates, game passes), Index, Trading, Settings,
-- music, the tutorial arrow, admin fly and big announcements.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local FONT = Enum.Font.FredokaOne
local DARK = Color3.fromRGB(30, 26, 45)
local DARK2 = Color3.fromRGB(48, 42, 70)
local GREEN = Color3.fromRGB(90, 200, 90)
local RED = Color3.fromRGB(210, 70, 80)
local GOLD = Color3.fromRGB(255, 200, 70)
local GREY = Color3.fromRGB(110, 110, 120)

local MUTATIONS = { "None", "Gold", "Diamond", "Rainbow", "Cosmic" }

-- Helpers ----------------------------------------------------------------------------

local function decode(attr: string, fallback: any): any
	local raw = player:GetAttribute(attr)
	if type(raw) ~= "string" then
		return fallback
	end
	local ok, result = pcall(function()
		return HttpService:JSONDecode(raw)
	end)
	return if ok and result ~= nil then result else fallback
end

local function setting(key: string): boolean
	local s = decode("SettingsJson", {})
	return s[key] ~= false
end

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
	pad.PaddingTop = UDim.new(0, 4)
	pad.PaddingBottom = UDim.new(0, 4)
	pad.PaddingLeft = UDim.new(0, 6)
	pad.PaddingRight = UDim.new(0, 6)
	pad.Parent = b
	b.Parent = parent
	return b
end

local function clear(frame: Instance)
	for _, c in frame:GetChildren() do
		if not c:IsA("UIListLayout") and not c:IsA("UIGridLayout") and not c:IsA("UIPadding") then
			c:Destroy()
		end
	end
end

local function scroller(parent: Instance, props: { [string]: any }): ScrollingFrame
	local s = Instance.new("ScrollingFrame")
	s.BackgroundTransparency = 1
	s.BorderSizePixel = 0
	s.ScrollBarThickness = 8
	s.CanvasSize = UDim2.new()
	s.AutomaticCanvasSize = Enum.AutomaticSize.Y
	s.ScrollingDirection = Enum.ScrollingDirection.Y
	for k, v in props do
		(s :: any)[k] = v
	end
	s.Parent = parent
	return s
end

local function list(parent: Instance, padding: number)
	local l = Instance.new("UIListLayout")
	l.Padding = UDim.new(0, padding)
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Parent = parent
	return l
end

local function row(parent: Instance, height: number, order: number): Frame
	local f = Instance.new("Frame")
	f.Size = UDim2.new(1, -12, 0, height)
	f.BackgroundColor3 = DARK2
	f.LayoutOrder = order
	corner(f, 10)
	f.Parent = parent
	return f
end

local function rarityColor(rarity: string): Color3
	return if rarity == "Secret" then Color3.new(1, 1, 1) else Config.Rarities[rarity].color
end

-- Screen + windows -------------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "FurnitureHeistMenus"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 5
gui.Parent = playerGui

local function toast(text: string, ok: boolean?)
	-- Reuse the server's toast style by asking the HUD: simplest is our own small popup.
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 1)
	f.Position = UDim2.new(0.5, 0, 1, -150)
	f.Size = UDim2.fromOffset(420, 40)
	f.BackgroundColor3 = DARK
	f.BackgroundTransparency = 0.1
	f.ZIndex = 20
	corner(f, 10)
	label(f, {
		Size = UDim2.new(1, -16, 1, -8),
		Position = UDim2.fromOffset(8, 4),
		Text = text,
		ZIndex = 21,
		TextColor3 = if ok == false then Color3.fromRGB(255, 110, 110) else Color3.fromRGB(130, 255, 140),
	})
	f.Parent = gui
	task.delay(2.2, function()
		f:Destroy()
	end)
end

local windows: { [string]: Frame } = {}
local renderers: { [string]: () -> () } = {}
local openName: string? = nil

local function makeWindow(name: string, title: string, accent: Color3): Frame
	local w = Instance.new("Frame")
	w.Name = name
	w.AnchorPoint = Vector2.new(0.5, 0.5)
	w.Position = UDim2.fromScale(0.5, 0.52)
	w.Size = UDim2.fromScale(0.92, 0.78)
	w.BackgroundColor3 = DARK
	w.Visible = false
	w.Parent = gui
	corner(w, 18)
	stroke(w, accent, 4)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(620, 440)
	limit.Parent = w

	label(w, {
		Size = UDim2.new(1, -80, 0, 40),
		Position = UDim2.fromOffset(16, 8),
		Text = title,
		TextColor3 = accent,
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	local close = button(w, "X", RED, {
		Size = UDim2.fromOffset(44, 40),
		Position = UDim2.new(1, -54, 0, 8),
	})
	close.Activated:Connect(function()
		w.Visible = false
		openName = nil
	end)

	local body = Instance.new("Frame")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.Position = UDim2.fromOffset(12, 56)
	body.Size = UDim2.new(1, -24, 1, -66)
	body.Parent = w

	windows[name] = w
	return w
end

local function openWindow(name: string)
	for n, w in windows do
		w.Visible = (n == name) and not (openName == name)
	end
	openName = if openName == name then nil else name
	if openName and renderers[name] then
		renderers[name]()
	end
end

local function rerender(name: string)
	if openName == name and renderers[name] then
		renderers[name]()
	end
end

-- Side buttons (added under the Home / Rebirth buttons) -----------------------------------------

local hud = playerGui:WaitForChild("FurnitureHeistHUD", 20)
local side = hud and hud:FindFirstChild("Side")
if not side then
	side = Instance.new("Frame")
	side.BackgroundTransparency = 1
	side.AnchorPoint = Vector2.new(0, 0.5)
	side.Position = UDim2.new(0, 10, 0.5, 0)
	side.Size = UDim2.fromOffset(120, 300)
	side.Parent = gui
	list(side, 8)
end
local function sideButton(text: string, color: Color3, order: number, name: string)
	local b = button(side :: Instance, text, color, { Size = UDim2.fromOffset(120, 42), LayoutOrder = order })
	b.Activated:Connect(function()
		openWindow(name)
	end)
	return b
end
sideButton("🛒 Shop", Color3.fromRGB(80, 200, 120), 10, "Shop")
sideButton("📖 Index", Color3.fromRGB(150, 110, 255), 11, "Index")
sideButton("🤝 Trade", Color3.fromRGB(255, 120, 180), 12, "Trade")
sideButton("⚙ Settings", Color3.fromRGB(120, 130, 150), 13, "Settings")

local ShopRemote = Remotes:WaitForChild("Shop") :: RemoteFunction
local TradeRemote = Remotes:WaitForChild("Trade") :: RemoteEvent

-- Crate opening popup -----------------------------------------------------------------------------

local function crateReveal(crateKey: string, itemId: string, mut: string)
	local crate = Config.Crates[crateKey]
	local pop = Instance.new("Frame")
	pop.AnchorPoint = Vector2.new(0.5, 0.5)
	pop.Position = UDim2.fromScale(0.5, 0.5)
	pop.Size = UDim2.fromOffset(340, 190)
	pop.BackgroundColor3 = DARK
	pop.ZIndex = 30
	pop.Parent = gui
	corner(pop, 18)
	stroke(pop, crate.color, 5)
	label(pop, { Size = UDim2.new(1, -20, 0, 36), Position = UDim2.fromOffset(10, 10), Text = "🎁 " .. crate.name, TextColor3 = crate.color, ZIndex = 31 })
	local name = label(pop, { Size = UDim2.new(1, -20, 0, 50), Position = UDim2.fromOffset(10, 60), Text = "...", ZIndex = 31 })
	local rar = label(pop, { Size = UDim2.new(1, -20, 0, 30), Position = UDim2.fromOffset(10, 115), Text = "", ZIndex = 31 })
	task.spawn(function()
		-- Spin through random furniture, then reveal
		for i = 1, 14 do
			local id = Config.ItemOrder[math.random(1, #Config.ItemOrder)]
			name.Text = Config.Items[id].name
			name.TextColor3 = rarityColor(Config.Items[id].rarity)
			task.wait(0.05 + i * 0.012)
		end
		local def = Config.Items[itemId]
		name.Text = Config.itemLabel(itemId, mut)
		name.TextColor3 = if mut ~= "None" then Config.Mutations[mut].color else rarityColor(def.rarity)
		rar.Text = string.upper(def.rarity) .. "  •  " .. Config.money(Config.itemIncome(itemId, mut)) .. "/s"
		rar.TextColor3 = rarityColor(def.rarity)
		pop.Size = UDim2.fromOffset(300, 170)
		TweenService:Create(pop, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Size = UDim2.fromOffset(360, 200) }):Play()
		task.wait(2.6)
		pop:Destroy()
	end)
end

-- Shop window ---------------------------------------------------------------------------------------

local shopWindow = makeWindow("Shop", "🛒 SHOP", Color3.fromRGB(110, 230, 140))
local shopTab = "Upgrades"
do
	local body = shopWindow:FindFirstChild("Body") :: Frame
	local tabs = Instance.new("Frame")
	tabs.BackgroundTransparency = 1
	tabs.Size = UDim2.new(1, 0, 0, 38)
	tabs.Parent = body
	local tl = Instance.new("UIListLayout")
	tl.FillDirection = Enum.FillDirection.Horizontal
	tl.Padding = UDim.new(0, 8)
	tl.Parent = tabs
	local content = scroller(body, { Position = UDim2.fromOffset(0, 46), Size = UDim2.new(1, 0, 1, -46) })
	list(content, 8)

	local tabButtons = {}
	for i, name in { "Upgrades", "Crates", "Passes" } do
		local icon = ({ Upgrades = "⬆ ", Crates = "🎁 ", Passes = "💎 " })[name]
		local b = button(tabs, icon .. name, DARK2, { Size = UDim2.new(0.32, -6, 1, 0), LayoutOrder = i })
		tabButtons[name] = b
		b.Activated:Connect(function()
			shopTab = name
			renderers.Shop()
		end)
	end

	local busy = false
	local function call(...)
		if busy then
			return false
		end
		busy = true
		local ok, msg, a, b = ShopRemote:InvokeServer(...)
		busy = false
		return ok, msg, a, b
	end

	renderers.Shop = function()
		for name, b in tabButtons do
			b.BackgroundColor3 = if name == shopTab then Color3.fromRGB(80, 170, 110) else DARK2
		end
		clear(content)
		local cash = player:GetAttribute("Cash") or 0

		if shopTab == "Upgrades" then
			local levels = decode("UpgradesJson", {})
			for i, key in Config.UpgradeOrder do
				local u = Config.Upgrades[key]
				local level = levels[key] or 0
				local r = row(content, 64, i)
				label(r, { Size = UDim2.new(0.6, -10, 0, 32), Position = UDim2.fromOffset(10, 4), Text = u.icon .. " " .. u.name .. "  (" .. level .. "/" .. u.max .. ")", TextXAlignment = Enum.TextXAlignment.Left })
				label(r, { Size = UDim2.new(0.6, -10, 0, 22), Position = UDim2.fromOffset(10, 36), Text = u.desc .. " per level", TextColor3 = Color3.fromRGB(200, 200, 220), TextXAlignment = Enum.TextXAlignment.Left })
				local maxed = level >= u.max
				local cost = if maxed then 0 else Config.upgradeCost(key, level)
				local b = button(r, if maxed then "MAX" else Config.money(cost), if maxed then GREY elseif cash >= cost then GREEN else RED, {
					Size = UDim2.new(0.38, -10, 0, 48),
					Position = UDim2.new(0.62, 0, 0, 8),
				})
				b.Activated:Connect(function()
					if maxed then
						return
					end
					local ok, msg = call("upgrade", key)
					if msg then
						toast(msg, ok)
					end
					task.wait(0.1)
					rerender("Shop")
				end)
			end

		elseif shopTab == "Crates" then
			local passes = decode("PassesJson", {})
			local lucky = table.find(passes, "LuckyCrates") ~= nil
			for i, key in Config.CrateOrder do
				local c = Config.Crates[key]
				local r = row(content, 84, i)
				stroke(r, c.color, 2)
				label(r, { Size = UDim2.new(0.6, -10, 0, 34), Position = UDim2.fromOffset(10, 4), Text = "🎁 " .. c.name, TextColor3 = c.color, TextXAlignment = Enum.TextXAlignment.Left })
				local odds = {}
				local total = 0
				for _, w in c.weights do
					total += w
				end
				for _, rarity in Config.RarityOrder do
					if c.weights[rarity] then
						table.insert(odds, rarity .. " " .. math.floor(c.weights[rarity] / total * 100 + 0.5) .. "%")
					end
				end
				label(r, {
					Size = UDim2.new(0.6, -10, 0, 40),
					Position = UDim2.fromOffset(10, 40),
					Text = table.concat(odds, " • ") .. (if lucky then "  🍀 LUCKY!" else ""),
					TextColor3 = Color3.fromRGB(210, 210, 230),
					TextWrapped = true,
					TextXAlignment = Enum.TextXAlignment.Left,
				})
				local b = button(r, "Open " .. Config.money(c.price), if cash >= c.price then GREEN else RED, {
					Size = UDim2.new(0.38, -10, 0, 56),
					Position = UDim2.new(0.62, 0, 0, 14),
				})
				b.Activated:Connect(function()
					local ok, msg, itemId, mut = call("crate", key)
					if ok and itemId then
						crateReveal(key, itemId, mut)
					elseif msg then
						toast(msg, false)
					end
					task.wait(0.1)
					rerender("Shop")
				end)
			end

		else -- Passes
			local owned = decode("PassesJson", {})
			for i, key in Config.GamePassOrder do
				local p = Config.GamePasses[key]
				local r = row(content, 64, i)
				label(r, { Size = UDim2.new(0.6, -10, 0, 32), Position = UDim2.fromOffset(10, 4), Text = p.icon .. " " .. p.name, TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left })
				label(r, { Size = UDim2.new(0.6, -10, 0, 22), Position = UDim2.fromOffset(10, 36), Text = p.desc, TextColor3 = Color3.fromRGB(200, 200, 220), TextXAlignment = Enum.TextXAlignment.Left })
				local has = table.find(owned, key) ~= nil
				local text = if has then "Owned ✓" elseif p.id == 0 then "Coming soon" else "Buy (Robux)"
				local b = button(r, text, if has then GREY elseif p.id == 0 then GREY else Color3.fromRGB(70, 170, 70), {
					Size = UDim2.new(0.38, -10, 0, 48),
					Position = UDim2.new(0.62, 0, 0, 8),
				})
				b.Activated:Connect(function()
					if not has and p.id ~= 0 then
						MarketplaceService:PromptGamePassPurchase(player, p.id)
					end
				end)
			end
		end
	end
	player:GetAttributeChangedSignal("UpgradesJson"):Connect(function()
		rerender("Shop")
	end)
	player:GetAttributeChangedSignal("PassesJson"):Connect(function()
		rerender("Shop")
	end)
end

-- Index window -----------------------------------------------------------------------------------------

local indexWindow = makeWindow("Index", "📖 INDEX", Color3.fromRGB(170, 130, 255))
do
	local body = indexWindow:FindFirstChild("Body") :: Frame
	local header = label(body, {
		Size = UDim2.new(1, 0, 0, 30),
		Text = "",
		TextColor3 = Color3.fromRGB(220, 210, 255),
	})
	local grid = scroller(body, { Position = UDim2.fromOffset(0, 36), Size = UDim2.new(1, 0, 1, -36) })
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromOffset(104, 92)
	layout.CellPadding = UDim2.fromOffset(8, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = grid

	renderers.Index = function()
		clear(grid)
		local found = {}
		for _, k in decode("IndexJson", {}) do
			found[k] = true
		end
		local items = 0
		local total = 0
		for i, id in Config.ItemOrder do
			local def = Config.Items[id]
			local any = false
			for _, m in MUTATIONS do
				if found[id .. "|" .. m] then
					any = true
					total += 1
				end
			end
			if any then
				items += 1
			end
			local cell = Instance.new("Frame")
			cell.BackgroundColor3 = if any then DARK2 else Color3.fromRGB(35, 35, 40)
			cell.LayoutOrder = i
			corner(cell, 10)
			stroke(cell, if any then rarityColor(def.rarity) else GREY, 2)
			cell.Parent = grid
			label(cell, {
				Size = UDim2.new(1, -8, 0, 36),
				Position = UDim2.fromOffset(4, 4),
				Text = if any then def.name else "???",
				TextWrapped = true,
				TextColor3 = if any then Color3.new(1, 1, 1) else GREY,
			})
			label(cell, {
				Size = UDim2.new(1, -8, 0, 18),
				Position = UDim2.fromOffset(4, 42),
				Text = if def.adminOnly then "🖥 ADMIN ONLY" elseif def.event then "⭐ " .. def.event else def.rarity,
				TextColor3 = rarityColor(def.rarity),
			})
			-- One dot per mutation: lit up when you've owned that version
			for j, m in MUTATIONS do
				local dot = Instance.new("Frame")
				dot.Size = UDim2.fromOffset(14, 14)
				dot.Position = UDim2.new(0, 6 + (j - 1) * 19, 1, -22)
				dot.BackgroundColor3 = if found[id .. "|" .. m] then (if m == "None" then Color3.fromRGB(230, 230, 230) else Config.Mutations[m].color) else Color3.fromRGB(60, 60, 70)
				corner(dot, 7)
				dot.Parent = cell
			end
		end
		local needed = 0
		local have = 0
		for _, id in Config.ItemOrder do
			if not Config.Items[id].adminOnly then
				needed += 1
				for _, m in MUTATIONS do
					if found[id .. "|" .. m] then
						have += 1
						break
					end
				end
			end
		end
		local bonus = if have >= needed then "  ✅ +25% income!" else "  (find them all for +25% income)"
		header.Text = ("Found %d / %d furniture • %d versions"):format(have, needed, total) .. bonus
	end
	player:GetAttributeChangedSignal("IndexJson"):Connect(function()
		rerender("Index")
	end)
end

-- Trade window -----------------------------------------------------------------------------------------

local tradeWindow = makeWindow("Trade", "🤝 TRADE", Color3.fromRGB(255, 130, 190))
local tradeState: any = nil
do
	local body = tradeWindow:FindFirstChild("Body") :: Frame

	local function itemButton(parent: Instance, item, order: number, selected: boolean, onClick: (() -> ())?)
		local def = Config.Items[item.id]
		local b = button(parent, Config.itemLabel(item.id, item.mut), if selected then Color3.fromRGB(70, 160, 90) else DARK2, {
			Size = UDim2.new(1, -10, 0, 36),
			LayoutOrder = order,
			TextColor3 = if item.mut ~= "None" then Config.Mutations[item.mut].color else rarityColor(def.rarity),
		})
		if onClick then
			b.Activated:Connect(onClick)
		else
			b.AutoButtonColor = false
		end
	end

	renderers.Trade = function()
		clear(body)
		if not tradeState then
			label(body, { Size = UDim2.new(1, 0, 0, 30), Text = "Pick a player to trade with:", TextColor3 = Color3.fromRGB(230, 220, 255) })
			local s = scroller(body, { Position = UDim2.fromOffset(0, 38), Size = UDim2.new(1, 0, 1, -38) })
			list(s, 6)
			local n = 0
			for _, p in Players:GetPlayers() do
				if p ~= player then
					n += 1
					local r = row(s, 48, n)
					label(r, { Size = UDim2.new(0.6, -10, 1, -12), Position = UDim2.fromOffset(10, 6), Text = p.DisplayName, TextXAlignment = Enum.TextXAlignment.Left })
					local b = button(r, "Send request", Color3.fromRGB(230, 100, 160), { Size = UDim2.new(0.38, -10, 1, -10), Position = UDim2.new(0.62, 0, 0, 5) })
					b.Activated:Connect(function()
						TradeRemote:FireServer("request", p.UserId)
					end)
				end
			end
			if n == 0 then
				label(s, { Size = UDim2.new(1, 0, 0, 30), Text = "Nobody else is here yet. Invite a friend!", TextColor3 = GREY })
			end
			return
		end

		local st = tradeState
		label(body, {
			Size = UDim2.new(1, 0, 0, 28),
			Text = if st.countdown then ("Trading in %d..."):format(st.countdown) else "Trading with " .. st.partner .. " — tap your items to offer them",
			TextColor3 = if st.countdown then GOLD else Color3.fromRGB(230, 220, 255),
		})

		-- Left: your room (tap to offer). Right: what they offer.
		local left = scroller(body, { Position = UDim2.fromOffset(0, 58), Size = UDim2.new(0.5, -6, 1, -120) })
		list(left, 4)
		local right = scroller(body, { Position = UDim2.new(0.5, 6, 0, 58), Size = UDim2.new(0.5, -6, 1, -120) })
		list(right, 4)
		label(body, { Size = UDim2.new(0.5, -6, 0, 24), Position = UDim2.fromOffset(0, 32), Text = "Your room" .. (if st.myReady then " ✅" else ""), TextColor3 = Color3.fromRGB(150, 255, 170) })
		label(body, { Size = UDim2.new(0.5, -6, 0, 24), Position = UDim2.new(0.5, 6, 0, 32), Text = st.partner .. " offers" .. (if st.theirReady then " ✅" else ""), TextColor3 = Color3.fromRGB(255, 180, 220) })

		local offered = {}
		for _, item in st.mine do
			offered[item.slot] = true
		end
		for i, item in st.inventory do
			itemButton(left, item, i, offered[item.slot] == true, function()
				TradeRemote:FireServer("offer", item.slot)
			end)
		end
		if #st.inventory == 0 then
			label(left, { Size = UDim2.new(1, 0, 0, 30), Text = "(your room is empty)", TextColor3 = GREY })
		end
		for i, item in st.theirs do
			itemButton(right, item, i, true, nil)
		end
		if #st.theirs == 0 then
			label(right, { Size = UDim2.new(1, 0, 0, 30), Text = "(nothing yet)", TextColor3 = GREY })
		end

		local ready = button(body, if st.myReady then "Not ready" else "✅ Ready", if st.myReady then Color3.fromRGB(200, 150, 60) else GREEN, {
			Size = UDim2.new(0.5, -6, 0, 50),
			Position = UDim2.new(0, 0, 1, -54),
		})
		ready.Activated:Connect(function()
			TradeRemote:FireServer("ready", not st.myReady)
		end)
		local cancel = button(body, "Cancel trade", RED, {
			Size = UDim2.new(0.5, -6, 0, 50),
			Position = UDim2.new(0.5, 6, 1, -54),
		})
		cancel.Activated:Connect(function()
			TradeRemote:FireServer("cancel")
		end)
	end

	-- Incoming request popup
	local function showRequest(fromId: number, fromName: string)
		local pop = Instance.new("Frame")
		pop.AnchorPoint = Vector2.new(1, 0)
		pop.Position = UDim2.new(1, -12, 0, 90)
		pop.Size = UDim2.fromOffset(280, 120)
		pop.BackgroundColor3 = DARK
		pop.ZIndex = 25
		pop.Parent = gui
		corner(pop, 14)
		stroke(pop, Color3.fromRGB(255, 130, 190), 3)
		label(pop, { Size = UDim2.new(1, -16, 0, 50), Position = UDim2.fromOffset(8, 6), Text = "🤝 " .. fromName .. " wants to trade!", TextWrapped = true, ZIndex = 26 })
		local yes = button(pop, "Accept", GREEN, { Size = UDim2.new(0.5, -12, 0, 44), Position = UDim2.new(0, 8, 1, -52), ZIndex = 26 })
		local no = button(pop, "No", RED, { Size = UDim2.new(0.5, -12, 0, 44), Position = UDim2.new(0.5, 4, 1, -52), ZIndex = 26 })
		yes.Activated:Connect(function()
			TradeRemote:FireServer("respond", fromId, true)
			pop:Destroy()
		end)
		no.Activated:Connect(function()
			TradeRemote:FireServer("respond", fromId, false)
			pop:Destroy()
		end)
		task.delay(20, function()
			if pop.Parent then
				pop:Destroy()
			end
		end)
	end

	TradeRemote.OnClientEvent:Connect(function(kind: string, a: any, b: any)
		if kind == "request" then
			showRequest(a, b)
		elseif kind == "state" then
			tradeState = a
			if openName ~= "Trade" then
				openWindow("Trade")
			else
				rerender("Trade")
			end
		elseif kind == "closed" then
			tradeState = nil
			if a ~= "done" then
				toast(tostring(a), false)
			end
			rerender("Trade")
		end
	end)
	Players.PlayerAdded:Connect(function()
		rerender("Trade")
	end)
	Players.PlayerRemoving:Connect(function()
		task.defer(rerender, "Trade")
	end)
end

-- Settings window + music ---------------------------------------------------------------------------

local music = Instance.new("Sound")
music.Name = "Music"
music.Volume = 0.35
music.Parent = SoundService
local songIndex = 0

local function playNextSong()
	if #Config.MUSIC == 0 or not setting("music") then
		music:Stop()
		return
	end
	songIndex = songIndex % #Config.MUSIC + 1
	local id = Config.MUSIC[songIndex]
	music.SoundId = if type(id) == "number" then "rbxassetid://" .. id else tostring(id)
	music:Play()
end
music.Ended:Connect(playNextSong)

local function updateMusic()
	if setting("music") then
		if not music.IsPlaying then
			playNextSong()
		end
	else
		music:Stop()
	end
end

-- Hide or show the floating name tags on furniture
local function applyLabels()
	local show = setting("labels")
	for _, folderName in { "Plots", "Conveyor" } do
		local f = workspace:FindFirstChild(folderName)
		if f then
			for _, d in f:GetDescendants() do
				if d:IsA("BillboardGui") and d.Name == "Label" then
					d.Enabled = show
				end
			end
		end
	end
end
workspace.DescendantAdded:Connect(function(d)
	if d:IsA("BillboardGui") and d.Name == "Label" and not setting("labels") then
		d.Enabled = false
	end
end)

local settingsWindow = makeWindow("Settings", "⚙ SETTINGS", Color3.fromRGB(170, 180, 200))
do
	local body = settingsWindow:FindFirstChild("Body") :: Frame
	local s = scroller(body, { Size = UDim2.fromScale(1, 1) })
	list(s, 8)
	local OPTIONS = {
		{ key = "music", name = "🎵 Music" },
		{ key = "sfx", name = "🔊 Sound effects" },
		{ key = "effects", name = "✨ Effects (sparkles, shake)" },
		{ key = "labels", name = "🏷 Furniture name tags" },
	}
	renderers.Settings = function()
		clear(s)
		for i, opt in OPTIONS do
			local r = row(s, 52, i)
			label(r, { Size = UDim2.new(0.62, -10, 1, -14), Position = UDim2.fromOffset(10, 7), Text = opt.name, TextXAlignment = Enum.TextXAlignment.Left })
			local on = setting(opt.key)
			local b = button(r, if on then "ON" else "OFF", if on then GREEN else RED, { Size = UDim2.new(0.36, -10, 1, -12), Position = UDim2.new(0.64, 0, 0, 6) })
			b.Activated:Connect(function()
				ShopRemote:InvokeServer("settings", opt.key, not on)
			end)
		end
		if #Config.MUSIC == 0 then
			label(s, { Size = UDim2.new(1, -12, 0, 26), LayoutOrder = 20, Text = "(No songs added yet — the owner can add them in Config.MUSIC)", TextColor3 = GREY })
		end
		local tut = button(s, if player:GetAttribute("TutorialDone") then "Tutorial finished ✓" else "Skip tutorial", DARK2, { Size = UDim2.new(1, -12, 0, 44), LayoutOrder = 30 })
		tut.Activated:Connect(function()
			ShopRemote:InvokeServer("skipTutorial")
		end)
	end
	player:GetAttributeChangedSignal("SettingsJson"):Connect(function()
		updateMusic()
		applyLabels()
		rerender("Settings")
	end)
	player:GetAttributeChangedSignal("TutorialDone"):Connect(function()
		rerender("Settings")
	end)
end
task.delay(3, function()
	updateMusic()
	applyLabels()
end)

-- Shop updates when cash changes (prices turn green when you can afford them)
do
	local last = 0
	player:GetAttributeChangedSignal("Cash"):Connect(function()
		if openName == "Shop" and os.clock() - last > 1 then
			last = os.clock()
			rerender("Shop")
		end
	end)
end

-- Tutorial --------------------------------------------------------------------------------------------

do
	local STEPS = {
		"Step 1/3: Buy furniture from the conveyor! 🛋",
		"Step 2/3: Walk over the green pad to collect your cash! 💵",
		"Step 3/3: Step on the red pad to lock your base! 🔒",
	}
	local banner = Instance.new("Frame")
	banner.AnchorPoint = Vector2.new(0.5, 1)
	banner.Position = UDim2.new(0.5, 0, 1, -16)
	banner.Size = UDim2.fromOffset(520, 52)
	banner.BackgroundColor3 = Color3.fromRGB(60, 120, 230)
	banner.Visible = false
	banner.Parent = gui
	corner(banner, 14)
	stroke(banner, Color3.new(1, 1, 1), 3)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(520, 52)
	limit.Parent = banner
	local text = label(banner, { Size = UDim2.new(1, -110, 1, -12), Position = UDim2.fromOffset(10, 6) })
	local skip = button(banner, "Skip", Color3.fromRGB(90, 90, 110), { Size = UDim2.fromOffset(84, 40), Position = UDim2.new(1, -92, 0, 6) })
	skip.Activated:Connect(function()
		ShopRemote:InvokeServer("skipTutorial")
	end)

	-- Bouncing arrow + glowing line to the target
	local marker = Instance.new("Part")
	marker.Anchored = true
	marker.CanCollide = false
	marker.CanQuery = false
	marker.CanTouch = false
	marker.Transparency = 1
	marker.Size = Vector3.new(1, 1, 1)
	local markerAttach = Instance.new("Attachment")
	markerAttach.Parent = marker
	local arrow = Instance.new("BillboardGui")
	arrow.Size = UDim2.fromOffset(70, 70)
	arrow.AlwaysOnTop = true
	arrow.Parent = marker
	label(arrow, { Size = UDim2.fromScale(1, 1), Text = "⬇", TextColor3 = Color3.fromRGB(255, 230, 80) })
	local beam = Instance.new("Beam")
	beam.Attachment1 = markerAttach
	beam.Color = ColorSequence.new(Color3.fromRGB(255, 230, 80))
	beam.Width0 = 0.6
	beam.Width1 = 0.6
	beam.FaceCamera = true
	beam.LightEmission = 1
	beam.Transparency = NumberSequence.new(0.3)
	beam.TextureSpeed = 2
	beam.Parent = marker
	local charAttach: Attachment? = nil

	RunService.RenderStepped:Connect(function()
		local step = player:GetAttribute("TutorialStep")
		local target = player:GetAttribute("TutorialTarget")
		if type(step) ~= "number" or not STEPS[step] then
			banner.Visible = false
			marker.Parent = nil
			return
		end
		banner.Visible = true
		text.Text = STEPS[step]
		if typeof(target) == "Vector3" then
			marker.Parent = workspace
			marker.Position = target + Vector3.new(0, 3 + math.abs(math.sin(os.clock() * 4)) * 1.5, 0)
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if root and (not charAttach or charAttach.Parent ~= root) then
				charAttach = Instance.new("Attachment")
				charAttach.Parent = root
			end
			beam.Attachment0 = charAttach
		else
			marker.Parent = nil
		end
	end)
end

-- Admin fly -----------------------------------------------------------------------------------------------

do
	local controls = nil
	pcall(function()
		local module = require(player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule", 5) :: ModuleScript) :: any
		controls = module:GetControls()
	end)
	local velocity: BodyVelocity? = nil
	local gyro: BodyGyro? = nil
	local SPEED = 70

	local function stopFly()
		if velocity then
			velocity:Destroy()
			velocity = nil
		end
		if gyro then
			gyro:Destroy()
			gyro = nil
		end
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.PlatformStand = false
		end
	end

	RunService.RenderStepped:Connect(function()
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not player:GetAttribute("AdminFly") or not root or not hum then
			if velocity then
				stopFly()
			end
			return
		end
		if not velocity or velocity.Parent ~= root then
			stopFly()
			velocity = Instance.new("BodyVelocity")
			velocity.MaxForce = Vector3.new(1e6, 1e6, 1e6)
			velocity.Velocity = Vector3.zero
			velocity.Parent = root
			gyro = Instance.new("BodyGyro")
			gyro.MaxTorque = Vector3.new(1e6, 1e6, 1e6)
			gyro.P = 3e4
			gyro.Parent = root
		end
		hum.PlatformStand = true
		local camera = workspace.CurrentCamera
		local move = if controls then controls:GetMoveVector() else Vector3.zero
		local dir = camera.CFrame:VectorToWorldSpace(move)
		if UserInputService:IsKeyDown(Enum.KeyCode.Space) or hum.Jump then
			dir += Vector3.new(0, 1, 0)
		end
		if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.Q) then
			dir -= Vector3.new(0, 1, 0)
		end
		;(velocity :: BodyVelocity).Velocity = if dir.Magnitude > 0.01 then dir.Unit * SPEED else Vector3.zero
		local look = camera.CFrame.LookVector
		;(gyro :: BodyGyro).CFrame = CFrame.lookAt(root.Position, root.Position + Vector3.new(look.X, 0, look.Z))
	end)
end

-- Announcements (/announce) ---------------------------------------------------------------------------

task.spawn(function()
	local remote = Remotes:WaitForChild("Announce", 30) :: RemoteEvent?
	if not remote then
		return
	end
	remote.OnClientEvent:Connect(function(text: string, from: string)
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0)
		f.Position = UDim2.new(0.5, 0, 0, 90)
		f.Size = UDim2.new(0.8, 0, 0, 100)
		f.BackgroundColor3 = Color3.fromRGB(200, 60, 90)
		f.ZIndex = 40
		f.Parent = gui
		corner(f, 16)
		stroke(f, Color3.new(1, 1, 1), 4)
		local limit = Instance.new("UISizeConstraint")
		limit.MaxSize = Vector2.new(700, 100)
		limit.Parent = f
		label(f, { Size = UDim2.new(1, -20, 0, 26), Position = UDim2.fromOffset(10, 6), Text = "📢 " .. tostring(from) .. " says:", TextColor3 = Color3.fromRGB(255, 230, 120), ZIndex = 41 })
		label(f, { Size = UDim2.new(1, -20, 0, 56), Position = UDim2.fromOffset(10, 36), Text = tostring(text), TextWrapped = true, ZIndex = 41 })
		task.delay(7, function()
			f:Destroy()
		end)
	end)
end)
