--[[
	Reindeer Run - rule tests for RaceCore.

	These exercise the pure rule engine with a fake clock and fake positions.
	They prove the RULES; they do not prove Roblox-side behaviour (prompts,
	physics, replication, GUI) - that is covered by Tests/PlaySession.luau.

	Grouped by the acceptance checklist in CLAUDE.md.
]]

local TestKit = require(script.Parent:WaitForChild("TestKit"))
local expect, eq, near = TestKit.expect, TestKit.eq, TestKit.near

local A, B, C = 1, 2, 3

local function twoPlayerRace(options)
	local sim = TestKit.newSim(options or { tame = true })
	sim:join(A, "Ann")
	sim:join(B, "Ben")
	sim:startRace()
	return sim
end

-- Get player `id` caught by parking the reindeer on top of them.
local function forceCatch(sim, id)
	local p = sim:player(id)
	local level = p.level
	sim:goToGift(id, 1)
	expect(sim:grab(id, 1))
	local deer = sim.core.deer[level]
	local arena = sim.layout.arenas[level]
	local before = sim.teleports[id] or 0
	for _ = 1, 200 do
		local pos = sim.pos[id]
		deer.x, deer.z = pos.x - arena.cx, pos.z - arena.cz - 1
		sim:step()
		if (sim.teleports[id] or 0) ~= before then
			break
		end
	end
	sim:advance(0.6)
end

local cases = {}
local function test(name, fn)
	table.insert(cases, { name, fn })
end

-- Start / lobby ---------------------------------------------------------------

test("two players start at separate bases with equal stats", function()
	local sim = twoPlayerRace()
	local a, b = sim:player(A), sim:player(B)
	expect(a.racing and b.racing, "both should be racing")
	expect(a.slot ~= b.slot, "bases must differ")
	eq(sim.core.practice, false, "two players is a real race")
	for _, key in ipairs({ "level", "lives", "speed", "grace", "completed" }) do
		eq(a[key], b[key], "equal " .. key)
	end
	eq(a.speed, sim.config.BASE_SPEED, "base speed")
	eq(a.lives, 3, "three lives")
	local ha, hb = sim.layout.bases[a.slot].home, sim.layout.bases[b.slot].home
	near(sim.pos[A].x, ha.x, "A at own base x", 0.01)
	near(sim.pos[B].z, hb.z, "B at own base z", 0.01)
	expect(math.abs(ha.x - hb.x) + math.abs(ha.z - hb.z) > 20, "bases are apart")
end)

local function noLateJoin(config)
	config.LATE_JOIN = false
end

test("a late joiner joins the running race at once: level one, own workshop, equal start", function()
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
	local home = sim.layout.bases[c.slot].home
	near(sim.pos[C].x, home.x, "placed at their workshop", 0.01)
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
	near(sim.pos[99].x, sim.layout.bases[2].home.x, "placed at it", 0.01)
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
	forceCatch(sim, A)
	eq(sim:player(A).lives, 2, "caught once")
	-- leaves while carrying an unsecured present: that costs the same as a catch
	sim:goToGift(A, 1)
	expect(sim:grab(A, 1))
	sim:leave(A)
	eq(sim.core.gifts[2][1].owner, nil, "the present went back")
	sim:advance(3)
	sim:join(A, "Ann")
	sim:advance(1)
	local a = sim:player(A)
	eq(a.racing, true, "back in the same race")
	eq(a.slot, slot, "same workshop")
	eq(a.level, 2, "same level")
	eq(#a.toys, 1, "same toys")
	eq(a.lives, 1, "leaving with a present cost a life")
	eq(a.gift, nil, "and the present")
	eq(sim:countNotes(B, "RacerJoined"), 1, "the others are told")
	-- third strike by leaving: the time-out is still running when they return
	sim:goToGift(A, 1)
	expect(sim:grab(A, 1))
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
end)

test("with late joining switched off, a late joiner waits for the next race, then races", function()
	local sim = twoPlayerRace({ tame = true, override = noLateJoin })
	sim:join(C, "Cat")
	sim:advance(1)
	local c = sim:player(C)
	eq(c.racing, false, "late joiner is not racing")
	eq(sim.core.phase, "Racing", "race continues")
	eq(sim.core:objective(C), "Spectate", "late joiner spectates")
	local ok, why = sim:enter(C, 1)
	eq(ok, false, "late joiner cannot use gates")
	eq(why, "NotARacer", "reason")
	-- finish the race quickly with A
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
	sim:advance(sim.config.CHALLENGER_COUNTDOWN_SECONDS + 0.5)
	eq(sim.core.phase, "Racing", "real race")
	eq(sim.core.practice, false, "not practice any more")
	expect(sim:player(A).racing and sim:player(B).racing, "both race")
end)

test("more players than bases: whoever sat out goes first next time", function()
	local sim = TestKit.newSim({ tame = true })
	for id = 1, 5 do
		sim:join(id, "P" .. id)
	end
	sim:startRace()
	local racing = 0
	for id = 1, 5 do
		if sim:player(id).racing then
			racing = racing + 1
		end
	end
	eq(racing, 4, "four racers")
	eq(sim:player(5).racing, false, "fifth waits")
	for _ = 1, #sim.config.LEVELS do
		expect(sim:completeLevel(1))
	end
	sim:advance(sim.config.RESULTS_SECONDS + sim.config.COUNTDOWN_SECONDS + 1)
	eq(sim.core.phase, "Racing", "next race")
	expect(sim:player(5).racing, "the player who sat out now races")
	eq(sim:player(5).slot, 1, "and was seated first")
end)

-- Presents ---------------------------------------------------------------------

test("picking up a present wakes the reindeer after the grace period", function()
	local sim = twoPlayerRace({})
	local deer = sim.core.deer[1]
	sim:goToGift(A, 3)
	eq(deer.mode, "sleep", "reindeer sleeps until a present is taken")
	expect(sim:grab(A, 3))
	sim:step()
	eq(deer.mode, "waking", "reindeer wakes on pickup")
	sim:advance(sim.config.BASE_GRACE + 0.1)
	eq(deer.mode, "chase", "reindeer chases after the grace period")
	local hx, hz = deer.x, deer.z
	sim:advance(0.5)
	expect(math.abs(deer.x - hx) + math.abs(deer.z - hz) > 1, "reindeer is moving")
end)

test("a present cannot be duplicated by competing pickups", function()
	local sim = twoPlayerRace()
	sim:goToGift(A, 3)
	sim:goToGift(B, 3)
	local okA = sim:grab(A, 3)
	local okB, whyB = sim:grab(B, 3)
	eq(okA, true, "first grab wins")
	eq(okB, false, "second grab is refused")
	eq(whyB, "AlreadyTaken", "reason")
	eq(sim.core.gifts[1][3].owner, A, "owner is the first player")
	local okAgain, whyAgain = sim:grab(A, 4)
	eq(okAgain, false, "one present at a time")
	eq(whyAgain, "AlreadyCarrying", "reason")
	sim:checkInvariants()
end)

test("a catch removes the present and exactly one life", function()
	local sim = twoPlayerRace()
	forceCatch(sim, A)
	local a = sim:player(A)
	eq(a.lives, 2, "one life lost")
	eq(a.gift, nil, "present removed")
	eq(sim.core.gifts[1][1].owner, nil, "present is back in the paddock")
	eq(a.inArena, false, "returned to base")
	eq(a.level, 1, "level unchanged")
	near(sim.pos[A].x, sim.layout.bases[a.slot].home.x, "at base", 0.01)
	eq(sim:countNotes(A, "Caught"), 1, "one caught message")
	eq(sim:player(B).lives, 3, "other player unaffected")
	sim:checkInvariants()
end)

test("crossing the safe line secures the present and stops catches", function()
	local sim = twoPlayerRace({})
	sim:goToGift(A, 3)
	expect(sim:grabAndRun(A, 3), "careful present escapes Comet on a straight run")
	local a = sim:player(A)
	eq(a.secured, true, "secured")
	eq(a.inArena, false, "out of the paddock")
	eq(sim.core:carryState(A), "Secured", "carry state")
	-- park the reindeer right on the player's old position: nothing may happen
	local deer = sim.core.deer[1]
	deer.mode = "chase"
	sim:advance(3)
	eq(a.lives, 3, "no life lost after crossing")
	expect(a.gift ~= nil, "still has the present")
	local arena = sim.layout.arenas[1]
	expect(deer.z <= arena.safeZ - sim.config.DEER_SAFE_MARGIN + 1e-6, "reindeer never enters the safe zone")
end)

test("only your own base opens your own secured present", function()
	local sim = twoPlayerRace()
	local a, b = sim:player(A), sim:player(B)
	sim:goToGift(A, 3)
	expect(sim:grabAndRun(A, 3))
	sim:advance(0.6)
	-- at the other player's chest
	sim:put(A, sim.layout.bases[b.slot].chest)
	local ok, why = sim:open(A, b.slot)
	eq(ok, false, "cannot open at another base")
	eq(why, "NotYourBase", "reason")
	-- the other player cannot open it either
	sim:put(B, sim.layout.bases[a.slot].chest)
	ok, why = sim:open(B, a.slot)
	eq(ok, false, "other player cannot open at my base")
	ok, why = sim:open(B, b.slot)
	eq(ok, false, "other player has nothing to open")
	eq(why, "NoSecuredPresent", "reason")
	-- too far from my own chest
	sim:put(A, { x = sim.layout.bases[a.slot].chest.x + 40, z = sim.layout.bases[a.slot].chest.z })
	ok, why = sim:open(A, a.slot)
	eq(ok, false, "too far")
	eq(why, "TooFar", "reason")
	-- correct
	sim:put(A, sim.layout.bases[a.slot].chest)
	ok = sim:open(A, a.slot)
	eq(ok, true, "opens at own base")
	eq(a.level, 2, "exactly one level unlocked")
	eq(#a.toys, 1, "one toy")
	ok = sim:open(A, a.slot)
	eq(ok, false, "cannot open twice")
	eq(a.level, 2, "still level two")
	sim:checkInvariants()
end)

test("a carried (unsecured) present cannot be opened", function()
	local sim = twoPlayerRace()
	sim:goToGift(A, 3)
	expect(sim:grab(A, 3))
	local a = sim:player(A)
	local ok, why = sim.core:requestOpen(A, a.slot, sim.layout.bases[a.slot].chest, sim.now)
	eq(ok, false, "must cross the safe line first")
	eq(why, "NoSecuredPresent", "reason")
end)

-- Lives / time-out -----------------------------------------------------------------

test("third catch gives a ten second time-out, then three lives; progress kept", function()
	local sim = twoPlayerRace({ tame = true, rolls = { 0.99, 0 } }) -- first toy is Epic
	expect(sim:completeLevel(A), "level one done")
	local a = sim:player(A)
	local speed, grace, toys = a.speed, a.grace, #a.toys
	eq(a.level, 2, "on level two")
	forceCatch(sim, A)
	forceCatch(sim, A)
	eq(a.lives, 1, "one life left")
	eq(a.timeoutUntil, 0, "no time-out yet")
	forceCatch(sim, A)
	eq(a.lives, 0, "no lives")
	expect(a.timeoutUntil > 0, "time-out started")
	near(a.timeoutUntil - sim.now, sim.config.TIMEOUT_SECONDS - 0.6, "about ten seconds", 0.2)
	local frozenSpeed, frozen = sim.core:desiredSpeed(A)
	eq(frozenSpeed, 0, "cannot move in time-out")
	eq(frozen, true, "frozen flag")
	sim:put(A, sim.layout.bases[a.slot].gate)
	local ok, why = sim:enter(A)
	eq(ok, false, "gate refused during time-out")
	eq(why, "TimedOut", "reason")
	sim:advance(sim.config.TIMEOUT_SECONDS - 2)
	expect(a.timeoutUntil > 0, "still timed out after eight seconds")
	sim:advance(2)
	eq(a.timeoutUntil, 0, "time-out over")
	eq(a.lives, 3, "three lives restored")
	eq(a.level, 2, "level kept")
	eq(#a.toys, toys, "toys kept")
	eq(a.speed, speed, "speed kept")
	eq(a.grace, grace, "grace kept")
	eq(sim:countNotes(A, "Timeout"), 1, "one time-out message")
	ok = sim:enter(A)
	eq(ok, true, "can play again")
end)

test("resetting while carrying counts as a catch (no penalty bypass)", function()
	local sim = twoPlayerRace({})
	sim:goToGift(A, 1)
	expect(sim:grab(A, 1))
	sim:advance(0.2)
	sim:die(A)
	local a = sim:player(A)
	eq(a.lives, 2, "life lost on reset")
	eq(a.gift, nil, "present returned")
	eq(sim.core.gifts[1][1].owner, nil, "present available again")
	sim:advance(1)
	sim:respawn(A)
	sim:advance(0.6)
	near(sim.pos[A].x, sim.layout.bases[a.slot].home.x, "respawns at base", 0.01)
	eq(a.inArena, false, "not in paddock")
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
	eq(sim.core:desiredSpeed(A), 0, "still frozen after respawn")
	sim:advance(sim.config.TIMEOUT_SECONDS)
	eq(a.lives, 3, "lives back after the full time-out")
	-- secured present survives a reset
	sim:goToGift(A, 3)
	expect(sim:grabAndRun(A, 3))
	sim:advance(0.6)
	sim:die(A)
	sim:advance(0.5)
	sim:respawn(A)
	sim:advance(0.6)
	eq(sim.core:carryState(A), "Secured", "secured present kept")
	eq(a.lives, 3, "no penalty for dying at base")
	sim:put(A, sim.layout.bases[a.slot].chest)
	expect(sim:open(A), "can still open it")
	sim:checkInvariants()
end)

test("disconnecting returns the present and frees the base", function()
	local sim = twoPlayerRace()
	sim:goToGift(A, 2)
	expect(sim:grab(A, 2))
	sim:leave(A)
	eq(sim.core.gifts[1][2].owner, nil, "present returned on disconnect")
	sim:step()
	eq(sim.core.phase, "Racing", "the other player keeps playing")
	eq(sim.core.practice, true, "as practice, because they are alone")
	eq(sim:countNotes(B, "NowPractice"), 1, "told once")
	sim:goToGift(B, 2)
	expect(sim:grab(B, 2), "the returned present can be taken by someone else")
	sim:checkInvariants()
	sim:leave(B)
	sim:step()
	eq(sim.core.phase, "Waiting", "empty server waits")
	eq(sim.core.gifts[1][2].owner, nil, "all presents reset")
end)

-- Abuse -----------------------------------------------------------------------------

test("gate, grab and open distance checks", function()
	local sim = twoPlayerRace()
	local a, b = sim:player(A), sim:player(B)
	sim:put(A, { x = sim.layout.bases[a.slot].gate.x + 60, z = sim.layout.bases[a.slot].gate.z })
	local ok, why = sim:enter(A)
	eq(ok, false, "gate refused from far away")
	eq(why, "TooFar", "reason")
	sim:put(A, sim.layout.bases[b.slot].gate)
	ok, why = sim:enter(A, b.slot)
	eq(ok, false, "cannot use another player's gate")
	eq(why, "NotYourBase", "reason")
	-- grab while not in a paddock
	ok, why = sim:grab(A, 1)
	eq(ok, false, "cannot grab from the village")
	eq(why, "WrongPaddock", "reason")
	-- enter properly, then try to grab from the entrance (far away)
	sim:put(A, sim.layout.bases[a.slot].gate)
	expect(sim:enter(A))
	ok, why = sim:grab(A, 1)
	eq(ok, false, "cannot act while travelling")
	eq(why, "Travelling", "reason")
	sim:advance(0.6)
	ok, why = sim:grab(A, 1)
	eq(ok, false, "present too far")
	eq(why, "TooFar", "reason")
	-- a present from a different level
	ok, why = sim:grab(A, 1, 2)
	eq(ok, false, "wrong level refused")
	eq(why, "WrongPaddock", "reason")
	ok, why = sim:grab(A, 99)
	eq(ok, false, "unknown present refused")
	-- cannot re-enter while inside
	ok, why = sim:enter(A)
	eq(ok, false, "already inside")
end)

test("teleporting to the safe line is rejected and penalised", function()
	local sim = twoPlayerRace()
	local a = sim:player(A)
	sim:goToGift(A, 3)
	expect(sim:grab(A, 3))
	sim:step()
	local arena = sim.layout.arenas[1]
	-- a cheater moves ~60 studs in one frame
	sim:put(A, { x = sim.pos[A].x, z = arena.cz + arena.safeZ + 2 })
	sim:step()
	eq(a.secured, false, "teleport did not secure the present")
	eq(a.gift, nil, "present taken away")
	eq(a.lives, 2, "counts as a catch")
	eq(sim.core.gifts[1][3].owner, nil, "present back in the paddock")
	sim:advance(0.6)
	near(sim.pos[A].x, sim.layout.bases[a.slot].home.x, "sent home", 0.01)
end)

test("leaving the paddock sideways returns you; with a present it is a catch", function()
	local sim = twoPlayerRace()
	local a = sim:player(A)
	sim:put(A, sim.layout.bases[a.slot].gate)
	expect(sim:enter(A))
	sim:advance(0.6)
	local arena = sim.layout.arenas[1]
	local result = sim:walk(A, { x = arena.cx + arena.halfW + 20, z = sim.pos[A].z }, a.speed, 30)
	eq(result, "teleported", "returned when leaving the paddock")
	eq(a.lives, 3, "no penalty without a present")
	eq(a.inArena, false, "not in paddock")
	sim:advance(0.6)
	sim:goToGift(A, 3)
	expect(sim:grab(A, 3))
	result = sim:walk(A, { x = arena.cx - arena.halfW - 20, z = sim.pos[A].z }, a.speed, 30)
	eq(result, "teleported", "returned")
	eq(a.lives, 2, "penalty when leaving with a present")
	sim:checkInvariants()
end)

test("normal running and a lag spike do not trip the movement check", function()
	local sim = twoPlayerRace()
	local a = sim:player(A)
	sim:put(A, sim.layout.bases[a.slot].gate)
	expect(sim:enter(A))
	sim:advance(0.6)
	local arena = sim.layout.arenas[1]
	-- run at full speed with a bumpy frame rate
	for i = 1, 120 do
		local dt = (i % 7 == 0) and 0.12 or 1 / 60
		local pos = sim.pos[A]
		sim.pos[A] = { x = pos.x, y = pos.y, z = pos.z - a.speed * dt }
		sim:step(dt)
	end
	eq(a.inArena, true, "still in the paddock after running normally")
	-- 1.5 second freeze followed by a catch-up jump
	sim:advance(1.5)
	local pos = sim.pos[A]
	sim.pos[A] = { x = pos.x + a.speed * 1.5, y = pos.y, z = pos.z }
	sim:step()
	eq(a.inArena, true, "lag catch-up is tolerated")
	eq(arena ~= nil, true, "sanity")
end)

-- Toys ------------------------------------------------------------------------------

test("common, rare and epic toys have distinct, capped effects", function()
	local function openWith(roll)
		local sim = twoPlayerRace({ tame = true, rolls = { roll, 0 } })
		expect(sim:completeLevel(A))
		return sim, sim:player(A)
	end
	local config
	local sim, a = openWith(0.10)
	config = sim.config
	near(a.speed, config.BASE_SPEED + 0.4, "common speed")
	near(a.grace, config.BASE_GRACE, "common grace")
	eq(a.toys[1], "Train", "first common toy")
	sim, a = openWith(0.80)
	near(a.speed, config.BASE_SPEED + 0.8, "rare speed")
	near(a.grace, config.BASE_GRACE + 0.2, "rare grace")
	eq(a.toys[1], "SnowGlobe", "first rare toy")
	sim, a = openWith(0.97)
	near(a.speed, config.BASE_SPEED + 1.2, "epic speed")
	near(a.grace, config.BASE_GRACE + 0.5, "epic grace")
	eq(a.toys[1], "Sleigh", "first epic toy")
	eq(sim:countNotes(A, "ToyFound"), 1, "toy announcement")
	eq(sim.stats[A .. ":Toy:Sleigh"], 1, "collection stat")
	-- caps: six epics in a row
	local rolls = {}
	for _ = 1, 20 do
		table.insert(rolls, 0.99)
	end
	sim = twoPlayerRace({ tame = true, rolls = rolls })
	for _ = 1, 6 do
		expect(sim:completeLevel(A))
	end
	a = sim:player(A)
	near(a.speed, config.MAX_SPEED, "speed is capped")
	near(a.grace, config.MAX_GRACE, "grace is capped")
	sim:checkInvariants()
end)

test("toy chances add up and every rarity has a toy", function()
	local sim = TestKit.newSim({})
	local total = 0
	for _, name in ipairs(sim.config.RARITY_ORDER) do
		total = total + sim.config.RARITIES[name].chance
		local found = false
		for _, toy in ipairs(sim.config.TOYS) do
			if toy.rarity == name then
				found = true
			end
		end
		expect(found, "rarity " .. name .. " has at least one toy")
	end
	near(total, 1, "chances add up to one")
end)

-- Progression / winning ---------------------------------------------------------------

test("first player to finish the final level wins exactly once; rematch resets everything", function()
	local sim = twoPlayerRace({ tame = true })
	local a, b = sim:player(A), sim:player(B)
	local levels = #sim.config.LEVELS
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
	eq(sim.core.standings[1].id, A, "standings: winner first")
	eq(sim.core.standings[2].id, B, "standings: second")
	eq(sim.core.standings[2].completed, 1, "standings: progress shown")
	-- nothing can be done during results
	sim:put(B, sim.layout.bases[b.slot].gate)
	local ok = sim:enter(B)
	eq(ok, false, "no actions during results")
	-- the winner cannot win again
	ok = sim:open(A)
	eq(ok, false, "cannot open again")
	eq(sim.stats[A .. ":Wins"], 1, "still one win")
	-- rematch
	sim:advance(sim.config.RESULTS_SECONDS + 0.2)
	eq(sim.core.phase, "Countdown", "countdown to rematch")
	for _, p in ipairs({ a, b }) do
		eq(p.level, 1, "level reset")
		eq(p.lives, 3, "lives reset")
		eq(p.speed, sim.config.BASE_SPEED, "speed reset")
		eq(p.grace, sim.config.BASE_GRACE, "grace reset")
		eq(#p.toys, 0, "toys reset")
		eq(p.completed, 0, "completed reset")
		eq(p.gift, nil, "no present")
	end
	sim:advance(sim.config.COUNTDOWN_SECONDS + 0.5)
	eq(sim.core.phase, "Racing", "rematch running")
	eq(sim.core.roundId, 2, "second round")
	eq(sim.core.winnerId, nil, "no winner yet")
	sim:checkInvariants()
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
end)

-- Reindeer ------------------------------------------------------------------------------

test("the reindeer catches a carrier who stands still, then walks home and sleeps", function()
	local sim = twoPlayerRace({})
	local a = sim:player(A)
	local deer = sim.core.deer[1]
	sim:goToGift(A, 1)
	expect(sim:grab(A, 1))
	sim:advance(4)
	eq(a.lives, 2, "caught while standing next to the reindeer")
	sim:advance(20)
	eq(deer.mode, "sleep", "reindeer went back to sleep")
	local home = sim.layout.arenas[1].deerHome
	near(deer.x, home.x, "home x", 0.01)
	near(deer.z, home.z, "home z", 0.01)
end)

test("the reindeer chases the nearest carrier and ignores players without presents", function()
	local sim = twoPlayerRace({})
	local deer = sim.core.deer[1]
	sim:goToGift(B, 1) -- B stands beside the reindeer without grabbing
	sim:goToGift(A, 4)
	expect(sim:grab(A, 4))
	sim:advance(sim.config.BASE_GRACE + 0.3)
	eq(deer.targetId, A, "targets the carrier")
	sim:advance(1)
	eq(sim:player(B).lives, 3, "bystander is never caught")
end)

test("later reindeer charge; charges end at the safe zone edge", function()
	local sim = twoPlayerRace({})
	local a = sim:player(A)
	local donner = 3
	for index, level in ipairs(sim.config.LEVELS) do
		if level.name == "Donner" then
			donner = index
		end
	end
	a.level = donner -- white-box: skip ahead to the first charging reindeer
	local deer = sim.core.deer[donner]
	sim:goToGift(A, 1)
	expect(sim:grab(A, 1))
	local sawWindup, sawCharge = false, false
	local arena = sim.layout.arenas[donner]
	for _ = 1, 300 do
		local pos = sim.pos[A]
		if not pos or not a.inArena then
			break
		end
		sim.pos[A] = { x = pos.x, y = pos.y, z = pos.z + a.speed * sim.dt }
		sim:step()
		sawWindup = sawWindup or deer.mode == "windup"
		sawCharge = sawCharge or deer.mode == "charge"
		expect(deer.z <= arena.safeZ - sim.config.DEER_SAFE_MARGIN + 1e-6, "reindeer stays out of the safe zone")
		expect(math.abs(deer.x) <= arena.halfW, "reindeer stays inside the fence")
	end
	expect(sawWindup, "Donner telegraphs a charge")
	expect(sawCharge, "Donner charges")
end)

test("reindeer never ends up inside a prop", function()
	local sim = twoPlayerRace({})
	local a = sim:player(A)
	for level = 1, #sim.config.LEVELS do
		local arena = sim.layout.arenas[level]
		local deer = sim.core.deer[level]
		for _, o in ipairs(arena.obstacles) do
			-- aim straight through the middle of every prop
			deer.x, deer.z = o.x, o.z - o.r - sim.config.DEER_RADIUS - 2
			for _ = 1, 60 do
				sim.core:_moveDeer(level, deer, 0, 1, 0.3, o.x, o.z + 30)
				local d = math.sqrt((deer.x - o.x) ^ 2 + (deer.z - o.z) ^ 2)
				expect(d >= o.r + sim.config.DEER_RADIUS - 0.35, "inside a prop on level " .. level)
			end
			expect(deer.z > o.z, "reindeer got around the prop on level " .. level)
		end
		sim.core:_resetDeer(level)
	end
	eq(a.lives, 3, "sanity")
end)

test("layout sanity: presents and props are inside every paddock", function()
	local sim = TestKit.newSim({})
	eq(#sim.layout.arenas, #sim.config.LEVELS, "one paddock per level")
	for level, arena in ipairs(sim.layout.arenas) do
		expect(#arena.gifts >= sim.config.MAX_RACERS, "enough presents for every racer on level " .. level)
		for _, g in ipairs(arena.gifts) do
			expect(math.abs(g.x) < arena.halfW - 3, "present x inside")
			expect(g.z > -arena.halfD + 3 and g.z < arena.safeZ - 10, "present z inside")
		end
		eq(#arena.obstacles, sim.config.LEVELS[level].obstacles, "all props placed on level " .. level)
		for _, o in ipairs(arena.obstacles) do
			expect(math.abs(o.x) < arena.halfW and o.z < arena.safeZ - 6, "prop inside and clear of the safe strip")
		end
	end
	for i, base in ipairs(sim.layout.bases) do
		for j, other in ipairs(sim.layout.bases) do
			if i ~= j then
				local d = math.sqrt((base.x - other.x) ^ 2 + (base.z - other.z) ^ 2)
				expect(d > sim.config.BASE_SIZE + 6, "bases do not overlap")
			end
		end
		local gateToHome = math.sqrt((base.gate.x - base.home.x) ^ 2 + (base.gate.z - base.home.z) ^ 2)
		expect(gateToHome < 20, "gate is close to the base spawn")
	end
end)

-- Whole race ---------------------------------------------------------------------------------

test("two bots race a full game against the real reindeer", function()
	local rolls = {}
	local seed = 12345
	for _ = 1, 400 do
		seed = (seed * 16807) % 2147483647
		table.insert(rolls, (seed - 1) / 2147483646)
	end
	local sim = TestKit.newSim({ rolls = rolls })
	sim:join(A, "Ann")
	sim:join(B, "Ben")
	sim:startRace()
	-- Simple state-machine bots, stepped together, invariants checked every frame.
	local function botStep(id, preferred)
		local p = sim:player(id)
		local pos = sim.pos[id]
		if not p or not p.racing or not pos or p.pending or p.timeoutUntil > 0 then
			return
		end
		local base = sim.layout.bases[p.slot]
		local function moveTo(target, speed)
			local dx, dz = target.x - pos.x, target.z - pos.z
			local d = math.sqrt(dx * dx + dz * dz)
			if d < 0.5 then
				return true
			end
			local stepLength = math.min(d, speed * sim.dt)
			sim.pos[id] = { x = pos.x + dx / d * stepLength, y = pos.y, z = pos.z + dz / d * stepLength }
			return false
		end
		if p.gift and p.secured then
			if moveTo(base.chest, p.speed) then
				sim:open(id)
			end
		elseif p.gift then
			-- run for the safe line, but step out of the danger lane when the
			-- reindeer telegraphs a charge (what a player is expected to learn)
			local arena = sim.layout.arenas[p.level]
			local deer = sim.core.deer[p.level]
			local target = { x = pos.x, z = arena.cz + arena.safeZ + 3 }
			if deer.mode == "windup" or deer.mode == "charge" then
				local lx, lz = pos.x - arena.cx, pos.z - arena.cz
				local perpX, perpZ = -deer.dirZ, deer.dirX
				local offset = (lx - deer.x) * perpX + (lz - deer.z) * perpZ
				if math.abs(offset) < 6.5 then
					local side = offset >= 0 and 1 or -1
					if math.abs(lx + perpX * side * 8) > arena.halfW - 2 then
						side = -side
					end
					target = { x = pos.x + perpX * side * 10, z = pos.z + perpZ * side * 10 }
				end
			end
			moveTo(target, p.speed)
		elseif p.inArena then
			local index = preferred
			if sim.core.gifts[p.level][index].owner ~= nil then
				index = preferred == 3 and 4 or 3
			end
			local gift = sim:giftWorld(p.level, index)
			if moveTo({ x = gift.x, z = gift.z + 3 }, p.speed) then
				sim:grab(id, index)
			end
		else
			if moveTo(base.gate, p.speed) then
				sim:enter(id)
			end
		end
	end
	local limit = sim.now + 45 * 60
	while sim.core.phase == "Racing" and sim.now < limit do
		botStep(A, 3)
		botStep(B, 4)
		sim:step()
		sim:checkInvariants()
	end
	eq(sim.core.phase, "Results", "a full race finishes (took " .. math.floor(sim.now - 100) .. " simulated seconds)")
	expect(sim.core.winnerId == A or sim.core.winnerId == B, "somebody won")
	local winner = sim:player(sim.core.winnerId)
	eq(winner.completed, #sim.config.LEVELS, "winner completed every level")
	eq((sim.stats[A .. ":Wins"] or 0) + (sim.stats[B .. ":Wins"] or 0), 1, "exactly one win recorded")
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
	expect(sim:completeLevel(A, 3), "A completes level 1")
	sim:goToGift(B, 4)
	sim:advance(started + 55 - sim.now)
	eq(sim:countNotes(nil, "TimeWarning"), 0, "no warning with more than a minute left")
	sim:advance(10)
	eq(sim:countNotes(A, "TimeWarning"), 1, "A is warned once")
	eq(sim:countNotes(B, "TimeWarning"), 1, "B is warned once")
	sim:advance(started + 118 - sim.now)
	eq(sim:countNotes(A, "TimeWarning"), 1, "the warning is not repeated")
	expect(sim:grab(B, 4), "B grabs a present two seconds before the end")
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
	eq(b.inArena, false, "nobody is left in a paddock")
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
		expect(sim:completeLevel(A, 3), "A completes a level")
	end
	eq(sim.core.phase, "Results", "A finished")
	eq(sim.core.endReason, "Won", "reason")
	eq(sim.core.winnerId, A, "A wins")
	sim:advance(sim.config.RESULTS_SECONDS - 2)
	eq(sim.core.phase, "Results", "results stay up")
	eq(sim.stats[A .. ":Wins"], 1, "one win")
	eq(sim:countNotes(B, "RaceOver"), 1, "told once")
end)

local function idleRace(players)
	local sim = TestKit.newSim({
		tame = true,
		override = function(config)
			config.RACE_TIME_LIMIT_SECONDS = 0
			config.RACE_IDLE_RESTART_SECONDS = 60
			config.RACE_IDLE_WARNING_SECONDS = 20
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
	-- A wakes up and walks a few steps; B stays away from the keyboard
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

test("abandoned race: using a prompt counts as playing; shuffling on the spot does not", function()
	local sim = idleRace(2)
	sim:advance(30)
	sim:put(A, sim.layout.bases[sim:player(A).slot].gate)
	expect(sim:enter(A), "A uses the gate")
	sim:advance(45)
	eq(sim.core.phase, "Racing", "the gate press restarted the clock")
	-- now both only fidget (less than the distance that counts as walking)
	local home = { x = sim.pos[B].x, z = sim.pos[B].z }
	for i = 1, 30 * 30 do
		sim:put(B, { x = home.x + (i % 2) * 1.5, z = home.z })
		sim:step()
	end
	eq(sim.core.phase, "Countdown", "fidgeting does not keep an abandoned race alive")
end)

test("abandoned race: players who were waiting get the next turn", function()
	local sim = idleRace(5)
	local core = sim.core
	eq(sim:player(5).racing, false, "the fifth player waits")
	sim:advance(61)
	eq(core.phase, "Countdown", "restart")
	sim:advance(sim.config.COUNTDOWN_SECONDS + 1)
	eq(core.phase, "Racing", "new race")
	eq(sim:player(5).racing, true, "the player who waited now races")
	local sitting = 0
	for id = 1, 4 do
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
	sim:goToGift(A, 3)
	expect(sim:grab(A, 3), "A is carrying when they leave")
	sim:leave(A)
	sim:leave(B)
	sim:step()
	eq(core.phase, "Countdown", "the waiting player gets a countdown")
	eq(core.gifts[1][3].owner, nil, "the present went back")
	sim:advance(sim.config.CHALLENGER_COUNTDOWN_SECONDS + 1)
	eq(core.phase, "Racing", "racing")
	local c = sim:player(C)
	expect(c.racing and c.slot == 1 and core.practice, "the remaining player has a practice run")
	sim:goToGift(C, 1)
	expect(sim:grab(C, 1), "carrying")
	sim:leave(C)
	sim:step()
	eq(core.phase, "Waiting", "nobody here")
	eq(core.gifts[1][1].owner, nil, "nothing left owned")
	eq(core.deer[1].mode, "sleep", "reindeer asleep")
	sim:join(A, "Ann")
	sim:step()
	eq(core.phase, "Countdown", "a new arrival starts a countdown")
	sim:advance(sim.config.COUNTDOWN_SECONDS + 1)
	eq(core.phase, "Racing", "and a clean race")
	sim:checkInvariants()
end)

local RaceCoreSpec = {}

function RaceCoreSpec.run()
	return TestKit.run("RaceCore rules", cases)
end

return RaceCoreSpec
