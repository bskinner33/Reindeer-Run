--[[
	Reindeer Run - lifetime statistics and the toy collection book.

	COSMETIC ONLY. Nothing in here is ever read by the race rules, so a
	returning player has exactly the same speed, lives and chances as a new one.

	Values are published as player attributes ("RRLife_<Key>") for the HUD.

	Saving is OFF unless Config.SAVE_LIFETIME_STATS is true AND the place is
	published (PlaceId ~= 0). With saving off, numbers simply last for the visit.

	How saving stays safe:
	  * Only what was earned this visit (the "delta") is ever written, and it is
	    merged into whatever the data store holds at that moment (UpdateAsync).
	    Nothing is ever overwritten from a stale copy, so a failed or slow load,
	    or two servers writing for the same player, cannot wipe earlier progress.
	  * One write per player at a time. A second save while one is running does
	    nothing; leaving waits for the running write and then writes the rest.
	  * A failed write puts the numbers back so the next save includes them.
	    The last save (player leaving, server closing) retries a few times.
	  * shutdown() waits, up to a limit, for every write that is still running.

	  * Every stored record carries the number of its layout ("_v"). An older
	    record is brought up to date, step by step, inside the same write that
	    adds this visit's numbers. A record written by a NEWER version of the
	    game (the game was rolled back) is never written to: the visit simply
	    is not saved, so old code cannot damage newer data.

	Known limit: if Roblox reports a write as failed although it was stored, the
	retry adds those numbers twice. These are cosmetic counters, so that rare
	case is accepted rather than paying for a second read on every save.

	What is stored: one record per Roblox account number ("u<UserId>") holding
	plain counters only - toys found, races, wins, best time, trophies. No name,
	no text, nothing typed by a player. PUBLISHING.md says how to delete one.

	PlayerData.new(config, options) returns an independent object so the tests
	can run against a fake data store without touching the running game.
]]

local DataStoreService = game:GetService("DataStoreService")

local PlayerData = {}
PlayerData.__index = PlayerData

-- The layout of a stored record. Raise it together with a new entry in
-- MIGRATIONS whenever the meaning of a stored number changes.
--   1  test versions 0.3 - 0.6 (saving was never switched on in a published game)
--   2  version 1.0: the same counters; trophies ("Ach:<key>") are new keys
PlayerData.SCHEMA = 2
PlayerData.MIGRATIONS = {
	[1] = function(data)
		return data
	end,
}

local function versionOf(data)
	local v = data._v
	if type(v) == "number" and v >= 1 and v == math.floor(v) then
		return v
	end
	return 1
end

local function attributeName(key)
	return "RRLife_" .. string.gsub(key, "[^%w]", "_")
end

local function usable(value)
	return type(value) == "number" and value == value and value >= 0 and value < math.huge
end

--[[
	options (all optional, used by the tests):
	  store   : object with GetAsync(key) and UpdateAsync(key, fn); bypasses DataStoreService
	  placeId : pretend PlaceId
	  wait    : function(seconds)      (default task.wait)
	  clock   : function() -> seconds  (default os.clock)
	  warn    : function(message)      (default warn)
]]
function PlayerData.new(config, options)
	options = options or {}
	local self = setmetatable({}, PlayerData)
	self.config = config
	self.wait = options.wait or task.wait
	self.clock = options.clock or os.clock
	self.warn = options.warn or warn
	self.records = {} -- [player] = record, for players who are here
	self.flushing = {} -- [userId] = record of a player who left and is still being saved
	self.inFlight = 0 -- data store writes running right now
	self.schema = options.schema or PlayerData.SCHEMA
	self.migrations = options.migrations or PlayerData.MIGRATIONS
	self.store = nil
	self.reason = "switched off in Config"
	if options.store then
		self.store = options.store
		self.reason = "on"
	elseif config.SAVE_LIFETIME_STATS then
		local placeId = options.placeId or game.PlaceId
		if placeId == 0 then
			self.reason = "off: this place is not published"
		else
			local ok, result = pcall(function()
				return DataStoreService:GetDataStore(config.DATASTORE_NAME)
			end)
			if ok and result then
				self.store = result
				self.reason = "on"
			else
				self.reason = "off: the data store is not available (" .. tostring(result) .. ")"
			end
		end
	end
	return self
end

function PlayerData:isSaving()
	return self.store ~= nil
end

local function total(record, key)
	local stored, delta = record.stored[key], record.delta[key]
	local mode = record.modes[key]
	if mode == "min" or mode == "max" then
		if stored and delta then
			return mode == "min" and math.min(stored, delta) or math.max(stored, delta)
		end
		return stored or delta
	end
	return (stored or 0) + (delta or 0)
end

-- Bring a stored record up to this version's layout. Returns the record, or
-- nil when it was written by a newer version and must be left alone.
function PlayerData:_migrate(data)
	local v = versionOf(data)
	if v > self.schema then
		return nil
	end
	while v < self.schema do
		local step = self.migrations[v]
		if step then
			data = step(data) or data
		end
		v = v + 1
	end
	data._v = self.schema
	return data
end

local function copyOf(data)
	local copy = {}
	for key, value in pairs(data) do
		copy[key] = value
	end
	return copy
end

function PlayerData:_publish(record, key)
	local value = total(record, key)
	local player = record.player
	if value ~= nil and not record.released and player.Parent then
		player:SetAttribute(attributeName(key), value)
	end
end

-- Park the running thread until wake() is called for the same list.
local function park(list)
	table.insert(list, coroutine.running())
	coroutine.yield()
end

local function wake(list)
	local threads = table.clone(list)
	table.clear(list)
	for _, thread in ipairs(threads) do
		task.spawn(thread)
	end
end

function PlayerData:start(player)
	if self.records[player] then
		return
	end
	local record = {
		player = player,
		userId = player.UserId,
		name = "a player", -- for the server log, which never names anybody
		stored = {},
		delta = {},
		modes = { BestTime = "min" },
		frozen = false, -- true: the stored record cannot be written by this version
		loaded = false,
		dirty = false,
		saving = false,
		released = false,
		done = false,
		saveWaiters = {},
		doneWaiters = {},
	}
	self.records[player] = record
	-- Studio test players and guests have no real account: never stored.
	if not self.store or record.userId <= 0 then
		record.loaded = true
		return
	end
	task.spawn(function()
		-- Rejoined quickly? Let the earlier visit finish saving before reading.
		local earlier = self.flushing[record.userId]
		if earlier and not earlier.done then
			park(earlier.doneWaiters)
		end
		local tries = math.max(1, self.config.SAVE_RETRIES or 3)
		local ok, result = false, nil
		for attempt = 1, tries do
			if self.records[player] ~= record then
				return -- left while we were waiting
			end
			ok, result = pcall(function()
				return self.store:GetAsync("u" .. record.userId)
			end)
			if ok or attempt == tries then
				break
			end
			self.wait((self.config.SAVE_RETRY_SECONDS or 2) * attempt)
		end
		if self.records[player] ~= record then
			return -- left before the answer came back; their save does not need it
		end
		if ok then
			if type(result) == "table" then
				-- shown as it will be after the next save; reading never writes
				local fine, data = pcall(self._migrate, self, copyOf(result))
				if not fine or data == nil then
					record.frozen = true
					self.warn("[ReindeerRun] Toy Book for " .. record.name .. " was " .. (fine and "saved by a newer version of the game" or ("not understood (" .. tostring(data) .. ")")) .. ": this visit will not be saved.")
					data = result
				end
				for key, value in pairs(data) do
					if type(key) == "string" and string.sub(key, 1, 1) ~= "_" and usable(value) then
						record.stored[key] = value
					end
				end
			end
		else
			self.warn("[ReindeerRun] Toy Book could not be loaded for " .. record.name .. " (showing this visit only): " .. tostring(result))
		end
		record.loaded = true
		for key in pairs(record.stored) do
			self:_publish(record, key)
		end
		for key in pairs(record.delta) do
			self:_publish(record, key)
		end
	end)
end

-- mode "add" (default) accumulates; mode "min" keeps the smallest value (best
-- time); mode "max" keeps the largest (a trophy is 1 once earned, never 2).
function PlayerData:apply(player, key, amount, mode)
	local record = self.records[player]
	if not record or type(key) ~= "string" or string.sub(key, 1, 1) == "_" or not usable(amount) then
		return
	end
	if mode == "min" or mode == "max" then
		record.modes[key] = mode
		local pick = mode == "min" and math.min or math.max
		record.delta[key] = record.delta[key] and pick(record.delta[key], amount) or amount
	else
		record.delta[key] = (record.delta[key] or 0) + amount
	end
	record.dirty = true
	self:_publish(record, key)
end

function PlayerData:get(player, key)
	local record = self.records[player]
	return record and total(record, key) or nil
end

local function merge(into, delta, modes)
	for key, value in pairs(delta) do
		if modes[key] == "min" then
			into[key] = usable(into[key]) and math.min(into[key], value) or value
		elseif modes[key] == "max" then
			into[key] = usable(into[key]) and math.max(into[key], value) or value
		else
			into[key] = (usable(into[key]) and into[key] or 0) + value
		end
	end
end

-- Write what this record earned since its last successful write.
-- Returns true when it is stored, or false plus "busy" / "nothing" / the error.
function PlayerData:_write(record, tries)
	if not self.store or record.userId <= 0 or record.frozen then
		return false, "nothing"
	end
	if record.saving then
		return false, "busy"
	end
	if not record.dirty then
		return false, "nothing"
	end
	record.saving = true
	self.inFlight = self.inFlight + 1
	-- take what there is now; anything earned while the write runs goes into a new delta
	local delta, modes = record.delta, table.clone(record.modes)
	record.delta = {}
	record.dirty = false
	local ok, err = false, nil
	local refused = nil
	for attempt = 1, math.max(1, tries) do
		ok, err = pcall(function()
			self.store:UpdateAsync("u" .. record.userId, function(old)
				local fine, data = pcall(self._migrate, self, type(old) == "table" and old or {})
				if not fine or data == nil then
					-- returning nothing cancels the write: the stored record stays as it is
					refused = fine and "it was saved by a newer version of the game" or ("it was not understood (" .. tostring(data) .. ")")
					return nil
				end
				merge(data, delta, modes)
				return data
			end)
		end)
		if refused then
			ok, err = false, refused
			break
		end
		if ok or attempt == tries then
			break
		end
		self.wait((self.config.SAVE_RETRY_SECONDS or 2) * attempt)
	end
	if ok then
		merge(record.stored, delta, modes)
	elseif refused then
		-- keep the numbers on screen for this visit, and never try again
		merge(delta, record.delta, record.modes)
		record.delta = delta
		record.dirty = false
		record.frozen = true
		self.warn("[ReindeerRun] Toy Book for " .. record.name .. " was left untouched because " .. refused .. ": this visit is not saved.")
	else
		-- put it back (together with anything earned meanwhile) for the next save
		merge(delta, record.delta, record.modes)
		record.delta = delta
		record.dirty = true
		self.warn("[ReindeerRun] Toy Book could not be saved for " .. record.name .. ": " .. tostring(err))
	end
	record.saving = false
	self.inFlight = self.inFlight - 1
	wake(record.saveWaiters)
	return ok, err
end

-- Regular save while the player is here. One try; the next regular save retries.
function PlayerData:save(player)
	local record = self.records[player]
	if not record then
		return false, "nothing"
	end
	return self:_write(record, 1)
end

-- Final save when a player leaves. Yields until it is stored or has given up.
function PlayerData:release(player)
	local record = self.records[player]
	if not record then
		return false
	end
	self.records[player] = nil
	record.released = true
	if not self.store or record.userId <= 0 then
		record.done = true
		return true
	end
	local earlier = self.flushing[record.userId]
	self.flushing[record.userId] = record
	if earlier and not earlier.done then
		park(earlier.doneWaiters)
	end
	if record.saving then
		park(record.saveWaiters) -- a regular save is running: let it finish first
	end
	local ok = true
	if record.dirty and not record.frozen then
		ok = self:_write(record, math.max(1, self.config.SAVE_RETRIES or 3)) == true
		if not ok and not record.frozen then
			self.warn("[ReindeerRun] Giving up: this visit's Toy Book changes for " .. record.name .. " were not saved.")
		end
	end
	record.done = true
	if self.flushing[record.userId] == record then
		self.flushing[record.userId] = nil
	end
	wake(record.doneWaiters)
	return ok
end

-- Start a regular save for everybody who has something new. Does not wait.
function PlayerData:saveAll()
	for _, record in pairs(self.records) do
		if record.dirty and not record.saving then
			task.spawn(self._write, self, record, 1)
		end
	end
end

function PlayerData:pending()
	local n = self.inFlight
	for _ in pairs(self.flushing) do
		n = n + 1
	end
	return n
end

-- Server is closing: save everybody at once and wait (up to `seconds`) for
-- every write that is still running. Returns true when nothing was left behind.
function PlayerData:shutdown(seconds)
	local players = {}
	for player in pairs(self.records) do
		table.insert(players, player)
	end
	for _, player in ipairs(players) do
		task.spawn(self.release, self, player)
	end
	local deadline = self.clock() + (seconds or 20)
	while self:pending() > 0 and self.clock() < deadline do
		self.wait(0.1)
	end
	local left = self:pending()
	if left > 0 then
		self.warn(string.format("[ReindeerRun] Server closed with %d Toy Book save(s) unfinished.", left))
	end
	return left == 0
end

return PlayerData
