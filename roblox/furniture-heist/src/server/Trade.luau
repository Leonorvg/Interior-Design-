-- Trading between two players.
-- Flow: A sends a request -> B accepts -> both pick furniture from their room
-- -> both press Ready -> 3 second countdown -> the items swap rooms.
-- Changing an offer un-readies both players, so nobody can be tricked.
--
-- Client -> server ("Trade" RemoteEvent):
--   "request", userId     "respond", userId, accept
--   "offer", slotIndex    "ready", bool        "cancel"
-- Server -> client:
--   "request", userId, name     "state", table     "closed", reason

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Plots = require(script.Parent.Plots)

local Trade = {}

local MAX_OFFER = 8
local REQUEST_TIMEOUT = 25

local GREEN = Color3.fromRGB(110, 255, 130)
local RED = Color3.fromRGB(255, 90, 90)

local remote: RemoteEvent
local notify: (Player?, string, Color3?) -> () = function() end
local sessions: { [Player]: any } = {} -- player -> session
local requests: { [Player]: { [Player]: number } } = {} -- target -> { from -> time }

local function other(session, player: Player): Player
	return if session.a == player then session.b else session.a
end

local function offerList(session, player: Player)
	local list = {}
	for slot, item in session.offers[player] do
		table.insert(list, { slot = slot, id = item.id, mut = item.mut })
	end
	table.sort(list, function(x, y)
		return x.slot < y.slot
	end)
	return list
end

local function sendState(session)
	for _, p in { session.a, session.b } do
		local o = other(session, p)
		remote:FireClient(p, "state", {
			partner = o.DisplayName,
			partnerId = o.UserId,
			inventory = Plots.inventory(p),
			mine = offerList(session, p),
			theirs = offerList(session, o),
			myReady = session.ready[p] == true,
			theirReady = session.ready[o] == true,
			countdown = session.countdown,
		})
	end
end

local function close(session, reason: string)
	if sessions[session.a] == session then
		sessions[session.a] = nil
	end
	if sessions[session.b] == session then
		sessions[session.b] = nil
	end
	session.closed = true
	for _, p in { session.a, session.b } do
		if p.Parent then
			remote:FireClient(p, "closed", reason)
		end
	end
end

local function count(t): number
	local n = 0
	for _ in t do
		n += 1
	end
	return n
end

local function execute(session)
	local a, b = session.a, session.b
	-- Every offered item must still be exactly where it was
	for _, p in { a, b } do
		for slot, item in session.offers[p] do
			local id, mut = Plots.slotItem(p, slot)
			if id ~= item.id or mut ~= item.mut then
				close(session, "An item changed (sold or stolen) — trade cancelled.")
				return
			end
		end
	end
	local na, nb = count(session.offers[a]), count(session.offers[b])
	if Plots.freeSlotCount(a) + na < nb then
		close(session, a.DisplayName .. "'s room doesn't have enough space.")
		return
	end
	if Plots.freeSlotCount(b) + nb < na then
		close(session, b.DisplayName .. "'s room doesn't have enough space.")
		return
	end

	for slot in session.offers[a] do
		Plots.removeSlot(a, slot)
	end
	for slot in session.offers[b] do
		Plots.removeSlot(b, slot)
	end
	for _, item in session.offers[a] do
		Plots.addItem(b, item.id, item.mut)
	end
	for _, item in session.offers[b] do
		Plots.addItem(a, item.id, item.mut)
	end
	close(session, "done")
	notify(a, "🤝 Trade with " .. b.DisplayName .. " complete!", GREEN)
	notify(b, "🤝 Trade with " .. a.DisplayName .. " complete!", GREEN)
end

local function unready(session)
	session.ready = {}
	session.countdown = nil
	session.token = nil
end

local function maybeStart(session)
	if not (session.ready[session.a] and session.ready[session.b]) then
		return
	end
	if count(session.offers[session.a]) + count(session.offers[session.b]) == 0 then
		session.ready = {}
		return
	end
	local token = {}
	session.token = token
	task.spawn(function()
		for n = 3, 1, -1 do
			if session.token ~= token or session.closed then
				return
			end
			session.countdown = n
			sendState(session)
			task.wait(1)
		end
		if session.token == token and not session.closed then
			execute(session)
		end
	end)
end

local function onEvent(player: Player, action: any, arg1: any, arg2: any)
	if type(action) ~= "string" then
		return
	end

	if action == "request" then
		local target = if type(arg1) == "number" then Players:GetPlayerByUserId(arg1) else nil
		if not target or target == player then
			return
		end
		if sessions[player] then
			notify(player, "Finish your current trade first.", RED)
			return
		end
		if sessions[target] then
			notify(player, target.DisplayName .. " is already trading.", RED)
			return
		end
		requests[target] = requests[target] or {}
		local last = requests[target][player]
		if last and os.clock() - last < REQUEST_TIMEOUT then
			notify(player, "You already asked " .. target.DisplayName .. ". Wait for an answer!", RED)
			return
		end
		requests[target][player] = os.clock()
		remote:FireClient(target, "request", player.UserId, player.DisplayName)
		notify(player, "Trade request sent to " .. target.DisplayName .. "!", GREEN)

	elseif action == "respond" then
		local from = if type(arg1) == "number" then Players:GetPlayerByUserId(arg1) else nil
		local pending = requests[player]
		local sentAt = from and pending and pending[from]
		if pending and from then
			pending[from] = nil
		end
		if not from or not sentAt or os.clock() - sentAt > REQUEST_TIMEOUT then
			return
		end
		if arg2 ~= true then
			notify(from, player.DisplayName .. " declined your trade.", RED)
			return
		end
		if sessions[player] or sessions[from] then
			notify(player, "One of you is already trading.", RED)
			return
		end
		local session = { a = from, b = player, offers = { [from] = {}, [player] = {} }, ready = {} }
		sessions[from] = session
		sessions[player] = session
		sendState(session)

	elseif action == "offer" then
		local session = sessions[player]
		local slot = tonumber(arg1)
		if not session or not slot or session.countdown then
			return
		end
		local offers = session.offers[player]
		if offers[slot] then
			offers[slot] = nil
		else
			local id, mut = Plots.slotItem(player, slot)
			if not id then
				return
			end
			if count(offers) >= MAX_OFFER then
				notify(player, "You can offer up to " .. MAX_OFFER .. " items.", RED)
				return
			end
			offers[slot] = { id = id, mut = mut }
		end
		unready(session)
		sendState(session)

	elseif action == "ready" then
		local session = sessions[player]
		if not session then
			return
		end
		if arg1 == true then
			session.ready[player] = true
			sendState(session)
			maybeStart(session)
		else
			unready(session)
			sendState(session)
		end

	elseif action == "cancel" then
		local session = sessions[player]
		if session then
			close(session, player.DisplayName .. " cancelled the trade.")
		end
	end
end

function Trade.init(notifyFn)
	notify = notifyFn
	remote = Instance.new("RemoteEvent")
	remote.Name = "Trade"
	remote.Parent = ReplicatedStorage:WaitForChild("Remotes")
	remote.OnServerEvent:Connect(function(player, action, arg1, arg2)
		local ok, err = pcall(onEvent, player, action, arg1, arg2)
		if not ok then
			warn("[Trade] " .. tostring(err))
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		local session = sessions[player]
		if session then
			close(session, player.DisplayName .. " left the game.")
		end
		requests[player] = nil
		for _, list in requests do
			list[player] = nil
		end
	end)
end

-- Cancel trades when someone rebirths (their items are wiped).
function Trade.cancelFor(player: Player)
	local session = sessions[player]
	if session then
		close(session, "Trade cancelled.")
	end
end

return Trade
