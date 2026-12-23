--[[
	Reindeer Run - a small map of squares for finding a way round things
	(pure maths, no Roblox APIs).

	Every reindeer region has one grid. A square is either free or blocked,
	separately for reindeer ("deer") and for people ("player"): a crawl-through
	gap is free for players and blocked for reindeer. A third layer, "walker",
	is the players' map without the crawl-through gaps: the way somebody goes
	who has forgotten the short cuts (AI racers do, now and then).

	Coordinates are the region's own (x, z). Squares are stored row by row in
	plain arrays of booleans (true = blocked).
]]

local Nav = {}

function Nav.new(minX, minZ, maxX, maxZ, cell)
	local grid = {
		minX = minX,
		minZ = minZ,
		cell = cell,
		nx = math.max(1, math.ceil((maxX - minX) / cell)),
		nz = math.max(1, math.ceil((maxZ - minZ) / cell)),
		deer = {},
		player = {},
		walker = {},
	}
	local count = grid.nx * grid.nz
	for i = 1, count do
		grid.deer[i] = false
		grid.player[i] = false
		grid.walker[i] = false
	end
	return grid
end

-- Square that contains a point, or nil when the point is off the map.
function Nav.index(grid, x, z)
	local ix = math.floor((x - grid.minX) / grid.cell)
	local iz = math.floor((z - grid.minZ) / grid.cell)
	if ix < 0 or iz < 0 or ix >= grid.nx or iz >= grid.nz then
		return nil
	end
	return iz * grid.nx + ix + 1
end

function Nav.centre(grid, index)
	local ix = (index - 1) % grid.nx
	local iz = math.floor((index - 1) / grid.nx)
	return grid.minX + (ix + 0.5) * grid.cell, grid.minZ + (iz + 0.5) * grid.cell
end

-- Off the map counts as blocked.
function Nav.blocked(grid, layer, x, z)
	local index = Nav.index(grid, x, z)
	if not index then
		return true
	end
	return grid[layer][index]
end

-- Is the straight line between two points free all the way?
function Nav.clear(grid, layer, x1, z1, x2, z2)
	local dx, dz = x2 - x1, z2 - z1
	local length = math.sqrt(dx * dx + dz * dz)
	local steps = math.max(1, math.ceil(length / (grid.cell * 0.5)))
	local cells = grid[layer]
	for i = 0, steps do
		local t = i / steps
		local index = Nav.index(grid, x1 + dx * t, z1 + dz * t)
		if not index or cells[index] then
			return false
		end
	end
	return true
end

-- Nearest free square to a point (the point itself if it is free).
-- Returns x, z of that square's centre, or nil if nothing is free nearby.
function Nav.nearestFree(grid, layer, x, z, rings)
	local cells = grid[layer]
	local ix = math.clamp(math.floor((x - grid.minX) / grid.cell), 0, grid.nx - 1)
	local iz = math.clamp(math.floor((z - grid.minZ) / grid.cell), 0, grid.nz - 1)
	local here = iz * grid.nx + ix + 1
	if not cells[here] and Nav.index(grid, x, z) == here then
		return x, z
	end
	local bestIndex, bestDistance = nil, math.huge
	for ring = 0, rings or 12 do
		for dz = -ring, ring do
			for dx = -ring, ring do
				if math.max(math.abs(dx), math.abs(dz)) == ring then
					local cx, cz = ix + dx, iz + dz
					if cx >= 0 and cz >= 0 and cx < grid.nx and cz < grid.nz then
						local index = cz * grid.nx + cx + 1
						if not cells[index] then
							local px, pz = Nav.centre(grid, index)
							local d = (px - x) * (px - x) + (pz - z) * (pz - z)
							if d < bestDistance then
								bestIndex, bestDistance = index, d
							end
						end
					end
				end
			end
		end
		if bestIndex then
			return Nav.centre(grid, bestIndex)
		end
	end
	return nil
end

-- Binary heap of square indices ordered by a score table.
local function heapPush(heap, score, item)
	local n = #heap + 1
	heap[n] = item
	while n > 1 do
		local parent = math.floor(n / 2)
		if score[heap[parent]] <= score[heap[n]] then
			break
		end
		heap[parent], heap[n] = heap[n], heap[parent]
		n = parent
	end
end

local function heapPop(heap, score)
	local top = heap[1]
	local n = #heap
	heap[1] = heap[n]
	heap[n] = nil
	n = n - 1
	local i = 1
	while true do
		local left, right, smallest = i * 2, i * 2 + 1, i
		if left <= n and score[heap[left]] < score[heap[smallest]] then
			smallest = left
		end
		if right <= n and score[heap[right]] < score[heap[smallest]] then
			smallest = right
		end
		if smallest == i then
			break
		end
		heap[i], heap[smallest] = heap[smallest], heap[i]
		i = smallest
	end
	return top
end

local SQRT2 = math.sqrt(2)
local STEPS = {
	{ 1, 0, 1 },
	{ -1, 0, 1 },
	{ 0, 1, 1 },
	{ 0, -1, 1 },
	{ 1, 1, SQRT2 },
	{ 1, -1, SQRT2 },
	{ -1, 1, SQRT2 },
	{ -1, -1, SQRT2 },
}

--[[
	Shortest way from one point to another round the blocked squares (A*).
	Returns a list of { x, z } points from just after the start to the goal,
	and the length of the way in studs; or nil when there is no way (or it
	would take more than `limit` squares to find).
	Start and goal are moved to the nearest free square if they are blocked.
	`avoid` (optional) = { x, z, r, cost }: squares within r studs of that place
	cost more to cross (up to `cost` squares' worth at its middle), so the way
	bends round it when there is room. It is how somebody gives a reindeer a
	wide berth; nothing is ever blocked by it.
]]
function Nav.path(grid, layer, x1, z1, x2, z2, limit, avoid)
	local cells = grid[layer]
	local nx, nz = grid.nx, grid.nz
	local sx, sz = Nav.nearestFree(grid, layer, x1, z1)
	local gx, gz = Nav.nearestFree(grid, layer, x2, z2)
	if not sx or not gx then
		return nil
	end
	local start = Nav.index(grid, sx, sz)
	local goal = Nav.index(grid, gx, gz)
	if start == goal then
		return { { x = gx, z = gz } }, 0
	end
	local goalX, goalZ = (goal - 1) % nx, math.floor((goal - 1) / nx)
	local function estimate(index)
		local dx = math.abs((index - 1) % nx - goalX)
		local dz = math.abs(math.floor((index - 1) / nx) - goalZ)
		return (math.max(dx, dz) + (SQRT2 - 1) * math.min(dx, dz))
	end
	local avoidX, avoidZ, avoidR, avoidCost
	if avoid and (avoid.r or 0) > 0 then
		-- in squares
		avoidX, avoidZ = (avoid.x - grid.minX) / grid.cell - 0.5, (avoid.z - grid.minZ) / grid.cell - 0.5
		avoidR, avoidCost = avoid.r / grid.cell, avoid.cost or 4
	end
	local cost = { [start] = 0 }
	local score = { [start] = estimate(start) }
	local from = {}
	local done = {}
	local heap = { start }
	local looked = 0
	limit = limit or 6000
	while #heap > 0 do
		local current = heapPop(heap, score)
		if current == goal then
			break
		end
		if not done[current] then
			done[current] = true
			looked = looked + 1
			if looked > limit then
				return nil
			end
			local cx, cz = (current - 1) % nx, math.floor((current - 1) / nx)
			for _, step in ipairs(STEPS) do
				local tx, tz = cx + step[1], cz + step[2]
				if tx >= 0 and tz >= 0 and tx < nx and tz < nz then
					local nextIndex = tz * nx + tx + 1
					if not cells[nextIndex] and not done[nextIndex] then
						-- no squeezing diagonally between two blocked squares
						local fine = step[3] == 1 or (not cells[cz * nx + tx + 1] and not cells[tz * nx + cx + 1])
						if fine then
							local newCost = cost[current] + step[3]
							if avoidR then
								local ax, az = tx - avoidX, tz - avoidZ
								local d = math.sqrt(ax * ax + az * az)
								if d < avoidR then
									newCost = newCost + avoidCost * (1 - d / avoidR) * step[3]
								end
							end
							if not cost[nextIndex] or newCost < cost[nextIndex] then
								cost[nextIndex] = newCost
								score[nextIndex] = newCost + estimate(nextIndex)
								from[nextIndex] = current
								heapPush(heap, score, nextIndex)
							end
						end
					end
				end
			end
		end
	end
	if not from[goal] then
		return nil
	end
	local reversed = {}
	local at = goal
	while at ~= start do
		table.insert(reversed, at)
		at = from[at]
	end
	local points = {}
	for i = #reversed, 1, -1 do
		local px, pz = Nav.centre(grid, reversed[i])
		table.insert(points, { x = px, z = pz })
	end
	points[#points] = { x = gx, z = gz }
	if avoidR then
		-- the length walked, not what it cost
		local length, px, pz = 0, sx, sz
		for _, point in ipairs(points) do
			length = length + math.sqrt((point.x - px) ^ 2 + (point.z - pz) ^ 2)
			px, pz = point.x, point.z
		end
		return points, length
	end
	return points, cost[goal] * grid.cell
end

-- How near does the straight line from (x1, z1) to (x2, z2) pass to (cx, cz)?
function Nav.segmentDistance(x1, z1, x2, z2, cx, cz)
	local dx, dz = x2 - x1, z2 - z1
	local lengthSq = dx * dx + dz * dz
	local t = 0
	if lengthSq > 1e-9 then
		t = math.clamp(((cx - x1) * dx + (cz - z1) * dz) / lengthSq, 0, 1)
	end
	local px, pz = x1 + dx * t - cx, z1 + dz * t - cz
	return math.sqrt(px * px + pz * pz)
end

-- Walks along a path as far as can be seen in a straight line from (x, z).
-- Returns the index of the furthest point that can be walked to directly.
-- With `avoid` ({ x, z, r }), a short cut is not taken if it passes nearer to
-- that place than the walker and the point it cuts to both are.
function Nav.furthestVisible(grid, layer, x, z, points, fromIndex, lookAhead, avoid)
	local best = fromIndex
	local last = math.min(#points, fromIndex + (lookAhead or 8))
	for i = last, fromIndex + 1, -1 do
		local point = points[i]
		if Nav.clear(grid, layer, x, z, point.x, point.z) then
			local fine = true
			if avoid then
				local near = Nav.segmentDistance(x, z, point.x, point.z, avoid.x, avoid.z)
				local ends = math.min(math.sqrt((x - avoid.x) ^ 2 + (z - avoid.z) ^ 2), math.sqrt((point.x - avoid.x) ^ 2 + (point.z - avoid.z) ^ 2))
				fine = near >= avoid.r or near >= ends - 0.5
			end
			if fine then
				best = i
				break
			end
		end
	end
	return best
end

return Nav
