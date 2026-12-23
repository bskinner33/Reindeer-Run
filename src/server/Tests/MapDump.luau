--[[
	Reindeer Run - prints every region as a map made of letters, for the
	developer's eyes (`python tools/studio_test.py map`). Not a test of anything
	by itself: it is how a region's plan is looked at without opening the game.

	One letter is one square of the reindeer's map (Config.NAV_CELL studs). The
	village is at the bottom, the far end at the top.

	    .  free for players and reindeer        :  a player fits, a reindeer does not
	    #  solid                                (blank) outside the region
	    g r G  a place for a green / red / gold present
	    D  the reindeer's bed     h  hiding place     M  landmark
	    =  sledge run             ~  deep snow        o  smooth ice
]]

local shared = game:GetService("ReplicatedStorage"):WaitForChild("ReindeerRun")
local Nav = require(shared:WaitForChild("Nav"))
local TestKit = require(script.Parent:WaitForChild("TestKit"))

local MapDump = {}

local function hypot(x, z)
	return math.sqrt(x * x + z * z)
end

function MapDump.lines(only)
	local sim = TestKit.newSim({})
	local config, layout = sim.config, sim.layout
	local lines = {}
	for level, region in ipairs(layout.regions) do
		if only and only ~= level then
			continue
		end
		local nav = region.nav
		local info = config.LEVELS[level]
		local tiers = {}
		for _, gift in ipairs(region.gifts) do
			tiers[gift.tier] = (tiers[gift.tier] or 0) + 1
		end
		local props, marks = 0, 0
		for _, o in ipairs(region.obstacles) do
			if o.mark then
				marks = marks + 1
			else
				props = props + 1
			end
		end
		-- (candidate 1 had seven territories round the circle; a territory that is new has no older size)
		local was = config.RC1_DEPTHS and config.RC1_DEPTHS[config.LEVELS[level].theme]
		local before = was and (2 * math.tan(math.pi / 7) * (config.VILLAGE_RADIUS * was + was * was / 2) - 2 * region.border * was) or nil
		table.insert(lines, string.format("MAP %d %s (%s): depth %d, %d squares wide, ground %d sq studs%s; presents green %d red %d gold %d; hides %d; props %d of %d; landmarks %d; walls %d; gaps %d; lanes %d", level, info.name, info.theme, region.depth, nav.nx, region.area, before and string.format(" (%.2f times rc1)", region.area / before) or "", tiers.green or 0, tiers.red or 0, tiers.gold or 0, #region.hides, props, region.spec.scatter and region.spec.scatter.count or 0, marks, #region.walls, #region.gaps, #region.lanes))

		local overlay = {}
		local function put(x, z, letter)
			local index = Nav.index(nav, x, z)
			if index then
				overlay[index] = letter
			end
		end
		for iz = 0, nav.nz - 1 do
			for ix = 0, nav.nx - 1 do
				local index = iz * nav.nx + ix + 1
				local cx, cz = Nav.centre(nav, index)
				local factor = region.groundFactor(cx, cz)
				if factor < 1 then
					overlay[index] = "~"
				elseif factor > 1 then
					overlay[index] = "o"
					for _, lane in ipairs(region.lanes) do
						local rx, rz = cx - lane.x, cz - lane.z
						if math.abs(rx * lane.dx + rz * lane.dz) <= lane.hl and math.abs(-rx * lane.dz + rz * lane.dx) <= lane.ht then
							overlay[index] = "="
						end
					end
				end
			end
		end
		for _, o in ipairs(region.obstacles) do
			if o.mark then
				put(o.x, o.z, "M")
			end
		end
		for _, hide in ipairs(region.hides) do
			put(hide.x, hide.z, "h")
		end
		for _, gift in ipairs(region.gifts) do
			put(gift.x, gift.z, gift.tier == "gold" and "G" or (gift.tier == "red" and "r" or "g"))
		end
		put(region.deerHome.x, region.deerHome.z, "D")

		for iz = 0, nav.nz - 1 do
			local row = {}
			for ix = 0, nav.nx - 1 do
				local index = iz * nav.nx + ix + 1
				local cx, cz = Nav.centre(nav, index)
				local letter
				local player, deer = nav.player[index], nav.deer[index]
				if overlay[index] and not (player and (overlay[index] == "~" or overlay[index] == "o" or overlay[index] == "=")) then
					letter = overlay[index]
				elseif player and deer then
					letter = (math.abs(cx) > region.halfWidth(cz) - region.border or cz < -region.depth) and " " or "#"
				elseif deer then
					letter = hypot(cx, config.VILLAGE_RADIUS - cz) < config.VILLAGE_RADIUS + config.DEER_SAFE_MARGIN and "," or ":"
				else
					letter = "."
				end
				row[ix + 1] = letter
			end
			table.insert(lines, string.format("MAP %d |%s|", level, table.concat(row)))
		end

		-- how far it is to each present: for a player from the way in, for the reindeer from its bed
		local worst = {}
		for index, gift in ipairs(region.gifts) do
			local gx, gz = Nav.nearestFree(nav, "player", gift.x, gift.z, 4)
			local _, walk = Nav.path(nav, "player", 0, 2, gx or gift.x, gz or gift.z, 40000)
			local dx, dz = Nav.nearestFree(nav, "deer", gift.x, gift.z, 6)
			local _, run = nil, nil
			if dx then
				_, run = Nav.path(nav, "deer", region.deerHome.x, region.deerHome.z, dx, dz, 40000)
			end
			table.insert(worst, string.format("%s%d %s/%s", gift.tier:sub(1, 2), index, walk and string.format("%d", walk) or "NO WAY", run and string.format("%d", run) or "NO WAY"))
		end
		table.insert(lines, string.format("MAP %d studs to each present (player from the way in / reindeer from its bed): %s", level, table.concat(worst, "  ")))

		-- things in a plan that a person drawing it gets wrong: a wall or a landmark in the way of a gap or a sledge run
		local Layout = require(shared:WaitForChild("Layout"))
		local function culprit(x, z)
			local best, bestD = "nothing near", 12
			for _, o in ipairs(region.obstacles) do
				local d = hypot(x - o.x, z - o.z) - o.r
				if d < bestD then
					best, bestD = string.format("%s%s at (%.0f, %.0f), %.1f away", o.mark and "landmark " or "", tostring(o.kind), o.x, o.z, d), d
				end
			end
			for _, rect in ipairs(region.walls) do
				if rect.solid then
					local d = Layout.rectDistance(rect, x, z)
					if d < bestD then
						best, bestD = string.format("%s wall round (%.0f, %.0f), %.1f away", tostring(rect.kind), rect.x, rect.z, d), d
					end
				end
			end
			return best
		end
		local function uv(x, z)
			local half = region.halfWidth(z)
			return string.format("x %.0f z %.0f = u %.2f v %.2f", x, z, x / ((half - region.border) * 0.9), -z / region.depth)
		end
		for index, gap in ipairs(region.gaps) do
			local reach = gap.half + 1.1 + config.NAV_CELL
			local ax, az = gap.x - gap.dz * reach, gap.z + gap.dx * reach
			local bx, bz = gap.x + gap.dz * reach, gap.z - gap.dx * reach
			local layer = gap.crawl and "player" or "deer"
			local wide = gap.crawl and 2 or 4
			local fx, fz = Nav.nearestFree(nav, layer, ax, az, wide)
			local tx, tz = Nav.nearestFree(nav, layer, bx, bz, wide)
			local _, length = nil, nil
			if fx and tx then
				_, length = Nav.path(nav, layer, fx, fz, tx, tz, 4000)
			end
			if Nav.blocked(nav, layer, gap.x, gap.z) or not length or length > reach * 2 + 14 then
				table.insert(lines, string.format("MAP %d PROBLEM %s gap %d (%s) is %s for a %s: way through %s studs; nearest: %s", level, gap.crawl and "crawl" or "open", index, uv(gap.x, gap.z), Nav.blocked(nav, layer, gap.x, gap.z) and "blocked in the middle" or "not a short way through", gap.crawl and "player" or "reindeer", length and string.format("%d", length) or "none", culprit(gap.x, gap.z)))
			end
		end
		for index, lane in ipairs(region.lanes) do
			for step = -4, 4 do
				local x, z = lane.x + lane.dx * lane.hl * step / 4.2, lane.z + lane.dz * lane.hl * step / 4.2
				if Nav.blocked(nav, "player", x, z) then
					table.insert(lines, string.format("MAP %d PROBLEM sledge run %d is blocked at %s; nearest: %s", level, index, uv(x, z), culprit(x, z)))
				end
			end
		end
		if level == 1 then
			for step = 10, 90 do
				if region.groundFactor(0, -step) ~= 1 then
					table.insert(lines, string.format("MAP 1 PROBLEM the rule tests' line up the middle (z -10 to -90) is not plain ground at z -%d (ground %.2f)", step, region.groundFactor(0, -step)))
				end
			end
		end
	end
	return lines
end

return MapDump
