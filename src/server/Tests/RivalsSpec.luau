--[[
	Reindeer Run - rule tests for the AI racers (v1.0 rc2).

	The same pure rule engine as Tests/RaceCoreSpec, with a fake clock, and
	server/Rivals deciding and walking for the AI racers exactly as it does in
	the game. They prove the RULES about AI racers (who gets a workshop, that
	they are ordinary racers, that nothing is counted for them); they do not
	prove what their figures look like in the world (Tests/PlaySession and the
	crowd sessions do that), and they do not show that racing them is fun.

	RivalsSpec.report() prints how long whole races took the AI racers at every
	difficulty: a tuning aid, like the difficulty report.
]]

local shared = game:GetService("ReplicatedStorage"):WaitForChild("ReindeerRun")
local Nav = require(shared:WaitForChild("Nav"))
local TestKit = require(script.Parent:WaitForChild("TestKit"))
local BotSim = require(script.Parent:WaitForChild("BotSim"))
local Rivals = require(script.Parent.Parent:WaitForChild("Rivals"))
local expect, eq = TestKit.expect, TestKit.eq

local A, B, C = 1, 2, 3

local function hypot(x, z)
	return math.sqrt(x * x + z * z)
end

local cases = {}
local function test(name, fn)
	table.insert(cases, { name, fn })
end

local function isBotId(id)
	return type(id) == "string" and string.sub(id, 1, 3) == "AI:"
end

local function bots(sim)
	local list = {}
	for _, p in ipairs(sim.core:_sortedPlayers()) do
		if p.bot then
			table.insert(list, p)
		end
	end
	return list
end

local function racers(sim)
	return sim.core:_racers()
end

-- A race with `people` people in it and AI racers in the other workshops.
local function race(people, options)
	options = options or {}
	options.rivals = true
	if options.tame == nil then
		options.tame = true
	end
	local sim = TestKit.newSim(options)
	for id = 1, people do
		sim:join(id, "Person" .. id)
	end
	sim:startRace()
	return sim
end

-- The AI racers stop deciding for themselves: the test moves them like puppets
-- (the rules cannot tell the difference, which is the point).
local function puppets(sim)
	for _, p in ipairs(bots(sim)) do
		sim.spawned[p.id] = true
	end
	sim.rivals = nil
end

-- How many statistics were counted for AI racers (there must never be any).
local function botStats(sim)
	local n = 0
	for key in pairs(sim.stats) do
		if isBotId(key) then
			n = n + 1
		end
	end
	return n
end

-- Who races -----------------------------------------------------------------------------

test("AI racers: one person races five of them, each in a workshop of its own, all marked as AI", function()
	local sim = TestKit.newSim({ tame = true, rivals = true })
	sim:join(A, "Ann")
	sim:step()
	eq(#bots(sim), 5, "they gather during the countdown")
	sim:startRace()
	local list = racers(sim)
	eq(#list, sim.config.RIVAL_TARGET_RACERS, "a full race")
	eq(sim:player(A).slot, 1, "the person has the first workshop")
	eq(sim.core.practice, false, "not a practice run")
	eq(sim.core.contest, true, "a race with opponents")
	local slots, names = {}, {}
	for _, p in ipairs(list) do
		expect(not slots[p.slot], "one workshop each")
		slots[p.slot] = true
		if p.bot then
			expect(isBotId(p.id), "an AI racer's id is not a Roblox account number: " .. tostring(p.id))
			expect(string.find(p.name, "(AI)", 1, true) ~= nil, "marked as AI wherever the name is shown: " .. p.name)
			expect(not names[p.name], "different names")
			names[p.name] = true
			eq(p.level, 1, "starts on level one")
			eq(p.lives, sim.config.LIVES, "three hearts")
			eq(p.speed, sim.config.BASE_SPEED, "the same legs as everybody")
			eq(p.grace, sim.config.BASE_GRACE, "the same head start")
			eq(next(p.powers), nil, "no powers at the start")
			eq(#p.toys, 0, "no toys at the start")
			eq(sim.core:desiredSpeed(p.id, sim.now), sim.core:desiredSpeed(A, sim.now), "the same speed as a person")
			local pad = sim.layout.start.pads[p.slot]
			expect(hypot(sim.pos[p.id].x - pad.x, sim.pos[p.id].z - pad.z) < 1, "starts on its own place on the start line")
		end
	end
	local standings = sim.core:_computeStandings()
	local marked = 0
	for _, row in ipairs(standings) do
		if row.bot then
			marked = marked + 1
		end
	end
	eq(marked, 5, "the standings say who is an AI racer")
	eq(sim:lastNote(A, "RaceStart").rivals, 5, "the person is told how many AI racers there are")
	sim:checkInvariants()
end)

test("AI racers: three people get three, six people get none, and without the switch nobody gets any", function()
	local sim = race(3)
	eq(#racers(sim), 6, "six racers")
	eq(#bots(sim), 3, "three AI racers")
	for id = 1, 3 do
		expect(sim:player(id).racing and sim:player(id).slot == id, "people have the first workshops")
	end
	eq(sim.core.humanContest, true, "people racing each other")

	local full = race(6)
	eq(#racers(full), 6, "six racers")
	eq(#bots(full), 0, "no AI racers when every workshop has a person")
	eq(#full.rivalEvents, 0, "none was ever made")
	full:advance(60)
	eq(#bots(full), 0, "and none turns up later")

	local off = TestKit.newSim({ tame = true })
	off:join(A, "Ann")
	off:startRace()
	eq(off.core:playerCount(), 1, "no AI racers with the switch off")
	eq(off.core.practice, true, "alone is a practice run, as before")
end)

test("AI racers: a smaller target gives a smaller race", function()
	local sim = race(1, {
		override = function(config)
			config.RIVAL_TARGET_RACERS = 3
		end,
	})
	eq(#racers(sim), 3, "three racers")
	eq(#bots(sim), 2, "two AI racers")
end)

-- The same rules ----------------------------------------------------------------------------

test("AI racers: the rules treat one exactly like a person (grab, wake, catch, hearts, time-out)", function()
	local sim = race(1)
	puppets(sim)
	local bot = bots(sim)[1]
	local id = bot.id
	local deer = sim.core.deer[1]
	local region = sim.layout.regions[1]
	-- too far away to take a present
	local index = sim:outGift(1, "green")
	local ok, why = sim:grab(id, index)
	eq(ok, false, "cannot grab from its workshop")
	eq(why, "TooFar", "for the same reason a person cannot")
	sim:goToGift(id, index)
	expect(sim:grab(id, index), "takes a present when it stands beside it")
	eq(sim.core.gifts[1][index].owner, id, "the present is its own")
	eq(sim:grab(A, index), false, "nobody else can take that present")
	sim:advance(0.2)
	expect(deer.mode ~= "sleep", "taking a present wakes the reindeer")
	expect(deer.known[id], "which knows who took it")
	eq(bot.speed, sim.config.BASE_SPEED, "carrying, it runs at the speed everybody starts with")
	-- three catches
	for round = 1, 3 do
		if not bot.gift then
			local again = sim:outGift(1, "green")
			sim:goToGift(id, again)
			expect(sim:grab(id, again), "takes another present")
		end
		local lives = bot.lives
		for _ = 1, 300 do
			local lx, lz = region.toLocal(sim.pos[id].x, sim.pos[id].z)
			deer.x, deer.z = lx, lz - 1
			sim:step()
			if bot.lives ~= lives then
				break
			end
		end
		eq(bot.lives, lives - 1, "a catch costs a heart (catch " .. round .. ")")
		eq(bot.gift, nil, "and the present")
		sim:advance(0.6)
	end
	expect(bot.timeoutUntil > 0, "the third catch is a time-out")
	local speed, frozen = sim.core:desiredSpeed(id, sim.now)
	eq(speed, 0, "it cannot move during the time-out")
	eq(frozen, true, "frozen")
	ok, why = sim:grab(id, sim:outGift(1, "green"))
	eq(why, "TimedOut", "and cannot take a present")
	sim:advance(sim.config.TIMEOUT_SECONDS + 0.5)
	eq(bot.timeoutUntil, 0, "the time-out ends")
	eq(bot.lives, sim.config.LIVES, "with three hearts again")
	eq(bot.completed, 0, "catches never give progress")
	sim:checkInvariants()
end)

test("AI racers: a present opens only once it is safe and only in the safe zone, one level per present, and a toy with its powers", function()
	-- (firstToy: the first toy of a race has a button power, as the game is played)
	local sim = race(1, { firstToy = true, rolls = { 0.99, 0 } })
	puppets(sim)
	local bot = bots(sim)[1]
	local id = bot.id
	local index = sim:outGift(1, "green")
	sim:goToGift(id, index)
	expect(sim:grab(id, index), "takes a present")
	local ok, why = sim:open(id)
	eq(ok, false, "not while it is still in the reindeer's territory")
	eq(why, "NotSafeYet", "reason")
	sim:walk(id, { x = 0, z = 0 }, bot.speed, 90, function()
		return bot.secured or not bot.gift
	end)
	eq(bot.secured, true, "safe in the village (the reindeer are tame in this test)")
	sim:walk(id, sim.layout.regions[1].toWorld(0, 0, -10), bot.speed, 30)
	ok, why = sim:open(id)
	eq(ok, false, "not outside the safe zone")
	eq(why, "NotInSafeZone", "reason")
	sim:walk(id, sim.layout.regions[1].toWorld(0, 0, 8), bot.speed, 30)
	expect(sim:open(id), "opens it in the safe zone")
	eq((sim:open(id)), false, "and only once")
	eq(bot.level, 2, "exactly one level up")
	eq(bot.completed, 1, "one present opened")
	eq(#bot.toys, 1, "one toy")
	expect(next(bot.powers) ~= nil or bot.lives == sim.config.LIVES, "the toy's power is its own, for this race")
	expect((bot.powers.Zoom or 0) > 0 or (bot.powers.Dash or 0) > 0, "its first toy has a button to press (Zoom or Dash), by the same rule as a person's first toy")
	eq(botStats(sim), 0, "nothing is counted for an AI racer")
	sim:checkInvariants()
end)

test("AI racers: the reindeer chases whoever is nearer, person or AI racer", function()
	local sim = race(1, { tame = false })
	puppets(sim)
	local bot = bots(sim)[1]
	local region = sim.layout.regions[1]
	local deer = sim.core.deer[1]
	local green = {}
	for index, gift in ipairs(sim.core.gifts[1]) do
		if gift.out and gift.tier == "green" then
			table.insert(green, { index = index, d = hypot(gift.lx - deer.x, gift.lz - deer.z) })
		end
	end
	table.sort(green, function(a, b)
		return a.d < b.d
	end)
	-- the AI racer takes the present nearest the reindeer, the person the one furthest from it
	sim:goToGift(bot.id, green[1].index)
	sim:goToGift(A, green[#green].index)
	expect(sim:grab(bot.id, green[1].index))
	expect(sim:grab(A, green[#green].index))
	sim:advance(3)
	eq(deer.targetId, bot.id, "it goes for the AI racer, who is nearer")
	expect(deer.known[A] and deer.known[bot.id], "and knows about both")
	-- now the person is the nearer one
	local lx, lz = region.toLocal(sim.pos[A].x, sim.pos[A].z)
	deer.x, deer.z = lx + 9, lz
	deer.mode = "chase"
	sim:step()
	eq(deer.targetId, A, "then for the person, when the person is nearer")
	sim:checkInvariants()
end)

-- People first ----------------------------------------------------------------------------

test("AI racers: a person who arrives during a race takes the workshop of the one furthest behind; the race goes on", function()
	local sim = race(1)
	puppets(sim)
	local list = bots(sim)
	local behind = list[3]
	for _, p in ipairs(list) do
		if p ~= behind then
			p.completed = 2 -- (the test says how far they have got)
			p.level = 3
		end
	end
	-- the one furthest behind is carrying a present when the person arrives
	local index = sim:outGift(1, "red")
	sim:goToGift(behind.id, index)
	expect(sim:grab(behind.id, index))
	local slot, id = behind.slot, behind.id
	expect(sim:completeLevel(A), "the person already here has a level done")
	local round = sim.core.roundId
	sim:join(B, "Ben")
	sim:advance(0.6)
	eq(sim.core.phase, "Racing", "the race is not started again")
	eq(sim.core.roundId, round, "the same race")
	eq(sim:player(A).completed, 1, "nobody loses what they had")
	local b = sim:player(B)
	expect(b.racing, "the newcomer races straight away")
	eq(b.slot, slot, "in the workshop the AI racer had")
	eq(sim.core.players[id], nil, "the AI racer is gone")
	eq(sim.core.gifts[1][index].owner, nil, "the present it carried is free again")
	eq(sim.core.gifts[1][index].out, true, "and back where it was")
	eq(b.level, 1, "the newcomer starts on level one")
	eq(b.completed, 0, "with nothing passed on")
	eq(#b.toys, 0, "no toys")
	eq(b.lives, sim.config.LIVES, "three hearts")
	eq(b.gift, nil, "empty hands")
	eq(#racers(sim), 6, "still six racers")
	eq(#bots(sim), 4, "four of them AI racers now")
	eq(sim.core.humanContest, true, "and it is a race between people now")
	local last = sim.rivalEvents[#sim.rivalEvents]
	eq(last.action, "left", "the server script is told to take its figure away")
	eq(last.id, id, "that one")
	local pad = sim.layout.start.pads[slot]
	expect(hypot(sim.pos[B].x - pad.x, sim.pos[B].z - pad.z) < 1, "the newcomer starts on the start line, in that place")
	sim:checkInvariants()
end)

test("AI racers at headquarters: they wait on the start line, the first place is kept for a person, and one person races five of them within seconds", function()
	local sim = TestKit.newSim({ rivals = true, lobby = true, tame = true })
	sim:join(A, "Ann")
	sim:advance(3)
	eq(sim.core.phase, "Lobby", "nobody is ready yet")
	eq(#bots(sim), 5, "five AI racers are here")
	local taken = {}
	for _, p in ipairs(bots(sim)) do
		expect(p.pad ~= nil and p.pad >= 2, "the first place is kept for a person")
		expect(not taken[p.pad], "one place each")
		taken[p.pad] = true
		local pad = sim.layout.start.pads[p.pad]
		expect(hypot(sim.pos[p.id].x - pad.x, sim.pos[p.id].z - pad.z) < 1.5, "standing on its place")
	end
	sim:advance(60)
	eq(sim.core.phase, "Lobby", "AI racers never start a race by themselves")
	expect(sim:ready(A), "READY TO RACE")
	eq(sim:player(A).pad, 1, "the person takes the first place")
	sim:advance(sim.config.READY_COUNTDOWN_SECONDS + 0.3)
	eq(sim.core.phase, "Racing", "the race starts after the short countdown")
	eq(#racers(sim), 6, "six racers")
	eq(sim:player(A).slot, 1, "the person first")
	eq(botStats(sim), 0, "nothing is counted for an AI racer")
	sim:checkInvariants()
end)

test("AI racers at headquarters: somebody who is not ready keeps no place; pressing Ready during the race takes an AI racer's", function()
	local sim = TestKit.newSim({ rivals = true, lobby = true, tame = true })
	sim:join(A, "Ann")
	sim:join(B, "Ben")
	sim:advance(2)
	expect(sim:ready(A), "A is ready")
	sim:advance(sim.config.LOBBY_WAIT_SECONDS + 0.5)
	eq(sim.core.phase, "Racing", "the race starts without B")
	eq(#racers(sim), 6, "A and five AI racers")
	eq(#bots(sim), 5, "five of them")
	eq(sim:player(B).racing, false, "B is at headquarters")
	sim:advance(5)
	expect(sim:ready(B), "B presses READY TO RACE")
	sim:advance(0.6)
	eq(sim.core.roundId, 1, "the same race")
	eq(sim:player(B).racing, true, "B is in")
	eq(sim:player(B).level, 1, "from level one")
	eq(#racers(sim), 6, "still six racers")
	eq(#bots(sim), 4, "an AI racer made way")
	local pad = sim.layout.start.pads[sim:player(B).slot]
	expect(hypot(sim.pos[B].x - pad.x, sim.pos[B].z - pad.z) < 1, "B starts on the start line")
	sim:checkInvariants()
end)

test("AI racers: of two that are level, the one with empty hands makes way", function()
	local sim = race(1)
	puppets(sim)
	local list = bots(sim)
	local index = sim:outGift(1, "green")
	sim:goToGift(list[5].id, index)
	expect(sim:grab(list[5].id, index))
	sim:join(B, "Ben")
	sim:advance(0.6)
	expect(sim.core.players[list[5].id] ~= nil, "the one carrying a present stays")
	eq(sim.core.players[list[4].id], nil, "the newest of the others went")
	eq(sim.core.gifts[1][index].owner, list[5].id, "and the present is still being carried")
end)

test("AI racers: a racer who dropped out comes back to their own workshop and their own progress", function()
	local sim = race(2, {
		override = function(config)
			config.RIVAL_REFILL_SECONDS = 5
		end,
	})
	puppets(sim)
	expect(sim:completeLevel(B), "Ben finishes a level")
	local slot = sim:player(B).slot
	sim:leave(B)
	sim:advance(1)
	eq(#racers(sim), 5, "five racers for a moment")
	sim:advance(5)
	eq(#racers(sim), 6, "then an AI racer takes the empty workshop")
	local newcomer = nil
	for _, p in ipairs(bots(sim)) do
		if p.slot == slot then
			newcomer = p
		end
	end
	expect(newcomer ~= nil, "Ben's old one")
	eq(newcomer.level, 1, "starting on level one, like anybody who arrives late")
	eq(newcomer.joinedLate, true, "a late joiner")
	expect(sim:lastNote(A, "RacerJoined").bot, "the person still here is told an AI racer joined")
	sim:join(B, "Ben")
	sim:advance(0.6)
	local b = sim:player(B)
	expect(b.racing, "Ben is racing again")
	eq(b.slot, slot, "in his own workshop")
	eq(b.completed, 1, "with the level he had finished")
	eq(b.level, 2, "on level two")
	eq(sim.core.players[newcomer.id], nil, "the AI racer that had moved in made way")
	eq(#racers(sim), 6, "six racers")
	sim:checkInvariants()
end)

test("AI racers: with six people racing, one leaves, an AI racer fills in, and a seventh person would take its place", function()
	local sim = race(6, {
		override = function(config)
			config.RIVAL_REFILL_SECONDS = 5
		end,
	})
	sim:leave(4)
	sim:advance(6)
	eq(#bots(sim), 1, "an AI racer filled the gap")
	eq(#racers(sim), 6, "six racers")
	sim:join(7, "Gus")
	sim:advance(0.6)
	expect(sim:player(7).racing, "a newcomer races at once")
	eq(#bots(sim), 0, "in place of the AI racer")
	eq(#racers(sim), 6, "six racers, all people")
end)

test("AI racers: when the last person leaves they go too, and the next visitor gets a fresh game", function()
	local sim = race(1)
	sim:advance(5)
	sim:leave(A)
	sim:step()
	eq(sim.core.phase, "Waiting", "nobody here: waiting")
	eq(sim.core:playerCount(), 0, "the AI racers have gone")
	for _, level in ipairs(sim.core.gifts) do
		for _, gift in ipairs(level) do
			eq(gift.owner, nil, "no present is left in anybody's hands")
		end
	end
	local left = 0
	for _, e in ipairs(sim.rivalEvents) do
		left = left + (e.action == "left" and 1 or -1)
	end
	eq(left, 0, "every figure that was made has been taken away")
	sim:join(B, "Ben")
	sim:startRace()
	eq(#racers(sim), 6, "the next visitor gets a full race")
	eq(sim:player(B).level, 1, "from the start")
end)

test("AI racers: they do not keep an abandoned race going", function()
	local sim = race(1, {
		tame = false,
		override = function(config)
			config.RACE_IDLE_RESTART_SECONDS = 60
			config.RACE_IDLE_WARNING_SECONDS = 20
		end,
	})
	local round = sim.core.roundId
	sim:advance(45)
	eq(sim:countNotes(A, "IdleWarning"), 1, "the person is warned, although the AI racers are running about")
	sim:advance(20)
	eq(sim:countNotes(A, "IdleRestart"), 1, "and the race starts again")
	sim:advance(sim.config.COUNTDOWN_SECONDS + 1)
	eq(sim.core.roundId, round + 1, "a new race")
	eq(#racers(sim), 6, "with the AI racers in it again")
end)

-- Winning and counting ------------------------------------------------------------------------

local function winAsPerson(options)
	local sim = race(1, options)
	for _ = 1, #sim.config.LEVELS do
		expect(sim:completeLevel(A), "the person finishes a level")
	end
	eq(sim.core.phase, "Results", "the person finished the last level")
	return sim
end

test("AI racers: a person can win; it counts as a race and a win, and nothing is counted for the AI racers", function()
	local sim = winAsPerson()
	eq(sim.core.winnerId, A, "the person won")
	eq(sim.stats[A .. ":Wins"], 1, "one win")
	eq(sim.stats[A .. ":RacesPlayed"], 1, "one race")
	eq(sim.stats[A .. ":PracticeRuns"], nil, "not a practice run")
	local over = sim:lastNote(A, "RaceOver")
	eq(over.practice, false, "the results say it was a race")
	eq(over.winnerBot, false, "won by a person")
	eq(#over.standings, 6, "everybody is in the standings")
	eq(botStats(sim), 0, "no statistics for AI racers")
	for _, e in ipairs(sim.notes) do
		expect(not isBotId(e.id), "no messages are sent to AI racers")
	end
end)

test("AI racers: with RIVAL_RACES_COUNT off, a race against them alone is not counted as a race", function()
	local sim = winAsPerson({
		override = function(config)
			config.RIVAL_RACES_COUNT = false
		end,
	})
	eq(sim.stats[A .. ":Wins"], nil, "no win counted")
	eq(sim.stats[A .. ":RacesPlayed"], nil, "no race counted")
	eq(sim.stats[A .. ":PracticeRuns"], 1, "a practice run")
	eq(sim.stats[A .. ":Finishes"], 1, "finishing every level still counts")
	-- but with a second person in it, it is a race whatever the switch says
	local two = race(2, {
		override = function(config)
			config.RIVAL_RACES_COUNT = false
		end,
	})
	for _ = 1, #two.config.LEVELS do
		expect(two:completeLevel(A))
	end
	eq(two.stats[A .. ":Wins"], 1, "a win against a person counts")
end)

test("AI racers: the rematch starts everybody level again, with the same number of racers", function()
	local sim = winAsPerson()
	sim:advance(sim.config.RESULTS_SECONDS + sim.config.COUNTDOWN_SECONDS + 1)
	eq(sim.core.phase, "Racing", "the next race started by itself")
	eq(#racers(sim), 6, "six racers again")
	for _, p in ipairs(racers(sim)) do
		eq(p.level, 1, p.name .. " starts on level one")
		eq(p.completed, 0, p.name .. " has nothing")
		eq(#p.toys, 0, p.name .. " has no toys")
		eq(next(p.powers), nil, p.name .. " has no powers")
		eq(p.lives, sim.config.LIVES, p.name .. " has three hearts")
	end
	sim:checkInvariants()
end)

-- Who they are --------------------------------------------------------------------------------

test("AI racers: five different characters, three difficulties, and never an advantage", function()
	local sim = TestKit.newSim({ rivals = true })
	local config = sim.config
	eq(#config.RIVAL_ROSTER, 5, "five of them")
	local seen = {}
	for _, entry in ipairs(config.RIVAL_ROSTER) do
		expect(not seen[entry.key], "different names")
		seen[entry.key] = true
		expect(type(entry.look) == "table" and entry.look.hat ~= nil, entry.key .. " has a look of its own")
		local previous = nil
		for _, name in ipairs({ "Gentle", "Normal", "Tough" }) do
			config.RIVAL_DIFFICULTY = name
			local profile = Rivals.profile(config, entry)
			expect(profile.pace <= 1, entry.key .. " never runs faster than the rules allow (" .. name .. ")")
			expect(profile.reaction > 0.15, entry.key .. " always needs a moment to react (" .. name .. ")")
			expect(profile.notice < 1, entry.key .. " can miss a warning (" .. name .. ")")
			expect(profile.hesitation > 0.1, entry.key .. " always dithers a little (" .. name .. ")")
			if previous then
				expect(profile.reaction <= previous.reaction, entry.key .. " reacts no slower when the difficulty goes up")
				expect(profile.rest <= previous.rest, entry.key .. " rests no longer when the difficulty goes up")
				expect(profile.pace >= previous.pace, entry.key .. " runs no slower when the difficulty goes up")
			end
			previous = profile
		end
	end
	for _, name in ipairs({ "Jingle", "Frost", "Peppermint", "Blizzard", "Snowball" }) do
		expect(seen[name], name .. " is on the list")
	end
	config.RIVAL_DIFFICULTY = "Normal"
	local function profileOf(key)
		for _, entry in ipairs(config.RIVAL_ROSTER) do
			if entry.key == key then
				return Rivals.profile(config, entry)
			end
		end
	end
	expect(profileOf("Jingle").reaction > profileOf("Snowball").reaction, "the beginner reacts slower than the skilled one")
	expect(profileOf("Jingle").wants.gold > profileOf("Blizzard").wants.gold, "the cautious one avoids the risky presents the risk-taker likes")
	expect(profileOf("Peppermint").whim > profileOf("Frost").whim, "the explorer is the least predictable")
end)

-- Whole races -------------------------------------------------------------------------------

-- One person who never moves, and the AI racers racing each other with the
-- real reindeer. Every rule is checked on every step.
local function watchRace(difficulty, seed, check)
	local sim = TestKit.newSim({
		rivals = true,
		seed = seed or 3,
		random = (function()
			local state = (seed or 3) * 7919 + 17
			return function()
				state = (state * 16807) % 2147483647
				return (state - 1) / 2147483646
			end
		end)(),
		override = function(config)
			config.RIVAL_DIFFICULTY = difficulty
			config.RACE_IDLE_RESTART_SECONDS = 0 -- the person only watches
		end,
	})
	sim:join(A, "Ann")
	sim:startRace()
	local started = sim.now
	local limit = sim.now + sim.config.RACE_TIME_LIMIT_SECONDS - 5
	local steps = 0
	local worst = 0
	local seen = { carried = 0, caught = 0, timeouts = 0 }
	local before = {}
	while sim.core.phase == "Racing" and sim.now < limit do
		if check then
			for _, p in ipairs(bots(sim)) do
				-- where it is, and the speed the rules allow it for the step to come
				-- (nothing while it is timed out or being moved by the game)
				before[p.id] = { pos = sim.pos[p.id], speed = sim.core:desiredSpeed(p.id, sim.now + sim.dt), held = p.pending ~= nil }
			end
		end
		sim:step()
		steps = steps + 1
		if check then
			sim:checkInvariants()
			for _, p in ipairs(bots(sim)) do
				local was, is = before[p.id], sim.pos[p.id]
				if was and was.pos and is and not p.pending and not was.held then
					-- never further in one step than the rules allow that racer
					local moved = hypot(is.x - was.pos.x, is.z - was.pos.z)
					if moved > was.speed * sim.dt * 1.0001 + 1e-6 then
						worst = math.max(worst, moved / sim.dt)
					end
				end
				if p.timeoutUntil > 0 then
					seen.timeouts = seen.timeouts + 1
				end
			end
			if steps % 15 == 0 then
				for _, p in ipairs(bots(sim)) do
					local pos = sim.pos[p.id]
					if pos and not sim.layout.inVillage(pos.x, pos.z, -1) then
						local level = sim.layout.regionAt(pos.x, pos.z)
						local region = sim.layout.regions[level]
						local lx, lz = region.toLocal(pos.x, pos.z)
						expect(not Nav.blocked(region.nav, "player", lx, lz), string.format("%s is standing inside something on level %d (%.0f, %.0f)", p.name, level, lx, lz))
					end
				end
			end
		end
	end
	local rows = {}
	for _, p in ipairs(bots(sim)) do
		seen.caught = seen.caught + p.catches
		table.insert(rows, string.format("%s %d/%d", string.gsub(p.name, " %(AI%)", ""), p.completed, p.catches))
	end
	return sim, sim.now - started, rows, worst, seen
end

local watched = nil
local function normalRace()
	if not watched then
		local sim, seconds, rows, worst, seen = watchRace("Normal", 3, true)
		watched = { sim = sim, seconds = seconds, rows = rows, worst = worst, seen = seen }
	end
	return watched
end

-- rc4 look: the five can be told apart, and their looks change nothing about how they play
test("AI racers: five outfits and five colours of their own, far enough apart to tell at a glance", function()
	local sim = TestKit.newSim({ tame = true, rivals = true })
	local roster = sim.config.RIVAL_ROSTER
	eq(#roster, 5, "five characters")
	local outfits, known = {}, { skater = true, elf = true, racer = true, candy = true, puffer = true }
	for i, entry in ipairs(roster) do
		local look = entry.look or {}
		expect(type(look.outfit) == "string" and known[look.outfit], entry.name .. " has an outfit the figure builder knows")
		expect(not outfits[look.outfit], entry.name .. "'s outfit is nobody else's")
		outfits[look.outfit or i] = true
		expect(type(look.sign) == "table" and #look.sign == 3, entry.name .. " has a colour of its own")
		for j = 1, i - 1 do
			local other = roster[j].look.sign
			local apart = math.abs(other[1] - look.sign[1]) + math.abs(other[2] - look.sign[2]) + math.abs(other[3] - look.sign[3])
			expect(apart > 110, string.format("%s's colour is not to be mixed up with %s's (%d apart)", entry.name, roster[j].name, apart))
		end
		-- (no AI racer has a red nose: its nose is the colour of its face, see World/RivalModel)
		expect(look.nose == nil, entry.name .. " has no nose colour of its own")
	end
	for _, name in ipairs({ "Frost", "Jingle", "Blizzard", "Peppermint", "Snowball" }) do
		local found = false
		for _, entry in ipairs(roster) do
			found = found or (entry.name == name and entry.key == name)
		end
		expect(found, name .. " keeps its name")
	end
end)

test("AI racers: a whole race among them with the real reindeer ends with one of them winning", function()
	local run = normalRace()
	local sim = run.sim
	eq(sim.core.phase, "Results", "the race finished before the time limit (levels/catches: " .. table.concat(run.rows, ", ") .. ")")
	eq(sim.core.endReason, "Won", "by somebody winning")
	expect(isBotId(sim.core.winnerId), "an AI racer won, since the person never moved")
	local winner = sim:player(sim.core.winnerId)
	eq(winner.completed, #sim.config.LEVELS, "having opened a present on every level")
	eq(#winner.toys, #sim.config.LEVELS, "one toy for each")
	local over = sim:lastNote(A, "RaceOver")
	eq(over.winnerBot, true, "the results say an AI racer won")
	expect(string.find(over.winner, "(AI)", 1, true) ~= nil, "and its name is marked")
	eq(sim.stats[A .. ":Wins"], nil, "the person did not win")
	eq(sim.stats[A .. ":RacesPlayed"], 1, "but stayed to the end of a race")
	eq(botStats(sim), 0, "nothing was counted for the AI racers")
end)

test("AI racers: in that race they were caught, lost hearts, used toys, and never broke the movement rules", function()
	local run = normalRace()
	local sim = run.sim
	local counts = sim.rivals.counts
	expect(run.seen.caught >= 3, "they do get caught (" .. run.seen.caught .. " catches)")
	expect(counts.opens >= #sim.config.LEVELS, "they open their presents (" .. counts.opens .. ")")
	expect(counts.grabs > counts.opens, "not every present they take gets home (" .. counts.grabs .. " taken, " .. counts.opens .. " opened)")
	expect(counts.powers >= 1, "they use their toys (" .. counts.powers .. " button presses)")
	expect(counts.dodges >= 1, "they see warnings and step aside (" .. counts.dodges .. ")")
	eq(sim.core.tooFast.budget, 0, "the teleport check never had to step in")
	eq(sim.core.tooFast.pace, 0, "nor the pace check")
	eq(run.worst, 0, "no step was longer than the rules allow")
	expect(counts.stuck <= 3, "they hardly ever get stuck (" .. counts.stuck .. " times)")
	local progress = {}
	for _, p in ipairs(bots(sim)) do
		progress[p.completed] = true
	end
	local different = 0
	for _ in pairs(progress) do
		different = different + 1
	end
	expect(different >= 2, "they are not all equally good: " .. table.concat(run.rows, ", "))
end)

test("AI racers: three pretend people and three AI racers race to the end, every rule checked on every step", function()
	local rolls = {}
	local seed = 4242
	for _ = 1, 600 do
		seed = (seed * 16807) % 2147483647
		table.insert(rolls, (seed - 1) / 2147483646)
	end
	local sim = TestKit.newSim({ rivals = true, rolls = rolls, seed = 9 })
	local people = {}
	local kinds = {
		{ reaction = 0.3, hesitation = 0.3, tier = "green", powers = true },
		{ reaction = 0.45, hesitation = 0.5, tier = "green", powers = true, hides = true },
		{ reaction = 0.4, hesitation = 0.4, tier = "red", powers = true },
	}
	for id, kind in ipairs(kinds) do
		sim:join(id, "Person" .. id)
		people[id] = BotSim.bot(sim, id, kind)
	end
	sim:startRace()
	eq(#bots(sim), 3, "three AI racers")
	local limit = sim.now + sim.config.RACE_TIME_LIMIT_SECONDS - 5
	local together = 0
	while sim.core.phase == "Racing" and sim.now < limit do
		for _, person in ipairs(people) do
			person:step()
		end
		sim:step()
		sim:checkInvariants()
		-- how often does a reindeer have more than one racer to chase?
		for level in ipairs(sim.layout.regions) do
			local known = 0
			for _ in pairs(sim.core.deer[level].known) do
				known = known + 1
			end
			if known >= 2 then
				together = together + 1
			end
		end
	end
	local progress = {}
	for _, p in ipairs(racers(sim)) do
		table.insert(progress, string.format("%s %d/%d", p.name, p.completed, p.catches))
	end
	eq(sim.core.phase, "Results", "the race finished before the time limit (" .. table.concat(progress, ", ") .. ")")
	eq(sim.core.endReason, "Won", "by somebody winning")
	expect(together > 0, "at some time a reindeer had two racers to chase at once")
	local wins = 0
	for id = 1, #kinds do
		wins = wins + (sim.stats[id .. ":Wins"] or 0)
	end
	eq(wins, isBotId(sim.core.winnerId) and 0 or 1, "a win is counted for a person who wins, and for nobody otherwise")
	eq(sim.core.tooFast.budget + sim.core.tooFast.pace, 0, "the movement checks never had to step in")
end)

local RivalsSpec = {}

function RivalsSpec.run(only)
	return TestKit.run("AI racers", cases, only)
end

-- Pretend people of three kinds, for the report below. None of them is a child:
-- they are the walker from Tests/BotSim (which never gets lost) made slower in the
-- ways a person is slower, so that the AI racers can be set against something.
local PEOPLE = {
	{ name = "slow player", pace = 0.72, reaction = 0.9, hesitation = 1.5, admire = 12, pause = 6, every = 4, powers = false },
	-- (candidate 4: between the two - somebody young who runs flat out but dithers, and who presses a toy's button now and then)
	{ name = "young player", pace = 0.8, reaction = 0.8, hesitation = 1.2, admire = 10, pause = 5, every = 5, powers = true },
	{ name = "steady player", pace = 0.85, reaction = 0.6, hesitation = 0.8, admire = 7, pause = 4, every = 7, powers = true },
	{ name = "quick player", pace = 0.97, reaction = 0.35, hesitation = 0.4, admire = 3, pause = 1.5, every = 15, powers = true },
}

-- One pretend person and five AI racers (or nobody else: `alone`), a whole race.
local function raceAgainst(difficulty, seed, kind, alone)
	local state = seed * 7919 + 17
	local function random()
		state = (state * 16807) % 2147483647
		return (state - 1) / 2147483646
	end
	local sim = TestKit.newSim({
		rivals = not alone,
		seed = seed,
		random = random,
		override = function(config)
			config.RIVAL_DIFFICULTY = difficulty
			config.RIVALS_ENABLED = not alone
		end,
	})
	sim:join(A, "Ann")
	local person = BotSim.bot(sim, A, { pace = kind.pace, reaction = kind.reaction, hesitation = kind.hesitation, tier = "green", powers = kind.powers, seed = seed * 31 + 7 })
	sim:startRace()
	local started = sim.now
	local limit = sim.now + sim.config.RACE_TIME_LIMIT_SECONDS - 5
	local roll = seed * 104729 + 5
	local function chance()
		roll = (roll * 16807) % 2147483647
		return (roll - 1) / 2147483646
	end
	local done, idleUntil, nextPause = 0, 0, sim.now + kind.every
	while sim.core.phase == "Racing" and sim.now < limit do
		local p = sim:player(A)
		local still = false
		if p and p.racing and not p.gift then
			-- with nothing in hand it stops to look at its new toy, and to look about
			if p.completed ~= done then
				done = p.completed
				idleUntil = sim.now + kind.admire * (0.7 + 0.6 * chance())
			elseif sim.now >= nextPause then
				idleUntil = sim.now + kind.pause * (0.5 + chance())
				nextPause = idleUntil + kind.every * (0.5 + chance())
			end
			still = sim.now < idleUntil
		end
		if not still then
			person:step()
		end
		sim:step()
	end
	local p = sim:player(A)
	-- its place: how many racers had done more levels when the race ended
	local place = 1
	for _, other in ipairs(bots(sim)) do
		if other.completed > p.completed then
			place = place + 1
		end
	end
	local rows = {}
	for _, other in ipairs(bots(sim)) do
		table.insert(rows, string.format("%s %d/%d", string.gsub(other.name, " %(AI%)", ""), other.completed, other.catches))
	end
	return { seconds = sim.now - started, won = sim.core.winnerId == A, winner = sim.core.winnerName, levels = p.completed, catches = p.catches, place = place, rows = rows }
end

local function clock(seconds)
	return string.format("%2d:%02d", math.floor(seconds / 60), math.floor(seconds % 60))
end

-- How long whole races take the AI racers when no person gets in their way,
-- at every difficulty, and how pretend people of three kinds get on against
-- them. Printed by the rule tests (tools/studio/unit.luau).
function RivalsSpec.report()
	local lines = { "RIVALS  whole races among the five AI racers, the one person never moving (levels done/times caught)" }
	for _, difficulty in ipairs({ "Gentle", "Normal", "Tough" }) do
		for _, seed in ipairs({ 3, 11 }) do
			local sim, seconds, rows = watchRace(difficulty, seed, false)
			local winner = sim.core.winnerName or "nobody (time ran out)"
			table.insert(lines, string.format("RIVALS  %-7s race %2d: %2d:%02d  won by %-16s | %s | ways worked out %d, stuck %d", difficulty, seed, math.floor(seconds / 60), math.floor(seconds % 60), winner, table.concat(rows, ", "), sim.rivals.counts.searches, sim.rivals.counts.stuck))
		end
	end
	table.insert(lines, "RIVALS-PEOPLE  one pretend person against the five AI racers (the pretend people never get lost: real people are slower)")
	for _, kind in ipairs(PEOPLE) do
		local alone = raceAgainst("Normal", 5, kind, true)
		table.insert(lines, string.format("RIVALS-PEOPLE  %-16s alone, all nine levels: %s, caught %d times", kind.name, clock(alone.seconds), alone.catches))
		for _, difficulty in ipairs({ "Gentle", "Normal", "Tough" }) do
			local wins, places, cells = 0, 0, {}
			local seeds = { 5, 12, 23 }
			for _, seed in ipairs(seeds) do
				local run = raceAgainst(difficulty, seed, kind, false)
				wins = wins + (run.won and 1 or 0)
				places = places + run.place
				local best = 0
				for _, row in ipairs(run.rows) do
					best = math.max(best, tonumber(string.match(row, " (%d+)/")) or 0)
				end
				table.insert(cells, string.format("%s %s (person %d levels, caught %d; best AI %d)", clock(run.seconds), run.won and "WON" or "place " .. run.place, run.levels, run.catches, best))
			end
			table.insert(lines, string.format("RIVALS-PEOPLE  %-16s %-7s won %d of %d, average place %.1f | %s", kind.name, difficulty, wins, #seeds, places / #seeds, table.concat(cells, " | ")))
		end
	end
	return lines
end

return RivalsSpec
