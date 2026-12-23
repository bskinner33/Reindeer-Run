--[[
	Reindeer Run - tiny test helpers (no third-party test framework).

	Sim wraps a RaceCore with a fake clock and fake character positions and
	applies the core's "teleport" events the same way the real server does,
	so the rules can be exercised without a running game.
]]

local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("ReindeerRun"):WaitForChild("Config"))
local Layout = require(game:GetService("ReplicatedStorage"):WaitForChild("ReindeerRun"):WaitForChild("Layout"))
local RaceCore = require(script.Parent.Parent:WaitForChild("RaceCore"))
local Rivals = require(script.Parent.Parent:WaitForChild("Rivals"))

local TestKit = {}

local function deepCopy(value)
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for k, v in pairs(value) do
		copy[k] = deepCopy(v)
	end
	return copy
end
TestKit.deepCopy = deepCopy

function TestKit.expect(condition, message)
	if not condition then
		error(message or "expectation failed", 2)
	end
end

function TestKit.eq(actual, expected, message)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", message or "values differ", tostring(expected), tostring(actual)), 2)
	end
end

function TestKit.near(actual, expected, message, tolerance)
	if math.abs(actual - expected) > (tolerance or 1e-6) then
		error(string.format("%s: expected about %s, got %s", message or "values differ", tostring(expected), tostring(actual)), 2)
	end
end

-- Building the world's map takes a moment, so layouts are shared between
-- tests that use the same world numbers.
local layoutCache = {}
local function layoutFor(config)
	local parts = { config.MAX_RACERS, config.VILLAGE_RADIUS, config.NAV_CELL, config.DEER_RADIUS, config.HIDE_RADIUS, config.DRIFT_FACTOR, config.SLIDE_FACTOR }
	for _, level in ipairs(config.LEVELS) do
		table.insert(parts, level.theme .. level.depth)
	end
	local key = table.concat(parts, "|")
	if not layoutCache[key] then
		layoutCache[key] = Layout.build(config)
	end
	return layoutCache[key]
end
TestKit.layoutFor = layoutFor

local Sim = {}
Sim.__index = Sim

--[[
	options.tame     : reindeer crawl and have no tricks (rule tests that are not about the chase)
	options.rolls    : list of numbers returned by the random source (then 0 forever)
	options.random   : a random function to use instead of `rolls`
	options.override : function(config) to tweak the copied config
	options.seed     : which presents are out
	options.rivals   : true = with AI racers, as the game is played. Left out, there
	                   are none: the rule tests written before them check the
	                   rules for people exactly as they always did.
	options.lobby    : true = with Santa's Race Headquarters, as the game is played:
	                   a race is only for people who said they are ready. Left out,
	                   everybody is ready on arrival (the older rule tests).
	options.firstToy : true = the first toy of a race has a button power, as the
	                   game is played. Left out, any toy (the older toy tests
	                   choose their toys with `rolls`).
	options.autoOpen : seconds after which a safe present opens by itself (default: never)
]]
function TestKit.newSim(options)
	options = options or {}
	local config = deepCopy(Config)
	config.RIVALS_ENABLED = options.rivals == true
	config.LOBBY_READY = options.lobby == true
	if not options.firstToy then
		config.FIRST_TOY_POWERS = nil
	end
	config.AUTO_OPEN_SECONDS = options.autoOpen or 0
	if options.tame then
		for _, level in ipairs(config.LEVELS) do
			level.speed = 0.5
			level.gallop = 0.5
			level.charge = nil
			level.leap = nil
			level.sway = nil
			level.lead = 0
			level.cutoff = nil
			level.yawn = 0
		end
	end
	if options.override then
		options.override(config)
	end
	local layout = layoutFor(config)
	local rolls = options.rolls or {}
	local self = setmetatable({}, Sim)
	self.config = config
	self.layout = layout
	self.core = RaceCore.new(config, layout, options.random or function()
		return table.remove(rolls, 1) or 0
	end, options.seed or 1)
	self.rolls = rolls
	self.rivals = config.RIVALS_ENABLED and Rivals.new(config, layout, self.core, options.seed or 1) or nil
	self.rivalEvents = {}
	self.now = 100
	self.dt = 1 / 30
	self.pos = {}
	self.spawned = {}
	self.teleports = {}
	self.respawns = {}
	self.notes = {}
	self.stats = {}
	return self
end

function Sim:drain()
	for _, e in ipairs(self.core:drainEvents()) do
		if e.type == "rival" then
			table.insert(self.rivalEvents, e)
			if e.action == "left" then
				self.pos[e.id] = nil
			end
		end
		if self.rivals and self.rivals:handle(e) then
			-- only for an AI racer (the game placing it somewhere)
		elseif e.type == "teleport" then
			if self.spawned[e.id] then
				self.pos[e.id] = { x = e.x, y = e.y, z = e.z }
				self.teleports[e.id] = (self.teleports[e.id] or 0) + 1
			end
		elseif e.type == "respawn" then
			-- the server script makes a new character, which the rules place again
			self.respawns[e.id] = (self.respawns[e.id] or 0) + 1
			if self.spawned[e.id] then
				self.core:characterDied(e.id, self.now)
				self.core:characterSpawned(e.id, self.now)
			end
		elseif e.type == "notify" then
			table.insert(self.notes, e)
		elseif e.type == "stat" then
			local key = tostring(e.id) .. ":" .. e.key
			if e.mode == "min" then
				self.stats[key] = math.min(self.stats[key] or math.huge, e.amount)
			else
				self.stats[key] = (self.stats[key] or 0) + e.amount
			end
		end
	end
end

function Sim:step(dt)
	dt = dt or self.dt
	self.now = self.now + dt
	if self.rivals then
		-- as in the server script: the AI racers decide and walk, then everybody's
		-- position goes to the rules together
		self.rivals:step(self.now, dt)
		self:drain()
		self.rivals:fill(self.pos)
	end
	self.core:step(self.now, dt, self.pos)
	self:drain()
	if self.rivals then
		self.rivals:fill(self.pos)
	end
end

function Sim:advance(seconds)
	local steps = math.max(1, math.ceil(seconds / self.dt - 1e-9))
	for _ = 1, steps do
		self:step(self.dt)
	end
end

function Sim:join(id, name)
	self.core:addPlayer(id, name or ("Player" .. tostring(id)), self.now)
	self.spawned[id] = true
	self.core:characterSpawned(id, self.now)
	self:drain()
end

function Sim:leave(id)
	self.core:removePlayer(id, self.now)
	self.spawned[id] = nil
	self.pos[id] = nil
	self:drain()
end

function Sim:die(id)
	self.core:characterDied(id, self.now)
	self.pos[id] = nil
	self.spawned[id] = nil
	self:drain()
end

function Sim:respawn(id)
	self.spawned[id] = true
	self.core:characterSpawned(id, self.now)
	self:drain()
end

function Sim:player(id)
	return self.core.players[id]
end

-- "I am ready to race" (the READY TO RACE button).
function Sim:ready(id)
	local ok, why = self.core:requestReady(id, self.now)
	self:drain()
	return ok, why
end

function Sim:startRace()
	if self.config.LOBBY_READY then
		-- everybody who is here presses READY TO RACE
		for id, p in pairs(self.core.players) do
			if not p.bot and not p.ready then
				self:ready(id)
			end
		end
		self:advance((self.config.READY_COUNTDOWN_SECONDS or 5) + 0.2)
	else
		self:advance(self.config.COUNTDOWN_SECONDS + 0.2)
	end
	TestKit.eq(self.core.phase, "Racing", "race should have started")
	self:advance(0.6) -- let the start-line teleports settle
end

-- A test placing its own player. With nothing in hand that is not what the
-- anti-teleport check is for, so the engine is told. A player CARRYING a present
-- is still judged by the movement budget (a short hop is fine, a long one is a
-- catch), but the patient pace count starts afresh, because a test that sets a
-- carrier down a few steps away is not pretending they ran there.
-- Use Sim:hack to pretend to be a cheating client in any state.
function Sim:put(id, spot)
	self.pos[id] = { x = spot.x, y = spot.y or self.layout.spawnHeight, z = spot.z }
	local p = self.core.players[id]
	if p and not (p.gift and not p.secured) and not p.pending then
		self.core:movedByGame(id)
	elseif p and not p.pending then
		self.core:_paceReset(p, self.config.MOVE_BUDGET_STUDS)
	end
end

-- A cheating client: the position simply changes.
function Sim:hack(id, spot)
	self.pos[id] = { x = spot.x, y = spot.y or self.layout.spawnHeight, z = spot.z }
end

function Sim:grab(id, index, level)
	local p = self:player(id)
	local ok, why = self.core:requestGrab(id, level or (p and p.level) or 1, index, self.pos[id], self.now)
	self:drain()
	return ok, why
end

-- The OPEN PRESENT button.
function Sim:open(id)
	local ok, why = self.core:requestOpen(id, self.pos[id], self.now)
	self:drain()
	return ok, why
end

function Sim:power(id, name)
	local ok, why = self.core:requestPower(id, name, self.now)
	self:drain()
	return ok, why
end

function Sim:giftWorld(level, index)
	local g = self.core.gifts[level][index]
	return { x = g.x, z = g.z }
end

-- Index of a present that is out and free in a region (of one tier, or any).
function Sim:outGift(level, tier, skip)
	for index, gift in ipairs(self.core.gifts[level]) do
		if gift.out and gift.owner == nil and (tier == nil or gift.tier == tier) and index ~= skip then
			return index
		end
	end
	return nil
end

function Sim:countOut(level, tier)
	local n = 0
	for _, gift in ipairs(self.core.gifts[level]) do
		if gift.out and (tier == nil or gift.tier == tier) then
			n = n + 1
		end
	end
	return n
end

-- Walk in a straight line at `speed` until the target is reached, the server
-- teleports the player (catch, ...), `untilTrue` says stop, or `maxSeconds`
-- passes. Returns "arrived", "teleported", "stopped" or "timeout".
function Sim:walk(id, target, speed, maxSeconds, untilTrue)
	local startTeleports = self.teleports[id] or 0
	local deadline = self.now + (maxSeconds or 60)
	while self.now < deadline do
		local pos = self.pos[id]
		if not pos then
			return "teleported"
		end
		local dx, dz = target.x - pos.x, target.z - pos.z
		local d = math.sqrt(dx * dx + dz * dz)
		if d < 0.05 then
			return "arrived"
		end
		local stepLength = math.min(d, speed * self.dt)
		self.pos[id] = { x = pos.x + dx / d * stepLength, y = pos.y, z = pos.z + dz / d * stepLength }
		self:step(self.dt)
		if (self.teleports[id] or 0) ~= startTeleports then
			return "teleported"
		end
		if untilTrue and untilTrue() then
			return "stopped"
		end
	end
	return "timeout"
end

-- Stand next to a present of the player's level (does not grab it). A racer
-- who carries nothing may be anywhere, so the test simply puts them there.
function Sim:goToGift(id, index)
	local gift = self:giftWorld(self:player(id).level, index)
	local d = math.sqrt(gift.x * gift.x + gift.z * gift.z)
	-- on the village side of the present
	self:put(id, { x = gift.x - gift.x / d * 3, z = gift.z - gift.z / d * 3 })
	self:advance(0.1)
end

-- Grab a present and run straight for the village. Returns true on escape.
function Sim:grabAndRun(id, index)
	local p = self:player(id)
	local ok, why = self:grab(id, index)
	if not ok then
		error("could not grab present: " .. tostring(why), 2)
	end
	self:walk(id, { x = 0, z = 0 }, p.speed, 90, function()
		return p.secured or not p.gift
	end)
	return p.gift ~= nil and p.secured == true
end

-- Complete the player's current level. Returns true on success.
function Sim:completeLevel(id, index)
	local p = self:player(id)
	index = index or self:outGift(p.level, "green") or self:outGift(p.level)
	self:goToGift(id, index)
	if not self:grabAndRun(id, index) then
		return false
	end
	self:advance(0.1)
	local ok, why = self:open(id)
	if not ok then
		error("could not open present: " .. tostring(why), 2)
	end
	self:advance(0.1)
	return true
end

-- Rules that must hold after every single step, whatever the players do.
function Sim:checkInvariants()
	local owned = 0
	for level, gifts in ipairs(self.core.gifts) do
		for index, gift in ipairs(gifts) do
			if gift.owner ~= nil then
				owned = owned + 1
				local p = self.core.players[gift.owner]
				if not p or p.gift ~= gift then
					error(string.format("present %d/%d is owned by %s who is not holding it", level, index, tostring(gift.owner)), 2)
				end
				if not gift.out then
					error(string.format("present %d/%d is held but is not out", level, index), 2)
				end
			end
		end
	end
	local holding = 0
	for id, p in pairs(self.core.players) do
		if p.gift then
			holding = holding + 1
			if p.gift.owner ~= id then
				error("player " .. tostring(id) .. " holds a present registered to someone else", 2)
			end
			if p.gift.level ~= p.level then
				error("player " .. tostring(id) .. " holds a present from another level", 2)
			end
		end
		if p.lives < 0 or p.lives > self.config.LIVES then
			error("lives out of range for " .. tostring(id), 2)
		end
		if p.speed > self.config.MAX_SPEED + 1e-6 or p.grace > self.config.MAX_GRACE + 1e-6 then
			error("stat cap exceeded for " .. tostring(id), 2)
		end
		if (p.sparks or 0) < 0 or (p.sparks or 0) > self.config.MAGIC_PER_PRESENT + 1 then
			error("sparks out of range for " .. tostring(id), 2)
		end
		if p.level < 1 or p.level > #self.config.LEVELS then
			error("level out of range for " .. tostring(id), 2)
		end
		if p.shield < 0 or p.shield > 1 then
			error("shield out of range for " .. tostring(id), 2)
		end
	end
	if owned ~= holding then
		error("owned presents (" .. owned .. ") do not match held presents (" .. holding .. ")", 2)
	end
end

function Sim:countNotes(id, kind)
	local n = 0
	for _, e in ipairs(self.notes) do
		if e.kind == kind and (id == nil or e.id == id) then
			n = n + 1
		end
	end
	return n
end

function Sim:lastNote(id, kind)
	for i = #self.notes, 1, -1 do
		local e = self.notes[i]
		if e.kind == kind and (id == nil or e.id == id) then
			return e.data
		end
	end
	return nil
end

-- Runs a list of { name, fn } cases. Returns a summary table.
-- `only`: run just the cases whose name contains this text, or one of several texts
-- with | between them (for a quick look while working).
function TestKit.run(suiteName, cases, only)
	local summary = { suite = suiteName, passed = 0, failed = 0, failures = {}, lines = {} }
	for _, case in ipairs(cases) do
		local ok, err = true, nil
		local wanted = only == nil
		for part in string.gmatch(only or "", "[^|]+") do
			wanted = wanted or string.find(case[1], part, 1, true) ~= nil
		end
		if not wanted then
			ok = nil
		else
			ok, err = pcall(case[2])
		end
		if ok == nil then
			summary.skipped = (summary.skipped or 0) + 1
		elseif ok then
			summary.passed = summary.passed + 1
			table.insert(summary.lines, "PASS  " .. case[1])
		else
			summary.failed = summary.failed + 1
			table.insert(summary.failures, case[1] .. " -> " .. tostring(err))
			table.insert(summary.lines, "FAIL  " .. case[1] .. " -> " .. tostring(err))
		end
	end
	return summary
end

return TestKit
