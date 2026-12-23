--[[
	Reindeer Run - automated play-session test (real Roblox runtime).

	Started by tools/studio_test.py through StudioTestService in a real test
	session: one server plus two clients with real characters, real physics,
	real replication, the real HUD and real ProximityPrompts. This script runs
	on the server and plays both players like puppets (see Tests/Driver).

	It walks through the acceptance checklist in CLAUDE.md and the v0.6 brief
	(one shared world, no gates, plenty of presents, toy powers) and reports
	every check through StudioTestService:EndTest. It never runs in normal play.

	What it cannot cover: how the game looks and feels, touch input on a real
	phone, real network lag, and Roblox's own servers. Those need people.
]]

local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")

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
local walkTo = Driver.walkTo
local press = Driver.press
local pressPower = Driver.pressPower
local pressTogether = Driver.pressTogether
local settled = Driver.settled
local goToRegion = Driver.goToRegion
local pickGift = Driver.pickGift
local giftSpot = Driver.giftSpot
local fetchGift = Driver.fetchGift
local runHome = Driver.runHome
local openPresent = Driver.openPresent
local playLevel = Driver.playLevel
local partsVisible = Driver.partsVisible
local lines, ready = Driver.lines, Driver.ready

local PlaySession = {}

local core, world, layout, config, actions
local remotes

local function hypot(x, z)
	return math.sqrt(x * x + z * z)
end

local function has(text, piece)
	return type(text) == "string" and string.find(text, piece, 1, true) ~= nil
end

-- Which presents are out in every region, as one piece of text.
local function presentsOut()
	local parts = {}
	for level, gifts in ipairs(core.gifts) do
		for index, gift in ipairs(gifts) do
			if gift.out then
				table.insert(parts, level .. "." .. index)
			end
		end
	end
	return table.concat(parts, " ")
end

local function outCount(level)
	local n = 0
	for _, gift in ipairs(core.gifts[level]) do
		if gift.out then
			n = n + 1
		end
	end
	return n
end

-- Per region: how many presents are out, how many of them the world shows, and
-- whether any is in somebody's hands.
local function presentCounts()
	local worst = { out = math.huge, shown = math.huge, owned = 0, mismatch = 0 }
	for level, view in ipairs(world.regions) do
		local out, shown = 0, 0
		for index, giftView in ipairs(view.gifts) do
			local gift = core.gifts[level][index]
			if gift.out then
				out = out + 1
			end
			if gift.owner ~= nil then
				worst.owned = worst.owned + 1
			end
			local visible = partsVisible(giftView.parts)
			if visible then
				shown = shown + 1
			end
			if visible ~= (gift.out and gift.owner == nil) then
				worst.mismatch = worst.mismatch + 1
			end
		end
		worst.out = math.min(worst.out, out)
		worst.shown = math.min(worst.shown, shown)
	end
	return worst
end

-- Solo probe: one real character plays every level against the real reindeer.
-- Reports how many tries each level took (used for balance tuning).
local function levelsProbe(args, ready)
	waitFor(function()
		return #Players:GetPlayers() >= 1
	end, 90)
	local player = Players:GetPlayers()[1]
	waitFor(function()
		return ready[player]
	end, 30)
	Driver.startRace({ player }, 40)
	settled(player)
	local p = record(player)
	check("probe: solo practice race started", core.phase == "Racing" and p.racing and core.practice)
	local started = os.clock()
	for _ = 1, #config.LEVELS do
		local level = p.level
		local caughtBefore = p.catches
		local levelStart = os.clock()
		local ok, detail = playLevel(player, args.tier or "green")
		check(string.format("probe: level %d (%s) completed", level, config.LEVELS[level].name), ok, detail)
		info(string.format("level %d %s: %s, caught %d times, %.0fs, powers now '%s'", level, config.LEVELS[level].name, ok and "done" or "FAILED", p.catches - caughtBefore, os.clock() - levelStart, tostring(player:GetAttribute("RRPowers"))))
		if not ok or core.phase ~= "Racing" then
			break
		end
	end
	check("probe: the whole practice run finished", core.phase == "Results", core.phase)
	info(string.format("whole run: %.0f seconds, caught %d times in total", os.clock() - started, p.catches))
end

local function main(args)
	core, world, layout, config, actions = Driver.init()
	remotes = Driver.remotes
	if args.scenario == "levels" then
		levelsProbe(args, ready)
		return
	end

	local health = Driver.startHealth()

	local levelCount = #config.LEVELS
	local R = config.VILLAGE_RADIUS

	-- 1. World ----------------------------------------------------------------
	check("world: one region per reindeer, and one trophy room and one place on the start line per racer", #world.regions == levelCount and #world.bases == config.MAX_RACERS and #layout.start.pads == config.MAX_RACERS and world.hq ~= nil)
	local partCount, motorCount, gates, chests = 0, 0, 0, 0
	local shadows, loose, lights, emitters, emitting, signs = 0, 0, 0, 0, 0, 0
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("BasePart") then
			partCount = partCount + 1
			if d.CastShadow and d.Transparency < 1 then
				shadows = shadows + 1
			end
			if not d.Anchored then
				loose = loose + 1
			end
		elseif d:IsA("Light") then
			lights = lights + 1
		elseif d:IsA("ParticleEmitter") then
			emitters = emitters + 1
			if d.Enabled and d.Rate > 0 then
				emitting = emitting + 1
			end
		elseif d:IsA("BillboardGui") or d:IsA("SurfaceGui") then
			signs = signs + 1
		elseif d:IsA("Motor6D") and d:IsDescendantOf(world.folder) then
			motorCount = motorCount + 1
		elseif d:IsA("ProximityPrompt") and d:GetAttribute("Kind") == "Gate" then
			gates = gates + 1
		elseif d:IsA("ProximityPrompt") and d:GetAttribute("Kind") == "Chest" then
			chests = chests + 1
		end
	end
	info(string.format("world has %d parts; %d reindeer joints", partCount, motorCount))
	info(string.format("of those parts %d cast a shadow and %d are not anchored (reindeer and characters); %d lights; %d particle emitters, %d of them always on; %d signs", shadows, loose, lights, emitters, emitting, signs))
	check("world: every reindeer (race + village) is rigged with 6 joints", motorCount == (levelCount + #world.friends) * 6, motorCount)
	check("world: there are no Travel Gates any more: every region is walked to", gates == 0, gates)
	check("world: no toy chest has a button any more: presents are opened where their owner stands", chests == 0, chests)
	local spots, fewest, furthest = 0, math.huge, 0
	for _, region in ipairs(layout.regions) do
		spots = spots + #region.gifts
		fewest = math.min(fewest, #region.gifts)
		furthest = math.max(furthest, R + region.depth)
	end
	check("world: at least 12 places for presents in every region", fewest >= 12, fewest)
	local counts = presentCounts()
	info(string.format("the world reaches %d studs from the tree; %d places for presents, at least %d out per region", furthest, spots, counts.out))
	-- (how streaming is set up - radius, pausing - can only be read from outside a running game: the `release` suite checks it in the built file)
	check("world: instance streaming is on", workspace.StreamingEnabled == true)

	-- 2. Players ---------------------------------------------------------------
	local wanted = args.players or 2
	waitFor(function()
		return #Players:GetPlayers() >= wanted
	end, 90)
	local players = Players:GetPlayers()
	if not check("session: two real clients joined", #players >= 2, #players) then
		return
	end
	table.sort(players, function(a, b)
		return a.UserId > b.UserId
	end)
	local P1, P2 = players[1], players[2]
	waitFor(function()
		return ready[P1] and ready[P2]
	end, 30)
	check("session: both client test agents are connected", ready[P1] and ready[P2])

	-- 3. Santa's Race Headquarters -------------------------------------------------
	waitFor(function()
		return record(P1) ~= nil and record(P2) ~= nil and rootOf(P1) ~= nil and rootOf(P2) ~= nil
	end, 20)
	settled(P1)
	settled(P2)
	local a, b = record(P1), record(P2)
	check("headquarters: with nobody ready there is no race and no countdown", core.phase == "Lobby" and core.roundId == 0 and remotes:GetAttribute("Lobby") == true, core.phase)
	do
		local snap = nil
		for _ = 1, 8 do
			snap = snapshot(P1)
			if snap and snap.hudReady and snap.lobbyOpen and has(snap.banner, "Headquarters") then
				break
			end
			task.wait(0.5)
		end
		check("headquarters: the screen is up and says where the player is", snap ~= nil and snap.hudReady and has(snap.banner, "Headquarters"), snap and snap.banner)
		check("headquarters: a new arrival sees one big READY TO RACE button with Play with friends, Controls and Settings beside it, and nothing over the view", snap ~= nil and snap.lobbyOpen == true and snap.readyLabel == "READY TO RACE" and snap.dockButtons == "Controls,PlayWithFriends,ReadyButton,Settings" and snap.modalTitle == nil, snap and (tostring(snap.lobbyOpen) .. " " .. tostring(snap.readyLabel) .. " " .. tostring(snap.dockButtons) .. " " .. tostring(snap.modalTitle)))
		local other = snapshot(P2)
		-- (the count on a screen follows the server's a moment later: look until both have it)
		waitFor(function()
			snap = snapshot(P1) or snap
			other = snapshot(P2) or other
			return snap ~= nil and other ~= nil and snap.session ~= nil and string.find(snap.session, "2 here", 1, true) ~= nil and snap.session == other.session
		end, 10)
		check("headquarters: both screens show the same sleigh name and that two players are here", snap ~= nil and other ~= nil and snap.session ~= nil and snap.session == other.session and string.find(snap.session, tostring(snap.serverName), 1, true) ~= nil and string.find(snap.session, "2 here", 1, true) ~= nil, snap and snap.session)
		local function seesOther(s)
			return s ~= nil and s.othersSeen == 1 and s.othersTagged == 1
		end
		for _ = 1, 4 do
			if seesOther(snap) and seesOther(other) then
				break
			end
			task.wait(1)
			snap, other = snapshot(P1), snapshot(P2)
		end
		check("headquarters: each player can see the other one, with a name over their head", seesOther(snap) and seesOther(other), string.format("%s/%s %s/%s", tostring(snap and snap.othersSeen), tostring(snap and snap.othersTagged), tostring(other and other.othersSeen), tostring(other and other.othersTagged)))
		local at1, at2 = here(P1), here(P2)
		local function onAvenue(at)
			return at ~= nil and math.abs(at.x) < 30 and at.z > 36 and at.z < layout.start.z
		end
		check("headquarters: the players wait together on the avenue behind the start line, not at a workshop", onAvenue(at1) and onAvenue(at2) and flat(at1, at2) < 45, at1 and at2 and string.format("%.0f,%.0f and %.0f,%.0f", at1.x, at1.z, at2.x, at2.z))
		-- a player who is still looking around is left alone
		task.wait(3)
		check("headquarters: nobody is put into a race they did not ask for", core.phase == "Lobby" and not a.racing and not b.racing and core.roundId == 0, core.phase)

		-- one of the two says "ready"
		local reply = Driver.pressButton(P1, "Ready")
		waitFor(function()
			return core.phase == "Countdown"
		end, 3)
		check("ready: one player pressing READY TO RACE starts the countdown", reply.visible == true and core.phase == "Countdown" and core:_wants(a) and not core:_wants(b), core.phase)
		settled(P1)
		task.wait(0.8)
		local wait = core.deadline - Hooks.now()
		check(string.format("ready: the others get time to press it too (%.0f seconds left)", wait), wait > config.READY_COUNTDOWN_SECONDS + 3 and wait <= config.LOBBY_WAIT_SECONDS, wait)
		at1 = here(P1)
		local pad = a.pad and layout.start.pads[a.pad]
		check("ready: whoever is ready is put on the start line; whoever is not stays where they are", pad ~= nil and at1 ~= nil and flat(at1, pad) < 3 and b.pad == nil and onAvenue(here(P2)), at1 and pad and flat(at1, pad))
		snap, other = snapshot(P1) or {}, snapshot(P2) or {}
		check("ready: both screens count down to the same moment", snap.deadline ~= nil and snap.deadline == other.deadline and has(snap.banner, "Race starts") and has(other.banner, "Race starts"), tostring(snap.banner) .. " / " .. tostring(other.banner))
		check("ready: the one who is ready sees a tick; the other is invited to press, and told how long is left; 1 of 2 is ready", has(snap.readyLabel, "READY!") and other.readyLabel == "READY TO RACE" and has(other.readyNote, "starts in") and snap.peopleHere == 2 and snap.peopleReady == 1, tostring(snap.readyLabel) .. " / " .. tostring(other.readyLabel) .. " / " .. tostring(other.readyNote) .. " / " .. tostring(snap.peopleReady) .. " of " .. tostring(snap.peopleHere))
		Driver.pressButton(P1, "Ready", true)
		task.wait(0.3)
		local denied = Hooks.lastDenied[P1]
		check("abuse: READY sent to the server again changes nothing", denied ~= nil and denied.action == "Ready" and denied.reason == "AlreadyReady" and core.phase == "Countdown" and core.deadline - Hooks.now() > config.READY_COUNTDOWN_SECONDS + 1, denied and denied.reason)

		-- the other one too: no reason to wait any longer
		Driver.pressButton(P2, "Ready")
		waitFor(function()
			return core:_wants(b)
		end, 3)
		local left = core.deadline - Hooks.now()
		check(string.format("ready: once everybody here is ready the wait is cut short (%.1f seconds left)", left), core:_wants(b) and left <= config.READY_COUNTDOWN_SECONDS + 0.5, left)
	end

	-- 4. Race start ----------------------------------------------------------------
	waitFor(function()
		return core.phase == "Racing"
	end, config.READY_COUNTDOWN_SECONDS + 10)
	check("start: the race begins when the countdown ends", core.phase == "Racing" and core.roundId == 1, core.phase)
	settled(P1)
	settled(P2)
	task.wait(1)
	local outAtStart = presentsOut()
	check("start: both players are racers in a real race (not practice)", a.racing and b.racing and core.practice == false)
	do
		local guided = snapshot(P1)
		check("start: the READY button has gone, and a first-time player is guided step by step (1/5 on the way to the first reindeer)", guided ~= nil and guided.step == "1/5" and guided.lobbyOpen == false, guided and (tostring(guided.step) .. " / " .. tostring(guided.lobbyOpen)))
		check("start: the world is sent to each device bit by bit (instance streaming is on)", guided ~= nil and guided.streaming == true and workspace.StreamingEnabled == true, guided and tostring(guided.streaming))
	end
	check("start: separate places on the start line", a.slot ~= b.slot and a.slot ~= nil and b.slot ~= nil)
	check("start: equal stats and no powers", a.level == 1 and b.level == 1 and a.lives == 3 and b.lives == 3 and a.speed == b.speed and a.grace == b.grace and next(a.powers) == nil and next(b.powers) == nil)
	for _, player in ipairs({ P1, P2 }) do
		local p = record(player)
		local position = here(player)
		local pad = layout.start.pads[p.slot]
		check("start: " .. player.Name .. " starts from their own place on the start line (nobody is sent to a workshop)", position ~= nil and flat(position, pad) < 6, position and flat(position, pad))
		local _, humanoid = rootOf(player)
		check("start: " .. player.Name .. " walks at the travelling speed on the server", humanoid ~= nil and math.abs(humanoid.WalkSpeed - config.TRAVEL_SPEED) < 0.01, humanoid and humanoid.WalkSpeed)
	end
	do
		local snap = snapshot(P1)
		check("start: client sees the speed, lives and what to do", snap ~= nil and snap.walkSpeed == config.TRAVEL_SPEED and snap.livesAttr == 3 and snap.objectiveAttr == "GoToRegion", snap and (tostring(snap.walkSpeed) .. "/" .. tostring(snap.objectiveAttr)))
		check("start: HUD shows level 1, and an arrow and a trail lead to the first reindeer", snap ~= nil and snap.banner ~= nil and string.find(snap.banner, "Level 1") ~= nil and snap.marker == true and snap.hasTarget == true and snap.trail == true and snap.objective ~= nil and string.find(snap.objective, "COMET") ~= nil, snap and (tostring(snap.banner) .. " / " .. tostring(snap.objective)))
		if args.tightStreaming then
			-- with little of the world loaded only the reindeer near the player exist on the
			-- device, and those have only just arrived: give them a moment to lie down
			local function fine(s)
				-- (the two friendly village reindeer are counted among the animated ones; they are awake)
				-- (in the bigger regions of 1.0-rc2 no sleeping reindeer is near enough to a workshop to be on
				-- the device there: that is looked at again once the player has walked into the first region)
				return s ~= nil and s.deerAnimated == s.deer and s.deerSleepingLow == s.deerAsleep
			end
			local deerSnap = snap
			local deadline = os.clock() + 4
			while not fine(deerSnap) and os.clock() < deadline do
				task.wait(0.5)
				deerSnap = snapshot(P1)
			end
			check("start: every reindeer loaded on the client is animated and asleep ones lie down (little of the world is loaded)", fine(deerSnap), deerSnap and (deerSnap.deerAnimated .. "/" .. deerSnap.deer .. " low " .. deerSnap.deerSleepingLow .. " of " .. tostring(deerSnap.deerAsleep)))
			info(string.format("with little of the world loaded, %d of the %d sleeping reindeer are on the client at the workshop", deerSnap and deerSnap.deerAsleep or -1, levelCount))
		else
			-- (the territories are too big now for every sleeping reindeer to be on a device at the start line)
			check("start: every reindeer on the client is animated and the sleeping ones lie down (Comet's among them)", snap ~= nil and snap.deerAnimated == snap.deer and snap.deerSleepingLow == snap.deerAsleep and snap.deerAsleep >= 1, snap and (snap.deerAnimated .. "/" .. snap.deer .. " low " .. snap.deerSleepingLow .. " of " .. tostring(snap.deerAsleep)))
			info(string.format("at the start line %d of the %d sleeping reindeer are on the device", snap and snap.deerAsleep or -1, levelCount))
		end
		check("start: HUD standings list both racers", snap ~= nil and snap.standingsRows == 2, snap and snap.standingsRows)
		check("start: no power buttons yet (nobody has a toy)", snap ~= nil and snap.powerButtons == "" and (snap.powersAttr or "") == "", snap and snap.powerButtons)
		info("client viewport " .. tostring(snap and snap.viewport) .. ", HUD scale " .. tostring(snap and snap.scale))
	end
	counts = presentCounts()
	local perRegion = 0
	for _, n in pairs(config.GIFTS_OUT) do
		perRegion = perRegion + n
	end
	check(string.format("presents: %d are out in every region, and the world shows exactly those", perRegion), counts.out == perRegion and counts.shown == perRegion and counts.mismatch == 0, string.format("out %d shown %d mismatch %d", counts.out, counts.shown, counts.mismatch))

	-- 5. Into the first region (no gates: just walk) -----------------------------------
	local deer1 = core.deer[1]
	local region1 = layout.regions[1]
	local threadDone = false
	local walkStarted = os.clock()
	task.spawn(function()
		goToRegion(P2)
		threadDone = true
	end)
	check("travel: walking out of the village takes you into the first region (no gate, no teleport)", goToRegion(P1))
	info(string.format("walking from the start line into the first region took %.0f seconds", os.clock() - walkStarted))
	waitFor(function()
		return threadDone
	end, 60)
	check("travel: both players are in the same region and can see each other there", a.inArena and b.inArena and flat(here(P1), here(P2)) < 90, a.inArena and b.inArena)
	check("travel: reindeer is asleep until a present is taken", deer1.mode == "sleep", deer1.mode)
	if args.tightStreaming then
		-- the first reindeer arrives on the device as the player comes near: animated, and lying down asleep
		local seen = nil
		local deadline = os.clock() + 6
		repeat
			local s = snapshot(P1)
			if s and s.deerAsleep >= 1 then
				seen = s
			else
				task.wait(0.5)
			end
		until seen or os.clock() > deadline
		if seen then
			check("travel: a sleeping reindeer that has just arrived on the device is animated and lying down (little of the world is loaded)", seen.deerAnimated == seen.deer and seen.deerSleepingLow == seen.deerAsleep, seen.deerAnimated .. "/" .. seen.deer .. " low " .. seen.deerSleepingLow .. " of " .. seen.deerAsleep)
		else
			info("from where the player came into the first region its reindeer is still too far away to be on the device")
		end
	end
	do
		local snap = snapshot(P1)
		check("travel: the hint changes to 'grab a present' and the arrow points at one", snap ~= nil and snap.objectiveAttr == "GrabPresent" and snap.hasTarget == true and (snap.presentsShown == perRegion or (args.tightStreaming == true and snap.presentsShown >= 1 and snap.presentsShown <= perRegion)), snap and (tostring(snap.objectiveAttr) .. " / " .. tostring(snap.presentsShown)))
	end

	-- 6. Competing for one present ---------------------------------------------------------
	local wanted1 = pickGift(P1, "green")
	local far1, farDistance = nil, 0
	for index, gift in ipairs(core.gifts[1]) do
		if gift.out and index ~= wanted1 then
			local d = flat(gift, core.gifts[1][wanted1])
			if d > farDistance then
				far1, farDistance = index, d
			end
		end
	end
	threadDone = false
	task.spawn(function()
		local spot = giftSpot(1, wanted1)
		walkTo(P2, { x = spot.x + 2, z = spot.z + 1 }, { level = 1, radius = 2.5, timeout = 60 })
		threadDone = true
	end)
	walkTo(P1, giftSpot(1, wanted1), { level = 1, radius = 2.5, timeout = 60 })
	waitFor(function()
		return threadDone
	end, 60)
	-- an out-of-range grab first: a present on the other side of the region
	press(P2, { kind = "Gift", level = 1, index = far1 })
	task.wait(0.6)
	check(string.format("abuse: a prompt pressed from %d studs away is rejected", farDistance), b.gift == nil and core.gifts[1][far1].owner == nil and farDistance > config.INTERACT_RANGE)
	-- now both press the same present at the same moment
	pressTogether({ P1, P2 }, { kind = "Gift", level = 1, index = wanted1 })
	waitFor(function()
		return core.gifts[1][wanted1].owner ~= nil
	end, 5)
	task.wait(0.7)
	local holders = (a.gift and 1 or 0) + (b.gift and 1 or 0)
	check("presents: two simultaneous grabs give the present to exactly one player", holders == 1 and core.gifts[1][wanted1].owner ~= nil, holders)
	local W, L = P1, P2
	if b.gift then
		W, L = P2, P1
	end
	local w, l = record(W), record(L)
	info(W.Name .. " won the present; " .. L.Name .. " did not")
	check("presents: the taken present disappears from the region for everyone", not partsVisible(world.regions[1].gifts[wanted1].parts) and world.regions[1].gifts[wanted1].prompt.Enabled == false)
	check("presents: the carrier visibly holds a present", W.Character ~= nil and W.Character:FindFirstChild("CarriedPresent") ~= nil)
	local _, wHumanoid = rootOf(W)
	check("presents: carrying slows you to the running speed", wHumanoid ~= nil and math.abs(wHumanoid.WalkSpeed - w.speed) < 0.01 and w.speed < config.TRAVEL_SPEED, wHumanoid and wHumanoid.WalkSpeed)
	Driver.pressButton(W, "Open", true)
	task.wait(0.3)
	check("abuse: OPEN sent to the server while the present is still out in the territory is refused", Hooks.lastDenied[W] ~= nil and Hooks.lastDenied[W].reason == "NotSafeYet" and #w.toys == 0 and w.level == 1, Hooks.lastDenied[W] and Hooks.lastDenied[W].reason)
	waitFor(function()
		return deer1.mode ~= "sleep"
	end, 3)
	check("reindeer: taking a present wakes the reindeer", deer1.mode ~= "sleep", deer1.mode)

	-- 7. Escape -------------------------------------------------------------------------------
	local modesSeen = {}
	local watching = true
	local homeSpot = region1.deerHome
	local movedFromHome = 0
	local nearestTree = math.huge
	task.spawn(function()
		while watching do
			modesSeen[deer1.mode] = true
			movedFromHome = math.max(movedFromHome, flat({ x = deer1.x, z = deer1.z }, homeSpot))
			local at = region1.toWorld(deer1.x, 0, deer1.z)
			nearestTree = math.min(nearestTree, hypot(at.x, at.z))
			task.wait(0.05)
		end
	end)
	local escaped = runHome(W)
	check("escape: reaching the village secures the present", escaped, w.lives)
	local wPos = here(W)
	check("escape: the player is in the village, where they crossed (nobody is teleported)", wPos ~= nil and hypot(wPos.x, wPos.z) < R + 1 and hypot(wPos.x, wPos.z) > R - 25, wPos and hypot(wPos.x, wPos.z))
	check("reindeer: it chased the carrier (left its bed)", modesSeen.chase == true and movedFromHome > 3, movedFromHome)
	task.wait(0.8)
	check("escape: the present stays in the player's hands - there is no chest to carry it to", W.Character ~= nil and W.Character:FindFirstChild("CarriedPresent") ~= nil and w.gift ~= nil and w.secured == true)
	do
		local snap = snapshot(W)
		check("escape: a big OPEN PRESENT button is on the screen and the hint says to press it", snap ~= nil and snap.objectiveAttr == "OpenPresent" and snap.openVisible == true and has(snap.openLabel, "OPEN PRESENT") and snap.safeAttr == true, snap and (tostring(snap.objectiveAttr) .. " / " .. tostring(snap.openLabel)))
	end
	local livesBefore = w.lives
	task.wait(1.5)
	check("escape: no catch is possible in the village", w.lives == livesBefore and w.gift ~= nil)

	-- 8. Opening rules -----------------------------------------------------------------------------
	-- somebody else asks: through the game's own remote first, as a cheating
	-- client would, then the same request straight at the server handler
	Driver.pressButton(L, "Open", true)
	task.wait(0.3)
	local forgedOk, forgedWhy = actions.open(L)
	check("abuse: nobody can open somebody else's present: OPEN from a player with empty hands is refused", forgedOk == false and forgedWhy == "NoPresent" and Hooks.lastDenied[L] ~= nil and Hooks.lastDenied[L].action == "Open" and w.gift ~= nil and w.secured and w.level == 1 and l.level == 1 and #l.toys == 0 and #w.toys == 0, forgedWhy)
	local lPos = here(L)
	local farIndex, farFromL = nil, 0
	for index, gift in ipairs(core.gifts[1]) do
		if gift.out and gift.owner == nil and lPos and flat(gift, lPos) > farFromL then
			farIndex, farFromL = index, flat(gift, lPos)
		end
	end
	forgedOk, forgedWhy = actions.grab(L, 1, farIndex)
	check(string.format("abuse: a forged grab for a present %d studs away is refused", farFromL), forgedOk == false and forgedWhy == "TooFar" and l.gift == nil, forgedWhy)
	local other3 = nil
	for index, gift in ipairs(core.gifts[3]) do
		if gift.out then
			other3 = index
			break
		end
	end
	forgedOk, forgedWhy = actions.grab(L, 3, other3)
	check("abuse: a forged grab for a later level's present is refused", forgedOk == false and l.gift == nil and core.gifts[3][other3].owner == nil, forgedWhy)
	local hiddenIndex = nil
	for index, gift in ipairs(core.gifts[1]) do
		if not gift.out then
			hiddenIndex = index
			break
		end
	end
	forgedOk, forgedWhy = actions.grab(L, 1, hiddenIndex)
	check("abuse: a forged grab for a present that is not out is refused", forgedOk == false and l.gift == nil, forgedWhy)
	check("open: pressing OPEN PRESENT opens it, right where the player stands in the safe zone", (openPresent(W)))
	check("open: exactly one level unlocked and one toy awarded", w.level == 2 and w.completed == 1 and #w.toys == 1, w.level)
	task.wait(0.5)
	check("open: the toy is displayed on the workshop shelf", #world.bases[w.slot].toys:GetChildren() == 1, #world.bases[w.slot].toys:GetChildren())
	do
		local snap = snapshot(W)
		check("open: the client shows the toy reveal card and got one toy message", snap ~= nil and snap.revealVisible == true and snap.notes.ToyFound == 1, snap and tostring(snap.revealVisible))
		check("open: the client was told about rejected prompts", snap ~= nil and (snap.notes.Denied or 0) >= 1, snap and snap.notes.Denied)
		local expected = {}
		local buttons = {}
		for _, name in ipairs(config.POWER_ORDER) do
			local level = core:powerLevel(w, name)
			if level > 0 then
				table.insert(expected, name .. ":" .. level)
				if config.POWERS[name].button then
					table.insert(buttons, name)
				end
			end
		end
		table.sort(buttons)
		check("open: the toy's power reaches the client, with a button for it if it is a button power", snap ~= nil and (snap.powersAttr or "") == table.concat(expected, ",") and snap.powerButtons == table.concat(buttons, ","), snap and (tostring(snap.powersAttr) .. " / " .. tostring(snap.powerButtons)))
		info(string.format("the first toy was '%s' giving '%s'", tostring(w.toys[1]), table.concat(expected, ",")))
	end
	Driver.pressButton(W, "Open", true)
	task.wait(0.4)
	check("open: asking again gives nothing (one present, one toy, one level)", w.level == 2 and #w.toys == 1 and w.completed == 1 and Hooks.lastDenied[W] ~= nil and Hooks.lastDenied[W].reason == "NoPresent", Hooks.lastDenied[W] and Hooks.lastDenied[W].reason)
	do
		local first = nil
		for _, name in ipairs(config.FIRST_TOY_POWERS) do
			if core:powerLevel(w, name) > 0 then
				first = name
			end
		end
		check("open: the first toy of the race has a button power (Zoom or Dash), whatever the luck", first ~= nil, W:GetAttribute("RRPowers"))
	end
	waitFor(function()
		return deer1.mode == "sleep"
	end, 60)
	watching = false
	check("reindeer: it walked home and went back to sleep", deer1.mode == "sleep" and modesSeen["return"] == true, deer1.mode)
	check("reindeer: it never set foot in the village", nearestTree >= R, nearestTree)
	waitFor(function()
		return outCount(1) == perRegion
	end, config.GIFT_RETURN_SECONDS + 3)
	check("presents: a new one appears somewhere else after one is opened", outCount(1) == perRegion and core.gifts[1][wanted1].out == false, outCount(1))

	-- 9. The winner-to-be plays on in the background ---------------------------------------------------
	local loserDone = false
	local winnerReport = { levels = {}, failed = nil }
	local winnerFinished = false
	task.spawn(function()
		while w.level <= levelCount and core.phase == "Racing" and w.completed < levelCount do
			local levelBefore = w.level
			local isLast = levelBefore == levelCount
			if isLast then
				-- (the last level waits until the other player's part of the test is over)
				waitFor(function()
					return loserDone
				end, 420)
			end
			local ok, detail = playLevel(W, "green")
			if not ok then
				winnerReport.failed = string.format("level %d: %s", levelBefore, tostring(detail))
				break
			end
			table.insert(winnerReport.levels, { level = levelBefore, attempts = detail, after = w.level, completed = w.completed })
			if isLast then
				break
			end
		end
		winnerFinished = true
	end)

	-- 10. The other player: finish level 1, use a power, then get caught three times ---------------------
	do
		local home = false
		for _ = 1, 5 do
			if l.timeoutUntil > 0 then
				waitFor(function()
					return l.timeoutUntil == 0
				end, config.TIMEOUT_SECONDS + 3)
			end
			settled(L)
			if not l.inArena then
				goToRegion(L)
			end
			local index = pickGift(L, "green")
			if index and fetchGift(L, index) and runHome(L) then
				home = true
				break
			end
		end
		check("level: the second player can bring a present home too", home and l.secured == true)
		-- and then presses nothing at all
		local safeAt = os.clock()
		task.wait(1)
		local hint = (snapshot(L) or {}).openHint
		waitFor(function()
			return l.completed == 1
		end, config.AUTO_OPEN_SECONDS + 5)
		local took = os.clock() - safeAt
		check(string.format("open: a safe present that nobody presses OPEN for opens by itself after %d seconds (%.0f), and the button says so", config.AUTO_OPEN_SECONDS, took), l.completed == 1 and took > config.AUTO_OPEN_SECONDS - 3 and took < config.AUTO_OPEN_SECONDS + 4 and has(hint, "opens by itself"), tostring(hint))
	end
	check("level: the second player is on level 2 with one toy", l.level == 2 and #l.toys == 1, l.level)

	-- a power button, pressed on the real client through the game's own remote
	if core:powerLevel(l, "Zoom") == 0 then
		local refusedOk, refusedWhy = actions.power(L, "Zoom")
		check("power: a power you have not found is refused", refusedOk == false and refusedWhy == "PowerNotFound", refusedWhy)
		l.powers.Zoom = 1 -- (the test hands this player a Zoom toy's power so that there is a button to press)
	end
	task.wait(0.6)
	do
		local snap = snapshot(L)
		check("power: the screen shows a Zoom button", snap ~= nil and string.find(snap.powerButtons or "", "Zoom", 1, true) ~= nil, snap and snap.powerButtons)
		local _, humanoid = rootOf(L)
		local before = humanoid and humanoid.WalkSpeed or 0
		local reply = pressPower(L, "Zoom")
		local during = humanoid and humanoid.WalkSpeed or 0
		check("power: pressing Zoom on the client speeds the real character up, and the button shows it (lit, then resting)", reply.sent == true and during > before + 3 and reply.before == "ready" and (reply.state == "active" or reply.state == "resting"), string.format("%.1f -> %.1f, button %s -> %s", before, during, tostring(reply.before), tostring(reply.state)))
		local usedBefore = l.cooldowns.Zoom
		pressPower(L, "Zoom")
		local denied = Hooks.lastDenied[L]
		check("power: pressing it again while it rests does nothing", l.cooldowns.Zoom == usedBefore and denied ~= nil and denied.reason == "PowerResting", denied and denied.reason)
		pressPower(L, "Win")
		denied = Hooks.lastDenied[L]
		check("power: a made-up power name is refused", denied ~= nil and denied.reason == "NoSuchPower", denied and denied.reason)
		task.wait(config.POWERS.Zoom.levels[1].seconds + 0.5)
		check("power: the boost wears off", humanoid ~= nil and math.abs(humanoid.WalkSpeed - before) < 0.01, humanoid and humanoid.WalkSpeed)
		snap = snapshot(L)
		check("power: the client was told once", snap ~= nil and snap.notes.PowerUsed == 1, snap and snap.notes.PowerUsed)
	end
	local lSpeed, lGrace, lToys, lPowers = l.speed, l.grace, #l.toys, L:GetAttribute("RRPowers")
	local region2 = layout.regions[2]
	local camp = region2.camp(l.slot)

	-- abuse: teleporting with nothing in hand (to skip the walk to the presents)
	do
		local before = here(L)
		local root0 = rootOf(L)
		local livesBefore = l.lives
		local pushedBefore = l.pushedBack or 0
		-- up to here both test players only ever walked, on real characters
		check("movement: no honest walker was judged to be moving too fast before this point", core.tooFast.budget == 0 and core.tooFast.pace == 0, string.format("teleport check %d, pace check %d", core.tooFast.budget, core.tooFast.pace))
		info(string.format("movement: the most a walker was ever ahead of their legs was %.1f studs (the pace check allows %d)", core.tooFast.worst, config.MOVE_PACE_SLACK))
		if root0 and before then
			local far = layout.regions[5].toWorld(0, 0, -70)
			root0.CFrame = CFrame.new(far.x, root0.Position.Y, far.z)
		end
		task.wait(2)
		settled(L)
		local after = here(L)
		check("abuse: teleporting across the map with nothing in hand costs no heart, and the racer is put back where they were", before ~= nil and after ~= nil and l.lives == livesBefore and (l.pushedBack or 0) == pushedBefore + 1 and flat(after, before) < 25, after and before and string.format("%.0f studs from where they were, pushed back %d time(s)", flat(after, before), (l.pushedBack or 0) - pushedBefore))
	end

	-- catch 1: teleport cheat into the village (server-observed position jump)
	local index = pickGift(L, "green")
	local gotGift = fetchGift(L, index)
	check("catch 1 setup: carrying a present in region 2", gotGift and l.inArena)
	local lRoot = rootOf(L)
	if lRoot then
		local safe = region2.toWorld(0, 0, 14)
		lRoot.CFrame = CFrame.new(safe.x, lRoot.Position.Y, safe.z)
	end
	task.wait(1.2)
	check("abuse: teleporting into the village is rejected and costs the present and a life", l.gift == nil and l.secured == false and l.lives == 2 and l.level == 2, l.lives)
	settled(L)
	lPos = here(L)
	check("abuse: the teleporter is put down at the edge of the village, by that region", lPos ~= nil and flat(lPos, camp) < 8, lPos and flat(lPos, camp))
	check("presents: the lost present is back where it was", core.gifts[2][index].owner == nil and core.gifts[2][index].out and partsVisible(world.regions[2].gifts[index].parts))

	-- catch 2: take the golden present beside the reindeer and stand still
	index = pickGift(L, "gold")
	gotGift = fetchGift(L, index)
	check("catch 2 setup: carrying the golden present from beside the reindeer", gotGift and core.gifts[2][index].tier == "gold")
	waitFor(function()
		return l.gift == nil
	end, 15)
	check("catch: the reindeer catches a player who stands still: present and one life lost", l.gift == nil and l.lives == 1 and l.timeoutUntil == 0, l.lives)
	settled(L)
	lPos = here(L)
	check("catch: the caught player pops back to the edge of the village, close by (not to their workshop)", lPos ~= nil and flat(lPos, camp) < 8, lPos and flat(lPos, camp))
	do
		local snap = snapshot(L)
		check("catch: the client was told and shows one heart left", snap ~= nil and (snap.notes.Caught or 0) >= 1 and snap.livesAttr == 1, snap and snap.livesAttr)
	end

	-- catch 3: reset (die) while carrying -> counts as a catch -> time-out
	index = pickGift(L, "green")
	gotGift = fetchGift(L, index)
	check("catch 3 setup: carrying a present", gotGift)
	local _, lHumanoid = rootOf(L)
	local diedAt = os.clock()
	if lHumanoid then
		lHumanoid.Health = 0
	end
	task.wait(0.6)
	check("reset: dying while carrying counts as a catch (present returned, life lost)", l.gift == nil and l.lives == 0 and core.gifts[2][index].owner == nil, l.lives)
	check("timeout: the third catch starts the time-out", l.timeoutUntil > 0)
	waitFor(function()
		return rootOf(L) ~= nil and l.alive and not l.pending
	end, 10)
	task.wait(0.5)
	lPos = here(L)
	check("reset: the player comes back at the edge of the village by their region (in the safe zone), not out in the region", lPos ~= nil and flat(lPos, camp) < 8 and l.inArena == false, lPos and flat(lPos, camp))
	_, lHumanoid = rootOf(L)
	check("timeout: the player cannot move (even after respawning)", lHumanoid ~= nil and lHumanoid.WalkSpeed == 0 and l.timeoutUntil > 0, lHumanoid and lHumanoid.WalkSpeed)
	forgedOk, forgedWhy = actions.grab(L, 2, pickGift(L, "green"))
	check("timeout: nothing can be grabbed during the time-out", forgedOk == false and forgedWhy == "TimedOut", forgedWhy)
	do
		local snap = snapshot(L)
		check("timeout: the client shows the time-out screen", snap ~= nil and snap.timeoutVisible == true, snap and tostring(snap.timeoutVisible))
	end
	waitFor(function()
		return l.timeoutUntil == 0
	end, config.TIMEOUT_SECONDS + 4)
	local served = os.clock() - diedAt
	check(string.format("timeout: it lasts the full %d seconds", config.TIMEOUT_SECONDS), l.timeoutUntil == 0 and served >= config.TIMEOUT_SECONDS - 0.3 and served < config.TIMEOUT_SECONDS + 3, string.format("%.1fs", served))
	task.wait(0.4)
	_, lHumanoid = rootOf(L)
	check("timeout: three lives restored; level, toys and powers kept", l.lives == 3 and l.level == 2 and #l.toys == lToys and l.speed == lSpeed and l.grace == lGrace and L:GetAttribute("RRPowers") == lPowers, l.lives)
	check("timeout: the player can move again", lHumanoid ~= nil and lHumanoid.WalkSpeed >= config.TRAVEL_SPEED - 0.01, lHumanoid and lHumanoid.WalkSpeed)
	check("timeout: and can walk back out to the region", goToRegion(L))
	loserDone = true

	-- 11. Finish the race ----------------------------------------------------------------------------
	waitFor(function()
		return winnerFinished
	end, 900)
	check("race: the leading player completed every level", winnerFinished and winnerReport.failed == nil and w.completed == levelCount, winnerReport.failed or w.completed)
	local oneAtATime = true
	local retries = 0
	for _, entry in ipairs(winnerReport.levels) do
		if entry.completed ~= entry.level then
			oneAtATime = false
		end
		retries = retries + (tonumber(entry.attempts) or 1) - 1
	end
	check("race: each opened present unlocked exactly one level", oneAtATime and #winnerReport.levels == levelCount - 1, #winnerReport.levels)
	info(string.format("the leading player needed %d extra attempts against the real reindeer; was caught %d times; finished with powers '%s'", retries, w.catches, tostring(W:GetAttribute("RRPowers"))))
	check("race: first to finish the last level ends the race", core.phase == "Results" and core.winnerId == W.UserId, core.phase)
	task.wait(1.2)
	check("race: winner is announced to everyone", remotes:GetAttribute("WinnerName") == W.DisplayName and remotes:GetAttribute("Phase") == "Results", remotes:GetAttribute("WinnerName"))
	local standings = {}
	pcall(function()
		standings = HttpService:JSONDecode(remotes:GetAttribute("Standings"))
	end)
	check("race: standings list the winner first and the other player's progress", #standings == 2 and standings[1].name == W.DisplayName and standings[2].completed == 1, #standings)
	wPos = here(W)
	check("race: the winner stands on the podium", wPos ~= nil and wPos.y > layout.village.podium.y - 2.5 and flat(wPos, layout.village.podium) < 6, wPos and string.format("%.0f studs away, height %.1f", flat(wPos, layout.village.podium), wPos.y))
	task.wait(2.4) -- (the winner on the podium first, then the results card)
	for _, player in ipairs({ W, L }) do
		local snap = snapshot(player)
		check("race: " .. player.Name .. "'s screen shows the results exactly once", snap ~= nil and snap.notes.RaceOver == 1 and snap.modalTitle ~= nil and string.find(snap.modalTitle, "wins") ~= nil, snap and tostring(snap.modalTitle))
		-- rc4 screen: what the results card says about this player is what the server counted,
		-- nothing else of ours is on the screen with it, and the celebration is the winner's
		local card = snap and snap.screen and snap.screen.results or {}
		local row = nil
		for _, entry in ipairs(standings) do
			if entry.id == player.UserId then
				row = entry
			end
		end
		local raceSeconds = core.deadline - config.RESULTS_SECONDS - core.raceStartedAt
		local won = player == W
		check(string.format("results: %s's card lists both racers, the race's time (%s) and their own race: %s reindeer, %s toys, %s hearts lost", player.Name, tostring(card.timeShown), tostring(card.reindeerShown), tostring(card.toysShown), tostring(card.heartsShown)),
			row ~= nil and card.rows == 2 and math.abs((card.seconds or -99) - raceSeconds) < 1.5 and (card.timeShown or "") ~= "" and card.timeShown ~= "-"
				and card.reindeer == row.completed and card.toys == row.toys and card.hearts == row.catches
				and string.find(tostring(card.reindeerShown), string.format("%d of %d", row.completed, levelCount), 1, true) ~= nil
				and string.find(tostring(card.toysShown), tostring(row.toys), 1, true) == 1 and card.heartsShown == tostring(row.catches),
			string.format("rows %s, %s s (the race took %.1f), %s/%s/%s against %s/%s/%s", tostring(card.rows), tostring(card.seconds), raceSeconds, tostring(card.reindeer), tostring(card.toys), tostring(card.hearts), row and tostring(row.completed), row and tostring(row.toys), row and tostring(row.catches)))
		check(string.format("results: %s's card names what they did well (%s)%s", player.Name, table.concat(card.did or {}, " / "), won and ", the winner's first" or ""), #(card.did or {}) >= 1 and card.iWon == won and (not won or string.find(card.did[1], string.format("all %d reindeer", levelCount), 1, true) ~= nil), table.concat(card.did or {}, " / "))
		check(string.format("results: on %s's screen RACE AGAIN is the card's one big button, and the hearts, the magic buttons, the AUTO strip, the hint and OPEN PRESENT are off the screen", player.Name), card.again == true and card.againLabel == "RACE AGAIN" and snap.statsVisible == false and snap.screen.autoVisible == false and snap.screen.objectiveVisible == false and snap.openVisible == false, string.format("%s / stats %s auto %s hint %s open %s", tostring(card.againLabel), tostring(snap.statsVisible), tostring(snap.screen.autoVisible), tostring(snap.screen.objectiveVisible), tostring(snap.openVisible)))
		check(string.format("results: %s on %s's screen (%d waves of confetti, %d fireworks so far)", won and "the winner's celebration is the big one" or "a little confetti and the fireworks", player.Name, snap.screen.confettiWaves or 0, snap.screen.fireworks or 0), (snap.screen.confettiWaves or 0) >= 1 and (snap.screen.fireworks or 0) >= 1, string.format("%s / %s", tostring(snap.screen.confettiWaves), tostring(snap.screen.fireworks)))
	end
	forgedOk, forgedWhy = actions.grab(L, 2, 1)
	check("race: nothing can be done during the results", forgedOk == false and l.gift == nil, forgedWhy)

	-- 12. Back to headquarters, and the rematch -----------------------------------------------------------
	waitFor(function()
		return core.phase == "Lobby"
	end, config.RESULTS_SECONDS + 12)
	check("results: afterwards everybody is back at headquarters, and the next race waits for READY TO RACE", core.phase == "Lobby" and core.roundId == 1 and not w.racing and not l.racing, core.phase)
	settled(W)
	settled(L)
	task.wait(1.2)
	do
		local back = snapshot(L) or {}
		local spot = here(L)
		check("results: the READY TO RACE button is back, the power buttons are gone, and the player stands behind the start line", back.lobbyOpen == true and back.readyLabel == "READY TO RACE" and back.powerButtons == "" and spot ~= nil and spot.z > 36 and spot.z < layout.start.z, tostring(back.lobbyOpen) .. " / " .. tostring(back.readyLabel) .. " / " .. tostring(back.powerButtons))
		local clean = true
		for _, player in ipairs({ W, L }) do
			local p = record(player)
			if not (p.level == 1 and p.completed == 0 and #p.toys == 0 and next(p.powers) == nil and p.gift == nil and p.lives == 3) then
				clean = false
			end
		end
		check("results: nothing of the last race is kept: no level, toy, power or present", clean)
		task.wait(4)
		check("results: no race starts by itself while nobody has pressed the button", core.phase == "Lobby" and core.roundId == 1, core.phase)
	end
	check("rematch: both press READY TO RACE and a new race starts", Driver.startRace({ W, L }) and core.roundId == 2, core.phase)
	settled(W)
	settled(L)
	task.wait(1)
	local resetOk = true
	for _, player in ipairs({ W, L }) do
		local p = record(player)
		local _, humanoid = rootOf(player)
		if not (p.racing and p.level == 1 and p.completed == 0 and p.lives == 3 and #p.toys == 0 and next(p.powers) == nil and p.shield == 0 and p.speed == config.BASE_SPEED and p.grace == config.BASE_GRACE and p.gift == nil and humanoid and math.abs(humanoid.WalkSpeed - config.TRAVEL_SPEED) < 0.01 and (player:GetAttribute("RRPowers") or "") == "") then
			resetOk = false
		end
	end
	check("rematch: every round stat and every toy power is reset for both players (no carried-over advantage)", resetOk)
	local shelvesEmpty, deerHome = true, true
	for _, base in ipairs(world.bases) do
		if #base.toys:GetChildren() > 0 then
			shelvesEmpty = false
		end
	end
	for level in ipairs(world.regions) do
		if core.deer[level].mode ~= "sleep" then
			deerHome = false
		end
	end
	counts = presentCounts()
	check("rematch: shelves are empty, every region has its presents again, every reindeer is asleep", shelvesEmpty and deerHome and counts.out == perRegion and counts.shown == perRegion and counts.owned == 0 and counts.mismatch == 0, string.format("out %d shown %d", counts.out, counts.shown))
	check("rematch: the presents are in different places this race", presentsOut() ~= outAtStart)
	do
		local snap = snapshot(L)
		check("rematch: the power buttons are gone from the screen", snap ~= nil and snap.powerButtons == "", snap and snap.powerButtons)
	end
	check("rematch: the game is playable again (level 1 completed in round two)", (playLevel(W, "green")))

	-- 13. Toy book, help, and the clients' view of the whole session ---------------------------------------------
	ask(W, "panel", { name = "book" })
	ask(L, "panel", { name = "help" })
	task.wait(4.5) -- (long enough for the picture taker)
	local bookSnap = snapshot(W) or {}
	local lifetime = tostring(bookSnap.lifetime)
	check(string.format("toy book: opens and lists this visit's toys (of %d) and lifetime numbers", #config.TOYS), bookSnap.modalTitle == "My Toy Book" and string.find(lifetime, "Found %d+ of " .. #config.TOYS .. " toys") ~= nil and string.find(lifetime, "Wins 1", 1, true) ~= nil and string.find(lifetime, "Races 1", 1, true) ~= nil, lifetime)
	local helpSnap = snapshot(L) or {}
	check("help: the How to play panel opens", helpSnap.modalTitle == "How to play", helpSnap.modalTitle)
	ask(W, "panel", { name = "close" })
	ask(L, "panel", { name = "close" })
	local soundReply = ask(W, "sounds", {}, 10) or {}
	check("sounds: every built-in sound file the game uses loads on the client", soundReply.total ~= nil and soundReply.total >= 6 and #(soundReply.missing or { "?" }) == 0, soundReply.missing and table.concat(soundReply.missing, ",") or "no reply")
	for _, player in ipairs({ W, L }) do
		local snap, why = snapshot(player)
		check("client " .. player.Name .. ": no script errors during the whole session", snap ~= nil and #snap.errors == 0, snap and table.concat(snap.errors, " | ") or why)
		if snap then
			info(string.format("client %s: about %d frames per second, HUD scale %.2f", player.Name, snap.fps, snap.scale or 0))
		end
	end

	-- 14. A player leaves ----------------------------------------------------------------------------------------
	local leaverSlot = l.slot
	-- give the leaver a present first so we can see it returned
	task.spawn(function()
		local leaverGift = pickGift(L, "green")
		if leaverGift then
			fetchGift(L, leaverGift)
		end
	end)
	waitFor(function()
		return l.gift ~= nil
	end, 90)
	local heldLevel, heldIndex = l.gift and l.gift.level, l.gift and l.gift.index
	L:Kick("automated test: player leaves")
	waitFor(function()
		return core.players[L.UserId] == nil
	end, 15)
	task.wait(1)
	check("leave: the departed player is removed from the race", core.players[L.UserId] == nil)
	check("leave: their carried present is returned, not lost or duplicated", heldLevel ~= nil and core.gifts[heldLevel][heldIndex].owner == nil and partsVisible(world.regions[heldLevel].gifts[heldIndex].parts), heldLevel)
	check("leave: the remaining player keeps playing (as practice)", core.phase == "Racing" and w.racing and core.practice == true, core.phase)
	check("leave: their trophy room is unclaimed again", world.bases[leaverSlot].sign.Text == "Trophy Room " .. leaverSlot, world.bases[leaverSlot].sign.Text)
	check("leave: the remaining player can still play", goToRegion(W))

	-- 15. Health -----------------------------------------------------------------------------------------------------
	local problems = Hooks.problems or {}
	check("server: no errors or warnings were logged during the session", #problems == 0, #problems)
	for _, problem in ipairs(problems) do
		table.insert(lines, "LOG   " .. problem)
	end
	Driver.reportNoise()
	if health.beats > 0 then
		info(string.format("server: %.0f updates per second on average over %.0fs; %d updates slower than 100 ms; slowest %.0f ms at %.0fs into the session", health.beats / health.time, health.time, health.slow, health.worst * 1000, health.worstAt))
	end
end

function PlaySession.run(args)
	if args.plainAvatars then
		Driver.plainAvatars()
	end
	local scenario = args.scenario
	if scenario == "hud" then
		Driver.run(require(script.Parent:WaitForChild("HudSession")).main, args)
	elseif scenario == "photo" then
		Driver.run(require(script.Parent:WaitForChild("PhotoSession")).main, args)
	elseif scenario == "slice" then
		Driver.run(require(script.Parent:WaitForChild("SliceSession")).main, args)
	elseif scenario == "review" then
		Driver.run(require(script.Parent:WaitForChild("ReviewSession")).main, args)
	elseif scenario == "boss" then
		Driver.run(require(script.Parent:WaitForChild("BossSession")).main, args)
	elseif scenario == "powers" then
		Driver.run(require(script.Parent:WaitForChild("PowerSession")).main, args)
	elseif scenario == "rivals" then
		Driver.run(require(script.Parent:WaitForChild("RivalSession")).rivals, args)
	elseif scenario == "crowd" or scenario == "soak" then
		Driver.run(require(script.Parent:WaitForChild("CrowdSession"))[scenario], args)
	else
		Driver.run(main, args)
	end
end

return PlaySession
