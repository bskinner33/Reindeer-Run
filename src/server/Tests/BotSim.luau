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
function BotSim.aim(state, region, lx, lz, tx, tz, clock)
	local nav = region.nav
	local aimX, aimZ = tx, tz
	if Nav.index(nav, lx, lz) == nil then
		-- not on this region's map yet (still in the village): head for its mouth
		aimX, aimZ = 0, 4
	elseif not Nav.clear(nav, "player", lx, lz, tx, tz) then
		local path = state.path
		if not path or state.pathRegion ~= region or clock >= (state.pathAt or 0) or hypot(tx - (state.goalX or tx), tz - (state.goalZ or tz)) > 2 then
			path = Nav.path(nav, "player", lx, lz, tx, tz, 20000)
			state.path, state.pathRegion, state.pathAt, state.pathIndex = path, region, clock + 0.5, 1
			state.goalX, state.goalZ = tx, tz
		end
		if path and #path > 0 then
			local index = math.min(state.pathIndex or 1, #path)
			index = Nav.furthestVisible(nav, "player", lx, lz, path, index, 12)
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
function Bot:_moveLocal(region, tx, tz, speed, lean)
	local sim, id = self.sim, self.id
	local pos = sim.pos[id]
	local nav = region.nav
	local lx, lz = region.toLocal(pos.x, pos.z)
	if hypot(tx - lx, tz - lz) < 0.6 then
		return true
	end
	local aimX, aimZ = BotSim.aim(self, region, lx, lz, tx, tz, sim.now)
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
		self.target = nil
		local chest = sim.layout.bases[p.slot].chest
		if hypot(chest.x - pos.x, chest.z - pos.z) < 6 then
			sim:open(id)
		else
			self:_moveWorld(chest.x, chest.z, speed)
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
		self:_moveLocal(region, homeX, homeZ, speed, lean)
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
	if sim.layout.inVillage(pos.x, pos.z, 0) and Nav.index(region.nav, lx, lz) == nil then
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
	while p.gift and not p.secured and p.lives == lives and sim.now - started < 90 do
		bot:step()
		sim:step()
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
	return escaped, seconds, how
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
			for index, gift in ipairs(sim.core.gifts[level]) do
			for go = -1, 1 do
				-- every place a present can be, not only the ones that happen to be out;
				-- three goes at each, a little quicker and a little slower
				bot.reaction = kind.reaction + go * 0.1
				bot.hesitation = kind.hesitation + go * 0.15
				local was = gift.out
				gift.out = true
				local escaped, seconds, how = attempt(sim, bot, level, index)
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
					local one = row[index] or { tier = gift.tier, v = -gift.lz / sim.layout.regions[level].depth, tries = 0, escapes = 0 }
					row[index] = one
					one.tries = one.tries + 1
					one.escapes = one.escapes + (escaped and 1 or 0)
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
		places[gift.tier] = (places[gift.tier] or 0) + 3 -- three goes at every place
	end
	table.insert(lines, string.format("BALANCE  presents brought home on levels 1-7 (green of %d | red of %d | gold of %d)", places.green or 0, places.red or 0, places.gold or 0))
	for _, bag in ipairs(bags or BotSim.BAGS) do
		for _, kindName in ipairs(kinds or { "beginner" }) do
			local results = BotSim.measure({ powers = next(bag[2]) and bag[2] or nil, kind = kindName })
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

function BotSim.report(firstOnly)
	local lines = {}
	local sim = TestKit.newSim({})
	local config = sim.config
	local function section(title, options)
		local results = BotSim.measure(options)
		table.insert(lines, "DIFFICULTY  " .. title)
		table.insert(lines, "DIFFICULTY  level      player     | green: home/tries secs | red: home/tries secs | gold: home/tries secs | caught by")
		for level, info in ipairs(config.LEVELS) do
			for _, kind in ipairs(KINDS) do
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
