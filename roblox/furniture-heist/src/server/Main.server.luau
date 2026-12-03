--[[
	Furniture Heist — server entry point.
	Wires the world, bases, conveyor, events, combat and saving together.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local World = require(script.Parent.World)
local Data = require(script.Parent.Data)
local Plots = require(script.Parent.Plots)
local Events = require(script.Parent.Events)
local Conveyor = require(script.Parent.Conveyor)
local Combat = require(script.Parent.Combat)
local Decor = require(script.Parent.Decor)
local Admin = require(script.Parent.Admin)
local Shop = require(script.Parent.Shop)
local Trade = require(script.Parent.Trade)

-- We spawn characters ourselves, once each player's room is ready.
Players.CharacterAutoLoads = false

local RED = Color3.fromRGB(255, 90, 90)
local GOLD = Color3.fromRGB(255, 210, 80)

-- Remotes -------------------------------------------------------------------------

local remotes = Instance.new("Folder")
remotes.Name = "Remotes"

local notifyRemote = Instance.new("RemoteEvent")
notifyRemote.Name = "Notify"
notifyRemote.Parent = remotes

local homeRemote = Instance.new("RemoteEvent")
homeRemote.Name = "GoHome"
homeRemote.Parent = remotes

local fxRemote = Instance.new("RemoteEvent")
fxRemote.Name = "Fx"
fxRemote.Parent = remotes

local rebirthRemote = Instance.new("RemoteFunction")
rebirthRemote.Name = "Rebirth"
rebirthRemote.Parent = remotes

remotes.Parent = ReplicatedStorage

local function notify(target: Player?, text: string, color: Color3?)
	if target then
		if target.Parent then
			notifyRemote:FireClient(target, text, color)
		end
	else
		notifyRemote:FireAllClients(text, color)
	end
end

-- Sounds, floating numbers and particles for one player.
local function fx(target: Player, kind: string, a: any, b: any)
	if target and target.Parent then
		fxRemote:FireClient(target, kind, a, b)
	end
end

-- World ---------------------------------------------------------------------------

local plots = World.build()
local decorOk, decorErr = pcall(Decor.apply, plots)
if not decorOk then
	warn("[Main] Decorations failed, game continues without them: " .. tostring(decorErr))
end
Plots.init(plots, notify, fx)
Events.start(notify)
Combat.init(notify, fx)

Conveyor.start(notify, fx)
Admin.init(notify)
Shop.init(notify, fx)
Trade.init(notify)

-- Players -------------------------------------------------------------------------

local function onCharacter(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if not humanoid then
		return
	end
	Plots.applySpeed(player)
	humanoid.Died:Connect(function()
		Plots.dropCarry(player, "died")
		task.delay(Players.RespawnTime, function()
			if player.Parent then
				player:LoadCharacter()
			end
		end)
	end)

	player:WaitForChild("Backpack", 10)
	Combat.giveBat(player)
end

local function onPlayerAdded(player: Player)
	local existingCharacter = player.Character
	player.CharacterAdded:Connect(function(character)
		onCharacter(player, character)
	end)

	local data = Data.load(player)
	if not player.Parent then
		return
	end
	Shop.checkPasses(player)
	local ps = Plots.claim(player, data.items)
	if ps then
		player.RespawnLocation = ps.plot.spawn
	else
		local lobby = workspace:FindFirstChild("LobbySpawn", true)
		if lobby and lobby:IsA("SpawnLocation") then
			player.RespawnLocation = lobby
		end
	end

	if player.Character then
		Plots.teleportHome(player)
	else
		player:LoadCharacter()
	end

	if ps then
		notify(player, "Welcome to " .. Config.GAME_NAME .. "! Buy furniture from the conveyor to earn cash.", GOLD)
	else
		notify(player, "Every room is taken on this server — try another server!", RED)
	end
	if data.noSave then
		notify(player, "⚠ Couldn't load your save. Progress this session won't be saved.", RED)
	end

	-- Characters that spawned before we connected CharacterAdded
	if existingCharacter and player.Character == existingCharacter then
		task.spawn(onCharacter, player, existingCharacter)
	end
end

local function onPlayerRemoving(player: Player)
	Plots.dropCarry(player, "left")
	-- Players who never got a room keep their previously saved items.
	local items = if Plots.hasPlot(player) then Plots.serialize(player) else nil
	Plots.release(player)
	Data.save(player, items)
	Data.remove(player)
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end

game:BindToClose(function()
	local pending = 0
	for _, player in Players:GetPlayers() do
		if not Plots.hasPlot(player) then
			continue -- already being saved by PlayerRemoving
		end
		pending += 1
		task.spawn(function()
			Data.save(player, Plots.serialize(player))
			pending -= 1
		end)
	end
	local deadline = os.clock() + 25
	while pending > 0 and os.clock() < deadline do
		task.wait(0.1)
	end
end)

-- Remotes -------------------------------------------------------------------------

homeRemote.OnServerEvent:Connect(function(player)
	if Plots.isCarrying(player) then
		notify(player, "You can't teleport while carrying loot!", RED)
		return
	end
	Plots.teleportHome(player)
end)

rebirthRemote.OnServerInvoke = function(player: Player)
	local data = Data.get(player)
	if not data then
		return false, "Still loading..."
	end
	local cost = Config.rebirthCost(data.rebirths)
	if data.cash < cost then
		return false, "You need " .. Config.money(cost) .. " to rebirth."
	end
	if Plots.isCarrying(player) then
		return false, "You can't rebirth while carrying loot!"
	end
	if data.rebirths >= Config.MAX_REBIRTHS then
		return false, "You're at MAX rebirth (" .. Config.MAX_REBIRTHS .. ")! 👑"
	end

	Trade.cancelFor(player)
	data.rebirths += 1
	data.cash = Config.START_CASH
	Plots.clearItems(player)
	Data.refreshFull(player)
	Plots.setFloors(player, Data.floors(player))
	fx(player, "rebirth", nil, nil)

	local mult = Config.multiplier(data.rebirths)
	notify(nil, "♻ " .. player.DisplayName .. " rebirthed! Now earning x" .. mult .. " income with " .. Data.slots(player) .. " furniture spots!", GOLD)
	local extra = if Data.floors(player) > Config.extraFloors(data.rebirths - 1)
		then " A new floor opened — use the blue UP pad!" else ""
	return true, "Rebirthed! Income x" .. mult .. " and +1 furniture spot." .. extra

end

-- Loops ---------------------------------------------------------------------------

task.spawn(function()
	while true do
		task.wait(1)
		Plots.tick(1)
	end
end)

task.spawn(function()
	while true do
		task.wait(120)
		for _, player in Players:GetPlayers() do
			if Plots.hasPlot(player) then
				task.spawn(Data.save, player, Plots.serialize(player))
			end
		end
	end
end)
