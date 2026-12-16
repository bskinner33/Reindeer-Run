--[[
	Reindeer Run - world layout (pure maths, no Roblox APIs).

	Both the rule engine (server/RaceCore) and the world builder use the numbers
	produced here, so "where things are" has exactly one source of truth.

	Conventions
	  * World Y is up; all ground surfaces are at y = 0.
	  * Paddocks (arenas) are axis aligned. Paddock-local coordinates are
	    (lx, lz) relative to the paddock centre: -z is the far (north) end
	    where the reindeer sleeps, +z is the entrance; the safe line is at
	    lz = safeZ.
	  * Bases sit on a ring around the village tree, rotated to face it.
	    A base-local offset (lx, lz) maps to the world exactly like
	    CFrame.new(x, 0, z) * CFrame.Angles(0, yaw, 0) does, with local +z
	    pointing away from the tree.
]]

local Layout = {}

-- Small deterministic generator so every server builds identical paddocks.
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
}

local function buildObstacles(levelIndex, level, config, deerHome, gifts)
	local rand = lcg(7919 * levelIndex + 104729)
	local halfW = config.ARENA_HALF_WIDTH
	local halfD = config.ARENA_HALF_DEPTH
	local obstacles = {}
	local attempts = 0
	while #obstacles < level.obstacles and attempts < 600 do
		attempts = attempts + 1
		local kind = level.kinds[1 + math.floor(rand() * #level.kinds)]
		local r = OBSTACLE_RADIUS[kind] or 2.5
		local x = (rand() * 2 - 1) * (halfW - 10)
		-- keep the safe strip and the paddock entrance completely clear
		local z = -halfD + 8 + rand() * (config.ARENA_SAFE_Z - 10 - (-halfD + 8))
		local ok = true
		local dx, dz = x - deerHome.x, z - deerHome.z
		if math.sqrt(dx * dx + dz * dz) < r + 9 then
			ok = false
		end
		if ok then
			for _, g in ipairs(gifts) do
				local gx, gz = x - g.x, z - g.z
				if math.sqrt(gx * gx + gz * gz) < r + 7 then
					ok = false
					break
				end
			end
		end
		if ok then
			for _, o in ipairs(obstacles) do
				local ox, oz = x - o.x, z - o.z
				-- wide gaps: players and the reindeer must always fit between props
				if math.sqrt(ox * ox + oz * oz) < r + o.r + 9 then
					ok = false
					break
				end
			end
		end
		if ok then
			table.insert(obstacles, { x = x, z = z, r = r, kind = kind, spin = rand() * 6.283 })
		end
	end
	return obstacles
end

function Layout.build(config)
	local layout = {}

	layout.groundY = 0
	layout.spawnHeight = 3.2 -- HumanoidRootPart height above the ground when placed

	-- Village ------------------------------------------------------------
	layout.village = {
		radius = config.VILLAGE_RADIUS,
		tree = { x = 0, z = 0 },
		podium = { x = 0, y = 4.2 + layout.spawnHeight, z = 18 },
	}

	-- Lobby standing spots: a ring around the tree so players never stack.
	function layout.lobbySpot(index)
		local n = 8
		local a = (((index - 1) % n) + 0.5) / n * math.pi * 2
		return { x = math.sin(a) * 29, y = layout.spawnHeight + 0.2, z = math.cos(a) * 29 }
	end

	-- Bases --------------------------------------------------------------
	layout.bases = {}
	local n = config.MAX_RACERS
	for i = 1, n do
		local angle = math.pi / 4 + (i - 1) * (2 * math.pi / n)
		local bx = math.sin(angle) * config.BASE_RING_RADIUS
		local bz = math.cos(angle) * config.BASE_RING_RADIUS
		local yaw = math.atan2(bx, bz)
		local cosY, sinY = math.cos(yaw), math.sin(yaw)
		local base = { index = i, x = bx, z = bz, yaw = yaw, size = config.BASE_SIZE }
		local function toWorld(lx, ly, lz)
			return { x = bx + lx * cosY + lz * sinY, y = ly, z = bz - lx * sinY + lz * cosY }
		end
		base.toWorld = toWorld
		base.home = toWorld(0, layout.spawnHeight, -5) -- where the owner is placed
		base.gate = toWorld(-8, 3, 3) -- travel gate (left of the workshop)
		base.chest = toWorld(8, 2, 3) -- toy chest (right of the workshop)
		base.color = config.BASE_COLORS[((i - 1) % #config.BASE_COLORS) + 1]
		base.colorName = config.BASE_COLOR_NAMES[((i - 1) % #config.BASE_COLOR_NAMES) + 1]
		layout.bases[i] = base
	end

	-- Paddocks -------------------------------------------------------------
	layout.arenas = {}
	local levelCount = #config.LEVELS
	for i, level in ipairs(config.LEVELS) do
		local arena = {
			index = i,
			cx = (i - (levelCount + 1) / 2) * config.ARENA_SPACING,
			cz = config.ARENA_ROW_Z,
			halfW = config.ARENA_HALF_WIDTH,
			halfD = config.ARENA_HALF_DEPTH,
			safeZ = config.ARENA_SAFE_Z,
			entryZ = config.ARENA_ENTRY_Z,
		}
		arena.deerHome = { x = 0, z = level.deerZ }

		-- Presents: two "daring" ones right beside the sleeping reindeer (short
		-- trip, risky) and two "careful" ones far behind it (long trip, safer).
		-- Extra spots are only used if MAX_RACERS is raised above four.
		local dz = level.deerZ
		local spots = {
			{ x = -7, z = dz + 1, daring = true },
			{ x = 7, z = dz + 1, daring = true },
			{ x = -25, z = dz - 20 },
			{ x = 25, z = dz - 20 },
			{ x = -32, z = dz - 6 },
			{ x = 32, z = dz - 6 },
			{ x = -12, z = dz - 24 },
			{ x = 12, z = dz - 24 },
		}
		arena.gifts = {}
		for j = 1, math.min(#spots, math.max(4, config.MAX_RACERS)) do
			arena.gifts[j] = spots[j]
		end

		arena.obstacles = buildObstacles(i, level, config, arena.deerHome, arena.gifts)

		function arena.toWorld(lx, ly, lz)
			return { x = arena.cx + lx, y = ly, z = arena.cz + lz }
		end
		function arena.entry(slot)
			local offset = ((slot or 1) - (config.MAX_RACERS + 1) / 2) * 7
			return { x = arena.cx + offset, y = layout.spawnHeight, z = arena.cz + arena.entryZ }
		end

		layout.arenas[i] = arena
	end

	return layout
end

Layout.OBSTACLE_RADIUS = OBSTACLE_RADIUS

return Layout
