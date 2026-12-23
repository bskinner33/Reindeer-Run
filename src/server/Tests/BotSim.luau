--[[
	Reindeer Run - pretend players for the rule engine (no Roblox APIs).

	A bot walks the way a person would have to: round walls and scenery (it uses
	the same map of squares as the reindeer, on the "player" layer, so it can use
	crawl-through gaps), a moment of hesitation after grabbing, and a reaction
	time before it dodges a telegraphed charge or pounce.

	Used by
	  * Tests/RaceCoreSpec  - whole races with every rule checked on every step
	  * BotSim.report()     - the difficulty report printed by the rule tests:
	    how often a beginner and a practised player get a present home on each
	    level WITHOUT any toy powers (the weakest possible toys), with a typical
	    handful, with the luckiest bag there can be, and with the Mythic toy.
	    Every power is fresh at the start of each chase, which flatters the toys.

	It is a tuning aid. It does not show that the game is fun.
]]

local shared = game:GetService("ReplicatedStorage"):WaitForChild("ReindeerRun")
local Nav = require(shared:WaitForChild("Nav"))
local TestKit = require(script.Parent:WaitForChild("TestKit"))

local BotSim = {}

local function hypot(x, z)
	return math.sqrt(x * x + z * z)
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

local Bot = {}
Bot.__index = Bot

--[[
	options
	  reaction   : seconds before it reacts to a telegraphed move (default 0.4)
	  hesitation : seconds it stands still after grabbing (default 0.4)
	  tier       : "green" / "red" / "gold" present it prefers (default green)
	  powers     : true = uses its toy buttons
	  hides      : true = ducks into a hiding place on the way if one is near
	  wary       : false = runs straight home even past a reindeer that is awake
	               (default: goes round it, as anybody does who can see it coming)
	  seed       : makes its small mistakes repeatable
]]
function BotSim.bot(sim, id, options)
	options = options or {}
	local self = setmetatable({}, Bot)
	self.sim = sim
	self.id = id
	self.reaction = options.reaction or 0.4
	self.hesitation = options.hesitation or 0.4
	self.tier = options.tier or "green"
	self.powers = options.powers == true
	self.hides = options.hides == true
	self.wary = options.wary ~= false
	self.pace = options.pace or 1 -- how much of the speed it is allowed it really runs at
	self.random = lcg(options.seed or (id * 977 + 13))
	self.target = nil
	self.path = nil
	return self
end

function Bot:_moveWorld(tx, tz, speed)
	local sim, id = self.sim, self.id
	local pos = sim.pos[id]
	local dx, dz = tx - pos.x, tz - pos.z
	local d = hypot(dx, dz)
	if d < 0.4 then
		return true
	end
	local stepLength = math.min(d, speed * sim.dt)
	sim.pos[id] = { x = pos.x + dx / d * stepLength, y = pos.y, z = pos.z + dz / d * stepLength }
	return false
end

-- Where to head next to get from one place in a region to another, round
-- whatever is in the way (region coordinates). `state` remembers the path
-- between calls. Also used by the real-session puppets (Tests/Driver).
-- `avoid` (optional) = { x, z, r, cost }: a reindeer to go round (see Nav.path).
function BotSim.aim(state, region, lx, lz, tx, tz, clock, avoid)
	local nav = region.nav
	local aimX, aimZ = tx, tz
	local direct = Nav.index(nav, lx, lz) ~= nil and Nav.clear(nav, "player", lx, lz, tx, tz)
	if direct and avoid then
		-- not straight past a reindeer that is awake (straight away from it is fine)
		local near = Nav.segmentDistance(lx, lz, tx, tz, avoid.x, avoid.z)
		local ends = math.min(hypot(lx - avoid.x, lz - avoid.z), hypot(tx - avoid.x, tz - avoid.z))
		if near < avoid.r and near < ends - 0.5 then
			direct = false
		end
	end
	if Nav.index(nav, lx, lz) == nil then
		-- not on this region's map yet (still in the village): head for its mouth
		aimX, aimZ = 0, 4
	elseif not direct then
		local path = state.path
		if not path or state.pathRegion ~= region or clock >= (state.pathAt or 0) or hypot(tx - (state.goalX or tx), tz - (state.goalZ or tz)) > 2 then
			path = Nav.path(nav, "player", lx, lz, tx, tz, 30000, avoid)
			state.path, state.pathRegion, state.pathAt, state.pathIndex = path, region, clock + (avoid and 0.8 or 0.5), 1
			state.goalX, state.goalZ = tx, tz
		end
		if path and #path > 0 then
			local index = math.min(state.pathIndex or 1, #path)
			index = Nav.furthestVisible(nav, "player", lx, lz, path, index, 12, avoid)
			local point = path[index]
			if index < #path and hypot(point.x - lx, point.z - lz) < 1.0 then
				index = index + 1
				point = path[index]
			end
			state.pathIndex = index
			aimX, aimZ = point.x, point.z
		end
	end
	return aimX, aimZ
end

-- One step towards a place in a region, round whatever is in the way.
-- Returns true when it has arrived.
function Bot:_moveLocal(region, tx, tz, speed, lean, avoid)
	local sim, id = self.sim, self.id
	local pos = sim.pos[id]
	local nav = region.nav
	local lx, lz = region.toLocal(pos.x, pos.z)
	if hypot(tx - lx, tz - lz) < 0.6 then
		return true
	end
	local aimX, aimZ = BotSim.aim(self, region, lx, lz, tx, tz, sim.now, avoid)
	local dx, dz = aimX - lx, aimZ - lz
	local d = hypot(dx, dz)
	if d < 1e-3 then
		return false
	end
	dx, dz = dx / d, dz / d
	if lean then
		-- dodge: go where the dodge says, as long as that is not into a wall
		local nx, nz = lx + lean.x * 2.5, lz + lean.z * 2.5
		if not Nav.blocked(nav, "player", nx, nz) then
			dx, dz = lean.x, lean.z
		elseif not Nav.blocked(nav, "player", lx - lean.x * 2.5, lz - lean.z * 2.5) and lean.either then
			dx, dz = -lean.x, -lean.z
		end
		d = 1e9
	end
	local stepLength = math.min(d, speed * sim.dt)
	local nx, nz = lx + dx * stepLength, lz + dz * stepLength
	if Nav.blocked(nav, "player", nx, nz) and Nav.index(nav, nx, nz) ~= nil then
		-- slide along whatever it bumped into, as a character does
		if not Nav.blocked(nav, "player", nx, lz) then
			nz = lz
		elseif not Nav.blocked(nav, "player", lx, nz) then
			nx = lx
		else
			nx, nz = lx, lz
		end
	end
	local world = region.toWorld(nx, pos.y, nz)
	sim.pos[id] = { x = world.x, y = pos.y, z = world.z }
	return false
end

-- The place in the village nearest to a point in a region (region coordinates).
local function homePoint(region, radius, lx, lz)
	local dx, dz = lx, lz - radius -- from the tree
	local d = hypot(dx, dz)
	if d < 1e-3 then
		return 0, 3
	end
	local r = radius - 3.5
	return dx / d * r, radius + dz / d * r
end

function Bot:_chooseGift(p)
	local sim = self.sim
	local pos = sim.pos[self.id]
	local best, bestScore = nil, math.huge
	for index, gift in ipairs(sim.core.gifts[p.level]) do
		if gift.out and gift.owner == nil then
			local score = hypot(gift.x - pos.x, gift.z - pos.z)
			if gift.tier ~= self.tier then
				score = score + 1000
			end
			if score < bestScore then
				best, bestScore = index, score
			end
		end
	end
	return best
end

BotSim.homePoint = homePoint

-- Is this place inside a telegraphed charge lane or pounce ring? Returns the
-- way to step out of it ({ key, x, z, either }), or nil.
function BotSim.danger(config, level, deer, lx, lz, homeX, homeZ)
	local danger = nil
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
			danger = { key = "charge" .. tostring(deer.modeUntil), x = -deer.dirZ * side, z = deer.dirX * side, either = true }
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
			danger = { key = "leap" .. tostring(deer.leapX) .. tostring(deer.leapZ), x = ax, z = az, either = false }
		end
	end
	return danger
end

-- Should it be dodging right now? Returns a direction to lean, or nil.
function Bot:_dodge(p, region, deer, lx, lz, homeX, homeZ)
	local sim = self.sim
	local danger = BotSim.danger(sim.config, p.level, deer, lx, lz, homeX, homeZ)
	if not danger then
		self.dangerKey = nil
		return nil
	end
	if self.dangerKey ~= danger.key then
		self.dangerKey = danger.key
		self.dangerAt = sim.now
	end
	if sim.now - self.dangerAt < self.reaction then
		return nil, true -- has not reacted yet
	end
	return danger, true
end

function Bot:_usePowers(p, deer, lx, lz, dodging)
	local sim = self.sim
	local core = sim.core
	local d = hypot(lx - deer.x, lz - deer.z)
	local awake = deer.mode ~= "sleep" and deer.mode ~= "waking"
	if dodging and core:powerLevel(p, "Dash") > 0 then
		sim:power(self.id, "Dash")
	end
	if awake and d < 14 and not p.decoy and deer.mode ~= "doze" then
		if core:powerLevel(p, "Lullaby") > 0 and sim:power(self.id, "Lullaby") then
			return
		end
		if core:powerLevel(p, "Decoy") > 0 and sim:power(self.id, "Decoy") then
			return
		end
		if core:powerLevel(p, "Freeze") > 0 and sim.now >= deer.slowUntil and sim:power(self.id, "Freeze") then
			return
		end
		if core:powerLevel(p, "Zoom") > 0 then
			sim:power(self.id, "Zoom")
		end
	end
end

-- Decide and move. Call once before every sim:step().
function Bot:step()
	local sim, id = self.sim, self.id
	local core = sim.core
	local p = core.players[id]
	local pos = sim.pos[id]
	if not p or not p.racing or not pos or p.pending or p.timeoutUntil > 0 or core.phase ~= "Racing" then
		self.target = nil
		self.path = nil
		return
	end
	local config = sim.config
	local speed = core:desiredSpeed(id, sim.now) * self.pace
	local region = sim.layout.regions[p.level]
	local lx, lz = region.toLocal(pos.x, pos.z)

	if p.gift and p.secured then
		-- safe: a moment to find the button, then open it where it stands
		self.target = nil
		if sim.now - (p.securedAt or sim.now) >= self.hesitation then
			sim:open(id)
		end
		return
	end

	if p.gift then
		local deer = core.deer[p.level]
		local homeX, homeZ = homePoint(region, config.VILLAGE_RADIUS, lx, lz)
		-- it can see a warning while it is still dithering
		local lean, threatened = self:_dodge(p, region, deer, lx, lz, homeX, homeZ)
		if sim.now - p.carryAt < self.hesitation then
			return -- "I've got it! ...which way?"
		end
		if self.powers then
			self:_usePowers(p, deer, lx, lz, lean ~= nil)
		end
		if p.hidden then
			-- stay put while the reindeer is fooled and still near; then make a run for it
			local d = hypot(lx - deer.x, lz - deer.z)
			local timeLeft = p.hideUntil - sim.now
			if timeLeft > 0.5 and deer.mode ~= "sleep" and (deer.mode ~= "return" or d < 30) then
				return
			end
		elseif self.hides and not threatened and not self.usedHide then
			local d = hypot(lx - deer.x, lz - deer.z)
			if deer.mode ~= "sleep" and d > config.HIDE_MIN_DISTANCE + 6 and d < 40 then
				for _, hide in ipairs(region.hides) do
					local toHide = hypot(hide.x - lx, hide.z - lz)
					local onTheWay = hypot(hide.x - homeX, hide.z - homeZ) < hypot(lx - homeX, lz - homeZ)
					if toHide < 16 and onTheWay then
						if toHide < 1 then
							self.usedHide = true
						else
							self:_moveLocal(region, hide.x, hide.z, speed)
						end
						return
					end
				end
			end
		end
		local avoid = nil
		if self.wary and deer.mode ~= "sleep" and deer.mode ~= "doze" and deer.mode ~= "recover" then
			avoid = { x = deer.x, z = deer.z, r = 27, cost = 4 }
		end
		self:_moveLocal(region, homeX, homeZ, speed, lean, avoid)
		return
	end

	-- nothing in hand: go and fetch a present
	self.usedHide = false
	self.dangerKey = nil
	if not self.target or not core.gifts[p.level][self.target] or not core.gifts[p.level][self.target].out or core.gifts[p.level][self.target].owner ~= nil or self.targetLevel ~= p.level then
		self.target = self:_chooseGift(p)
		self.targetLevel = p.level
		self.path = nil
	end
	if not self.target then
		return
	end
	local gift = core.gifts[p.level][self.target]
	if hypot(gift.x - pos.x, gift.z - pos.z) <= 5 then
		sim:grab(id, self.target)
		self.path = nil
		return
	end
	-- (just inside the safe line beside another territory's way in, a racer stands on a
	-- square of this territory's map that is not this territory's ground: still the village)
	if sim.layout.inVillage(pos.x, pos.z, 0) and (Nav.index(region.nav, lx, lz) == nil or Nav.blocked(region.nav, "player", lx, lz)) then
		-- walk round the village on the ring road to the region's mouth
		local route = sim.layout.route(pos.x, pos.z, region.mouth.x, region.mouth.z)
		local point = route[1]
		if #route > 1 and hypot(point.x - pos.x, point.z - pos.z) < 3 then
			point = route[2]
		end
		self:_moveWorld(point.x, point.z, speed)
		return
	end
	local gx, gz = Nav.nearestFree(region.nav, "player", gift.lx, gift.lz, 4)
	self:_moveLocal(region, gx or gift.lx, gz or gift.lz, speed)
end

-- Difficulty report -----------------------------------------------------------------

local KINDS = {
	{ name = "beginner", reaction = 0.6, hesitation = 0.7 },
	{ name = "practised", reaction = 0.3, hesitation = 0.3 },
}

-- One attempt: stand beside a present, take it, try to get it home.
local function attempt(sim, bot, level, index)
	local core = sim.core
	local p = sim:player(1)
	local region = sim.layout.regions[level]
	core:_releaseGift(p)
	core:_resetDeer(level)
	p.level = level
	p.lives = sim.config.LIVES
	p.timeoutUntil = 0
	p.pending = nil
	p.shield = core:_shieldMax(p)
	p.cooldowns = {}
	local gift = core.gifts[level][index]
	local gx, gz = Nav.nearestFree(region.nav, "player", gift.lx, gift.lz + 2.5, 4)
	local world = region.toWorld(gx or gift.lx, 0, gz or gift.lz)
	sim:put(1, world)
	sim:step()
	local ok = sim:grab(1, index)
	if not ok then
		return nil
	end
	local lives = p.lives
	local started = sim.now
	-- how near the reindeer came, and how far the racer had to run
	local deer = core.deer[level]
	local closest, ran = math.huge, 0
	local lastX, lastZ = p.x, p.z
	-- what the pursuit was like: seconds the reindeer was after the runner, seconds it
	-- was within 25 studs, charges and leaps it began, and the longest stretch of plain
	-- running (the reindeer not after the runner, or more than 40 studs away)
	-- ... and what there was to choose from on the way: hiding places passed within 14
	-- studs, crawl-throughs used (ground a player fits through and the reindeer does
	-- not), seconds on a sledge run (faster) and in deep snow (slower)
	local pursuit = { after = 0, near = 0, moves = 0, quiet = 0, hides = 0, crawls = 0, ice = 0, snow = 0 }
	local quiet, lastNow, lastMode = 0, sim.now, deer.mode
	local passed, crawling = {}, false
	while p.gift and not p.secured and p.lives == lives and sim.now - started < 90 do
		bot:step()
		sim:step()
		if p.x and deer.mode ~= "sleep" then
			local lx, lz = region.toLocal(p.x, p.z)
			closest = math.min(closest, hypot(deer.x - lx, deer.z - lz))
		end
		if p.x then
			local dt = sim.now - lastNow
			local lx, lz = region.toLocal(p.x, p.z)
			local d = hypot(deer.x - lx, deer.z - lz)
			local mode = deer.mode
			local after = mode ~= "sleep" and mode ~= "waking" and mode ~= "search" and mode ~= "return" and mode ~= "doze"
			if after then
				pursuit.after = pursuit.after + dt
			end
			if mode ~= "sleep" and d <= 25 then
				pursuit.near = pursuit.near + dt
			end
			if mode ~= lastMode and (mode == "windup" or mode == "leapwind") then
				pursuit.moves = pursuit.moves + 1
			end
			if after and d <= 40 then
				quiet = 0
			else
				quiet = quiet + dt
				pursuit.quiet = math.max(pursuit.quiet, quiet)
			end
			lastMode = mode
			for h, hide in ipairs(region.hides) do
				if not passed[h] and hypot(hide.x - lx, hide.z - lz) <= 14 then
					passed[h] = true
					pursuit.hides = pursuit.hides + 1
				end
			end
			local inCrawl = Nav.index(region.nav, lx, lz) ~= nil and Nav.blocked(region.nav, "deer", lx, lz) and not Nav.blocked(region.nav, "player", lx, lz)
			if inCrawl and not crawling then
				pursuit.crawls = pursuit.crawls + 1
			end
			crawling = inCrawl
			local ground = region.groundFactor(lx, lz)
			if ground > 1 then
				pursuit.ice = pursuit.ice + dt
			elseif ground < 1 then
				pursuit.snow = pursuit.snow + dt
			end
		end
		lastNow = sim.now
		if p.x and lastX then
			ran = ran + hypot(p.x - lastX, p.z - lastZ)
		end
		lastX, lastZ = p.x, p.z
	end
	local seconds = sim.now - started
	local escaped = p.secured == true
	local how = (not escaped and p.lastCatchInfo and p.lives < lives) and p.lastCatchInfo.mode or nil
	if not escaped and p.lives == lives then
		how = "stuck"
	end
	if p.gift then
		core:_releaseGift(p)
	end
	sim:advance(0.5)
	return escaped, seconds, how, closest, ran, pursuit
end

function BotSim.measure(options)
	options = options or {}
	local results = {}
	for _, kind in ipairs(KINDS) do
		if options.kind and options.kind ~= kind.name then
			continue
		end
		local sim = TestKit.newSim({
			seed = options.seed or 7,
			override = function(config)
				config.RACE_TIME_LIMIT_SECONDS = 0 -- the measuring takes longer than a race
				config.RACE_IDLE_RESTART_SECONDS = 0
				if options.override then
					options.override(config)
				end
			end,
		})
		sim:join(1, "Bot")
		sim:startRace()
		local p = sim:player(1)
		if options.powers then
			for name, points in pairs(options.powers) do
				p.powers[name] = points
			end
			sim.core:_applyStats(p)
		end
		local bot = BotSim.bot(sim, 1, { reaction = kind.reaction, hesitation = kind.hesitation, powers = options.powers ~= nil, hides = options.hides })
		for level in ipairs(sim.config.LEVELS) do
			if options.levels and not table.find(options.levels, level) then
				continue
			end
			for index, gift in ipairs(sim.core.gifts[level]) do
			if options.places and not options.places[level .. ":" .. index] then
				continue
			end
			for go = -1, 1 do
				if options.goes and not table.find(options.goes, go) then
					continue
				end
				-- every place a present can be, not only the ones that happen to be out;
				-- three goes at each, a little quicker and a little slower
				bot.reaction = kind.reaction + go * 0.1
				bot.hesitation = kind.hesitation + go * 0.15
				local was = gift.out
				gift.out = true
				local escaped, seconds, how, closest, ran, pursuit = attempt(sim, bot, level, index)
				gift.out = was
				gift.owner = nil
				if escaped == false and options.detail then
					local info = sim:player(1).lastCatchInfo or {}
					table.insert(options.detail, string.format("%s L%d #%d %s go%d: %s after %.1fs, %d from home", kind.name, level, index, gift.tier, go, tostring(how), seconds, info.home or -1))
				end
				if escaped ~= nil and options.each then
					-- present by present, for tuning where they are put
					local rowKey = kind.name .. ":" .. level
					local row = options.each[rowKey] or {}
					options.each[rowKey] = row
					local one = row[index] or { index = index, tier = gift.tier, v = -gift.lz / sim.layout.regions[level].depth, tries = 0, escapes = 0, seconds = 0, closest = math.huge, ran = 0 }
					row[index] = one
					one.tries = one.tries + 1
					one.escapes = one.escapes + (escaped and 1 or 0)
					one.closest = math.min(one.closest, closest) -- the nearest the reindeer came in any go
					if escaped then
						one.seconds = one.seconds + seconds -- (of the goes that got home)
						one.ran = one.ran + ran
						one.after = (one.after or 0) + pursuit.after
						one.near = (one.near or 0) + pursuit.near
						one.moves = (one.moves or 0) + pursuit.moves
						one.quiet = (one.quiet or 0) + pursuit.quiet
						one.quietMost = math.max(one.quietMost or 0, pursuit.quiet)
						one.hides = (one.hides or 0) + pursuit.hides
						one.crawls = (one.crawls or 0) + pursuit.crawls
						one.ice = (one.ice or 0) + pursuit.ice
						one.snow = (one.snow or 0) + pursuit.snow
						if seconds >= 30 then
							one.long = (one.long or 0) + 1
							one.longQuiet = (one.longQuiet or 0) + pursuit.quiet
							one.longMoves = (one.longMoves or 0) + pursuit.moves
							one.longAfter = (one.longAfter or 0) + pursuit.after / seconds
							one.longHides = (one.longHides or 0) + pursuit.hides
							one.longCrawls = (one.longCrawls or 0) + pursuit.crawls
							one.longIce = (one.longIce or 0) + pursuit.ice
						end
					end
				end
				if escaped ~= nil then
					local key = kind.name .. ":" .. level .. ":" .. gift.tier
					local cell = results[key] or { tries = 0, escapes = 0, seconds = 0, how = {} }
					results[key] = cell
					cell.tries = cell.tries + 1
					cell.seconds = cell.seconds + seconds
					if escaped then
						cell.escapes = cell.escapes + 1
					elseif how then
						cell.how[how] = (cell.how[how] or 0) + 1
					end
				end
			end
			end
		end
	end
	return results
end

-- Toy bags worth comparing when the powers are tuned: one lucky find by itself,
-- then fuller bags. Printed by `python tools/studio_test.py balance`.
BotSim.BAGS = {
	{ "no toys", {} },
	{ "Lucky Shield only (Epic)", { Shield = 1 } },
	{ "Decoy 2 only (Epic)", { Decoy = 2 } },
	{ "Snow Flurry 3 only (Legendary)", { Freeze = 3 } },
	{ "Zoom 3 only (Epic)", { Zoom = 3 } },
	{ "Dash 3 only (Epic)", { Dash = 3 } },
	{ "Lullaby only (Mythic)", { Lullaby = 1 } },
	{ "six Common toys (Zoom 2, Dash 2, Swift 1, Head Start 1)", { Zoom = 2, Dash = 2, Swift = 1, HeadStart = 1 } },
	{ "typical (Zoom 1, Dash 1, Decoy 1, Swift 2)", { Zoom = 1, Dash = 1, Decoy = 1, Swift = 2 } },
	{ "three Epics (Zoom 3, Decoy 2, Shield) + Swift 1, Dash 1", { Zoom = 3, Decoy = 2, Shield = 1, Swift = 1, Dash = 1 } },
	{ "luckiest (Zoom 3, Dash 3, Decoy 3, Flurry 3, Shield, Swift 4, Bell)", { Zoom = 3, Dash = 3, Decoy = 3, Freeze = 3, Shield = 1, Swift = 4, Spark = 1 } },
}

-- One line per bag and kind of player: presents brought home on each level.
function BotSim.compare(bags, kinds)
	local lines = {}
	local sim = TestKit.newSim({})
	local config = sim.config
	local places = {}
	for _, gift in ipairs(sim.layout.regions[1].gifts) do
		places[gift.tier] = (places[gift.tier] or 0) + 1 -- one go at every place (three made this table take an hour in the bigger territories)
	end
	table.insert(lines, string.format("BALANCE  presents brought home on levels 1-7 (green of %d | red of %d | gold of %d)", places.green or 0, places.red or 0, places.gold or 0))
	for _, bag in ipairs(bags or BotSim.BAGS) do
		for _, kindName in ipairs(kinds or { "beginner" }) do
			local results = BotSim.measure({ powers = next(bag[2]) and bag[2] or nil, kind = kindName, goes = { 0 } })
			local parts = {}
			for _, tier in ipairs(config.GIFT_TIERS) do
				local cells = {}
				for level in ipairs(config.LEVELS) do
					local cell = results[kindName .. ":" .. level .. ":" .. tier]
					table.insert(cells, cell and string.format("%2d", cell.escapes) or " -")
				end
				table.insert(parts, table.concat(cells, " "))
			end
			table.insert(lines, string.format("BALANCE  %-9s %s | %s | %s   %s", kindName, parts[1], parts[2], parts[3], bag[1]))
		end
	end
	return lines
end

--[[
	Every place a present can be, measured: a pretend player with no toys stands
	beside it, takes it and runs for the safe line (three goes each for a beginner
	and for a practised player). For each place:
	    home     how many of the six goes got the present home
	    seconds  how long the run home took (time exposed to the reindeer)
	    studs    how far that run was
	    closest  the nearest the reindeer came in any go
	A place is "trivial" when the reindeer never came within Config.GIFT_CHASE_STUDS
	in any go (no chase at all). A place nobody got home from in six goes gets a
	second look, twelve more goes with other luck (six goes are few: a place that
	comes home one time in five shows nothing in six goes a quarter of the time).
	It is "hard" when some of those got home, and "impossible" when none of the
	eighteen did. Returns the lines of the report and the lists.
]]
function BotSim.placement(levels)
	local each = {}
	local results = BotSim.measure({ each = each, levels = levels })
	local sim = TestKit.newSim({})
	local config = sim.config
	local lines, trivial, impossible, avoid, hard = {}, {}, {}, {}, {}
	local long = { runs = 0, quiet = 0, moves = 0, after = 0, hides = 0, crawls = 0, ice = 0 } -- the runs home of thirty seconds and more
	local noToys, noToyList, hopeless = {}, {}, {} -- places out of reach with no toys: are they within reach with some?
	table.insert(lines, "PLACEMENT  every place for a present: goes that got home (of 6), seconds on the run, studs run, nearest the reindeer came")
	-- the second look at the places nobody got home from
	local again, extra = {}, {}
	for level in ipairs(config.LEVELS) do
		local a, b = each["beginner:" .. level] or {}, each["practised:" .. level] or {}
		for index in ipairs(sim.layout.regions[level].gifts) do
			if a[index] and b[index] and a[index].escapes + b[index].escapes == 0 then
				again[level .. ":" .. index] = true
			end
		end
	end
	if next(again) then
		for _, seed in ipairs({ 11, 23 }) do
			local more = {}
			BotSim.measure({ each = more, levels = levels, places = again, seed = seed })
			for rowKey, row in pairs(more) do
				local level = string.match(rowKey, ":(%d+)$")
				for index, one in pairs(row) do
					local key = level .. ":" .. index
					local e = extra[key] or { tries = 0, escapes = 0 }
					extra[key] = e
					e.tries = e.tries + one.tries
					e.escapes = e.escapes + one.escapes
				end
			end
		end
	end
	for level, info in ipairs(config.LEVELS) do
		local tiers = {}
		local a, b = each["beginner:" .. level] or {}, each["practised:" .. level] or {}
		for index, gift in ipairs(sim.layout.regions[level].gifts) do
			local one, two = a[index], b[index]
			if one and two then
				local home = one.escapes + two.escapes
				local seconds = home > 0 and (one.seconds + two.seconds) / home or 0
				local ran = home > 0 and (one.ran + two.ran) / home or 0
				local closest = math.min(one.closest, two.closest)
				local t = tiers[gift.tier] or { places = 0, home = 0, tries = 0, seconds = 0, timed = 0, ran = 0, closest = math.huge, least = math.huge, most = 0, far = 0, all = 0, after = 0, near = 0, moves = 0, quiet = 0, quietMost = 0, hides = 0, crawls = 0, ice = 0, snow = 0 }
				tiers[gift.tier] = t
				for _, row in ipairs({ one, two }) do
					t.all = t.all + row.seconds
					t.after = t.after + (row.after or 0)
					t.near = t.near + (row.near or 0)
					t.moves = t.moves + (row.moves or 0)
					t.quiet = t.quiet + (row.quiet or 0)
					t.quietMost = math.max(t.quietMost, row.quietMost or 0)
					t.hides = t.hides + (row.hides or 0)
					t.crawls = t.crawls + (row.crawls or 0)
					t.ice = t.ice + (row.ice or 0)
					t.snow = t.snow + (row.snow or 0)
					long.hides = long.hides + (row.longHides or 0)
					long.crawls = long.crawls + (row.longCrawls or 0)
					long.ice = long.ice + (row.longIce or 0)
					long.runs = long.runs + (row.long or 0)
					long.quiet = long.quiet + (row.longQuiet or 0)
					long.moves = long.moves + (row.longMoves or 0)
					long.after = long.after + (row.longAfter or 0)
				end
				t.places = t.places + 1
				t.home = t.home + home
				t.tries = t.tries + one.tries + two.tries
				if home > 0 then
					t.seconds = t.seconds + seconds
					t.ran = t.ran + ran
					t.timed = t.timed + 1
					t.least = math.min(t.least, seconds)
					t.most = math.max(t.most, seconds)
				end
				t.closest = math.min(t.closest, closest)
				t.far = math.max(t.far, closest)
				local plan = sim.layout.regions[level].spec.gifts[index]
				if closest > config.GIFT_CHASE_STUDS then
					table.insert(trivial, string.format("%s %s present %d (the reindeer never came nearer than %d studs)", info.name, gift.tier, index, closest))
					table.insert(avoid, string.format("PLACEMENT-AVOID %s %.3f %.3f trivial", info.theme, plan[1], plan[2]))
				end
				if home == 0 then
					local e = extra[level .. ":" .. index] or { tries = 0, escapes = 0 }
					if e.escapes > 0 then
						table.insert(hard, string.format("%s %s present %d (home in %d of %d goes)", info.name, gift.tier, index, e.escapes, one.tries + two.tries + e.tries))
						noToys[level .. ":" .. index] = true
						table.insert(noToyList, { key = level .. ":" .. index, hard = true, name = string.format("%s %s present %d (no toys: %d of %d)", info.name, gift.tier, index, e.escapes, one.tries + two.tries + e.tries) })
					else
						table.insert(impossible, string.format("%s %s present %d (home in none of %d goes)", info.name, gift.tier, index, one.tries + two.tries + e.tries))
						noToys[level .. ":" .. index] = true
						table.insert(noToyList, { key = level .. ":" .. index, name = string.format("%s %s present %d (no toys: none of %d)", info.name, gift.tier, index, one.tries + two.tries + e.tries) })
						table.insert(avoid, string.format("PLACEMENT-AVOID %s %.3f %.3f impossible", info.theme, plan[1], plan[2]))
					end
				end
			end
		end
		for _, tier in ipairs(config.GIFT_TIERS) do
			local t = tiers[tier]
			-- what the catches were, for both kinds of pretend player together
			local hows = {}
			for _, kind in ipairs(KINDS) do
				local cell = results[kind.name .. ":" .. level .. ":" .. tier]
				for how, count in pairs(cell and cell.how or {}) do
					hows[how] = (hows[how] or 0) + count
				end
			end
			local names = {}
			for how, count in pairs(hows) do
				table.insert(names, how .. " " .. count)
			end
			table.sort(names)
			if t then
				table.insert(lines, string.format("PLACEMENT  %d %-8s %-5s caught by: %s", level, info.name, tier, table.concat(names, ", ")))
				table.insert(lines, string.format("PLACEMENT  %d %-8s %-5s %2d places | home %3d/%3d | on the run %4.1fs (%4.1f to %4.1f) | %3.0f studs | reindeer within %2.0f to %2.0f studs", level, info.name, tier, t.places, t.home, t.tries, t.timed > 0 and t.seconds / t.timed or 0, t.least == math.huge and 0 or t.least, t.most, t.timed > 0 and t.ran / t.timed or 0, t.closest, t.far))
				if t.home > 0 then
					table.insert(lines, string.format("PLACEMENT  %d %-8s %-5s the pursuit, on the goes that got home: reindeer after the runner %2.0f%% of the run, within 25 studs for %4.1fs, %3.1f charges or leaps begun; longest stretch of plain running %4.1fs on average, %4.1fs at most", level, info.name, tier, t.all > 0 and t.after / t.all * 100 or 0, t.near / t.home, t.moves / t.home, t.quiet / t.home, t.quietMost))
					table.insert(lines, string.format("PLACEMENT  %d %-8s %-5s the way home, on the same goes: %3.1f hiding places passed within 14 studs, %3.1f crawl-throughs used, %4.1fs on a sledge run, %4.1fs in deep snow", level, info.name, tier, t.hides / t.home, t.crawls / t.home, t.ice / t.home, t.snow / t.home))
				end
			end
		end
	end
	if long.runs > 0 then
		table.insert(lines, string.format("PLACEMENT  the %d runs home of thirty seconds and more: reindeer after the runner %2.0f%% of the run, %3.1f charges or leaps begun, longest stretch of plain running %4.1fs on average; %3.1f hiding places passed, %3.1f crawl-throughs used, %4.1fs on a sledge run", long.runs, long.after / long.runs * 100, long.moves / long.runs, long.quiet / long.runs, long.hides / long.runs, long.crawls / long.runs, long.ice / long.runs))
	end
	table.insert(lines, string.format("PLACEMENT  trivial places (no chase): %d; impossible places: %d; hard places (home in none of the first six goes, in some of twelve more): %d", #trivial, #impossible, #hard))
	for _, text in ipairs(trivial) do
		table.insert(lines, "PLACEMENT  trivial: " .. text)
	end
	for _, text in ipairs(hard) do
		table.insert(lines, "PLACEMENT  hard: " .. text)
	end
	for _, text in ipairs(impossible) do
		table.insert(lines, "PLACEMENT  impossible: " .. text)
	end
	-- No present may be out of reach altogether: the places nobody brought home with
	-- no toys are tried again by pretend players who have toys and use them.
	if #noToyList > 0 then
		local bags = {
			{ "a typical bag (Zoom 1, Dash 1, Decoy 1, Swift 2)", { Zoom = 1, Dash = 1, Decoy = 1, Swift = 2 } },
			{ "three Epic toys (Zoom 3, Decoy 2, Lucky Shield) with Swift 1 and Dash 1", { Zoom = 3, Decoy = 2, Shield = 1, Swift = 1, Dash = 1 } },
			{ "the Mythic toy alone (Lullaby)", { Lullaby = 1 } },
		}
		local got = {}
		for b, bag in ipairs(bags) do
			local more = {}
			BotSim.measure({ each = more, levels = levels, places = noToys, powers = bag[2] })
			for rowKey, row in pairs(more) do
				local level = string.match(rowKey, ":(%d+)$")
				for index, one in pairs(row) do
					local key = level .. ":" .. index
					got[key] = got[key] or {}
					local cell = got[key][b] or { tries = 0, escapes = 0 }
					got[key][b] = cell
					cell.tries = cell.tries + one.tries
					cell.escapes = cell.escapes + one.escapes
				end
			end
		end
		for _, place in ipairs(noToyList) do
			local parts, total = {}, 0
			for b, bag in ipairs(bags) do
				local cell = got[place.key] and got[place.key][b] or { tries = 0, escapes = 0 }
				total = total + cell.escapes
				table.insert(parts, string.format("%s: home in %d of %d goes", bag[1], cell.escapes, cell.tries))
			end
			table.insert(lines, string.format("PLACEMENT  with toys, %s: %s", place.name, table.concat(parts, "; ")))
			if total == 0 and not place.hard then
				table.insert(hopeless, place.name)
			end
		end
	end
	-- (for tools/place_presents.py --avoid: the same places in the plan's own numbers)
	for _, text in ipairs(avoid) do
		table.insert(lines, text)
	end
	return lines, trivial, impossible, hard, hopeless
end

function BotSim.report(firstOnly, levels)
	local lines = {}
	local sim = TestKit.newSim({})
	local config = sim.config
	local function section(title, options)
		-- one go at every place for each kind of pretend player (the placement report,
		-- `map`, is the one that takes six and more at every place with no toys)
		options.goes = { 0 }
		options.levels = levels -- (nil: every level)
		local results = BotSim.measure(options)
		table.insert(lines, "DIFFICULTY  " .. title)
		table.insert(lines, "DIFFICULTY  level      player     | green: home/tries secs | red: home/tries secs | gold: home/tries secs | caught by")
		for level, info in ipairs(config.LEVELS) do
			for _, kind in ipairs(levels and not table.find(levels, level) and {} or KINDS) do
				local cells = {}
				local hows = {}
				for _, tier in ipairs(config.GIFT_TIERS) do
					local cell = results[kind.name .. ":" .. level .. ":" .. tier]
					if cell then
						table.insert(cells, string.format("%d/%d %4.1fs", cell.escapes, cell.tries, cell.seconds / math.max(1, cell.tries)))
						for how, count in pairs(cell.how) do
							hows[how] = (hows[how] or 0) + count
						end
					else
						table.insert(cells, "-")
					end
				end
				local names = {}
				for how, count in pairs(hows) do
					table.insert(names, how .. " " .. count)
				end
				table.sort(names)
				table.insert(lines, string.format("DIFFICULTY  %d %-8s %-10s | %-12s | %-12s | %-12s | %s", level, info.name, kind.name, cells[1], cells[2], cells[3], table.concat(names, ", ")))
			end
		end
	end
	local detail = BotSim.DETAIL and {} or nil -- set BotSim.DETAIL = true to list every catch
	local each = {}
	section("no toy powers at all (the weakest possible toys)", { detail = detail, each = each })
	-- the same, present by present for the beginner, nearest the village first:
	-- kind (g/r/G), how far out (0 = village edge, 1 = far end), times home out of 3
	for level, info in ipairs(config.LEVELS) do
		local row = {}
		for _, one in pairs(each["beginner:" .. level] or {}) do
			table.insert(row, one)
		end
		table.sort(row, function(a, b)
			return a.v < b.v
		end)
		local cells = {}
		for _, one in ipairs(row) do
			table.insert(cells, string.format("%s%.2f:%d", one.tier == "gold" and "G" or string.sub(one.tier, 1, 1), one.v, one.escapes))
		end
		table.insert(lines, string.format("DIFFICULTY-DEPTH  %d %-8s %s", level, info.name, table.concat(cells, " ")))
	end
	for _, line in ipairs(detail or {}) do
		table.insert(lines, "DIFFICULTY-DETAIL  " .. line)
	end
	if firstOnly then
		return lines
	end
	section("no toy powers, using hiding places", { hides = true })
	section("with a typical handful of toys (Zoom 1, Dash 1, Decoy 1, Swift 2)", { powers = { Zoom = 1, Dash = 1, Decoy = 1, Swift = 2 } })
	section("with a very lucky bag (Zoom 3, Dash 3, Decoy 3, Freeze 3, Lucky Shield, Swift 4, the Bell's extra spark)", { powers = { Zoom = 3, Dash = 3, Decoy = 3, Freeze = 3, Shield = 1, Swift = 4, Spark = 1 } })
	section("with the Mythic toy and nothing else (Lullaby)", { powers = { Lullaby = 1 } })
	return lines
end

return BotSim
