-- Admin chat commands. Only admins can use them:
--   - the game's owner (or the owner of the group that owns it)
--   - anyone listed in ADMINS below
--   - everyone while testing in Roblox Studio
--
-- Commands (type /cmds in chat to see them in-game):
--   /give 1m                      give yourself $1,000,000
--   /give 500k Bob                give Bob $500,000
--   /give item InfinityCouch      give yourself an item
--   /give item HotTub Rainbow Bob give Bob a Rainbow Hot Tub
--   /give rebirth 2               give yourself 2 rebirths
--   /event Meteor Shower          start an event (/event for a random one)
--   /drop InfinityCouch Cosmic    put an item on the conveyor
--   /give pass VIP [name]         give a Game Pass perk for this session
--   /fly [name]                   turn flying on/off
--   /speed 50 [name]              set walk speed (/speed off to reset)
--   /tp Bob  /bring Bob           teleport to Bob / bring Bob to you
--   /announce Hello everyone!     big message on everyone's screen
--   /take Bob all                 remove all of Bob's furniture
--   /take Bob HotTub [Mutation]   remove Bob's Hot Tubs
--   /kick Bob [reason]            kick a player
--   /reset Bob                    wipe Bob's progress (careful!)
--   /cmds                         show this list
--
-- To add it to a game: put this ModuleScript (named Admin) in the same folder
-- as the Main script, and add these two lines at the bottom of Main:
-- 	local Admin = require(script.Parent.Admin)
-- 	Admin.init(notify)

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Data = require(script.Parent.Data)
local Plots = require(script.Parent.Plots)
local Events = require(script.Parent.Events)
local Conveyor = require(script.Parent.Conveyor)

local Admin = {}

-- Extra admins: Roblox usernames in quotes, or user ID numbers.
-- Example: local ADMINS = { "MyUsername", "MyFriend", 12345678 }
local ADMINS = {}

local RED = Color3.fromRGB(255, 90, 90)
local GREEN = Color3.fromRGB(110, 255, 130)
local BLUE = Color3.fromRGB(120, 200, 255)

local notify: (Player?, string, Color3?) -> () = function() end

local HELP = {
	"/give 1m  — give yourself cash (1k, 5m, 2b...)",
	"/give 500k Name  — give a player cash",
	"/give item ItemName [Mutation] [Name]  — give furniture",
	"/give rebirth 1 [Name]  — give rebirths",
	"/event [Event Name]  — start an event",
	"/drop ItemName [Mutation]  — drop on the conveyor",
	"/give pass VIP [Name]  — give a pass perk (this session)",
	"/fly [Name]  — fly on/off (WASD/joystick + camera)",
	"/speed 50 [Name]  — walk speed (/speed off)",
	"/tp Name  /bring Name  — teleport",
	"/announce text  — big message for everyone",
	"/take Name all  /take Name ItemName  — remove someone's furniture",
	"/kick Name [reason]  /reset Name  — kick / wipe progress",
}

local announceRemote: RemoteEvent? = nil

local groupRankCache: { [Player]: number } = {}

local function isAdmin(player: Player): boolean
	if RunService:IsStudio() then
		return true
	end
	for _, entry in ADMINS do
		if entry == player.UserId or (type(entry) == "string" and string.lower(entry) == string.lower(player.Name)) then
			return true
		end
	end
	if game.CreatorType == Enum.CreatorType.User then
		return player.UserId == game.CreatorId
	end
	-- Group-owned game: the group owner (rank 255) is an admin
	local rank = groupRankCache[player]
	if rank == nil then
		local ok, result = pcall(function()
			return player:GetRankInGroup(game.CreatorId)
		end)
		rank = if ok then result else 0
		groupRankCache[player] = rank
	end
	return rank >= 255
end

-- "1500", "1.5k", "2m", "3b", "1e6"
local function parseAmount(text: string?): number?
	if not text then
		return nil
	end
	local number, suffix = string.match(string.lower(text), "^([%d%.e%+]+)(%a*)$")
	local value = tonumber(number)
	if not value then
		return nil
	end
	local mult = ({ [""] = 1, k = 1e3, m = 1e6, b = 1e9, t = 1e12, qa = 1e15 })[suffix]
	if not mult then
		return nil
	end
	return value * mult
end

local function findPlayer(caller: Player, text: string?): Player?
	if not text or text == "" or string.lower(text) == "me" then
		return caller
	end
	local needle = string.lower(text)
	for _, p in Players:GetPlayers() do
		if string.lower(p.Name) == needle or string.lower(p.DisplayName) == needle then
			return p
		end
	end
	for _, p in Players:GetPlayers() do
		if string.sub(string.lower(p.Name), 1, #needle) == needle or string.sub(string.lower(p.DisplayName), 1, #needle) == needle then
			return p
		end
	end
	return nil
end

-- Accepts the item key ("InfinityCouch") or its name with/without spaces ("infinity couch").
local function findItem(text: string?): string?
	if not text then
		return nil
	end
	local needle = string.lower((string.gsub(text, "[%s'_%-]", "")))
	for _, id in Config.ItemOrder do
		local name = string.lower((string.gsub(Config.Items[id].name, "[%s'_%-]", "")))
		if string.lower(id) == needle or name == needle then
			return id
		end
	end
	for _, id in Config.ItemOrder do
		if string.find(string.lower(id), needle, 1, true) then
			return id
		end
	end
	return nil
end

-- Exact name match only (no guessing from part of a word).
local function exactItem(text: string): string?
	local needle = string.lower((string.gsub(text, "[%s'_%-]", "")))
	for _, id in Config.ItemOrder do
		local name = string.lower((string.gsub(Config.Items[id].name, "[%s'_%-]", "")))
		if string.lower(id) == needle or name == needle then
			return id
		end
	end
	return nil
end

-- Reads an item name that may have spaces ("disco dance floor") starting at
-- args[start]. Returns the item and the index of the next unused word.
local function itemFromArgs(args: { string }, start: number): (string?, number)
	for j = #args, start, -1 do
		local id = exactItem(table.concat(args, " ", start, j))
		if id then
			return id, j + 1
		end
	end
	return findItem(args[start]), start + 1
end

local function findMutation(text: string?): string?
	if not text then
		return nil
	end
	for name in Config.Mutations do
		if string.lower(name) == string.lower(text) then
			return name
		end
	end
	return nil
end

local function words(text: string): { string }
	local list = {}
	for w in string.gmatch(text, "%S+") do
		table.insert(list, w)
	end
	return list
end

local function run(caller: Player, message: string)
	local args = words(string.sub(message, 2))
	local command = string.lower(table.remove(args, 1) or "")
	if command == "" then
		return
	end
	if not isAdmin(caller) then
		notify(caller, "Only the game owner can use admin commands.", RED)
		return
	end

	if command == "cmds" or command == "help" then
		for _, line in HELP do
			notify(caller, line, BLUE)
		end

	elseif command == "give" then
		local kind = string.lower(args[1] or "")
		if kind == "item" then
			local itemId, nxt = itemFromArgs(args, 2)
			if not itemId then
				notify(caller, "Unknown item. Try e.g. /give item InfinityCouch", RED)
				return
			end
			local mut = findMutation(args[nxt])
			local target = findPlayer(caller, if mut then args[nxt + 1] else args[nxt])
			if not target then
				notify(caller, "Couldn't find that player.", RED)
				return
			end
			if Plots.addItem(target, itemId, mut or "None") then
				notify(caller, "Gave " .. Config.itemLabel(itemId, mut) .. " to " .. target.DisplayName, GREEN)
			else
				notify(caller, target.DisplayName .. "'s room is full!", RED)
			end
		elseif kind == "rebirth" or kind == "rebirths" then
			local count = math.floor(tonumber(args[2]) or 1)
			local target = findPlayer(caller, if tonumber(args[2]) then args[3] else args[2])
			local data = target and Data.get(target)
			if not target or not data then
				notify(caller, "Couldn't find that player.", RED)
				return
			end
			data.rebirths = math.clamp(data.rebirths + count, 0, Config.MAX_REBIRTHS)
			Data.refreshFull(target)
			Plots.setFloors(target, Data.floors(target))
			notify(caller, ("%s now has %d rebirth(s)"):format(target.DisplayName, data.rebirths), GREEN)
		elseif kind == "pass" then
			local key = nil
			for k in Config.GamePasses do
				if string.lower(k) == string.lower(args[2] or "") then
					key = k
				end
			end
			local target = findPlayer(caller, args[3])
			local data = target and Data.get(target)
			if not key or not target or not data then
				notify(caller, "Try: /give pass VIP  (passes: DoubleCash, VIP, FastWalk, LuckyCrates)", RED)
				return
			end
			data.passes[key] = true
			Data.refreshFull(target)
			notify(caller, "Gave the " .. Config.GamePasses[key].name .. " perk to " .. target.DisplayName, GREEN)
		else
			-- /give <amount> [player]  or  /give cash <amount> [player]
			local amountText, nameText = args[1], args[2]
			if kind == "cash" or kind == "money" then
				amountText, nameText = args[2], args[3]
			end
			local amount = parseAmount(amountText)
			if not amount then
				notify(caller, "Try: /give 1m  or  /give 500k PlayerName", RED)
				return
			end
			local target = findPlayer(caller, nameText)
			if not target then
				notify(caller, "Couldn't find that player.", RED)
				return
			end
			Data.addCash(target, amount)
			notify(caller, "Gave " .. Config.money(amount) .. " to " .. target.DisplayName, GREEN)
		end

	elseif command == "event" then
		Events.trigger(if #args > 0 then table.concat(args, " ") else nil)

	elseif command == "drop" then
		local itemId, nxt = itemFromArgs(args, 1)
		Conveyor.spawn(itemId, findMutation(args[nxt]))
		if args[1] and not itemId then
			notify(caller, "Unknown item, dropped a random one instead.", RED)
		end

	elseif command == "fly" then
		local target = findPlayer(caller, args[1])
		if not target then
			notify(caller, "Couldn't find that player.", RED)
			return
		end
		local on = not target:GetAttribute("AdminFly")
		target:SetAttribute("AdminFly", on)
		notify(target, if on then "🕊 Fly ON! Move with WASD / joystick, aim with the camera. Jump = up." else "Fly OFF.", BLUE)

	elseif command == "speed" then
		local value = tonumber(args[1])
		local target = findPlayer(caller, args[2])
		if not target then
			notify(caller, "Couldn't find that player.", RED)
			return
		end
		if value and value > 0 then
			target:SetAttribute("AdminSpeed", math.clamp(value, 1, 300))
			notify(caller, target.DisplayName .. "'s speed is now " .. math.clamp(value, 1, 300), GREEN)
		else
			target:SetAttribute("AdminSpeed", nil)
			notify(caller, target.DisplayName .. "'s speed is back to normal.", GREEN)
		end
		Plots.applySpeed(target)

	elseif command == "tp" or command == "bring" then
		local other = findPlayer(caller, args[1])
		if not other or other == caller then
			notify(caller, "Couldn't find that player.", RED)
			return
		end
		local from = if command == "tp" then caller else other
		local to = if command == "tp" then other else caller
		if from.Character and to.Character then
			from.Character:PivotTo(to.Character:GetPivot() * CFrame.new(0, 0, 4))
		end

	elseif command == "announce" then
		local text = table.concat(args, " ")
		if text == "" then
			notify(caller, "Try: /announce Hello everyone!", RED)
			return
		end
		if announceRemote then
			announceRemote:FireAllClients(text, caller.DisplayName)
		end

	elseif command == "take" then
		-- /take Name all   or   /take Name ItemName [Mutation]
		local target = if args[1] then findPlayer(caller, args[1]) else nil
		local what = string.lower(args[2] or "")
		if not target or what == "" then
			notify(caller, "Try: /take Name all  or  /take Name HotTub", RED)
			return
		end
		local itemId, mut = nil, nil
		if what ~= "all" then
			local nxt
			itemId, nxt = itemFromArgs(args, 2)
			mut = findMutation(args[nxt])
			if not itemId then
				notify(caller, "Unknown item. Try e.g. /take Name HotTub  or  /take Name all", RED)
				return
			end
		end
		local n = Plots.takeItems(target, itemId, mut)
		notify(caller, ("Took %d furniture from %s"):format(n, target.DisplayName), GREEN)
		if n > 0 then
			notify(target, "An admin removed " .. n .. " furniture from your room.", RED)
		end

	elseif command == "kick" then
		local target = findPlayer(caller, args[1])
		if not target or not args[1] then
			notify(caller, "Couldn't find that player.", RED)
			return
		end
		local reason = if #args > 1 then table.concat(args, " ", 2) else "Kicked by an admin."
		target:Kick(reason)
		notify(caller, "Kicked " .. target.DisplayName, GREEN)

	elseif command == "reset" then
		local target = findPlayer(caller, args[1])
		local data = target and Data.get(target)
		if not target or not data or not args[1] then
			notify(caller, "Type the name: /reset PlayerName  (wipes ALL their progress)", RED)
			return
		end
		data.cash = Config.START_CASH
		data.rebirths = 0
		data.upgrades = {}
		data.index = {}
		Plots.clearItems(target)
		Plots.resetFloors(target)
		Data.refreshFull(target)
		Plots.teleportHome(target)
		notify(caller, "Reset " .. target.DisplayName .. "'s progress.", GREEN)
		notify(target, "Your progress was reset by an admin.", RED)

	else
		notify(caller, "Unknown command. Type /cmds for the list.", RED)
	end
end

function Admin.init(notifyFn)
	notify = notifyFn
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if remotes then
		local announce = remotes:FindFirstChild("Announce") or Instance.new("RemoteEvent")
		announce.Name = "Announce"
		announce.Parent = remotes
		announceRemote = announce :: RemoteEvent
	end
	local newChat = TextChatService.ChatVersion == Enum.ChatVersion.TextChatService

	-- New chat: "/" commands only work when they live in the TextChatCommands folder.
	if newChat then
		local holder = TextChatService:FindFirstChild("TextChatCommands")
		if not holder then
			holder = Instance.new("Folder")
			holder.Name = "TextChatCommands"
			holder.Parent = TextChatService
		end
		for _, name in { "give", "event", "drop", "cmds", "fly", "speed", "tp", "bring", "announce", "kick", "reset", "take" } do
			local command = Instance.new("TextChatCommand")
			command.Name = "Admin_" .. name
			command.PrimaryAlias = "/" .. name
			command.Parent = holder
			command.Triggered:Connect(function(source: TextSource, text: string)
				local player = Players:GetPlayerByUserId(source.UserId)
				if player then
					run(player, text)
				end
			end)
		end
	end

	-- Backup: ";give 1m" (and "/give 1m" in the old chat) work as normal chat messages.
	local function hook(player: Player)
		player.Chatted:Connect(function(message)
			local first = string.sub(message, 1, 1)
			if first == ";" or (first == "/" and not newChat) then
				run(player, message)
			end
		end)
	end
	Players.PlayerAdded:Connect(hook)
	for _, player in Players:GetPlayers() do
		hook(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		groupRankCache[player] = nil
	end)
	print("[Admin] Commands ready: type /cmds or ;cmds in chat")
end

return Admin
