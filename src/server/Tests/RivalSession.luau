--[[
	Reindeer Run - automated tests of the AI racers in a real Studio test session.

	Started by tools/studio_test.py (suites rivals1, rivals3 and rivals6). Runs on
	the server and plays every connected player like a puppet (see Tests/Driver);
	the AI racers are left entirely to themselves.

	rivals1 : one person and five AI racers. A whole race from the first step to
	          the results, which an AI racer wins by itself, then the rematch.
	rivals3 : three people. One is away when the race starts (two people and
	          four AI), arrives in the middle of it, presses JOIN THE RACE and
	          takes the place of an AI racer that is carrying a present; later drops out and comes
	          back; a person wins; the rematch is three people and three AI;
	          then somebody really leaves and an AI racer takes the free place.
	rivals6 : six people - no AI racers at all - until one of them leaves.

	What cannot be done in a Studio test session is said where it matters: a
	client cannot join a session that has started or rejoin after leaving. So a
	person "arriving" or "coming back" here is a real connected client that the
	game has been told (through its own join and leave handlers) had left.

	Never part of the file built for playing and publishing.
]]

local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local CollectionService = game:GetService("CollectionService")

local Driver = require(script.Parent:WaitForChild("Driver"))
local Hooks = Driver.Hooks
local info = Driver.info
local check = Driver.check
local waitFor = Driver.waitFor
local snapshot = Driver.snapshot
local record = Driver.record
local rootOf = Driver.rootOf
local flat = Driver.flat
local here = Driver.here
local walkTo = Driver.walkTo
local settled = Driver.settled
local goToRegion = Driver.goToRegion
local pickGift = Driver.pickGift
local fetchGift = Driver.fetchGift
local runHome = Driver.runHome
local playLevel = Driver.playLevel
local partsVisible = Driver.partsVisible

local RivalSession = {}

local core, world, layout, config
local remotes, rivals, views

-- Small helpers -------------------------------------------------------------------------------------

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

local function bots()
	return core:_rivalList()
end

local function figureCount()
	local n = 0
	for id, view in pairs(views) do
		if view.model and view.model.Parent and core.players[id] then
			n = n + 1
		end
	end
	return n
end

local function lifeStat(player, key)
	return player:GetAttribute("RRLife_" .. key) or 0
end

local function racing()
	local people, ai = 0, 0
	for _, p in pairs(core.players) do
		if p.racing then
			if p.bot then
				ai = ai + 1
			else
				people = people + 1
			end
		end
	end
	return people, ai
end

local function standings()
	local list = {}
	pcall(function()
		list = HttpService:JSONDecode(remotes:GetAttribute("Standings"))
	end)
	return list
end

-- Is this spot (in a region's own coordinates) inside the body of a wall or a building?
local function insideWall(region, lx, lz)
	for _, rect in ipairs(region.walls) do
		if rect.solid then
			local ox, oz = lx - rect.x, lz - rect.z
			local along = ox * rect.dx + oz * rect.dz
			local across = -ox * rect.dz + oz * rect.dx
			if math.abs(along) < rect.hl - 0.4 and math.abs(across) < rect.ht - 0.4 then
				return true
			end
		end
	end
	return false
end

--[[
	Watches, twenty times a second for the whole session:
	  * the rules that must hold at every moment (presents, lives, powers, workshops)
	  * that every AI racer's figure is where the rules say the racer is
	  * that no AI racer is ever inside a wall, or carries anything in a time-out
	  * that every catch costs an AI racer exactly one life
	and counts what the AI racers did.
]]
local function startWatch()
	local watch = {
		looks = 0,
		running = true,
		started = os.clock(),
		problem = nil,
		rivalProblem = nil,
		worstOff = 0,
		mostKnown = 0,
		carried = {},
		secured = {},
		caught = {},
		frozen = {},
		hidden = {},
		mostCarrying = 0,
		last = {},
	}
	local function rivalTrouble(text)
		if not watch.rivalProblem then
			watch.rivalProblem = string.format("%s (%.0fs into the test, phase %s)", text, os.clock() - watch.started, tostring(core.phase))
		end
	end
	task.spawn(function()
		while watch.running do
			local problem = Driver.invariantProblem()
			watch.looks = watch.looks + 1
			if problem and not watch.problem then
				watch.problem = string.format("%s (%.0fs into the test, phase %s)", problem, os.clock() - watch.started, tostring(core.phase))
			end
			local t = Hooks.now()
			local carrying = 0
			for _, p in ipairs(bots()) do
				local view = views[p.id]
				-- (during a race, which is when the rules follow where racers are; and not in the instant
				-- after the game has put it somewhere: the rules learn the new place at the next update)
				if view and view.root and p.x and not p.pending and p.racing and core.phase == "Racing" then
					local at = view.root.Position
					watch.worstOff = math.max(watch.worstOff, flat({ x = at.X, z = at.Z }, p))
				end
				if p.gift then
					watch.carried[p.id] = true
					if p.secured then
						watch.secured[p.id] = true
					else
						carrying = carrying + 1
					end
				end
				if p.catches > 0 then
					watch.caught[p.id] = p.catches
				end
				if p.hidden then
					watch.hidden[p.id] = true
				end
				if p.timeoutUntil > t then
					watch.frozen[p.id] = true
					if p.gift then
						rivalTrouble(p.name .. " holds a present during its time-out")
					end
				end
				-- every catch costs exactly one life (toys can give lives back, so the two are compared catch by catch)
				local last = watch.last[p.id]
				if last and last.round == core.roundId and p.catches == last.catches + 1 and p.completed == last.completed and p.lives ~= last.lives - 1 then
					rivalTrouble(string.format("%s went from %d lives to %d on being caught once", p.name, last.lives, p.lives))
				end
				if p.lives < 0 or p.lives > config.LIVES or (p.racing and core.phase == "Racing" and p.timeoutUntil == 0 and p.lives < 1) then
					rivalTrouble(string.format("%s has %d lives", p.name, p.lives))
				end
				if last and last.round == core.roundId and p.completed > last.completed and core.phase == "Racing" then
					watch.opened = (watch.opened or 0) + 1
					if p.completed > last.completed + 1 then
						rivalTrouble(p.name .. " went up more than one level at once")
					end
					if p.x and not layout.inVillage(p.x, p.z, -1.5) then
						rivalTrouble(string.format("%s opened a present %.0f studs outside the safe zone", p.name, math.sqrt(p.x * p.x + p.z * p.z) - config.VILLAGE_RADIUS))
					end
				end
				watch.last[p.id] = { round = core.roundId, catches = p.catches, completed = p.completed, lives = p.lives }
				if p.racing and core.phase == "Racing" and p.x and not layout.inVillage(p.x, p.z, 0) then
					local region = layout.regions[p.level]
					local lx, lz = region.toLocal(p.x, p.z)
					if insideWall(region, lx, lz) then
						rivalTrouble(string.format("%s is inside a wall in region %d", p.name, p.level))
					end
				end
			end
			watch.mostCarrying = math.max(watch.mostCarrying, carrying)
			for _, deer in ipairs(core.deer) do
				local known = 0
				for _ in pairs(deer.known) do
					known = known + 1
				end
				watch.mostKnown = math.max(watch.mostKnown, known)
			end
			task.wait(0.05)
		end
	end)
	return watch
end

local function count(set)
	local n = 0
	for _ in pairs(set) do
		n = n + 1
	end
	return n
end

-- Connects and waits for every client; everybody is at headquarters and nobody has pressed READY TO RACE.
local function gather(args)
	core, world, layout, config = Driver.init()
	remotes = Driver.remotes
	rivals, views = Hooks.rivals, Hooks.rivalViews
	local wanted = args.players or 1
	waitFor(function()
		return #Players:GetPlayers() >= wanted
	end, 120)
	local players = Players:GetPlayers()
	table.sort(players, function(a, b)
		return a.Name < b.Name
	end)
	if not check(string.format("session: %d real client(s) joined", wanted), #players == wanted, #players) then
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
	check("headquarters: nobody has pressed READY TO RACE, so no race and no countdown is running", core.phase == "Lobby" and core.roundId == 0, core.phase)
	return players
end

-- Several people press READY TO RACE on their own screens, at once.
local function allReady(list)
	local done = 0
	for _, player in ipairs(list) do
		task.spawn(function()
			Driver.getReady(player)
			done = done + 1
		end)
	end
	waitFor(function()
		return done == #list
	end, 10)
	for _, player in ipairs(list) do
		local p = record(player)
		if not (p and core:_wants(p)) then
			return false
		end
	end
	return true
end

-- The AI racers waiting on the start line before a race. (At headquarters a
-- place on the line belongs to a person only once they have pressed READY TO
-- RACE; one place is always kept for a person.)
local function checkLobby(players, wantedAi, headline)
	waitFor(function()
		return #bots() == wantedAi and figureCount() == wantedAi
	end, 5)
	local list = bots()
	local names, distinct, marked = {}, true, true
	for _, p in ipairs(list) do
		if names[p.name] then
			distinct = false
		end
		names[p.name] = true
		marked = marked and string.sub(p.name, -5) == " (AI)" and type(p.id) == "string" and string.sub(p.id, 1, 3) == "AI:"
	end
	check(headline or string.format("lobby: %d person/people here, so %d AI racer(s) fill the other places on the start line (six racers in all)", #players, wantedAi), #list == wantedAi, #list)
	if wantedAi > 0 then
		check("lobby: every AI racer has its own name, ending in \"(AI)\"", distinct and marked)
		check("lobby: every AI racer has a figure standing in the world", figureCount() == wantedAi and #CollectionService:GetTagged("ReindeerRunRival") == wantedAi, figureCount())
		local lined, pads = true, {}
		for _, p in ipairs(list) do
			local pad = p.pad and layout.start.pads[p.pad]
			local view = views[p.id]
			if not (pad and view and view.root and flat({ x = view.root.Position.X, z = view.root.Position.Z }, pad) < 2.5) or pads[p.pad] then
				lined = false
			end
			pads[p.pad or 0] = true
		end
		check("lobby: they wait on the start line, each on a place of its own", lined)
		-- (a device that is still starting up may not answer, or may not have built its
		-- name tags yet: wait for the screen rather than for a fixed time, and say how long)
		local snap, why
		local waited = os.clock()
		waitFor(function()
			snap, why = snapshot(players[1])
			-- (and the plates of the tags drawn, with their coloured edges: a frame or two later)
			return snap ~= nil and snap.rivalsSeen == wantedAi and snap.rivalsTagged == wantedAi and (snap.rivalEdges == nil or snap.rivalEdges == wantedAi)
		end, 15)
		info(string.format("lobby: the first player's screen showed the AI racers and their name tags %.1f seconds after the test began to look", os.clock() - waited))
		check(string.format("lobby: a player sees all %d figures on their own screen, each with a name tag that says \"AI racer\"", wantedAi), snap ~= nil and snap.rivalsSeen == wantedAi and snap.rivalsTagged == wantedAi, snap and string.format("%d seen, %d tagged", snap.rivalsSeen, snap.rivalsTagged) or ("the device gave no picture of its screen: " .. tostring(why)))
		-- rc4 look: told apart by outfit and colour, marked AI on chest and back, tags drawn whole
		check(string.format("lobby: the %d figures wear %d different outfits in %d different colours, each colour is the edge of its name tag, and every one has \"AI\" on chest and back", wantedAi, wantedAi, wantedAi), snap ~= nil and snap.rivalOutfits == wantedAi and snap.rivalSigns == wantedAi and snap.rivalEdges == wantedAi and snap.rivalBibs == wantedAi, snap and string.format("%s outfits, %s colours, %s edges, %s with both bibs", tostring(snap.rivalOutfits), tostring(snap.rivalSigns), tostring(snap.rivalEdges), tostring(snap.rivalBibs)))
		-- (a second look a moment later: in the frame a tag first appears its plate is not yet
		-- fitted to its words, and what is measured then is not what is seen)
		task.wait(1)
		snap = snapshot(players[1]) or snap
		check("lobby: no name tag covers another, none is cut short, none lies in the top of the screen, none shows through a wall", snap ~= nil and snap.tagsCovering == 0 and snap.tagsCut == 0 and snap.tagsInTop == 0 and snap.tagsThroughWalls == 0 and snap.tagsUnseen == 0, snap and string.format("%s drawn: %s covering, %s cut, %s in the top, %s through walls, %s of racers out of sight", tostring(snap.tagsDrawn), tostring(snap.tagsCovering), tostring(snap.tagsCut), tostring(snap.tagsInTop), tostring(snap.tagsThroughWalls), tostring(snap.tagsUnseen)))
	else
		check("lobby: no AI racer figure anywhere", figureCount() == 0 and #CollectionService:GetTagged("ReindeerRunRival") == 0, figureCount())
		local snap = snapshot(players[1])
		check("lobby: a player sees no AI racers on their own screen", snap ~= nil and snap.rivalsSeen == 0 and snap.aiRows == 0, snap and snap.rivalsSeen)
	end
end

-- These people press READY TO RACE (after the results, once everybody is back
-- at headquarters) and the race starts.
local function waitForRace(players, roundId)
	if roundId ~= nil and core.roundId < roundId then
		waitFor(function()
			return core.phase == "Lobby" or core.phase == "Countdown" or (core.phase == "Racing" and core.roundId == roundId)
		end, config.RESULTS_SECONDS + 25)
	end
	Driver.startRace(players, config.LOBBY_WAIT_SECONDS + 15)
	task.wait(1)
	return core.phase == "Racing" and (roundId == nil or core.roundId == roundId)
end

-- Everybody, person or AI, starts a race level, with nothing, from a place of their own on the start line.
local function startIsEqual(players)
	local slots, problems = {}, {}
	local function look(p, label)
		if not (p.racing and p.level == 1 and p.completed == 0 and p.lives == config.LIVES and #p.toys == 0 and p.gift == nil and p.timeoutUntil == 0) then
			table.insert(problems, string.format("%s racing=%s level=%d done=%d lives=%d toys=%d", label, tostring(p.racing), p.level, p.completed, p.lives, #p.toys))
		end
		if p.speed ~= config.BASE_SPEED or p.grace ~= config.BASE_GRACE or next(p.powers) ~= nil or p.shield ~= 0 then
			table.insert(problems, label .. " does not have the starting stats")
		end
		if p.slot == nil or slots[p.slot] then
			table.insert(problems, label .. " shares place " .. tostring(p.slot))
		else
			slots[p.slot] = true
		end
	end
	for _, player in ipairs(players) do
		local p = record(player)
		if not p then
			table.insert(problems, player.Name .. " has no record")
		else
			look(p, player.Name)
			local position = here(player)
			if p.slot and (not position or flat(position, layout.start.pads[p.slot]) > 8) then
				table.insert(problems, player.Name .. " is not standing on their own place on the start line")
			end
		end
	end
	for _, p in ipairs(bots()) do
		look(p, p.name)
		if p.slot and (not p.x or flat(p, layout.start.pads[p.slot]) > 75) then
			table.insert(problems, p.name .. " did not start from its own place on the start line")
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
	for level in ipairs(world.regions) do
		for index, state in ipairs(core.gifts[level]) do
			if state.owner ~= nil then
				table.insert(problems, string.format("present %d/%d is held", level, index))
			end
		end
		if core.deer[level].mode ~= "sleep" then
			table.insert(problems, "reindeer " .. level .. " is not asleep")
		end
	end
	return #problems == 0, table.concat(problems, "; ")
end

local function checkStart(players, wantedAi, label)
	local people, ai = racing()
	check(string.format("%s: %d person/people and %d AI racer(s) race, six in all, as a real race (not practice)", label, #players, wantedAi), people == #players and ai == wantedAi and core.phase == "Racing" and core.practice == false, string.format("%d people, %d AI, practice=%s", people, ai, tostring(core.practice)))
	local equal, why = startIsEqual(players)
	check(string.format("%s: everybody - person or AI - starts level one with three lives, no toys, the same speed, from a place of their own on the start line", label), equal, why)
	local snap = snapshot(players[1])
	-- (a client that only pretends to have left is still connected, and the screen lists everybody who is here)
	local here = #Players:GetPlayers()
	check(string.format("%s: the standings on a player's screen list everybody - %d people here and %d AI racers, marked AI", label, here, wantedAi), snap ~= nil and snap.standingsRows == here + ai and snap.aiRows == wantedAi, snap and string.format("%d rows, %d AI", snap.standingsRows, snap.aiRows))
end

-- A puppet that keeps playing levels until told to stop.
local function startPlaying(player, tier, restSeconds, holdAt)
	local job = { playing = true, idle = false, levels = 0 }
	task.spawn(function()
		local p = record(player)
		while job.playing and p and core.players[player.UserId] == p do
			if core.phase == "Racing" and p.racing and (holdAt == nil or p.completed < holdAt) then
				local ok, done = pcall(playLevel, player, tier or "green")
				if ok and done then
					job.levels = job.levels + 1
				end
			else
				-- strolling about the avenue still counts as playing (the race is not restarted for idleness)
				if core.phase == "Racing" and p.racing then
					local a, b = layout.lobbySpot(1), layout.lobbySpot(5)
					pcall(walkTo, player, { x = a.x, z = a.z }, { radius = 3, timeout = 8 })
					pcall(walkTo, player, { x = b.x, z = b.z }, { radius = 3, timeout = 8 })
				end
			end
			local rest = os.clock() + (restSeconds or 0.3)
			while job.playing and os.clock() < rest do
				task.wait(0.2)
			end
		end
		job.idle = true
	end)
	return job
end

local function stopPlaying(job, timeout)
	job.playing = false
	return waitFor(function()
		return job.idle
	end, timeout or 150)
end

-- The game is told that this (really connected) player has left, exactly as when a player leaves.
local function pretendLeave(player)
	Hooks.playerRemoving(player)
end

-- ... and that they have arrived, exactly as when a player joins.
local function pretendArrive(player)
	local root = rootOf(player)
	local oldTag = root and root:FindFirstChild("ReindeerRunTag")
	if oldTag then
		oldTag:Destroy() -- (a player who really arrives has a new character without one)
	end
	Hooks.playerAdded(player)
	return waitFor(function()
		local p = record(player)
		return p ~= nil and p.alive and not p.pending
	end, 10)
end

local function summary(watch)
	local list = bots()
	local parts = {}
	for _, p in ipairs(list) do
		table.insert(parts, string.format("%s level %d, %d toys, caught %d", string.gsub(p.name, " %(AI%)", ""), p.level, #p.toys, p.catches))
	end
	info("AI racers now: " .. table.concat(parts, "; "))
	local c = rivals.counts
	info(string.format("AI racers so far: %d presents taken (%d fumbled or lost to somebody quicker), %d opened, %d magic powers used, %d dodges, %d route searches, %d times stuck and freed", c.grabs, c.missed, c.opens, c.powers, c.dodges, c.searches, c.stuck))
	if watch then
		info(string.format("AI racers watched: %d carried a present, %d got one home, %d were caught at least once, %d sat out a time-out, %d used a hiding place; most racers one reindeer was after at once: %d", count(watch.carried), count(watch.secured), count(watch.caught), count(watch.frozen), count(watch.hidden), watch.mostKnown))
	end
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
	summary(watch)
	check(string.format("rules: presents, lives, powers and workshops stayed consistent - people and AI racers alike - at every one of %d looks", watch.looks), watch.problem == nil, watch.problem)
	check("AI racers: never inside a wall, never holding a present in a time-out, every catch costing exactly one life", watch.rivalProblem == nil, watch.rivalProblem)
	check("AI racers: every figure stayed where the rules say its racer is", watch.worstOff < 3, string.format("%.1f studs", watch.worstOff))
	local problems = Hooks.problems or {}
	check("server: no errors or warnings were logged during the session", #problems == 0, #problems)
	local tooFast = core.tooFast
	check("movement: nobody - person or AI racer - was judged to be moving too fast, by either check, in the whole session", tooFast.budget == 0 and tooFast.pace == 0, string.format("teleport check %d, pace check %d", tooFast.budget, tooFast.pace))
	local perf = Hooks.perf
	check("AI racers: their code never failed (a failure would be caught so that the race goes on, and counted)", perf ~= nil and perf.rivalErrors == 0, perf and perf.rivalErrors)
	if perf and perf.allSteps > 0 then
		local average = perf.allTotal / perf.allSteps * 1000
		info(string.format("server: the rules and the AI racers together took %.2f ms per update on average, %.1f ms at the longest (during %s; this PC, in Studio); %d route searches in all", average, perf.allWorst * 1000, tostring(perf.allWorstPhase), perf.searches))
		check("performance: the rules and the AI racers take under 2 ms of each update on average (an update has 16 ms)", average < 2, string.format("%.2f ms", average))
	end
	Driver.reportNoise()
	if health and health.beats > 0 then
		local rate = health.beats / health.time
		info(string.format("server: %.0f updates per second on average over %.0fs; %d updates slower than 100 ms; slowest %.0f ms", rate, health.time, health.slow, health.worst * 1000))
		check("performance: the server keeps up (at least 50 updates per second on average)", rate >= 50, rate)
	end
end

-- rivals1: one person and five AI racers ---------------------------------------------------------------

local function solo(args, players)
	local player = players[1]
	local levelCount = #config.LEVELS
	checkLobby(players, 5)
	check("lobby: the game tells the screen that AI racers are on", remotes:GetAttribute("RivalsOn") == true)
	local racesBefore, winsBefore, practiceBefore = lifeStat(player, "RacesPlayed"), lifeStat(player, "Wins"), lifeStat(player, "PracticeRuns")
	if not check("start: the race begins", waitForRace(players), core.phase) then
		return
	end
	local health = Driver.startHealth()
	local watch = startWatch()
	local firstRound = core.roundId
	checkStart(players, 5, "start")
	check("start: one person and AI racers - the race counts as a race with opponents, with one person in it", core.contest == true and core.humanContest == false)

	-- the person plays the first levels, then strolls about and lets the AI racers get on with it
	local job = startPlaying(player, "green", 1, args.holdAt or 3)

	-- 1. The AI racers do everything a person does, by themselves ------------------------------------
	local seenCarry, seenLimbs = false, false
	local tagLooks, tagFaults = 0, { cut = 0, covering = 0, top = 0, doubled = 0 }
	waitFor(function()
		local opened, withOne = 0, 0
		for _, p in ipairs(bots()) do
			opened = opened + p.completed
			if p.completed >= 1 then
				withOne = withOne + 1
			end
		end
		return opened >= 6 and withOne >= 4 or core.phase ~= "Racing"
	end, args.watchSeconds or 300)
	do
		local opened, withOne, toysOk = 0, 0, true
		for _, p in ipairs(bots()) do
			opened = opened + p.completed
			if p.completed >= 1 then
				withOne = withOne + 1
			end
			toysOk = toysOk and #p.toys == p.completed and p.level == math.min(p.completed + 1, levelCount)
		end
		check("AI racers: at least four of the five went out, took a present, escaped and opened it once safe", withOne >= 4 and opened >= 6, string.format("%d of 5, %d presents opened", withOne, opened))
		check("AI racers: every present opened gave exactly one toy and one level", toysOk)
		check(string.format("AI racers: they open presents by the same rule as people - all %d so far were opened inside the safe zone", watch.opened or 0), (watch.opened or 0) >= 1 and (watch.rivalProblem == nil or string.find(watch.rivalProblem, "safe zone", 1, true) == nil), watch.rivalProblem or watch.opened)
		check("AI racers: they were chased - a reindeer was after an AI racer's present", count(watch.carried) >= 4 and watch.mostKnown >= 1, count(watch.carried))
	end
	-- on the player's own screen: figures walking with moving limbs, one of them carrying a present
	for _ = 1, 40 do
		local carrying = false
		for _, p in ipairs(bots()) do
			carrying = carrying or p.gift ~= nil
		end
		if carrying then
			local snap = snapshot(player)
			if snap then
				seenCarry = seenCarry or snap.rivalsCarrying >= 1
				-- (rc4 look) the name tags, every time the screen is looked at during the race
				tagLooks = tagLooks + 1
				tagFaults.cut = math.max(tagFaults.cut, snap.tagsCut or 0)
				tagFaults.covering = math.max(tagFaults.covering, snap.tagsCovering or 0)
				tagFaults.top = math.max(tagFaults.top, snap.tagsInTop or 0)
				tagFaults.doubled = math.max(tagFaults.doubled, snap.tagsDoubled or 0)
				seenLimbs = seenLimbs or snap.rivalsAnimated >= 1
			end
		end
		if (seenCarry and seenLimbs) or core.phase ~= "Racing" then
			break
		end
		task.wait(1.5)
	end
	check("screen: the player sees an AI racer carrying its present", seenCarry)
	check("screen: the AI racers' arms and legs move on the player's screen", seenLimbs)
	check(string.format("screen: in %d looks at the player's screen during the race no name tag was cut short, covered another, lay in the top of the screen or was drawn twice", tagLooks), tagLooks >= 1 and tagFaults.cut == 0 and tagFaults.covering == 0 and tagFaults.top == 0 and tagFaults.doubled == 0, string.format("at worst %d cut, %d covering, %d in the top, %d drawn twice", tagFaults.cut, tagFaults.covering, tagFaults.top, tagFaults.doubled))
	summary(watch)

	-- 2. The race runs to its end: an AI racer wins it by itself -------------------------------------------
	waitFor(function()
		return core.phase ~= "Racing" or core.roundId ~= firstRound
	end, args.raceSeconds or 1500)
	local winner = core.winnerId and core.players[core.winnerId] or nil
	local wonByAi = core.phase == "Results" and core.endReason == "Won" and winner ~= nil and winner.bot == true
	do
		local took = Hooks.now() - core.raceStartedAt
		local person = core.players[player.UserId]
		info(string.format("the race lasted %d:%02d (difficulty %s); the person had finished %d level(s)", math.floor(took / 60), math.floor(took % 60), tostring(config.RIVAL_DIFFICULTY), person and person.completed or -1))
	end
	check("finish: an AI racer completes every level, Beacon's too, and wins the race - nobody helped it", wonByAi and winner.completed == levelCount and #winner.toys == levelCount, string.format("phase %s, ended by %s, winner %s", tostring(core.phase), tostring(core.endReason), tostring(winner and winner.name)))
	summary(watch)
	check("AI racers: during the race more than one of them was caught, and a reindeer had two racers to chase at once", count(watch.caught) >= 2 and watch.mostKnown >= 2, string.format("%d caught, most known %d", count(watch.caught), watch.mostKnown))
	if count(watch.frozen) == 0 then
		info("no AI racer was caught three times in this race, so none sat out a time-out here (the rule tests cover it)")
	end
	check("AI racers: they used their magic toys", rivals.counts.powers >= 1, rivals.counts.powers)
	stopPlaying(job, 30)
	if not wonByAi then
		finishUp(players, watch, health)
		return
	end
	task.wait(3.4) -- (the podium first, then the results card)
	do
		local snap = snapshot(player)
		local title = snap and tostring(snap.modalTitle) or ""
		local plain = string.gsub(winner.name, " %(AI%)", "")
		check("finish: the player's screen shows the results once, naming the AI racer as the winner", snap ~= nil and snap.notes.RaceOver == 1 and string.find(title, "wins", 1, true) ~= nil and string.find(title, plain, 1, true) ~= nil, title)
		check("finish: the winner is announced as an AI racer, not as a player", remotes:GetAttribute("WinnerId") == 0 and string.sub(remotes:GetAttribute("WinnerName") or "", -5) == " (AI)", tostring(remotes:GetAttribute("WinnerName")))
		local list = standings()
		local aiRows = 0
		for _, row in ipairs(list) do
			if row.bot then
				aiRows = aiRows + 1
			end
		end
		check("finish: the results list six racers - the AI winner first, five marked AI", #list == 6 and aiRows == 5 and list[1].bot == true, string.format("%d rows, %d AI", #list, aiRows))
		-- rc4 screen: the card itself: six rows, the player's own race, RACE AGAIN, and nothing else of ours with it
		local card = snap and snap.screen and snap.screen.results or {}
		check(string.format("finish: the results card has six rows, says an AI racer won (\"%s\"), shows the player's own race (%s reindeer, %s toys, %s hearts lost, time %s) and RACE AGAIN; the hearts and magic buttons are off the screen", tostring(card.said), tostring(card.reindeerShown), tostring(card.toysShown), tostring(card.heartsShown), tostring(card.timeShown)), card.rows == 6 and card.iWon == false and string.find(tostring(card.said), "AI racer", 1, true) ~= nil and card.reindeer ~= nil and card.reindeer >= 0 and (card.timeShown or "-") ~= "-" and card.again == true and snap.statsVisible == false and snap.screen.objectiveVisible == false, string.format("rows %s, stats %s", tostring(card.rows), tostring(snap and snap.statsVisible)))
		-- rc4 look: what the figures did on this player's screen, counted by the game's own animator
		local acts = snap and snap.rivalActs or {}
		local function frames(act)
			return tonumber(acts[act]) or 0
		end
		check("finish: after a whole race no name tag is drawn twice or cut short on the player's screen", snap ~= nil and snap.tagsDoubled == 0 and snap.tagsCut == 0, snap and string.format("%s drawn twice, %s cut, of %s on the screen", tostring(snap.tagsDoubled), tostring(snap.tagsCut), tostring(snap.tagsDrawn)))
		check("finish: on the player's screen the AI winner celebrates on the podium and the other AI racers cheer or clap", frames("win") >= 1 and frames("cheer") + frames("clap") >= 1, string.format("frames: winner %d, podium %d, clapping %d", frames("win"), frames("cheer"), frames("clap")))
		check("screen: during the race the figures were shown running, carrying a present and leaping for joy at a new toy", frames("run") >= 1 and frames("carry") >= 1 and frames("joy") >= 1, string.format("frames: run %d, walk %d, carry %d, joy %d", frames("run"), frames("walk"), frames("carry"), frames("joy")))
		info(string.format("figures on the player's screen, in frames: standing %d, walking %d, running %d, carrying %d, casting %d, joy %d, caught %d, sitting out %d", frames("idle"), frames("walk"), frames("run"), frames("carry"), frames("cast"), frames("joy"), frames("stumble"), frames("sit")))
		check("finish: the person's own record shows one more race and no win; the AI racers get no record at all", lifeStat(player, "RacesPlayed") == racesBefore + 1 and lifeStat(player, "Wins") == winsBefore and lifeStat(player, "PracticeRuns") == practiceBefore, string.format("races %d, wins %d", lifeStat(player, "RacesPlayed"), lifeStat(player, "Wins")))
	end

	-- 3. RACE AGAIN on the results card ----------------------------------------------------------------------
	local again = Driver.pressButton(player, "RaceAgain")
	waitFor(function()
		return core.phase == "Lobby" or core.phase == "Countdown" or core.roundId > firstRound
	end, config.RESULTS_SECONDS + 10)
	check("results: after the ceremony everybody is back at headquarters - the AI racers on the start line again", core.roundId == firstRound and (core.phase == "Lobby" or core.phase == "Countdown") and #bots() == 5, core.phase)
	local byItself = waitFor(function()
		return core.phase == "Racing" and core.roundId == firstRound + 1
	end, config.LOBBY_WAIT_SECONDS + 10)
	check("rematch: RACE AGAIN on the results card is all it takes - the next race counts down and starts", again.visible == true and byItself, string.format("button on screen: %s, phase %s", tostring(again.visible), core.phase))
	if check("rematch: a new race is on", byItself or waitForRace(players, firstRound + 1), core.phase) then
		settled(player)
		task.wait(1)
		checkStart(players, 5, "rematch")
		local fresh, why = worldIsFresh()
		check("rematch: shelves are empty, every present is back, every reindeer is asleep", fresh, why)
		check("rematch: the game is playable again (the person completes a level in the new race)", (playLevel(player, "green")))
	end
	finishUp(players, watch, health)
end

-- rivals3: three people, AI racers making way and filling in ------------------------------------------------

local function mixed(args, players)
	local one, two, three = players[1], players[2], players[3]
	local levelCount = #config.LEVELS
	checkLobby(players, 5, "lobby: 3 people here and nobody ready yet - 5 AI racers wait on the start line (one place is always kept for a person)")

	-- 1. One person is away when the race starts ------------------------------------------------------------
	if not check("lobby: still waiting at headquarters", core.phase == "Lobby", core.phase) then
		return
	end
	local twoReady = allReady({ two, three })
	waitFor(function()
		return #bots() == 4 and figureCount() == 4
	end, 5)
	check("lobby: two people press READY TO RACE - people come before AI racers, so two places on the line are theirs and four AI racers are left (six racers in all)", twoReady and #bots() == 4 and figureCount() == 4 and core.phase == "Countdown", string.format("%d AI, %s", #bots(), core.phase))
	pretendLeave(three)
	waitFor(function()
		return #bots() == 5 and figureCount() == 5
	end, 5)
	check("lobby: a person who was ready leaves before the race - an AI racer takes the place back at once", #bots() == 5 and figureCount() == 5 and core.players[three.UserId] == nil, #bots())
	local present = { one, two }
	local winsBefore, racesBefore = lifeStat(one, "Wins"), lifeStat(one, "RacesPlayed")
	if not check("start: the race begins", waitForRace(present), core.phase) then
		return
	end
	local health = Driver.startHealth()
	local watch = startWatch()
	local firstRound = core.roundId
	checkStart(present, 4, "start")
	check("start: two people are racing each other as well as the AI racers", core.humanContest == true)

	-- 2. A reindeer with two people to chase -------------------------------------------------------------
	forAll(present, function(player)
		return goToRegion(player)
	end, 90)
	local picks = {}
	picks[1] = pickGift(one, "green")
	picks[2] = pickGift(two, "green", picks[1])
	local got = forAll(present, function(player, i)
		return picks[i] ~= nil and fetchGift(player, picks[i])
	end, 100)
	local bothCarry = record(one).gift ~= nil and record(two).gift ~= nil
	local deer = core.deer[1]
	if bothCarry then
		check("reindeer: two people take presents in one territory - the reindeer is awake and after both of them", deer.mode ~= "sleep" and deer.known[one.UserId] == true and deer.known[two.UserId] == true, deer.mode)
	else
		info(string.format("the two people did not both get a present at the same time here (%s, %s) - an AI racer may have been quicker", tostring(got[1] and got[1][2]), tostring(got[2] and got[2][2])))
	end
	local ran = forAll(present, function(player)
		local p = record(player)
		if p.gift and not p.secured then
			return runHome(player)
		end
		return p.gift ~= nil
	end, 100)
	local fair = true
	for i, player in ipairs(present) do
		local p = record(player)
		local home = ran[i] and ran[i][1] == true
		if home then
			fair = fair and p.gift ~= nil and p.secured == true
		else
			fair = fair and p.gift == nil
		end
	end
	check("reindeer: each of the two either escaped with their present or lost it", fair)

	-- both keep playing from here
	local jobs = { [one] = startPlaying(one, "green"), [two] = startPlaying(two, "green") }

	-- 3. A person arrives in the middle of the race; the AI racer that makes way is carrying a present ------
	-- They arrive at headquarters and are not in the race until they ask to be.
	local cameIn = pretendArrive(three)
	settled(three)
	task.wait(1.5)
	do
		local p3 = record(three)
		local snap = snapshot(three) or {}
		local people, ai = racing()
		check("arrival: a person who arrives during a race stands at headquarters and is not put into it unasked; the AI racers race on", cameIn and p3 ~= nil and p3.racing == false and people == 2 and ai == 4 and core.roundId == firstRound, string.format("%d people, %d AI", people, ai))
		check("arrival: their screen offers one button: JOIN THE RACE", snap.lobbyOpen == true and type(snap.readyLabel) == "string" and string.find(snap.readyLabel, "JOIN", 1, true) ~= nil, tostring(snap.readyLabel))
	end
	-- (the press itself is made on the server here, through the handler the button's message arrives at,
	-- so that it lands in the very instant an AI racer is holding a present)
	local function joinNow()
		local ok = Driver.actions.ready(three)
		return ok == true and waitFor(function()
			local p3 = record(three)
			return p3 ~= nil and p3.racing and p3.alive and not p3.pending
		end, 10)
	end
	local pick, heldLevel, heldIndex = nil, nil, nil
	local waited = os.clock()
	local oneDone, twoDone = 0, 0
	local arrived = false
	while os.clock() - waited < (args.carrySeconds or 300) and core.phase == "Racing" do
		local candidate = core:_rivalToReplace()
		if candidate and candidate.gift then
			pick = candidate
			heldLevel, heldIndex = candidate.gift.level, candidate.gift.index
			oneDone, twoDone = record(one).completed, record(two).completed
			-- (no waiting between looking and joining: the AI racer still holds the present)
			arrived = joinNow()
			break
		end
		task.wait(0.05)
	end
	if not pick then
		check("arrival: the AI racer that must make way was carrying a present when the person arrived", false, "none was, in the time allowed")
		pick = core:_rivalToReplace()
		oneDone, twoDone = record(one).completed, record(two).completed
		arrived = joinNow()
	end
	info(string.format("(a Studio test session cannot add a client once it has started: \"%s arrives\" means the game's own join handler was called for that connected client, who had been away since before the race)", three.Name))
	local pickId, pickSlot, pickDone, pickToys = pick and pick.id, pick and pick.slot, pick and pick.completed or 0, pick and #pick.toys or 0
	local newcomer = record(three)
	task.wait(0.6)
	check("arrival: every place was taken, so the AI racer furthest behind made way for the person at once", arrived and pickId ~= nil and core.players[pickId] == nil and views[pickId] == nil and newcomer ~= nil and newcomer.racing == true and newcomer.slot == pickSlot, tostring(pickId))
	if heldLevel then
		local gift = core.gifts[heldLevel][heldIndex]
		check("arrival: that AI racer was carrying a present - it is back in its place, not lost, not handed on", gift.owner == nil and gift.out == true and partsVisible(world.regions[heldLevel].gifts[heldIndex].parts) and newcomer ~= nil and newcomer.gift == nil, string.format("present %d/%d", heldLevel, heldIndex))
	end
	if newcomer then
		check(string.format("arrival: the person starts at level one with three lives and no toys - nothing of the AI racer's (%d levels, %d toys) is passed on", pickDone, pickToys), newcomer.level == 1 and newcomer.completed == 0 and #newcomer.toys == 0 and newcomer.lives == config.LIVES and newcomer.speed == config.BASE_SPEED and next(newcomer.powers) == nil)
		local position = here(three)
		settled(three)
		position = here(three)
		check("arrival: they start from the start line, on the place that is now theirs", position ~= nil and flat(position, layout.start.pads[newcomer.slot]) < 8, position and flat(position, layout.start.pads[newcomer.slot]))
	end
	check("arrival: the race was not restarted - everybody else carried on where they were", core.phase == "Racing" and core.roundId == firstRound and record(one).completed >= oneDone and record(two).completed >= twoDone, core.phase)
	do
		local people, ai = racing()
		check("arrival: now three people and three AI racers are racing", people == 3 and ai == 3 and figureCount() == 3, string.format("%d people, %d AI", people, ai))
		local snap = snapshot(one)
		check("arrival: the others are told somebody joined, and their standings show six racers, three marked AI", snap ~= nil and (snap.notes.RacerJoined or 0) >= 1 and snap.standingsRows == 6 and snap.aiRows == 3, snap and string.format("%d rows, %d AI", snap.standingsRows, snap.aiRows))
	end
	check("arrival: the newcomer can play (completes a level)", (playLevel(three, "green")))

	-- 4. They drop out, an AI racer moves into the empty place, and they come back -------------------------------
	newcomer = record(three)
	if newcomer and newcomer.racing then
		if newcomer.gift then
			playLevel(three, "green")
		end
		local slot, level, done, toys, lives = newcomer.slot, newcomer.level, newcomer.completed, #newcomer.toys, newcomer.lives
		local refill = config.RIVAL_REFILL_SECONDS
		pretendLeave(three)
		check("drop: the person who dropped out is out of the race", core.players[three.UserId] == nil)
		local leftAt = os.clock()
		local moved = waitFor(function()
			for _, p in ipairs(bots()) do
				if p.racing and p.slot == slot then
					return p
				end
			end
			return nil
		end, refill + 8)
		local after = os.clock() - leftAt
		check(string.format("drop: the place stays free for a moment, then an AI racer joins the race there at level one (after %d s in this test)", refill), moved ~= nil and moved.level == 1 and moved.completed == 0 and after >= refill - 1.5 and core.roundId == firstRound, string.format("%.0fs", after))
		local back = pretendArrive(three)
		local p = record(three)
		task.wait(0.6)
		check("return: they come back to the same race at once (no button to press) and get their own place back - the AI racer that moved in makes way", back and p ~= nil and p.racing == true and p.slot == slot and (moved == nil or core.players[moved.id] == nil), p and p.slot)
		check("return: with the level, toys and lives they had", p ~= nil and p.level == level and p.completed == done and #p.toys == toys and p.lives == lives, p and string.format("level %d, %d toys, %d lives", p.level, #p.toys, p.lives))
		local people, ai = racing()
		check("return: three people and three AI racers again", people == 3 and ai == 3 and figureCount() == 3, string.format("%d people, %d AI", people, ai))
	else
		check("drop: the newcomer was in the race", false)
	end
	jobs[three] = startPlaying(three, "green")

	-- 5. A person wins ---------------------------------------------------------------------------------------
	stopPlaying(jobs[one], 160)
	local p1 = record(one)
	if p1.gift then
		playLevel(one, "green")
	end
	settled(one)
	local won = false
	if core.phase == "Racing" and core.roundId == firstRound and not p1.gift then
		info(string.format("to save time the test now moves %s from level %d to the last level, with every level before it marked as done; the last level is then played for real, against the last reindeer and the AI racers", one.Name, p1.level))
		p1.level, p1.completed = levelCount, levelCount - 1
		for _ = 1, 3 do
			if core.phase ~= "Racing" or p1.completed >= levelCount then
				break
			end
			playLevel(one, "green")
		end
		waitFor(function()
			return core.phase == "Results"
		end, 5)
		won = core.phase == "Results" and core.winnerId == one.UserId and core.endReason == "Won"
	end
	check("finish: a person opens their last present and wins the race against the AI racers", won, string.format("phase %s, ended by %s", tostring(core.phase), tostring(core.endReason)))
	stopPlaying(jobs[two], 30)
	stopPlaying(jobs[three], 30)
	if not won then
		finishUp(players, watch, health)
		return
	end
	task.wait(3.4) -- (the podium first, then the results card)
	for _, player in ipairs(players) do
		local snap = snapshot(player)
		check("finish: " .. player.Name .. "'s screen shows the results exactly once, with the person as the winner", snap ~= nil and snap.notes.RaceOver == 1 and snap.modalTitle ~= nil and string.find(snap.modalTitle, "wins", 1, true) ~= nil and snap.winnerId == one.UserId, snap and tostring(snap.modalTitle))
	end
	do
		local list = standings()
		local aiRows = 0
		for _, row in ipairs(list) do
			if row.bot then
				aiRows = aiRows + 1
			end
		end
		check("finish: the results list three people and three AI racers, the winner first", #list == 6 and aiRows == 3 and list[1].name == one.DisplayName and not list[1].bot, string.format("%d rows, %d AI", #list, aiRows))
		check("finish: the winner's own record shows one more race and one more win", lifeStat(one, "Wins") == winsBefore + 1 and lifeStat(one, "RacesPlayed") == racesBefore + 1, string.format("wins %d, races %d", lifeStat(one, "Wins"), lifeStat(one, "RacesPlayed")))
	end

	-- 6. The rematch: three people and three AI racers from the start --------------------------------------------
	waitFor(function()
		return core.phase == "Lobby"
	end, config.RESULTS_SECONDS + 10)
	task.wait(3)
	check("results: afterwards everybody is back at headquarters, and no race starts until somebody presses READY TO RACE (five AI racers wait on the line meanwhile)", core.phase == "Lobby" and core.roundId == firstRound and #bots() == 5, string.format("%s, %d AI", core.phase, #bots()))
	if not check("rematch: all three press READY TO RACE and a new race starts", waitForRace(players, firstRound + 1), core.phase) then
		finishUp(players, watch, health)
		return
	end
	checkStart(players, 3, "rematch")
	local fresh, why = worldIsFresh()
	check("rematch: shelves are empty, every present is back, every reindeer is asleep", fresh, why)

	-- 7. Somebody really leaves; an AI racer takes the free place ---------------------------------------------------
	local leaverSlot = record(two).slot
	local refill = config.RIVAL_REFILL_SECONDS
	two:Kick("automated test: a player leaves in the middle of the race")
	waitFor(function()
		return core.players[two.UserId] == nil
	end, 15)
	local leftAt = os.clock()
	check("leave: a person really leaves the server - they are out of the race, and it carries on", core.players[two.UserId] == nil and core.phase == "Racing" and core.roundId == firstRound + 1, core.phase)
	local filler = waitFor(function()
		for _, p in ipairs(bots()) do
			if p.racing and p.slot == leaverSlot then
				return p
			end
		end
		return nil
	end, refill + 8)
	check("leave: an AI racer joins the race in the free place, at level one - two people and four AI racers", filler ~= nil and filler.level == 1 and core.roundId == firstRound + 1 and #bots() == 4 and figureCount() == 4, string.format("%.0fs, %d AI", os.clock() - leftAt, #bots()))
	local stayers = { one, three }
	do
		task.wait(1)
		local snap = snapshot(one)
		check("leave: the standings on screen list six racers again, four marked AI", snap ~= nil and snap.standingsRows == 6 and snap.aiRows == 4, snap and string.format("%d rows, %d AI", snap.standingsRows, snap.aiRows))
	end
	check("leave: the game goes on (a person completes a level)", (playLevel(one, "green")))
	finishUp(stayers, watch, health)
end

-- rivals6: six people, no AI racers ---------------------------------------------------------------------------

local function full(args, players)
	checkLobby(players, 5, "lobby: 6 people here and nobody ready yet - 5 AI racers wait on the start line (one place is always kept for a person)")
	local firstFive = { players[1], players[2], players[3], players[4], players[5] }
	local fiveReady = allReady(firstFive)
	waitFor(function()
		return #bots() == 1 and figureCount() == 1
	end, 5)
	check("lobby: five people press READY TO RACE - each takes a place from an AI racer, and one AI racer is left", fiveReady and #bots() == 1 and figureCount() == 1, #bots())
	if not check("start: the sixth person presses READY TO RACE and the race begins", waitForRace(players), core.phase) then
		return
	end
	local health = Driver.startHealth()
	local watch = startWatch()
	local firstRound = core.roundId
	local people, ai = racing()
	check("start: six people race and there is no AI racer anywhere", people == 6 and ai == 0 and #bots() == 0 and figureCount() == 0 and core.practice == false and core.humanContest == true, string.format("%d people, %d AI", people, ai))
	do
		local snap = snapshot(players[1])
		check("start: the standings on screen list six racers, none marked AI", snap ~= nil and snap.standingsRows == 6 and snap.aiRows == 0 and snap.rivalsSeen == 0, snap and snap.standingsRows)
	end
	-- everybody walks out; two of them play a level
	local entered = forAll(players, function(player)
		return goToRegion(player)
	end, 90)
	local inside = 0
	for i in ipairs(players) do
		if entered[i] and entered[i][1] == true then
			inside = inside + 1
		end
	end
	check("race: all six people walk out to the first territory together", inside == 6, inside)
	local jobs = { startPlaying(players[1], "green"), startPlaying(players[2], "green") }

	-- one leaves: only now does an AI racer appear
	local leaver = players[6]
	local slot = record(leaver).slot
	local refill = config.RIVAL_REFILL_SECONDS
	leaver:Kick("automated test: a player leaves in the middle of the race")
	waitFor(function()
		return core.players[leaver.UserId] == nil
	end, 15)
	check("leave: one person leaves - five race on and their place is free", core.players[leaver.UserId] == nil and core.phase == "Racing" and core.roundId == firstRound, core.phase)
	local filler = waitFor(function()
		for _, p in ipairs(bots()) do
			if p.racing and p.slot == slot then
				return p
			end
		end
		return nil
	end, refill + 8)
	check("leave: an AI racer joins in the free place at level one, without restarting the race - five people and one AI racer", filler ~= nil and filler.level == 1 and #bots() == 1 and figureCount() == 1 and core.roundId == firstRound, #bots())
	task.wait(1.5)
	do
		local snap = snapshot(players[1])
		check("leave: the players are told, and the standings show six racers with one marked AI", snap ~= nil and (snap.notes.RacerJoined or 0) >= 1 and snap.standingsRows == 6 and snap.aiRows == 1, snap and string.format("%d rows, %d AI", snap.standingsRows, snap.aiRows))
	end
	waitFor(function()
		return jobs[1].levels + jobs[2].levels >= 2 or core.phase ~= "Racing"
	end, 200)
	check("race: people complete levels with the AI racer in the race", jobs[1].levels + jobs[2].levels >= 2, jobs[1].levels + jobs[2].levels)
	if filler then
		waitFor(function()
			return watch.carried[filler.id] == true or filler.completed >= 1 or core.phase ~= "Racing"
		end, 150)
		check("race: the AI racer that joined went out for presents of its own", watch.carried[filler.id] == true or filler.completed >= 1)
	end
	stopPlaying(jobs[1], 120)
	stopPlaying(jobs[2], 120)
	local stayers = {}
	for i = 1, 5 do
		stayers[i] = players[i]
	end
	finishUp(stayers, watch, health)
end

function RivalSession.rivals(args)
	local players = gather(args)
	if not players then
		return
	end
	if #players == 1 then
		solo(args, players)
	elseif #players == 3 then
		mixed(args, players)
	else
		full(args, players)
	end
end

return RivalSession
