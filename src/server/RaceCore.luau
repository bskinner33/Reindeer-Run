--[[
	Reindeer Run - rule engine.

	This module is the single authority for every competitive rule: who is
	racing, lives, time-outs, which present belongs to whom, reindeer movement
	and tricks, catches, reaching the village, toy rewards and powers, level
	progression, the winner and round resets.

	It is deliberately PURE: it never touches a Roblox API. The server script
	(Main.server.luau) feeds it the time and the positions it observes, forwards
	requests, and applies the "teleport" / "notify" / "stat" events it emits.
	That keeps the rules testable without a running game
	(see Tests/RaceCoreSpec.luau and Tests/BotSim.luau).

	Phases: Waiting (nobody here) -> Lobby (nobody ready) -> Countdown -> Racing
	-> Results -> Lobby ...   A race is for the people who said they are ready
	(requestReady, the READY TO RACE button); see Config.LOBBY_READY. With that
	switched off everybody counts as ready and the Lobby phase is skipped.

	AI racers ("rivals", Config.RIVALS_ENABLED) are ordinary player records with
	`bot = true` and an id that is a string ("AI:Frost"). Every rule in this file
	applies to them exactly as it does to people: the server script feeds their
	positions in with everybody else's (server/Rivals decides where they walk and
	makes the same requests a person's prompts do). The only differences are in
	who gets a workshop (people first, always), that nothing is counted for them
	(no statistics, no messages), and that they do not keep an empty server open.

	The world (shared/Layout): the village in the middle is the safe zone; each
	reindeer has a wedge-shaped region around it. There are no gates: a racer
	walks into the region of their level, takes a present (that wakes the
	reindeer), and is safe the moment they are back inside the village. There
	the present is opened where they stand (requestOpen): one present, one toy,
	one level - for the racer the rules saw take it and carry it over the line.
]]

local shared = game:GetService("ReplicatedStorage"):WaitForChild("ReindeerRun")
local Nav = require(shared:WaitForChild("Nav"))

local RaceCore = {}
RaceCore.__index = RaceCore

local function distance(ax, az, bx, bz)
	local dx, dz = ax - bx, az - bz
	return math.sqrt(dx * dx + dz * dz)
end

-- A position a real character can have: every coordinate an ordinary number.
local function sane(pos)
	local x, y, z = pos.x, pos.y, pos.z
	return x == x and y == y and z == z and math.abs(x) < 1e6 and math.abs(y) < 1e6 and math.abs(z) < 1e6
end

local function clamp(v, lo, hi)
	if v < lo then
		return lo
	elseif v > hi then
		return hi
	end
	return v
end

local function lcg(seed)
	local state = seed % 2147483647
	if state <= 0 then
		state = state + 2147483646
	end
	return function()
		state = (state * 16807) % 2147483647
		return (state - 1) / 2147483646
	end
end

--[[
	config : shared/Config
	layout : result of shared/Layout.build(config)
	random : function() -> number in [0, 1)   (injectable for tests; used for toys)
	seed   : number that makes this server's present positions differ from another's
]]
function RaceCore.new(config, layout, random, seed)
	local self = setmetatable({}, RaceCore)
	self.config = config
	self.layout = layout
	self.random = random or math.random
	self.seed = math.floor(seed or 1)
	self.phase = "Waiting"
	self.deadline = 0
	self.roundId = 0
	self.practice = false
	self.contest = false -- this race had opponents at some time (people or AI racers)
	self.humanContest = false -- ... and at least two of them were people
	self.rivalGapSince = nil -- since when a workshop has been free for an AI racer
	self.winnerId = nil
	self.winnerName = nil
	self.raceStartedAt = 0
	self.raceEndsAt = 0 -- when the time limit ends this race (0 = no limit / not racing)
	self.lastActivityAt = 0 -- last time any racer moved or used a prompt
	self.endReason = nil -- "Won" or "TimeUp" while the results are shown
	self.timeWarned = false
	self.idleWarned = false
	self.standings = {}
	self.players = {} -- [id] = player record
	self.found = {} -- [id] = { [toy key] = times found } during this visit (never read by the race rules except to avoid repeats)
	self.joinCounter = 0
	self.readyCounter = 0 -- the order in which people said they were ready
	self.departed = {} -- [id] = what a racer who left during this race had (so they can come back)
	-- how often the movement checks stepped in, and the most of the pace slack anyone used (for the server log and the tests)
	self.tooFast = { budget = 0, pace = 0, worst = 0 }
	self.events = {}
	self.gifts = {} -- [level][index] = { level, index, owner, out, tier, x, z (world), lx, lz (region) }
	self.deer = {} -- [level] = reindeer state (region coordinates)
	self.returns = {} -- presents waiting to reappear: { level, tier, at }
	self.toyByKey = {}
	self.toysByRarity = {}
	for _, toy in ipairs(config.TOYS) do
		self.toyByKey[toy.key] = toy
		self.toysByRarity[toy.rarity] = self.toysByRarity[toy.rarity] or {}
		table.insert(self.toysByRarity[toy.rarity], toy)
	end
	for level, region in ipairs(layout.regions) do
		self.gifts[level] = {}
		for index, spot in ipairs(region.gifts) do
			self.gifts[level][index] = {
				level = level,
				index = index,
				owner = nil,
				out = false,
				tier = spot.tier,
				x = spot.wx,
				z = spot.wz,
				lx = spot.x,
				lz = spot.z,
			}
		end
		self.deer[level] = { known = {} }
	end
	self:_resetWorld()
	return self
end

-- Events ---------------------------------------------------------------------

function RaceCore:_emit(event)
	table.insert(self.events, event)
end

function RaceCore:drainEvents()
	local events = self.events
	self.events = {}
	return events
end

function RaceCore:_notify(id, kind, data)
	local p = self.players[id]
	if p and p.bot then
		return -- AI racers have no screen
	end
	self:_emit({ type = "notify", id = id, kind = kind, data = data or {} })
end

function RaceCore:_notifyAll(kind, data)
	for _, p in ipairs(self:_sortedPlayers()) do
		self:_notify(p.id, kind, data)
	end
end

function RaceCore:_stat(id, key, amount, mode)
	local p = self.players[id]
	if p and p.bot then
		return -- nothing is ever counted for an AI racer
	end
	self:_emit({ type = "stat", id = id, key = key, amount = amount or 1, mode = mode or "add" })
end

-- Helpers ----------------------------------------------------------------------

function RaceCore:_sortedPlayers()
	local list = {}
	for _, p in pairs(self.players) do
		table.insert(list, p)
	end
	table.sort(list, function(a, b)
		return a.joinSeq < b.joinSeq
	end)
	return list
end

function RaceCore:_racers()
	local list = {}
	for _, p in ipairs(self:_sortedPlayers()) do
		if p.racing then
			table.insert(list, p)
		end
	end
	return list
end

function RaceCore:playerCount()
	local n = 0
	for _ in pairs(self.players) do
		n = n + 1
	end
	return n
end

-- People only. An AI racer never keeps a race, or a server, going by itself.
function RaceCore:humanCount()
	local n = 0
	for _, p in pairs(self.players) do
		if not p.bot then
			n = n + 1
		end
	end
	return n
end

-- AI racers -------------------------------------------------------------------

function RaceCore:rivalsOn()
	local config = self.config
	return config.RIVALS_ENABLED == true and type(config.RIVAL_ROSTER) == "table" and #config.RIVAL_ROSTER > 0
end

function RaceCore:_rivalList()
	local list = {}
	for _, p in ipairs(self:_sortedPlayers()) do
		if p.bot then
			table.insert(list, p)
		end
	end
	return list
end

-- The next name on the list that is not in the game.
function RaceCore:_freeRival()
	local roster = self.config.RIVAL_ROSTER
	local first = (self.seed + self.roundId) % #roster
	for i = 0, #roster - 1 do
		local entry = roster[(first + i) % #roster + 1]
		if not self.players["AI:" .. entry.key] then
			return entry
		end
	end
	return nil
end

function RaceCore:_addRival(entry)
	self.joinCounter = self.joinCounter + 1
	local id = "AI:" .. entry.key
	local p = {
		id = id,
		name = entry.name .. " (AI)", -- marked wherever a name is shown
		bot = true,
		rival = entry.key,
		joinSeq = self.joinCounter,
		alive = true, -- no character to wait for: server/Rivals says where it is
		satOut = false,
		vx = 0,
		vz = 0,
	}
	self:_resetRoundStats(p)
	self.players[id] = p
	self.found[id] = {} -- a new start every time: nothing about an AI racer is kept
	self:_emit({ type = "rival", action = "joined", id = id, key = entry.key, name = p.name })
	return p
end

-- An AI racer leaves the game. Its present goes back where it was, and nothing
-- it had is passed on to anybody.
function RaceCore:_removeRival(p, reason)
	self:_releaseGift(p)
	self.players[p.id] = nil
	self.found[p.id] = nil
	for _, deer in ipairs(self.deer) do
		deer.known[p.id] = nil
	end
	if self.winnerId == p.id then
		self.winnerId = nil -- the name stays on the results screen
	end
	self:_emit({ type = "rival", action = "left", id = p.id, key = p.rival, reason = reason })
end

-- Between races: as many AI racers as there are workshops left over once every
-- person has one. Called often; does nothing when the number is already right.
function RaceCore:_syncRivals(now, place)
	local config = self.config
	local humans = self:humanCount()
	local wanted = 0
	if humans > 0 and self:rivalsOn() then
		local target = math.min(config.RIVAL_TARGET_RACERS or config.MAX_RACERS, config.MAX_RACERS)
		-- the people who will be in the race: with the headquarters, those who are
		-- ready (and one place is always kept for a person)
		local people = humans
		if config.LOBBY_READY ~= false then
			people = math.max(1, math.min(#self:_readyPeople(), config.MAX_RACERS))
		end
		wanted = math.min(math.max(0, target - people), #config.RIVAL_ROSTER)
	end
	local bots = self:_rivalList()
	for i = #bots, wanted + 1, -1 do
		self:_removeRival(bots[i], humans > 0 and "MadeWay" or "NobodyHere")
	end
	for _ = #bots + 1, wanted do
		local entry = self:_freeRival()
		if not entry then
			break
		end
		local p = self:_addRival(entry)
		if place then
			self:_place(p, now)
		end
	end
end

-- Which AI racer gives up its workshop when a person needs one: the one that is
-- furthest behind (so the least is lost), and of those one with empty hands.
function RaceCore:_rivalToReplace()
	local pick = nil
	for _, p in ipairs(self:_rivalList()) do
		if p.racing and p.slot then
			local better = pick == nil or p.completed < pick.completed
			if not better and p.completed == pick.completed then
				local carrying, pickCarrying = p.gift ~= nil, pick.gift ~= nil
				if carrying ~= pickCarrying then
					better = pickCarrying
				else
					better = p.joinSeq > pick.joinSeq
				end
			end
			if better then
				pick = p
			end
		end
	end
	return pick
end

-- A workshop stayed free during a race: an AI racer joins, at level one, the
-- way a person who arrives late does.
function RaceCore:_rivalJoinsRace(now)
	local entry = self:_freeRival()
	local slot = self:_freeSlot(nil)
	if not entry or not slot then
		return nil
	end
	local p = self:_addRival(entry)
	p.racing = true
	p.slot = slot
	p.lastProgressAt = now
	p.joinedLate = true
	self.practice = false
	self.contest = true
	for _, other in ipairs(self:_sortedPlayers()) do
		if other.id ~= p.id then
			self:_notify(other.id, "RacerJoined", { name = p.name, back = false, bot = true })
		end
	end
	self:_place(p, now)
	return p
end

function RaceCore:_resetDeer(level)
	local home = self.layout.regions[level].deerHome
	local deer = self.deer[level]
	deer.x, deer.z = home.x, home.z
	deer.hx, deer.hz = 0, 1 -- heading (unit vector), faces the village
	deer.mode = "sleep"
	deer.modeUntil = 0
	deer.cooldownUntil = 0
	deer.dirX, deer.dirZ = 0, 1
	deer.targetId = nil
	deer.known = {}
	deer.path = nil
	deer.slowUntil = 0
	deer.slowFactor = 1
	deer.height = 0
	deer.again = false
	deer.second = false
	deer.searchUntil = nil
	deer.lastX, deer.lastZ = nil, nil
	deer.lastSpecial = nil
	deer.dozeUntil = nil
	-- the searchlight (Beacon)
	deer.beamAt = nil
	deer.beamAngle, deer.beamMid, deer.beamArc, deer.beamT = nil, nil, nil, nil
	deer.beamSide = nil
	deer.beams, deer.marks = 0, 0
end

function RaceCore:_releaseGift(p)
	if p.gift then
		p.gift.owner = nil
		p.gift = nil
	end
	p.secured = false
	p.securedAt = nil
	p.carryAt = 0
	p.decoy = nil
	p.hideSpot = nil
	p.hideBlocked = nil
	p.hidden = false
	p.hideUntil = 0
	p.markUntil = nil -- the Star Mark goes with the present
end

function RaceCore:powerLevel(p, name)
	local power = self.config.POWERS[name]
	if not power or not p then
		return 0
	end
	return math.min(p.powers[name] or 0, #power.levels)
end

-- Running speed and head start follow from the passive powers.
function RaceCore:_applyStats(p)
	local config = self.config
	local swift = self:powerLevel(p, "Swift")
	local head = self:powerLevel(p, "HeadStart")
	p.speed = math.min(config.MAX_SPEED, config.BASE_SPEED + (swift > 0 and config.POWERS.Swift.levels[swift].speed or 0))
	p.grace = math.min(config.MAX_GRACE, config.BASE_GRACE + (head > 0 and config.POWERS.HeadStart.levels[head].grace or 0))
end

function RaceCore:_shieldMax(p)
	local level = self:powerLevel(p, "Shield")
	return level > 0 and self.config.POWERS.Shield.levels[level].charges or 0
end

-- How many power buttons may be pressed while carrying one present.
function RaceCore:sparkMax(p)
	local level = self:powerLevel(p, "Spark")
	-- (a level may set its own number: the presents of Dasher and Blitzen hold one spark, not two)
	local own = self.config.LEVELS[p.level] and self.config.LEVELS[p.level].sparks
	return (own or self.config.MAGIC_PER_PRESENT or 2) + (level > 0 and self.config.POWERS.Spark.levels[level].sparks or 0)
end

-- The game itself is about to move this character (a test puppet being placed,
-- for example): the next position report is not held against the player.
function RaceCore:movedByGame(id)
	local p = self.players[id]
	if p then
		p.lastX, p.lastZ = nil, nil
		p.anchor = nil
		p.budget = math.max(p.budget or 0, self.config.MOVE_BUDGET_STUDS)
		self:_paceReset(p, self.config.MOVE_BUDGET_STUDS)
	end
end

-- Sustained pace ------------------------------------------------------------------
-- A racer earns ground at the speed their legs allow (times MOVE_PACE_TOLERANCE)
-- and spends it by moving. Ground that is not used is kept, up to about the
-- burst the budget allows, so steps that a connection held back and then
-- delivers in one lump have already been paid for. A racer can therefore never
-- be more than the tolerance plus MOVE_PACE_SLACK studs ahead of their legs.
-- Ground covered is measured in half-second pieces as the straight line from
-- where the piece began, so that small wobbles in how a position arrives do
-- not add up.
local PACE_SLICE = 0.5

-- Start counting afresh. `credit` is ground the racer may cover at once.
-- `graceSpeed` is the speed their device may still be using for a moment
-- (a grab makes a racer slower, and that news takes time to arrive).
function RaceCore:_paceReset(p, credit, graceSpeed, now)
	p.pace = {
		bank = credit or 0,
		graceSpeed = graceSpeed or 0,
		graceUntil = graceSpeed and now and (now + (self.config.MOVE_PACE_LAG or 0)) or 0,
	}
end

-- Adds this step and returns true when the racer has covered more ground than
-- anyone running at their speed could. `elapsed` is real time.
function RaceCore:_paceOver(p, now, elapsed, pos, lastX, lastZ, burst)
	local config = self.config
	local tolerance = config.MOVE_PACE_TOLERANCE or 0
	if tolerance <= 0 then
		return false
	end
	local pace = p.pace
	if not pace then
		self:_paceReset(p, config.MOVE_BUDGET_STUDS)
		pace = p.pace
	end
	local speed = self:desiredSpeed(p.id, now)
	if now < pace.graceUntil and pace.graceSpeed > speed then
		speed = pace.graceSpeed
	end
	if not pace.fromX or now - pace.fromAt >= PACE_SLICE then
		pace.fromX, pace.fromZ, pace.fromAt, pace.charged = lastX, lastZ, now, 0
	end
	local chord = distance(pos.x, pos.z, pace.fromX, pace.fromZ)
	local moved = chord - pace.charged
	pace.charged = chord
	-- Earn, spend, then cap: a long server step is never held against anyone.
	-- What may be kept is the budget's burst less the slack, so that a lump of
	-- steps the budget forgives is forgiven here too, and no bigger one.
	local slack = config.MOVE_PACE_SLACK or 10
	pace.bank = math.min(math.max(0, burst - slack), pace.bank + speed * tolerance * elapsed - moved)
	local over = -pace.bank
	if over > self.tooFast.worst then
		self.tooFast.worst = over
	end
	return over > slack
end

function RaceCore:_resetRoundStats(p)
	self:_releaseGift(p)
	p.racing = false
	p.slot = nil
	p.level = 1
	p.completed = 0
	p.lives = self.config.LIVES
	p.toys = {}
	p.powers = {}
	p.cooldowns = {}
	p.shield = 0
	p.sparks = self:sparkMax(p)
	p.pushedBack = 0
	p.anchor = nil
	p.zoomUntil, p.zoomSpeed = 0, 0
	p.dashUntil, p.dashSpeed = 0, 0
	p.timeoutUntil = 0
	p.inArena = false
	p.catches = 0
	p.lastProgressAt = 0
	p.pending = nil
	p.budget = self.config.MOVE_BUDGET_STUDS
	p.pace = nil
	p.pushedNow = nil
	p.diedAt = nil
	p.idleX, p.idleZ = nil, nil
	p.joinedLate = false
	p.ground = 1
	p.pad = nil
	p.held = false
	p.atStart = nil
	p.securedAt = nil
	p.safeNow = false
	self:_applyStats(p)
end

-- Santa's Race Headquarters ------------------------------------------------------

-- Does this person want to be in a race? (With the headquarters switched off, everybody does.)
function RaceCore:_wants(p)
	return not p.bot and (self.config.LOBBY_READY == false or p.ready == true)
end

-- The people who are ready, in the order they will be given places: whoever sat
-- out the last race first, then in the order they said so.
function RaceCore:_readyPeople()
	local list = {}
	for _, p in pairs(self.players) do
		if self:_wants(p) then
			table.insert(list, p)
		end
	end
	table.sort(list, function(a, b)
		if a.satOut ~= b.satOut then
			return a.satOut
		end
		local ar, br = a.readySeq or a.joinSeq, b.readySeq or b.joinSeq
		if ar ~= br then
			return ar < br
		end
		return a.joinSeq < b.joinSeq
	end)
	return list
end

-- Everybody who would be in a race that started now: people first, then AI racers.
function RaceCore:_lineUp()
	local list = self:_readyPeople()
	for i = #list, self.config.MAX_RACERS + 1, -1 do
		list[i] = nil
	end
	for _, p in ipairs(self:_rivalList()) do
		if #list < self.config.MAX_RACERS then
			table.insert(list, p)
		end
	end
	return list
end

-- Before a race: everybody who will be in it stands on the start line, one
-- place each. With nobody ready yet the first place is kept free for a person.
function RaceCore:_assignPads(now, placeAll)
	if self.config.LOBBY_READY == false then
		return
	end
	local lineUp = self:_lineUp()
	local people = 0
	for _, p in ipairs(lineUp) do
		if not p.bot then
			people = people + 1
		end
	end
	local onLine = {}
	for index, p in ipairs(lineUp) do
		local pad = index
		if p.bot and people == 0 then
			pad = math.min(index + 1, self.config.MAX_RACERS)
		end
		onLine[p] = true
		if p.pad ~= pad or placeAll then
			p.pad = pad
			self:_place(p, now)
		end
	end
	for _, p in ipairs(self:_sortedPlayers()) do
		if not onLine[p] and (p.pad ~= nil or placeAll) then
			p.pad = nil
			p.held = false
			self:_place(p, now)
		end
	end
end

-- "I am ready to race" (the READY TO RACE button). Before a race it puts the
-- person on the start line; during one, into the race at level one.
function RaceCore:requestReady(id, now)
	local p = self.players[id]
	if not p or p.bot then
		return false, "NoSuchPlayer"
	end
	if self.config.LOBBY_READY == false then
		return false, "AlwaysReady"
	end
	if self.phase == "Racing" and p.racing then
		return false, "AlreadyRacing"
	end
	if p.ready then
		return false, (self.phase == "Racing" and p.satOut) and "RaceFull" or "AlreadyReady"
	end
	self.readyCounter = self.readyCounter + 1
	p.ready = true
	p.readySeq = self.readyCounter
	self:_touch(now, p)
	if self.phase == "Racing" then
		self:_joinRunningRace(p, now)
		if p.racing then
			self:_place(p, now)
		elseif not self.practice then
			self:_notify(p.id, "RaceFull", {}) -- (somebody practising alone: a race together starts instead)
		end
	elseif self.phase == "Lobby" or self.phase == "Countdown" then
		self:_stepLobby(now)
	end
	return true
end

-- How many people are here and how many of them are ready (for the screens).
function RaceCore:lobbyCounts()
	local here, ready = 0, 0
	for _, p in pairs(self.players) do
		if not p.bot then
			here = here + 1
			if self:_wants(p) or (self.phase == "Racing" and p.racing) then
				ready = ready + 1
			end
		end
	end
	return here, ready
end

-- Between races. Called every step while nobody is racing.
function RaceCore:_stepLobby(now)
	local config = self.config
	local lobby = config.LOBBY_READY ~= false
	self:_syncRivals(now, not lobby) -- (with the headquarters, _assignPads places them)
	local ready = self:_readyPeople()
	if #ready == 0 then
		if self.phase == "Countdown" then
			-- whoever was ready has gone
			self.phase = "Lobby"
			self.deadline = 0
			for _, p in pairs(self.players) do
				p.held = false
			end
		end
	elseif self.phase == "Lobby" then
		self.phase = "Countdown"
		self.deadline = now + (config.LOBBY_WAIT_SECONDS or 20)
	end
	if not lobby then
		if self.phase == "Countdown" and now >= self.deadline then
			self:_beginRound(now)
		end
		return
	end
	local final = config.READY_COUNTDOWN_SECONDS or 5
	if self.phase == "Countdown" and #ready >= math.min(self:humanCount(), config.MAX_RACERS) then
		-- everybody here is ready: no reason to wait
		self.deadline = math.min(self.deadline, now + final)
	end
	self:_assignPads(now)
	if self.phase == "Countdown" then
		if now >= self.deadline then
			self:_beginRound(now)
		elseif now >= self.deadline - final then
			-- on your marks: the racers are held on the line for the last few seconds
			for _, p in ipairs(self:_lineUp()) do
				if not p.held then
					p.held = true
					self:_place(p, now)
				end
			end
		end
	end
end

-- Back to headquarters: after the results, or when a race was abandoned.
function RaceCore:_enterLobby(now)
	if self.config.LOBBY_READY == false then
		self:_startCountdown(now, self.config.COUNTDOWN_SECONDS)
		return
	end
	self.phase = "Lobby"
	self.deadline = 0
	self.practice = false
	self.winnerId = nil
	self.winnerName = nil
	self.endReason = nil
	self.raceEndsAt = 0
	self.standings = {}
	self.departed = {}
	self:_resetWorld()
	for _, p in ipairs(self:_sortedPlayers()) do
		self:_resetRoundStats(p)
	end
	self:_syncRivals(now)
	self:_assignPads(now, true)
end

-- A racer did something (moved, used a prompt): the race is not abandoned.
function RaceCore:_touch(now, p)
	if p and p.bot then
		return -- an AI racer running about does not make an abandoned race a played one
	end
	self.lastActivityAt = now
	self.idleWarned = false
end

-- Ask the server script to move a character. Until the character is observed
-- near the destination the racer's zone checks are paused, so a stale position
-- report can never be mistaken for anything else.
function RaceCore:_teleport(p, spot, now, lookAt)
	if not p.alive then
		return -- characterSpawned will place them
	end
	p.pending = {
		x = spot.x,
		y = spot.y,
		z = spot.z,
		lookAt = lookAt,
		retryAt = now + self.config.TELEPORT_RETRY_SECONDS,
		tries = 0,
	}
	p.lastX, p.lastZ = nil, nil
	p.vx, p.vz = 0, 0
	p.anchor = nil
	self:_emit({ type = "teleport", id = p.id, x = spot.x, y = spot.y, z = spot.z, lookAt = lookAt })
end

-- A standing place by the tree that nobody else has (there are ten; with more
-- than ten in the game two may share).
function RaceCore:_lobbySpotFor(p)
	local n = 10
	local taken = {}
	for _, other in pairs(self.players) do
		if other ~= p and other.lobbySpot then
			taken[other.lobbySpot] = true
		end
	end
	local index = p.lobbySpot
	if not index or taken[index] then
		index = (p.joinSeq - 1) % n + 1
		for i = 0, n - 1 do
			local try = (index - 1 + i) % n + 1
			if not taken[try] then
				index = try
				break
			end
		end
		p.lobbySpot = index
	end
	return self.layout.lobbySpot(index)
end

-- Put a player wherever the current phase says they belong.
function RaceCore:_place(p, now)
	local layout = self.layout
	local start = layout.start
	local village = layout.village
	if self.phase == "Racing" and p.racing and p.slot then
		local back = p.diedAt
		p.diedAt = nil
		local region = layout.regions[p.level]
		if back and p.gift and p.secured then
			-- a present that is already safe is kept; they come back where they were
			self:_teleport(p, back, now, { x = back.x * 2, z = back.z * 2 })
		elseif p.atStart then
			-- the start of their race: their place on the start line
			if p.alive then
				p.atStart = nil
			end
			self:_teleport(p, start.pads[p.slot], now, start.lookAt)
		else
			-- a new character in the middle of a race: at the way into their region
			self:_teleport(p, region.camp(p.slot), now, region.toWorld(0, 0, -30))
		end
		return
	end
	if self.phase == "Results" and self.endReason == "Won" then
		-- the ceremony: the first three on the podium, everybody else looking on
		for place = 1, math.min(3, #self.standings) do
			if self.standings[place].id == p.id then
				self:_teleport(p, village.podiums[place], now, village.podiumLookAt)
				return
			end
		end
		self:_teleport(p, self:_lobbySpotFor(p), now, village.podium)
		return
	end
	if p.pad and (self.phase == "Lobby" or self.phase == "Countdown") then
		self:_teleport(p, start.pads[p.pad], now, start.lookAt)
		return
	end
	self:_teleport(p, self:_lobbySpotFor(p), now, start.lookAt)
end

-- Player lifecycle ---------------------------------------------------------------

function RaceCore:_freeSlot(preferred)
	local used = {}
	for _, p in pairs(self.players) do
		if p.racing and p.slot then
			used[p.slot] = true
		end
	end
	if preferred and not used[preferred] then
		return preferred
	end
	for slot = 1, self.config.MAX_RACERS do
		if not used[slot] then
			return slot
		end
	end
	return nil
end

function RaceCore:addPlayer(id, name, now)
	if self.players[id] then
		return
	end
	self.joinCounter = self.joinCounter + 1
	local p = {
		id = id,
		name = name or tostring(id),
		joinSeq = self.joinCounter,
		alive = false,
		satOut = false,
		vx = 0,
		vz = 0,
	}
	self:_resetRoundStats(p)
	p.ready = self.config.LOBBY_READY == false -- (with the headquarters: when they press READY TO RACE)
	self.players[id] = p
	self.found[id] = self.found[id] or {}
	if self.phase == "Waiting" then
		if self.config.LOBBY_READY == false then
			self.phase = "Countdown"
			self.deadline = now + self.config.COUNTDOWN_SECONDS
		else
			self:_enterLobby(now)
		end
	elseif self.phase == "Racing" then
		-- somebody whose connection dropped carries on at once; a newcomer joins
		-- when they are ready (straight away, with the headquarters switched off)
		local back = self.departed[id]
		if self:_wants(p) or (back and back.roundId == self.roundId) then
			self:_joinRunningRace(p, now)
		end
	elseif self.phase == "Results" then
		p.satOut = self.config.LOBBY_READY == false -- first in line for the next race
	end
end

-- Somebody arrived while a race is running. They are not left on their own:
--   * a racer who dropped out of THIS race and came back carries on where they were
--   * a newcomer joins the race straight away at level one, if a workshop is free
--   * a newcomer who finds one player practising alone gets a fresh race together
--     (the step loop sees them waiting and starts the countdown)
function RaceCore:_joinRunningRace(p, now)
	local back = self.departed[p.id] or p.returning
	self.departed[p.id] = nil
	if back and back.roundId ~= self.roundId then
		back = nil
	end
	if self.config.LATE_JOIN == false or (self.practice and not back) then
		p.satOut = true
		return
	end
	local slot = self:_freeSlot(back and back.slot or nil)
	if back and back.slot and slot ~= back.slot then
		-- an AI racer moved into their workshop while they were away: it makes way
		for _, other in ipairs(self:_rivalList()) do
			if other.racing and other.slot == back.slot then
				self:_removeRival(other, "MadeWay")
				slot = back.slot
				break
			end
		end
	end
	if not slot then
		-- every workshop is taken. A person always comes before an AI racer.
		local rival = self:_rivalToReplace()
		if rival then
			slot = rival.slot
			self:_removeRival(rival, "MadeWay")
		end
	end
	if not slot then
		-- taken by people: first in line for one that frees up, or for the next race
		p.satOut = true
		p.returning = back
		return
	end
	p.satOut = false
	p.returning = nil
	p.racing = true
	p.slot = slot
	p.lastProgressAt = now
	p.joinedLate = true
	p.atStart = back == nil or nil -- a newcomer starts on the line; somebody coming back, at their region
	if self.config.LOBBY_READY ~= false then
		p.ready = false -- that wish has been granted
	end
	if back then
		p.level = back.level
		p.completed = back.completed
		p.lives = back.lives
		p.toys = back.toys
		p.powers = back.powers
		p.cooldowns = back.cooldowns
		p.shield = back.shield
		p.catches = back.catches
		p.timeoutUntil = back.timeoutUntil
		p.lastProgressAt = back.lastProgressAt
		p.joinedLate = back.joinedLate
		self:_applyStats(p)
	end
	if self.practice then
		self.practice = false -- the race has two racers again
	end
	self.contest = true
	local people = 0
	for _, other in pairs(self.players) do
		if other.racing and not other.bot then
			people = people + 1
		end
	end
	if people > 1 then
		self.humanContest = true
	end
	for _, other in ipairs(self:_sortedPlayers()) do
		if other.id ~= p.id then
			self:_notify(other.id, "RacerJoined", { name = p.name, back = back ~= nil })
		end
	end
	self:_notify(p.id, "RaceStart", { practice = false, racing = true, late = true, back = back ~= nil })
	self:_touch(now)
end

function RaceCore:removePlayer(id, now)
	local p = self.players[id]
	if not p then
		return
	end
	if self.phase == "Racing" and p.racing then
		-- Remember where they were, in case the connection dropped and they come
		-- straight back. Leaving while carrying an unsecured present costs the
		-- same as being caught, so leaving and returning never dodges a penalty.
		local lives, catches, timeoutUntil = p.lives, p.catches, p.timeoutUntil
		if p.gift and not p.secured then
			lives = lives - 1
			catches = catches + 1
			if lives <= 0 then
				lives = 0
				timeoutUntil = now + self.config.TIMEOUT_SECONDS
			end
		end
		self.departed[id] = {
			roundId = self.roundId,
			slot = p.slot,
			level = p.level,
			completed = p.completed,
			lives = lives,
			toys = p.toys,
			powers = p.powers,
			cooldowns = p.cooldowns,
			shield = p.shield,
			catches = catches,
			timeoutUntil = timeoutUntil,
			lastProgressAt = p.lastProgressAt,
			joinedLate = p.joinedLate,
		}
	end
	self:_releaseGift(p)
	self.players[id] = nil
	for _, deer in ipairs(self.deer) do
		deer.known[id] = nil
	end
	if self.winnerId == id then
		-- keep the winner's name on the results screen, but nothing to place
		self.winnerId = nil
	end
end

function RaceCore:characterSpawned(id, now)
	local p = self.players[id]
	if not p then
		return
	end
	p.alive = true
	p.x, p.y, p.z = nil, nil, nil
	self:_place(p, now)
end

-- Death, reset or character removal. Losing your character while carrying an
-- unsecured present counts as a catch, so resetting can never dodge a penalty.
function RaceCore:characterDied(id, now)
	local p = self.players[id]
	if not p or not p.alive then
		return
	end
	p.alive = false
	-- where they were; if the game was moving them, where it was sending them
	-- (never a place the movement checks have not accepted)
	local x, z = p.x, p.z
	if p.pending then
		x, z = p.pending.x, p.pending.z
	end
	p.pending = nil
	p.x, p.y, p.z = nil, nil, nil
	p.diedAt = nil
	if self.phase == "Racing" and p.racing then
		if p.gift and not p.secured then
			self:_catch(p, now, "Reset")
		elseif p.gift and x then
			-- a present that is already safe is kept, but the walk to the
			-- workshop is not skipped: they come back where they were
			p.diedAt = { x = x, y = self.layout.spawnHeight + 0.2, z = z }
		end
		p.inArena = false
	end
end

-- Phase changes ------------------------------------------------------------------

-- Which presents are out. A different mix every race.
function RaceCore:_resetWorld()
	local rand = lcg(self.seed * 31 + self.roundId * 7919 + 17)
	self.returns = {}
	for level in ipairs(self.layout.regions) do
		local byTier = {}
		for _, gift in ipairs(self.gifts[level]) do
			gift.owner = nil
			gift.out = false
			byTier[gift.tier] = byTier[gift.tier] or {}
			table.insert(byTier[gift.tier], gift)
		end
		for tier, list in pairs(byTier) do
			-- shuffle, then put the first few out
			for i = #list, 2, -1 do
				local j = 1 + math.floor(rand() * i)
				list[i], list[j] = list[j], list[i]
			end
			local wanted = self.config.GIFTS_OUT[tier] or #list
			for i = 1, math.min(wanted, #list) do
				list[i].out = true
			end
		end
		self:_resetDeer(level)
	end
	self.spawnRandom = rand
end

function RaceCore:_startCountdown(now, seconds)
	self.phase = "Countdown"
	self.deadline = now + seconds
	self.practice = false
	self.winnerId = nil
	self.winnerName = nil
	self.endReason = nil
	self.raceEndsAt = 0
	self.standings = {}
	self.departed = {}
	self:_resetWorld()
	self:_syncRivals(now)
	for _, p in ipairs(self:_sortedPlayers()) do
		self:_resetRoundStats(p)
		self:_place(p, now)
	end
end

function RaceCore:_beginRound(now)
	self:_syncRivals(now)
	local everyone = self:_sortedPlayers()
	if self:humanCount() == 0 then
		self.phase = "Waiting"
		self.deadline = 0
		return
	end
	-- People who are ready first: whoever sat out the last race, then the order in
	-- which they said so. AI racers take the places that are left. People who are
	-- not ready stay at headquarters (they can join this race later).
	local order = {}
	for index, p in ipairs(self:_readyPeople()) do
		order[p] = index
	end
	if next(order) == nil then
		-- nobody is ready after all: no race
		self.phase = "Lobby"
		self.deadline = 0
		return
	end
	local lobby = self.config.LOBBY_READY ~= false
	table.sort(everyone, function(a, b)
		local aBot, bBot = a.bot == true, b.bot == true
		if aBot ~= bBot then
			return bBot
		end
		local ao, bo = order[a] or math.huge, order[b] or math.huge
		if ao ~= bo then
			return ao < bo
		end
		return a.joinSeq < b.joinSeq
	end)
	self.roundId = self.roundId + 1
	self.departed = {}
	self.phase = "Racing"
	self.deadline = 0
	self.winnerId = nil
	self.winnerName = nil
	self.endReason = nil
	self.standings = {}
	self.raceStartedAt = now
	self.lastActivityAt = now
	self.timeWarned = false
	self.idleWarned = false
	local limit = self.config.RACE_TIME_LIMIT_SECONDS or 0
	self.raceEndsAt = limit > 0 and now + limit or 0
	self:_resetWorld()
	self.rivalGapSince = nil
	local racers, people = 0, 0
	for _, p in ipairs(everyone) do
		self:_resetRoundStats(p)
		if (p.bot or order[p]) and racers < self.config.MAX_RACERS then
			racers = racers + 1
			people = people + (p.bot and 0 or 1)
			p.racing = true
			p.slot = racers
			p.satOut = false
			p.lastProgressAt = now
			p.atStart = true
			if lobby and not p.bot then
				p.ready = false -- being in this race is what they were ready for
			end
		else
			-- no place left: first in line. (Somebody who is not ready is not waiting for anything.)
			p.satOut = p.bot or order[p] ~= nil
		end
	end
	self.practice = racers == 1
	-- A race that had opponents at any time counts as a race for whoever
	-- finishes it, even if the others have left by then.
	self.contest = racers > 1
	self.humanContest = people > 1
	for _, p in ipairs(everyone) do
		self:_place(p, now)
		self:_notify(p.id, "RaceStart", { practice = self.practice, racing = p.racing, rivals = racers - people })
	end
end

function RaceCore:_computeStandings()
	local racers = self:_racers()
	table.sort(racers, function(a, b)
		if a.completed ~= b.completed then
			return a.completed > b.completed
		end
		if a.lastProgressAt ~= b.lastProgressAt then
			return a.lastProgressAt < b.lastProgressAt
		end
		return a.joinSeq < b.joinSeq
	end)
	local standings = {}
	for place, p in ipairs(racers) do
		standings[place] = {
			place = place,
			id = p.id,
			name = p.name,
			bot = p.bot or nil,
			completed = p.completed,
			toys = #p.toys,
			catches = p.catches,
		}
	end
	return standings
end

-- Ends the race and shows the results. `winner` is the racer who finished the
-- last level, or nil when the time limit ended the race (nobody wins then:
-- the approved rule is that only finishing the last level wins).
function RaceCore:_endRace(now, winner, reason)
	if self.phase ~= "Racing" then
		return -- a race can only ever end once
	end
	self.phase = "Results"
	self.deadline = now + self.config.RESULTS_SECONDS
	self.winnerId = winner and winner.id or nil
	self.winnerName = winner and winner.name or nil
	self.endReason = reason
	self.raceEndsAt = 0
	self.standings = self:_computeStandings()
	local seconds = now - self.raceStartedAt
	-- does it count as a race in the Toy Book? Against people, always; against
	-- AI racers only, if Config.RIVAL_RACES_COUNT says so. (Nothing is ever
	-- counted for the AI racers themselves: see _stat.)
	local counts = self.contest and (self.humanContest or self.config.RIVAL_RACES_COUNT ~= false)
	for _, p in ipairs(self:_racers()) do
		-- an unopened present does not carry over; everything returns to the regions
		self:_releaseGift(p)
		p.inArena = false
		p.timeoutUntil = 0
		p.zoomUntil, p.dashUntil = 0, 0
		if not counts then
			self:_stat(p.id, "PracticeRuns", 1)
		else
			self:_stat(p.id, "RacesPlayed", 1)
		end
	end
	if winner then
		if counts then
			self:_stat(winner.id, "Wins", 1)
		end
		self:_stat(winner.id, "BestTime", seconds, "min")
		self:_stat(winner.id, "Finishes", 1)
		if winner.catches == 0 then
			self:_stat(winner.id, "CleanFinishes", 1)
		end
	end
	self:_resetWorld()
	for _, p in ipairs(self:_sortedPlayers()) do
		self:_place(p, now)
		self:_notify(p.id, "RaceOver", {
			reason = reason,
			winner = winner and winner.name or nil,
			winnerId = winner and winner.id or nil,
			winnerBot = winner ~= nil and winner.bot == true,
			practice = not self.contest,
			seconds = seconds,
			standings = self.standings,
		})
	end
end

function RaceCore:_finish(winner, now)
	self:_endRace(now, winner, "Won")
end

-- Catching -------------------------------------------------------------------

function RaceCore:_catch(p, now, cause)
	local level = p.level
	self:_releaseGift(p)
	p.inArena = false
	p.lives = p.lives - 1
	p.catches = p.catches + 1
	p.lastCatchCause = cause
	p.zoomUntil, p.dashUntil = 0, 0
	self:_stat(p.id, "TimesCaught", 1)
	local timedOut = p.lives <= 0
	if timedOut then
		p.lives = 0
		p.timeoutUntil = now + self.config.TIMEOUT_SECONDS
		self:_notify(p.id, "Timeout", { seconds = self.config.TIMEOUT_SECONDS, cause = cause })
	else
		self:_notify(p.id, "Caught", { lives = p.lives, cause = cause })
	end
	if p.alive and p.slot then
		-- a gentle pop back to the edge of the village, at the way into the region:
		-- ready to try again (a time-out is sat out there too)
		local region = self.layout.regions[level]
		self:_teleport(p, region.camp(p.slot), now, region.toWorld(0, 0, -30))
	end
end

-- The reindeer reached this player. A Lucky Shield takes the hit instead - if
-- there is a magic spark left for it: the shield counts towards the magic that
-- may be used on one present, like the buttons do.
function RaceCore:_reindeerCatch(p, deer, now, level, how)
	if p.shield > 0 and (p.sparks or 0) > 0 then
		p.shield = p.shield - 1
		p.sparks = p.sparks - 1
		deer.mode = "recover"
		deer.modeUntil = now + self.config.SHIELD_DIZZY_SECONDS * (self.config.LEVELS[level].magic or 1)
		deer.cooldownUntil = math.max(deer.cooldownUntil, deer.modeUntil + 0.3)
		deer.again = false
		deer.second = false
		deer.height = 0
		self:_notify(p.id, "ShieldSaved", { left = p.shield, sparks = p.sparks })
		return false
	end
	local region = self.layout.regions[level]
	local lx, lz = region.toLocal(p.x, p.z)
	-- kept for tuning and tests: how the catch happened
	p.lastCatchInfo = { mode = how or deer.mode, after = now - p.carryAt, home = distance(p.x, p.z, 0, 0) - self.config.VILLAGE_RADIUS, x = lx, z = lz }
	self:_catch(p, now, "Reindeer")
	return true
end

-- Requests (every one is validated here) ------------------------------------------

function RaceCore:_canAct(p)
	if self.phase ~= "Racing" then
		return false, "NotRacing"
	end
	if not p or not p.racing then
		return false, "NotARacer"
	end
	if not p.alive then
		return false, "NoCharacter"
	end
	if p.timeoutUntil > 0 then
		return false, "TimedOut"
	end
	if p.pending then
		return false, "Travelling"
	end
	return true
end

-- A request is judged on where the character is at that instant, which the
-- movement checks may not have seen yet. The last few steps are paid for from
-- the budget here; anything longer is refused (the next step deals with it), so
-- that jumping to a present or a chest and pressing in the same instant gains
-- nothing. Returns false when the position cannot be used.
function RaceCore:_arrive(p, pos)
	if not pos or not sane(pos) then
		return false
	end
	if not p.lastX then
		return true -- not seen since the game placed them: the next step starts from here
	end
	local moved = distance(pos.x, pos.z, p.lastX, p.lastZ)
	if moved > (self.config.REQUEST_STEP_STUDS or 8) or moved > p.budget then
		return false
	end
	p.budget = p.budget - moved
	if p.pace then
		p.pace.bank = p.pace.bank - moved
		p.pace.fromX = nil -- measure from here
	end
	p.lastX, p.lastZ = pos.x, pos.z
	return true
end

function RaceCore:requestGrab(id, level, index, pos, now)
	local p = self.players[id]
	local ok, why = self:_canAct(p)
	if not ok then
		return false, why
	end
	if p.level ~= level then
		return false, "WrongRegion"
	end
	if p.gift then
		return false, "AlreadyCarrying"
	end
	local gift = self.gifts[level] and self.gifts[level][index]
	if not gift or not gift.out then
		return false, "NoSuchPresent"
	end
	if gift.owner ~= nil then
		return false, "AlreadyTaken"
	end
	if not pos or not sane(pos) or not (distance(pos.x, pos.z, gift.x, gift.z) <= self.config.INTERACT_RANGE) then
		return false, "TooFar"
	end
	if not self:_arrive(p, pos) then
		return false, "TooFar"
	end
	local speedBefore = self:desiredSpeed(id, now)
	gift.owner = id
	p.gift = gift
	p.secured = false
	p.carryAt = now
	-- A Zoom or Dash that is still running was a press for this present too.
	p.sparks = self:sparkMax(p)
	if now < p.zoomUntil then
		p.sparks = math.max(0, p.sparks - 1)
	end
	if now < p.dashUntil then
		p.sparks = math.max(0, p.sparks - 1)
	end
	p.budget = math.min(p.budget, self.config.MOVE_BUDGET_STUDS)
	-- from this moment the pace is counted afresh: time spent standing about
	-- before the grab does not buy a faster run home. For a moment their device
	-- may still be running at the speed of empty hands.
	self:_paceReset(p, 0, speedBefore, now)
	-- Taking a present wakes the reindeer. A reindeer that was fast asleep needs a moment longer.
	local deer = self.deer[level]
	p.wakeExtra = deer.mode == "sleep" and (self.config.LEVELS[level].yawn or 0) or 0
	deer.known[id] = true
	self:_notify(p.id, "Grabbed", { level = level, tier = gift.tier })
	self:_touch(now, p)
	return true
end

-- Picks a toy for this player. Within the rarity that was rolled, toys the
-- player has not found yet during this visit come first.
function RaceCore:_rollToy(p, tier)
	local config = self.config
	local chances = config.TIER_CHANCES[tier] or config.TIER_CHANCES.green
	local roll = self.random()
	local rarity = nil
	local acc = 0
	for _, name in ipairs(config.RARITY_ORDER) do
		acc = acc + (chances[name] or 0)
		if roll < acc and self.toysByRarity[name] then
			rarity = name
			break
		end
	end
	rarity = rarity or config.RARITY_ORDER[1]
	local pool = self.toysByRarity[rarity]
	local wanted = config.FIRST_TOY_POWERS
	if wanted and #p.toys == 0 then
		-- The first toy of a race has a button to press, for everybody alike: a toy
		-- of the rarity that was rolled, or the nearest less rare one that has such a toy.
		local from = 1
		for index, name in ipairs(config.RARITY_ORDER) do
			if name == rarity then
				from = index
			end
		end
		for index = from, 1, -1 do
			local candidates = {}
			for _, toy in ipairs(self.toysByRarity[config.RARITY_ORDER[index]] or {}) do
				for _, give in ipairs(toy.gives) do
					for _, power in ipairs(wanted) do
						if give[1] == power and candidates[#candidates] ~= toy then
							table.insert(candidates, toy)
						end
					end
				end
			end
			if #candidates > 0 then
				pool = candidates
				break
			end
		end
	end
	local found = self.found[p.id] or {}
	local fresh = {}
	for _, toy in ipairs(pool) do
		if not found[toy.key] then
			table.insert(fresh, toy)
		end
	end
	local from = #fresh > 0 and fresh or pool
	local pick = from[clamp(1 + math.floor(self.random() * #from), 1, #from)]
	return pick, #fresh > 0
end

-- Gives the toy's powers to the player. Returns what changed, for the screen.
function RaceCore:_giveToy(p, toy)
	local config = self.config
	local gains = {}
	local improved = false
	local heart = false
	for _, give in ipairs(toy.gives) do
		local name, points = give[1], give[2]
		if name == "Heart" then
			if p.lives < config.LIVES then
				p.lives = p.lives + 1
				heart = true
			end
		else
			local before = self:powerLevel(p, name)
			p.powers[name] = (p.powers[name] or 0) + points
			local after = self:powerLevel(p, name)
			if after > before then
				improved = true
				table.insert(gains, { power = name, level = after, was = before })
			end
		end
	end
	-- A repeat that could not make anything stronger is still worth having.
	local bonus = false
	if not improved and not heart and p.lives < config.LIVES then
		p.lives = p.lives + 1
		bonus = true
	end
	self:_applyStats(p)
	p.shield = self:_shieldMax(p) -- opening a present brings the Lucky Shield back
	return gains, heart or bonus
end

-- "Open my present" (the OPEN PRESENT button). The only present a racer can
-- open is the one the rules saw them take and carry over the safe line, and
-- only while they are inside the safe zone.
function RaceCore:requestOpen(id, pos, now)
	local p = self.players[id]
	local ok, why = self:_canAct(p)
	if not ok then
		return false, why
	end
	if not p.gift or p.gift.owner ~= id then
		return false, "NoPresent"
	end
	if not p.secured then
		return false, "NotSafeYet"
	end
	if not pos or not sane(pos) or not self:_arrive(p, pos) then
		return false, "TooFar"
	end
	if not self.layout.inVillage(pos.x, pos.z, 0.5) then
		return false, "NotInSafeZone"
	end
	self:_openPresent(p, now)
	return true
end

-- The present a racer has brought to safety is opened: exactly one toy, and
-- exactly one level up. (Only requestOpen and the kindness in _stepRacer for
-- somebody who has not found the button call this.)
function RaceCore:_openPresent(p, now, byItself)
	local id = p.id
	local gift = p.gift
	local tier = gift.tier
	self:_releaseGift(p)
	gift.out = false -- this one is used up; another appears somewhere else in a moment
	table.insert(self.returns, { level = gift.level, tier = tier, at = now + self.config.GIFT_RETURN_SECONDS, skip = gift.index })
	self:_touch(now, p)
	local toy, isNew = self:_rollToy(p, tier)
	local found = self.found[id]
	found[toy.key] = (found[toy.key] or 0) + 1
	local gains, heart = self:_giveToy(p, toy)
	table.insert(p.toys, toy.key)
	p.completed = p.completed + 1
	p.lastProgressAt = now
	local finishedLevel = p.level
	local finished = finishedLevel >= #self.config.LEVELS
	if not finished then
		p.level = p.level + 1 -- exactly one level per opened present
	end
	self:_stat(p.id, "PresentsOpened", 1)
	if tier == "gold" then
		self:_stat(p.id, "GoldOpened", 1)
	end
	self:_stat(p.id, "Toy:" .. toy.key, 1)
	p.lastOpenAt = now
	self:_notify(p.id, "ToyFound", {
		toy = toy.key,
		name = toy.name,
		rarity = toy.rarity,
		tier = tier,
		isNew = isNew,
		gains = gains,
		heart = heart,
		lives = p.lives,
		level = finishedLevel,
		finished = finished,
		first = #p.toys == 1, -- the first toy of this race: the screen has them try its button
		byItself = byItself == true,
	})
	if finished then
		self:_finish(p, now)
	end
	return true
end

-- A power button was pressed.
function RaceCore:requestPower(id, name, now)
	local p = self.players[id]
	local ok, why = self:_canAct(p)
	if not ok then
		return false, why
	end
	local power = type(name) == "string" and self.config.POWERS[name] or nil
	if not power or not power.button then
		return false, "NoSuchPower"
	end
	local level = self:powerLevel(p, name)
	if level < 1 then
		return false, "PowerNotFound"
	end
	if now < (p.cooldowns[name] or 0) then
		return false, "PowerResting"
	end
	-- While a present is being carried, only so many buttons may be pressed.
	local carrying = p.gift ~= nil and not p.secured
	if carrying and (p.sparks or 0) <= 0 then
		return false, "NoSparks"
	end
	local stats = power.levels[level]
	local magic = self.config.LEVELS[p.level].magic or 1 -- later reindeer shake magic off sooner
	local seconds = stats.seconds
	if name == "Zoom" then
		p.zoomUntil, p.zoomSpeed = now + stats.seconds, stats.speed
	elseif name == "Dash" then
		p.dashUntil, p.dashSpeed = now + stats.seconds, stats.speed
	elseif name == "Decoy" then
		if not (carrying and p.x) then
			return false, "NothingChasing"
		end
		seconds = stats.seconds * magic
		local region = self.layout.regions[p.level]
		local lx, lz = region.toLocal(p.x, p.z)
		p.decoy = { x = lx, z = lz, wx = p.x, wz = p.z, untilAt = now + seconds, level = p.level }
	elseif name == "Freeze" then
		local deer = self.deer[p.level]
		if deer.mode == "sleep" then
			return false, "ReindeerAsleep"
		end
		seconds = stats.seconds * magic
		deer.slowUntil = math.max(deer.slowUntil, now + seconds)
		deer.slowFactor = stats.factor
	elseif name == "Lullaby" then
		local deer = self.deer[p.level]
		-- (Beacon's light is looking for everybody with a present, known to him or not)
		local searching = deer.mode == "beam" or deer.mode == "beamwind"
		if not carrying or deer.mode == "sleep" or not (deer.known[p.id] or searching) then
			return false, "NothingChasing"
		end
		seconds = stats.seconds * magic
		deer.dozeUntil = math.max(deer.dozeUntil or 0, now + seconds)
	end
	if carrying then
		p.sparks = p.sparks - 1
	end
	p.cooldowns[name] = now + stats.cooldown
	self:_notify(p.id, "PowerUsed", { power = name, seconds = seconds, cooldown = stats.cooldown, sparks = carrying and p.sparks or nil })
	self:_touch(now, p)
	return true
end

-- Per-frame simulation ---------------------------------------------------------

-- A racer with nothing in hand moved in a way no character can: no heart is
-- taken; they go back to where they were a moment ago (or home, if unknown).
function RaceCore:_putBack(p, back, now)
	if not back then
		back = p.slot and self.layout.regions[p.level].camp(p.slot) or self:_lobbySpotFor(p)
	end
	p.pushedBack = (p.pushedBack or 0) + 1
	p.budget = 0
	self:_notify(p.id, "PutBack", {})
	self:_teleport(p, back, now)
	if p.pending then
		p.pending.strict = true -- stays "travelling" until really back there
		p.pushedNow = true
	end
end

function RaceCore:_stepRacer(p, now, dt, pos)
	local config = self.config
	if p.timeoutUntil > 0 and now >= p.timeoutUntil then
		p.timeoutUntil = 0
		p.lives = config.LIVES
		self:_notify(p.id, "TimeoutOver", {})
	end
	if not p.alive or not pos then
		p.x, p.y, p.z = nil, nil, nil
		p.pace = nil -- a new character starts counting afresh
		return
	end

	if p.pending then
		if self:_resolvePending(p, pos, now) then
			return
		end
		-- arrived. After being put back for moving too fast there is no fresh allowance.
		p.budget = p.pushedNow and 0 or config.MOVE_BUDGET_STUDS
		self:_paceReset(p, p.budget)
		p.pushedNow = nil
		p.lastX, p.lastZ = pos.x, pos.z
		p.idleX, p.idleZ = pos.x, pos.z -- being moved by the game is not "playing"
	end

	local carrying = p.gift ~= nil and not p.secured
	if not sane(pos) then
		-- not a place a character can be: never an honest report
		self.tooFast.budget = self.tooFast.budget + 1
		if carrying then
			self:_catch(p, now, "MovedTooFast")
		else
			self:_putBack(p, p.anchor, now)
		end
		return
	end

	-- Walking a few steps counts as playing (standing still or hopping on the spot does not).
	if not p.idleX then
		p.idleX, p.idleZ = pos.x, pos.z
	elseif distance(pos.x, pos.z, p.idleX, p.idleZ) >= (config.IDLE_MOVE_STUDS or 4) then
		p.idleX, p.idleZ = pos.x, pos.z
		self:_touch(now, p)
	end

	local lastX, lastZ = p.lastX or pos.x, p.lastZ or pos.z
	local moved = distance(pos.x, pos.z, lastX, lastZ)
	if dt > 0 then
		local limit = 40
		local vx = clamp((pos.x - lastX) / dt, -limit, limit)
		local vz = clamp((pos.z - lastZ) / dt, -limit, limit)
		p.vx = p.vx * 0.5 + vx * 0.5
		p.vz = p.vz * 0.5 + vz * 0.5
	end
	p.x, p.y, p.z = pos.x, pos.y, pos.z
	p.lastX, p.lastZ = pos.x, pos.z

	-- Movement budget (anti-teleport / gross speed hacks): nobody crosses the
	-- world faster than they can run, with or without a present.
	local elapsed = self.moveDt or dt
	local speedLimit = self:desiredSpeed(p.id, now) * config.MOVE_SPEED_TOLERANCE + config.MOVE_SPEED_SLACK
	local burst = carrying and config.MOVE_BUDGET_STUDS or (config.MOVE_BUDGET_FREE_STUDS or config.MOVE_BUDGET_STUDS)
	-- (earn, spend, then cap, for the same reason as in the pace check)
	p.budget = math.min(burst, p.budget + speedLimit * elapsed - moved)
	local tooFastForLong = self:_paceOver(p, now, elapsed, pos, lastX, lastZ, burst)
	if p.budget < 0 or tooFastForLong then
		if p.budget < 0 then
			self.tooFast.budget = self.tooFast.budget + 1
		else
			self.tooFast.pace = self.tooFast.pace + 1
		end
		if carrying then
			self:_catch(p, now, "MovedTooFast")
		else
			-- nothing to lose: no heart is taken, they are put back where they were a moment ago
			self:_putBack(p, p.anchor or { x = lastX, y = pos.y, z = lastZ }, now)
		end
		return
	end
	if not p.anchor or now - p.anchor.at >= (config.MOVE_ANCHOR_SECONDS or 1.5) then
		p.anchor = { x = pos.x, y = pos.y, z = pos.z, at = now }
	end

	-- Where is this racer?
	local layout = self.layout
	local inVillage = layout.inVillage(pos.x, pos.z, 0.5)
	local region = layout.regions[p.level]
	local lx, lz = region.toLocal(pos.x, pos.z)
	local wedge = inVillage and 0 or layout.regionAt(pos.x, pos.z)
	p.inArena = wedge == p.level
	local groundRegion = wedge > 0 and layout.regions[wedge] or nil
	if groundRegion then
		local gx, gz = groundRegion.toLocal(pos.x, pos.z)
		p.ground = groundRegion.groundFactor(gx, gz)
	else
		p.ground = 1
	end

	p.safeNow = inVillage
	if not carrying then
		-- nothing to lose: free to roam anywhere (on foot)
		local wait = config.AUTO_OPEN_SECONDS or 0
		if p.gift and p.secured and inVillage and wait > 0 and now - (p.securedAt or now) >= wait then
			-- a present that has been safe this long opens by itself (for somebody
			-- who has not found the button)
			self:_openPresent(p, now, true)
		end
		return
	end

	-- Carrying a present that is not safe yet.

	if inVillage then
		-- Home safe!
		p.secured = true
		p.securedAt = now
		p.inArena = false
		p.decoy = nil
		p.hidden = false
		p.hideSpot = nil
		self.deer[p.level].known[p.id] = nil
		self:_stat(p.id, "Escapes", 1)
		self:_notify(p.id, "Escaped", { level = p.level, tier = p.gift.tier, opensIn = config.AUTO_OPEN_SECONDS or 0 })
		return
	end

	if not region.inside(lx, lz, config.REGION_BOUNDS_MARGIN) or pos.y < -25 or pos.y > 90 then
		self:_catch(p, now, "LeftRegion")
		return
	end

	-- Hiding places
	local deer = self.deer[p.level]
	local spot = region.hideAt(lx, lz)
	if spot == nil then
		if p.hidden then
			self:_notify(p.id, "HideOver", { reason = "Left" })
		end
		p.hideSpot, p.hideBlocked, p.hidden = nil, nil, false
	elseif p.hideSpot ~= spot and p.hideBlocked ~= spot then
		local far = deer.mode == "sleep" or not deer.known[p.id] or distance(lx, lz, deer.x, deer.z) > config.HIDE_MIN_DISTANCE
		local marked = p.markUntil ~= nil and now < p.markUntil -- the Star Mark glows: no hiding place hides it
		if far and not marked then
			local seconds = config.LEVELS[p.level].hide or 8
			p.hideSpot = spot
			p.hidden = true
			p.hideUntil = now + seconds
			self:_notify(p.id, "Hidden", { seconds = seconds })
		else
			p.hideBlocked = spot -- it saw you duck in: this spot will not work until you leave it
			self:_notify(p.id, "HideSeen", { marked = marked })
		end
	elseif p.hidden and now >= p.hideUntil then
		p.hidden = false
		p.hideBlocked = spot
		p.hideSpot = nil
		deer.known[p.id] = true -- sniffed out!
		self:_notify(p.id, "HideOver", { reason = "Sniffed" })
	end
end

local function face(deer, tx, tz)
	local dx, dz = tx - deer.x, tz - deer.z
	local d = math.sqrt(dx * dx + dz * dz)
	if d > 1e-3 then
		deer.hx, deer.hz = dx / d, dz / d
	end
	return d
end

-- Moves the reindeer one small step towards a place, finding its way round
-- walls and scenery. `turn` (radians) bends the step sideways (the "dance").
function RaceCore:_deerWalk(level, deer, tx, tz, speed, dt, now, turn)
	local nav = self.layout.regions[level].nav
	local aimX, aimZ = tx, tz
	if Nav.clear(nav, "deer", deer.x, deer.z, tx, tz) then
		deer.path, deer.noPathUntil = nil, nil
	else
		local path = deer.path
		-- a search that found no way is not repeated at once: it is the dearest kind
		local due = path ~= nil or now >= (deer.noPathUntil or 0)
		if due and (not path or now >= (deer.pathAt or 0) or distance(tx, tz, deer.goalX or tx, deer.goalZ or tz) > 9) then
			path = Nav.path(nav, "deer", deer.x, deer.z, tx, tz, 20000)
			deer.path, deer.pathAt, deer.pathIndex = path, now + 0.4, 1
			deer.goalX, deer.goalZ = tx, tz
			deer.noPathUntil = (not path) and (now + 0.4) or nil
		end
		if path and #path > 0 then
			local index = math.min(deer.pathIndex or 1, #path)
			index = Nav.furthestVisible(nav, "deer", deer.x, deer.z, path, index, 10)
			local point = path[index]
			if index < #path and distance(deer.x, deer.z, point.x, point.z) < 1.2 then
				index = index + 1
				point = path[index]
			end
			deer.pathIndex = index
			aimX, aimZ = point.x, point.z
		end
	end
	local dx, dz = aimX - deer.x, aimZ - deer.z
	local d = math.sqrt(dx * dx + dz * dz)
	if d < 1e-3 then
		return
	end
	dx, dz = dx / d, dz / d
	if turn and turn ~= 0 then
		local c, s = math.cos(turn), math.sin(turn)
		dx, dz = dx * c - dz * s, dx * s + dz * c
	end
	local stepLength = math.min(d, speed * dt)
	local nx, nz = deer.x + dx * stepLength, deer.z + dz * stepLength
	if Nav.blocked(nav, "deer", nx, nz) then
		if not Nav.blocked(nav, "deer", nx, deer.z) then
			nz = deer.z
		elseif not Nav.blocked(nav, "deer", deer.x, nz) then
			nx = deer.x
		else
			nx, nz = deer.x, deer.z
		end
	end
	deer.x, deer.z = nx, nz
	deer.hx, deer.hz = dx, dz
end

-- Telegraph a charge: stop, stomp and lock the dash direction NOW. The lane it
-- will dash along is shown to players, so stepping aside dodges it.
function RaceCore:_startCharge(level, deer, tx, tz, vx, vz, now, windup)
	local config = self.config
	local charge = config.LEVELS[level].charge
	local nav = self.layout.regions[level].nav
	-- Aim where a player who keeps running the same way will be when the dash
	-- arrives; changing direction is what saves you.
	local aimX, aimZ = tx, tz
	for _ = 1, 2 do
		local t = windup + distance(aimX, aimZ, deer.x, deer.z) / charge.speed
		aimX, aimZ = tx + vx * t, tz + vz * t
	end
	local aimDist = distance(aimX, aimZ, deer.x, deer.z)
	if aimDist < 1e-3 then
		aimX, aimZ = deer.x + deer.hx, deer.z + deer.hz
		aimDist = 1
	end
	deer.mode = "windup"
	deer.modeUntil = now + windup
	deer.dirX = (aimX - deer.x) / aimDist
	deer.dirZ = (aimZ - deer.z) / aimDist
	deer.hx, deer.hz = deer.dirX, deer.dirZ
	deer.laneX, deer.laneZ = deer.x, deer.z
	-- The dash stops a little past the spot it aimed at (so a dodged reindeer
	-- ends up beside or behind the player), or at the first thing in its way.
	local length = math.min(charge.speed * charge.duration, aimDist + (charge.overshoot or config.CHARGE_OVERSHOOT))
	-- (a charge that flies - Beacon's - crosses crevasses and open water, and ends on
	-- the last ground a reindeer can stand on)
	local flying = charge.fly and nav.flyer ~= nil
	local free, reach = 0, 0
	while reach < length do
		local probe = reach + 1.5
		local x, z = deer.x + deer.dirX * probe, deer.z + deer.dirZ * probe
		if Nav.blocked(nav, flying and "flyer" or "deer", x, z) then
			break
		end
		if not Nav.blocked(nav, "deer", x, z) then
			free = probe
		end
		reach = probe
	end
	deer.fly = flying or nil
	deer.laneLength = math.max(2, math.min(length, free))
	deer.chargeLeft = deer.laneLength
	deer.path = nil
end

-- Telegraph a pounce: a ring shows where it will land.
function RaceCore:_startLeap(level, deer, tx, tz, vx, vz, now)
	local leap = self.config.LEVELS[level].leap
	local nav = self.layout.regions[level].nav
	local t = (leap.windup + leap.air) * 0.8
	local lx, lz = Nav.nearestFree(nav, "deer", tx + vx * t, tz + vz * t, 8)
	if not lx then
		lx, lz = deer.x, deer.z
	end
	deer.mode = "leapwind"
	deer.modeUntil = now + leap.windup
	deer.leapX, deer.leapZ = lx, lz
	face(deer, lx, lz)
	deer.path = nil
end

-- Starlight Search (Beacon): he stops, his antlers brighten for a moment, and then
-- a beam of light sweeps slowly across an arc whose middle points at (tx, tz).
-- Each sweep goes the other way from the last. Angles are compass angles in the
-- territory's own axes: a heading is (sin a, cos a).
function RaceCore:_startBeam(level, deer, tx, tz, now, arc)
	local beam = self.config.LEVELS[level].beam
	local d = distance(tx, tz, deer.x, deer.z)
	if d > 1e-3 then
		deer.hx, deer.hz = (tx - deer.x) / d, (tz - deer.z) / d
	end
	deer.mode = "beamwind"
	deer.modeUntil = now + beam.windup
	deer.beamMid = math.atan2(deer.hx, deer.hz)
	deer.beamArc = arc or beam.arc
	deer.beamSeconds = beam.seconds * deer.beamArc / beam.arc -- (a wider sweep takes longer: the light always turns at the same speed)
	deer.beamSide = -(deer.beamSide or -1)
	deer.beamAngle = deer.beamMid - deer.beamSide * deer.beamArc / 2
	deer.beamT = 0
	deer.beams = (deer.beams or 0) + 1
	deer.hx, deer.hz = math.sin(deer.beamAngle), math.cos(deer.beamAngle)
	deer.path = nil
end

-- Is a point (the territory's own axes) in the light right now? In the beam, near
-- enough, and with nothing solid between it and the reindeer.
function RaceCore:_inBeam(level, deer, x, z)
	local beam = self.config.LEVELS[level].beam
	local dx, dz = x - deer.x, z - deer.z
	local d = math.sqrt(dx * dx + dz * dz)
	if d > beam.range then
		return false
	elseif d < 2 then
		return true
	end
	local off = (math.atan2(dx, dz) - deer.beamAngle + math.pi) % (2 * math.pi) - math.pi
	if math.abs(off) > beam.half + math.atan2(1.2, d) then -- (a racer is about a stud and a bit wide)
		return false
	end
	return not self.layout.regions[level].sightBlocked(deer.x, deer.z, x, z)
end

function RaceCore:_stepDeer(level, now, dt)
	local config = self.config
	local cfg = config.LEVELS[level]
	local region = self.layout.regions[level]
	local deer = self.deer[level]
	local slow = now < deer.slowUntil and deer.slowFactor or 1

	-- Who is carrying an unsecured present from this region, and does the reindeer know?
	local known = 0
	local anyKnown = nil
	local eligible = {}
	local exposed = {} -- (for the searchlight) everybody carrying, past their head start and not in a hiding place
	local nearest = nil
	local lost = nil
	for id, p in pairs(self.players) do
		local carrying = p.racing and p.level == level and p.gift and not p.secured and p.alive and p.timeoutUntil == 0 and p.x and not p.pending
		if not carrying then
			deer.known[id] = nil
		else
			local lx, lz = region.toLocal(p.x, p.z)
			local entry = { p = p, x = lx, z = lz, dist = distance(lx, lz, deer.x, deer.z) }
			if cfg.beam and not p.hidden and now - p.carryAt >= p.grace + (p.wakeExtra or 0) and region.hideAt(lx, lz) == nil then
				table.insert(exposed, entry)
			end
			if p.hidden then
				if deer.known[id] then
					deer.known[id] = nil
					lost = entry
				end
			elseif not deer.known[id] then
				-- a carrier it had lost: does it spot them again?
				if (deer.mode ~= "sleep" and entry.dist <= cfg.notice) or entry.dist <= config.CATCH_RADIUS + 2 then
					deer.known[id] = true
					self:_notify(id, "Spotted", {})
				end
			end
			if deer.known[id] then
				known = known + 1
				anyKnown = anyKnown or entry
				if now - p.carryAt >= p.grace + (p.wakeExtra or 0) then
					table.insert(eligible, entry)
					if not nearest or entry.dist < nearest.dist or (entry.dist == nearest.dist and p.joinSeq < nearest.p.joinSeq) then
						nearest = entry
					end
				end
			end
		end
	end

	if lost and known == 0 then
		deer.lastX, deer.lastZ = lost.x, lost.z
	end

	-- What it does when there is nobody to chase right now.
	local function idleMode()
		if known > 0 then
			return "waking"
		elseif deer.lastX then
			deer.searchX, deer.searchZ = deer.lastX, deer.lastZ
			deer.lastX, deer.lastZ = nil, nil
			deer.searchUntil = nil
			deer.searchGiveUp = now + 7
			return "search"
		end
		return "return"
	end

	-- Sung to sleep by a Lullaby: it dozes where it stands, whatever it was doing.
	if deer.dozeUntil then
		if now < deer.dozeUntil then
			if deer.mode ~= "doze" then
				if deer.fly then
					-- sung to sleep in mid-air: he comes down on the nearest ground
					deer.fly = nil
					if Nav.blocked(region.nav, "deer", deer.x, deer.z) then
						local fx, fz = Nav.nearestFree(region.nav, "deer", deer.x, deer.z, 10)
						if fx then
							deer.x, deer.z = fx, fz
						end
					end
				end
				deer.mode = "doze"
				deer.height = 0
				deer.again, deer.second = false, false
				deer.path = nil
			end
			return
		end
		deer.dozeUntil = nil
		if deer.mode == "doze" then
			deer.cooldownUntil = math.max(deer.cooldownUntil, now + 1.2) -- no trick the moment it wakes
			deer.mode = known > 0 and "waking" or idleMode()
		end
	end

	if deer.mode == "sleep" and known > 0 then
		deer.mode = "waking"
	end

	if deer.mode == "waking" then
		if nearest then
			deer.mode = "chase"
			if cfg.beam and not deer.beamAt then
				deer.beamAt = now + cfg.beam.first
			end
		elseif known == 0 then
			deer.mode = idleMode()
		else
			face(deer, anyKnown.x, anyKnown.z)
		end
	end

	if deer.mode == "search" then
		if nearest then
			deer.mode = "chase"
		elseif known > 0 then
			deer.mode = "waking"
		else
			local d = distance(deer.x, deer.z, deer.searchX, deer.searchZ)
			if not deer.searchUntil and d > 8 and now < deer.searchGiveUp then
				self:_deerWalk(level, deer, deer.searchX, deer.searchZ, cfg.speed * config.DEER_RETURN_FACTOR * slow, dt, now)
			elseif cfg.beam and not deer.searchUntil then
				-- he looks for them with his light: one wide sweep from where he stands
				self:_startBeam(level, deer, deer.x + deer.hx * 10, deer.z + deer.hz * 10, now, cfg.beam.searchArc)
			else
				-- stands and looks left and right
				if not deer.searchUntil then
					deer.searchUntil = now + config.SEARCH_SECONDS
					deer.lookX, deer.lookZ = deer.hx, deer.hz
				end
				local a = math.sin((deer.searchUntil - now) * 2.4) * 1.1
				local c, s = math.cos(a), math.sin(a)
				deer.hx, deer.hz = deer.lookX * c - deer.lookZ * s, deer.lookX * s + deer.lookZ * c
				if now >= deer.searchUntil then
					deer.searchUntil = nil
					deer.mode = "return"
				end
			end
		end
	end

	if deer.mode == "return" then
		if nearest then
			deer.mode = "chase"
		elseif known > 0 then
			deer.mode = "waking"
		else
			local home = region.deerHome
			local d = distance(deer.x, deer.z, home.x, home.z)
			local stepLength = cfg.speed * config.DEER_RETURN_FACTOR * slow * dt
			if d <= stepLength + 0.3 then
				deer.x, deer.z = home.x, home.z
				deer.hx, deer.hz = 0, 1
				deer.mode = "sleep"
				deer.cooldownUntil = 0
				deer.beamAt = nil
				deer.path = nil
			else
				self:_deerWalk(level, deer, home.x, home.z, cfg.speed * config.DEER_RETURN_FACTOR * slow, dt, now)
			end
		end
	end

	if deer.mode == "chase" then
		if not nearest then
			deer.mode = idleMode()
		else
			local p = nearest.p
			deer.targetId = p.id
			deer.lastX, deer.lastZ = nearest.x, nearest.z
			local tx, tz, vx, vz = nearest.x, nearest.z, p.vx, p.vz
			local decoy = p.decoy
			if decoy and decoy.level == level and now < decoy.untilAt then
				tx, tz, vx, vz = decoy.x, decoy.z, 0, 0
			else
				decoy = nil
				-- region coordinates are turned relative to the world: turn the velocity too
				local ax, az = region.toLocal(p.x + p.vx, p.z + p.vz)
				vx, vz = ax - nearest.x, az - nearest.z
			end
			local dist = distance(tx, tz, deer.x, deer.z)
			if decoy and dist <= config.DECOY_POP_RADIUS then
				p.decoy = nil
				deer.mode = "recover"
				deer.modeUntil = now + config.DECOY_CONFUSED_SECONDS * (cfg.magic or 1)
				self:_notify(p.id, "DecoyPopped", {})
			else
				-- aim a little ahead of a running player, and (sneaky reindeer) at their way home
				local aimX, aimZ = tx, tz
				if not decoy then
					local leadTime = math.min(1.2, (cfg.lead or 0) * dist / cfg.speed)
					aimX, aimZ = tx + vx * leadTime, tz + vz * leadTime
					if cfg.cutoff and dist > 8 then
						-- the tree is at (0, VILLAGE_RADIUS) in region coordinates
						local hx, hz = 0 - tx, config.VILLAGE_RADIUS - tz
						local hd = math.sqrt(hx * hx + hz * hz)
						local ahead = math.min(dist, 30) * cfg.cutoff
						aimX, aimZ = aimX + hx / hd * ahead, aimZ + hz / hd * ahead
					end
					local fx, fz = Nav.nearestFree(region.nav, "deer", aimX, aimZ, 6)
					if fx then
						aimX, aimZ = fx, fz
					else
						aimX, aimZ = tx, tz
					end
				end
				local speed = (dist > config.GALLOP_FROM and cfg.gallop or cfg.speed) * slow
				local turn = 0
				if cfg.sway then
					-- dancing only when there is room; close in, go straight
					turn = math.sin(now * cfg.sway.freq * 2 * math.pi) * cfg.sway.angle * clamp((dist - 6) / 10, 0, 1)
				end
				self:_deerWalk(level, deer, aimX, aimZ, speed, dt, now, turn)
				dist = distance(tx, tz, deer.x, deer.z)

				-- special moves, always announced first
				local marked = p.markUntil ~= nil and now < p.markUntil
				if cfg.beam and not deer.beamAt then
					deer.beamAt = now + cfg.beam.first
				end
				if cfg.beam and not marked and now >= deer.beamAt and now >= deer.cooldownUntil and dist >= cfg.beam.near then
					-- Starlight Search: he stops and sweeps his light across where they are
					self:_startBeam(level, deer, tx, tz, now)
				elseif now >= deer.cooldownUntil and dist > 1e-3 then
					local canCharge = cfg.charge and dist <= cfg.charge.range and dist > 3 and Nav.clear(region.nav, "deer", deer.x, deer.z, tx, tz)
					if canCharge and cfg.charge.marked then
						canCharge = marked and not decoy -- the Northern Lights Charge is only for somebody who carries the Star Mark
					end
					local canLeap = cfg.leap and dist <= cfg.leap.range and dist >= 7
					if canCharge and canLeap then
						-- a reindeer with both takes turns
						if deer.lastSpecial == "charge" then
							canCharge = false
						else
							canLeap = false
						end
					end
					if canCharge then
						deer.lastSpecial = "charge"
						deer.second = false
						deer.again = false
						if cfg.charge.still then
							vx, vz = 0, 0 -- aimed at where they are now, not at where they are going
						end
						self:_startCharge(level, deer, tx, tz, vx, vz, now, cfg.charge.windup)
					elseif canLeap then
						deer.lastSpecial = "leap"
						self:_startLeap(level, deer, tx, tz, vx, vz, now)
					end
				end
			end
		end
	elseif deer.mode == "beamwind" then
		-- antlers brightening: the light is about to sweep, starting from this side.
		-- With somebody to chase he keeps coming meanwhile; with nobody, he stands and looks.
		if nearest then
			-- (he goes for a decoy as he does in a plain chase)
			local wx, wz = nearest.x, nearest.z
			local fake = nearest.p.decoy
			if fake and fake.level == level and now < fake.untilAt then
				wx, wz = fake.x, fake.z
			end
			local away = distance(wx, wz, deer.x, deer.z)
			if away > config.CATCH_RADIUS then
				self:_deerWalk(level, deer, wx, wz, (away > config.GALLOP_FROM and cfg.gallop or cfg.speed) * slow, dt, now)
			end
		else
			deer.hx, deer.hz = math.sin(deer.beamAngle), math.cos(deer.beamAngle)
		end
		if now >= deer.modeUntil then
			deer.mode = "beam"
			deer.beamT = 0
		end
	elseif deer.mode == "beam" then
		local beam = cfg.beam
		deer.beamT = deer.beamT + dt * slow / (deer.beamSeconds or beam.seconds) -- (a snow flurry slows the sweep too)
		local t = math.min(deer.beamT, 1)
		deer.beamAngle = deer.beamMid + deer.beamSide * deer.beamArc * (t - 0.5)
		if nearest then
			-- (he goes for a decoy as he does in a plain chase)
			local wx, wz = nearest.x, nearest.z
			local fake = nearest.p.decoy
			if fake and fake.level == level and now < fake.untilAt then
				wx, wz = fake.x, fake.z
			end
			local away = distance(wx, wz, deer.x, deer.z)
			if away > config.CATCH_RADIUS then
				self:_deerWalk(level, deer, wx, wz, (away > config.GALLOP_FROM and cfg.gallop or cfg.speed) * slow, dt, now)
			end
		else
			deer.hx, deer.hz = math.sin(deer.beamAngle), math.cos(deer.beamAngle)
		end
		local found, foundX, foundZ = nil, nil, nil
		for _, entry in ipairs(exposed) do
			local q = entry.p
			local decoy = q.decoy
			if decoy and decoy.level == level and now < decoy.untilAt then
				-- a decoy draws the light: he believes it, and goes for it
				if not found and self:_inBeam(level, deer, decoy.x, decoy.z) then
					found, foundX, foundZ = false, decoy.x, decoy.z
				end
			elseif not (q.markUntil and now < q.markUntil) and self:_inBeam(level, deer, entry.x, entry.z) then
				if not found or entry.dist < distance(foundX, foundZ, deer.x, deer.z) then
					found, foundX, foundZ = q, entry.x, entry.z
				end
			end
		end
		if found ~= nil then
			deer.beamAt = now + beam.cooldown
			if found then
				-- Star Mark: seen. It costs nothing by itself.
				found.markUntil = now + beam.mark
				deer.known[found.id] = true
				deer.marks = (deer.marks or 0) + 1
				self:_notify(found.id, "Marked", { seconds = beam.mark, level = level })
			end
			local charge = cfg.charge
			local reach = distance(foundX, foundZ, deer.x, deer.z)
			if charge and reach <= charge.range and reach > 3 then
				-- Northern Lights Charge, at where they stood when the light found them
				deer.lastSpecial = "charge"
				deer.second, deer.again = false, false
				self:_startCharge(level, deer, foundX, foundZ, 0, 0, now, charge.windup)
			else
				deer.mode = (found and "chase") or (nearest and "chase") or idleMode()
			end
		elseif t >= 1 then
			deer.beamAt = now + beam.cooldown
			deer.mode = nearest and "chase" or idleMode()
		end
	elseif deer.mode == "windup" then
		if known == 0 then
			deer.mode = idleMode() -- everyone escaped or was caught: no need to dash
		elseif now >= deer.modeUntil then
			deer.mode = "charge"
			deer.modeUntil = now + cfg.charge.duration
		end
	elseif deer.mode == "charge" then
		local stepLength = math.min(cfg.charge.speed * slow * dt, deer.chargeLeft or 0)
		local nx, nz = deer.x + deer.dirX * stepLength, deer.z + deer.dirZ * stepLength
		local blocked = Nav.blocked(region.nav, deer.fly and "flyer" or "deer", nx, nz)
		if not blocked then
			deer.x, deer.z = nx, nz
		end
		if deer.fly then
			-- over a crevasse he is in the air
			deer.height = Nav.blocked(region.nav, "deer", deer.x, deer.z) and 3 or 0
		end
		deer.chargeLeft = (deer.chargeLeft or 0) - stepLength
		deer.hx, deer.hz = deer.dirX, deer.dirZ
		if blocked or deer.chargeLeft <= 0.01 or now >= deer.modeUntil then
			if deer.fly then
				-- (slowed by a snow flurry he may come down short of his mark: never in a crevasse)
				deer.fly, deer.height = nil, 0
				if Nav.blocked(region.nav, "deer", deer.x, deer.z) then
					local fx, fz = Nav.nearestFree(region.nav, "deer", deer.x, deer.z, 10)
					if fx then
						deer.x, deer.z = fx, fz
					end
				end
			end
			deer.mode = "recover"
			local again = cfg.charge.again
			if again and not deer.second and known > 0 then
				-- lightning strikes twice
				deer.again = true
				deer.modeUntil = now + again.pause
			else
				deer.again = false
				deer.second = false
				deer.modeUntil = now + cfg.charge.recover
				deer.cooldownUntil = now + cfg.charge.cooldown
			end
		end
	elseif deer.mode == "leapwind" then
		if known == 0 then
			deer.mode = idleMode()
		elseif now >= deer.modeUntil then
			deer.mode = "leap"
			deer.leapFromX, deer.leapFromZ = deer.x, deer.z
			deer.leapStart = now
			deer.modeUntil = now + cfg.leap.air
		end
	elseif deer.mode == "leap" then
		local t = clamp((now - deer.leapStart) / cfg.leap.air, 0, 1)
		deer.x = deer.leapFromX + (deer.leapX - deer.leapFromX) * t
		deer.z = deer.leapFromZ + (deer.leapZ - deer.leapFromZ) * t
		deer.height = math.sin(t * math.pi) * 7
		if t >= 1 then
			deer.height = 0
			deer.mode = "recover"
			deer.modeUntil = now + cfg.leap.recover
			deer.cooldownUntil = now + cfg.leap.cooldown
			-- anybody still inside the ring is caught
			for _, entry in ipairs(eligible) do
				local p = entry.p
				if p.gift and not p.secured and not p.decoy and distance(entry.x, entry.z, deer.x, deer.z) <= cfg.leap.radius then
					self:_reindeerCatch(p, deer, now, level, "leap")
				end
			end
		end
	elseif deer.mode == "recover" then
		if now >= deer.modeUntil then
			if deer.again and nearest then
				deer.again = false
				deer.second = true
				local p = nearest.p
				local ax, az = region.toLocal(p.x + p.vx, p.z + p.vz)
				if cfg.charge.still then
					ax, az = nearest.x, nearest.z -- (aimed at where they are, not at where they are going)
				end
				self:_startCharge(level, deer, nearest.x, nearest.z, ax - nearest.x, az - nearest.z, now, cfg.charge.again.windup)
			else
				if deer.again then
					deer.again = false
					deer.cooldownUntil = now + cfg.charge.cooldown
				end
				deer.mode = nearest and "chase" or idleMode()
			end
		end
	end

	-- Catch anybody eligible who is within reach (not while it rests or is in the air).
	if deer.mode == "chase" or deer.mode == "windup" or deer.mode == "charge" or deer.mode == "beamwind" or deer.mode == "beam" then
		for _, entry in ipairs(eligible) do
			local p = entry.p
			local reach = distance(entry.x, entry.z, deer.x, deer.z)
			if reach > config.CATCH_RADIUS and reach < config.CATCH_RADIUS + 8 then
				reach = reach - region.perch(entry.x, entry.z) -- climbing on the scenery is no escape
			end
			if p.gift and not p.secured and not p.decoy and reach <= config.CATCH_RADIUS then
				self:_reindeerCatch(p, deer, now, level)
				if deer.mode == "recover" then
					break -- a shield stopped it
				end
			end
		end
	end
end

-- Presents that were opened come back somewhere else.
function RaceCore:_stepReturns(now)
	local i = 1
	while i <= #self.returns do
		local entry = self.returns[i]
		if now >= entry.at then
			table.remove(self.returns, i)
			local free = {}
			for _, gift in ipairs(self.gifts[entry.level]) do
				if gift.tier == entry.tier and not gift.out and gift.owner == nil and gift.index ~= entry.skip then
					table.insert(free, gift)
				end
			end
			if #free == 0 then
				free = { self.gifts[entry.level][entry.skip] } -- nowhere else to put it
			end
			if #free > 0 then
				local pick = free[clamp(1 + math.floor(self.spawnRandom() * #free), 1, #free)]
				pick.out = true
			end
		else
			i = i + 1
		end
	end
end

--[[
	now       : seconds (any monotonic clock, shared with the request calls)
	dt        : seconds since the previous step
	positions : { [id] = { x, y, z } } for every player with a living character
]]
function RaceCore:step(now, dt, positions)
	-- The movement checks are given real time, so that one long server step is
	-- never held against the players; everything else takes small steps.
	self.moveDt = clamp(dt or 0, 0, 30)
	dt = clamp(dt or 0, 0, 0.25)
	positions = positions or {}
	self.clock = now
	-- Only people count here: with nobody left the AI racers go too.
	local count = self:humanCount()
	if count == 0 and self:playerCount() > 0 then
		self:_syncRivals(now)
	end

	if self.phase == "Waiting" then
		if count > 0 then
			self:_enterLobby(now)
		end
		return
	end

	if self.phase == "Lobby" or self.phase == "Countdown" then
		if count == 0 then
			self.phase = "Waiting"
			self.deadline = 0
		else
			self:_stepLobby(now) -- the AI racers gather on the start line with everybody else
		end
		self:_trackIdle(positions, now)
		return
	end

	if self.phase == "Results" then
		if count == 0 then
			self.phase = "Waiting"
			self.deadline = 0
		elseif now >= self.deadline then
			self:_enterLobby(now)
		end
		self:_trackIdle(positions, now)
		return
	end

	-- Racing
	local racers = self:_racers()
	local people = 0
	for _, p in ipairs(racers) do
		if not p.bot then
			people = people + 1
		end
	end
	if people == 0 then
		-- a race is for people: AI racers do not carry on among themselves
		if count == 0 then
			self.phase = "Waiting"
			self.deadline = 0
			self:_resetWorld()
		elseif self.config.LOBBY_READY == false then
			self:_startCountdown(now, self.config.CHALLENGER_COUNTDOWN_SECONDS)
		else
			self:_enterLobby(now)
		end
		return
	end
	-- people who are not in the race but want to be
	local waiting = 0
	for _, p in pairs(self.players) do
		if not p.racing and self:_wants(p) then
			waiting = waiting + 1
		end
	end
	local rivalsOn = self:rivalsOn()
	if #racers == 1 and not self.practice and not rivalsOn then
		-- everyone else left: the last racer keeps playing as practice
		self.practice = true
		self:_notify(racers[1].id, "NowPractice", {})
	end
	if self.practice and waiting > 0 then
		-- somebody is waiting: stop practising and start a real race together
		for _, p in ipairs(self:_sortedPlayers()) do
			self:_notify(p.id, "Challenger", { seconds = self.config.CHALLENGER_COUNTDOWN_SECONDS })
			if p.racing and not p.bot and self.config.LOBBY_READY ~= false then
				p.ready = true -- whoever was practising is in the race that follows
			end
		end
		self:_startCountdown(now, self.config.CHALLENGER_COUNTDOWN_SECONDS)
		return
	end

	-- A workshop came free while somebody is waiting: they join the race now.
	if waiting > 0 and people < self.config.MAX_RACERS and self.config.LATE_JOIN ~= false then
		local joined = false
		for _, p in ipairs(self:_readyPeople()) do
			if not p.racing and people < self.config.MAX_RACERS then
				self:_joinRunningRace(p, now) -- (an AI racer makes way if every workshop is taken)
				if p.racing then
					people = people + 1
					joined = true
					self:_place(p, now)
				end
			end
		end
		if joined then
			racers = self:_racers()
		end
	end

	-- A workshop has been free for a while and nobody is waiting for it: an AI racer joins.
	if rivalsOn and waiting == 0 and #racers < math.min(self.config.RIVAL_TARGET_RACERS or self.config.MAX_RACERS, self.config.MAX_RACERS) and self:_freeRival() then
		self.rivalGapSince = self.rivalGapSince or now
		if now - self.rivalGapSince >= (self.config.RIVAL_REFILL_SECONDS or 20) then
			self.rivalGapSince = nil
			local rival = self:_rivalJoinsRace(now)
			if rival then
				table.insert(racers, rival)
			end
		end
	else
		self.rivalGapSince = nil
	end

	-- Time limit: the race cannot go on for ever. Nobody wins a race that runs out of time.
	local limit = self.config.RACE_TIME_LIMIT_SECONDS or 0
	if limit > 0 then
		self.raceEndsAt = self.raceStartedAt + limit
		local left = self.raceEndsAt - now
		if left <= 0 then
			self:_endRace(now, nil, "TimeUp")
			return
		end
		if not self.timeWarned and left <= (self.config.RACE_TIME_WARNING_SECONDS or 60) then
			self.timeWarned = true
			for _, p in ipairs(self:_sortedPlayers()) do
				self:_notify(p.id, "TimeWarning", { seconds = math.ceil(left) })
			end
		end
	else
		self.raceEndsAt = 0
	end

	for _, p in ipairs(racers) do
		self:_stepRacer(p, now, dt, positions[p.id])
		if self.phase ~= "Racing" then
			return
		end
	end
	self:_trackIdle(positions, now)

	-- Nobody playing: after a warning, start again so that anyone waiting gets a turn.
	local idleLimit = self.config.RACE_IDLE_RESTART_SECONDS or 0
	if idleLimit > 0 then
		local quiet = now - self.lastActivityAt
		if quiet >= idleLimit then
			for _, p in ipairs(self:_sortedPlayers()) do
				self:_notify(p.id, "IdleRestart", {})
			end
			self:_enterLobby(now)
			return
		end
		if not self.idleWarned and quiet >= idleLimit - (self.config.RACE_IDLE_WARNING_SECONDS or 30) then
			self.idleWarned = true
			for _, p in ipairs(self:_sortedPlayers()) do
				self:_notify(p.id, "IdleWarning", { seconds = math.ceil(idleLimit - quiet) })
			end
		end
	end

	self:_stepReturns(now)

	-- Decoys run out by themselves.
	for _, p in ipairs(racers) do
		if p.decoy and now >= p.decoy.untilAt then
			p.decoy = nil
		end
	end

	-- Reindeer move in small sub-steps so a fast charge can never tunnel past a player.
	-- A reindeer that is asleep with nobody to chase costs nothing.
	local steps = math.max(1, math.ceil(dt / (1 / 30)))
	local h = dt / steps
	for level in ipairs(self.layout.regions) do
		local deer = self.deer[level]
		local busy = deer.mode ~= "sleep"
		if not busy then
			for _, p in ipairs(racers) do
				if p.level == level and p.gift and not p.secured then
					busy = true
					break
				end
			end
		end
		if busy then
			for i = 1, steps do
				self:_stepDeer(level, now - dt + h * i, h)
			end
		end
	end
end

-- A teleport counts as finished once the character has been seen near the
-- destination for a short, continuous moment (stale position reports from
-- before the move cannot fake or break that). Returns true while still waiting.
function RaceCore:_resolvePending(p, pos, now)
	local config = self.config
	local pending = p.pending
	if distance(pos.x, pos.z, pending.x, pending.z) <= config.TELEPORT_ARRIVE_RADIUS then
		pending.arrivedAt = pending.arrivedAt or now
		if now - pending.arrivedAt >= config.TELEPORT_SETTLE_SECONDS then
			p.pending = nil
			return false
		end
		return true
	end
	pending.arrivedAt = nil
	if now >= pending.retryAt then
		pending.tries = pending.tries + 1
		if pending.tries > config.TELEPORT_MAX_TRIES then
			-- The character will not go where the game puts it (stuck, or a
			-- modified client). It never just carries on from where it is:
			-- the server makes a new character, which is placed again.
			pending.tries = 0
			self:_emit({ type = "respawn", id = p.id })
		end
		pending.retryAt = now + config.TELEPORT_RETRY_SECONDS
		self:_emit({ type = "teleport", id = p.id, x = pending.x, y = pending.y, z = pending.z, lookAt = pending.lookAt })
	end
	return true
end

-- Non-racers (and everybody outside a race) only need their teleports confirmed.
function RaceCore:_trackIdle(positions, now)
	for id, p in pairs(self.players) do
		if not (self.phase == "Racing" and p.racing) then
			local pos = positions[id]
			if p.pending and pos and p.alive then
				self:_resolvePending(p, pos, now)
			end
		end
	end
end

-- Read-only views for the server script ---------------------------------------

-- How fast should this player's character run right now? Returns speed, frozen.
function RaceCore:desiredSpeed(id, now)
	local config = self.config
	local p = self.players[id]
	if not p then
		return config.LOBBY_SPEED, false
	end
	if not (self.phase == "Racing" and p.racing) then
		if p.held and self.phase == "Countdown" then
			return 0, true -- on the start line for the last few seconds
		end
		return config.LOBBY_SPEED, false
	end
	if p.timeoutUntil > 0 then
		return 0, true -- frozen
	end
	now = now or self.clock or 0
	local speed = p.speed
	if not (p.gift and not p.secured) then
		-- nothing to lose: travel quickly
		local trail = self:powerLevel(p, "Trail")
		speed = math.max(speed, config.TRAVEL_SPEED) + (trail > 0 and config.POWERS.Trail.levels[trail].speed or 0)
	end
	if now < p.zoomUntil then
		speed = speed + p.zoomSpeed
	end
	if now < p.dashUntil then
		speed = speed + p.dashSpeed
	end
	return speed * (p.ground or 1), false
end

function RaceCore:carryState(id)
	local p = self.players[id]
	if not p or not p.gift then
		return "None"
	end
	return p.secured and "Secured" or "Carrying"
end

-- What should this player do next? (drives the on-screen hint and the arrow)
function RaceCore:objective(id)
	local p = self.players[id]
	if not p then
		return "None"
	end
	if self.phase == "Lobby" or self.phase == "Countdown" then
		return self:_wants(p) and "GetReady" or "PressReady"
	elseif self.phase == "Results" then
		return "Results"
	elseif self.phase ~= "Racing" then
		return "None"
	end
	if not p.racing then
		return self:_wants(p) and "Spectate" or "PressReady"
	end
	if p.timeoutUntil > 0 then
		return "Timeout"
	end
	if p.gift and p.secured then
		return p.safeNow and "OpenPresent" or "BackToSafe"
	end
	if p.gift then
		return p.hidden and "Hiding" or "Run"
	end
	if p.inArena then
		return "GrabPresent"
	end
	return "GoToRegion"
end

return RaceCore
