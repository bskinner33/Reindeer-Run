--[[
	Reindeer Run - rule engine.

	This module is the single authority for every competitive rule: who is
	racing, lives, time-outs, which present belongs to whom, reindeer movement,
	catches, safe-line crossings, toy rewards, level progression, the winner
	and round resets.

	It is deliberately PURE: it never touches a Roblox API. The server script
	(Main.server.luau) feeds it the time and the positions it observes, forwards
	interaction requests, and applies the "teleport" / "notify" / "stat" events
	it emits. That keeps the rules testable without a running game
	(see Tests/RaceCoreSpec.luau).

	Phases: Waiting (nobody here) -> Countdown -> Racing -> Results -> Countdown ...
]]

local RaceCore = {}
RaceCore.__index = RaceCore

local function distance(ax, az, bx, bz)
	local dx, dz = ax - bx, az - bz
	return math.sqrt(dx * dx + dz * dz)
end

local function clamp(v, lo, hi)
	if v < lo then
		return lo
	elseif v > hi then
		return hi
	end
	return v
end

--[[
	config : shared/Config
	layout : result of shared/Layout.build(config)
	random : function() -> number in [0, 1)   (injectable for tests)
]]
function RaceCore.new(config, layout, random)
	local self = setmetatable({}, RaceCore)
	self.config = config
	self.layout = layout
	self.random = random or math.random
	self.phase = "Waiting"
	self.deadline = 0
	self.roundId = 0
	self.practice = false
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
	self.joinCounter = 0
	self.departed = {} -- [id] = what a racer who left during this race had (so they can come back)
	self.events = {}
	self.gifts = {} -- [level][index] = { level, index, owner, x, z (world) }
	self.deer = {} -- [level] = reindeer state (paddock-local coordinates)
	for level, arena in ipairs(layout.arenas) do
		self.gifts[level] = {}
		for index, spot in ipairs(arena.gifts) do
			self.gifts[level][index] = {
				level = level,
				index = index,
				owner = nil,
				x = arena.cx + spot.x,
				z = arena.cz + spot.z,
			}
		end
		self.deer[level] = {}
		self:_resetDeer(level)
	end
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
	self:_emit({ type = "notify", id = id, kind = kind, data = data or {} })
end

function RaceCore:_stat(id, key, amount, mode)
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

function RaceCore:_resetDeer(level)
	local home = self.layout.arenas[level].deerHome
	local deer = self.deer[level]
	deer.x, deer.z = home.x, home.z
	deer.hx, deer.hz = 0, 1 -- heading (unit vector), faces the entrance
	deer.mode = "sleep"
	deer.modeUntil = 0
	deer.cooldownUntil = 0
	deer.dirX, deer.dirZ = 0, 1
	deer.targetId = nil
end

function RaceCore:_releaseGift(p)
	if p.gift then
		p.gift.owner = nil
		p.gift = nil
	end
	p.secured = false
	p.carryAt = 0
end

function RaceCore:_resetRoundStats(p)
	self:_releaseGift(p)
	p.racing = false
	p.slot = nil
	p.level = 1
	p.completed = 0
	p.lives = self.config.LIVES
	p.speed = self.config.BASE_SPEED
	p.grace = self.config.BASE_GRACE
	p.toys = {}
	p.timeoutUntil = 0
	p.inArena = false
	p.catches = 0
	p.lastProgressAt = 0
	p.pending = nil
	p.budget = self.config.MOVE_BUDGET_STUDS
	p.idleX, p.idleZ = nil, nil
	p.joinedLate = false
end

-- A racer did something (moved, used a prompt): the race is not abandoned.
function RaceCore:_touch(now)
	self.lastActivityAt = now
	self.idleWarned = false
end

-- Ask the server script to move a character. Until the character is observed
-- near the destination the racer's zone checks are paused, so a stale position
-- report can never be mistaken for leaving a paddock.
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
	self:_emit({ type = "teleport", id = p.id, x = spot.x, y = spot.y, z = spot.z, lookAt = lookAt })
end

function RaceCore:_lobbySpotFor(p)
	return self.layout.lobbySpot(p.joinSeq)
end

-- Put a player wherever the current phase says they belong.
function RaceCore:_place(p, now)
	local tree = self.layout.village.tree
	if self.phase == "Racing" and p.racing and p.slot then
		self:_teleport(p, self.layout.bases[p.slot].home, now, tree)
	elseif self.phase == "Results" and self.winnerId == p.id then
		local podium = self.layout.village.podium
		self:_teleport(p, podium, now, { x = podium.x, z = podium.z + 20 })
	else
		self:_teleport(p, self:_lobbySpotFor(p), now, tree)
	end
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
	self.players[id] = p
	if self.phase == "Waiting" then
		self.phase = "Countdown"
		self.deadline = now + self.config.COUNTDOWN_SECONDS
	elseif self.phase == "Racing" then
		self:_joinRunningRace(p, now)
	elseif self.phase == "Results" then
		p.satOut = true -- first in line for the next race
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
	if not slot then
		-- every workshop is taken: first in line for one that frees up, or for the next race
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
	if back then
		p.level = back.level
		p.completed = back.completed
		p.lives = back.lives
		p.speed = back.speed
		p.grace = back.grace
		p.toys = back.toys
		p.catches = back.catches
		p.timeoutUntil = back.timeoutUntil
		p.lastProgressAt = back.lastProgressAt
		p.joinedLate = back.joinedLate
	end
	if self.practice then
		self.practice = false -- the race has two racers again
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
			speed = p.speed,
			grace = p.grace,
			toys = p.toys,
			catches = catches,
			timeoutUntil = timeoutUntil,
			lastProgressAt = p.lastProgressAt,
			joinedLate = p.joinedLate,
		}
	end
	self:_releaseGift(p)
	self.players[id] = nil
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
	p.pending = nil
	p.x, p.y, p.z = nil, nil, nil
	if self.phase == "Racing" and p.racing then
		if p.gift and not p.secured then
			self:_catch(p, now, "Reset")
		elseif p.inArena then
			p.inArena = false
		end
	end
end

-- Phase changes ------------------------------------------------------------------

function RaceCore:_resetWorld()
	for level in ipairs(self.layout.arenas) do
		for _, gift in ipairs(self.gifts[level]) do
			gift.owner = nil
		end
		self:_resetDeer(level)
	end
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
	for _, p in ipairs(self:_sortedPlayers()) do
		self:_resetRoundStats(p)
		self:_place(p, now)
	end
end

function RaceCore:_beginRound(now)
	local everyone = self:_sortedPlayers()
	if #everyone == 0 then
		self.phase = "Waiting"
		self.deadline = 0
		return
	end
	-- Whoever sat out the last race goes first, then join order.
	table.sort(everyone, function(a, b)
		if a.satOut ~= b.satOut then
			return a.satOut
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
	local racers = 0
	for index, p in ipairs(everyone) do
		self:_resetRoundStats(p)
		if index <= self.config.MAX_RACERS then
			racers = racers + 1
			p.racing = true
			p.slot = index
			p.satOut = false
			p.lastProgressAt = now
		else
			p.satOut = true
		end
	end
	self.practice = racers == 1
	for _, p in ipairs(everyone) do
		self:_place(p, now)
		self:_notify(p.id, "RaceStart", { practice = self.practice, racing = p.racing })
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
	for _, p in ipairs(self:_racers()) do
		-- an unopened present does not carry over; everything returns to the paddocks
		self:_releaseGift(p)
		p.inArena = false
		p.timeoutUntil = 0
		if self.practice then
			self:_stat(p.id, "PracticeRuns", 1)
		else
			self:_stat(p.id, "RacesPlayed", 1)
		end
	end
	if winner then
		if not self.practice then
			self:_stat(winner.id, "Wins", 1)
		end
		self:_stat(winner.id, "BestTime", seconds, "min")
	end
	self:_resetWorld()
	for _, p in ipairs(self:_sortedPlayers()) do
		self:_place(p, now)
		self:_notify(p.id, "RaceOver", {
			reason = reason,
			winner = winner and winner.name or nil,
			winnerId = winner and winner.id or nil,
			practice = self.practice,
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
	self:_releaseGift(p)
	p.inArena = false
	p.lives = p.lives - 1
	p.catches = p.catches + 1
	p.lastCatchCause = cause
	self:_stat(p.id, "TimesCaught", 1)
	if p.lives <= 0 then
		p.lives = 0
		p.timeoutUntil = now + self.config.TIMEOUT_SECONDS
		self:_notify(p.id, "Timeout", { seconds = self.config.TIMEOUT_SECONDS, cause = cause })
	else
		self:_notify(p.id, "Caught", { lives = p.lives, cause = cause })
	end
	if p.alive and p.slot then
		self:_teleport(p, self.layout.bases[p.slot].home, now, self.layout.village.tree)
	end
end

-- Leaving a paddock any way other than across the safe line.
function RaceCore:_eject(p, now, cause)
	if p.gift and not p.secured then
		self:_catch(p, now, cause)
		return
	end
	p.inArena = false
	self:_notify(p.id, "Returned", { cause = cause })
	if p.alive and p.slot then
		self:_teleport(p, self.layout.bases[p.slot].home, now, self.layout.village.tree)
	end
end

-- Requests (from ProximityPrompts; every one is validated here) ---------------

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

function RaceCore:requestEnter(id, slot, pos, now)
	local p = self.players[id]
	local ok, why = self:_canAct(p)
	if not ok then
		return false, why
	end
	if p.slot ~= slot then
		return false, "NotYourBase"
	end
	if p.inArena then
		return false, "AlreadyInPaddock"
	end
	if p.gift then
		return false, "OpenPresentFirst"
	end
	local gate = self.layout.bases[slot].gate
	if not pos or distance(pos.x, pos.z, gate.x, gate.z) > self.config.INTERACT_RANGE then
		return false, "TooFar"
	end
	local arena = self.layout.arenas[p.level]
	p.inArena = true
	p.budget = self.config.MOVE_BUDGET_STUDS
	self:_teleport(p, arena.entry(p.slot), now, { x = arena.cx, z = arena.cz })
	self:_notify(p.id, "Entered", { level = p.level })
	self:_touch(now)
	return true
end

function RaceCore:requestGrab(id, level, index, pos, now)
	local p = self.players[id]
	local ok, why = self:_canAct(p)
	if not ok then
		return false, why
	end
	if not p.inArena or p.level ~= level then
		return false, "WrongPaddock"
	end
	if p.gift then
		return false, "AlreadyCarrying"
	end
	local gift = self.gifts[level] and self.gifts[level][index]
	if not gift then
		return false, "NoSuchPresent"
	end
	if gift.owner ~= nil then
		return false, "AlreadyTaken"
	end
	if not pos or distance(pos.x, pos.z, gift.x, gift.z) > self.config.INTERACT_RANGE then
		return false, "TooFar"
	end
	gift.owner = id
	p.gift = gift
	p.secured = false
	p.carryAt = now
	self:_notify(p.id, "Grabbed", { level = level })
	self:_touch(now)
	return true
end

function RaceCore:_rollToy()
	local config = self.config
	local roll = self.random()
	local rarity = config.RARITY_ORDER[#config.RARITY_ORDER]
	local acc = 0
	for _, name in ipairs(config.RARITY_ORDER) do
		acc = acc + config.RARITIES[name].chance
		if roll < acc then
			rarity = name
			break
		end
	end
	local pool = {}
	for _, toy in ipairs(config.TOYS) do
		if toy.rarity == rarity then
			table.insert(pool, toy)
		end
	end
	local pick = pool[clamp(1 + math.floor(self.random() * #pool), 1, #pool)]
	return pick, config.RARITIES[rarity]
end

function RaceCore:requestOpen(id, slot, pos, now)
	local p = self.players[id]
	local ok, why = self:_canAct(p)
	if not ok then
		return false, why
	end
	if p.slot ~= slot then
		return false, "NotYourBase"
	end
	if not p.gift or not p.secured or p.gift.owner ~= id then
		return false, "NoSecuredPresent"
	end
	local chest = self.layout.bases[slot].chest
	if not pos or distance(pos.x, pos.z, chest.x, chest.z) > self.config.INTERACT_RANGE then
		return false, "TooFar"
	end

	self:_releaseGift(p)
	self:_touch(now)
	local toy, rarity = self:_rollToy()
	local speedBefore, graceBefore = p.speed, p.grace
	p.speed = math.min(self.config.MAX_SPEED, p.speed + rarity.speed)
	p.grace = math.min(self.config.MAX_GRACE, p.grace + rarity.grace)
	table.insert(p.toys, toy.key)
	p.completed = p.completed + 1
	p.lastProgressAt = now
	local finishedLevel = p.level
	local finished = finishedLevel >= #self.config.LEVELS
	if not finished then
		p.level = p.level + 1 -- exactly one level per opened present
	end
	self:_stat(p.id, "PresentsOpened", 1)
	self:_stat(p.id, "Toy:" .. toy.key, 1)
	self:_notify(p.id, "ToyFound", {
		toy = toy.key,
		name = toy.name,
		rarity = toy.rarity,
		speedGain = p.speed - speedBefore,
		graceGain = p.grace - graceBefore,
		speed = p.speed,
		grace = p.grace,
		level = finishedLevel,
		finished = finished,
	})
	if finished then
		self:_finish(p, now)
	end
	return true
end

-- Per-frame simulation ---------------------------------------------------------

function RaceCore:_stepRacer(p, now, dt, pos)
	local config = self.config
	if p.timeoutUntil > 0 and now >= p.timeoutUntil then
		p.timeoutUntil = 0
		p.lives = config.LIVES
		self:_notify(p.id, "TimeoutOver", {})
	end
	if not p.alive or not pos then
		p.x, p.y, p.z = nil, nil, nil
		return
	end

	if p.pending then
		if self:_resolvePending(p, pos, now) then
			return
		end
		p.budget = config.MOVE_BUDGET_STUDS
		p.lastX, p.lastZ = pos.x, pos.z
		p.idleX, p.idleZ = pos.x, pos.z -- being moved by the game is not "playing"
	end

	-- Walking a few steps counts as playing (standing still or hopping on the spot does not).
	if not p.idleX then
		p.idleX, p.idleZ = pos.x, pos.z
	elseif distance(pos.x, pos.z, p.idleX, p.idleZ) >= (config.IDLE_MOVE_STUDS or 4) then
		p.idleX, p.idleZ = pos.x, pos.z
		self:_touch(now)
	end

	local lastX, lastZ = p.lastX or pos.x, p.lastZ or pos.z
	local moved = distance(pos.x, pos.z, lastX, lastZ)
	if dt > 0 then
		local limit = config.MAX_SPEED * 1.5
		local vx = clamp((pos.x - lastX) / dt, -limit, limit)
		local vz = clamp((pos.z - lastZ) / dt, -limit, limit)
		p.vx = p.vx * 0.5 + vx * 0.5
		p.vz = p.vz * 0.5 + vz * 0.5
	end
	p.x, p.y, p.z = pos.x, pos.y, pos.z
	p.lastX, p.lastZ = pos.x, pos.z

	if not p.inArena then
		return
	end

	local arena = self.layout.arenas[p.level]
	local lx, lz = pos.x - arena.cx, pos.z - arena.cz

	-- movement budget (anti-teleport / gross speed hacks)
	local speedLimit = p.speed * config.MOVE_SPEED_TOLERANCE + config.MOVE_SPEED_SLACK
	p.budget = math.min(config.MOVE_BUDGET_STUDS, p.budget + speedLimit * dt) - moved
	if p.budget < 0 then
		self:_eject(p, now, "MovedTooFast")
		return
	end

	local margin = config.ARENA_BOUNDS_MARGIN
	if math.abs(lx) > arena.halfW + margin or math.abs(lz) > arena.halfD + margin or pos.y < -25 or pos.y > 80 then
		self:_eject(p, now, "LeftPaddock")
		return
	end

	if p.gift and not p.secured and lz >= arena.safeZ then
		p.secured = true
		p.inArena = false
		self:_stat(p.id, "Escapes", 1)
		self:_notify(p.id, "Escaped", { level = p.level })
		self:_teleport(p, self.layout.bases[p.slot].home, now, self.layout.bases[p.slot].chest)
	end
end

-- Moves the reindeer by one small step. Returns true when something was in
-- the way (paddock edge or a prop), which ends a charge.
function RaceCore:_moveDeer(level, deer, dirX, dirZ, stepLength, steerX, steerZ)
	local config = self.config
	local arena = self.layout.arenas[level]
	local blocked = false
	local nx = deer.x + dirX * stepLength
	local nz = deer.z + dirZ * stepLength
	local reach = config.DEER_RADIUS
	for _ = 1, 2 do
		for _, o in ipairs(arena.obstacles) do
			local ox, oz = nx - o.x, nz - o.z
			local d = math.sqrt(ox * ox + oz * oz)
			local minD = o.r + reach
			if d < minD then
				blocked = true
				if d < 1e-4 then
					ox, oz, d = 1, 0, 1
				end
				ox, oz = ox / d, oz / d
				nx, nz = o.x + ox * minD, o.z + oz * minD
				if steerX then
					-- slide around the prop on the side the target is on
					local tx, tz = -oz, ox
					if tx * (steerX - nx) + tz * (steerZ - nz) < 0 then
						tx, tz = -tx, -tz
					end
					nx, nz = nx + tx * stepLength * 0.75, nz + tz * stepLength * 0.75
				end
			end
		end
	end
	local maxX = arena.halfW - 3
	local minZ = -arena.halfD + 3
	local maxZ = arena.safeZ - config.DEER_SAFE_MARGIN
	if nx < -maxX or nx > maxX or nz < minZ or nz > maxZ then
		blocked = true
		nx = clamp(nx, -maxX, maxX)
		nz = clamp(nz, minZ, maxZ)
	end
	deer.x, deer.z = nx, nz
	return blocked
end

local function face(deer, tx, tz)
	local dx, dz = tx - deer.x, tz - deer.z
	local d = math.sqrt(dx * dx + dz * dz)
	if d > 1e-3 then
		deer.hx, deer.hz = dx / d, dz / d
	end
	return d
end

function RaceCore:_stepDeer(level, now, dt)
	local config = self.config
	local cfg = config.LEVELS[level]
	local arena = self.layout.arenas[level]
	local deer = self.deer[level]

	-- Who is carrying an unsecured present in this paddock?
	local carriers = 0
	local anyCarrier = nil
	local eligible = {}
	local nearest = nil
	for _, p in pairs(self.players) do
		if p.racing and p.inArena and p.level == level and p.gift and not p.secured and p.alive and p.timeoutUntil == 0 and p.x and not p.pending then
			carriers = carriers + 1
			local entry = { p = p, x = p.x - arena.cx, z = p.z - arena.cz }
			entry.dist = distance(entry.x, entry.z, deer.x, deer.z)
			anyCarrier = anyCarrier or entry
			if now - p.carryAt >= p.grace then
				table.insert(eligible, entry)
				if not nearest or entry.dist < nearest.dist or (entry.dist == nearest.dist and p.joinSeq < nearest.p.joinSeq) then
					nearest = entry
				end
			end
		end
	end

	local function idleMode()
		return carriers > 0 and "waking" or "return"
	end

	if deer.mode == "sleep" and carriers > 0 then
		deer.mode = "waking"
	end

	if deer.mode == "waking" then
		if nearest then
			deer.mode = "chase"
		elseif carriers == 0 then
			deer.mode = "return"
		else
			face(deer, anyCarrier.x, anyCarrier.z)
		end
	end

	if deer.mode == "return" then
		if nearest then
			deer.mode = "chase"
		elseif carriers > 0 then
			deer.mode = "waking"
		else
			local home = arena.deerHome
			local d = face(deer, home.x, home.z)
			local stepLength = cfg.speed * config.DEER_RETURN_FACTOR * dt
			if d <= stepLength + 0.05 then
				deer.x, deer.z = home.x, home.z
				deer.hx, deer.hz = 0, 1
				deer.mode = "sleep"
				deer.cooldownUntil = 0
			else
				self:_moveDeer(level, deer, deer.hx, deer.hz, stepLength, home.x, home.z)
			end
		end
	end

	if deer.mode == "chase" then
		if not nearest then
			deer.mode = idleMode()
		else
			local p = nearest.p
			deer.targetId = p.id
			-- aim a little ahead of a running player
			local leadTime = math.min(1.2, (cfg.lead or 0) * nearest.dist / cfg.speed)
			local aimX = nearest.x + p.vx * leadTime
			local aimZ = nearest.z + p.vz * leadTime
			local dx, dz = aimX - deer.x, aimZ - deer.z
			local d = math.sqrt(dx * dx + dz * dz)
			if d > 1e-3 then
				dx, dz = dx / d, dz / d
				if cfg.sway then
					local a = math.sin(now * cfg.sway.freq * 2 * math.pi) * cfg.sway.angle
					-- dancing only when there is room; close in, go straight
					a = a * clamp((nearest.dist - 6) / 10, 0, 1)
					local c, s = math.cos(a), math.sin(a)
					dx, dz = dx * c - dz * s, dx * s + dz * c
				end
				deer.hx, deer.hz = dx, dz
				self:_moveDeer(level, deer, dx, dz, math.min(d, cfg.speed * dt), aimX, aimZ)
			end
			if cfg.charge and now >= deer.cooldownUntil and nearest.dist <= cfg.charge.range and nearest.dist > 1e-3 then
				-- Telegraph: stop, stomp and lock the dash direction NOW. The lane
				-- it will dash along is shown to players, so stepping aside dodges it.
				deer.mode = "windup"
				deer.modeUntil = now + cfg.charge.windup
				-- Aim where a player who keeps running the same way will be when
				-- the dash arrives; changing direction is what saves you.
				local charge = cfg.charge
				local aimX, aimZ = nearest.x, nearest.z
				for _ = 1, 2 do
					local t = charge.windup + distance(aimX, aimZ, deer.x, deer.z) / charge.speed
					aimX = nearest.x + p.vx * t
					aimZ = math.min(nearest.z + p.vz * t, arena.safeZ - 1)
				end
				local aimDist = distance(aimX, aimZ, deer.x, deer.z)
				if aimDist < 1e-3 then
					aimX, aimZ, aimDist = nearest.x, nearest.z, nearest.dist
				end
				deer.dirX = (aimX - deer.x) / aimDist
				deer.dirZ = (aimZ - deer.z) / aimDist
				deer.hx, deer.hz = deer.dirX, deer.dirZ
				deer.laneX, deer.laneZ = deer.x, deer.z
				-- The dash stops a little past the spot it aimed at, so a dodged
				-- reindeer ends up beside or behind the player, never blocking the exit.
				deer.laneLength = math.min(charge.speed * charge.duration, aimDist + config.CHARGE_OVERSHOOT)
				deer.chargeLeft = deer.laneLength
			end
		end
	elseif deer.mode == "windup" then
		if carriers == 0 then
			deer.mode = "return" -- everyone escaped or was caught: no need to dash
		elseif now >= deer.modeUntil then
			deer.mode = "charge"
			deer.modeUntil = now + cfg.charge.duration
		end
	elseif deer.mode == "charge" then
		local stepLength = math.min(cfg.charge.speed * dt, deer.chargeLeft or 0)
		local blocked = self:_moveDeer(level, deer, deer.dirX, deer.dirZ, stepLength, nil, nil)
		deer.chargeLeft = (deer.chargeLeft or 0) - stepLength
		deer.hx, deer.hz = deer.dirX, deer.dirZ
		if blocked or deer.chargeLeft <= 0.01 or now >= deer.modeUntil then
			deer.mode = "recover"
			deer.modeUntil = now + cfg.charge.recover
			deer.cooldownUntil = now + cfg.charge.cooldown
		end
	elseif deer.mode == "recover" then
		if now >= deer.modeUntil then
			deer.mode = nearest and "chase" or idleMode()
		end
	end

	-- Catch anybody eligible who is within reach (not while the reindeer rests).
	if deer.mode == "chase" or deer.mode == "windup" or deer.mode == "charge" then
		local caught = nil
		for _, entry in ipairs(eligible) do
			if distance(entry.x, entry.z, deer.x, deer.z) <= config.CATCH_RADIUS then
				caught = caught or {}
				table.insert(caught, entry.p)
			end
		end
		if caught then
			for _, p in ipairs(caught) do
				if p.gift and not p.secured then
					-- kept for tuning and tests: how the catch happened
					p.lastCatchInfo = { mode = deer.mode, after = now - p.carryAt, z = p.z - arena.cz }
					self:_catch(p, now, "Reindeer")
				end
			end
		end
	end
end

--[[
	now       : seconds (any monotonic clock, shared with the request calls)
	dt        : seconds since the previous step
	positions : { [id] = { x, y, z } } for every player with a living character
]]
function RaceCore:step(now, dt, positions)
	dt = clamp(dt or 0, 0, 0.25)
	positions = positions or {}
	local count = self:playerCount()

	if self.phase == "Waiting" then
		if count > 0 then
			self:_startCountdown(now, self.config.COUNTDOWN_SECONDS)
		end
		return
	end

	if self.phase == "Countdown" then
		if count == 0 then
			self.phase = "Waiting"
			self.deadline = 0
		elseif now >= self.deadline then
			self:_beginRound(now)
		end
		self:_trackIdle(positions, now)
		return
	end

	if self.phase == "Results" then
		if count == 0 then
			self.phase = "Waiting"
			self.deadline = 0
		elseif now >= self.deadline then
			self:_startCountdown(now, self.config.COUNTDOWN_SECONDS)
		end
		self:_trackIdle(positions, now)
		return
	end

	-- Racing
	local racers = self:_racers()
	if #racers == 0 then
		if count == 0 then
			self.phase = "Waiting"
			self.deadline = 0
			self:_resetWorld()
		else
			self:_startCountdown(now, self.config.CHALLENGER_COUNTDOWN_SECONDS)
		end
		return
	end
	if #racers == 1 and not self.practice then
		-- everyone else left: the last racer keeps playing as practice
		self.practice = true
		self:_notify(racers[1].id, "NowPractice", {})
	end
	if self.practice and count > #racers then
		-- somebody is waiting: stop practising and start a real race together
		for _, p in ipairs(self:_sortedPlayers()) do
			self:_notify(p.id, "Challenger", { seconds = self.config.CHALLENGER_COUNTDOWN_SECONDS })
		end
		self:_startCountdown(now, self.config.CHALLENGER_COUNTDOWN_SECONDS)
		return
	end

	-- A workshop came free while somebody is waiting: they join the race now.
	if count > #racers and #racers < self.config.MAX_RACERS and self.config.LATE_JOIN ~= false then
		for _, p in ipairs(self:_sortedPlayers()) do
			if not p.racing and #racers < self.config.MAX_RACERS then
				self:_joinRunningRace(p, now)
				if p.racing then
					table.insert(racers, p)
					self:_place(p, now)
				end
			end
		end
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
			self:_startCountdown(now, self.config.COUNTDOWN_SECONDS)
			return
		end
		if not self.idleWarned and quiet >= idleLimit - (self.config.RACE_IDLE_WARNING_SECONDS or 30) then
			self.idleWarned = true
			for _, p in ipairs(self:_sortedPlayers()) do
				self:_notify(p.id, "IdleWarning", { seconds = math.ceil(idleLimit - quiet) })
			end
		end
	end

	-- Reindeer move in small sub-steps so a fast charge can never tunnel past a player.
	local steps = math.max(1, math.ceil(dt / (1 / 30)))
	local h = dt / steps
	for level in ipairs(self.layout.arenas) do
		for i = 1, steps do
			self:_stepDeer(level, now - dt + h * i, h)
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
			p.pending = nil -- give up; the normal zone checks take over
			return false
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

function RaceCore:desiredSpeed(id)
	local p = self.players[id]
	if not p then
		return self.config.LOBBY_SPEED, false
	end
	if self.phase == "Racing" and p.racing then
		if p.timeoutUntil > 0 then
			return 0, true -- frozen
		end
		return p.speed, false
	end
	return self.config.LOBBY_SPEED, false
end

function RaceCore:carryState(id)
	local p = self.players[id]
	if not p or not p.gift then
		return "None"
	end
	return p.secured and "Secured" or "Carrying"
end

-- What should this player do next? (drives the on-screen hint)
function RaceCore:objective(id)
	local p = self.players[id]
	if not p then
		return "None"
	end
	if self.phase == "Countdown" then
		return "GetReady"
	elseif self.phase == "Results" then
		return "Results"
	elseif self.phase ~= "Racing" then
		return "None"
	end
	if not p.racing then
		return "Spectate"
	end
	if p.timeoutUntil > 0 then
		return "Timeout"
	end
	if p.gift and p.secured then
		return "OpenPresent"
	end
	if p.gift then
		return "Run"
	end
	if p.inArena then
		return "GrabPresent"
	end
	return "UseGate"
end

return RaceCore
