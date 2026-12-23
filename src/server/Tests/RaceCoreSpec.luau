--[[
	Reindeer Run - rule tests for RaceCore.

	These exercise the pure rule engine with a fake clock and fake positions.
	They prove the RULES; they do not prove Roblox-side behaviour (prompts,
	physics, replication, GUI) - that is covered by Tests/PlaySession.luau -
	and they do not show that the game is fun.

	Grouped by the acceptance checklist in CLAUDE.md, then the v0.6 additions
	(open world, presents, toys and powers, reindeer tricks, hiding) and the
	v1.0 ones (magic sparks, the Lullaby, movement checks for every racer).
]]

local shared = game:GetService("ReplicatedStorage"):WaitForChild("ReindeerRun")
local Nav = require(shared:WaitForChild("Nav"))
local Layout = require(shared:WaitForChild("Layout"))
local ToyModels = require(shared:WaitForChild("ToyModels"))
local TestKit = require(script.Parent:WaitForChild("TestKit"))
local BotSim = require(script.Parent:WaitForChild("BotSim"))
local expect, eq, near = TestKit.expect, TestKit.eq, TestKit.near

local A, B, C = 1, 2, 3

local function hypot(x, z)
	return math.sqrt(x * x + z * z)
end

local function twoPlayerRace(options)
	local sim = TestKit.newSim(options or { tame = true })
	sim:join(A, "Ann")
	sim:join(B, "Ben")
	sim:startRace()
	return sim
end

local function levelOf(sim, name)
	for index, level in ipairs(sim.config.LEVELS) do
		if level.name == name then
			return index
		end
	end
	error("no level called " .. name)
end

-- Get player `id` caught by parking the reindeer on top of them.
local function forceCatch(sim, id)
	local p = sim:player(id)
	local level = p.level
	local index = sim:outGift(level)
	sim:goToGift(id, index)
	expect(sim:grab(id, index))
	local deer = sim.core.deer[level]
	local region = sim.layout.regions[level]
	local before = sim.teleports[id] or 0
	local lives = p.lives
	local shield = p.shield
	for _ = 1, 300 do
		local pos = sim.pos[id]
		local lx, lz = region.toLocal(pos.x, pos.z)
		deer.x, deer.z = lx, lz - 1
		sim:step()
		if (sim.teleports[id] or 0) ~= before or p.lives ~= lives or p.shield ~= shield then
			break
		end
	end
	sim:advance(0.6)
	return index
end

-- Grab a present and stand still beside it, holding it.
local function carry(sim, id, tier)
	local p = sim:player(id)
	local index = sim:outGift(p.level, tier) or sim:outGift(p.level)
	sim:goToGift(id, index)
	expect(sim:grab(id, index))
	return index
end

-- Put a carrier somewhere else without tripping the anti-teleport check
-- (a test moving its own player about is not what that check is for).
local function move(sim, id, world)
	local p = sim:player(id)
	sim:put(id, world)
	p.budget = sim.config.MOVE_BUDGET_STUDS
	p.lastX, p.lastZ = world.x, world.z
end

local cases = {}
local function test(name, fn)
	table.insert(cases, { name, fn })
end

-- Start / lobby ---------------------------------------------------------------

test("two players start side by side on the start line, with a workshop each and equal stats", function()
	local sim = twoPlayerRace()
	local a, b = sim:player(A), sim:player(B)
	expect(a.racing and b.racing, "both should be racing")
	expect(a.slot ~= b.slot, "bases must differ")
	eq(sim.core.practice, false, "two players is a real race")
	for _, key in ipairs({ "level", "lives", "speed", "grace", "completed", "shield" }) do
		eq(a[key], b[key], "equal " .. key)
	end
	eq(a.speed, sim.config.BASE_SPEED, "base speed")
	eq(a.lives, 3, "three lives")
	eq(next(a.powers), nil, "no powers at the start")
	eq(sim.core:desiredSpeed(A, sim.now), sim.core:desiredSpeed(B, sim.now), "same walking speed")
	local pa, pb = sim.layout.start.pads[a.slot], sim.layout.start.pads[b.slot]
	near(sim.pos[A].x, pa.x, "A on their own place on the start line", 0.01)
	near(sim.pos[B].x, pb.x, "B on theirs", 0.01)
	near(sim.pos[A].z, sim.pos[B].z, "side by side: nobody starts nearer the reindeer", 0.01)
	expect(math.abs(pa.x - pb.x) >= 4, "with room between them")
	expect(sim.layout.inVillage(pa.x, pa.z, 5), "the start line is inside the safe zone")
	local ha, hb = sim.layout.bases[a.slot], sim.layout.bases[b.slot]
	expect(math.abs(ha.x - hb.x) + math.abs(ha.z - hb.z) > 20, "and their workshops (for their toys) are apart")
end)

local function noLateJoin(config)
	config.LATE_JOIN = false
end

test("a late joiner joins the running race at once: level one, own workshop, the start line, equal start", function()
	local sim = twoPlayerRace()
	expect(sim:completeLevel(A), "A is already on level two")
	sim:join(C, "Cat")
	sim:advance(1)
	local a, b, c = sim:player(A), sim:player(B), sim:player(C)
	eq(sim.core.phase, "Racing", "the race carries on")
	eq(sim.core.roundId, 1, "the same race, not a new one")
	eq(c.racing, true, "the late joiner is racing")
	expect(c.slot ~= a.slot and c.slot ~= b.slot, "with a workshop of their own")
	eq(c.level, 1, "from level one")
	eq(c.lives, 3, "three lives")
	eq(c.speed, sim.config.BASE_SPEED, "base speed")
	eq(#c.toys, 0, "no toys")
	eq(a.level, 2, "nobody else is reset")
	eq(sim:countNotes(A, "RacerJoined"), 1, "the others are told")
	local pad = sim.layout.start.pads[c.slot]
	near(sim.pos[C].x, pad.x, "placed on the start line (x)", 0.01)
	near(sim.pos[C].z, pad.z, "placed on the start line (z)", 0.01)
	expect(sim:completeLevel(C), "and can play")
	eq(c.level, 2, "progress counts")
	sim:checkInvariants()
end)

test("late joiners: when every workshop is taken the newcomer is first in line for the next race", function()
	local sim = TestKit.newSim({ tame = true })
	for id = 1, sim.config.MAX_RACERS do
		sim:join(id, "P" .. id)
	end
	sim:startRace()
	sim:join(99, "Late")
	sim:advance(1)
	eq(sim:player(99).racing, false, "no workshop free")
	eq(sim.core:objective(99), "Spectate", "watches")
	sim:join(98, "Later")
	sim:leave(2)
	sim:advance(1)
	eq(sim:player(99).racing, true, "a workshop that frees up goes to whoever has waited longest")
	eq(sim:player(99).slot, 2, "the freed one")
	eq(sim:player(99).level, 1, "from level one")
	near(sim.pos[99].x, sim.layout.start.pads[2].x, "placed on the start line", 0.01)
	eq(sim:player(98).racing, false, "the other keeps waiting")
	sim:checkInvariants()
end)

test("a racer who drops out and comes back carries on where they were; no penalty is dodged", function()
	local sim = TestKit.newSim({ tame = true })
	sim:join(A, "Ann")
	sim:join(B, "Ben")
	sim:join(C, "Cat")
	sim:startRace()
	expect(sim:completeLevel(A), "A reaches level two with one toy")
	local slot = sim:player(A).slot
	local powersBefore = TestKit.deepCopy(sim:player(A).powers)
	forceCatch(sim, A)
	eq(sim:player(A).lives, 2, "caught once")
	-- leaves while carrying an unsecured present: that costs the same as a catch
	local index = carry(sim, A)
	sim:leave(A)
	eq(sim.core.gifts[2][index].owner, nil, "the present went back")
	sim:advance(3)
	sim:join(A, "Ann")
	sim:advance(1)
	local a = sim:player(A)
	eq(a.racing, true, "back in the same race")
	eq(a.slot, slot, "same workshop")
	eq(a.level, 2, "same level")
	eq(#a.toys, 1, "same toys")
	for name, points in pairs(powersBefore) do
		eq(a.powers[name], points, "same " .. name .. " power")
	end
	eq(a.lives, 1, "leaving with a present cost a life")
	eq(a.gift, nil, "and the present")
	eq(sim:countNotes(B, "RacerJoined"), 1, "the others are told")
	-- third strike by leaving: the time-out is still running when they return
	carry(sim, A)
	sim:leave(A)
	sim:advance(2)
	sim:join(A, "Ann")
	sim:advance(0.5)
	a = sim:player(A)
	expect(a.timeoutUntil > sim.now, "still timed out")
	eq(sim.core:objective(A), "Timeout", "sitting out")
	sim:advance(sim.config.TIMEOUT_SECONDS)
	eq(a.timeoutUntil, 0, "time-out served")
	eq(a.lives, 3, "three lives again")
	eq(a.level, 2, "level kept")
	sim:checkInvariants()
end)

test("coming back after the race has ended is a fresh start like everyone else", function()
	local sim = twoPlayerRace()
	expect(sim:completeLevel(B), "B has a level")
	sim:leave(B)
	for _ = 1, #sim.config.LEVELS do
		expect(sim:completeLevel(A), "A completes a level")
	end
	sim:join(B, "Ben")
	sim:advance(sim.config.RESULTS_SECONDS + sim.config.COUNTDOWN_SECONDS + 1)
	eq(sim.core.phase, "Racing", "next race")
	eq(sim:player(B).level, 1, "level one")
	eq(#sim:player(B).toys, 0, "no toys carried over")
	eq(next(sim:player(B).powers), nil, "no powers carried over")
end)

test("with late joining switched off, a late joiner waits for the next race, then races", function()
	local sim = twoPlayerRace({ tame = true, override = noLateJoin })
	sim:join(C, "Cat")
	sim:advance(1)
	local c = sim:player(C)
	eq(c.racing, false, "late joiner is not racing")
	eq(sim.core.phase, "Racing", "race continues")
	eq(sim.core:objective(C), "Spectate", "late joiner spectates")
	local index = sim:outGift(1)
	sim:put(C, sim:giftWorld(1, index))
	local ok, why = sim:grab(C, index, 1)
	eq(ok, false, "somebody who is not racing cannot take presents")
	eq(why, "NotARacer", "reason")
	for _ = 1, #sim.config.LEVELS do
		expect(sim:completeLevel(A), "A completes a level")
	end
	eq(sim.core.phase, "Results", "results after final level")
	sim:advance(sim.config.RESULTS_SECONDS + sim.config.COUNTDOWN_SECONDS + 1)
	eq(sim.core.phase, "Racing", "rematch started")
	expect(sim:player(C).racing, "late joiner races in the next round")
	expect(sim:player(C).slot ~= nil, "late joiner has a base")
end)

test("solo practice works and a challenger starts a real race", function()
	local sim = TestKit.newSim({ tame = true })
	sim:join(A, "Ann")
	eq(sim.core.phase, "Countdown", "countdown starts with one player")
	sim:startRace()
	eq(sim.core.practice, true, "solo is practice")
	expect(sim:completeLevel(A), "practice level works")
	eq(sim:player(A).level, 2, "practice progression")
	sim:join(B, "Ben")
	sim:step()
	eq(sim.core.phase, "Countdown", "challenger interrupts practice")
	eq(sim:player(A).level, 1, "practice progress is reset for the real race")
	eq(#sim:player(A).toys, 0, "practice toys are reset")
	eq(next(sim:player(A).powers), nil, "practice powers are reset")
	sim:advance(sim.config.CHALLENGER_COUNTDOWN_SECONDS + 0.5)
	eq(sim.core.phase, "Racing", "real race")
	eq(sim.core.practice, false, "not practice any more")
	expect(sim:player(A).racing and sim:player(B).racing, "both race")
end)

test("more players than bases: whoever sat out goes first next time", function()
	local sim = TestKit.newSim({ tame = true, override = noLateJoin })
	local n = sim.config.MAX_RACERS
	for id = 1, n + 1 do
		sim:join(id, "P" .. id)
	end
	sim:startRace()
	local racing = 0
	for id = 1, n + 1 do
		if sim:player(id).racing then
			racing = racing + 1
		end
	end
	eq(racing, n, "one racer per workshop")
	eq(sim:player(n + 1).racing, false, "the last one waits")
	for _ = 1, #sim.config.LEVELS do
		expect(sim:completeLevel(1))
	end
	sim:advance(sim.config.RESULTS_SECONDS + sim.config.COUNTDOWN_SECONDS + 1)
	eq(sim.core.phase, "Racing", "next race")
	expect(sim:player(n + 1).racing, "the player who sat out now races")
	eq(sim:player(n + 1).slot, 1, "and was seated first")
end)

-- Presents ---------------------------------------------------------------------

test("picking up a present wakes the reindeer after the head start", function()
	local sim = twoPlayerRace({})
	local deer = sim.core.deer[1]
	local index = sim:outGift(1, "gold")
	sim:goToGift(A, index)
	sim:advance(2)
	eq(deer.mode, "sleep", "reindeer sleeps until a present is taken, even with somebody beside it")
	expect(sim:grab(A, index))
	sim:step()
	eq(deer.mode, "waking", "reindeer wakes on pickup")
	sim:advance(sim.config.BASE_GRACE * 0.8)
	eq(deer.mode, "waking", "still waking during the head start")
	sim:advance(sim.config.BASE_GRACE * 0.2 + sim.config.LEVELS[1].yawn + 0.1)
	eq(deer.mode, "chase", "reindeer chases after the head start")
	local hx, hz = deer.x, deer.z
	sim:advance(0.5)
	expect(math.abs(deer.x - hx) + math.abs(deer.z - hz) > 1, "reindeer is moving")
end)

test("a present cannot be duplicated by competing pickups", function()
	local sim = twoPlayerRace()
	local index = sim:outGift(1)
	local other = sim:outGift(1, nil, index)
	sim:goToGift(A, index)
	sim:goToGift(B, index)
	local okA = sim:grab(A, index)
	local okB, whyB = sim:grab(B, index)
	eq(okA, true, "first grab wins")
	eq(okB, false, "second grab is refused")
	eq(whyB, "AlreadyTaken", "reason")
	eq(sim.core.gifts[1][index].owner, A, "owner is the first player")
	move(sim, A, sim:giftWorld(1, other))
	local okAgain, whyAgain = sim:grab(A, other)
	eq(okAgain, false, "one present at a time")
	eq(whyAgain, "AlreadyCarrying", "reason")
	sim:checkInvariants()
end)

test("a catch removes the present and exactly one life, and pops you back to the village edge", function()
	local sim = twoPlayerRace()
	local index = forceCatch(sim, A)
	local a = sim:player(A)
	eq(a.lives, 2, "one life lost")
	eq(a.gift, nil, "present removed")
	eq(sim.core.gifts[1][index].owner, nil, "present is back where it was")
	eq(sim.core.gifts[1][index].out, true, "and can be taken again")
	eq(a.level, 1, "level unchanged")
	local camp = sim.layout.regions[1].camp(a.slot)
	near(sim.pos[A].x, camp.x, "put down at the region's camp", 0.01)
	near(sim.pos[A].z, camp.z, "put down at the region's camp", 0.01)
	expect(sim.layout.inVillage(camp.x, camp.z, 2), "which is inside the village")
	eq(sim:countNotes(A, "Caught"), 1, "one caught message")
	eq(sim:player(B).lives, 3, "other player unaffected")
	sim:checkInvariants()
end)

test("reaching the village secures the present and stops catches; reindeer never enter the village", function()
	local sim = twoPlayerRace({})
	local index = sim:outGift(1, "green")
	sim:goToGift(A, index)
	expect(sim:grabAndRun(A, index), "a green present escapes Comet on a straight run")
	local a = sim:player(A)
	eq(a.secured, true, "secured")
	eq(sim.core:carryState(A), "Secured", "carry state")
	eq(sim:countNotes(A, "Escaped"), 1, "told once")
	eq(sim.core:objective(A), "OpenPresent", "next: open it")
	local deer = sim.core.deer[1]
	local region = sim.layout.regions[1]
	for _ = 1, 150 do
		sim:step()
		local world = region.toWorld(deer.x, 0, deer.z)
		expect(not sim.layout.inVillage(world.x, world.z, -1), "reindeer stays out of the village")
	end
	eq(a.lives, 3, "no life lost after reaching the village")
	expect(a.gift ~= nil, "still has the present")
end)

test("a safe present opens where its owner stands in the safe zone: only theirs, only there, only once", function()
	local sim = twoPlayerRace()
	local a, b = sim:player(A), sim:player(B)
	local index = sim:outGift(1)
	sim:goToGift(A, index)
	expect(sim:grabAndRun(A, index))
	sim:advance(0.3)
	eq(a.safeNow, true, "inside the safe zone")
	local ok, why = sim:open(B)
	eq(ok, false, "somebody else has nothing to open")
	eq(why, "NoPresent", "reason")
	-- from somewhere the server has not seen them walk to
	ok, why = sim.core:requestOpen(A, { x = sim.pos[A].x + 40, y = sim.pos[A].y, z = sim.pos[A].z }, sim.now)
	eq(ok, false, "not from a place they are not")
	eq(why, "TooFar", "reason")
	-- back out into the reindeer's territory with it: still theirs, but it does not open there
	sim:walk(A, sim.layout.regions[1].toWorld(0, 0, -12), a.speed, 60)
	eq(sim.core:carryState(A), "Secured", "still safe")
	eq(a.lives, 3, "and nothing can take it")
	eq(sim.core:objective(A), "BackToSafe", "the hint sends them back in")
	ok, why = sim:open(A)
	eq(ok, false, "not outside the safe zone")
	eq(why, "NotInSafeZone", "reason")
	eq(a.level, 1, "no level")
	sim:walk(A, { x = 0, z = sim.config.VILLAGE_RADIUS - 8 }, a.speed, 60)
	eq(sim.core:objective(A), "OpenPresent", "inside again")
	ok = sim:open(A)
	eq(ok, true, "opens in the safe zone, wherever they stand in it")
	eq(a.level, 2, "exactly one level unlocked")
	eq(#a.toys, 1, "one toy")
	eq(sim:countNotes(A, "ToyFound"), 1, "told once")
	eq(sim.core:objective(A), "GoToRegion", "and on to the next reindeer")
	ok, why = sim:open(A)
	eq(ok, false, "cannot open twice")
	eq(why, "NoPresent", "reason")
	eq(a.level, 2, "still level two")
	eq(#a.toys, 1, "still one toy")
	eq(b.level, 1, "nobody else gains anything")
	eq(#b.toys, 0, "no toy for anybody else")
	sim:checkInvariants()
end)

test("a carried (unsecured) present cannot be opened", function()
	local sim = twoPlayerRace()
	carry(sim, A)
	local a = sim:player(A)
	local ok, why = sim:open(A)
	eq(ok, false, "must reach the safe zone first")
	eq(why, "NotSafeYet", "reason")
	-- (the button sends no position; a made-up one inside the safe zone would change nothing)
	ok, why = sim.core:requestOpen(A, { x = 0, y = 3, z = 60 }, sim.now)
	eq(ok, false, "wherever they say they are")
	eq(why, "NotSafeYet", "reason")
	eq(a.level, 1, "no level")
	eq(#a.toys, 0, "no toy")
end)

test("presents: twenty out per region, a new one appears after one is opened, a different mix every race and server", function()
	local sim = twoPlayerRace()
	local config = sim.config
	local function outSet(core)
		local parts = {}
		for level in ipairs(core.gifts) do
			for index, gift in ipairs(core.gifts[level]) do
				if gift.out then
					table.insert(parts, level .. ":" .. index)
				end
			end
		end
		return table.concat(parts, ",")
	end
	for level, region in ipairs(sim.layout.regions) do
		expect(#region.gifts >= 12, "at least twelve places for presents on level " .. level)
		for _, tier in ipairs(config.GIFT_TIERS) do
			eq(sim:countOut(level, tier), config.GIFTS_OUT[tier], tier .. " presents out on level " .. level)
		end
		expect(sim:countOut(level) >= 9, "plenty of presents out on level " .. level)
	end
	local first = outSet(sim.core)
	local a = sim:player(A)
	local index = sim:outGift(1, "red")
	sim:goToGift(A, index)
	expect(sim:grabAndRun(A, index))
	eq(sim:countOut(1, "red"), config.GIFTS_OUT.red, "a carried present still counts as out")
	sim:put(A, sim.layout.bases[a.slot].chest)
	sim:advance(0.1)
	expect(sim:open(A))
	eq(sim.core.gifts[1][index].out, false, "the opened present is gone")
	eq(sim:countOut(1, "red"), config.GIFTS_OUT.red - 1, "one fewer for a moment")
	sim:advance(config.GIFT_RETURN_SECONDS + 0.2)
	eq(sim:countOut(1, "red"), config.GIFTS_OUT.red, "a new one appeared")
	eq(sim.core.gifts[1][index].out, false, "somewhere else")
	local other = TestKit.newSim({ tame = true, seed = 2 })
	other:join(A, "Ann")
	other:startRace()
	expect(outSet(other.core) ~= first, "another server has a different mix")
	local fresh = twoPlayerRace()
	eq(outSet(fresh.core), first, "the same server and race number give the same mix")
	sim:checkInvariants()
end)

-- Lives / time-out -----------------------------------------------------------------

test("third catch gives a ten second time-out at the camp, then three lives; progress kept", function()
	local sim = twoPlayerRace({ tame = true, rolls = { 0.9, 0 } }) -- first toy is Epic
	expect(sim:completeLevel(A), "level one done")
	local a = sim:player(A)
	local toys = #a.toys
	local zoom = sim.core:powerLevel(a, "Zoom")
	expect(zoom > 0, "has a power")
	eq(a.level, 2, "on level two")
	forceCatch(sim, A)
	forceCatch(sim, A)
	eq(a.lives, 1, "one life left")
	eq(a.timeoutUntil, 0, "no time-out yet")
	forceCatch(sim, A)
	eq(a.lives, 0, "no lives")
	expect(a.timeoutUntil > 0, "time-out started")
	near(a.timeoutUntil - sim.now, sim.config.TIMEOUT_SECONDS - 0.6, "about ten seconds", 0.2)
	local camp = sim.layout.regions[a.level].camp(a.slot)
	near(sim.pos[A].x, camp.x, "sits it out at the camp by the way in (x)", 0.01)
	near(sim.pos[A].z, camp.z, "sits it out at the camp by the way in (z)", 0.01)
	expect(sim.layout.inVillage(camp.x, camp.z, 2), "which is in the safe zone")
	local frozenSpeed, frozen = sim.core:desiredSpeed(A, sim.now)
	eq(frozenSpeed, 0, "cannot move in time-out")
	eq(frozen, true, "frozen flag")
	local index = sim:outGift(2)
	local ok, why = sim.core:requestGrab(A, 2, index, sim:giftWorld(2, index), sim.now)
	eq(ok, false, "no presents during time-out")
	eq(why, "TimedOut", "reason")
	ok, why = sim:power(A, "Zoom")
	eq(ok, false, "no powers during time-out")
	sim:advance(sim.config.TIMEOUT_SECONDS - 2)
	expect(a.timeoutUntil > 0, "still timed out after eight seconds")
	sim:advance(2)
	eq(a.timeoutUntil, 0, "time-out over")
	eq(a.lives, 3, "three lives restored")
	eq(a.level, 2, "level kept")
	eq(#a.toys, toys, "toys kept")
	eq(sim.core:powerLevel(a, "Zoom"), zoom, "powers kept")
	eq(sim:countNotes(A, "Timeout"), 1, "one time-out message")
	expect(sim:completeLevel(A), "can play again")
end)

test("resetting while carrying counts as a catch (no penalty bypass)", function()
	local sim = twoPlayerRace({})
	local index = carry(sim, A)
	sim:advance(0.2)
	sim:die(A)
	local a = sim:player(A)
	eq(a.lives, 2, "life lost on reset")
	eq(a.gift, nil, "present returned")
	eq(sim.core.gifts[1][index].owner, nil, "present available again")
	sim:advance(1)
	sim:respawn(A)
	sim:advance(0.6)
	near(sim.pos[A].x, sim.layout.regions[1].camp(a.slot).x, "the new character is at the camp by the way in", 0.01)
	sim:checkInvariants()
end)

test("resetting cannot shorten a time-out; a secured present survives a reset", function()
	local sim = twoPlayerRace()
	local a = sim:player(A)
	forceCatch(sim, A)
	forceCatch(sim, A)
	forceCatch(sim, A)
	local untilTime = a.timeoutUntil
	sim:die(A)
	sim:advance(1)
	sim:respawn(A)
	eq(a.timeoutUntil, untilTime, "time-out unchanged by reset")
	eq(sim.core:desiredSpeed(A, sim.now), 0, "still frozen after respawn")
	sim:advance(sim.config.TIMEOUT_SECONDS)
	eq(a.lives, 3, "lives back after the full time-out")
	local index = sim:outGift(1)
	sim:goToGift(A, index)
	expect(sim:grabAndRun(A, index))
	sim:advance(0.6)
	sim:die(A)
	sim:advance(0.5)
	sim:respawn(A)
	sim:advance(0.6)
	eq(sim.core:carryState(A), "Secured", "secured present kept")
	eq(a.lives, 3, "no penalty for dying in the village")
	sim:put(A, sim.layout.bases[a.slot].chest)
	sim:advance(0.1)
	expect(sim:open(A), "can still open it")
	sim:checkInvariants()
end)

test("disconnecting returns the present and frees the base", function()
	local sim = twoPlayerRace()
	local index = carry(sim, A)
	sim:leave(A)
	eq(sim.core.gifts[1][index].owner, nil, "present returned on disconnect")
	sim:step()
	eq(sim.core.phase, "Racing", "the other player keeps playing")
	eq(sim.core.practice, true, "as practice, because they are alone")
	eq(sim:countNotes(B, "NowPractice"), 1, "told once")
	sim:goToGift(B, index)
	expect(sim:grab(B, index), "the returned present can be taken by someone else")
	sim:checkInvariants()
	sim:leave(B)
	sim:step()
	eq(sim.core.phase, "Waiting", "empty server waits")
	eq(sim.core.gifts[1][index].owner, nil, "all presents reset")
end)

-- Abuse -----------------------------------------------------------------------------

test("grab distance and region checks", function()
	local sim = twoPlayerRace()
	local a = sim:player(A)
	local index = sim:outGift(1)
	-- from the workshop: far too far
	local ok, why = sim:grab(A, index)
	eq(ok, false, "cannot grab from the village")
	eq(why, "TooFar", "reason")
	-- a present from a different level, standing right on it
	local later = sim:outGift(2)
	sim:put(A, sim:giftWorld(2, later))
	sim:advance(0.1)
	ok, why = sim:grab(A, later, 2)
	eq(ok, false, "wrong level refused")
	eq(why, "WrongRegion", "reason")
	-- a place where no present is out
	local hidden = nil
	for i, gift in ipairs(sim.core.gifts[1]) do
		if not gift.out then
			hidden = i
			break
		end
	end
	sim:put(A, sim:giftWorld(1, hidden))
	sim:advance(0.1)
	ok, why = sim:grab(A, hidden)
	eq(ok, false, "no present there right now")
	eq(why, "NoSuchPresent", "reason")
	ok, why = sim:grab(A, 99)
	eq(ok, false, "unknown present refused")
	eq(why, "NoSuchPresent", "reason")
	-- while the game is moving you
	sim.core:_teleport(a, sim.layout.bases[a.slot].home, sim.now)
	ok, why = sim.core:requestGrab(A, 1, index, sim:giftWorld(1, index), sim.now)
	eq(ok, false, "cannot act while being moved")
	eq(why, "Travelling", "reason")
	eq(a.gift, nil, "nothing taken")
	sim:checkInvariants()
end)

test("teleporting to the village is rejected and penalised", function()
	local sim = twoPlayerRace()
	local a = sim:player(A)
	local index = sim:outGift(1, "red")
	sim:goToGift(A, index)
	expect(sim:grab(A, index))
	sim:step()
	-- a cheater moves ~100 studs in one frame, into the village
	sim:put(A, sim.layout.regions[1].camp(a.slot))
	sim:step()
	eq(a.secured, false, "teleport did not secure the present")
	eq(a.gift, nil, "present taken away")
	eq(a.lives, 2, "counts as a catch")
	eq(sim.core.gifts[1][index].owner, nil, "present back in the region")
	eq(a.lastCatchCause, "MovedTooFast", "cause")
	sim:checkInvariants()
end)

test("roaming is free without a present; leaving the region with one is a catch", function()
	local sim = twoPlayerRace()
	local a = sim:player(A)
	-- wander through somebody else's region with nothing in hand
	local far = sim.layout.regions[4].toWorld(0, 0, -60)
	local before = sim.teleports[A]
	sim:put(A, { x = far.x, z = far.z })
	sim:advance(1)
	eq(a.lives, 3, "no penalty for exploring")
	eq(sim.teleports[A], before, "and nobody moves you")
	eq(sim.core:objective(A), "GoToRegion", "the hint still points at your own region")
	-- take a present and carry it out over the side of the region
	local index = carry(sim, A)
	local region = sim.layout.regions[1]
	local pos = sim.pos[A]
	local lx, lz = region.toLocal(pos.x, pos.z)
	local outside = region.toWorld(region.halfWidth(lz) + 40, 0, lz)
	local result = sim:walk(A, outside, a.speed, 60)
	eq(result, "teleported", "returned")
	eq(a.lives, 2, "penalty when leaving with a present")
	eq(a.lastCatchCause, "LeftRegion", "cause")
	eq(sim.core.gifts[1][index].owner, nil, "the present went back")
	sim:checkInvariants()
end)

test("normal running, a Zoom and a lag spike do not trip the movement check", function()
	local sim = twoPlayerRace({ tame = true }) -- (about the movement check: the reindeer must not decide it)
	local a = sim:player(A)
	a.powers.Zoom = 3
	a.powers.Dash = 3
	local index = sim:outGift(1, "red")
	sim:goToGift(A, index)
	expect(sim:grab(A, index))
	expect(sim:power(A, "Zoom"))
	expect(sim:power(A, "Dash"))
	local region = sim.layout.regions[1]
	for i = 1, 60 do
		local dt = (i % 7 == 0) and 0.12 or 1 / 60
		local speed = sim.core:desiredSpeed(A, sim.now)
		local pos = sim.pos[A]
		local lx, lz = region.toLocal(pos.x, pos.z)
		local world = region.toWorld(lx, 0, lz + speed * dt) -- towards the village
		sim.pos[A] = { x = world.x, y = pos.y, z = world.z }
		sim:step(dt)
	end
	expect(a.gift ~= nil, "still carrying after running normally with powers")
	eq(a.lives, 3, "no penalty")
	if not a.secured then
		-- 1.5 second freeze followed by a catch-up jump sideways
		sim:advance(1.5)
		local pos = sim.pos[A]
		local lx, lz = region.toLocal(pos.x, pos.z)
		-- (sideways, away from the reindeer, and not out of the territory)
		local deer = sim.core.deer[1]
		local side = lx >= deer.x and 1 or -1
		if not region.inside(lx + side * a.speed * 1.5, lz, -6) then
			side = -side
		end
		local world = region.toWorld(lx + side * a.speed * 1.5, 0, lz)
		sim.pos[A] = { x = world.x, y = pos.y, z = world.z }
		sim:step()
		expect(a.gift ~= nil, "lag catch-up is tolerated (" .. tostring(a.lastCatchCause) .. ")")
		eq(a.lives, 3, "no penalty")
	end
end)

-- Toys and powers ------------------------------------------------------------------------

test("toy list: thirty or more toys, every rarity filled, chances add up, every toy has a picture", function()
	local sim = TestKit.newSim({})
	local config = sim.config
	expect(#config.TOYS >= 30, "at least thirty toys")
	eq(#config.RARITY_ORDER, 5, "five rarities")
	local total = 0
	local perRarity = {}
	local keys = {}
	for _, toy in ipairs(config.TOYS) do
		expect(not keys[toy.key], "toy keys are unique: " .. toy.key)
		keys[toy.key] = true
		expect(config.RARITIES[toy.rarity] ~= nil, toy.key .. " has a known rarity")
		perRarity[toy.rarity] = (perRarity[toy.rarity] or 0) + 1
		expect(#toy.gives >= 1, toy.key .. " gives something")
		for _, give in ipairs(toy.gives) do
			expect(config.POWERS[give[1]] ~= nil, toy.key .. " gives a known power")
			expect(give[2] >= 1, toy.key .. " gives at least one point")
		end
		expect(ToyModels.has(toy.key), toy.key .. " has its own picture")
	end
	for _, name in ipairs(config.RARITY_ORDER) do
		total = total + config.RARITIES[name].chance
		expect((perRarity[name] or 0) >= 1, "rarity " .. name .. " has at least one toy")
	end
	near(total, 1, "chances add up to one")
	for tier, chances in pairs(config.TIER_CHANCES) do
		local sum = 0
		for _, name in ipairs(config.RARITY_ORDER) do
			sum = sum + (chances[name] or 0)
		end
		near(sum, 1, tier .. " present chances add up to one")
	end
	for _, name in ipairs(config.RARITY_ORDER) do
		near(config.TIER_CHANCES.green[name], config.RARITIES[name].chance, "ordinary presents use the listed chance for " .. name)
	end
	for _, name in ipairs(config.POWER_ORDER) do
		expect(config.POWERS[name] ~= nil and #config.POWERS[name].levels >= 1, "power " .. name .. " is defined")
	end
end)

test("every toy model can be built", function()
	local sim = TestKit.newSim({})
	local holder = Instance.new("Folder")
	for _, toy in ipairs(sim.config.TOYS) do
		local ok, model = pcall(ToyModels.build, holder, toy.key, CFrame.new(0, 0, 0), 1)
		expect(ok, toy.key .. " builds: " .. tostring(model))
		expect(#model:GetChildren() >= 3, toy.key .. " is more than a block")
	end
	holder:Destroy()
end)

test("rarity rolls pick the listed rarities; red and gold presents are luckier", function()
	local function openWith(roll, tier)
		local sim = twoPlayerRace({ tame = true, rolls = { roll, 0 } })
		local a = sim:player(A)
		local index = sim:outGift(1, tier or "green")
		expect(sim:completeLevel(A, index))
		return sim, a, sim:lastNote(A, "ToyFound")
	end
	local sim, a, note = openWith(0.10)
	eq(note.rarity, "Common", "common")
	eq(a.toys[1], "Train", "first common toy")
	eq(note.isNew, true, "new to this player")
	eq(note.gains[1].power, "Zoom", "the screen is told what it gives")
	eq(note.gains[1].level, 1, "and the new level")
	eq(sim.stats[A .. ":Toy:Train"], 1, "collection stat")
	_, a, note = openWith(0.60)
	eq(note.rarity, "Rare", "rare")
	eq(a.toys[1], "SnowGlobe", "first rare toy")
	_, a, note = openWith(0.90)
	eq(note.rarity, "Epic", "epic")
	eq(a.toys[1], "Sleigh", "first epic toy")
	_, _, note = openWith(0.97)
	eq(note.rarity, "Legendary", "legendary")
	_, _, note = openWith(0.995)
	eq(note.rarity, "Mythic", "mythic")
	-- the same roll in a gold present is a better toy
	_, _, note = openWith(0.30, "gold")
	eq(note.rarity, "Rare", "gold: 0.30 is already Rare")
	_, _, note = openWith(0, "gold")
	eq(note.rarity, "Rare", "gold: the unluckiest roll there is still gives a Rare toy")
	eq(sim.config.TIER_CHANCES.gold.Common, 0, "a golden present never holds a Common toy")
	for _, tier in ipairs({ "red", "gold" }) do
		local better = sim.config.TIER_CHANCES[tier]
		local plain = sim.config.TIER_CHANCES.green
		expect(better.Epic + better.Legendary + better.Mythic > (plain.Epic + plain.Legendary + plain.Mythic) * 1.4, tier .. " presents are clearly luckier than green ones")
	end
	expect(sim.config.TIER_CHANCES.gold.Epic + sim.config.TIER_CHANCES.gold.Legendary + sim.config.TIER_CHANCES.gold.Mythic >= 0.45, "about every second golden present holds an Epic toy or better")
	eq(note.tier, "gold", "tier reported")
	_, _, note = openWith(0.50, "red")
	eq(note.rarity, "Rare", "red: 0.50 is already Rare")
end)

test("duplicate protection: toys you have not found this visit come first, across races", function()
	local sim = twoPlayerRace({ tame = true }) -- every roll is 0: always Common, always the first fresh one
	local seen = {}
	local levels = #sim.config.LEVELS
	for _ = 1, levels do
		expect(sim:completeLevel(A))
		local note = sim:lastNote(A, "ToyFound")
		expect(not seen[note.toy], "no repeat while there are new toys: " .. note.toy)
		eq(note.isNew, true, "marked as new")
		seen[note.toy] = true
	end
	eq(sim.core.phase, "Results", "race over")
	sim:advance(sim.config.RESULTS_SECONDS + sim.config.COUNTDOWN_SECONDS + 1)
	eq(sim.core.phase, "Racing", "second race")
	eq(#sim:player(A).toys, 0, "the toys themselves do not carry over")
	local commons = 0
	for _, toy in ipairs(sim.config.TOYS) do
		if toy.rarity == "Common" then
			commons = commons + 1
		end
	end
	local fresh, repeats = 0, 0
	for _ = 1, levels do
		expect(sim:completeLevel(A))
		local note = sim:lastNote(A, "ToyFound")
		if seen[note.toy] then
			repeats = repeats + 1
			eq(note.isNew, false, "a repeat is marked as one")
		else
			fresh = fresh + 1
			seen[note.toy] = true
		end
	end
	eq(fresh, math.min(levels, commons - levels), "the second race still brings new toys first")
	eq(repeats, levels - fresh, "repeats only when every toy of that rarity has been found")
end)

test("duplicate protection is per player", function()
	local sim = twoPlayerRace({ tame = true })
	expect(sim:completeLevel(A))
	expect(sim:completeLevel(A))
	expect(sim:completeLevel(B))
	eq(sim:player(A).toys[2], "Teddy", "A's second toy is a new one")
	eq(sim:lastNote(B, "ToyFound").toy, "Train", "B starts from the beginning")
end)

test("a toy that cannot make anything stronger gives back a heart instead", function()
	local sim = twoPlayerRace({ tame = true })
	local a = sim:player(A)
	a.powers.Zoom = 99 -- already as strong as it gets
	forceCatch(sim, A)
	eq(a.lives, 2, "one heart lost")
	expect(sim:completeLevel(A)) -- roll 0 -> Train -> Zoom
	local note = sim:lastNote(A, "ToyFound")
	eq(note.toy, "Train", "the toy")
	eq(#note.gains, 0, "nothing got stronger")
	eq(note.heart, true, "so it gives a heart")
	eq(a.lives, 3, "heart restored")
	expect(sim:completeLevel(A)) -- Teddy: improves the head start, lives already full
	eq(a.lives, 3, "never more than three hearts")
	sim:checkInvariants()
end)

test("passive powers: Swift and Head Start are capped, Trail Boots only help when not carrying", function()
	local sim = twoPlayerRace({ tame = true })
	local a = sim:player(A)
	local config = sim.config
	local core = sim.core
	eq(core:desiredSpeed(A, sim.now), config.TRAVEL_SPEED, "racers travel quickly with nothing in hand")
	a.powers.Swift = 2
	a.powers.HeadStart = 1
	a.powers.Trail = 1
	core:_applyStats(a)
	near(a.speed, config.BASE_SPEED + 0.5, "swift two")
	near(a.grace, config.BASE_GRACE + 0.25, "head start one")
	near(core:desiredSpeed(A, sim.now), config.TRAVEL_SPEED + 2, "trail boots while not carrying")
	carry(sim, A, "green")
	sim:step()
	near(core:desiredSpeed(A, sim.now), a.speed * a.ground, "carrying: running speed only")
	a.powers.Swift = 50
	a.powers.HeadStart = 50
	a.powers.Trail = 50
	core:_applyStats(a)
	near(a.speed, config.MAX_SPEED, "speed is capped")
	near(a.grace, config.MAX_GRACE, "head start is capped")
	sim:checkInvariants()
end)

test("button powers: Zoom and Dash speed you up briefly, then need a rest; unknown or missing powers are refused", function()
	local sim = twoPlayerRace({ tame = true })
	local a = sim:player(A)
	local core = sim.core
	local ok, why = sim:power(A, "Zoom")
	eq(ok, false, "no toy, no power")
	eq(why, "PowerNotFound", "reason")
	ok, why = sim:power(A, "Swift")
	eq(why, "NoSuchPower", "passive powers have no button")
	ok, why = sim:power(A, "Nonsense")
	eq(why, "NoSuchPower", "unknown power")
	ok, why = sim:power(A, { 1, 2 })
	eq(why, "NoSuchPower", "rubbish from a client is refused")
	a.powers.Zoom = 1
	a.powers.Dash = 1
	local base = core:desiredSpeed(A, sim.now)
	local zoom = sim.config.POWERS.Zoom.levels[1]
	expect(sim:power(A, "Zoom"), "zoom works")
	near(core:desiredSpeed(A, sim.now), base + zoom.speed, "faster")
	eq(sim:countNotes(A, "PowerUsed"), 1, "the screen is told")
	ok, why = sim:power(A, "Zoom")
	eq(ok, false, "not twice in a row")
	eq(why, "PowerResting", "reason")
	sim:advance(zoom.seconds + 0.1)
	near(core:desiredSpeed(A, sim.now), base, "back to normal")
	sim:advance(zoom.cooldown - zoom.seconds)
	expect(sim:power(A, "Zoom"), "works again after its rest")
	local dash = sim.config.POWERS.Dash.levels[1]
	expect(sim:power(A, "Dash"), "dash works")
	near(core:desiredSpeed(A, sim.now), base + zoom.speed + dash.speed, "both at once add up")
	sim:advance(dash.seconds + 0.05)
	near(core:desiredSpeed(A, sim.now), base + zoom.speed, "the dash is short")
	eq(sim:player(B).speed, sim.config.BASE_SPEED, "nobody else is affected")
	eq(core:desiredSpeed(B, sim.now), base, "nobody else is affected")
end)

test("Decoy: the reindeer goes for the decoy and is confused; Snow Flurry slows only your reindeer", function()
	local sim = twoPlayerRace({})
	local a = sim:player(A)
	local core = sim.core
	a.powers.Decoy = 3
	a.powers.Freeze = 1
	local ok, why = sim:power(A, "Decoy")
	eq(ok, false, "a decoy needs something chasing you")
	eq(why, "NothingChasing", "reason")
	ok, why = sim:power(A, "Freeze")
	eq(ok, false, "no flurry at a sleeping reindeer")
	eq(why, "ReindeerAsleep", "reason")
	eq(a.cooldowns.Decoy, nil, "a refused power does not start its rest")
	local index = sim:outGift(1, "gold")
	sim:goToGift(A, index)
	expect(sim:grab(A, index))
	local deer = core.deer[1]
	local region = sim.layout.regions[1]
	sim:advance(a.grace + sim.config.LEVELS[1].yawn + 0.2)
	eq(deer.mode, "chase", "chasing")
	expect(sim:power(A, "Decoy"), "decoy dropped")
	expect(a.decoy ~= nil, "there is a decoy")
	local decoyX, decoyZ = a.decoy.x, a.decoy.z
	-- step well aside; the reindeer goes to the decoy, not to the player
	local pos = sim.pos[A]
	local lx, lz = region.toLocal(pos.x, pos.z)
	local aside = region.toWorld(lx + 16, 0, lz + 8)
	local closest = math.huge
	sim:walk(A, aside, a.speed, 8, function()
		closest = math.min(closest, hypot(deer.x - decoyX, deer.z - decoyZ))
		return sim:countNotes(A, "DecoyPopped") > 0
	end)
	eq(sim:countNotes(A, "DecoyPopped"), 1, "the reindeer reached the decoy and popped it (closest " .. math.floor(closest) .. ")")
	eq(deer.mode, "recover", "and stands confused")
	eq(a.lives, 3, "the player was not caught meanwhile")
	expect(sim:power(A, "Freeze"), "flurry thrown")
	expect(deer.slowUntil > sim.now, "the reindeer is slowed")
	eq(deer.slowFactor, sim.config.POWERS.Freeze.levels[1].factor, "by the listed amount")
	eq(core.deer[2].slowUntil, 0, "other reindeer are not touched")
	eq(sim:player(B).lives, 3, "other players are not touched")
end)

test("Lucky Shield blocks one catch by itself and comes back when a present is opened", function()
	local sim = twoPlayerRace({ tame = true })
	local a = sim:player(A)
	a.powers.Shield = 1
	a.shield = 1
	forceCatch(sim, A)
	eq(a.lives, 3, "the shield took the hit")
	expect(a.gift ~= nil, "still carrying")
	eq(a.shield, 0, "shield used up")
	eq(a.sparks, sim.config.MAGIC_PER_PRESENT - 1, "and one magic spark with it")
	eq(sim:countNotes(A, "ShieldSaved"), 1, "told")
	-- get the present home and open it: the shield is back
	sim:walk(A, { x = 0, z = 0 }, a.speed, 90, function()
		return a.secured
	end)
	expect(a.secured, "home")
	sim:put(A, sim.layout.bases[a.slot].chest)
	sim:advance(0.1)
	expect(sim:open(A))
	eq(a.shield, 1, "shield restored by opening a present")
	-- the shield is magic too: with no spark left for this present it cannot help
	a.powers.Zoom, a.powers.Dash = 1, 1
	carry(sim, A, "green")
	expect(sim:power(A, "Zoom") and sim:power(A, "Dash"), "both sparks spent on buttons")
	eq(a.sparks, 0, "no sparks left")
	eq(a.shield, 1, "the shield is charged")
	local region = sim.layout.regions[a.level]
	local deer = sim.core.deer[a.level]
	for _ = 1, 300 do
		local lx, lz = region.toLocal(sim.pos[A].x, sim.pos[A].z)
		deer.x, deer.z = lx, lz - 1
		sim:step()
		if a.lives < 3 then
			break
		end
	end
	eq(a.lives, 2, "caught: a shield needs a spark")
	eq(a.shield, 1, "and it is kept for another present")
	sim:advance(0.6)
	-- without a shield left, the next catch counts
	a.shield = 0
	forceCatch(sim, A)
	eq(a.lives, 1, "caught")
	sim:checkInvariants()
end)

test("deep snow slows players and smooth ice speeds them up", function()
	local sim = twoPlayerRace({ tame = true })
	local a = sim:player(A)
	local config = sim.config
	local drift, slide = nil, nil
	for level, region in ipairs(sim.layout.regions) do
		if not drift and region.drifts[1] then
			drift = { level = level, spot = region.drifts[1] }
		end
		if not slide and region.slides[1] then
			slide = { level = level, spot = region.slides[1] }
		end
	end
	expect(drift ~= nil and slide ~= nil, "the world has both")
	local world = sim.layout.regions[drift.level].toWorld(drift.spot.x, 0, drift.spot.z)
	sim:put(A, world)
	sim:advance(0.1)
	near(sim.core:desiredSpeed(A, sim.now), config.TRAVEL_SPEED * config.DRIFT_FACTOR, "slower in deep snow")
	world = sim.layout.regions[slide.level].toWorld(slide.spot.x, 0, slide.spot.z)
	sim:put(A, world)
	sim:advance(0.1)
	near(sim.core:desiredSpeed(A, sim.now), config.TRAVEL_SPEED * config.SLIDE_FACTOR, "faster on ice")
	sim:put(A, sim.layout.bases[a.slot].home)
	sim:advance(0.1)
	near(sim.core:desiredSpeed(A, sim.now), config.TRAVEL_SPEED, "normal in the village")
end)

-- Progression / winning ---------------------------------------------------------------

test("first player to finish the final level wins exactly once; rematch resets everything", function()
	local sim = twoPlayerRace({ tame = true })
	local a, b = sim:player(A), sim:player(B)
	local levels = #sim.config.LEVELS
	eq(levels, 9, "nine levels")
	eq(sim.config.LEVELS[levels].name, "Beacon", "and the last of them is Beacon's")
	expect(sim:completeLevel(B), "B gets one level")
	forceCatch(sim, B)
	for i = 1, levels do
		eq(a.level, i, "A is on level " .. i)
		expect(sim:completeLevel(A))
		sim:checkInvariants()
	end
	eq(sim.core.phase, "Results", "results")
	eq(sim.core.winnerId, A, "A wins")
	eq(a.completed, levels, "all levels completed")
	eq(sim:countNotes(A, "RaceOver"), 1, "one result message for A")
	eq(sim:countNotes(B, "RaceOver"), 1, "one result message for B")
	eq(sim.stats[A .. ":Wins"], 1, "one win recorded")
	eq(sim.stats[B .. ":Wins"], nil, "loser has no win")
	eq(sim.stats[A .. ":Finishes"], 1, "finishing all levels counted for the Toy Book")
	eq(sim.stats[A .. ":CleanFinishes"], 1, "and counted as never caught")
	eq(sim.stats[B .. ":Finishes"], nil, "not for the other racer")
	eq(sim.core.standings[1].id, A, "standings: winner first")
	eq(sim.core.standings[2].id, B, "standings: second")
	eq(sim.core.standings[2].completed, 1, "standings: progress shown")
	local index = sim:outGift(2)
	sim:put(B, sim:giftWorld(2, index))
	local ok = sim:grab(B, index)
	eq(ok, false, "no actions during results")
	ok = sim:open(A)
	eq(ok, false, "cannot open again")
	eq(sim.stats[A .. ":Wins"], 1, "still one win")
	sim:advance(sim.config.RESULTS_SECONDS + 0.2)
	eq(sim.core.phase, "Countdown", "countdown to rematch")
	for _, p in ipairs({ a, b }) do
		eq(p.level, 1, "level reset")
		eq(p.lives, 3, "lives reset")
		eq(p.speed, sim.config.BASE_SPEED, "speed reset")
		eq(p.grace, sim.config.BASE_GRACE, "grace reset")
		eq(#p.toys, 0, "toys reset")
		eq(next(p.powers), nil, "powers reset")
		eq(p.shield, 0, "shield reset")
		eq(p.completed, 0, "completed reset")
		eq(p.gift, nil, "no present")
	end
	sim:advance(sim.config.COUNTDOWN_SECONDS + 0.5)
	eq(sim.core.phase, "Racing", "rematch running")
	eq(sim.core.roundId, 2, "second round")
	eq(sim.core.winnerId, nil, "no winner yet")
	sim:checkInvariants()
end)

-- These tests are about how fast a PLAYER moves: the reindeer hardly move at all.
local function nearlyStill(config)
	for _, level in ipairs(config.LEVELS) do
		level.speed = 0.02
		level.gallop = 0.02
	end
end

-- Walk to a place at exactly the speed the rules allow at each moment.
local function walkHonestly(sim, id, goal)
	local deadline = sim.now + 60
	while sim.now < deadline do
		local pos = sim.pos[id]
		local dx, dz = goal.x - pos.x, goal.z - pos.z
		local d = math.sqrt(dx * dx + dz * dz)
		if d < 0.05 then
			return
		end
		local stepLength = math.min(d, sim.core:desiredSpeed(id, sim.now) * sim.dt)
		sim.pos[id] = { x = pos.x + dx / d * stepLength, y = pos.y, z = pos.z + dz / d * stepLength }
		sim:step(sim.dt)
	end
end

-- Walk up and down a straight line near the mouth of a region for `seconds`,
-- at `factor` times whatever speed the rules allow at that moment. Stops at a
-- catch or when the game moves the player. Returns catches, times moved.
local function paceUpAndDown(sim, id, factor, seconds, farZ, x)
	local p = sim:player(id)
	local region = sim.layout.regions[p.level]
	local startTeleports, catches = sim.teleports[id] or 0, p.catches
	local near, far = region.toWorld(x or 0, 0, -15), region.toWorld(x or 0, 0, farZ or -85)
	local goal = far
	local deadline = sim.now + seconds
	while sim.now < deadline and p.catches == catches and (sim.teleports[id] or 0) == startTeleports do
		local pos = sim.pos[id]
		local dx, dz = goal.x - pos.x, goal.z - pos.z
		local d = math.sqrt(dx * dx + dz * dz)
		if d < 0.05 then
			goal = goal == far and near or far
		else
			local stepLength = math.min(d, sim.core:desiredSpeed(id, sim.now) * factor * sim.dt)
			sim.pos[id] = { x = pos.x + dx / d * stepLength, y = pos.y, z = pos.z + dz / d * stepLength }
			sim:step(sim.dt)
		end
	end
	return p.catches - catches, (sim.teleports[id] or 0) - startTeleports
end

test("running faster than your legs allow is noticed within seconds, with or without a present", function()
	local sim = TestKit.newSim({ tame = true, override = nearlyStill })
	sim:join(A, "Ann")
	sim:join(B, "Bob")
	sim:startRace()
	local a, b = sim:player(A), sim:player(B)
	local region = sim.layout.regions[1]
	local FAST = 1.4 -- inside the allowance for lumpy connections, which alone would let it pass for ever

	-- nothing in hand: the honest travelling speed, for a long time
	sim:put(A, region.toWorld(0, 0, -15))
	sim:advance(0.2)
	local caught, moved = paceUpAndDown(sim, A, 1, 40)
	eq(moved, 0, "an honest walker is never put back")
	eq(caught, 0, "and never caught")
	local honest = sim.core:desiredSpeed(A, sim.now)
	expect(honest * FAST < honest * sim.config.MOVE_SPEED_TOLERANCE + sim.config.MOVE_SPEED_SLACK, "this speed is inside the short allowance")
	local started = sim.now
	caught, moved = paceUpAndDown(sim, A, FAST, 40)
	expect(moved >= 1, "a walker going too fast is put back")
	-- (an honest walk saves up to 50 studs of allowance, and turning round on this short line hides a little more)
	expect(sim.now - started <= 20, "within 20 seconds, even with everything an honest walk had saved up: " .. tostring(sim.now - started))
	eq(caught, 0, "with nothing in hand that costs no heart")
	eq(a.lives, sim.config.LIVES, "hearts untouched")

	-- carrying: the honest speed is fine for as long as you like
	local index = sim:outGift(1)
	sim:put(B, sim:giftWorld(1, index))
	sim:advance(0.2)
	expect(sim:grab(B, index), "B grabs")
	caught = paceUpAndDown(sim, B, 1, 30)
	eq(caught, 0, "an honest carrier is not caught (cause: " .. tostring(b.lastCatchCause) .. ")")
	expect(b.gift ~= nil, "and still has the present")
	honest = sim.core:desiredSpeed(B, sim.now)
	expect(honest * FAST < honest * sim.config.MOVE_SPEED_TOLERANCE + sim.config.MOVE_SPEED_SLACK, "this speed is inside the short allowance")
	-- (one long straight run from the near end: turning round inside one of the
	-- half-second pieces the check measures in would hide a little of the ground covered)
	-- (to one side: the presents are round the reindeer now, and this is not about her)
	walkHonestly(sim, B, region.toWorld(40, 0, -15))
	eq(b.catches, 0, "still not caught")
	started = sim.now
	caught = paceUpAndDown(sim, B, FAST, 40, -(region.depth - 15), 40)
	eq(caught, 1, "a carrier going too fast is caught")
	expect(sim.now - started <= 9, "within 9 seconds, even with everything an honest run had saved up: " .. tostring(sim.now - started))
	eq(b.lastCatchCause, "MovedTooFast", "for moving too fast")
	eq(b.gift, nil, "and loses the present")
	sim:checkInvariants()
end)

test("standing still before a grab does not buy a faster run home", function()
	local sim = TestKit.newSim({ tame = true, override = nearlyStill })
	sim:join(A, "Ann")
	sim:startRace()
	local a = sim:player(A)
	local region = sim.layout.regions[1]
	local index = sim:outGift(1)
	sim:put(A, sim:giftWorld(1, index))
	sim:advance(20) -- a long wait beside the present
	expect(sim:grab(A, index), "grab")
	local catches = a.catches
	local startAt = sim.now
	-- then off at one and a half times the carrying speed, along the middle of
	-- the region (towards whichever end of the test line is further away)
	local gift = sim:giftWorld(1, index)
	local near, far = region.toWorld(0, 0, -15), region.toWorld(0, 0, -85)
	local function away(spot)
		return math.sqrt((spot.x - gift.x) ^ 2 + (spot.z - gift.z) ^ 2)
	end
	local goal = away(near) > away(far) and near or far
	expect(away(goal) >= 35, "room to run")
	local speed = sim.core:desiredSpeed(A, sim.now) * 1.5
	sim:walk(A, goal, speed, 30, function()
		return a.catches > catches or a.secured
	end)
	eq(a.catches, catches + 1, "caught on the way")
	eq(a.lastCatchCause, "MovedTooFast", "for moving too fast")
	expect(sim.now - startAt <= 4, "within 4 seconds of the grab: " .. tostring(sim.now - startAt))
end)

test("a connection that delivers steps in lumps is not mistaken for running too fast", function()
	local sim = TestKit.newSim({ tame = true, override = nearlyStill })
	sim:join(A, "Ann")
	sim:startRace()
	local a = sim:player(A)
	local region = sim.layout.regions[1]
	local index = sim:outGift(1)
	sim:put(A, sim:giftWorld(1, index))
	sim:advance(0.2)
	expect(sim:grab(A, index), "grab")
	walkHonestly(sim, A, region.toWorld(0, 0, -20))
	local catches = a.catches
	sim:advance(3) -- standing still, so the allowance for lumps is full again
	-- 45 seconds of honest running up and down, but the server hears nothing for
	-- 1.2 seconds at a time and then gets all of it at once
	local travelled = 0
	for _ = 1, 36 do
		local speed = sim.core:desiredSpeed(A, sim.now)
		sim:advance(1.2)
		travelled = travelled + speed * 1.2
		local along = travelled % 100 -- 50 studs out, 50 back
		local z = -20 - (along <= 50 and along or 100 - along)
		sim:hack(A, region.toWorld(0, 0, z))
		sim:advance(0.05)
	end
	eq(a.catches, catches, "no catch for a lumpy connection")
	expect(a.gift ~= nil, "still carrying the present")
	sim:checkInvariants()
end)

test("a speed boost that has just ended does not count against a slow connection", function()
	local sim = TestKit.newSim({ tame = true, override = nearlyStill })
	sim:join(A, "Ann")
	sim:startRace()
	local a = sim:player(A)
	local region = sim.layout.regions[1]
	a.powers.Zoom = 3
	local index = sim:outGift(1)
	sim:put(A, sim:giftWorld(1, index))
	sim:advance(0.2)
	expect(sim:grab(A, index), "grab")
	walkHonestly(sim, A, region.toWorld(0, 0, -20))
	local catches = a.catches
	for step = 15, 85 do
		eq(region.groundFactor(0, -step), 1, "plain ground along the test line")
	end
	local z = -20
	local direction = -1
	local function run(seconds, speedNow)
		local stop = sim.now + seconds
		while sim.now < stop do
			z = z + direction * speedNow() * sim.dt
			if z < -85 then
				direction = 1
			elseif z > -15 then
				direction = -1
			end
			sim:hack(A, region.toWorld(0, 0, z))
			sim:step(sim.dt)
		end
	end
	local function allowed()
		return sim.core:desiredSpeed(A, sim.now)
	end
	run(9, allowed) -- nine seconds of honest running: nothing but running is in the count now
	expect(sim:power(A, "Zoom"), "Zoom")
	local boosted = allowed()
	local seconds = sim.config.POWERS.Zoom.levels[3].seconds
	-- this device hears about everything half a second late: the Zoom starts late and ends late
	run(0.5, function()
		return boosted - a.zoomSpeed
	end)
	run(seconds, function()
		return boosted
	end)
	run(8, allowed)
	eq(a.catches, catches, "a device half a second behind is not caught for finishing its Zoom late")
	expect(a.gift ~= nil, "still carrying")
	sim:checkInvariants()
end)

test("a connection that freezes for a couple of seconds while running is not punished, then or later", function()
	local sim = TestKit.newSim({ tame = true, override = nearlyStill })
	sim:join(A, "Ann")
	sim:startRace()
	local a = sim:player(A)
	local region = sim.layout.regions[1]
	local index = sim:outGift(1)
	sim:put(A, sim:giftWorld(1, index))
	sim:advance(0.2)
	expect(sim:grab(A, index), "grab")
	walkHonestly(sim, A, region.toWorld(0, 0, -20))
	local catches = a.catches
	-- honest running up and down a line; z is where the player really is
	local z, direction = -20, -1
	local function run(seconds, heard)
		local stop = sim.now + seconds
		while sim.now < stop do
			z = z + direction * sim.core:desiredSpeed(A, sim.now) * sim.dt
			if z < -85 then
				direction = 1
			elseif z > -15 then
				direction = -1
			end
			if heard then
				sim:hack(A, region.toWorld(0, 0, z))
			end
			sim:step(sim.dt)
		end
	end
	for _, freeze in ipairs({ 1.5, 1.8, 2, 2.2 }) do
		run(1.3, true)
		run(freeze, false) -- the server hears nothing ...
		run(12, true) -- ... then gets all of it at once, and the player runs on
		eq(a.catches, catches, string.format("no catch after a freeze of %.1f seconds (cause: %s)", freeze, tostring(a.lastCatchCause)))
		expect(a.gift ~= nil, "still carrying")
	end
	sim:checkInvariants()
end)

test("one long step of the server is not held against the players", function()
	local sim = twoPlayerRace({ tame = true, override = nearlyStill })
	local a, b = sim:player(A), sim:player(B)
	local region = sim.layout.regions[1]
	-- A carries, half a second after the grab (nothing saved up); B walks with empty hands
	local index = sim:outGift(1)
	sim:put(A, sim:giftWorld(1, index))
	sim:put(B, region.toWorld(10, 0, -20))
	sim:advance(0.2)
	expect(sim:grab(A, index), "grab")
	local function honestStep(id, seconds)
		local pos = sim.pos[id]
		local goal = region.toWorld(id == A and 0 or 10, 0, -50)
		local dx, dz = goal.x - pos.x, goal.z - pos.z
		local d = math.sqrt(dx * dx + dz * dz)
		local length = math.min(d, sim.core:desiredSpeed(id, sim.now) * seconds)
		sim.pos[id] = { x = pos.x + dx / d * length, y = pos.y, z = pos.z + dz / d * length }
	end
	for _ = 1, 15 do
		honestStep(A, sim.dt)
		honestStep(B, sim.dt)
		sim:step(sim.dt)
	end
	local lives = a.lives
	-- the server stalls for 1.2 seconds; everybody has honestly kept running
	honestStep(A, 1.2)
	honestStep(B, 1.2)
	sim:step(1.2)
	sim:advance(0.5)
	eq(a.lives, lives, "the carrier is not caught (cause: " .. tostring(a.lastCatchCause) .. ")")
	expect(a.gift ~= nil, "and still has the present")
	eq(sim:countNotes(B, "PutBack"), 0, "the walker is not put back")
	eq(sim.core.tooFast.budget + sim.core.tooFast.pace, 0, "neither check fired")
	eq(b.lives, sim.config.LIVES, "nobody lost a heart")
end)

test("jumping to a present or a chest and pressing in the same instant gains nothing", function()
	local sim = twoPlayerRace({ tame = true, override = nearlyStill })
	local a = sim:player(A)
	local config = sim.config
	sim:advance(2.5)
	local index = sim:outGift(1, "green")
	local gift = sim:giftWorld(1, index)
	local length = hypot(gift.x, gift.z)
	local function short(by)
		return { x = gift.x * (length - by) / length, z = gift.z * (length - by) / length }
	end
	-- honestly to 25 studs short of the present, then a jump and a press in one instant
	eq(sim:walk(A, short(25), sim.core:desiredSpeed(A, sim.now), 90), "arrived", "walked most of the way")
	sim:hack(A, short(2))
	local ok, why = sim:grab(A, index)
	eq(ok, false, "the grab is refused")
	eq(why, "TooFar", "reason")
	eq(a.gift, nil, "nothing taken")
	-- the next step sees the jump and charges it like any other movement
	local budget = a.budget
	sim:step()
	expect(a.budget <= budget - 20, "the jump is paid for from the allowance for lag")
	expect(sim:grab(A, index), "and now the present can be taken, from where they have been seen")
	sim.core:_releaseGift(a)
	sim:advance(1)

	-- the last few steps before a press are paid for, not forgiven
	sim:put(A, short(8))
	sim:advance(0.5)
	budget = a.budget
	sim:hack(A, short(3))
	expect(sim:grab(A, index), "a press a few steps on from where they were last seen is fine")
	expect(a.budget <= budget - 4.9, "and those steps are charged")

	-- the same at the chest: home safe, then a jump to the chest and a press
	sim:walk(A, { x = 0, z = 0 }, a.speed, 90, function()
		return a.secured
	end)
	expect(a.secured, "safe in the village")
	sim:advance(0.3)
	local chest = sim.layout.bases[a.slot].chest
	local here = sim.pos[A]
	expect(hypot(here.x - chest.x, here.z - chest.z) > config.INTERACT_RANGE + config.REQUEST_STEP_STUDS, "the chest is a walk away")
	sim:hack(A, { x = chest.x, z = chest.z })
	ok, why = sim:open(A)
	eq(ok, false, "opening is refused")
	eq(why, "TooFar", "reason")
	eq(a.level, 1, "no level gained")
	eq(sim.core:carryState(A), "Secured", "the present is still theirs")
	sim:checkInvariants()
end)

test("a position that is not a number is never accepted", function()
	local sim = twoPlayerRace({ tame = true })
	local a, b = sim:player(A), sim:player(B)
	sim:advance(2.5)
	local nan = 0 / 0
	local index = sim:outGift(1, "green")
	local home = { x = sim.pos[A].x, z = sim.pos[A].z }
	-- with nothing in hand: no grab from "nowhere", and they are put back
	sim:hack(A, { x = nan, z = nan })
	local ok, why = sim:grab(A, index)
	eq(ok, false, "no grab from nowhere")
	eq(why, "TooFar", "reason")
	sim:step()
	eq(sim:countNotes(A, "PutBack"), 1, "put back")
	eq(a.lives, sim.config.LIVES, "no heart lost")
	expect(a.vx == a.vx and a.vz == a.vz, "no bad number is kept")
	near(sim.pos[A].x, home.x, "back where they stood (x)", 1)
	near(sim.pos[A].z, home.z, "back where they stood (z)", 1)
	-- with a present in hand: a catch
	carry(sim, B, "green")
	sim:advance(0.2)
	sim:hack(B, { x = sim.pos[B].x, y = nan, z = sim.pos[B].z })
	sim:step()
	eq(b.gift, nil, "the present is lost")
	eq(b.lastCatchCause, "MovedTooFast", "as for any impossible movement")
	sim:advance(1)
	for level, deer in ipairs(sim.core.deer) do
		expect(deer.x == deer.x and deer.z == deer.z, "reindeer " .. level .. " is somewhere real")
	end
	sim:checkInvariants()
end)

test("resetting with a safe present brings you back where you were; with empty hands, to the camp", function()
	local sim = twoPlayerRace({ tame = true })
	local a = sim:player(A)
	local index = sim:outGift(1)
	sim:goToGift(A, index)
	expect(sim:grabAndRun(A, index), "home safe")
	sim:advance(0.3)
	local where = { x = sim.pos[A].x, z = sim.pos[A].z }
	sim:die(A)
	sim:advance(2)
	sim:respawn(A)
	sim:advance(0.6)
	near(sim.pos[A].x, where.x, "back where they were (x)", 0.5)
	near(sim.pos[A].z, where.z, "back where they were (z)", 0.5)
	eq(sim.core:carryState(A), "Secured", "the present is kept")
	eq(a.level, 1, "a reset opens nothing")
	eq(#a.toys, 0, "and gives nothing")
	local ok = sim:open(A)
	eq(ok, true, "it opens there, in the safe zone, like any other")
	eq(a.level, 2, "one level")
	eq(#a.toys, 1, "one toy")
	-- with nothing in hand a reset brings you to the camp by the way in
	local b = sim:player(B)
	sim:put(B, sim.layout.regions[1].toWorld(0, 0, -40))
	sim:advance(0.5)
	sim:die(B)
	sim:advance(2)
	sim:respawn(B)
	sim:advance(0.6)
	near(sim.pos[B].x, sim.layout.regions[1].camp(b.slot).x, "empty hands: at the camp", 0.5)
	sim:checkInvariants()
end)

test("a Zoom or Dash still running at the grab uses a spark for that present", function()
	local sim = twoPlayerRace({ tame = true })
	local a = sim:player(A)
	a.powers.Zoom, a.powers.Dash = 3, 3
	local index = sim:outGift(1, "green")
	sim:goToGift(A, index)
	expect(sim:power(A, "Zoom"), "Zoom, hands empty")
	expect(sim:power(A, "Dash"), "Dash, hands empty")
	eq(a.sparks, 2, "free with nothing in hand")
	expect(sim:grab(A, index), "grab at once")
	eq(a.sparks, 0, "both were presses for this present")
	expect(sim.now < a.zoomUntil, "the Zoom carries on")
	local ok, why = sim:power(A, "Zoom")
	eq(ok, false, "nothing more for this present")
	-- one that has run out by the grab costs nothing
	sim.core:_releaseGift(a)
	a.cooldowns = {}
	sim:advance(1)
	sim:goToGift(A, index)
	expect(sim:power(A, "Zoom"), "Zoom again")
	sim:advance(sim.config.POWERS.Zoom.levels[3].seconds + 0.1)
	expect(sim:grab(A, index), "grab after it ended")
	eq(a.sparks, 2, "two sparks")
	sim:checkInvariants()
end)

test("a client that will not go where the game puts it gets a new character, never a free pass", function()
	local sim = twoPlayerRace({ tame = true })
	local a = sim:player(A)
	local config = sim.config
	local index = sim:outGift(1)
	sim:goToGift(A, index)
	expect(sim:grab(A, index), "grab")
	local stay = { x = sim.pos[A].x, z = sim.pos[A].z }
	-- caught: the game sends them home, but this client stays beside the presents
	local lives = a.lives
	local deer = sim.core.deer[1]
	local region = sim.layout.regions[1]
	for _ = 1, 300 do
		local lx, lz = region.toLocal(stay.x, stay.z)
		deer.x, deer.z = lx, lz - 1
		sim:hack(A, stay)
		sim:step()
		if a.lives ~= lives then
			break
		end
	end
	eq(a.lives, lives - 1, "caught")
	for _ = 1, math.ceil((config.TELEPORT_RETRY_SECONDS * (config.TELEPORT_MAX_TRIES + 3)) / sim.dt) do
		sim:hack(A, stay)
		sim:step()
		expect(a.pending ~= nil, "still travelling for as long as they refuse")
	end
	expect((sim.respawns[A] or 0) >= 1, "the server made a new character")
	sim:hack(A, stay)
	local ok, why = sim:grab(A, sim:outGift(1))
	eq(ok, false, "no grab while refusing")
	eq(why, "Travelling", "reason")
	-- once they let themselves be moved, everything works again
	sim:advance(config.TELEPORT_RETRY_SECONDS + config.TELEPORT_SETTLE_SECONDS + 0.3)
	eq(a.pending, nil, "at the camp and free to go")
	near(sim.pos[A].x, sim.layout.regions[1].camp(a.slot).x, "at the camp", 0.5)
	sim:checkInvariants()
end)

test("a race is still a race for the winner when the last opponent leaves before the end", function()
	local sim = twoPlayerRace({ tame = true })
	for _ = 1, #sim.config.LEVELS - 1 do
		expect(sim:completeLevel(A))
	end
	sim:leave(B)
	sim:advance(0.5)
	eq(sim.core.practice, true, "alone now")
	expect(sim:completeLevel(A))
	eq(sim.core.phase, "Results", "finished")
	eq(sim.stats[A .. ":Wins"], 1, "the win counts")
	eq(sim.stats[A .. ":RacesPlayed"], 1, "as a race")
	eq(sim.stats[A .. ":PracticeRuns"], nil, "not as practice")
	eq(sim:lastNote(A, "RaceOver").practice, false, "and the results say so")
end)

test("solo practice completion is not recorded as a win", function()
	local sim = TestKit.newSim({ tame = true })
	sim:join(A, "Ann")
	sim:startRace()
	for _ = 1, #sim.config.LEVELS do
		expect(sim:completeLevel(A))
	end
	eq(sim.core.phase, "Results", "practice results")
	eq(sim.core.practice, true, "flagged as practice")
	eq(sim.stats[A .. ":Wins"], nil, "no win for practice")
	eq(sim.stats[A .. ":PracticeRuns"], 1, "practice run counted")
	eq(sim.stats[A .. ":Finishes"], 1, "finishing all levels alone still counts for the Toy Book")
end)

-- Reindeer ------------------------------------------------------------------------------

test("the reindeer catches a carrier who stands still, then walks home and sleeps", function()
	local sim = twoPlayerRace({})
	local a = sim:player(A)
	local deer = sim.core.deer[1]
	carry(sim, A, "gold")
	sim:advance(6)
	eq(a.lives, 2, "caught while standing next to the reindeer")
	sim:advance(40)
	eq(deer.mode, "sleep", "reindeer went back to sleep")
	local home = sim.layout.regions[1].deerHome
	near(deer.x, home.x, "home x", 0.01)
	near(deer.z, home.z, "home z", 0.01)
end)

test("the reindeer chases the nearest carrier and ignores players without presents", function()
	local sim = twoPlayerRace({})
	local deer = sim.core.deer[1]
	local gold = sim:outGift(1, "gold")
	sim:goToGift(B, gold) -- B stands beside the reindeer without grabbing
	local green = sim:outGift(1, "green")
	sim:goToGift(A, green)
	expect(sim:grab(A, green))
	sim:advance(sim.config.BASE_GRACE + sim.config.LEVELS[1].yawn + 0.3)
	eq(deer.targetId, A, "targets the carrier")
	sim:advance(1)
	eq(sim:player(B).lives, 3, "bystander is never caught")
end)

test("every reindeer finds its way round walls to a player who stands still, and never walks through anything", function()
	local sim = twoPlayerRace({})
	local a = sim:player(A)
	for level, region in ipairs(sim.layout.regions) do
		a.level = level
		local deer = sim.core.deer[level]
		local index = sim:outGift(level, "green")
		sim:goToGift(A, index)
		expect(sim:grab(A, index))
		a.shield = 0
		local gift = sim.core.gifts[level][index]
		local startDistance = hypot(gift.lx - deer.x, gift.lz - deer.z)
		local lives = a.lives
		local limit = sim.now + 60
		while a.lives == lives and sim.now < limit do
			sim:step()
			expect(deer.mode == "leap" or not Nav.blocked(region.nav, "deer", deer.x, deer.z), "reindeer inside something on level " .. level)
		end
		expect(a.lives < lives, string.format("the reindeer of level %d reached a player %d studs away who stood still", level, startDistance))
		a.lives = 3
		a.timeoutUntil = 0
		sim:advance(0.6)
		sim.core:_resetDeer(level)
	end
end)

test("climbing onto a piece of scenery with a present is no escape, on any level", function()
	local sim = twoPlayerRace({})
	local a = sim:player(A)
	for level, region in ipairs(sim.layout.regions) do
		local perch = nil
		for _, o in ipairs(region.obstacles) do
			if not o.mark and (perch == nil or o.r > perch.r) then
				perch = o
			end
		end
		expect(perch ~= nil, "level " .. level .. " has scenery to climb on")
		a.level = level
		carry(sim, A, "green")
		a.shield = 0
		local top = region.toWorld(perch.x, 0, perch.z)
		move(sim, A, { x = top.x, z = top.z })
		local lives = a.lives
		local limit = sim.now + 60
		while a.lives == lives and sim.now < limit do
			sim:step()
		end
		expect(a.lives < lives, string.format("level %d: a carrier standing on a %s (radius %.1f) was caught", level, tostring(perch.kind), perch.r))
		a.lives = 3
		a.timeoutUntil = 0
		sim:advance(0.6)
		sim.core:_resetDeer(level)
	end
end)

test("Cupid telegraphs a pounce: staying in the ring is a catch, leaving it is not", function()
	local function pounce(dodge)
		local sim = twoPlayerRace({})
		local a = sim:player(A)
		local level = levelOf(sim, "Cupid")
		local leap = sim.config.LEVELS[level].leap
		a.level = level
		local region = sim.layout.regions[level]
		local deer = sim.core.deer[level]
		carry(sim, A, "green")
		local lx, lz = region.toLocal(sim.pos[A].x, sim.pos[A].z)
		-- put the reindeer within pouncing distance
		local dx, dz = Nav.nearestFree(region.nav, "deer", lx, lz - 11, 6)
		deer.x, deer.z = dx, dz
		local sawWindup, landed = false, false
		local limit = sim.now + 12
		local lives = a.lives
		while sim.now < limit and a.lives == lives and not landed do
			if deer.mode == "leapwind" and not sawWindup then
				sawWindup = true
				near(hypot(deer.leapX - lx, deer.leapZ - lz), 0, "the ring is where a player who stands still is", 3.1)
			end
			if dodge and (deer.mode == "leapwind" or deer.mode == "leap") then
				local px, pz = region.toLocal(sim.pos[A].x, sim.pos[A].z)
				if hypot(px - deer.leapX, pz - deer.leapZ) < leap.radius + 3 then
					local world = region.toWorld(px + a.speed * sim.dt, 0, pz)
					move(sim, A, { x = world.x, z = world.z })
				end
			end
			local was = deer.mode
			sim:step()
			if was == "leap" and deer.mode ~= "leap" then
				landed = true
			end
		end
		expect(sawWindup, "the pounce is announced first")
		return a.lives, landed
	end
	local lives, landed = pounce(false)
	eq(lives, 2, "standing in the ring: caught")
	lives, landed = pounce(true)
	expect(landed, "it landed")
	eq(lives, 3, "out of the ring: safe")
end)

test("Donner telegraphs a charge along a lane; stepping aside dodges it; Blitzen charges twice", function()
	local function charge(name, dodge, want)
		local sim = twoPlayerRace({})
		local a = sim:player(A)
		local level = levelOf(sim, name)
		a.level = level
		local region = sim.layout.regions[level]
		local deer = sim.core.deer[level]
		local index = nil
		for i, gift in ipairs(sim.core.gifts[level]) do
			local open = gift.out and gift.owner == nil and gift.tier == "green"
			for _, hide in ipairs(region.hides) do
				open = open and hypot(hide.x - gift.lx, hide.z - gift.lz) > 22
			end
			for _, rect in ipairs(region.walls) do
				open = open and Layout.rectDistance(rect, gift.lx, gift.lz) > 14
			end
			if open then
				index = i
				break
			end
		end
		expect(index ~= nil, name .. " has a green present out on open ground")
		sim:goToGift(A, index)
		expect(sim:grab(A, index), "grab")
		local lx, lz = region.toLocal(sim.pos[A].x, sim.pos[A].z)
		local dx, dz = Nav.nearestFree(region.nav, "deer", lx, lz - 12, 6)
		deer.x, deer.z = dx, dz
		local windups, charges = 0, 0
		local lives = a.lives
		local limit = sim.now + 14
		local last = deer.mode
		while sim.now < limit and a.lives == lives do
			if dodge and (deer.mode == "windup" or deer.mode == "charge") then
				-- step out of the lane, sideways
				local px, pz = region.toLocal(sim.pos[A].x, sim.pos[A].z)
				local offset = -(px - deer.laneX) * deer.dirZ + (pz - deer.laneZ) * deer.dirX
				local side = offset >= 0 and 1 or -1
				if math.abs(offset) < 9 then
					local world = region.toWorld(px - deer.dirZ * side * a.speed * sim.dt, 0, pz + deer.dirX * side * a.speed * sim.dt)
					move(sim, A, { x = world.x, z = world.z })
				end
			end
			sim:step()
			if deer.mode ~= last then
				if deer.mode == "windup" then
					windups = windups + 1
					expect(deer.laneLength >= 2, "the lane has a length")
				elseif deer.mode == "charge" then
					charges = charges + 1
				end
				last = deer.mode
			end
			expect(not Nav.blocked(region.nav, "deer", deer.x, deer.z), "a charge never ends inside something")
			if want and charges >= want and deer.mode == "recover" and not deer.again then
				break -- the charge is over; what happens next is another test's business
			end
		end
		return a.lives, windups, charges, string.format("%d stomps, %d charges, reindeer %s, lives %d, hidden %s, carrying %s, secured %s, last catch %s, %.1fs left", windups, charges, tostring(deer.mode), a.lives, tostring(a.hidden), tostring(a.gift ~= nil), tostring(a.secured), tostring(a.lastCatchCause), limit - sim.now)
	end
	local lives, windups, charges, what = charge("Donner", false)
	expect(windups >= 1 and charges >= 1, "Donner stomps, then charges")
	eq(lives, 2, "standing in the lane: caught")
	lives, windups, charges, what = charge("Donner", true, 1)
	expect(charges >= 1, "charged: " .. what)
	eq(lives, 3, "stepping aside: safe")
	lives, windups, charges, what = charge("Blitzen", true, 2)
	expect(charges >= 2, "Blitzen charges twice in a row: " .. what)
	eq(lives, 3, "and both can be dodged")
end)

-- Beacon, the last level ------------------------------------------------------------

-- A race with Ann at Beacon's level, holding one of his green presents on open
-- ground, past her head start, and Beacon awake `away` studs from her with nothing
-- solid between them. Returns everything a test needs.
local function beaconScene(away)
	local sim = twoPlayerRace({})
	local a = sim:player(A)
	local level = levelOf(sim, "Beacon")
	eq(level, #sim.config.LEVELS, "Beacon's is the last level")
	a.level = level
	local region = sim.layout.regions[level]
	local deer = sim.core.deer[level]
	local cfg = sim.config.LEVELS[level]
	local index, spotX, spotZ = nil, nil, nil
	for i, gift in ipairs(sim.core.gifts[level]) do
		local open = gift.out and gift.owner == nil and gift.tier == "green"
		for _, hide in ipairs(region.hides) do
			open = open and hypot(hide.x - gift.lx, hide.z - gift.lz) > 22
		end
		if open then
			-- somewhere `away` studs off for Beacon to stand, in plain sight
			for turn = 0, 15 do
				local angle = turn * math.pi / 8
				local x, z = gift.lx + math.sin(angle) * away, gift.lz + math.cos(angle) * away
				if region.inside(x, z, -8) and not Nav.blocked(region.nav, "deer", x, z) and not region.sightBlocked(x, z, gift.lx, gift.lz + 2.5) and Nav.clear(region.nav, "deer", x, z, gift.lx, gift.lz + 2.5) then
					index, spotX, spotZ = i, x, z
					break
				end
			end
		end
		if index then
			break
		end
	end
	expect(index ~= nil, "Beacon has a green present out on open ground with a clear view of it")
	sim:goToGift(A, index)
	expect(sim:grab(A, index), "grab")
	sim:advance(a.grace + (cfg.yawn or 0) + 0.3)
	expect(a.gift ~= nil and a.lives == sim.config.LIVES, "still holding it, unharmed, when the head start is over")
	deer.x, deer.z = spotX, spotZ
	deer.mode = "chase"
	deer.known[A] = true
	deer.path = nil
	deer.cooldownUntil = 0
	return sim, a, level, region, deer, cfg
end

test("Beacon: Starlight Search is announced, sweeps slowly, and finds a carrier in the open - the Star Mark costs nothing by itself", function()
	local sim, a, level, region, deer, cfg = beaconScene(30)
	local beam = cfg.beam
	expect(beam ~= nil and cfg.boss == true, "the last level has a searchlight")
	expect(beam.windup >= 0.8, "the light is announced for most of a second at least")
	expect(beam.arc / beam.seconds <= math.rad(45), string.format("the light turns slowly: %.0f degrees a second", math.deg(beam.arc / beam.seconds)))
	deer.beamAt = sim.now -- he is due to search
	sim:step()
	eq(deer.mode, "beamwind", "he stops and his antlers brighten first")
	local startAngle = deer.beamAngle
	local px, pz = region.toLocal(sim.pos[A].x, sim.pos[A].z)
	local toPlayer = math.atan2(px - deer.x, pz - deer.z)
	local off = math.abs((startAngle - toPlayer + math.pi) % (2 * math.pi) - math.pi)
	near(off, beam.arc / 2, "the sweep starts off to one side of where the carrier is", 0.05)
	local x, z = deer.x, deer.z
	local began = sim.now
	while deer.mode == "beamwind" and sim.now < began + 5 do
		expect(not sim.core:_inBeam(level, deer, px, pz) or off < beam.half + 0.1, "nobody is in the light before it moves")
		sim:step()
	end
	near(sim.now - began, beam.windup, "the warning lasts as long as the settings say", 0.1)
	eq(deer.mode, "beam", "then the light sweeps")
	eq(a.markUntil, nil, "nobody is marked by the warning")
	local sweepBegan, lastAngle, turned = sim.now, deer.beamAngle, 0
	while deer.mode == "beam" and sim.now < sweepBegan + 10 do
		sim:step()
		local step = math.abs((deer.beamAngle - lastAngle + math.pi) % (2 * math.pi) - math.pi)
		expect(step <= beam.arc / beam.seconds * sim.dt * 1.05 + 1e-6, "the light never jumps")
		turned = turned + step
		lastAngle = deer.beamAngle
		expect(hypot(deer.x - px, deer.z - pz) <= hypot(x - px, z - pz) + 0.01, "he keeps coming while the light sweeps")
		x, z = deer.x, deer.z
	end
	expect(a.markUntil ~= nil and a.markUntil > sim.now, "standing in the open, the carrier is found: the Star Mark")
	near(a.markUntil - sim.now, beam.mark, "the mark lasts as long as the settings say", 0.2)
	eq(sim:countNotes(A, "Marked"), 1, "the player is told, once")
	eq(a.lives, sim.config.LIVES, "being found costs no life")
	expect(a.gift ~= nil, "and no present")
	near(turned, beam.arc / 2, "found when the light came round to them: half the sweep", beam.half + 0.2)
	-- the Northern Lights Charge follows, announced, at where they stood
	eq(deer.mode, "windup", "then the Northern Lights Charge is announced")
	near(deer.modeUntil - sim.now, cfg.charge.windup, "with its full warning", 0.1)
	local aimOff = math.abs((math.atan2(deer.dirX, deer.dirZ) - toPlayer + math.pi) % (2 * math.pi) - math.pi)
	expect(aimOff < 0.05, "aimed at where the carrier stood")
	expect(deer.laneLength >= cfg.charge.overshoot + 5, string.format("and it carries on well past that spot: a lane of %d studs", deer.laneLength))
	-- standing in the lane is what costs the life
	local limit = sim.now + 6
	while a.lives == sim.config.LIVES and sim.now < limit do
		sim:step()
	end
	eq(a.lives, sim.config.LIVES - 1, "standing in the lane: caught by the charge")
	eq(a.markUntil, nil, "the mark goes with the present")
	sim:checkInvariants()
end)

test("Beacon: stepping out of the lane dodges the Northern Lights Charge; the mark stops hiding places working and fades by itself", function()
	local sim, a, level, region, deer, cfg = beaconScene(30)
	deer.beamAt = sim.now
	local limit = sim.now + 12
	local charges = 0
	local last = deer.mode
	while sim.now < limit do
		if deer.mode == "windup" or deer.mode == "charge" then
			local px, pz = region.toLocal(sim.pos[A].x, sim.pos[A].z)
			local offset = -(px - deer.laneX) * deer.dirZ + (pz - deer.laneZ) * deer.dirX
			local side = offset >= 0 and 1 or -1
			if math.abs(offset) < 9 then
				local world = region.toWorld(px - deer.dirZ * side * a.speed * sim.dt, 0, pz + deer.dirX * side * a.speed * sim.dt)
				move(sim, A, { x = world.x, z = world.z })
			end
		end
		sim:step()
		if deer.mode ~= last then
			if deer.mode == "charge" then
				charges = charges + 1
			end
			last = deer.mode
		end
		if charges >= 1 and deer.mode == "recover" then
			break
		end
	end
	expect(charges >= 1, "he charged")
	eq(a.lives, sim.config.LIVES, "stepping aside: safe")
	expect(a.gift ~= nil, "still carrying")
	expect(not Nav.blocked(region.nav, "deer", deer.x, deer.z), "the charge did not end inside something")
	-- marked: a hiding place does not hide
	expect(a.markUntil ~= nil and a.markUntil > sim.now, "still marked")
	local hide = region.hides[1]
	local far = nil
	for _, h in ipairs(region.hides) do
		if hypot(h.x - deer.x, h.z - deer.z) > sim.config.HIDE_MIN_DISTANCE + 20 then
			far = h
			break
		end
	end
	hide = far or hide
	local world = region.toWorld(hide.x, 0, hide.z)
	deer.dozeUntil = sim.now + 60 -- (keep him out of the way: this part is about the mark)
	a.markUntil = sim.now + 3
	move(sim, A, { x = world.x, z = world.z })
	sim:step()
	eq(a.hidden, false, "with the Star Mark, a hiding place does not hide")
	-- it fades by itself, and then the same place works
	sim:advance(3.2)
	expect(a.markUntil == nil or a.markUntil <= sim.now, "the mark has faded")
	local outside = region.toWorld(hide.x, 0, hide.z + sim.config.HIDE_RADIUS + 4)
	move(sim, A, { x = outside.x, z = outside.z })
	sim:step()
	move(sim, A, { x = world.x, z = world.z })
	sim:step()
	eq(a.hidden, true, "without the mark, the hiding place hides")
end)

test("Beacon: the light does not see through rock or into a hiding place; a decoy draws it; a Lullaby puts it out; crevasses cast no shadow", function()
	-- the geometry of shadow: every kind of thing in his territory
	local probe = TestKit.newSim({})
	local level = levelOf(probe, "Beacon")
	local region = probe.layout.regions[level]
	local rocks, flat, things = 0, 0, 0
	for _, rect in ipairs(region.walls) do
		if rect.solid then
			-- a line straight across the wall, through its middle
			local ax, az = rect.x - rect.dz * (rect.ht + 6), rect.z + rect.dx * (rect.ht + 6)
			local bx, bz = rect.x + rect.dz * (rect.ht + 6), rect.z - rect.dx * (rect.ht + 6)
			if rect.kind == "crevasse" then
				flat = flat + 1
				local shadowed = false
				for _, o in ipairs(region.obstacles) do
					shadowed = shadowed or Nav.segmentDistance(ax, az, bx, bz, o.x, o.z) < o.r + 1
				end
				if not shadowed then
					eq(region.sightBlocked(ax, az, bx, bz), false, "light goes over a crevasse")
				end
			else
				rocks = rocks + 1
				eq(region.sightBlocked(ax, az, bx, bz), true, "a " .. tostring(rect.kind) .. " wall casts a shadow")
			end
		end
	end
	expect(rocks >= 6 and flat >= 4, string.format("his territory has rock to hide behind (%d pieces of wall) and crevasses the light crosses (%d)", rocks, flat))
	for _, o in ipairs(region.obstacles) do
		if o.mark then
			things = things + 1
			eq(region.sightBlocked(o.x - o.r - 4, o.z, o.x + o.r + 4, o.z), true, "a landmark casts a shadow")
			eq(region.sightBlocked(o.x - o.r - 4, o.z + o.r + 3, o.x + o.r + 4, o.z + o.r + 3), false, "but only where it stands")
		end
	end
	expect(things >= 5, "there are landmarks to stand behind: " .. things)

	-- behind a crystal spire: the light passes over
	do
		local sim, a, _, reg, deer, cfg = beaconScene(30)
		local spire = nil
		for _, o in ipairs(reg.obstacles) do
			if o.mark and o.kind == "crystalspire" then
				spire = o
				break
			end
		end
		expect(spire ~= nil, "a crystal spire")
		-- Ann stands close behind it, Beacon 28 studs off on the other side
		local behindX, behindZ, frontX, frontZ = nil, nil, nil, nil
		for turn = 0, 15 do
			local angle = turn * math.pi / 8
			local sx, sz = math.sin(angle), math.cos(angle)
			local bx, bz = spire.x + sx * (spire.r + 2.5), spire.z + sz * (spire.r + 2.5)
			local fx, fz = spire.x - sx * 28, spire.z - sz * 28
			if reg.inside(bx, bz, -6) and reg.inside(fx, fz, -6) and not Nav.blocked(reg.nav, "player", bx, bz) and not Nav.blocked(reg.nav, "deer", fx, fz) and reg.hideAt(bx, bz) == nil then
				behindX, behindZ, frontX, frontZ = bx, bz, fx, fz
				break
			end
		end
		expect(behindX ~= nil, "room on both sides of the spire")
		local world = reg.toWorld(behindX, 0, behindZ)
		move(sim, A, { x = world.x, z = world.z })
		deer.x, deer.z = frontX, frontZ
		deer.dozeUntil = nil
		sim.core:_startBeam(sim.core.players[A].level, deer, behindX, behindZ, sim.now)
		local limit = sim.now + cfg.beam.windup + cfg.beam.seconds + 1
		while (deer.mode == "beamwind" or deer.mode == "beam") and sim.now < limit do
			deer.x, deer.z = frontX, frontZ
			sim:step()
		end
		eq(a.markUntil, nil, "behind a crystal spire the light passes over")
		eq(a.lives, sim.config.LIVES, "and nothing is lost")
		expect(deer.mode ~= "windup" and deer.mode ~= "charge", "no charge at somebody he did not find")
	end

	-- in a hiding place, not yet sniffed out: the light does not reach in
	do
		local sim, a, lvl, reg, deer, cfg = beaconScene(30)
		local hide = nil
		for _, h in ipairs(reg.hides) do
			for turn = 0, 15 do
				local angle = turn * math.pi / 8
				local x, z = h.x + math.sin(angle) * 26, h.z + math.cos(angle) * 26
				if reg.inside(x, z, -8) and not Nav.blocked(reg.nav, "deer", x, z) and not reg.sightBlocked(x, z, h.x, h.z) then
					hide = { x = h.x, z = h.z, fx = x, fz = z }
					break
				end
			end
			if hide then
				break
			end
		end
		expect(hide ~= nil, "a hiding place he can stand in front of with a clear view")
		deer.known[A] = nil
		deer.mode = "return"
		deer.x, deer.z = reg.deerHome.x, reg.deerHome.z
		local world = reg.toWorld(hide.x, 0, hide.z)
		move(sim, A, { x = world.x, z = world.z })
		sim:step()
		eq(a.hidden, true, "hidden")
		deer.x, deer.z = hide.fx, hide.fz
		sim.core:_startBeam(lvl, deer, hide.x, hide.z, sim.now)
		local limit = sim.now + cfg.beam.windup + cfg.beam.seconds + 0.5
		while (deer.mode == "beamwind" or deer.mode == "beam") and sim.now < limit and a.hidden do
			deer.x, deer.z = hide.fx, hide.fz
			sim:step()
		end
		eq(a.markUntil, nil, "the light does not reach into a hiding place")
	end

	-- a decoy draws the light, and the charge
	do
		local sim, a, lvl, reg, deer, cfg = beaconScene(30)
		local px, pz = reg.toLocal(sim.pos[A].x, sim.pos[A].z)
		a.decoy = { x = px, z = pz, wx = sim.pos[A].x, wz = sim.pos[A].z, untilAt = sim.now + 20, level = lvl }
		-- Ann slips away sideways while he looks at the decoy
		local side = reg.toWorld(px + 10, 0, pz)
		if Nav.blocked(reg.nav, "player", px + 10, pz) then
			side = reg.toWorld(px - 10, 0, pz)
		end
		move(sim, A, { x = side.x, z = side.z })
		sim.core:_startBeam(lvl, deer, px, pz, sim.now)
		local limit = sim.now + cfg.beam.windup + cfg.beam.seconds + 0.5
		while (deer.mode == "beamwind" or deer.mode == "beam") and sim.now < limit do
			sim:step()
		end
		eq(a.markUntil, nil, "the light found the decoy, not the player")
		eq(deer.mode, "windup", "and he charges at the decoy")
		local aim = math.atan2(deer.dirX, deer.dirZ)
		local want = math.atan2(px - deer.x, pz - deer.z)
		expect(math.abs((aim - want + math.pi) % (2 * math.pi) - math.pi) < 0.05, "straight at where the decoy stands")
		eq(a.lives, sim.config.LIVES, "no life lost")
	end

	-- a Lullaby puts the light out
	do
		local sim, a, lvl, reg, deer, cfg = beaconScene(30)
		a.powers.Lullaby = 1
		deer.known[A] = nil -- (he has lost her: the light is looking)
		sim.core:_startBeam(lvl, deer, deer.x + 10, deer.z, sim.now, cfg.beam.searchArc)
		sim:step()
		expect(sim:power(A, "Lullaby"), "a Lullaby may be sung at the searching light")
		sim:step()
		eq(deer.mode, "doze", "he dozes: the light is out")
		eq(a.markUntil, nil, "nobody marked")
	end
end)

test("Beacon: he searches with his light when he has lost everybody, and it is the last level - finishing it wins", function()
	local sim, a, level, region, deer, cfg = beaconScene(30)
	-- he loses her: she is somewhere out of sight
	deer.known[A] = nil
	deer.lastX, deer.lastZ = deer.x + 4, deer.z
	deer.mode = "search"
	deer.searchX, deer.searchZ = deer.x + 4, deer.z
	deer.searchUntil = nil
	deer.searchGiveUp = sim.now + 7
	deer.lastX, deer.lastZ = nil, nil
	-- (she is in a hiding place well away from him, and is not sniffed out meanwhile:
	-- that is not what this is about)
	local hide = region.hides[1]
	for _, h in ipairs(region.hides) do
		if hypot(h.x - deer.x, h.z - deer.z) > hypot(hide.x - deer.x, hide.z - deer.z) then
			hide = h
		end
	end
	local world = region.toWorld(hide.x, 0, hide.z)
	move(sim, A, { x = world.x, z = world.z })
	sim:step()
	eq(a.hidden, true, "hidden")
	local seen = {}
	local limit = sim.now + 14
	while sim.now < limit and deer.mode ~= "return" and deer.mode ~= "sleep" do
		a.hideUntil = sim.now + 30
		sim:step()
		seen[deer.mode] = true
	end
	expect(seen.beamwind and seen.beam, "he sweeps his light instead of looking left and right")
	near(deer.beamArc, cfg.beam.searchArc, "a wider sweep than in a chase", 0.01)
	expect(deer.mode == "return" or deer.mode == "sleep", "and, finding nobody, goes home")
	eq(a.lives, sim.config.LIVES, "nothing lost")
	-- every level can be won: the race ends when somebody finishes Beacon's
	local win = twoPlayerRace({ tame = true })
	local b = win:player(B)
	for _ = 1, #win.config.LEVELS - 1 do
		expect(win:completeLevel(B), "a level")
	end
	eq(b.level, #win.config.LEVELS, "at Beacon's level")
	eq(win.core.phase, "Racing", "still racing")
	expect(win:completeLevel(B), "Beacon's level")
	eq(win.core.phase, "Results", "finishing Beacon's level ends the race")
	eq(win.core.winnerId, B, "and wins it")
end)

test("hiding places: the reindeer loses you, looks about and goes home", function()
	local sim = twoPlayerRace({})
	local a = sim:player(A)
	local region = sim.layout.regions[1]
	local deer = sim.core.deer[1]
	local hide = region.hides[1]
	carry(sim, A, "green")
	sim:advance(a.grace + sim.config.LEVELS[1].yawn + 0.3)
	eq(deer.mode, "chase", "chasing")
	-- far enough from the reindeer: duck into the hiding place
	local dx, dz = Nav.nearestFree(region.nav, "deer", hide.x, hide.z - 40, 8)
	deer.x, deer.z = dx, dz
	move(sim, A, region.toWorld(hide.x, 0, hide.z))
	sim:step()
	eq(a.hidden, true, "hidden")
	eq(sim.core:objective(A), "Hiding", "the hint says so")
	eq(sim:countNotes(A, "Hidden"), 1, "told")
	local sawSearch = false
	for _ = 1, 30 * 50 do
		sim:step()
		sawSearch = sawSearch or deer.mode == "search"
		if deer.mode == "sleep" then
			break
		end
	end
	expect(sawSearch, "the reindeer came looking")
	eq(deer.mode, "sleep", "then gave up and went home")
	eq(a.lives, 3, "not caught")
	expect(a.gift ~= nil, "still has the present")
end)

test("hiding places: a keen nose finds you sooner, and ducking in right in front of the reindeer does not work", function()
	local sim = twoPlayerRace({})
	local keen = levelOf(sim, "Dasher")
	local a = sim:player(A)
	a.level = keen
	local region = sim.layout.regions[keen]
	local deer = sim.core.deer[keen]
	carry(sim, A, "green")
	local hide = region.hides[1]
	move(sim, A, region.toWorld(hide.x, 0, hide.z))
	local fx, fz = Nav.nearestFree(region.nav, "deer", hide.x, hide.z - 45, 8)
	deer.x, deer.z = fx, fz
	sim:step()
	eq(a.hidden, true, "hidden from Dasher")
	sim:advance(sim.config.LEVELS[keen].hide + 0.3)
	eq(a.hidden, false, "but not for long")
	eq(sim:lastNote(A, "HideOver").reason, "Sniffed", "sniffed out")

	local sim2 = twoPlayerRace({})
	local b = sim2:player(A)
	local region2 = sim2.layout.regions[1]
	local deer2 = sim2.core.deer[1]
	carry(sim2, A, "green")
	sim2:advance(b.grace + sim2.config.LEVELS[1].yawn + 0.3)
	local hide2 = region2.hides[1]
	move(sim2, A, region2.toWorld(hide2.x, 0, hide2.z))
	local nx, nz = Nav.nearestFree(region2.nav, "deer", hide2.x, hide2.z - 7, 6)
	deer2.x, deer2.z = nx, nz
	sim2:step()
	eq(b.hidden, false, "it saw you duck in")
	eq(sim2:countNotes(A, "HideSeen"), 1, "told")
end)

-- v1.0: bounds on toy magic -------------------------------------------------------------

test("magic sparks: two power buttons per present whatever toys you hold; free with nothing in hand; back for the next present", function()
	local sim = twoPlayerRace({ tame = true })
	local a = sim:player(A)
	local core = sim.core
	a.powers.Zoom, a.powers.Dash, a.powers.Decoy, a.powers.Freeze = 3, 3, 3, 3
	eq(core:sparkMax(a), sim.config.MAGIC_PER_PRESENT, "two sparks")
	expect(sim:power(A, "Zoom"), "a zoom on the way out")
	eq(a.sparks, 2, "costs no spark with nothing in hand")
	sim:advance(sim.config.POWERS.Zoom.levels[3].seconds + 0.1) -- it has run out before the grab
	a.cooldowns = {}
	carry(sim, A, "green")
	sim:advance(a.grace + 0.3)
	eq(a.sparks, 2, "two sparks for this present")
	expect(sim:power(A, "Zoom"), "first button")
	eq(a.sparks, 1, "one spark left")
	eq(sim:lastNote(A, "PowerUsed").sparks, 1, "the screen is told")
	expect(sim:power(A, "Decoy"), "second button")
	eq(a.sparks, 0, "none left")
	local ok, why = sim:power(A, "Dash")
	eq(ok, false, "a third button is refused")
	eq(why, "NoSparks", "reason")
	eq(a.cooldowns.Dash, nil, "and its rest does not start")
	ok, why = sim:power(A, "Freeze")
	eq(why, "NoSparks", "whichever button it is")
	-- the next present: sparks are back
	core:_releaseGift(a)
	a.cooldowns = {}
	sim:advance(sim.config.POWERS.Zoom.levels[3].seconds + 0.1) -- the Zoom from the last present has run out
	carry(sim, A, "green")
	eq(a.sparks, 2, "two again for the next present")
	-- Santa's Sleigh Bell: one more, and never more than that
	core:_releaseGift(a)
	a.powers.Spark = 7
	eq(core:sparkMax(a), sim.config.MAGIC_PER_PRESENT + 1, "the Bell gives exactly one more")
	carry(sim, A, "green")
	eq(a.sparks, 3, "three with the Bell")
	eq(sim:player(B).sparks, 2, "nobody else is affected")
	sim:checkInvariants()
end)

test("Lullaby (the Mythic toy): the reindeer dozes for a moment and then carries on; refused with nothing chasing", function()
	local sim = twoPlayerRace({})
	local a = sim:player(A)
	local core = sim.core
	a.powers.Lullaby = 5
	eq(core:powerLevel(a, "Lullaby"), 1, "one level, however many are found")
	local ok, why = sim:power(A, "Lullaby")
	eq(ok, false, "nothing to sing to")
	eq(why, "NothingChasing", "reason")
	eq(a.cooldowns.Lullaby, nil, "a refused power does not start its rest")
	local index = sim:outGift(1, "green") -- (far enough from the bed that waking up and catching are not the same moment)
	sim:goToGift(A, index)
	expect(sim:grab(A, index))
	local deer = core.deer[1]
	sim:advance(a.grace + sim.config.LEVELS[1].yawn + 0.2)
	eq(deer.mode, "chase", "chasing")
	expect(sim:power(A, "Lullaby"), "sung")
	sim:step()
	eq(deer.mode, "doze", "the reindeer dozes")
	local x, z = deer.x, deer.z
	local seconds = sim.config.POWERS.Lullaby.levels[1].seconds
	sim:advance(seconds - 0.4)
	eq(deer.mode, "doze", "still dozing")
	near(deer.x, x, "it does not move", 0.001)
	near(deer.z, z, "it does not move", 0.001)
	eq(a.lives, 3, "and catches nobody, however close")
	sim:advance(0.6)
	expect(deer.mode ~= "doze", "awake again after " .. seconds .. " seconds")
	ok, why = sim:power(A, "Lullaby")
	eq(why, "PowerResting", "a long rest before the next one")
	sim:advance(8)
	eq(a.lives, 2, "a player who just stands there is still caught afterwards")
	eq(core.deer[2].dozeUntil, nil, "other reindeer are not touched")
	eq(sim:player(B).lives, 3, "other players are not touched")
	sim:checkInvariants()
end)

test("later reindeer shake magic off sooner: the same flurry and decoy last less on the last level", function()
	local sim = twoPlayerRace({ tame = true })
	local a = sim:player(A)
	local core = sim.core
	local config = sim.config
	local last = #config.LEVELS
	a.powers.Freeze = 1
	a.powers.Decoy = 1
	carry(sim, A, "green")
	sim:advance(a.grace + 0.3)
	expect(sim:power(A, "Freeze"))
	local firstFreeze = core.deer[1].slowUntil - sim.now
	expect(sim:power(A, "Decoy"))
	local firstDecoy = a.decoy.untilAt - sim.now
	near(firstFreeze, config.POWERS.Freeze.levels[1].seconds, "full length on the first level", 0.01)
	near(firstDecoy, config.POWERS.Decoy.levels[1].seconds, "full length on the first level", 0.01)
	core:_releaseGift(a)
	a.level = last
	a.cooldowns = {}
	carry(sim, A, "green")
	sim:advance(a.grace + 0.3)
	expect(sim:power(A, "Freeze"))
	local lastFreeze = core.deer[last].slowUntil - sim.now
	expect(sim:power(A, "Decoy"))
	local lastDecoy = a.decoy.untilAt - sim.now
	local magic = config.LEVELS[last].magic
	expect(magic < 1, "the last reindeer resists magic")
	near(lastFreeze, config.POWERS.Freeze.levels[1].seconds * magic, "shorter flurry", 0.01)
	near(lastDecoy, config.POWERS.Decoy.levels[1].seconds * magic, "shorter decoy", 0.01)
	for level, info in ipairs(config.LEVELS) do
		expect((info.magic or 1) > 0.4 and (info.magic or 1) <= 1, "magic still works on level " .. level)
	end
end)

test("the Lucky Shield never holds more than one charge, and no toy is a bundle of everything", function()
	local sim = twoPlayerRace({ tame = true })
	local a = sim:player(A)
	local core = sim.core
	a.powers.Shield = 9
	eq(core:_shieldMax(a), 1, "one charge at most")
	for _, toy in ipairs(sim.config.TOYS) do
		local buttons = 0
		for _, give in ipairs(toy.gives) do
			local power = sim.config.POWERS[give[1]]
			expect(power ~= nil, toy.key .. " gives a power that exists")
			if power.button then
				buttons = buttons + 1
			end
		end
		expect(buttons <= 1, toy.key .. " gives at most one button power")
		expect(#toy.gives <= 2, toy.key .. " gives at most two things")
	end
	local givers = 0
	for _, toy in ipairs(sim.config.TOYS) do
		for _, give in ipairs(toy.gives) do
			if give[1] == "Lullaby" then
				givers = givers + 1
				eq(toy.rarity, "Mythic", "only the Mythic toy sings")
			end
		end
	end
	eq(givers, 1, "exactly one toy gives the Lullaby")
end)

-- v1.0: movement checks for every racer ---------------------------------------------------

test("teleporting with nothing in hand: no heart is lost, but the racer is put back and cannot act until they are", function()
	local sim = twoPlayerRace({ tame = true })
	local a = sim:player(A)
	local home = sim.layout.start.pads[a.slot]
	sim:advance(2.5) -- standing on the start line
	local index = sim:outGift(1, "green")
	local gift = sim:giftWorld(1, index)
	local far = sim.layout.regions[4].toWorld(0, 0, -90)
	expect(hypot(far.x - home.x, far.z - home.z) > sim.config.MOVE_BUDGET_FREE_STUDS + 20, "the jump is longer than any lag spike")
	local before = sim.teleports[A] or 0
	sim:hack(A, far) -- right across the map in one frame
	sim:step()
	eq(a.lives, 3, "no heart lost")
	eq(sim.teleports[A], before + 1, "put back")
	eq(sim:countNotes(A, "PutBack"), 1, "told once")
	near(sim.pos[A].x, home.x, "back where they stood (x)", 1)
	near(sim.pos[A].z, home.z, "back where they stood (z)", 1)
	-- a client that refuses to go back stays "travelling" and can do nothing
	for _ = 1, math.ceil((sim.config.TELEPORT_RETRY_SECONDS * (sim.config.TELEPORT_MAX_TRIES + 4)) / sim.dt) do
		sim:hack(A, far)
		sim:step()
	end
	sim:hack(A, { x = gift.x * 0.97, z = gift.z * 0.97 })
	sim:step()
	local ok, why = sim:grab(A, index)
	eq(ok, false, "cannot grab after jumping to a present")
	eq(why, "Travelling", "reason")
	eq(a.gift, nil, "nothing taken")
	eq(a.lives, 3, "still no heart lost")
	-- once the client lets itself be moved, everything works again
	sim:advance(sim.config.TELEPORT_RETRY_SECONDS + sim.config.TELEPORT_SETTLE_SECONDS + 0.3)
	eq(a.pending, nil, "back at the workshop and free to go")
	local result = sim:walk(A, { x = gift.x * 0.97, z = gift.z * 0.97 }, sim.core:desiredSpeed(A, sim.now), 90)
	eq(result, "arrived", "walking there at full speed is never interfered with")
	eq(sim:countNotes(A, "PutBack"), 1, "no more put-backs")
	expect(sim:grab(A, index), "and now the present can be taken")
	sim:checkInvariants()
end)

test("a short freeze of the connection is forgiven; running at three times the speed gets nowhere faster", function()
	local sim = twoPlayerRace({ tame = true })
	local a = sim:player(A)
	local config = sim.config
	sim:advance(3)
	local pos = sim.pos[A]
	-- two seconds of walking arrive in one go (a phone that froze for a moment)
	sim:hack(A, { x = pos.x + sim.core:desiredSpeed(A, sim.now) * 2, z = pos.z })
	sim:step()
	eq(sim:countNotes(A, "PutBack"), 0, "a lag spike is not punished")
	eq(a.pending, nil, "nobody moved them")
	sim:advance(4)
	-- a speed hack: three times as fast as allowed, for ten seconds
	local speed = sim.core:desiredSpeed(A, sim.now)
	local start = sim.pos[A]
	local seconds = 10
	for _ = 1, math.ceil(seconds / sim.dt) do
		local at = sim.pos[A]
		sim:hack(A, { x = at.x, z = at.z + speed * 3 * sim.dt })
		sim:step()
	end
	local gone = hypot(sim.pos[A].x - start.x, sim.pos[A].z - start.z)
	local allowed = (speed * config.MOVE_SPEED_TOLERANCE + config.MOVE_SPEED_SLACK) * seconds + config.MOVE_BUDGET_FREE_STUDS
	expect(sim:countNotes(A, "PutBack") >= 1, "put back at least once")
	expect(gone <= allowed, string.format("got %.0f studs in %d s; honest running allows %.0f", gone, seconds, allowed))
	expect(gone < speed * 3 * seconds * 0.6, "and far less than the hack tried for")
	eq(a.lives, 3, "no hearts involved")
	sim:checkInvariants()
end)

-- The world ---------------------------------------------------------------------------------

test("world: seven regions all the way round the village, workshops inside it, nothing overlapping", function()
	local sim = TestKit.newSim({})
	local layout, config = sim.layout, sim.config
	eq(#layout.regions, #config.LEVELS, "one region per level")
	eq(#layout.bases, config.MAX_RACERS, "one workshop per racer")
	for i, base in ipairs(layout.bases) do
		for j, other in ipairs(layout.bases) do
			if i ~= j then
				expect(hypot(base.x - other.x, base.z - other.z) > config.BASE_SIZE + 6, "workshops do not overlap")
			end
		end
		expect(layout.inVillage(base.home.x, base.home.z, 6), "workshop " .. i .. " is in the village")
		expect(layout.inVillage(base.chest.x, base.chest.z, 6), "toy chest " .. i .. " is in the village")
		expect(hypot(base.chest.x - base.home.x, base.chest.z - base.home.z) < 20, "the chest is beside where you start")
	end
	-- every direction belongs to exactly one region, and regionAt agrees with the region's own coordinates
	local seen = {}
	for step = 0, 359 do
		local a = math.rad(step + 0.5)
		local x, z = math.sin(a) * 150, math.cos(a) * 150
		local index = layout.regionAt(x, z)
		seen[index] = true
		local lx, lz = layout.regions[index].toLocal(x, z)
		if lz > -layout.regions[index].depth then
			expect(layout.regions[index].inside(lx, lz, 0.01), "regionAt and inside agree at " .. step .. " degrees")
		end
	end
	for index in ipairs(layout.regions) do
		expect(seen[index], "region " .. index .. " has its share of the circle")
	end
	-- the play area is much bigger than v0.5 (seven paddocks of 130 x 150 studs = 136,500)
	local area = math.pi * config.VILLAGE_RADIUS ^ 2
	for _, region in ipairs(layout.regions) do
		area = area + region.depth * (region.halfWidth(0) + region.halfWidth(-region.depth))
	end
	expect(area > 136500, "bigger than the old world: " .. math.floor(area))
	for level, region in ipairs(layout.regions) do
		local camp = region.camp(1)
		expect(layout.inVillage(camp.x, camp.z, 2), "the camp of level " .. level .. " is in the village")
		local inside = region.toWorld(7, 0, -33)
		eq(layout.regionAt(inside.x, inside.z), level, "the region is where regionAt says")
		local lx, lz = region.toLocal(inside.x, inside.z)
		near(lx, 7, "toLocal undoes toWorld", 1e-6)
		near(lz, -33, "toLocal undoes toWorld", 1e-6)
	end
end)

test("world: every present, hiding place and den can be reached, by players and by the reindeer", function()
	local sim = TestKit.newSim({})
	local config = sim.config
	for level, region in ipairs(sim.layout.regions) do
		local nav = region.nav
		local name = config.LEVELS[level].name
		local home = region.deerHome
		expect(not Nav.blocked(nav, "deer", home.x, home.z), name .. "'s den is clear")
		expect(region.inside(home.x, home.z, -6), name .. "'s den is inside the region")
		local tiers = {}
		for index, gift in ipairs(region.gifts) do
			tiers[gift.tier] = (tiers[gift.tier] or 0) + 1
			expect(region.inside(gift.x, gift.z, -3), string.format("%s present %d is inside the region", name, index))
			expect(gift.z < -8, string.format("%s present %d is outside the village", name, index))
			local px, pz = Nav.nearestFree(nav, "player", gift.x, gift.z, 2)
			expect(px ~= nil and hypot(px - gift.x, pz - gift.z) <= config.PROMPT_DISTANCE - 4, string.format("%s present %d has room beside it", name, index))
			local path, length = Nav.path(nav, "player", 0, 4, px, pz, 20000)
			expect(path ~= nil, string.format("a player can walk to %s present %d", name, index))
			expect(length < region.depth * 3, string.format("%s present %d is not absurdly far to walk (%d)", name, index, length or 0))
			-- the reindeer can get to somebody standing there
			local dx, dz = Nav.nearestFree(nav, "deer", gift.x, gift.z, 3)
			expect(dx ~= nil and hypot(dx - gift.x, dz - gift.z) < 8, string.format("%s can get near present %d", name, index))
			expect(Nav.path(nav, "deer", home.x, home.z, dx, dz, 20000) ~= nil, string.format("%s can walk to present %d", name, index))
			for other = 1, index - 1 do
				local o = region.gifts[other]
				expect(hypot(o.x - gift.x, o.z - gift.z) > 8, string.format("%s presents %d and %d are apart", name, other, index))
			end
		end
		for _, tier in ipairs(config.GIFT_TIERS) do
			expect((tiers[tier] or 0) > config.GIFTS_OUT[tier], string.format("%s has spare %s places, so presents move about", name, tier))
		end
		expect(#region.hides >= 2, name .. " has hiding places")
		for index, hide in ipairs(region.hides) do
			expect(region.inside(hide.x, hide.z, -config.HIDE_RADIUS), string.format("%s hiding place %d is inside", name, index))
			local hx, hz = Nav.nearestFree(nav, "player", hide.x, hide.z, 1)
			expect(hx ~= nil and Nav.path(nav, "player", 0, 4, hx, hz, 20000) ~= nil, string.format("a player can reach %s hiding place %d", name, index))
		end
		local crawls = 0
		for _, gap in ipairs(region.gaps) do
			if gap.crawl then
				crawls = crawls + 1
				expect(not Nav.blocked(nav, "player", gap.x, gap.z), name .. ": a player fits through a crawl gap")
				expect(Nav.blocked(nav, "deer", gap.x, gap.z), name .. ": a reindeer does not")
			else
				expect(not Nav.blocked(nav, "deer", gap.x, gap.z), name .. ": a reindeer fits through an open gap")
			end
		end
		expect(crawls >= 1, name .. " has a short cut only players can take")
		for _, o in ipairs(region.obstacles) do
			expect(region.inside(o.x, o.z, -o.r), name .. ": scenery is inside the region")
		end
	end
end)

test("world (rc3): bigger territories, 40 places for presents with 20 out, every one of them in the reindeer's part", function()
	local sim = TestKit.newSim({})
	local config = sim.config
	local R0 = config.VILLAGE_RADIUS
	local out = 0
	for _, n in pairs(config.GIFTS_OUT) do
		out = out + n
	end
	expect(out >= 18 and out <= 22, "18 to 22 presents out at once: " .. out)
	local total = 0
	for level, region in ipairs(sim.layout.regions) do
		local name = config.LEVELS[level].name
		total = total + region.area
		-- as deep as candidate 3 made it (the depth is what a run home is measured by),
		-- or, for the two territories that are new in candidate 4, in step with its neighbours
		local was = config.RC2_DEPTHS[config.LEVELS[level].theme]
		if was then
			expect(region.depth >= 1.35 * was and region.depth <= 1.45 * was, string.format("%s is as deep as it was approved: %d studs, %.2f times its depth in candidate 2", name, region.depth, region.depth / was))
		end
		if level > 1 then
			expect(region.depth > sim.layout.regions[level - 1].depth, name .. " is deeper than the territory before it")
		end
		-- nine territories share the circle that seven had, so each is narrower than it
		-- was; it must still be much bigger than candidate 2's, which was "too small"
		if was then
			local before = 2 * math.tan(math.pi / 7) * (84 * was + was * was / 2) - 2 * region.border * was -- (seven wedges, and the village was 84 studs then)
			expect(region.area >= 1.25 * before, string.format("%s has well over the ground it had in candidate 2: %.2f times", name, region.area / before))
		end
		expect(#region.gifts >= 36 and #region.gifts <= 44, name .. " has 36 to 44 places for presents: " .. #region.gifts)
		eq(sim:countOut(level), out, name .. ": presents out")
		-- guarded: nothing by the safe line; every present is within the reindeer's
		-- reach of her den or further out than she sleeps, so the way home passes her
		local den = region.deerHome
		local denOut = hypot(den.x, R0 - den.z) - R0
		expect(denOut >= config.GIFT_MIN_HOME_STUDS + 20, string.format("%s sleeps well inside her territory: %d studs out", name, denOut))
		local sides, beside, farEnd = { 0, 0 }, 0, 0
		for index, gift in ipairs(region.gifts) do
			local fromLine = hypot(gift.x, R0 - gift.z) - R0
			local fromDen = hypot(gift.x - den.x, gift.z - den.z)
			expect(fromLine >= config.GIFT_MIN_HOME_STUDS, string.format("%s present %d (%s) is not by the safe line: %d studs out", name, index, gift.tier, fromLine))
			expect(fromDen <= 50 or fromLine >= denOut - 5, string.format("%s present %d (%s) is guarded: %d from the den, %d out (she sleeps %d out)", name, index, gift.tier, fromDen, fromLine, denOut))
			if gift.tier == "green" then
				expect(fromDen >= 24, string.format("%s green present %d can be approached: %d from the den", name, index, fromDen))
			elseif gift.tier == "gold" then
				expect(fromDen <= 18 or fromLine >= denOut + 40, string.format("%s gold present %d is beside her or far beyond her: %d from the den, %d out", name, index, fromDen, fromLine))
				if fromDen <= 18 then
					beside = beside + 1
				else
					farEnd = farEnd + 1
				end
			end
			sides[gift.x < 0 and 1 or 2] = sides[gift.x < 0 and 1 or 2] + 1
		end
		expect(beside >= 2 and farEnd >= 2, string.format("%s has gold beside her and gold far away: %d and %d", name, beside, farEnd))
		expect(sides[1] >= 10 and sides[2] >= 10, string.format("%s has presents on both sides: %d %d", name, sides[1], sides[2]))
		-- room for six: the places are not on top of each other, and there is somewhere to hide and something to see
		expect(#region.hides >= 6, name .. " has at least six hiding places: " .. #region.hides)
		local marks = 0
		for _, o in ipairs(region.obstacles) do
			if o.mark then
				marks = marks + 1
			end
		end
		expect(marks >= 3, name .. " has at least three landmarks: " .. marks)
		-- more than one way through: open gaps for everybody, crawl gaps for players, and a sledge run
		local open, crawl = 0, 0
		for _, gap in ipairs(region.gaps) do
			if gap.crawl then
				crawl = crawl + 1
			else
				open = open + 1
			end
		end
		-- (Donner's walls have no wide gaps at all: everybody goes round their ends, and only players through the cracks)
		expect(open + crawl >= 6, string.format("%s has many ways through its walls: %d wide, %d narrow", name, open, crawl))
		expect(crawl >= 3, name .. " has several short cuts only players can take: " .. crawl)
		expect(#region.lanes >= 1, name .. " has a sledge run")
		for index, lane in ipairs(region.lanes) do
			eq(region.groundFactor(lane.x, lane.z), config.SLIDE_FACTOR, string.format("%s sledge run %d is fast ground", name, index))
			for step = -4, 4 do
				local x, z = lane.x + lane.dx * lane.hl * step / 4.2, lane.z + lane.dz * lane.hl * step / 4.2
				expect(not Nav.blocked(region.nav, "player", x, z), string.format("%s sledge run %d has nothing standing on it", name, index))
			end
		end
	end
	-- a racer on a sledge run is allowed its speed by the rules, and no more
	local race = twoPlayerRace()
	local region = race.layout.regions[1]
	local lane = region.lanes[1]
	local world = region.toWorld(lane.x, 0, lane.z)
	race:put(A, world)
	race:advance(0.2)
	near(race.core:desiredSpeed(A, race.now), race.config.TRAVEL_SPEED * race.config.SLIDE_FACTOR, "faster on the sledge run", 1e-6)
end)

-- v1.0 rc3: Santa's Race Headquarters, opening in the safe zone, the first toy ----------------

local function lobbySim(options)
	options = options or {}
	options.lobby = true
	if options.tame == nil then
		options.tame = true
	end
	return TestKit.newSim(options)
end

test("headquarters: nobody races until somebody is ready; one person alone starts within seconds", function()
	local sim = lobbySim()
	sim:join(A, "Ann")
	sim:advance(40)
	eq(sim.core.phase, "Lobby", "no race starts by itself")
	local a = sim:player(A)
	eq(a.racing, false, "nobody is put in a race they did not ask for")
	eq(sim.core:objective(A), "PressReady", "the hint says what to press")
	expect(sim.layout.inVillage(sim.pos[A].x, sim.pos[A].z, 5), "waiting at headquarters")
	local ok, why = sim:open(A)
	eq(ok, false, "nothing to open at headquarters")
	eq(why, "NotRacing", "reason")
	expect(sim:ready(A), "READY TO RACE")
	eq(sim.core.phase, "Countdown", "the countdown starts")
	eq(a.pad, 1, "first place on the start line")
	near(sim.pos[A].x, sim.layout.start.pads[1].x, "standing on it (x)", 0.01)
	near(sim.pos[A].z, sim.layout.start.pads[1].z, "standing on it (z)", 0.01)
	expect(sim.core.deadline - sim.now <= sim.config.READY_COUNTDOWN_SECONDS + 0.01, "everybody here is ready: only the short countdown")
	local _, frozen = sim.core:desiredSpeed(A, sim.now)
	eq(frozen, true, "held on the line for on-your-marks")
	ok, why = sim:ready(A)
	eq(ok, false, "pressing again changes nothing")
	eq(why, "AlreadyReady", "reason")
	-- wandering off the line (a client that ignores the hold) earns no head start
	sim:hack(A, { x = 0, z = sim.config.VILLAGE_RADIUS - 2 })
	sim:advance(sim.config.READY_COUNTDOWN_SECONDS + 0.2)
	eq(sim.core.phase, "Racing", "the race starts")
	eq(a.racing, true, "with them in it")
	sim:advance(0.6)
	near(sim.pos[A].z, sim.layout.start.pads[a.slot].z, "from the start line, wherever they had got to", 0.01)
	eq(sim.core:objective(A), "GoToRegion", "and the hint points at the first reindeer")
	_, frozen = sim.core:desiredSpeed(A, sim.now)
	eq(frozen, false, "off they go")
	ok, why = sim:ready(A)
	eq(ok, false, "READY means nothing to somebody who is racing")
	eq(why, "AlreadyRacing", "reason")
	ok, why = sim.core:requestReady(777, sim.now)
	eq(ok, false, "nor to somebody who is not here")
	eq(why, "NoSuchPlayer", "reason")
	sim:checkInvariants()
end)

test("headquarters: a public server does not wait for everybody; whoever is not ready stays behind and can join later", function()
	local sim = lobbySim()
	sim:join(A, "Ann")
	sim:join(B, "Ben")
	sim:join(C, "Cat")
	sim:advance(1)
	expect(sim:ready(A), "A is ready")
	local wait = sim.config.LOBBY_WAIT_SECONDS
	near(sim.core.deadline - sim.now, wait, "the others get a little while to join in", 0.1)
	sim:advance(wait / 2)
	eq(sim.core.phase, "Countdown", "still counting")
	expect(sim:ready(B), "B is ready")
	near(sim.core.deadline - sim.now, wait / 2, "which does not start the wait again", 0.2)
	local here, ready = sim.core:lobbyCounts()
	eq(here, 3, "three people here")
	eq(ready, 2, "two of them ready")
	sim:advance(wait / 2 + 0.3)
	eq(sim.core.phase, "Racing", "the race starts without the third")
	local a, b, c = sim:player(A), sim:player(B), sim:player(C)
	expect(a.racing and b.racing, "the two who were ready are racing")
	expect(a.slot ~= b.slot, "a place each")
	eq(c.racing, false, "the one who was not ready is not in it")
	eq(c.satOut, false, "and is not in a queue for anything")
	eq(sim.core:objective(C), "PressReady", "the hint still says what to press")
	sim:advance(0.6)
	near(sim.pos[A].z, sim.pos[B].z, "side by side on the line", 0.01)
	expect(sim.pos[C].z < sim.layout.start.pads[1].z - 5, "the third stands behind it")
	-- later: they press the button and join this race at level one
	expect(sim:completeLevel(A), "A gets on with it")
	expect(sim:ready(C), "READY TO RACE during a race")
	sim:advance(0.6)
	eq(sim.core.roundId, 1, "the same race")
	eq(c.racing, true, "they are in")
	eq(c.level, 1, "from level one")
	eq(#c.toys, 0, "with no toys")
	near(sim.pos[C].x, sim.layout.start.pads[c.slot].x, "from the start line", 0.01)
	eq(a.level, 2, "nobody else loses anything")
	expect(sim:completeLevel(C), "and they can play")
	sim:checkInvariants()
end)

test("headquarters: somebody ready who leaves stops the countdown; nobody is raced who did not ask", function()
	local sim = lobbySim()
	sim:join(A, "Ann")
	sim:join(B, "Ben")
	sim:advance(1)
	expect(sim:ready(A), "A is ready")
	sim:advance(3)
	sim:leave(A)
	sim:advance(sim.config.LOBBY_WAIT_SECONDS + 5)
	eq(sim.core.phase, "Lobby", "no countdown without anybody ready")
	eq(sim:player(B).racing, false, "B was not ready and is not racing")
	eq(sim.core.roundId, 0, "no race was started")
end)

test("headquarters: the first three stand on the podium, then everybody is back in the lobby and nothing carries over", function()
	local sim = lobbySim()
	for id = 1, 4 do
		sim:join(id, "P" .. id)
	end
	sim:startRace()
	expect(sim:completeLevel(2) and sim:completeLevel(2) and sim:completeLevel(3), "second and third get somewhere")
	for _ = 1, #sim.config.LEVELS do
		expect(sim:completeLevel(1), "the winner's levels")
	end
	eq(sim.core.phase, "Results", "the race is over")
	eq(sim.core.winnerId, 1, "won by the first")
	sim:advance(0.6)
	local podiums = sim.layout.village.podiums
	for place = 1, 3 do
		near(sim.pos[place].x, podiums[place].x, "place " .. place .. " on its step (x)", 0.01)
		near(sim.pos[place].z, podiums[place].z, "place " .. place .. " on its step (z)", 0.01)
	end
	expect(podiums[1].y > podiums[2].y and podiums[2].y > podiums[3].y, "the winner stands highest")
	for place = 1, 3 do
		expect(hypot(sim.pos[4].x - podiums[place].x, sim.pos[4].z - podiums[place].z) > 5, "the fourth looks on")
	end
	sim:advance(sim.config.RESULTS_SECONDS + 0.5)
	eq(sim.core.phase, "Lobby", "back to headquarters")
	for id = 1, 4 do
		local p = sim:player(id)
		eq(p.racing, false, "nobody is racing")
		eq(p.level, 1, "levels start again")
		eq(#p.toys, 0, "no toys are kept")
		eq(next(p.powers), nil, "no powers are kept")
		eq(p.lives, sim.config.LIVES, "three hearts")
	end
	sim:advance(30)
	eq(sim.core.phase, "Lobby", "and the next race waits until somebody is ready")
	expect(sim:ready(3), "RACE AGAIN")
	sim:advance(sim.config.LOBBY_WAIT_SECONDS + 0.3)
	eq(sim.core.phase, "Racing", "a new race")
	eq(sim.core.roundId, 2, "the second one")
	eq(sim:player(3).racing, true, "for the one who asked")
	eq(sim:player(1).racing, false, "not for the others")
	sim:checkInvariants()
end)

test("headquarters: no way through the village crosses the winners' podium - racers and AI racers go round its board", function()
	local sim = TestKit.newSim({ tame = true })
	local layout = sim.layout
	local box = layout.village.podiumBox
	expect(box ~= nil, "the route-finder knows the ground the podium stands on")
	for _, spot in ipairs(layout.village.podiums) do
		expect(spot.x > box.x0 and spot.x < box.x1 and spot.z > box.z0 and spot.z < box.z1, "every step of the podium is on that ground")
	end
	-- from every place a racer is put or left standing: the start line, the places
	-- behind it, and in and around every territory's way in (where presents are opened)
	local froms = {}
	for _, pad in ipairs(layout.start.pads) do
		table.insert(froms, { x = pad.x, z = pad.z })
	end
	for index = 1, 10 do
		local spot = layout.lobbySpot(index)
		table.insert(froms, { x = spot.x, z = spot.z })
	end
	for _, region in ipairs(layout.regions) do
		for _, lx in ipairs({ -14, -7, 0, 7, 14 }) do
			for _, lz in ipairs({ 12, 6, 1, -4 }) do
				local world = region.toWorld(lx, 0, lz)
				table.insert(froms, { x = world.x, z = world.z })
			end
		end
	end
	local routes, crossed, wentRound = 0, 0, 0
	for _, from in ipairs(froms) do
		for _, region in ipairs(layout.regions) do
			local door = region.toWorld(0, 0, 7)
			local route = layout.route(from.x, from.z, door.x, door.z)
			routes = routes + 1
			eq(route[#route].x, door.x, "the route ends where it was asked to")
			eq(route[#route].z, door.z, "the route ends where it was asked to")
			local px, pz = from.x, from.z
			for _, point in ipairs(route) do
				if layout.crossesPodium(px, pz, point.x, point.z) then
					crossed = crossed + 1
				end
				px, pz = point.x, point.z
			end
			if layout.crossesPodium(from.x, from.z, door.x, door.z) then
				wentRound = wentRound + 1
			end
		end
	end
	eq(crossed, 0, string.format("no stretch of any of the %d routes crosses the podium", routes))
	expect(wentRound > 0, "some of those walks would have crossed it on a straight line")
	-- a walk that would have crossed it on a straight line has a corner in its route
	-- instead, and going round costs little (wherever the ways in are: with nine
	-- territories they are not where they were when the fault was found)
	local worst = 0
	for _, from in ipairs(froms) do
		for _, region in ipairs(layout.regions) do
			local door = region.toWorld(0, 0, 7)
			local straight = math.sqrt((door.x - from.x) ^ 2 + (door.z - from.z) ^ 2)
			local turn = math.abs((math.atan2(door.x, door.z) - math.atan2(from.x, from.z) + math.pi) % (2 * math.pi) - math.pi)
			if layout.crossesPodium(from.x, from.z, door.x, door.z) and turn <= math.rad(24) then
				-- (a walk this short goes straight, not by the ring road: the podium is all that is in its way)
				local route = layout.route(from.x, from.z, door.x, door.z)
				expect(#route >= 2, "a walk the podium is in the way of has a corner in its route")
				local length, px, pz = 0, from.x, from.z
				for _, point in ipairs(route) do
					length = length + math.sqrt((point.x - px) ^ 2 + (point.z - pz) ^ 2)
					px, pz = point.x, point.z
				end
				worst = math.max(worst, length - straight)
			end
		end
	end
	expect(worst < 25, string.format("going round the podium costs little (%.1f studs at the most)", worst))
	-- somebody standing on the podium is not sent round it
	local first = layout.village.podiums[1]
	eq(#layout.route(first.x, first.z, first.x * 0.6, first.z * 0.6), 1, "a winner steps straight down towards the tree")
end)

test("a safe present opens by itself after a while, in the safe zone only, for somebody who has not found the button", function()
	local sim = TestKit.newSim({ tame = true, autoOpen = 20 })
	sim:join(A, "Ann")
	sim:join(B, "Ben")
	sim:startRace()
	local a = sim:player(A)
	local index = sim:outGift(1)
	sim:goToGift(A, index)
	expect(sim:grabAndRun(A, index), "home safe")
	eq(sim:lastNote(A, "Escaped").opensIn, 20, "the screen is told how long")
	-- out of the safe zone again: it waits
	sim:walk(A, sim.layout.regions[1].toWorld(0, 0, -12), a.speed, 60)
	sim:advance(25)
	eq(sim.core:carryState(A), "Secured", "it does not open outside the safe zone")
	eq(a.level, 1, "no level")
	sim:walk(A, { x = 0, z = sim.config.VILLAGE_RADIUS - 8 }, a.speed, 60)
	sim:advance(0.2)
	eq(sim.core:carryState(A), "None", "inside, it opens")
	eq(a.level, 2, "one level")
	eq(#a.toys, 1, "one toy")
	eq(sim:lastNote(A, "ToyFound").byItself, true, "and the screen knows nobody pressed anything")
	for _ = 1, 20 do
		local ok = sim:open(A)
		eq(ok, false, "hammering the button afterwards gives nothing")
		sim:step()
	end
	eq(a.level, 2, "still level two")
	eq(#a.toys, 1, "still one toy")
	eq(sim:countNotes(A, "ToyFound"), 1, "one toy message")
	-- the usual case: it waits the whole time, then opens
	index = sim:outGift(2)
	sim:goToGift(A, index)
	expect(sim:grabAndRun(A, index), "home safe again")
	sim:advance(19)
	eq(sim.core:carryState(A), "Secured", "not before the time")
	sim:advance(1.5)
	eq(a.level, 3, "then it opens")
	eq(#a.toys, 2, "one more toy")
	sim:checkInvariants()
end)

test("the first toy of a race has a button to press (Zoom or Dash) whatever the luck, for everybody alike", function()
	local kept = { [0.6] = "Rare", [0.9] = "Epic", [0.97] = "Epic", [0.995] = "Epic" } -- (no Legendary or Mythic toy has one)
	for _, roll in ipairs({ 0, 0.3, 0.6, 0.9, 0.97, 0.995 }) do
		for _, pick in ipairs({ 0, 0.5, 0.99 }) do
			local sim = TestKit.newSim({ tame = true, firstToy = true, rolls = { roll, pick, roll, pick } })
			sim:join(A, "Ann")
			sim:join(B, "Ben")
			sim:startRace()
			for _, id in ipairs({ A, B }) do
				expect(sim:completeLevel(id), "level one")
				local p = sim:player(id)
				local note = sim:lastNote(id, "ToyFound")
				eq(note.first, true, "the screen is told it is the first")
				expect(sim.core:powerLevel(p, "Zoom") > 0 or sim.core:powerLevel(p, "Dash") > 0, string.format("rolls %.3f %.2f: %s has a button power", roll, pick, note.toy))
				if kept[roll] then
					eq(note.rarity, kept[roll], "as rare as the roll allows")
				end
			end
			eq(sim:lastNote(A, "ToyFound").toy, sim:lastNote(B, "ToyFound").toy, "the same luck gives everybody the same")
		end
	end
	-- after that, toys are whatever falls
	local sim = TestKit.newSim({ tame = true, firstToy = true, rolls = { 0, 0, 0, 0.1 } })
	sim:join(A, "Ann")
	sim:join(B, "Ben")
	sim:startRace()
	expect(sim:completeLevel(A) and sim:completeLevel(A), "two levels")
	local second = sim:lastNote(A, "ToyFound")
	eq(second.first, false, "the second is not marked")
	eq(second.gains[1].power, "Swift", "and is not held to a button power: " .. second.toy)
	-- and with the setting off, the first is too
	sim = TestKit.newSim({ tame = true, rolls = { 0, 0.1 } })
	sim:join(A, "Ann")
	sim:join(B, "Ben")
	sim:startRace()
	expect(sim:completeLevel(A), "level one")
	eq(sim:lastNote(A, "ToyFound").gains[1].power, "HeadStart", "the old rule")
end)

-- Whole race ---------------------------------------------------------------------------------

test("four bots race a full game against the real reindeer, every rule checked on every step", function()
	local rolls = {}
	local seed = 12345
	for _ = 1, 400 do
		seed = (seed * 16807) % 2147483647
		table.insert(rolls, (seed - 1) / 2147483646)
	end
	local sim = TestKit.newSim({ rolls = rolls, seed = 5 })
	local bots = {}
	local kinds = {
		{ reaction = 0.3, hesitation = 0.3, tier = "green", powers = true },
		{ reaction = 0.4, hesitation = 0.4, tier = "red", powers = true },
		{ reaction = 0.5, hesitation = 0.5, tier = "green", powers = false, hides = true },
		{ reaction = 0.35, hesitation = 0.3, tier = "gold", powers = true },
	}
	for id, kind in ipairs(kinds) do
		sim:join(id, "Bot" .. id)
		bots[id] = BotSim.bot(sim, id, kind)
	end
	sim:startRace()
	local limit = sim.now + (sim.config.RACE_TIME_LIMIT_SECONDS - 5)
	local steps = 0
	while sim.core.phase == "Racing" and sim.now < limit do
		for _, bot in ipairs(bots) do
			bot:step()
		end
		sim:step()
		steps = steps + 1
		sim:checkInvariants()
		if steps % 15 == 0 then
			for level, region in ipairs(sim.layout.regions) do
				local deer = sim.core.deer[level]
				expect(deer.mode == "leap" or not Nav.blocked(region.nav, "deer", deer.x, deer.z), "reindeer inside something on level " .. level)
			end
		end
	end
	local progress = {}
	for id = 1, #kinds do
		table.insert(progress, sim:player(id).completed .. "/" .. sim:player(id).catches)
	end
	eq(sim.core.phase, "Results", "a full race finishes before the time limit (levels/catches: " .. table.concat(progress, " ") .. ")")
	eq(sim.core.endReason, "Won", "by somebody winning")
	local winner = sim:player(sim.core.winnerId)
	eq(winner.completed, #sim.config.LEVELS, "winner completed every level")
	local wins = 0
	for id = 1, #kinds do
		wins = wins + (sim.stats[id .. ":Wins"] or 0)
	end
	eq(wins, 1, "exactly one win recorded")
end)

-- Races that never finish ----------------------------------------------------------

test("time limit: the race ends when time runs out, nobody wins, and the rematch is clean", function()
	local sim = twoPlayerRace({
		tame = true,
		override = function(config)
			config.RACE_TIME_LIMIT_SECONDS = 120
			config.RACE_TIME_WARNING_SECONDS = 60
			config.RACE_IDLE_RESTART_SECONDS = 0
		end,
	})
	local core = sim.core
	local started = core.raceStartedAt
	near(core.raceEndsAt, started + 120, "the end time is known from the start", 1e-6)
	expect(sim:completeLevel(A), "A completes level 1")
	local index = sim:outGift(1)
	sim:goToGift(B, index)
	sim:advance(started + 55 - sim.now)
	eq(sim:countNotes(nil, "TimeWarning"), 0, "no warning with more than a minute left")
	sim:advance(10)
	eq(sim:countNotes(A, "TimeWarning"), 1, "A is warned once")
	eq(sim:countNotes(B, "TimeWarning"), 1, "B is warned once")
	sim:advance(started + 118 - sim.now)
	eq(sim:countNotes(A, "TimeWarning"), 1, "the warning is not repeated")
	expect(sim:grab(B, index), "B grabs a present two seconds before the end")
	eq(core.phase, "Racing", "still racing just before the limit")
	sim:advance(3)
	eq(core.phase, "Results", "time is up")
	eq(core.endReason, "TimeUp", "reason")
	eq(core.winnerId, nil, "nobody wins a race that ran out of time")
	eq(core.winnerName, nil, "no winner name")
	eq(core.standings[1].id, A, "the player who got furthest is listed first")
	eq(core.standings[1].completed, 1, "A's progress is shown")
	eq(core.standings[2].id, B, "B second")
	local b = sim:player(B)
	eq(b.gift, nil, "the carried present went back")
	sim:checkInvariants()
	eq(sim.stats[A .. ":Wins"], nil, "no win recorded")
	eq(sim.stats[B .. ":Wins"], nil, "no win recorded")
	eq(sim.stats[A .. ":BestTime"], nil, "no best time recorded")
	eq(sim.stats[A .. ":RacesPlayed"], 1, "the race still counts as played")
	eq(sim.stats[B .. ":TimesCaught"], nil, "time running out is not a catch")
	eq(sim:countNotes(A, "RaceOver"), 1, "A told once")
	eq(sim:countNotes(B, "RaceOver"), 1, "B told once")
	for _, e in ipairs(sim.notes) do
		if e.kind == "RaceOver" then
			eq(e.data.reason, "TimeUp", "players are told why it ended")
			eq(e.data.winner, nil, "no winner in the message")
		end
	end
	sim:advance(sim.config.RESULTS_SECONDS + sim.config.COUNTDOWN_SECONDS + 1)
	eq(core.phase, "Racing", "a new race starts by itself")
	eq(core.roundId, 2, "second round")
	for _, id in ipairs({ A, B }) do
		local p = sim:player(id)
		expect(p.racing and p.level == 1 and p.completed == 0 and #p.toys == 0 and p.lives == sim.config.LIVES, "round stats reset for " .. id)
		eq(p.speed, sim.config.BASE_SPEED, "speed reset")
	end
	near(core.raceEndsAt, core.raceStartedAt + 120, "the new race has its own full time", 1e-6)
	sim:advance(70)
	eq(sim:countNotes(A, "TimeWarning"), 2, "the new race gives its own warning")
end)

test("time limit: zero switches it off", function()
	local sim = twoPlayerRace({
		tame = true,
		override = function(config)
			config.RACE_TIME_LIMIT_SECONDS = 0
			config.RACE_IDLE_RESTART_SECONDS = 0
		end,
	})
	for _ = 1, 4 * 3 * 3600 do
		sim:step(0.25)
	end
	eq(sim.core.phase, "Racing", "still the same race after three hours")
	eq(sim.core.roundId, 1, "same round")
	eq(sim.core.raceEndsAt, 0, "no end time")
	eq(sim:countNotes(nil, "TimeWarning"), 0, "no warning")
end)

test("time limit: a win before the limit is a normal win, exactly once", function()
	local sim = twoPlayerRace({
		tame = true,
		override = function(config)
			config.RACE_TIME_LIMIT_SECONDS = 600
			config.RACE_IDLE_RESTART_SECONDS = 0
		end,
	})
	for _ = 1, #sim.config.LEVELS do
		expect(sim:completeLevel(A), "A completes a level")
	end
	eq(sim.core.phase, "Results", "A finished")
	eq(sim.core.endReason, "Won", "reason")
	eq(sim.core.winnerId, A, "A wins")
	sim:advance(sim.config.RESULTS_SECONDS - 2)
	eq(sim.core.phase, "Results", "results stay up")
	eq(sim.stats[A .. ":Wins"], 1, "one win")
	eq(sim:countNotes(B, "RaceOver"), 1, "told once")
end)

local function idleRace(players, more)
	local sim = TestKit.newSim({
		tame = true,
		override = function(config)
			config.RACE_TIME_LIMIT_SECONDS = 0
			config.RACE_IDLE_RESTART_SECONDS = 60
			config.RACE_IDLE_WARNING_SECONDS = 20
			if more then
				more(config)
			end
		end,
	})
	for id = 1, players do
		sim:join(id, "Player" .. id)
	end
	sim:startRace()
	return sim
end

test("abandoned race: a warning, then a fresh start; one racer walking keeps it going", function()
	local sim = idleRace(2)
	local core = sim.core
	sim:advance(35)
	eq(sim:countNotes(nil, "IdleWarning"), 0, "no warning yet")
	sim:advance(8)
	eq(sim:countNotes(A, "IdleWarning"), 1, "A warned")
	eq(sim:countNotes(B, "IdleWarning"), 1, "B warned")
	local pos = sim.pos[A]
	sim:walk(A, { x = pos.x + 6, z = pos.z }, 12, 5)
	sim:advance(35)
	eq(core.phase, "Racing", "one racer playing keeps the race alive")
	eq(core.roundId, 1, "same race")
	eq(sim:countNotes(nil, "IdleRestart"), 0, "no restart")
	sim:advance(10)
	eq(sim:countNotes(A, "IdleWarning"), 2, "warned again after going quiet again")
	sim:advance(20)
	eq(core.phase, "Countdown", "nobody playing: back to the countdown")
	eq(sim:countNotes(A, "IdleRestart"), 1, "A told")
	eq(sim:countNotes(B, "IdleRestart"), 1, "B told")
	eq(sim:countNotes(nil, "RaceOver"), 0, "no results screen and no winner for an abandoned race")
	eq(sim.stats[A .. ":RacesPlayed"], nil, "an abandoned race is not counted")
	sim:advance(sim.config.COUNTDOWN_SECONDS + 1)
	eq(core.phase, "Racing", "a new race starts")
	eq(core.roundId, 2, "second round")
	sim:checkInvariants()
end)

test("abandoned race: using a power button counts as playing; shuffling on the spot does not", function()
	local sim = idleRace(2)
	sim:advance(30)
	sim:player(A).powers.Zoom = 1
	expect(sim:power(A, "Zoom"), "A uses a power")
	sim:advance(45)
	eq(sim.core.phase, "Racing", "the button press restarted the clock")
	local home = { x = sim.pos[B].x, z = sim.pos[B].z }
	for i = 1, 30 * 30 do
		sim:put(B, { x = home.x + (i % 2) * 1.5, z = home.z })
		sim:step()
	end
	eq(sim.core.phase, "Countdown", "fidgeting does not keep an abandoned race alive")
end)

test("abandoned race: players who were waiting get the next turn", function()
	local sim = idleRace(7, noLateJoin)
	local core = sim.core
	local n = sim.config.MAX_RACERS
	eq(sim:player(n + 1).racing, false, "the last player waits")
	sim:advance(61)
	eq(core.phase, "Countdown", "restart")
	sim:advance(sim.config.COUNTDOWN_SECONDS + 1)
	eq(core.phase, "Racing", "new race")
	eq(sim:player(n + 1).racing, true, "the player who waited now races")
	local sitting = 0
	for id = 1, n do
		if not sim:player(id).racing then
			sitting = sitting + 1
		end
	end
	eq(sitting, 1, "one of the players who were away sits this one out")
end)

test("abandoned race: every racer leaves; a waiting player gets a fresh race, an empty server goes quiet", function()
	local sim = twoPlayerRace({ tame = true, override = noLateJoin })
	local core = sim.core
	sim:join(C, "Cat") -- arrives mid-race and waits
	local index = carry(sim, A)
	sim:leave(A)
	sim:leave(B)
	sim:step()
	eq(core.phase, "Countdown", "the waiting player gets a countdown")
	eq(core.gifts[1][index].owner, nil, "the present went back")
	sim:advance(sim.config.CHALLENGER_COUNTDOWN_SECONDS + 1)
	eq(core.phase, "Racing", "racing")
	local c = sim:player(C)
	expect(c.racing and c.slot == 1 and core.practice, "the remaining player has a practice run")
	index = carry(sim, C)
	sim:leave(C)
	sim:step()
	eq(core.phase, "Waiting", "nobody here")
	eq(core.gifts[1][index].owner, nil, "nothing left owned")
	eq(core.deer[1].mode, "sleep", "reindeer asleep")
	sim:join(A, "Ann")
	sim:step()
	eq(core.phase, "Countdown", "a new arrival starts a countdown")
	sim:advance(sim.config.COUNTDOWN_SECONDS + 1)
	eq(core.phase, "Racing", "and a clean race")
	sim:checkInvariants()
end)

local RaceCoreSpec = {}

function RaceCoreSpec.run(only)
	return TestKit.run("RaceCore rules", cases, only)
end

return RaceCoreSpec
