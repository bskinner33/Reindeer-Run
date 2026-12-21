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
	waitFor(function()
		return core.phase == "Racing"
	end, config.COUNTDOWN_SECONDS + 20)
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
	check("world: one region per reindeer and one workshop per racer", #world.regions == levelCount and #world.bases == config.MAX_RACERS)
	local partCount, motorCount, gates = 0, 0, 0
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
		end
	end
	info(string.format("world has %d parts; %d reindeer joints", partCount, motorCount))
	info(string.format("of those parts %d cast a shadow and %d are not anchored (reindeer and characters); %d lights; %d particle emitters, %d of them always on; %d signs", shadows, loose, lights, emitters, emitting, signs))
	check("world: every reindeer (race + village) is rigged with 6 joints", motorCount == (levelCount + #world.friends) * 6, motorCount)
	check("world: there are no Travel Gates any more: every region is walked to", gates == 0, gates)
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

	-- 3. Lobby -------------------------------------------------------------------
	check("lobby: countdown runs while players gather", core.phase == "Countdown" or core.phase == "Racing", core.phase)
	if core.phase == "Countdown" then
		local snap = nil
		for _ = 1, 8 do
			snap = snapshot(P1)
			if snap and snap.hudReady and snap.banner and string.find(snap.banner, "Race starts") then
				break
			end
		end
		check("lobby: client HUD is up and shows the countdown", snap ~= nil and snap.hudReady and snap.banner ~= nil and string.find(snap.banner, "Race starts") ~= nil, snap and snap.banner)
		check("lobby: the main menu greets a new arrival with Play Now, Play With Friends, How to play, Controls and Settings", snap ~= nil and snap.menuOpen == true and snap.menuButtons == "Controls,HowToPlay,PlayNow,PlayWithFriends,Settings", snap and (tostring(snap.menuOpen) .. " " .. tostring(snap.menuButtons)))
		check("lobby: the menu shows the countdown that is running behind it", snap ~= nil and snap.menuStatus ~= nil and string.find(snap.menuStatus, "starts in") ~= nil, snap and snap.menuStatus)
		Driver.ask(P1, "panel", { name = "play" })
		local played = snapshot(P1)
		check("lobby: Play Now puts the menu away", played ~= nil and played.menuOpen == false, played and tostring(played.menuOpen))
		local other = snapshot(P2)
		check("lobby: both screens show the same sleigh name and that two players are here", snap ~= nil and other ~= nil and snap.session ~= nil and snap.session == other.session and string.find(snap.session, tostring(snap.serverName), 1, true) ~= nil and string.find(snap.session, "2 here", 1, true) ~= nil, snap and snap.session)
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
		check("lobby: each player can see the other one, with a name over their head", seesOther(snap) and seesOther(other), string.format("%s/%s %s/%s", tostring(snap and snap.othersSeen), tostring(snap and snap.othersTagged), tostring(other and other.othersSeen), tostring(other and other.othersTagged)))
		check("lobby: both screens count down to the same moment", snap ~= nil and other ~= nil and snap.deadline ~= nil and snap.deadline == other.deadline and snap.roundId == other.roundId, snap and snap.deadline)
		local a, b = here(P1), here(P2)
		check("lobby: the players wait together by the big tree", a ~= nil and b ~= nil and flat(a, b) < 70 and hypot(a.x, a.z) < 45 and hypot(b.x, b.z) < 45, a and b and flat(a, b))
	end

	-- 4. Race start ----------------------------------------------------------------
	waitFor(function()
		return core.phase == "Racing"
	end, config.COUNTDOWN_SECONDS + 15)
	check("start: race begins after the countdown", core.phase == "Racing", core.phase)
	settled(P1)
	settled(P2)
	task.wait(1)
	local a, b = record(P1), record(P2)
	local outAtStart = presentsOut()
	check("start: both players are racers in a real race (not practice)", a.racing and b.racing and core.practice == false)
	do
		-- P2 never pressed Play Now: the game does not wait for the menu
		local behind = snapshot(P2)
		check("start: a player still looking at the main menu is in the race all the same, and the menu says so", behind ~= nil and behind.menuOpen == true and b.racing == true and behind.menuStatus ~= nil and string.find(behind.menuStatus, "race is on", 1, true) ~= nil, behind and (tostring(behind.menuOpen) .. " " .. tostring(behind.menuStatus)))
		Driver.ask(P1, "panel", { name = "play" })
		Driver.ask(P2, "panel", { name = "play" })
		local guided = snapshot(P1)
		check("start: a first-time player is guided step by step (1/4 on the way to the first reindeer)", guided ~= nil and guided.step == "1/4" and guided.menuOpen == false, guided and tostring(guided.step))
		check("start: the world is sent to each device bit by bit (instance streaming is on)", guided ~= nil and guided.streaming == true and workspace.StreamingEnabled == true, guided and tostring(guided.streaming))
	end
	check("start: separate workshops", a.slot ~= b.slot and a.slot ~= nil and b.slot ~= nil)
	check("start: equal stats and no powers", a.level == 1 and b.level == 1 and a.lives == 3 and b.lives == 3 and a.speed == b.speed and a.grace == b.grace and next(a.powers) == nil and next(b.powers) == nil)
	for _, player in ipairs({ P1, P2 }) do
		local p = record(player)
		local position = here(player)
		local home = layout.bases[p.slot].home
		check("start: " .. player.Name .. " is physically standing at their own workshop", position ~= nil and flat(position, home) < 8, position and flat(position, home))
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
			check("start: all reindeer are animated on the client and asleep ones lie down", snap ~= nil and snap.deerAnimated == snap.deer and snap.deerSleepingLow >= levelCount, snap and (snap.deerAnimated .. "/" .. snap.deer .. " low " .. snap.deerSleepingLow))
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
	info(string.format("walking from the workshop into the first region took %.0f seconds", os.clock() - walkStarted))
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
	task.wait(1)
	check("escape: the present waits on the player's own toy chest; nothing is carried any more", partsVisible(world.bases[w.slot].secured.parts) and W.Character:FindFirstChild("CarriedPresent") == nil)
	do
		local snap = snapshot(W)
		check("escape: the hint and the arrow now lead to the toy chest", snap ~= nil and snap.objectiveAttr == "OpenPresent" and snap.hasTarget == true and snap.marker == true, snap and snap.objectiveAttr)
	end
	local livesBefore = w.lives
	task.wait(2)
	check("escape: no catch is possible in the village", w.lives == livesBefore and w.gift ~= nil)
	waitFor(function()
		return deer1.mode == "sleep"
	end, 45)
	watching = false
	check("reindeer: it walked home and went back to sleep", deer1.mode == "sleep" and modesSeen["return"] == true, deer1.mode)
	check("reindeer: it never set foot in the village", nearestTree >= R, nearestTree)

	-- 8. Opening rules -----------------------------------------------------------------------------
	-- pressed by the real client first (Roblox itself may swallow a far-away
	-- press), then the same request forged straight at the server handler
	press(W, { kind = "Chest", slot = l.slot })
	local forgedOk, forgedWhy = actions.open(W, l.slot)
	task.wait(0.6)
	check("abuse: opening at another player's Toy Chest is refused", forgedOk == false and forgedWhy == "NotYourBase" and w.gift ~= nil and w.secured and w.level == 1 and #w.toys == 0, forgedWhy)
	press(L, { kind = "Chest", slot = w.slot })
	forgedOk, forgedWhy = actions.open(L, w.slot)
	task.wait(0.6)
	check("abuse: another player cannot open my present at my chest", forgedOk == false and w.gift ~= nil and w.level == 1 and l.level == 1 and #l.toys == 0, forgedWhy)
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
	check("open: opening at your own Toy Chest works", openPresent(W))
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
	press(W, { kind = "Chest", slot = w.slot })
	task.wait(0.6)
	check("open: pressing the chest again gives nothing", w.level == 2 and #w.toys == 1)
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
			local ok, detail = playLevel(W, "green", isLast and function()
				waitFor(function()
					return loserDone
				end, 300)
			end or nil)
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
	check("level: the second player can complete level 1 too", (playLevel(L, "green")))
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
		check("power: pressing Zoom on the client speeds the real character up, and the button rests", reply.sent == true and during > before + 3 and reply.resting == true, string.format("%.1f -> %.1f", before, during))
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
	check("reset: the player respawns at their own workshop, not out in the region", lPos ~= nil and flat(lPos, layout.bases[l.slot].home) < 8 and l.inArena == false, lPos and flat(lPos, layout.bases[l.slot].home))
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
	end, 480)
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
	check("race: the winner stands on the podium", wPos ~= nil and wPos.y > 5 and flat(wPos, layout.village.podium) < 6, wPos and wPos.y)
	for _, player in ipairs({ W, L }) do
		local snap = snapshot(player)
		check("race: " .. player.Name .. "'s screen shows the results exactly once", snap ~= nil and snap.notes.RaceOver == 1 and snap.modalTitle ~= nil and string.find(snap.modalTitle, "wins") ~= nil, snap and tostring(snap.modalTitle))
	end
	forgedOk, forgedWhy = actions.grab(L, 2, 1)
	check("race: nothing can be done during the results", forgedOk == false and l.gift == nil, forgedWhy)

	-- 12. Rematch ------------------------------------------------------------------------------------------
	waitFor(function()
		return core.phase == "Racing" and core.roundId == 2
	end, config.RESULTS_SECONDS + config.COUNTDOWN_SECONDS + 15)
	check("rematch: a new race starts automatically", core.phase == "Racing" and core.roundId == 2, core.phase)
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
		if #base.toys:GetChildren() > 0 or partsVisible(base.secured.parts) then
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
	check("leave: the empty workshop is unclaimed again", world.bases[leaverSlot].sign.Text == "Workshop " .. leaverSlot, world.bases[leaverSlot].sign.Text)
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
	elseif scenario == "rivals" then
		Driver.run(require(script.Parent:WaitForChild("RivalSession")).rivals, args)
	elseif scenario == "crowd" or scenario == "soak" then
		Driver.run(require(script.Parent:WaitForChild("CrowdSession"))[scenario], args)
	else
		Driver.run(main, args)
	end
end

return PlaySession
