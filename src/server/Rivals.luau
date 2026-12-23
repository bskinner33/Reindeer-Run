--[[
	Reindeer Run - AI racers: what they decide and where they walk.

	PURE, like the rule engine: no Roblox API is touched, so whole races with AI
	racers run in the rule tests (Tests/RivalsSpec).

	An AI racer is an ordinary racer to the rules (server/RaceCore, `bot = true`).
	This module is its head and its legs, and nothing more:

	  * it walks. Every step is at most the speed the rules allow that racer at
	    that moment (RaceCore:desiredSpeed) times its `pace`, which is never more
	    than 1. It walks round walls and scenery on the same map of squares the
	    reindeer use, and may go wherever a person fits, crawl-through gaps included.
	  * it asks for the same three things a person can: take this present, open my
	    present, press this power button (RaceCore:requestGrab / requestOpen /
	    requestPower). The rules answer exactly as they would for a person: too
	    far is too far, a present somebody else took is gone, a power that is
	    resting is resting.
	  * its position goes to RaceCore:step with everybody else's, so the reindeer
	    chase it, catch it, and the movement checks judge it, like anyone.

	It has no other way to change the race: it never writes to a racer's record.

	They are meant to be believable opponents, not perfect ones (Config.RIVAL_ROSTER):
	each takes a moment to react, sometimes does not notice a warning at all,
	dithers after grabbing, forgets the short cuts and its toys now and then, and
	has its own taste in presents.
]]

local shared = game:GetService("ReplicatedStorage"):WaitForChild("ReindeerRun")
local Nav = require(shared:WaitForChild("Nav"))

local Rivals = {}
Rivals.__index = Rivals

local GRAB_REACH = 7 -- how close it walks before picking a present up (a person's prompt reaches 10)
local PATH_LIMIT = 30000
local AVOID_RADIUS = 27 -- how wide a berth it gives a reindeer that is awake, when it thinks of it
local AVOID_COST = 4

local function hypot(x, z)
	return math.sqrt(x * x + z * z)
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

-- The habits of one racer at the difficulty that is set (see shared/Config).
function Rivals.profile(config, entry)
	local d = (config.RIVAL_DIFFICULTIES or {})[config.RIVAL_DIFFICULTY] or {}
	local function chance(value, factor)
		return clamp((value or 0) * (factor or 1), 0, 0.98)
	end
	local slow = d.slow or 1
	local easy = d.rest or 1
	return {
		pace = clamp((entry.pace or 1) * (d.pace or 1), 0.5, 1), -- never faster than the rules allow
		reaction = (entry.reaction or 0.5) * slow,
		hesitation = (entry.hesitation or 0.5) * slow,
		fumble = (entry.fumble or 0.5) * slow,
		rest = (entry.rest or 3) * easy,
		ponder = (entry.ponder or 2) * easy,
		dawdle = clamp((entry.dawdle or 0) * easy, 0, 0.9),
		notice = chance(entry.notice, d.notice),
		shortcuts = chance(entry.shortcuts, d.shortcuts),
		hides = chance(entry.hides, 1),
		magic = chance(entry.magic, d.magic),
		whim = (entry.whim or 0) * (d.whim or 1),
		reach = (entry.reach or 0) * (d.reach or 1),
		wants = entry.wants or {},
		patience = (entry.patience or 0) * (d.patience or 1),
		lead = d.lead or 1, -- levels it may be ahead of the best person before it starts to wait
	}
end

-- The place in the village nearest to a point in a region (region coordinates).
local function homePoint(radius, lx, lz)
	local dx, dz = lx, lz - radius -- from the tree
	local d = hypot(dx, dz)
	if d < 1e-3 then
		return 0, 3
	end
	local r = radius - 3.5
	return dx / d * r, radius + dz / d * r
end
Rivals.homePoint = homePoint

-- Is this place inside a telegraphed charge lane or pounce ring? Returns the
-- way to step out of it ({ key, x, z, either }), or nil.
function Rivals.danger(config, level, deer, lx, lz, homeX, homeZ)
	if deer.mode == "windup" or deer.mode == "charge" then
		local along = (lx - deer.laneX) * deer.dirX + (lz - deer.laneZ) * deer.dirZ
		local offset = -(lx - deer.laneX) * deer.dirZ + (lz - deer.laneZ) * deer.dirX
		if along > -3 and along < (deer.laneLength or 0) + 4 and math.abs(offset) < config.CATCH_RADIUS + 2.2 then
			local side = offset >= 0 and 1 or -1
			-- prefer the side that is also towards home
			local towardHome = -(homeX - lx) * deer.dirZ + (homeZ - lz) * deer.dirX
			if math.abs(offset) < 1.2 and towardHome ~= 0 then
				side = towardHome > 0 and 1 or -1
			end
			return { key = "charge" .. tostring(deer.modeUntil), x = -deer.dirZ * side, z = deer.dirX * side, either = true }
		end
	elseif deer.mode == "leapwind" or deer.mode == "leap" then
		local radius = config.LEVELS[level].leap.radius
		local cx, cz = deer.leapX, deer.leapZ
		local d = hypot(lx - cx, lz - cz)
		if d < radius + 2.5 then
			local ax, az
			if d > 0.5 then
				ax, az = (lx - cx) / d, (lz - cz) / d
			else
				ax, az = 1, 0
			end
			-- leave the ring on the side nearer home, if that is not through its middle
			local hx, hz = homeX - lx, homeZ - lz
			local hd = hypot(hx, hz)
			if hd > 1e-3 and (hx * ax + hz * az) / hd > -0.2 then
				ax, az = ax + hx / hd * 0.6, az + hz / hd * 0.6
				local n = hypot(ax, az)
				ax, az = ax / n, az / n
			end
			return { key = "leap" .. tostring(deer.leapX) .. tostring(deer.leapZ), x = ax, z = az, either = false }
		end
	end
	return nil
end

--[[
	config, layout : shared/Config and the result of shared/Layout.build
	core           : the RaceCore whose AI racers these are
	seed           : makes their small choices differ from server to server
]]
function Rivals.new(config, layout, core, seed)
	local self = setmetatable({}, Rivals)
	self.config = config
	self.layout = layout
	self.core = core
	self.seed = math.floor(seed or 1)
	self.bots = {} -- [id] = what one AI racer has in mind
	self.order = {} -- ids, in the order they joined
	self.searches = 0 -- ways round the walls worked out in this step
	-- for the server log and the tests
	self.counts = { searches = 0, stuck = 0, grabs = 0, missed = 0, opens = 0, powers = 0, dodges = 0 }
	return self
end

function Rivals:_add(id, key)
	if self.bots[id] then
		return
	end
	local entry = nil
	for _, candidate in ipairs(self.config.RIVAL_ROSTER or {}) do
		if candidate.key == key then
			entry = candidate
		end
	end
	if not entry then
		return
	end
	local number = 0
	for i = 1, #key do
		number = (number * 31 + string.byte(key, i)) % 100003
	end
	table.insert(self.order, id)
	self.bots[id] = {
		id = id,
		key = key,
		entry = entry,
		profile = Rivals.profile(self.config, entry),
		random = lcg(self.seed * 131 + number + #self.order * 7919),
		x = nil, -- world position; the rule engine says where it starts
		y = self.layout.spawnHeight,
		z = nil,
		fx = 0, -- which way it faces (world)
		fz = 1,
		mode = "idle", -- for its figure: idle / run / carry / frozen / cheer
		restUntil = 0,
		thinkAt = 0,
		stagger = (#self.order % 5) * 0.04,
		layer = "player",
		catches = 0,
		roundId = -1,
	}
end

function Rivals:_remove(id)
	self.bots[id] = nil
	for i, other in ipairs(self.order) do
		if other == id then
			table.remove(self.order, i)
			break
		end
	end
end

-- Everything it had in mind about where it was going.
local function forget(bot)
	bot.target = nil
	bot.path = nil
	bot.aimX, bot.aimZ, bot.aimRegion = nil, nil, nil
	bot.route = nil
	bot.actAt = nil
	bot.dangerKey = nil
	bot.checkAt = nil
end

--[[
	The rule engine's events. Call for every event that is drained from the core.
	Returns true when the event was only for an AI racer (the server script has
	nothing more to do with it).
]]
function Rivals:handle(e)
	if e.type == "rival" then
		if e.action == "joined" then
			self:_add(e.id, e.key)
		else
			self:_remove(e.id)
		end
		return false -- the server script builds or removes its figure
	end
	local bot = e.id and self.bots[e.id]
	if not bot then
		return false
	end
	if e.type == "teleport" then
		-- the game puts it somewhere (the start line, the village edge after a catch, the podium)
		bot.x, bot.y, bot.z = e.x, e.y, e.z
		if e.lookAt then
			local dx, dz = e.lookAt.x - e.x, e.lookAt.z - e.z
			local d = hypot(dx, dz)
			if d > 0.5 then
				bot.fx, bot.fz = dx / d, dz / d
			end
		end
		forget(bot)
		return true
	elseif e.type == "respawn" then
		local p = self.core.players[e.id]
		if p and p.pending then
			bot.x, bot.y, bot.z = p.pending.x, p.pending.y, p.pending.z
		end
		forget(bot)
		return true
	end
	return true -- nothing else is ever sent to an AI racer
end

-- Adds where every AI racer is to the positions the rule engine is given.
function Rivals:fill(positions)
	for id, bot in pairs(self.bots) do
		if bot.x then
			positions[id] = { x = bot.x, y = bot.y, z = bot.z }
		end
	end
	return positions
end

function Rivals:_pos(bot)
	return { x = bot.x, y = bot.y, z = bot.z }
end

-- Movement -----------------------------------------------------------------------

function Rivals:_face(bot, dx, dz)
	local d = hypot(dx, dz)
	if d > 1e-3 then
		bot.fx, bot.fz = dx / d, dz / d
	end
end

-- One step straight towards a place in the world (the village has nothing in the way
-- on the ring road). Returns true when it is there.
function Rivals:_stepWorld(bot, tx, tz, speed, dt)
	local dx, dz = tx - bot.x, tz - bot.z
	local d = hypot(dx, dz)
	if d < 0.4 then
		return true
	end
	local stepLength = math.min(d, speed * dt)
	bot.x, bot.z = bot.x + dx / d * stepLength, bot.z + dz / d * stepLength
	self:_face(bot, dx, dz)
	bot.moving = true
	return false
end

-- Round the village on the ring road to a place in the world.
function Rivals:_walkWorld(bot, tx, tz, speed, dt, now)
	if not bot.route or now >= bot.thinkAt or hypot(bot.route.x - bot.x, bot.route.z - bot.z) < 1 then
		bot.thinkAt = now + self.config.RIVAL_THINK_SECONDS + bot.stagger
		local route = self.layout.route(bot.x, bot.z, tx, tz)
		local point = route[1]
		if #route > 1 and hypot(point.x - bot.x, point.z - bot.z) < 3 then
			point = route[2]
		end
		bot.route = point
	end
	bot.path = nil
	bot.aimRegion = nil
	return self:_stepWorld(bot, bot.route.x, bot.route.z, speed, dt)
end

-- Where to head next to get from one place in a region to another, round
-- whatever is in the way (region coordinates). `fresh`: how old its way may get.
function Rivals:_aim(bot, region, lx, lz, tx, tz, now, layer, fresh, avoid)
	local nav = region.nav
	-- judged on its own map: one that has forgotten the crawl-throughs does not see through them either
	local direct = Nav.clear(nav, layer, lx, lz, tx, tz)
	if direct and avoid then
		-- not straight past a reindeer that is awake (straight away from it is fine)
		local near = Nav.segmentDistance(lx, lz, tx, tz, avoid.x, avoid.z)
		local ends = math.min(hypot(lx - avoid.x, lz - avoid.z), hypot(tx - avoid.x, tz - avoid.z))
		if near < avoid.r and near < ends - 0.5 then
			direct = false
		end
	end
	if direct then
		bot.path = nil
		return tx, tz
	end
	local path = bot.path
	local stale = not path or bot.pathRegion ~= region or bot.pathLayer ~= layer or now >= (bot.pathAt or 0) or hypot(tx - (bot.goalX or tx), tz - (bot.goalZ or tz)) > 12
	-- one racer at most works out a new way in any one step of the server
	if stale and self.searches < 1 and now >= (bot.searchAt or 0) then
		self.searches = self.searches + 1
		self.counts.searches = self.counts.searches + 1
		path = Nav.path(nav, layer, lx, lz, tx, tz, PATH_LIMIT, avoid)
		if not path and layer ~= "player" then
			path = Nav.path(nav, "player", lx, lz, tx, tz, PATH_LIMIT, avoid)
		end
		bot.path, bot.pathRegion, bot.pathLayer, bot.pathIndex = path, region, layer, 1
		bot.pathAt = now + fresh
		bot.searchAt = now + self.config.RIVAL_REPATH_SECONDS
		bot.goalX, bot.goalZ = tx, tz
	end
	if path and #path > 0 then
		local index = math.min(bot.pathIndex or 1, #path)
		index = Nav.furthestVisible(nav, layer, lx, lz, path, index, 10, avoid)
		local point = path[index]
		if index < #path and hypot(point.x - lx, point.z - lz) < 1.0 then
			index = index + 1
			point = path[index]
		end
		bot.pathIndex = index
		return point.x, point.z
	end
	return tx, tz
end

-- One step towards a place in a region, round whatever is in the way.
-- Returns true when it has arrived.
function Rivals:_walkLocal(bot, region, tx, tz, speed, dt, now, lean, fresh, avoid)
	local nav = region.nav
	local lx, lz = region.toLocal(bot.x, bot.z)
	if hypot(tx - lx, tz - lz) < 0.6 then
		return true
	end
	if bot.aimRegion ~= region or not bot.aimX or now >= bot.thinkAt or hypot(bot.aimX - lx, bot.aimZ - lz) < 0.8 then
		bot.thinkAt = now + self.config.RIVAL_THINK_SECONDS + bot.stagger
		bot.aimX, bot.aimZ = self:_aim(bot, region, lx, lz, tx, tz, now, bot.layer, fresh or 4, avoid)
		bot.aimRegion = region
	end
	bot.route = nil
	local dx, dz = bot.aimX - lx, bot.aimZ - lz
	local d = hypot(dx, dz)
	if d < 1e-3 then
		return false
	end
	dx, dz = dx / d, dz / d
	if lean then
		-- dodge: go where the dodge says, as long as that is not into a wall
		if not Nav.blocked(nav, "player", lx + lean.x * 2.5, lz + lean.z * 2.5) then
			dx, dz = lean.x, lean.z
		elseif lean.either and not Nav.blocked(nav, "player", lx - lean.x * 2.5, lz - lean.z * 2.5) then
			dx, dz = -lean.x, -lean.z
		end
		d = 1e9
	end
	local stepLength = math.min(d, speed * dt)
	local nx, nz = lx + dx * stepLength, lz + dz * stepLength
	if Nav.blocked(nav, "player", nx, nz) and Nav.index(nav, nx, nz) ~= nil then
		-- slide along whatever it bumped into, as a character does
		if not Nav.blocked(nav, "player", nx, lz) then
			nz = lz
		elseif not Nav.blocked(nav, "player", lx, nz) then
			nx = lx
		else
			nx, nz = lx, lz
			bot.aimX = nil -- look again
		end
	end
	local world = region.toWorld(nx, 0, nz)
	self:_face(bot, world.x - bot.x, world.z - bot.z)
	bot.x, bot.z = world.x, world.z
	bot.moving = true
	return false
end

-- Decisions ------------------------------------------------------------------------

-- How long it admires a new toy. A racer who is ahead of every person takes a
-- longer look (its `patience`, for every level beyond the difficulty's `lead`),
-- so that beginners are not left behind at once.
function Rivals:_rest(bot, p)
	local profile = bot.profile
	local seconds = profile.rest * (0.7 + 0.6 * bot.random())
	if profile.patience > 0 then
		local best = nil
		for _, other in pairs(self.core.players) do
			if other.racing and not other.bot and (best == nil or other.completed > best) then
				best = other.completed
			end
		end
		if best then
			seconds = seconds + profile.patience * math.max(0, p.completed - best - profile.lead)
		end
	end
	return math.min(seconds, self.config.RIVAL_REST_MAX_SECONDS or 45)
end

-- Which present it fancies. The easy choice is the shortest outing (the walk
-- there plus the run home). Each of them likes to go a bit further than that
-- (its `reach`) - less so once this reindeer has caught it - and its taste and
-- its whims are added.
function Rivals:_choose(bot, p)
	local core, profile = self.core, bot.profile
	local region = self.layout.regions[p.level]
	local deer = core.deer[p.level]
	local awake = deer.mode ~= "sleep"
	local wants = profile.wants
	local red, gold = wants.red or 0, wants.gold or 0
	if wants.plan and p.level <= 2 then
		-- a planner takes the risky, luckier presents while the reindeer are slow
		red, gold = 20, -40
	end
	local lx, lz = region.toLocal(bot.x, bot.z)
	local shortest = math.huge
	for _, gift in ipairs(core.gifts[p.level]) do
		if gift.out and gift.owner == nil then
			shortest = math.min(shortest, hypot(gift.lx - lx, gift.lz - lz) + hypot(gift.lx, gift.lz))
		end
	end
	if bot.caughtLevel ~= p.level then
		bot.caughtLevel, bot.caughtHere = p.level, 0
	end
	local fancy = shortest + profile.reach * (0.5 + bot.random()) / (1 + 1.5 * bot.caughtHere)
	local best, bestScore = nil, math.huge
	for index, gift in ipairs(core.gifts[p.level]) do
		if gift.out and gift.owner == nil then
			local mine = hypot(gift.lx - lx, gift.lz - lz)
			local score = math.abs(mine + hypot(gift.lx, gift.lz) - fancy)
			if gift.tier == "red" then
				score = score + red
			elseif gift.tier == "gold" then
				score = score + gold
			end
			if awake and hypot(gift.lx - deer.x, gift.lz - deer.z) < 45 then
				score = score + (wants.deer or 0)
			end
			-- somebody else is plainly going to get there first
			for id, other in pairs(core.players) do
				if id ~= bot.id and other.racing and other.level == p.level and not other.gift and other.x then
					if hypot(gift.x - other.x, gift.z - other.z) < mine - 6 then
						score = score + 35
						break
					end
				end
			end
			score = score + (bot.random() - 0.5) * 2 * profile.whim
			if score < bestScore then
				best, bestScore = index, score
			end
		end
	end
	return best
end

-- Should it be dodging right now? Returns a direction to lean (or nil), and
-- whether it is in danger at all.
function Rivals:_dodge(bot, p, deer, lx, lz, homeX, homeZ, now)
	local danger = Rivals.danger(self.config, p.level, deer, lx, lz, homeX, homeZ)
	if not danger then
		bot.dangerKey = nil
		return nil, false
	end
	if bot.dangerKey ~= danger.key then
		bot.dangerKey = danger.key
		bot.dangerAt = now
		-- sometimes it simply does not see the warning
		bot.dangerSeen = bot.random() < bot.profile.notice
		bot.dangerReact = bot.profile.reaction * (0.7 + 0.6 * bot.random())
		if bot.dangerSeen then
			self.counts.dodges = self.counts.dodges + 1
		end
	end
	if not bot.dangerSeen or now - bot.dangerAt < bot.dangerReact then
		return nil, true -- has not reacted (yet)
	end
	return danger, true
end

function Rivals:_press(bot, name, now)
	local ok = self.core:requestPower(bot.id, name, now)
	if ok then
		self.counts.powers = self.counts.powers + 1
		bot.casts = (bot.casts or 0) + 1 -- its figure waves its toy
		bot.lastPower = name
	end
	return ok
end

-- The toy buttons, pressed the way a person would: a Dash to get out of the
-- way, and one of the others when the reindeer is close behind.
function Rivals:_magic(bot, p, deer, lx, lz, dodging, now)
	if not bot.magicOn or now < (bot.magicAt or 0) then
		return
	end
	bot.magicAt = now + 0.3
	local core = self.core
	if (p.sparks or 0) <= 0 then
		return
	end
	if dodging and core:powerLevel(p, "Dash") > 0 and now >= (p.cooldowns.Dash or 0) then
		self:_press(bot, "Dash", now)
		return
	end
	local d = hypot(lx - deer.x, lz - deer.z)
	local awake = deer.mode ~= "sleep" and deer.mode ~= "waking" and deer.mode ~= "doze"
	if not (awake and deer.known[bot.id] and d < 14 and not p.decoy) then
		return
	end
	for _, name in ipairs({ "Lullaby", "Decoy", "Freeze", "Zoom" }) do
		if core:powerLevel(p, name) > 0 and now >= (p.cooldowns[name] or 0) then
			if name ~= "Freeze" or now >= deer.slowUntil then
				if self:_press(bot, name, now) then
					return
				end
			end
		end
	end
end

function Rivals:_stepBot(bot, p, now, dt)
	local core, config, layout = self.core, self.config, self.layout
	local profile = bot.profile
	bot.moving = false
	if not bot.x or p.pending then
		bot.mode = "idle"
		return
	end
	if core.phase ~= "Racing" or not p.racing then
		-- on the start line, or at the results (the first three cheer on the podium)
		local cheer = false
		if core.phase == "Results" and core.endReason == "Won" then
			for place = 1, math.min(3, #core.standings) do
				cheer = cheer or core.standings[place].id == bot.id
			end
		end
		bot.mode = cheer and "cheer" or "idle"
		bot.roundId = -1
		return
	end
	if bot.roundId ~= core.roundId then
		-- a new race (or it has just joined one): they do not all set off in the same instant
		bot.roundId = core.roundId
		bot.catches = p.catches
		bot.restUntil = now + 0.4 + bot.random() * (1 + profile.rest * 0.4)
		bot.pondered = false
		bot.caughtLevel, bot.caughtHere = nil, 0 -- what happened last race is forgotten
		forget(bot)
	end
	if p.timeoutUntil > 0 then
		bot.mode = "frozen"
		forget(bot)
		return
	end
	if p.catches ~= bot.catches then
		-- caught (the game has put it back at the village edge): a moment to get over it
		bot.catches = p.catches
		if bot.caughtLevel ~= p.level then
			bot.caughtLevel, bot.caughtHere = p.level, 0
		end
		bot.caughtHere = bot.caughtHere + 1
		bot.restUntil = now + 1 + profile.reaction * 2 + profile.hesitation
		bot.pondered = false
		forget(bot)
	end
	local speed = core:desiredSpeed(bot.id, now) * profile.pace

	-- Home safe with a present: a few more steps into the village, then open it.
	if p.gift and p.secured then
		bot.mode = "carry"
		bot.target = nil
		bot.path, bot.aimX, bot.aimRegion = nil, nil, nil
		bot.actAt = bot.actAt or (now + 0.5 + profile.fumble * (0.6 + 0.8 * bot.random()))
		if now < bot.actAt then
			-- still coming to a stop, a little way inside the safe line
			local d = hypot(bot.x, bot.z)
			if d > config.VILLAGE_RADIUS - 9 then
				self:_stepWorld(bot, bot.x / d * (config.VILLAGE_RADIUS - 10), bot.z / d * (config.VILLAGE_RADIUS - 10), speed, dt)
			end
			return
		end
		bot.actAt = nil
		if core:requestOpen(bot.id, self:_pos(bot), now) then
			self.counts.opens = self.counts.opens + 1
			bot.restUntil = now + self:_rest(bot, p)
			bot.cheerUntil = now + 1.8 -- look what I got!
			bot.pondered = false
			forget(bot)
		end
		return
	end

	-- Carrying a present that is not safe yet: run for the village.
	if p.gift then
		bot.mode = "carry"
		local region = layout.regions[p.level]
		local lx, lz = region.toLocal(bot.x, bot.z)
		local deer = core.deer[p.level]
		local homeX, homeZ = homePoint(config.VILLAGE_RADIUS, lx, lz)
		-- it can see a warning while it is still dithering
		local lean, threatened = self:_dodge(bot, p, deer, lx, lz, homeX, homeZ, now)
		if now - p.carryAt < (bot.hesitation or 0) then
			return -- "I've got it! ...which way?"
		end
		self:_magic(bot, p, deer, lx, lz, lean ~= nil, now)
		if p.hidden then
			-- stay put while the reindeer is fooled and still near; then make a run for it
			local d = hypot(lx - deer.x, lz - deer.z)
			if p.hideUntil - now > 0.5 and deer.mode ~= "sleep" and (deer.mode ~= "return" or d < 30) then
				return
			end
		elseif bot.useHide and not threatened then
			local d = hypot(lx - deer.x, lz - deer.z)
			if deer.mode ~= "sleep" and d > config.HIDE_MIN_DISTANCE + 6 and d < 40 then
				for _, hide in ipairs(region.hides) do
					local toHide = hypot(hide.x - lx, hide.z - lz)
					local onTheWay = hypot(hide.x - homeX, hide.z - homeZ) < hypot(lx - homeX, lz - homeZ)
					if toHide < 16 and onTheWay then
						if toHide < 1 then
							bot.useHide = false -- one hiding place per present
						else
							self:_walkLocal(bot, region, hide.x, hide.z, speed, dt, now, nil, 2)
						end
						return
					end
				end
			end
		end
		-- a careful one goes round a reindeer that is awake instead of straight past it
		local avoid = nil
		if bot.wary and deer.mode ~= "sleep" and deer.mode ~= "doze" and deer.mode ~= "recover" then
			avoid = { x = deer.x, z = deer.z, r = AVOID_RADIUS, cost = AVOID_COST }
		end
		self:_walkLocal(bot, region, homeX, homeZ, speed, dt, now, lean, config.RIVAL_REPATH_SECONDS, avoid)
		return
	end

	-- Nothing in hand.
	if now < bot.restUntil then
		bot.mode = now < (bot.cheerUntil or 0) and "cheer" or "idle"
		return
	end
	bot.mode = "run"
	local region = layout.regions[p.level]
	local gifts = core.gifts[p.level]
	local lx, lz = region.toLocal(bot.x, bot.z)
	-- now and then it stops to look about, as anybody does who is not sure of the way
	if bot.dawdleAt == nil or now > bot.dawdleAt + 6 then
		bot.dawdleAt = now + 2.5 + 3 * bot.random()
	elseif now >= bot.dawdleAt and not bot.actAt then
		bot.dawdleAt = now + 2.5 + 3 * bot.random()
		if bot.random() < profile.dawdle then
			bot.restUntil = now + 0.7 + 1.5 * bot.random()
			bot.dawdleAt = bot.restUntil + 2.5 + 3 * bot.random()
			bot.mode = "idle"
			return
		end
	end
	if Nav.index(region.nav, lx, lz) == nil or (self.layout.inVillage(bot.x, bot.z, 0) and Nav.blocked(region.nav, "player", lx, lz)) then
		-- not on this region's map yet (or on a square of it that is another territory's
		-- ground, just inside the safe line): round the village on the ring road to its way in.
		-- It has not picked a present: it will look when it gets there.
		bot.target = nil
		self:_walkWorld(bot, region.mouth.x, region.mouth.z, speed, dt, now)
		return
	end
	local gift = bot.target and bot.targetLevel == p.level and gifts[bot.target] or nil
	if gift and (not gift.out or gift.owner ~= nil) then
		-- somebody else got it, or it is gone: a moment of "oh!"
		self.counts.missed = self.counts.missed + 1
		forget(bot)
		bot.restUntil = now + profile.reaction * (1 + bot.random())
		bot.mode = "idle"
		return
	end
	if not gift then
		if not bot.pondered then
			-- at the way in: a look at what is out there before choosing
			bot.pondered = true
			bot.restUntil = now + profile.ponder * (0.5 + bot.random())
			local ahead = region.toWorld(0, 0, -60)
			self:_face(bot, ahead.x - bot.x, ahead.z - bot.z)
			bot.mode = "idle"
			return
		end
		forget(bot)
		bot.target = self:_choose(bot, p)
		bot.targetLevel = p.level
		-- does it remember the short cuts this time?
		bot.layer = bot.random() < profile.shortcuts and "player" or "walker"
		gift = bot.target and gifts[bot.target] or nil
		if not gift then
			bot.restUntil = now + 1 -- nothing is out just now
			bot.mode = "idle"
			return
		end
	end
	if hypot(gift.x - bot.x, gift.z - bot.z) <= GRAB_REACH then
		self:_face(bot, gift.x - bot.x, gift.z - bot.z)
		bot.actAt = bot.actAt or (now + profile.fumble * (0.6 + 0.8 * bot.random()))
		if now >= bot.actAt then
			bot.actAt = nil
			local index = bot.target
			if core:requestGrab(bot.id, p.level, index, self:_pos(bot), now) then
				self.counts.grabs = self.counts.grabs + 1
				-- how this run home will go is settled now, the way a person's mood is
				bot.hesitation = profile.hesitation * (0.6 + 0.8 * bot.random())
				bot.layer = bot.random() < profile.shortcuts and "player" or "walker"
				bot.useHide = bot.random() < profile.hides
				bot.wary = bot.random() < profile.notice
				bot.magicOn = bot.random() < profile.magic
				bot.magicAt = 0
				bot.path = nil
				bot.aimX = nil
				bot.target = nil
			else
				self.counts.missed = self.counts.missed + 1
				forget(bot)
				bot.restUntil = now + profile.reaction * (1 + bot.random())
			end
		end
		return
	end
	local gx, gz = bot.targetX, bot.targetZ
	if bot.targetFor ~= gift then
		gx, gz = Nav.nearestFree(region.nav, "player", gift.lx, gift.lz, 4)
		gx, gz = gx or gift.lx, gz or gift.lz
		bot.targetFor, bot.targetX, bot.targetZ = gift, gx, gz
	end
	if self:_walkLocal(bot, region, gx, gz, speed, dt, now, nil, 4) then
		-- as near as it can get, and still out of reach: another present, then
		forget(bot)
		bot.restUntil = now + 1
	end
end

--[[
	Call once before every RaceCore:step, with the same clock.
	now : seconds;  dt : seconds since the previous call
]]
function Rivals:step(now, dt)
	dt = clamp(dt or 0, 0, 0.25)
	self.searches = 0
	local players = self.core.players
	for _, id in ipairs(self.order) do
		local bot = self.bots[id]
		local p = players[id]
		if bot and p then
			self:_stepBot(bot, p, now, dt)
			-- has it been trying to walk without getting anywhere?
			if not bot.checkAt then
				bot.checkAt, bot.checkX, bot.checkZ, bot.checkTried = now + 5, bot.x, bot.z, 0
			end
			if bot.moving then
				bot.checkTried = bot.checkTried + dt
			end
			if now >= bot.checkAt then
				if bot.checkTried > 4 and bot.x and bot.checkX and hypot(bot.x - bot.checkX, bot.z - bot.checkZ) < 2 then
					self.counts.stuck = self.counts.stuck + 1
					forget(bot) -- think again: another present, another way
					bot.layer = "player"
					bot.searchAt = 0
				end
				bot.checkAt = nil
			end
		end
	end
end

-- For the server script (the figure in the world) and the tests: x, y, z, fx, fz, mode, moving.
function Rivals:view(id)
	return self.bots[id]
end

return Rivals
