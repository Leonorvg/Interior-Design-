-- Global leaderboards: Most Money, Most Rebirths and Most Time Played.
-- Shows three big boards at the far end of the conveyor (top 10 of all
-- time, refreshed every minute) and adds "Time" to the player list.
--
-- Drop-in: this is a normal Script. Put it in ServerScriptService > Server
-- next to Main. It reads each player's Cash and Rebirths attributes, so it
-- needs no changes anywhere else.
--
-- Saving needs DataStores: in Studio turn on
-- Game Settings > Security > Enable Studio Access to API Services.

local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")

local REFRESH_SECONDS = 60
local TOP = 10

-- Number formatting (kept here so this script works on its own)
local SUFFIXES = { "", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc" }
local function short(n: number): string
	n = math.floor(n)
	local v, i = math.abs(n), 1
	while v >= 1000 and i < #SUFFIXES do
		v /= 1000
		i += 1
	end
	if i == 1 then
		return tostring(n)
	end
	local text = (string.gsub(string.format("%.1f", v), "%.0$", ""))
	return text .. SUFFIXES[i]
end

local function formatTime(seconds: number): string
	seconds = math.floor(seconds)
	local d = seconds // 86400
	local h = (seconds % 86400) // 3600
	local m = (seconds % 3600) // 60
	if d > 0 then
		return ("%dd %dh"):format(d, h)
	elseif h > 0 then
		return ("%dh %dm"):format(h, m)
	end
	return ("%dm"):format(m)
end

-- Ordered stores only hold whole numbers up to ~9 quintillion, so money is
-- stored as log10(cash) * 1e9 (still sorts correctly, decoded for display).
local function encodeMoney(cash: number): number
	return math.floor(math.log10(math.max(cash, 1)) * 1e9)
end
local function decodeMoney(value: number): number
	return 10 ^ (value / 1e9)
end

local BOARDS = {
	{ key = "Money", title = "💰 MOST MONEY", color = Color3.fromRGB(255, 210, 70), x = -32 },
	{ key = "Rebirths", title = "♻️ MOST REBIRTHS", color = Color3.fromRGB(255, 150, 60), x = 0 },
	{ key = "Time", title = "⏱️ MOST TIME PLAYED", color = Color3.fromRGB(110, 210, 255), x = 32 },
}

local stores = {}
local timeStore: DataStore? = nil
local storesOk = pcall(function()
	for _, board in BOARDS do
		stores[board.key] = DataStoreService:GetOrderedDataStore("FurnitureHeist_Top" .. board.key)
	end
	timeStore = DataStoreService:GetDataStore("FurnitureHeist_TimePlayed")
end)

-- Time played ---------------------------------------------------------------------

local timeData: { [Player]: { saved: number, joined: number, loaded: boolean } } = {}

local function totalTime(player: Player): number
	local t = timeData[player]
	if not t then
		return 0
	end
	return t.saved + (os.clock() - t.joined)
end

local function saveTime(player: Player)
	local t = timeData[player]
	if not t or not t.loaded or not timeStore then
		return
	end
	local total = math.floor(totalTime(player))
	pcall(function()
		(timeStore :: DataStore):SetAsync("player_" .. player.UserId, total, { player.UserId })
	end)
end

local function onPlayerAdded(player: Player)
	local entry = { saved = 0, joined = os.clock(), loaded = false }
	timeData[player] = entry
	if timeStore then
		local ok, value = pcall(function()
			return (timeStore :: DataStore):GetAsync("player_" .. player.UserId)
		end)
		entry.loaded = ok -- if loading failed, never overwrite their real time
		if ok and type(value) == "number" then
			entry.saved = value
		end
	end

	-- Add "Time" to the player list next to Cash and Rebirths
	local stats = player:WaitForChild("leaderstats", 30)
	if stats and player.Parent then
		local timeValue = Instance.new("StringValue")
		timeValue.Name = "Time"
		timeValue.Value = formatTime(totalTime(player))
		timeValue.Parent = stats
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end

Players.PlayerRemoving:Connect(function(player)
	saveTime(player)
	timeData[player] = nil
end)

game:BindToClose(function()
	for _, player in Players:GetPlayers() do
		saveTime(player)
	end
end)

-- Keep the player-list Time ticking
task.spawn(function()
	while true do
		task.wait(30)
		for player in timeData do
			local stats = player:FindFirstChild("leaderstats")
			local value = stats and stats:FindFirstChild("Time")
			if value and value:IsA("StringValue") then
				value.Value = formatTime(totalTime(player))
			end
		end
	end
end)

-- Boards in the world ----------------------------------------------------------------

local folder = workspace:FindFirstChild("Leaderboards")
if folder then
	folder:Destroy()
end
folder = Instance.new("Folder")
folder.Name = "Leaderboards"
folder.Parent = workspace

local function newPart(size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = folder
	return p
end

local function textLabel(parent: Instance, text: string, color: Color3, size: UDim2, order: number, align: Enum.TextXAlignment?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = size
	l.Font = Enum.Font.FredokaOne
	l.TextScaled = true
	l.Text = text
	l.TextColor3 = color
	l.TextXAlignment = align or Enum.TextXAlignment.Center
	l.LayoutOrder = order
	l.Parent = parent
	return l
end

local RANK_COLORS = {
	Color3.fromRGB(255, 215, 0),
	Color3.fromRGB(210, 220, 230),
	Color3.fromRGB(215, 140, 80),
}

local boardRows = {}

for _, board in BOARDS do
	local base = CFrame.new(board.x, 0, 188)
	local dark = Color3.fromRGB(35, 25, 60)
	newPart(Vector3.new(1.5, 6, 1.5), base * CFrame.new(-9, 3, 0.5), dark, Enum.Material.Metal)
	newPart(Vector3.new(1.5, 6, 1.5), base * CFrame.new(9, 3, 0.5), dark, Enum.Material.Metal)
	local panel = newPart(Vector3.new(24, 30, 1), base * CFrame.new(0, 21, 0), dark, Enum.Material.SmoothPlastic)
	newPart(Vector3.new(24.6, 0.6, 1.4), base * CFrame.new(0, 36.2, 0), board.color, Enum.Material.Neon)
	newPart(Vector3.new(24.6, 0.6, 1.4), base * CFrame.new(0, 5.8, 0), board.color, Enum.Material.Neon)

	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 25
	gui.LightInfluence = 0
	gui.Parent = panel

	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = dark
	frame.Parent = gui
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 20)
	padding.PaddingRight = UDim.new(0, 20)
	padding.PaddingTop = UDim.new(0, 14)
	padding.Parent = frame
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 6)
	layout.Parent = frame

	textLabel(frame, board.title, board.color, UDim2.new(1, 0, 0.1, 0), 0)
	local status = textLabel(frame, "Loading...", Color3.fromRGB(200, 200, 220), UDim2.new(1, 0, 0.04, 0), 1)

	local rows = {}
	for i = 1, TOP do
		local row = Instance.new("Frame")
		row.BackgroundColor3 = Color3.fromRGB(55, 42, 90)
		row.BackgroundTransparency = if i % 2 == 0 then 0.5 else 0.2
		row.Size = UDim2.new(1, 0, 0.074, 0)
		row.LayoutOrder = 1 + i
		row.Parent = frame
		local rankColor = RANK_COLORS[i] or Color3.new(1, 1, 1)
		local rank = textLabel(row, "#" .. i, rankColor, UDim2.new(0.14, 0, 0.8, 0), 0)
		rank.Position = UDim2.fromScale(0.01, 0.1)
		local name = textLabel(row, "", Color3.new(1, 1, 1), UDim2.new(0.52, 0, 0.7, 0), 0, Enum.TextXAlignment.Left)
		name.Position = UDim2.fromScale(0.17, 0.15)
		local value = textLabel(row, "", board.color, UDim2.new(0.3, 0, 0.7, 0), 0, Enum.TextXAlignment.Right)
		value.Position = UDim2.fromScale(0.68, 0.15)
		rows[i] = { name = name, value = value }
	end
	boardRows[board.key] = { rows = rows, status = status }
end

-- Updating ------------------------------------------------------------------------

local nameCache: { [number]: string } = {}
local function nameOf(userId: number): string
	if nameCache[userId] then
		return nameCache[userId]
	end
	local player = Players:GetPlayerByUserId(userId)
	local name = player and player.Name
	if not name then
		local ok, result = pcall(function()
			return Players:GetNameFromUserIdAsync(userId)
		end)
		name = if ok then result else "Player"
	end
	nameCache[userId] = name :: string
	return name :: string
end

local function displayValue(key: string, value: number): string
	if key == "Money" then
		return "$" .. short(decodeMoney(value))
	elseif key == "Time" then
		return formatTime(value)
	end
	return short(value)
end

local function writeScores()
	for _, player in Players:GetPlayers() do
		local storeKey = tostring(player.UserId)
		local cash = player:GetAttribute("Cash")
		local rebirths = player:GetAttribute("Rebirths")
		if type(cash) == "number" then
			pcall(function()
				stores.Money:SetAsync(storeKey, encodeMoney(cash))
			end)
		end
		if type(rebirths) == "number" then
			pcall(function()
				stores.Rebirths:SetAsync(storeKey, math.floor(rebirths))
			end)
		end
		local t = timeData[player]
		if t and t.loaded then
			pcall(function()
				stores.Time:SetAsync(storeKey, math.floor(totalTime(player)))
			end)
		end
	end
end

local function readBoards()
	for _, board in BOARDS do
		local ui = boardRows[board.key]
		local ok, page = pcall(function()
			return stores[board.key]:GetSortedAsync(false, TOP):GetCurrentPage()
		end)
		if not ok then
			ui.status.Text = "Needs API access to load"
			continue
		end
		ui.status.Text = "All-time top " .. TOP .. " • updates every minute"
		for i = 1, TOP do
			local entry = page[i]
			local row = ui.rows[i]
			if entry then
				row.name.Text = nameOf(tonumber(entry.key) or 0)
				row.value.Text = displayValue(board.key, entry.value)
			else
				row.name.Text = "—"
				row.value.Text = ""
			end
		end
	end
end

if not storesOk then
	for _, board in BOARDS do
		boardRows[board.key].status.Text = "Leaderboards unavailable"
	end
	return
end

task.spawn(function()
	task.wait(10) -- let everyone's data load first
	while true do
		writeScores()
		readBoards()
		for player in timeData do
			task.spawn(saveTime, player)
		end
		task.wait(REFRESH_SECONDS)
	end
end)
