--[[
	Reindeer Run - tiny test helpers (no third-party test framework).

	Sim wraps a RaceCore with a fake clock and fake character positions and
	applies the core's "teleport" events the same way the real server does,
	so the rules can be exercised without a running game.
]]

local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("ReindeerRun"):WaitForChild("Config"))
local Layout = require(game:GetService("ReplicatedStorage"):WaitForChild("ReindeerRun"):WaitForChild("Layout"))
local RaceCore = require(script.Parent.Parent:WaitForChild("RaceCore"))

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

local Sim = {}
Sim.__index = Sim

--[[
	options.tame     : reindeer crawl and never charge (rule tests that are not about the chase)
	options.rolls    : list of numbers returned by the random source (then 0 forever)
	options.override : function(config) to tweak the copied config
]]
function TestKit.newSim(options)
	options = options or {}
	local config = deepCopy(Config)
	if options.tame then
		for _, level in ipairs(config.LEVELS) do
			level.speed = 0.5
			level.charge = nil
			level.sway = nil
			level.lead = 0
		end
	end
	if options.override then
		options.override(config)
	end
	local layout = Layout.build(config)
	local rolls = options.rolls or {}
	local self = setmetatable({}, Sim)
	self.config = config
	self.layout = layout
	self.core = RaceCore.new(config, layout, function()
		return table.remove(rolls, 1) or 0
	end)
	self.rolls = rolls
	self.now = 100
	self.dt = 1 / 30
	self.pos = {}
	self.spawned = {}
	self.teleports = {}
	self.notes = {}
	self.stats = {}
	return self
end

function Sim:drain()
	for _, e in ipairs(self.core:drainEvents()) do
		if e.type == "teleport" then
			if self.spawned[e.id] then
				self.pos[e.id] = { x = e.x, y = e.y, z = e.z }
				self.teleports[e.id] = (self.teleports[e.id] or 0) + 1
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
	self.core:step(self.now, dt, self.pos)
	self:drain()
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

function Sim:startRace()
	self:advance(self.config.COUNTDOWN_SECONDS + 0.2)
	TestKit.eq(self.core.phase, "Racing", "race should have started")
	self:advance(0.6) -- let the base teleports settle
end

function Sim:put(id, spot)
	self.pos[id] = { x = spot.x, y = spot.y or self.layout.spawnHeight, z = spot.z }
end

function Sim:enter(id, slot)
	local p = self:player(id)
	local ok, why = self.core:requestEnter(id, slot or (p and p.slot) or 1, self.pos[id], self.now)
	self:drain()
	return ok, why
end

function Sim:grab(id, index, level)
	local p = self:player(id)
	local ok, why = self.core:requestGrab(id, level or (p and p.level) or 1, index, self.pos[id], self.now)
	self:drain()
	return ok, why
end

function Sim:open(id, slot)
	local p = self:player(id)
	local ok, why = self.core:requestOpen(id, slot or (p and p.slot) or 1, self.pos[id], self.now)
	self:drain()
	return ok, why
end

function Sim:giftWorld(level, index)
	local g = self.core.gifts[level][index]
	return { x = g.x, z = g.z }
end

-- Walk in a straight line at `speed` until the target is reached, the server
-- teleports the player (catch, escape, ...) or `maxSeconds` passes.
-- Returns "arrived", "teleported" or "timeout".
function Sim:walk(id, target, speed, maxSeconds)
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
	end
	return "timeout"
end

-- Enter the current paddock and stand next to a present (does not grab it).
function Sim:goToGift(id, index)
	local p = self:player(id)
	self:put(id, self.layout.bases[p.slot].gate)
	local ok, why = self:enter(id)
	if not ok then
		error("could not enter paddock: " .. tostring(why), 2)
	end
	self:advance(0.6)
	local gift = self:giftWorld(p.level, index)
	-- stand just south of the present (the far side from the far wall)
	local result = self:walk(id, { x = gift.x, z = gift.z + 3 }, p.speed, 60)
	if result ~= "arrived" then
		error("could not walk to present: " .. result, 2)
	end
end

-- Grab a present and run straight for the safe line. Returns true on escape.
function Sim:grabAndRun(id, index)
	local p = self:player(id)
	local ok, why = self:grab(id, index)
	if not ok then
		error("could not grab present: " .. tostring(why), 2)
	end
	local arena = self.layout.arenas[p.level]
	local pos = self.pos[id]
	self:walk(id, { x = pos.x, z = arena.cz + arena.safeZ + 2 }, p.speed, 60)
	return p.gift ~= nil and p.secured == true
end

-- Complete the player's current level the careful way. Returns true on success.
function Sim:completeLevel(id, index)
	local p = self:player(id)
	self:goToGift(id, index or 3)
	if not self:grabAndRun(id, index or 3) then
		return false
	end
	self:advance(0.6)
	self:put(id, self.layout.bases[p.slot].chest)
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
		end
		if p.lives < 0 or p.lives > self.config.LIVES then
			error("lives out of range for " .. tostring(id), 2)
		end
		if p.speed > self.config.MAX_SPEED + 1e-6 or p.grace > self.config.MAX_GRACE + 1e-6 then
			error("stat cap exceeded for " .. tostring(id), 2)
		end
		if p.level < 1 or p.level > #self.config.LEVELS then
			error("level out of range for " .. tostring(id), 2)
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

-- Runs a list of { name, fn } cases. Returns a summary table.
function TestKit.run(suiteName, cases)
	local summary = { suite = suiteName, passed = 0, failed = 0, failures = {}, lines = {} }
	for _, case in ipairs(cases) do
		local ok, err = pcall(case[2])
		if ok then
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
