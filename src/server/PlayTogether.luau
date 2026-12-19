--[[
	Reindeer Run - "Play Together": brings a family into ONE server.

	Roblox decides which server a player lands in. Usually friends end up
	together, but nothing promises it, and two people in two servers each see
	an empty village. This module makes it certain:

	  * every running server writes a short note about itself (its id, when it
	    started, how many players it has) into a shared list that expires by
	    itself when a server stops
	  * the OLDEST server with players is "home"
	  * any other server sends its players to home, a few seconds after they join

	Nothing here touches the race rules. The Roblox services are passed in, so
	the decisions can be tested with pretend services
	(Tests/PlayTogetherSpec.luau). It has NOT run on Roblox's own servers yet:
	see TESTING.md.

	Safety:
	  * a player is moved at most MAX_HOPS times per visit, so nobody can be
	    passed back and forth
	  * if the shared list cannot be read or written, nobody is moved
	  * off in Studio, in private (VIP / reserved) servers, and when
	    Config.PLAY_TOGETHER is false
]]

local PlayTogether = {}
PlayTogether.__index = PlayTogether

PlayTogether.MAX_HOPS = 2
PlayTogether.MAX_FAILURES = 2

-- Pure: which of these servers should everybody be in?
-- servers = list of { id = string, started = number, players = number, capacity = number }
function PlayTogether.chooseHome(servers)
	local home = nil
	for _, server in ipairs(servers) do
		if (server.players or 0) > 0 then
			if not home or server.started < home.started or (server.started == home.started and server.id < home.id) then
				home = server
			end
		end
	end
	return home
end

--[[
	options:
	  enabled      : boolean
	  whyOff       : text for the log when not enabled
	  id           : this server's id (game.JobId)
	  started      : when this server started (os.time(), the same clock on every server)
	  capacity     : most players one server holds
	  entrySeconds : how long a note lasts without being renewed
	  store        : { set = function(key, value, seconds), remove = function(key), list = function() -> { { key, value } } }
	                 (each may throw; that is treated as "the list is not available")
	  getPlayers   : function() -> list of players, in the order they joined
	  hopsOf       : function(player) -> how many times this player has already been moved
	  teleport     : function(player, serverId, hops) (may throw)
	  notify       : function(player, kind, data)
	  log          : function(message)
]]
function PlayTogether.new(options)
	local self = setmetatable({}, PlayTogether)
	self.options = options
	self.enabled = options.enabled == true
	self.id = options.id
	self.started = options.started
	self.failures = {} -- [player] = number of teleports that did not start
	self.sent = {} -- [player] = true while a teleport is under way
	self.status = self.enabled and "starting" or "off"
	self.homeId = nil
	self.seen = 0 -- servers in the list at the last look
	self.lastError = nil
	return self
end

function PlayTogether:_log(message)
	if self.options.log then
		self.options.log(message)
	end
end

-- One look at the shared list. Call it every few seconds and soon after a player joins.
function PlayTogether:beat()
	if not self.enabled then
		return self.status
	end
	local options = self.options
	local players = options.getPlayers()
	local store = options.store

	if #players == 0 then
		pcall(store.remove, self.id)
		self.status = "empty"
		return self.status
	end

	local okSet, setError = pcall(store.set, self.id, { started = self.started, players = #players, capacity = options.capacity }, options.entrySeconds or 45)
	local okList, list = pcall(store.list)
	if not okSet or not okList or type(list) ~= "table" then
		self.status = "unknown"
		self.lastError = tostring(not okSet and setError or list)
		return self.status -- the list is not available: stay put
	end
	self.lastError = nil

	local servers = {}
	local sawSelf = false
	for _, entry in ipairs(list) do
		local value = entry.value
		if type(entry.key) == "string" and type(value) == "table" and type(value.started) == "number" then
			local server = { id = entry.key, started = value.started, players = tonumber(value.players) or 0, capacity = tonumber(value.capacity) or options.capacity }
			if server.id == self.id then
				sawSelf = true
				server.started, server.players = self.started, #players
			end
			table.insert(servers, server)
		end
	end
	if not sawSelf then
		table.insert(servers, { id = self.id, started = self.started, players = #players, capacity = options.capacity })
	end
	self.seen = #servers

	local home = PlayTogether.chooseHome(servers)
	self.homeId = home and home.id or self.id
	if not home or home.id == self.id then
		self.status = "home"
		return self.status
	end

	self.status = "moving"
	local room = home.capacity - home.players
	for _, player in ipairs(players) do
		if room <= 0 then
			self.status = "home is full"
			break
		end
		local hops = options.hopsOf(player) or 0
		if not self.sent[player] and hops < PlayTogether.MAX_HOPS and (self.failures[player] or 0) < PlayTogether.MAX_FAILURES then
			self.sent[player] = true
			room = room - 1
			if options.notify then
				options.notify(player, "Gathering", { home = home.id })
			end
			local ok, err = pcall(options.teleport, player, home.id, hops + 1)
			if not ok then
				self:teleportFailed(player, err)
			end
		end
	end
	return self.status
end

-- Roblox could not start the move (the other server filled up or closed, ...).
function PlayTogether:teleportFailed(player, reason)
	if not self.sent[player] then
		return
	end
	self.sent[player] = nil
	self.failures[player] = (self.failures[player] or 0) + 1
	self:_log(string.format("could not move a player to the family's server (try %d): %s", self.failures[player], tostring(reason)))
	if self.failures[player] >= PlayTogether.MAX_FAILURES and self.options.notify then
		self.options.notify(player, "GatherFailed", {})
	end
end

function PlayTogether:playerLeft(player)
	self.sent[player] = nil
	self.failures[player] = nil
end

-- Server closing: take the note away at once so nobody is sent here.
function PlayTogether:close()
	if self.enabled then
		pcall(self.options.store.remove, self.id)
	end
end

return PlayTogether
