--[[
	Reindeer Run - world layout (pure maths, no Roblox APIs).

	Both the rule engine (server/RaceCore) and the world builder use the numbers
	produced here, so "where things are" has exactly one source of truth.

	The world is round. The village (the safe zone) is a circle round the big
	tree at (0, 0). Around it, one wedge-shaped region per reindeer, side by
	side all the way round, each starting at the village edge.

	Conventions
	  * World Y is up; all ground surfaces are at y = 0.
	  * Every region has its own coordinates (x, z): the origin is the middle of
	    the region's mouth on the village edge, +z points back at the tree,
	    -z points out into the region. A region reaches from z = 0 to z = -depth.
	  * Workshops (bases) stand on a ring inside the village and face outwards.
	    A base-local offset (lx, lz) maps to the world exactly like
	    CFrame.new(x, 0, z) * CFrame.Angles(0, yaw, 0) does, with local +z
	    pointing away from the tree.
]]

local Nav = require(script.Parent:WaitForChild("Nav"))
local Regions = require(script.Parent:WaitForChild("Regions"))

local Layout = {}

-- Small deterministic generator so every server builds identical regions.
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

local OBSTACLE_RADIUS = {
	pine = 3.0,
	snowman = 2.4,
	candy = 1.6,
	gumdrop = 2.6,
	rock = 3.0,
	stump = 2.0,
	lantern = 1.4,
	crystal = 2.2,
	giftbox = 2.6,
	haybale = 2.8,
	lollipop = 1.6,
	boulder = 4.0,
	mushroom = 2.2,
	stalagmite = 2.4,
	icerock = 3.0,
	starpost = 1.5,
}

local function hypot(x, z)
	return math.sqrt(x * x + z * z)
end

-- Distance from a point to a rectangle { x, z, hl, ht, dx, dz } (0 inside it).
local function rectDistance(rect, px, pz)
	local rx, rz = px - rect.x, pz - rect.z
	local along = math.abs(rx * rect.dx + rz * rect.dz) - rect.hl
	local across = math.abs(-rx * rect.dz + rz * rect.dx) - rect.ht
	return hypot(math.max(along, 0), math.max(across, 0))
end
Layout.rectDistance = rectDistance

local function buildRegion(config, layout, index, level, count)
	local theme = Regions.THEMES[level.theme] or Regions.THEMES.meadow
	local R0 = config.VILLAGE_RADIUS
	local alpha = math.pi / count
	local tanA = math.tan(alpha)
	local border = config.REGION_BORDER
	local depth = level.depth
	local theta = (index - 1) * 2 * alpha
	local yaw = theta + math.pi
	local exX, exZ = math.cos(yaw), -math.sin(yaw)
	local ezX, ezZ = math.sin(yaw), math.cos(yaw)
	local ox, oz = R0 * math.sin(theta), R0 * math.cos(theta)

	local region = {
		index = index,
		theme = level.theme,
		spec = theme,
		angle = theta,
		yaw = yaw,
		depth = depth,
		ox = ox,
		oz = oz,
		tan = tanA,
		border = border,
	}

	function region.toWorld(lx, ly, lz)
		return { x = ox + lx * exX + lz * ezX, y = ly, z = oz + lx * exZ + lz * ezZ }
	end
	function region.toLocal(x, z)
		local rx, rz = x - ox, z - oz
		return rx * exX + rz * exZ, rx * ezX + rz * ezZ
	end
	-- Half the width of the wedge at a given z, measured to the middle of the border.
	function region.halfWidth(lz)
		return (R0 - lz) * tanA
	end
	-- Is a point (region coordinates) inside the region, give or take `margin`?
	function region.inside(lx, lz, margin)
		margin = margin or 0
		if lz < -depth - margin then
			return false
		end
		if math.abs(lx) > region.halfWidth(lz) + margin then
			return false
		end
		return hypot(lx, R0 - lz) >= R0 - margin
	end
	-- (u, v) -> region coordinates. See shared/Regions.
	local function at(u, v, toBorder)
		local lz = -v * depth
		local half = region.halfWidth(lz)
		if toBorder then
			return u * (half + 1), lz
		end
		return u * (half - border) * 0.9, lz
	end
	region.at = at

	local denX, denZ = at(theme.den[1], theme.den[2])
	region.deerHome = { x = denX, z = denZ }
	-- the ground inside the borders, in square studs (for the tests and the documents)
	region.area = 2 * tanA * (R0 * depth + depth * depth / 2) - 2 * border * depth
	region.mouth = region.toWorld(0, 0, 0)
	-- where somebody who was caught is put down: just inside the village
	function region.camp(slot)
		local offset = ((slot or 1) - (config.MAX_RACERS + 1) / 2) * 4
		return region.toWorld(offset, layout.spawnHeight, 9)
	end

	-- Walls ------------------------------------------------------------------
	region.walls = {} -- rectangles; .solid for everybody, .crawl = reindeer only
	region.gaps = {} -- for the scenery: bridges, gates, hollow logs
	local function addRect(x1, z1, x2, z2, half, kind, flags)
		local dx, dz = x2 - x1, z2 - z1
		local length = hypot(dx, dz)
		if length < 0.5 then
			return nil
		end
		local rect = { x = (x1 + x2) / 2, z = (z1 + z2) / 2, hl = length / 2, ht = half, dx = dx / length, dz = dz / length, kind = kind }
		for key, value in pairs(flags) do
			rect[key] = value
		end
		table.insert(region.walls, rect)
		return rect
	end
	for _, wall in ipairs(theme.walls or {}) do
		local ax, az = at(wall[1], wall[2], true)
		local bx, bz = at(wall[3], wall[4], true)
		local kind = wall[5]
		local half = Regions.WALL_HALF[kind] or 1.5
		local length = hypot(bx - ax, bz - az)
		local dx, dz = (bx - ax) / length, (bz - az) / length
		local gaps = {}
		for _, gap in ipairs(wall[6] or {}) do
			local width = gap[2] == "crawl" and Regions.CRAWL_GAP or Regions.OPEN_GAP
			table.insert(gaps, { from = gap[1] * length - width / 2, to = gap[1] * length + width / 2, crawl = gap[2] == "crawl" })
		end
		table.sort(gaps, function(a, b)
			return a.from < b.from
		end)
		local cursor = 0
		for _, gap in ipairs(gaps) do
			if gap.from > cursor then
				addRect(ax + dx * cursor, az + dz * cursor, ax + dx * gap.from, az + dz * gap.from, half, kind, { solid = true })
			end
			local mid = (gap.from + gap.to) / 2
			local info = { x = ax + dx * mid, z = az + dz * mid, dx = dx, dz = dz, width = gap.to - gap.from, crawl = gap.crawl, kind = kind, half = half }
			table.insert(region.gaps, info)
			if gap.crawl then
				addRect(ax + dx * gap.from, az + dz * gap.from, ax + dx * gap.to, az + dz * gap.to, half, kind, { crawl = true })
			end
			cursor = gap.to
		end
		if cursor < length then
			addRect(ax + dx * cursor, az + dz * cursor, bx, bz, half, kind, { solid = true })
		end
	end
	for _, block in ipairs(theme.blocks or {}) do
		local bx, bz = at(block[1], block[2])
		local turn = math.rad(block[5] or 0)
		local dx, dz = math.cos(turn), math.sin(turn)
		local half = block[3] / 2
		addRect(bx - dx * half, bz - dz * half, bx + dx * half, bz + dz * half, block[4] / 2, block[6] or "house", { solid = true, block = true })
	end

	-- Places ------------------------------------------------------------------
	region.hides = {}
	for _, hide in ipairs(theme.hides or {}) do
		local hx, hz = at(hide[1], hide[2])
		table.insert(region.hides, { x = hx, z = hz })
	end
	region.drifts = {}
	for _, drift in ipairs(theme.drifts or {}) do
		local x, z = at(drift[1], drift[2])
		table.insert(region.drifts, { x = x, z = z, r = drift[3] })
	end
	region.slides = {}
	for _, slide in ipairs(theme.slides or {}) do
		local x, z = at(slide[1], slide[2])
		table.insert(region.slides, { x = x, z = z, r = slide[3] })
	end
	-- sledge runs: strips of smooth ice (rectangles, like the walls, but not solid)
	region.lanes = {}
	for _, lane in ipairs(theme.lanes or {}) do
		local ax, az = at(lane[1], lane[2])
		local bx, bz = at(lane[3], lane[4])
		local length = hypot(bx - ax, bz - az)
		if length > 1 then
			table.insert(region.lanes, { x = (ax + bx) / 2, z = (az + bz) / 2, hl = length / 2, ht = lane[5] or 4, dx = (bx - ax) / length, dz = (bz - az) / length })
		end
	end
	region.gifts = {}
	for _, gift in ipairs(theme.gifts or {}) do
		local x, z = at(gift[1], gift[2])
		local world = region.toWorld(x, 0, z)
		table.insert(region.gifts, { x = x, z = z, wx = world.x, wz = world.z, tier = gift[3] or "green" })
	end

	-- Solid scenery: landmarks first, then loose props wherever there is room.
	region.obstacles = {}
	for _, mark in ipairs(theme.marks or {}) do
		local x, z = at(mark[1], mark[2])
		table.insert(region.obstacles, { x = x, z = z, r = mark[4] or 5, kind = mark[3], mark = true, spin = 0 })
	end
	local scatter = theme.scatter or { count = 0, kinds = {} }
	local rand = lcg(7919 * index + 104729)
	local attempts = 0
	local placed = 0
	while placed < scatter.count and attempts < 6000 do
		attempts = attempts + 1
		local kind = scatter.kinds[1 + math.floor(rand() * #scatter.kinds)]
		local r = OBSTACLE_RADIUS[kind] or 2.5
		local x, z = at(rand() * 2 - 1, 0.07 + rand() * 0.9)
		local ok = math.abs(x) < region.halfWidth(z) - border - r - 3
		if ok and hypot(x - denX, z - denZ) < r + 10 then
			ok = false
		end
		if ok then
			for _, g in ipairs(region.gifts) do
				if hypot(x - g.x, z - g.z) < r + 6.5 then
					ok = false
					break
				end
			end
		end
		if ok then
			for _, h in ipairs(region.hides) do
				if hypot(x - h.x, z - h.z) < r + config.HIDE_RADIUS + 3 then
					ok = false
					break
				end
			end
		end
		if ok then
			for _, gap in ipairs(region.gaps) do
				if hypot(x - gap.x, z - gap.z) < r + gap.width / 2 + 7 then
					ok = false
					break
				end
			end
		end
		if ok then
			for _, rect in ipairs(region.walls) do
				if rectDistance(rect, x, z) < r + 5.5 then
					ok = false
					break
				end
			end
		end
		if ok then
			for _, lane in ipairs(region.lanes) do
				if rectDistance(lane, x, z) < r + 2 then
					ok = false -- nothing stands on a sledge run
					break
				end
			end
		end
		if ok then
			for _, o in ipairs(region.obstacles) do
				-- wide gaps: players and the reindeer must always fit between props
				if hypot(x - o.x, z - o.z) < r + o.r + 8 then
					ok = false
					break
				end
			end
		end
		if ok then
			placed = placed + 1
			table.insert(region.obstacles, { x = x, z = z, r = r, kind = kind, spin = rand() * 6.283 })
		end
	end

	-- The map of squares the reindeer (and test players) find their way on.
	local cell = config.NAV_CELL
	local widest = region.halfWidth(-depth) + 2
	local nav = Nav.new(-widest, -depth - 2, widest, 15, cell) -- reaches a little way into the village
	local deerPad, playerPad = config.DEER_RADIUS, 1.1
	for iz = 0, nav.nz - 1 do
		for ix = 0, nav.nx - 1 do
			local i = iz * nav.nx + ix + 1
			local cx, cz = nav.minX + (ix + 0.5) * cell, nav.minZ + (iz + 0.5) * cell
			local half = region.halfWidth(cz) - border
			local fromTree = hypot(cx, R0 - cz)
			nav.deer[i] = cz < -depth + deerPad + 1 or math.abs(cx) > half - deerPad or fromTree < R0 + config.DEER_SAFE_MARGIN
			-- (the corner of the map that lies in the village is open ground: racers who
			-- opened a present just inside the safe line walk across it to the next way in)
			nav.player[i] = cz < -depth + playerPad + 1 or (math.abs(cx) > half - playerPad and fromTree >= R0 - 1)
			nav.walker[i] = nav.player[i]
		end
	end
	-- A reindeer whose charge crosses crevasses and open water (Beacon) has a map of
	-- its own for that: the reindeer's map without the flat walls.
	local flies = level.charge ~= nil and level.charge.fly == true
	if flies then
		nav.flyer = table.clone(nav.deer)
	end
	local function mark(layer, minX, maxX, minZ, maxZ, test)
		local ix0 = math.max(0, math.floor((minX - nav.minX) / cell))
		local ix1 = math.min(nav.nx - 1, math.floor((maxX - nav.minX) / cell))
		local iz0 = math.max(0, math.floor((minZ - nav.minZ) / cell))
		local iz1 = math.min(nav.nz - 1, math.floor((maxZ - nav.minZ) / cell))
		for iz = iz0, iz1 do
			for ix = ix0, ix1 do
				if test(nav.minX + (ix + 0.5) * cell, nav.minZ + (iz + 0.5) * cell) then
					layer[iz * nav.nx + ix + 1] = true
				end
			end
		end
	end
	local pads = { deer = deerPad, player = playerPad, walker = playerPad }
	if flies then
		pads.flyer = deerPad
	end
	for _, o in ipairs(region.obstacles) do
		for layerName, pad in pairs(pads) do
			local reach = o.r + pad
			mark(nav[layerName], o.x - reach, o.x + reach, o.z - reach, o.z + reach, function(px, pz)
				return hypot(px - o.x, pz - o.z) < reach
			end)
		end
	end
	for _, rect in ipairs(region.walls) do
		local reachX = math.abs(rect.dx) * rect.hl + math.abs(rect.dz) * rect.ht
		local reachZ = math.abs(rect.dz) * rect.hl + math.abs(rect.dx) * rect.ht
		for layerName, pad in pairs(pads) do
			local flownOver = layerName == "flyer" and (rect.kind == "crevasse" or rect.kind == "water")
			if (rect.solid or layerName ~= "player") and not flownOver then
				mark(nav[layerName], rect.x - reachX - pad, rect.x + reachX + pad, rect.z - reachZ - pad, rect.z + reachZ + pad, function(px, pz)
					return rectDistance(rect, px, pz) < pad
				end)
			end
		end
	end
	region.nav = nav

	-- Is there something solid between two points that light cannot pass (a rock
	-- wall, a hedge, a building, a landmark, a big piece of scenery)? Fences, open
	-- water and crevasses do not count: light goes over them. Used for Beacon's
	-- searchlight; exact geometry, not the map of squares.
	local shadowWalls, shadowThings = {}, {}
	for _, rect in ipairs(region.walls) do
		if rect.solid and not Regions.SEE_THROUGH[rect.kind] then
			table.insert(shadowWalls, rect)
		end
	end
	for _, o in ipairs(region.obstacles) do
		if o.mark or o.r >= 2.2 then
			table.insert(shadowThings, o)
		end
	end
	function region.sightBlocked(x1, z1, x2, z2)
		local sx, sz = x2 - x1, z2 - z1
		for _, rect in ipairs(shadowWalls) do
			-- the segment in the wall's own axes, against the box (-hl..hl, -ht..ht)
			local ax = (x1 - rect.x) * rect.dx + (z1 - rect.z) * rect.dz
			local az = -(x1 - rect.x) * rect.dz + (z1 - rect.z) * rect.dx
			local bx = sx * rect.dx + sz * rect.dz
			local bz = -sx * rect.dz + sz * rect.dx
			local t0, t1, hit = 0, 1, true
			for axis = 1, 2 do
				local from, step, half = ax, bx, rect.hl
				if axis == 2 then
					from, step, half = az, bz, rect.ht
				end
				if math.abs(step) < 1e-9 then
					if from < -half or from > half then
						hit = false
						break
					end
				else
					local ta, tb = (-half - from) / step, (half - from) / step
					if ta > tb then
						ta, tb = tb, ta
					end
					t0, t1 = math.max(t0, ta), math.min(t1, tb)
					if t0 > t1 then
						hit = false
						break
					end
				end
			end
			if hit then
				return true
			end
		end
		for _, o in ipairs(shadowThings) do
			if Nav.segmentDistance(x1, z1, x2, z2, o.x, o.z) < o.r * 0.85 then
				return true
			end
		end
		return false
	end

	-- How fast the ground lets a PLAYER run here (deep snow, smooth ice).
	function region.groundFactor(lx, lz)
		for _, drift in ipairs(region.drifts) do
			if hypot(lx - drift.x, lz - drift.z) <= drift.r then
				return config.DRIFT_FACTOR
			end
		end
		for _, slide in ipairs(region.slides) do
			if hypot(lx - slide.x, lz - slide.z) <= slide.r then
				return config.SLIDE_FACTOR
			end
		end
		for _, lane in ipairs(region.lanes) do
			if rectDistance(lane, lx, lz) <= 0 then
				return config.SLIDE_FACTOR
			end
		end
		return 1
	end
	-- Standing on top of a piece of scenery would put you where a reindeer
	-- cannot walk. How much further it may reach to catch somebody there.
	function region.perch(lx, lz)
		for _, o in ipairs(region.obstacles) do
			local d = hypot(lx - o.x, lz - o.z)
			if d < o.r + 0.5 then
				return o.r + config.DEER_RADIUS + 1 - d
			end
		end
		return 0
	end
	-- Index of the hiding place a point is in, or nil.
	function region.hideAt(lx, lz)
		for i, hide in ipairs(region.hides) do
			if hypot(lx - hide.x, lz - hide.z) <= config.HIDE_RADIUS then
				return i
			end
		end
		return nil
	end

	return region
end

function Layout.build(config)
	local layout = {}

	layout.groundY = 0
	layout.spawnHeight = 3.2 -- HumanoidRootPart height above the ground when placed
	local R0 = config.VILLAGE_RADIUS

	-- Village ------------------------------------------------------------
	-- Santa's Race Headquarters: the start line lies across the way to the first
	-- region (which is straight out along +z), with one place per racer just
	-- behind it. Everybody at the line faces the region.
	local lineZ = config.START_LINE_DISTANCE or 80
	-- rc4 look: the places on the line are a little further apart (HQ_PAD_SPACING), so
	-- that six racers and their name tags stand clear of each other
	local spacing = config.HQ_PAD_SPACING or config.START_PAD_SPACING or 6
	layout.start = { z = lineZ, half = spacing * config.MAX_RACERS / 2, pads = {}, lookAt = { x = 0, z = R0 + 40 } }
	for i = 1, config.MAX_RACERS do
		layout.start.pads[i] = { x = (i - (config.MAX_RACERS + 1) / 2) * spacing, y = layout.spawnHeight + 0.2, z = lineZ - 3.5 }
	end
	-- the winners' podium, beside the avenue: first in the middle, second and third
	-- either side of them as seen from the avenue
	local podiumX, podiumZ = 35, lineZ - 16
	layout.village = {
		radius = R0,
		tree = { x = 0, z = 0 },
		podium = { x = podiumX, y = 4.2 + layout.spawnHeight, z = podiumZ },
		podiums = {
			{ x = podiumX, y = 4.2 + layout.spawnHeight, z = podiumZ },
			{ x = podiumX, y = 2.8 + layout.spawnHeight, z = podiumZ - 6.5 },
			{ x = podiumX, y = 1.4 + layout.spawnHeight, z = podiumZ + 6.5 },
		},
		podiumLookAt = { x = 0, z = podiumZ },
	}
	-- The podium's steps and the board behind them are solid. This is the ground
	-- they stand on, with room for a racer to pass: routes go round it (below).
	local podiumBox = { x0 = podiumX - 3 - 2.5, x1 = podiumX + 4.6 + 2.5, z0 = podiumZ - 10.5 - 2.5, z1 = podiumZ + 10.5 + 2.5 }
	layout.village.podiumBox = podiumBox
	local function onPodium(x, z)
		return x > podiumBox.x0 and x < podiumBox.x1 and z > podiumBox.z0 and z < podiumBox.z1
	end
	-- Does the straight line from a to b pass over that ground? (Touching its edge does not count.)
	local function crossesPodium(ax, az, bx, bz)
		local t0, t1 = 0, 1
		for _, slab in ipairs({ { ax, bx - ax, podiumBox.x0 + 0.25, podiumBox.x1 - 0.25 }, { az, bz - az, podiumBox.z0 + 0.25, podiumBox.z1 - 0.25 } }) do
			local origin, delta, low, high = slab[1], slab[2], slab[3], slab[4]
			if math.abs(delta) < 1e-9 then
				if origin <= low or origin >= high then
					return false
				end
			else
				local ta, tb = (low - origin) / delta, (high - origin) / delta
				if ta > tb then
					ta, tb = tb, ta
				end
				t0, t1 = math.max(t0, ta), math.min(t1, tb)
				if t0 >= t1 then
					return false
				end
			end
		end
		return true
	end
	layout.crossesPodium = crossesPodium

	-- Where people stand who are not on the start line: in rows on the avenue
	-- behind it, looking at it (ten places; with more than ten two may share).
	-- rc4 look: the places and the rows are further apart (HQ_LOBBY_SPACING and
	-- HQ_LOBBY_ROW_SPACING; they were 7 and 6), each row standing in the gaps of the
	-- row in front, so that from behind no name tag hangs over another. The first
	-- row is a clear step behind the racers on the line.
	local lobbyStep = config.HQ_LOBBY_SPACING or 7
	local lobbyRows = config.HQ_LOBBY_ROW_SPACING or 6
	function layout.lobbySpot(index)
		local n = 10
		local i = (index - 1) % n
		local x, z
		if i < 5 then
			x, z = (i - 2) * lobbyStep, lineZ - 13
		elseif i < 9 then
			x, z = (i - 6.5) * lobbyStep, lineZ - 13 - lobbyRows
		else
			x, z = 0, lineZ - 13 - lobbyRows * 2
		end
		return { x = x, y = layout.spawnHeight + 0.2, z = z }
	end

	function layout.inVillage(x, z, margin)
		local r = R0 - (margin or 0)
		return x * x + z * z <= r * r
	end

	-- Bases --------------------------------------------------------------
	layout.bases = {}
	local n = config.MAX_RACERS
	for i = 1, n do
		local angle = (i - 0.5) * (2 * math.pi / n)
		local bx = math.sin(angle) * config.BASE_RING_RADIUS
		local bz = math.cos(angle) * config.BASE_RING_RADIUS
		local yaw = math.atan2(bx, bz)
		local cosY, sinY = math.cos(yaw), math.sin(yaw)
		local base = { index = i, x = bx, z = bz, yaw = yaw, angle = angle, size = config.BASE_SIZE }
		local function toWorld(lx, ly, lz)
			return { x = bx + lx * cosY + lz * sinY, y = ly, z = bz - lx * sinY + lz * cosY }
		end
		base.toWorld = toWorld
		base.home = toWorld(-3, layout.spawnHeight, 12) -- where the owner is placed (outer side)
		base.chest = toWorld(5.5, 2, 6) -- toy chest, on the outer side so it is on the way home
		base.color = config.BASE_COLORS[((i - 1) % #config.BASE_COLORS) + 1]
		base.colorName = config.BASE_COLOR_NAMES[((i - 1) % #config.BASE_COLOR_NAMES) + 1]
		layout.bases[i] = base
	end

	-- Regions ---------------------------------------------------------------
	layout.regions = {}
	local count = #config.LEVELS
	local alpha = math.pi / count
	for i, level in ipairs(config.LEVELS) do
		layout.regions[i] = buildRegion(config, layout, i, level, count)
	end
	layout.arenas = layout.regions -- the old name, still used here and there

	-- Which region's wedge is this world point in? (only the direction counts)
	function layout.regionAt(x, z)
		local angle = math.atan2(x, z)
		return math.floor((angle + alpha) / (2 * alpha)) % count + 1
	end

	-- A walking route between two places that keeps to the ring road instead
	-- of cutting through the workshops and the big tree. Returns a list of
	-- { x, z } points ending at the destination.
	function layout.route(fromX, fromZ, toX, toZ)
		local ring = config.RING_ROAD_RADIUS
		local dx, dz = toX - fromX, toZ - fromZ
		local lengthSq = dx * dx + dz * dz
		local closest = math.huge
		if lengthSq > 1e-6 then
			local t = math.clamp(-(fromX * dx + fromZ * dz) / lengthSq, 0, 1)
			closest = hypot(fromX + dx * t, fromZ + dz * t)
		end
		local points = {}
		local a1, a2 = math.atan2(fromX, fromZ), math.atan2(toX, toZ)
		local turn = (a2 - a1 + math.pi) % (2 * math.pi) - math.pi
		-- (a place that is nearly straight out from here, or in from here, is walked to directly)
		if closest < ring - 8 and math.abs(turn) > math.rad(24) then
			local steps = math.max(1, math.ceil(math.abs(turn) / math.rad(18)))
			for s = 0, steps do
				local a = a1 + turn * s / steps
				table.insert(points, { x = math.sin(a) * ring, z = math.cos(a) * ring })
			end
		end
		table.insert(points, { x = toX, z = toZ })

		-- Round the winners' podium, by its outer end (the ring road's side: the
		-- other end is close to a workshop). A racer standing on the podium, or
		-- going to it, walks straight.
		local clear = {}
		local px, pz = fromX, fromZ
		for _, point in ipairs(points) do
			if crossesPodium(px, pz, point.x, point.z) and not onPodium(px, pz) and not onPodium(point.x, point.z) then
				local west = { x = podiumBox.x0, z = podiumBox.z1 }
				local east = { x = podiumBox.x1, z = podiumBox.z1 }
				local best, bestLength = nil, math.huge
				for _, way in ipairs({ { east }, { west }, { west, east }, { east, west } }) do
					local free, length, cx, cz = true, 0, px, pz
					for _, corner in ipairs(way) do
						free = free and not crossesPodium(cx, cz, corner.x, corner.z)
						length = length + hypot(corner.x - cx, corner.z - cz)
						cx, cz = corner.x, corner.z
					end
					free = free and not crossesPodium(cx, cz, point.x, point.z)
					length = length + hypot(point.x - cx, point.z - cz)
					if free and length < bestLength then
						best, bestLength = way, length
					end
				end
				for _, corner in ipairs(best or {}) do
					table.insert(clear, { x = corner.x, z = corner.z })
				end
			end
			table.insert(clear, point)
			px, pz = point.x, point.z
		end
		return clear
	end

	return layout
end

Layout.OBSTACLE_RADIUS = OBSTACLE_RADIUS

return Layout
