--[[
	Reindeer Run - balance simulation (a report, not a pass/fail test).

	For every level it sends a simulated runner after a "daring" present (beside
	the reindeer) and a "careful" one (far behind it), once running straight for
	the safe line and once swerving when the reindeer telegraphs a charge.
	Runner speed is what a player typically has by that level.

	E = escaped, C = caught. Used to tune Config.LEVELS; rerun after changes with
	`python tools/studio_test.py unit`.
]]

local TestKit = require(script.Parent:WaitForChild("TestKit"))

local BalanceReport = {}

local HESITATION = 0.35 -- seconds between grabbing and starting to run
local REACTION = 0.3 -- seconds between the charge warning and starting to swerve

local function trial(levelIndex, giftIndex, strategy, speed, grace, reaction)
	local sim = TestKit.newSim({})
	sim:join(1, "Bot")
	sim:startRace()
	local p = sim:player(1)
	p.level = levelIndex
	p.speed = speed
	p.grace = grace
	sim:goToGift(1, giftIndex)
	sim:grab(1, giftIndex)
	local arena = sim.layout.arenas[levelIndex]
	local deer = sim.core.deer[levelIndex]
	local started = sim.now
	local seenAt = nil
	while p.gift and not p.secured and p.inArena and sim.now - started < 40 do
		local pos = sim.pos[1]
		local dx, dz = 0, 1
		if sim.now - started < HESITATION then
			dx, dz = 0, 0 -- a human needs a moment to turn around after grabbing
		end
		if strategy == "swerve" and (dx ~= 0 or dz ~= 0) then
			if deer.mode == "windup" or deer.mode == "charge" then
				seenAt = seenAt or sim.now
				if sim.now - seenAt >= reaction then
					-- step sideways out of the danger lane, then keep running
					local lx, lz = pos.x - arena.cx, pos.z - arena.cz
					local perpX, perpZ = -deer.dirZ, deer.dirX
					local offset = (lx - deer.x) * perpX + (lz - deer.z) * perpZ
					if math.abs(offset) < 6.5 then
						local side = offset >= 0 and 1 or -1
						if math.abs(lx + perpX * side * 8) > arena.halfW - 2 then
							side = -side
						end
						dx, dz = perpX * side, perpZ * side
					end
				end
			else
				seenAt = nil
			end
		end
		sim.pos[1] = { x = pos.x + dx * speed * sim.dt, y = pos.y, z = pos.z + dz * speed * sim.dt }
		sim:step()
	end
	return p.secured and "E" or "C", sim.now - started
end

function BalanceReport.run()
	local lines = {}
	local sim = TestKit.newSim({})
	local config = sim.config
	table.insert(lines, "BALANCE  level        speed | daring: straight swerve | careful: straight swerve   (E = escape, C = caught)")
	for levelIndex, level in ipairs(config.LEVELS) do
		for _, kind in ipairs({ "slowest", "typical" }) do
			local perLevel = kind == "slowest" and 0.4 or 0.54
			local speed = math.min(config.MAX_SPEED, config.BASE_SPEED + perLevel * (levelIndex - 1))
			local grace = config.BASE_GRACE + (kind == "typical" and 0.06 * (levelIndex - 1) or 0)
			local cells = {}
			for _, gift in ipairs({ 1, 3 }) do
				for _, strategy in ipairs({ "straight", "swerve" }) do
					local ok, result, seconds = pcall(trial, levelIndex, gift, strategy, speed, grace, REACTION)
					table.insert(cells, ok and string.format("%s %4.1fs", result, seconds) or "error: " .. tostring(result))
				end
			end
			table.insert(lines, string.format("BALANCE  %d %-8s %-7s %4.1f | %s  %s | %s  %s",
				levelIndex, level.name, kind, speed, cells[1], cells[2], cells[3], cells[4]))
		end
	end
	return lines
end

return BalanceReport
