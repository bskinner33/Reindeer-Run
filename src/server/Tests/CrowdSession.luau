--[[
	Reindeer Run - automated tests with a full house (real Roblox runtime).

	Started by tools/studio_test.py (suites crowd3, crowd4 and soak) in a real
	test session with three or four clients. Runs on the server and plays every
	connected player like a puppet (see Tests/Driver).

	crowd : all but one press READY TO RACE and the race starts without the
	        last, who then joins it; everyone walks out to the first region
	        together, several players press the same present at the same moment,
	        two leaders press OPEN PRESENT on their last present at the same
	        moment, a player leaves while carrying a present, another leaves
	        between races, and the rematch starts clean.
	soak  : several races in a row (ended by the race time limit, with catches,
	        time-outs and resets in every one), measuring instances, memory and
	        frame rate after each, then a race nobody plays (restart for idleness).

	Never part of the file built for playing and publishing.
]]

local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local Stats = game:GetService("Stats")

local Driver = require(script.Parent:WaitForChild("Driver"))
local Hooks = Driver.Hooks
local info = Driver.info
local check = Driver.check
local waitFor = Driver.waitFor
local ask = Driver.ask
local snapshot = Driver.snapshot
local record = Driver.record
local rootOf = Driver.rootOf
local flat = Driver.flat
local here = Driver.here
local stop = Driver.stop
local walkTo = Driver.walkTo
local press = Driver.press
local settled = Driver.settled
local goToRegion = Driver.goToRegion
local pickGift = Driver.pickGift
local giftSpot = Driver.giftSpot
local fetchGift = Driver.fetchGift
local runHome = Driver.runHome
local playLevel = Driver.playLevel
local partsVisible = Driver.partsVisible

local CrowdSession = {}

local core, world, layout, config
local remotes

-- Run several jobs at the same moment and wait for all of them.
local function together(jobs, timeout)
	local done, results = 0, {}
	for i, job in ipairs(jobs) do
		task.spawn(function()
			local ok, a, b = pcall(job)
			results[i] = ok and { a, b } or { false, "error: " .. tostring(a) }
			done = done + 1
		end)
	end
	waitFor(function()
		return done == #jobs
	end, timeout or 60)
	return results, done == #jobs
end

local function forAll(players, fn, timeout)
	local jobs = {}
	for i, player in ipairs(players) do
		jobs[i] = function()
			return fn(player, i)
		end
	end
	return together(jobs, timeout)
end

local function names(players)
	local list = {}
	for _, player in ipairs(players) do
		table.insert(list, player.Name)
	end
	return table.concat(list, ", ")
end

local function carriedCount(players)
	local count = 0
	for _, player in ipairs(players) do
		if player.Character and player.Character:FindFirstChild("CarriedPresent") then
			count = count + 1
		end
	end
	return count
end

-- Watches the rules that must hold at every moment, for the whole session.
local function startWatch()
	local watch = { looks = 0, problem = nil, running = true, started = os.clock() }
	task.spawn(function()
		while watch.running do
			local problem = Driver.invariantProblem()
			watch.looks = watch.looks + 1
			if problem and not watch.problem then
				watch.problem = string.format("%s (%.0fs into the test, phase %s)", problem, os.clock() - watch.started, tostring(core.phase))
			end
			task.wait(0.05)
		end
	end)
	return watch
end

-- Connects, waits for every client and for the first race. Returns the
-- players in name order (Player1, Player2, ...), or nil.
local function gather(args)
	core, world, layout, config = Driver.init()
	remotes = Driver.remotes
	local wanted = args.players or 3
	waitFor(function()
		return #Players:GetPlayers() >= wanted
	end, 120)
	local players = Players:GetPlayers()
	table.sort(players, function(a, b)
		return a.Name < b.Name
	end)
	if not check(string.format("session: %d real clients joined", wanted), #players == wanted, #players) then
		return nil
	end
	waitFor(function()
		for _, player in ipairs(players) do
			if not Driver.ready[player] then
				return false
			end
		end
		return true
	end, 40)
	local allReady = true
	for _, player in ipairs(players) do
		allReady = allReady and Driver.ready[player] == true
	end
	check("session: every client's test agent is connected", allReady)
	waitFor(function()
		for _, player in ipairs(players) do
			if not (record(player) and rootOf(player)) then
				return false
			end
		end
		return true
	end, 20)
	for _, player in ipairs(players) do
		settled(player)
	end
	check("headquarters: everybody is here and nobody has pressed READY TO RACE - no race, no countdown", core.phase == "Lobby" and core.roundId == 0, core.phase)
	if args.scenario == "crowd" and #players >= 3 then
		-- Not everybody has to be ready: all but one press the button.
		local early, late = {}, players[#players]
		for i = 1, #players - 1 do
			early[i] = players[i]
		end
		local pressedAt = os.clock()
		forAll(early, function(player)
			return Driver.getReady(player)
		end, 15)
		local lined = true
		for _, player in ipairs(early) do
			lined = lined and record(player).pad ~= nil
		end
		local lp = record(late)
		check(string.format("ready: %d of %d press READY TO RACE - the countdown runs for them, and the one who has not pressed is left where they are", #early, #players), core.phase == "Countdown" and lined and lp.pad == nil and not core:_wants(lp), core.phase)
		waitFor(function()
			return core.phase == "Racing"
		end, config.LOBBY_WAIT_SECONDS + 10)
		local took = os.clock() - pressedAt
		local racers = 0
		for _, q in pairs(core.players) do
			if q.racing then
				racers = racers + 1
			end
		end
		check(string.format("start: the race does not wait for everybody - it starts after %.0f seconds with the %d who are ready", took, #early), core.phase == "Racing" and core.roundId == 1 and racers == #early and not lp.racing and took > config.LOBBY_WAIT_SECONDS - 4 and took < config.LOBBY_WAIT_SECONDS + 8, string.format("%s, %d racers, %.0fs", core.phase, racers, took))
		for _, player in ipairs(early) do
			settled(player)
		end
		task.wait(1.5)
		-- the one who was not ready joins the race that is running
		local snap = snapshot(late) or {}
		check("late: the player who was not ready is still at headquarters, and their screen offers JOIN THE RACE", snap.lobbyOpen == true and type(snap.readyLabel) == "string" and string.find(snap.readyLabel, "JOIN", 1, true) ~= nil, tostring(snap.readyLabel))
		local reply = Driver.pressButton(late, "Ready")
		waitFor(function()
			return lp.racing
		end, 4)
		settled(late)
		task.wait(0.5)
		local at = here(late)
		check("late: one press and they are in the same race, at level one, on a place of their own on the start line", reply.visible == true and lp.racing == true and core.roundId == 1 and core.phase == "Racing" and lp.level == 1 and lp.slot ~= nil and at ~= nil and flat(at, layout.start.pads[lp.slot]) < 6, at and lp.slot and flat(at, layout.start.pads[lp.slot]))
	else
		Driver.startRace(players, config.LOBBY_WAIT_SECONDS + 15)
	end
	for _, player in ipairs(players) do
		settled(player)
	end
	task.wait(1)
	return players
end

local function roundIsFresh(players)
	local slots, problems = {}, {}
	for _, player in ipairs(players) do
		local p = record(player)
		local _, humanoid = rootOf(player)
		if not p then
			table.insert(problems, player.Name .. " has no record")
		else
			if not (p.racing and p.level == 1 and p.completed == 0 and p.lives == config.LIVES and #p.toys == 0 and p.gift == nil and p.timeoutUntil == 0) then
				table.insert(problems, string.format("%s racing=%s level=%d done=%d lives=%d toys=%d", player.Name, tostring(p.racing), p.level, p.completed, p.lives, #p.toys))
			end
			if p.speed ~= config.BASE_SPEED or p.grace ~= config.BASE_GRACE or next(p.powers) ~= nil or p.shield ~= 0 or (player:GetAttribute("RRPowers") or "") ~= "" then
				table.insert(problems, player.Name .. " kept a toy power")
			end
			if not humanoid or math.abs(humanoid.WalkSpeed - config.TRAVEL_SPEED) > 0.01 then
				table.insert(problems, player.Name .. " walk speed " .. tostring(humanoid and humanoid.WalkSpeed))
			end
			if p.slot == nil or slots[p.slot] then
				table.insert(problems, player.Name .. " shares place " .. tostring(p.slot))
			else
				slots[p.slot] = true
			end
			local position = here(player)
			if p.slot and (not position or flat(position, layout.start.pads[p.slot]) > 8) then
				table.insert(problems, player.Name .. " is not standing on their own place on the start line")
			end
		end
	end
	return #problems == 0, table.concat(problems, "; ")
end

local function worldIsFresh()
	local problems = {}
	for slot, base in ipairs(world.bases) do
		if #base.toys:GetChildren() > 0 then
			table.insert(problems, "toys left on shelf " .. slot)
		end
	end
	local wanted = 0
	for _, n in pairs(config.GIFTS_OUT) do
		wanted = wanted + n
	end
	for level, regionView in ipairs(world.regions) do
		local out = 0
		for index, gift in ipairs(regionView.gifts) do
			local state = core.gifts[level][index]
			if state.out then
				out = out + 1
			end
			if state.owner ~= nil or partsVisible(gift.parts) ~= state.out then
				table.insert(problems, string.format("present %d/%d is wrong", level, index))
			end
		end
		if out ~= wanted then
			table.insert(problems, string.format("region %d has %d presents out, not %d", level, out, wanted))
		end
		if core.deer[level].mode ~= "sleep" then
			table.insert(problems, "reindeer " .. level .. " is not asleep")
		end
	end
	return #problems == 0, table.concat(problems, "; ")
end

local function finishUp(players, watch, health)
	for _, player in ipairs(players) do
		if player.Parent == Players then
			local snap, why = snapshot(player)
			check("client " .. player.Name .. ": no script errors during the whole session", snap ~= nil and #snap.errors == 0, snap and table.concat(snap.errors, " | ") or why)
			if snap then
				info(string.format("client %s: about %d frames per second at the end", player.Name, snap.fps))
			end
		end
	end
	watch.running = false
	check(string.format("rules: presents, lives, powers and workshops stayed consistent at every one of %d looks (many times a second)", watch.looks), watch.problem == nil, watch.problem)
	local problems = Hooks.problems or {}
	check("server: no errors or warnings were logged during the session", #problems == 0, #problems)
	-- every test player in this session walks honestly, on a real character, over Roblox's own replication
	local tooFast = core.tooFast
	check("movement: no honest walker was judged to be moving too fast, by either check, in the whole session", tooFast.budget == 0 and tooFast.pace == 0, string.format("teleport check %d, pace check %d", tooFast.budget, tooFast.pace))
	info(string.format("movement: the most any walker was ever ahead of their legs was %.1f studs (the pace check allows %d)", tooFast.worst, config.MOVE_PACE_SLACK))
	Driver.reportNoise()
	if health and health.beats > 0 then
		info(string.format("server: %.0f updates per second on average over %.0fs; %d updates slower than 100 ms; slowest %.0f ms", health.beats / health.time, health.time, health.slow, health.worst * 1000))
	end
end

-- crowd -------------------------------------------------------------------------------------------

local FINAL = "holding the last present"

function CrowdSession.crowd(args)
	local players = gather(args)
	if not players then
		return
	end
	local count = #players
	local health = Driver.startHealth()
	local watch = startWatch()
	local levelCount = #config.LEVELS

	-- 1. Start ---------------------------------------------------------------------------------
	local fresh, why = roundIsFresh(players)
	check(string.format("start: all %d players race, each from their own place on the start line, with equal stats", count), fresh and core.phase == "Racing" and core.practice == false, why)
	do
		local snap = snapshot(players[count])
		check(string.format("start: the standings on screen list all %d racers", count), snap ~= nil and snap.standingsRows == count, snap and snap.standingsRows)
	end

	-- 2. Everyone walks out to the first region at the same moment ------------------------------------
	local entered = forAll(players, function(player)
		return goToRegion(player)
	end, 75)
	local inside = 0
	for i, player in ipairs(players) do
		if entered[i] and entered[i][1] == true and record(player).inArena then
			inside = inside + 1
		end
	end
	check(string.format("travel: all %d players walk out of the village at the same moment and all arrive in the first region, together", count), inside == count, inside)
	check("travel: the reindeer stays asleep while nobody has a present", core.deer[1].mode == "sleep", core.deer[1].mode)
	do
		local snap = snapshot(players[1])
		check(string.format("travel: each player can see the other %d on their own screen, with names", count - 1), snap ~= nil and snap.othersSeen == count - 1 and snap.othersTagged == count - 1, snap and snap.othersSeen)
	end

	-- 3. Everyone presses the same present at the same moment ------------------------------------------
	local G1 = pickGift(players[1], "green")
	local G2 = pickGift(players[1], "green", G1)
	local spot = giftSpot(1, G1)
	forAll(players, function(player, i)
		return walkTo(player, { x = spot.x + (i - (count + 1) / 2) * 2.2, z = spot.z + ((i % 2 == 0) and 1.5 or 0) }, { level = 1, radius = 2.5, timeout = 60 })
	end, 70)
	Driver.pressTogether(players, { kind = "Gift", level = 1, index = G1 })
	waitFor(function()
		return core.gifts[1][G1].owner ~= nil
	end, 5)
	task.wait(0.8)
	local holders = {}
	for _, player in ipairs(players) do
		if record(player).gift then
			table.insert(holders, player)
		end
	end
	check(string.format("presents: %d players press one present at the same moment - exactly one gets it", count), #holders == 1 and core.gifts[1][G1].owner == holders[1].UserId, #holders)
	check("presents: exactly one character is carrying a present", carriedCount(players) == 1, carriedCount(players))
	local first = holders[1]
	if not first then
		return
	end
	info(first.Name .. " got the first present")

	-- the rest go for a second present together while the first carrier runs home
	local rest = {}
	for _, player in ipairs(players) do
		if player ~= first then
			table.insert(rest, player)
		end
	end
	local firstHome = nil
	task.spawn(function()
		firstHome = runHome(first) == true
	end)
	local spot4 = giftSpot(1, G2)
	forAll(rest, function(player, i)
		return walkTo(player, { x = spot4.x + (i - (#rest + 1) / 2) * 2.2, z = spot4.z + ((i % 2 == 0) and 1.5 or 0) }, { level = 1, radius = 2.5, timeout = 60 })
	end, 70)
	Driver.pressTogether(rest, { kind = "Gift", level = 1, index = G2 })
	waitFor(function()
		return core.gifts[1][G2].owner ~= nil
	end, 5)
	task.wait(0.8)
	local second = nil
	local secondHolders = 0
	for _, player in ipairs(rest) do
		if record(player).gift then
			secondHolders = secondHolders + 1
			second = player
		end
	end
	check(string.format("presents: the other %d press a second present together - again exactly one gets it", #rest), secondHolders == 1, secondHolders)
	local secondHome = nil
	if second then
		secondHome = runHome(second) == true
	end
	waitFor(function()
		return firstHome ~= nil
	end, 80)
	-- whoever was caught on the way lost exactly their present and one life
	local carriersOk, carrierNotes = true, {}
	for _, pair in ipairs({ { first, firstHome, G1 }, { second, secondHome, G2 } }) do
		local player, home, index = pair[1], pair[2], pair[3]
		if player then
			local p = record(player)
			if home then
				carriersOk = carriersOk and p.gift ~= nil and p.secured == true and p.lives == config.LIVES
				table.insert(carrierNotes, player.Name .. " escaped")
			else
				carriersOk = carriersOk and p.gift == nil and p.lives == config.LIVES - 1 and core.gifts[1][index].owner == nil
				table.insert(carrierNotes, player.Name .. " was caught")
			end
		end
	end
	check("presents: two carriers in one region - each either escaped with their present or lost it and one life", carriersOk, table.concat(carrierNotes, ", "))
	info(table.concat(carrierNotes, ", "))
	-- both press OPEN PRESENT at the same moment, each where they stand in the safe zone
	local openers = {}
	for _, player in ipairs({ first, second }) do
		if player and record(player).gift and record(player).secured then
			table.insert(openers, player)
		end
	end
	if #openers > 0 then
		forAll(openers, function(player)
			settled(player)
			return true
		end, 20)
		task.wait(1) -- (each screen learns ten times a second where its player is)
		local buttons = 0
		for _, player in ipairs(openers) do
			local snap = snapshot(player) or {}
			if snap.openVisible == true and type(snap.openLabel) == "string" and string.find(snap.openLabel, "OPEN PRESENT", 1, true) then
				buttons = buttons + 1
			end
		end
		check(string.format("open: %d player(s) with a safe present each have the OPEN PRESENT button on their own screen", #openers), buttons == #openers, buttons)
		Driver.pressButtonTogether(openers, "Open")
		waitFor(function()
			for _, player in ipairs(openers) do
				if record(player).completed < 1 then
					return false
				end
			end
			return true
		end, 5)
		task.wait(0.6)
		local opensOk = true
		for _, player in ipairs(openers) do
			local p = record(player)
			opensOk = opensOk and p.completed == 1 and p.level == 2 and #p.toys == 1
		end
		local untouched = true
		for _, player in ipairs(players) do
			if not table.find(openers, player) then
				local p = record(player)
				untouched = untouched and p.completed == 0 and p.level == 1 and #p.toys == 0
			end
		end
		check(string.format("open: %d player(s) press OPEN PRESENT at the same moment - each gets exactly one toy and one level", #openers), opensOk)
		check("open: nobody else gained anything from it", untouched)
	end

	-- 4. Roles for the rest of the race --------------------------------------------------------------------
	local leaderA, leaderB, leaver, extra = players[1], players[2], players[3], players[4]
	local reports = { [leaderA] = { fails = 0 }, [leaderB] = { fails = 0 } }
	local function race(player, preferred)
		local p = record(player)
		local report = reports[player]
		while core.phase == "Racing" and p.completed < levelCount and core.players[player.UserId] == p do
			local isLast = p.level == levelCount
			local ok, a, b = pcall(playLevel, player, preferred, isLast and function()
				error(FINAL, 0)
			end or nil)
			if not ok and a == FINAL then
				report.ready = true
				break
			elseif not ok then
				report.error = tostring(a)
				break
			elseif not a then
				report.fails = report.fails + 1
				report.lastFail = string.format("level %d: %s", p.level, tostring(b))
				if report.fails > 8 then
					break
				end
			end
		end
		report.done = true
	end
	task.spawn(race, leaderA, "green")
	task.spawn(race, leaderB, "green")
	local extraLevels = 0
	if extra then
		task.spawn(function()
			for _ = 1, 2 do
				if core.phase == "Racing" and (playLevel(extra, "green")) then
					extraLevels = extraLevels + 1
				end
			end
		end)
	end

	-- 5. A player leaves in the middle of the race while carrying a present --------------------------------
	local lp = record(leaver)
	local leaverSlot = lp.slot
	local carrying = false
	for _ = 1, 4 do
		if lp.gift and lp.secured then
			carrying = true -- (already holds a secured present from step 3)
			break
		end
		local pick = pickGift(leaver, "green")
		if pick and fetchGift(leaver, pick) then
			carrying = true
			break
		end
		settled(leaver)
	end
	check("leave: the player who is about to leave is carrying a present", carrying and lp.gift ~= nil)
	local heldLevel, heldIndex = lp.gift and lp.gift.level, lp.gift and lp.gift.index
	local roundBefore = core.roundId
	leaver:Kick("automated test: a player leaves in the middle of the race")
	waitFor(function()
		return core.players[leaver.UserId] == nil
	end, 15)
	task.wait(1)
	check("leave: the departed player is removed from the race", core.players[leaver.UserId] == nil)
	check("leave: their present is back in its place, not lost and not duplicated", heldLevel ~= nil and core.gifts[heldLevel][heldIndex].owner == nil and partsVisible(world.regions[heldLevel].gifts[heldIndex].parts), heldLevel)
	check("leave: the race carries on for the others as a real race", core.phase == "Racing" and core.practice == false and core.roundId == roundBefore, core.phase)
	check("leave: their trophy room is unclaimed again", world.bases[leaverSlot].sign.Text == "Trophy Room " .. leaverSlot, world.bases[leaverSlot].sign.Text)
	local remaining = {}
	for _, player in ipairs(players) do
		if player ~= leaver then
			table.insert(remaining, player)
		end
	end
	do
		local snap = snapshot(leaderA)
		check(string.format("leave: the standings on screen now list %d racers", #remaining), snap ~= nil and snap.standingsRows == #remaining, snap and snap.standingsRows)
	end

	-- 6. Two leaders reach their last present and open at the same moment --------------------------------------
	waitFor(function()
		return (reports[leaderA].ready and reports[leaderB].ready) or reports[leaderA].done and not reports[leaderA].ready or reports[leaderB].done and not reports[leaderB].ready or core.phase ~= "Racing"
	end, args.raceSeconds or 720)
	local a, b = record(leaderA), record(leaderB)
	local bothReady = reports[leaderA].ready == true and reports[leaderB].ready == true
	check(string.format("race: two players each completed %d levels and hold their last present, secured", levelCount - 1), bothReady and a.completed == levelCount - 1 and b.completed == levelCount - 1 and a.secured and b.secured, string.format("%s: %d done%s; %s: %d done%s", leaderA.Name, a.completed, reports[leaderA].lastFail and (" (" .. reports[leaderA].lastFail .. ")") or "", leaderB.Name, b.completed, reports[leaderB].lastFail and (" (" .. reports[leaderB].lastFail .. ")") or ""))
	info(string.format("the two leaders were caught %d and %d times on the way", a.catches, b.catches))
	if extra then
		check("race: the fourth player made progress of their own meanwhile", extraLevels >= 1 or record(extra).completed >= 1, record(extra).completed)
	end
	if not bothReady then
		finishUp(remaining, watch, health)
		return
	end
	local leaders = { leaderA, leaderB }
	forAll(leaders, function(player)
		settled(player)
		return true
	end, 20)
	task.wait(1)
	check("finish: both leaders stand in the safe zone with their last present, safe and unopened", a.safeNow == true and b.safeNow == true and a.gift ~= nil and b.gift ~= nil and core.phase == "Racing")
	Driver.pressButtonTogether(leaders, "Open")
	waitFor(function()
		return core.phase == "Results"
	end, 6)
	task.wait(1.2)
	local winners = (a.completed == levelCount and 1 or 0) + (b.completed == levelCount and 1 or 0)
	check("finish: two players press OPEN PRESENT on their last present at the same moment - the race ends with exactly one winner", core.phase == "Results" and winners == 1 and (core.winnerId == leaderA.UserId or core.winnerId == leaderB.UserId) and core.endReason == "Won", string.format("phase %s, %d finished", tostring(core.phase), winners))
	local winner, runnerUp = leaderA, leaderB
	if b.completed == levelCount then
		winner, runnerUp = leaderB, leaderA
	end
	local w, r = record(winner), record(runnerUp)
	info(winner.Name .. " won; " .. runnerUp.Name .. " was a moment too late")
	check("finish: the player who was a moment too late keeps all the levels but the last and a toy for each, no more", r.completed == levelCount - 1 and #r.toys == levelCount - 1 and #w.toys == levelCount, r.completed)
	local standings = {}
	pcall(function()
		standings = HttpService:JSONDecode(remotes:GetAttribute("Standings"))
	end)
	check("finish: the results list the winner first, then the runner-up, and not the player who left", #standings == #remaining and standings[1].name == winner.DisplayName and standings[2].name == runnerUp.DisplayName and remotes:GetAttribute("WinnerName") == winner.DisplayName, #standings)
	task.wait(2.4) -- (the winner on the podium first, then the results card)
	for _, player in ipairs(remaining) do
		local snap = snapshot(player)
		check("finish: " .. player.Name .. "'s screen shows the results exactly once", snap ~= nil and snap.notes.RaceOver == 1 and snap.modalTitle ~= nil and string.find(snap.modalTitle, "wins") ~= nil, snap and tostring(snap.modalTitle))
	end
	Driver.pressButton(runnerUp, "Open", true)
	task.wait(0.3)
	check("finish: OPEN sent to the server during the results changes nothing", r.completed == levelCount - 1 and #r.toys == levelCount - 1 and core.winnerId == winner.UserId and Hooks.lastDenied[runnerUp] ~= nil and Hooks.lastDenied[runnerUp].reason == "NotRacing", Hooks.lastDenied[runnerUp] and Hooks.lastDenied[runnerUp].reason)

	-- 7. Somebody leaves between races, then the rematch -------------------------------------------------------
	local stayers = {}
	if extra then
		-- four players: the fourth leaves while the results are showing
		check("between races: still showing the results", core.phase == "Results", core.phase)
		extra:Kick("automated test: a player leaves during the results")
		stayers = { leaderA, leaderB }
	else
		-- three players: back at headquarters the winner presses READY TO RACE,
		-- and the runner-up leaves during the countdown to the rematch
		waitFor(function()
			return core.phase == "Lobby"
		end, config.RESULTS_SECONDS + 8)
		Driver.getReady(winner)
		check("between races: back at headquarters the winner is ready, and the countdown to the rematch is running", core.phase == "Countdown" and core.roundId == roundBefore, core.phase)
		runnerUp:Kick("automated test: a player leaves during the countdown")
		stayers = { winner }
	end
	local gone = extra or runnerUp
	waitFor(function()
		return core.players[gone.UserId] == nil
	end, 15)
	check("between races: the player who left is removed", core.players[gone.UserId] == nil)
	waitFor(function()
		return core.phase == "Lobby" or core.phase == "Countdown"
	end, config.RESULTS_SECONDS + 8)
	check("between races: after the results everybody still here is back at headquarters", (core.phase == "Lobby" or core.phase == "Countdown") and core.roundId == roundBefore, core.phase)
	Driver.startRace(stayers, config.LOBBY_WAIT_SECONDS + 15)
	check("rematch: whoever is still here presses READY TO RACE and a new race starts", core.phase == "Racing" and core.roundId == roundBefore + 1, core.phase)
	for _, player in ipairs(stayers) do
		settled(player)
	end
	task.wait(1)
	fresh, why = roundIsFresh(stayers)
	check(string.format("rematch: every round stat is reset for the %d player(s) still here", #stayers), fresh, why)
	check(#stayers == 1 and "rematch: one player left, so it is a practice run" or "rematch: two players left, so it is a real race", core.practice == (#stayers == 1), tostring(core.practice))
	local worldOk, worldWhy = worldIsFresh()
	check("rematch: shelves are empty, every present is back, every reindeer is asleep", worldOk, worldWhy)
	check("rematch: the game is playable again (a level completed in the new race)", (playLevel(stayers[1], "green")))

	finishUp(stayers, watch, health)
end

-- soak --------------------------------------------------------------------------------------------

-- Counted at the same quiet moment of every race (just after it starts, when
-- the world has been put back), and without the players' own characters,
-- whose avatars differ and which are replaced whenever somebody resets.
local function serverSample()
	local world = #workspace:GetDescendants() -- counted as a client counts it (Tests/TestAgent, "resources")
	for _, player in ipairs(Players:GetPlayers()) do
		if player.Character then
			world = world - #player.Character:GetDescendants() - 1
		end
	end
	local instances = world + #game:GetService("ReplicatedStorage"):GetDescendants() + #Players:GetDescendants()
	local totalMb = 0
	pcall(function()
		totalMb = Stats:GetTotalMemoryUsageMb()
	end)
	return { instances = instances, world = world, luaKb = gcinfo(), totalMb = totalMb }
end

local function series(samples, key, format)
	local parts = {}
	for _, sample in ipairs(samples) do
		table.insert(parts, string.format(format, sample[key]))
	end
	return table.concat(parts, ", ")
end

-- "Keeps growing" means: higher after every single race, and clearly higher overall.
local function keepsGrowing(samples, key, allowance)
	local rising = true
	for i = 2, #samples do
		if samples[i][key] <= samples[i - 1][key] then
			rising = false
		end
	end
	local growth = samples[#samples][key] - samples[1][key]
	return rising and growth > allowance, growth
end

function CrowdSession.soak(args)
	local players = gather(args)
	if not players then
		return
	end
	local count = #players
	local rounds = args.rounds or 5
	local roundSeconds = args.roundSeconds or 75
	local health = Driver.startHealth()
	local watch = startWatch()
	-- after every race everybody is back at headquarters: each player presses READY TO RACE again, on their own screen
	local stopReady = Driver.keepReady(players)

	local fresh, why = roundIsFresh(players)
	check(string.format("start: all %d players race", count), fresh and core.practice == false, why)

	-- short races, ended by the race time limit
	config.RESULTS_SECONDS = 6
	config.RACE_TIME_LIMIT_SECONDS = roundSeconds
	config.RACE_TIME_WARNING_SECONDS = 12

	local serverSamples, clientSamples, rates = {}, {}, {}
	local played = 0
	local function measure()
		table.insert(serverSamples, serverSample())
		local reply = ask(players[1], "resources", {}, 8)
		if reply and type(reply.data) == "table" then
			-- every window's frame rate: one that is behind another program is drawn slowly whatever the game does
			local sample = reply.data
			local fpsList = { tostring(sample.fps) }
			sample.fpsBest, sample.fpsLeast = sample.fps, sample.fps
			for i = 2, #players do
				local other = players[i].Parent == Players and ask(players[i], "resources", {}, 8) or nil
				if other and type(other.data) == "table" and type(other.data.fps) == "number" then
					table.insert(fpsList, tostring(other.data.fps))
					sample.fpsBest = math.max(sample.fpsBest, other.data.fps)
					sample.fpsLeast = math.min(sample.fpsLeast, other.data.fps)
				end
			end
			sample.fpsAll = table.concat(fpsList, "/")
			table.insert(clientSamples, sample)
		end
	end
	local firstRound = core.roundId
	local toysWon, catchesSeen, timeoutsSeen, resets = 0, 0, 0, 0
	for round = 1, rounds do
		local roundId = firstRound + round - 1
		waitFor(function()
			return core.phase == "Racing" and core.roundId == roundId
		end, 40)
		if not check(string.format("round %d: the race is running", round), core.phase == "Racing" and core.roundId == roundId, core.phase) then
			break
		end
		for _, player in ipairs(players) do
			settled(player)
		end
		if round > 1 then
			task.wait(0.6)
			fresh, why = roundIsFresh(players)
			local worldOk, worldWhy = worldIsFresh()
			check(string.format("round %d: starts clean - stats reset, shelves empty, presents back, reindeer asleep", round), fresh and worldOk, (why or "") .. (worldWhy or ""))
			measure()
		end
		local beatsBefore, timeBefore, slowBefore = health.beats, health.time, health.slow
		-- every player does something different, all at once
		local puppetsDone = false
		task.spawn(function()
			forAll(players, function(player, i)
				local p = record(player)
				if i <= 2 then
					-- plays properly
					while core.phase == "Racing" and core.roundId == roundId do
						playLevel(player, "green")
						task.wait(0.2)
					end
				elseif i == 3 then
					-- takes the golden present beside the reindeer and just stands there: caught again and again, then a time-out
					while core.phase == "Racing" and core.roundId == roundId do
						local pick = p.timeoutUntil == 0 and pickGift(player, "gold") or nil
						if p.timeoutUntil > 0 then
							task.wait(0.5)
						elseif pick and fetchGift(player, pick) then
							waitFor(function()
								return p.gift == nil or core.phase ~= "Racing"
							end, 15)
						else
							task.wait(0.5)
						end
					end
				else
					-- takes a present, then resets their character (the "Reset" button)
					while core.phase == "Racing" and core.roundId == roundId do
						local pick = p.timeoutUntil == 0 and pickGift(player, "green") or nil
						if p.timeoutUntil > 0 then
							task.wait(0.5)
						elseif pick and fetchGift(player, pick) then
							local _, humanoid = rootOf(player)
							if humanoid then
								humanoid.Health = 0
								resets = resets + 1
							end
							waitFor(function()
								return rootOf(player) ~= nil and p.alive and not p.pending
							end, 10)
						else
							task.wait(0.5)
						end
					end
				end
				return true
			end, roundSeconds + 60)
			puppetsDone = true
		end)
		-- the moment the race ends is the moment to look: the results only stay for a few seconds
		waitFor(function()
			return core.phase ~= "Racing" or core.roundId ~= roundId
		end, roundSeconds + 20)
		local endedBy, winnerAtEnd, phaseAtEnd = core.endReason, core.winnerId, core.phase
		check(string.format("round %d: the time limit ended the race - nobody wins a race that ran out of time", round), phaseAtEnd == "Results" and endedBy == "TimeUp" and winnerAtEnd == nil, string.format("phase %s, ended by %s", tostring(phaseAtEnd), tostring(endedBy)))
		for _, entry in ipairs(core.standings or {}) do
			toysWon = toysWon + (entry.toys or 0)
			catchesSeen = catchesSeen + (entry.catches or 0)
		end
		for _, player in ipairs(players) do
			if record(player).timeoutUntil > 0 then
				timeoutsSeen = timeoutsSeen + 1
			end
		end
		if round == 1 then
			local snap = snapshot(players[2])
			check("round 1: the screen says \"Time's up!\" and was warned beforehand", snap ~= nil and snap.modalTitle ~= nil and string.find(snap.modalTitle, "Time's up", 1, true) ~= nil and (snap.notes.TimeWarning or 0) == 1, snap and tostring(snap.modalTitle))
		end
		-- the puppets must all have let go before the next race begins
		waitFor(function()
			return puppetsDone
		end, 9)
		check(string.format("round %d: every test player stopped when the race ended", round), puppetsDone and (core.phase == "Results" or core.phase == "Lobby" or core.phase == "Countdown"), tostring(core.phase))
		played = played + 1
		table.insert(rates, { rate = (health.beats - beatsBefore) / math.max(0.001, health.time - timeBefore), slow = health.slow - slowBefore })
	end

	-- the race after the last one: the final clean start to measure, and nobody plays it
	config.RACE_TIME_LIMIT_SECONDS = 600
	config.RACE_IDLE_RESTART_SECONDS = 14
	config.RACE_IDLE_WARNING_SECONDS = 7
	local idleRound = firstRound + played
	waitFor(function()
		return core.phase == "Racing" and core.roundId == idleRound
	end, 40)
	check("idle: the next race starts", core.phase == "Racing" and core.roundId == idleRound, core.phase)
	stopReady() -- from here nobody presses anything by themselves
	for _, player in ipairs(players) do
		settled(player)
		stop(player)
	end
	local idleStart = os.clock()
	task.wait(0.6)
	measure()

	info(string.format("in %d races: %d toys won, %d catches, %d resets while carrying, %d player(s) in time-out when a race ended", played, toysWon, catchesSeen, resets, timeoutsSeen))
	check("soak: the races really exercised the game (toys won, players caught, characters reset)", toysWon >= played and catchesSeen >= played and (count < 4 or resets >= played), string.format("%d toys, %d catches, %d resets", toysWon, catchesSeen, resets))
	if #serverSamples >= 3 then
		info("server objects at the start of each later race: " .. series(serverSamples, "instances", "%d"))
		info("server script memory at the start of each later race (KB): " .. series(serverSamples, "luaKb", "%d"))
		info("server total memory at the start of each later race (MB): " .. series(serverSamples, "totalMb", "%.0f"))
		info("server updates per second in each race: " .. series(rates, "rate", "%.0f") .. "; updates slower than 100 ms: " .. series(rates, "slow", "%d"))
		local growing, growth = keepsGrowing(serverSamples, "instances", 0)
		check("leaks: the number of objects on the server does not grow from race to race", not growing and math.abs(growth) <= 20, growth)
		growing, growth = keepsGrowing(serverSamples, "luaKb", 400)
		check("leaks: script memory on the server does not keep growing from race to race", not growing, growth)
		growing, growth = keepsGrowing(serverSamples, "totalMb", 60)
		check("leaks: total server memory does not keep growing from race to race", not growing, growth)
		local slowest = math.huge
		for _, entry in ipairs(rates) do
			slowest = math.min(slowest, entry.rate)
		end
		check("performance: the server keeps up in every race (at least 50 updates per second on average)", slowest >= 50, slowest)
	else
		check("soak: enough races were played to compare", false, #serverSamples)
	end
	if #clientSamples >= 3 then
		info("client world objects at the start of each later race: " .. series(clientSamples, "world", "%d"))
		info("client screen objects at the start of each later race: " .. series(clientSamples, "gui", "%d"))
		info("client script memory at the start of each later race (KB): " .. series(clientSamples, "luaKb", "%d"))
		info("client total memory at the start of each later race (MB): " .. series(clientSamples, "totalMb", "%.0f"))
		-- rc4: where that memory is. "The game's own" is what scripts and the things they make
		-- use (instances, the script heap, signals, screens): a leak of ours would show there.
		-- The rest is the engine's (pictures, shapes, sound, physics), which it fills as a
		-- player sees more of the world and then keeps.
		local first, last = clientSamples[1], clientSamples[#clientSamples]
		if first.tags and last.tags and next(first.tags) ~= nil then
			info("client memory that is the game's own (instances, scripts, signals, screens), at the start of each later race (MB): " .. series(clientSamples, "ownMb", "%.1f"))
			local grew = {}
			for name, mb in pairs(last.tags) do
				local was = first.tags[name] or 0
				if math.abs(mb - was) >= 2 then
					table.insert(grew, { name = name, from = was, to = mb })
				end
			end
			table.sort(grew, function(a, b)
				return (a.to - a.from) > (b.to - b.from)
			end)
			local parts = {}
			for _, one in ipairs(grew) do
				table.insert(parts, string.format("%s %.0f to %.0f", one.name, one.from, one.to))
			end
			info("client memory by kind that changed by 2 MB or more from the first of those races to the last: " .. (#parts > 0 and table.concat(parts, "; ") or "none"))
			local growingOwn, ownGrowth = keepsGrowing(clientSamples, "ownMb", 0)
			check("leaks: the memory that is the game's own on a client does not keep growing from race to race", not (growingOwn and ownGrowth > 8), string.format("%.1f MB", ownGrowth))
		end
		info("client frames per second over each race, every window: " .. series(clientSamples, "fpsAll", "%s"))
		local growing, growth = keepsGrowing(clientSamples, "gui", 0)
		check("leaks: the number of screen objects on a client does not grow from race to race", not growing and math.abs(growth) <= 10, growth)
		-- (the world is streamed: a device is sent more of it as its player gets about, so the
		-- count may go up now and then - but not after every race, and never past what the server has)
		growing, growth = keepsGrowing(clientSamples, "world", 0)
		local most = 0
		for _, sample in ipairs(clientSamples) do
			most = math.max(most, sample.world)
		end
		local serverWorld = serverSamples[#serverSamples].world
		info(string.format("the server's world has %d objects; the most a client held was %d", serverWorld, most))
		check("leaks: the number of world objects on a client does not grow race after race, and is never more than the server's world", not growing and most <= serverWorld + 40, string.format("%d more than at first; most %d of %d", growth, most, serverWorld))
		growing, growth = keepsGrowing(clientSamples, "luaKb", 600)
		check("leaks: script memory on a client does not keep growing", not growing, growth)
		-- A window that is behind another program is drawn at 15 frames a second whatever the
		-- game does, so a race in which every window showed that rate measured nothing.
		local slowest, measured, unmeasured = math.huge, 0, 0
		for _, sample in ipairs(clientSamples) do
			local best = sample.fpsBest or sample.fps
			if best >= 13 and best <= 16 and (sample.fpsLeast or best) >= 13 then
				unmeasured = unmeasured + 1
			else
				measured = measured + 1
				slowest = math.min(slowest, best)
			end
		end
		if unmeasured > 0 then
			info(string.format("NOT MEASURED: in %d of %d races every client window was behind another program and drawn at 15 frames per second; those races say nothing about speed on a client", unmeasured, #clientSamples))
		end
		if measured > 0 then
			check(string.format("performance: in each of the %d races that had a window in front, that window was drawn at 30 frames per second or more (this PC, several windows at once)", measured), slowest >= 30, slowest)
		end
	else
		check("soak: the client reported its measurements", false, #clientSamples)
	end

	-- A race nobody plays: warning, then a restart ------------------------------------------------------
	waitFor(function()
		return core.phase ~= "Racing" or core.roundId ~= idleRound
	end, 25)
	local quietFor = os.clock() - idleStart
	check("idle: when nobody plays, the race is called off after the set time (14 s in this test) and everybody is back at headquarters", core.phase == "Lobby" and core.roundId == idleRound and quietFor >= 9 and quietFor <= 20, string.format("phase %s after %.0fs", tostring(core.phase), quietFor))
	do
		local snap = snapshot(players[1])
		check("idle: players were warned first, then told about the restart", snap ~= nil and (snap.notes.IdleWarning or 0) == 1 and (snap.notes.IdleRestart or 0) == 1, snap and HttpService:JSONEncode(snap.notes))
	end
	task.wait(3)
	check("idle: no new race starts until somebody presses READY TO RACE", core.phase == "Lobby" and core.roundId == idleRound, core.phase)
	Driver.startRace(players, config.LOBBY_WAIT_SECONDS + 15)
	task.wait(0.6)
	fresh, why = roundIsFresh(players)
	check("idle: everybody gets a fresh race when they are ready again", core.phase == "Racing" and core.roundId == idleRound + 1 and fresh, why)
	-- one player walking about is enough to keep a race alive
	local walker = players[1]
	local spotA, spotB = layout.lobbySpot(1), layout.lobbySpot(5)
	local walkStart = os.clock()
	while os.clock() - walkStart < 19 and core.roundId == idleRound + 1 and core.phase == "Racing" do
		walkTo(walker, { x = spotA.x, z = spotA.z }, { radius = 3, timeout = 6 })
		walkTo(walker, { x = spotB.x, z = spotB.z }, { radius = 3, timeout = 6 })
	end
	check("idle: one player walking about keeps the race going past that time", core.phase == "Racing" and core.roundId == idleRound + 1 and os.clock() - walkStart >= 18, string.format("phase %s after %.0fs", tostring(core.phase), os.clock() - walkStart))

	finishUp(players, watch, health)
end

return CrowdSession
