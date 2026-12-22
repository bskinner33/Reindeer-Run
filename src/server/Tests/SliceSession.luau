--[[
	Reindeer Run - the whole experience once through, as one person meets it
	(real Roblox runtime: one server, one client, five AI racers).

	Started by `python tools/studio_test.py slice`. Runs on the server and plays
	the one connected player like a puppet (see Tests/Driver); the AI racers are
	left to themselves. It follows the path a first-time player takes:

	  Santa's Race Headquarters -> READY TO RACE -> the start line -> Comet's
	  territory -> take a present -> escape over the green line -> OPEN PRESENT
	  -> the first magic toy -> use it -> on to the next reindeer

	and at each step looks at three things: what the rules say, what the
	player's own screen shows, and what somebody cheating could get away with.

	What it cannot say: whether any of this is fun, or clear to a child. That
	needs people.

	Never part of the file built for playing and publishing.
]]

local Players = game:GetService("Players")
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
local pressButton = Driver.pressButton
local pressPower = Driver.pressPower

local SliceSession = {}

local function hypot(x, z)
	return math.sqrt(x * x + z * z)
end

local function has(text, piece)
	return type(text) == "string" and string.find(text, piece, 1, true) ~= nil
end

-- How fast a real character really moves: studs a second over a short stretch.
local function measureSpeed(player, seconds)
	local root = rootOf(player)
	if not root then
		return 0
	end
	local from, started = root.Position, os.clock()
	task.wait(seconds)
	root = rootOf(player)
	if not root then
		return 0
	end
	local moved = Vector3.new(root.Position.X - from.X, 0, root.Position.Z - from.Z).Magnitude
	return moved / (os.clock() - started)
end

function SliceSession.main(args)
	local core, world, layout, config, actions = Driver.init()
	local remotes = Driver.remotes
	local views = Hooks.rivalViews
	local R = config.VILLAGE_RADIUS
	local health = Driver.startHealth()

	waitFor(function()
		return #Players:GetPlayers() >= 1
	end, 120)
	local P = Players:GetPlayers()[1]
	if not check("session: one real client joined", P ~= nil) then
		return
	end
	waitFor(function()
		return Driver.ready[P]
	end, 40)
	check("session: the client's test agent is connected", Driver.ready[P] == true)
	waitFor(function()
		return record(P) ~= nil and rootOf(P) ~= nil
	end, 20)
	settled(P)
	local p = record(P)

	-- the rules that must hold at every moment, looked at twenty times a second
	local watch = { running = true, problem = nil, looks = 0, aiOpened = {}, aiOpenedOutside = nil }
	task.spawn(function()
		local done = {}
		while watch.running do
			watch.looks = watch.looks + 1
			local problem = Driver.invariantProblem()
			if problem and not watch.problem then
				watch.problem = problem
			end
			-- an AI racer's present opens under the same rule as a person's: in the safe zone
			for _, bot in ipairs(core:_rivalList()) do
				local before = done[bot.id] or 0
				if bot.completed > before and core.phase == "Racing" then
					watch.aiOpened[bot.id] = bot.completed
					if bot.x and hypot(bot.x, bot.z) > R + 1 then
						watch.aiOpenedOutside = string.format("%s opened %.0f studs outside the safe line", bot.name, hypot(bot.x, bot.z) - R)
					end
					if bot.completed > before + 1 then
						watch.problem = watch.problem or (bot.name .. " went up more than one level at once")
					end
				end
				done[bot.id] = bot.completed
			end
			task.wait(0.05)
		end
	end)

	-- 1. Santa's Race Headquarters ----------------------------------------------------------------
	check("headquarters: nobody has pressed anything, so no race and no countdown is running", core.phase == "Lobby" and remotes:GetAttribute("Lobby") == true, core.phase)
	check("headquarters: it is a real place: a start line, six start places, a race clock and a podium", world.hq ~= nil and world.hq.clock ~= nil and #layout.start.pads == config.MAX_RACERS)
	local at = here(P)
	check("headquarters: a new arrival stands on the avenue behind the start line, not at a workshop", at ~= nil and math.abs(at.x) < 30 and at.z > 36 and at.z < layout.start.z, at and string.format("%.0f, %.0f", at.x, at.z))
	waitFor(function()
		local n = 0
		for id, view in pairs(views) do
			if view.model.Parent and core.players[id] then
				n = n + 1
			end
		end
		return n == config.MAX_RACERS - 1
	end, 6)
	local bots = core:_rivalList()
	local lined, padsSeen, firstFree = true, {}, true
	for _, bot in ipairs(bots) do
		local pad = bot.pad and layout.start.pads[bot.pad]
		local view = views[bot.id]
		if not (pad and view and flat({ x = view.root.Position.X, z = view.root.Position.Z }, pad) < 2.5) or padsSeen[bot.pad] then
			lined = false
		end
		padsSeen[bot.pad or 0] = true
		if bot.pad == 1 then
			firstFree = false
		end
	end
	check("headquarters: five AI racers are already waiting on the start line, each on a place of its own", #bots == config.MAX_RACERS - 1 and lined, #bots)
	check("headquarters: the first place on the line is kept free for a person", firstFree)
	-- The screen is built while the game arrives on the device: wait for the buttons,
	-- and say how long they took.
	local lobbyAsked = os.clock()
	local snap = {}
	waitFor(function()
		snap = snapshot(P) or {}
		return snap.lobbyOpen == true
	end, 15)
	info(string.format("headquarters: the READY TO RACE button was on the screen %.1f seconds after the test began to wait for it (the device had answered a little earlier)", os.clock() - lobbyAsked))
	task.wait(0.5)
	snap = snapshot(P) or {}
	check("headquarters: the screen shows one big READY TO RACE button", snap.lobbyOpen == true and snap.readyLabel == "READY TO RACE", tostring(snap.lobbyOpen) .. " / " .. tostring(snap.readyLabel))
	check("headquarters: with Play with friends, Controls and Settings beside it, and nothing covering the view", snap.dockButtons == "Controls,PlayWithFriends,ReadyButton,Settings" and snap.modalTitle == nil, snap.dockButtons)
	check("headquarters: the hint says what to press", has(snap.objective, "READY TO RACE") or has(snap.readyNote, "AI racers"), tostring(snap.objective) .. " / " .. tostring(snap.readyNote))
	check("headquarters: the player sees all five AI racers gathered there, each labelled \"AI racer\"", snap.rivalsSeen == 5 and snap.rivalsTagged == 5, string.format("%s seen, %s labelled", tostring(snap.rivalsSeen), tostring(snap.rivalsTagged)))
	check("name tags: with five racers side by side no tag covers another, none shows through a wall, none from further than 150 studs", snap.tagsCovering == 0 and snap.tagsThroughWalls == 0 and (snap.tagsFar or 999) <= 150, string.format("%s covering, %s through walls, far %s", tostring(snap.tagsCovering), tostring(snap.tagsThroughWalls), tostring(snap.tagsFar)))
	info(string.format("name tags at headquarters: %s shown (%s of them moved up a row), %s hidden for want of room, %s hidden behind something", tostring(snap.tagsShown), tostring(snap.tagsRaised), tostring(snap.tagsHidden), tostring(snap.tagsBlocked)))
	-- rc4 look: the tags are drawn whole, and the figures can be told apart
	check("name tags: every name is drawn whole on one line, none lies in the top of the screen (the level dots' place), none belongs to a racer who is out of sight", (snap.tagsDrawn or 0) >= 3 and snap.tagsCut == 0 and snap.tagsDoubled == 0 and snap.tagsInTop == 0 and snap.tagsUnseen == 0, string.format("%s drawn, %s cut, %s in the top %s pixels, %s out of sight", tostring(snap.tagsDrawn), tostring(snap.tagsCut), tostring(snap.tagsInTop), tostring(snap.tagsTopBand), tostring(snap.tagsUnseen)))
	info(string.format("name tags at headquarters: the smallest letters of a name are %s pixels high on this screen; %s tags pushed down out of the top, %s not shown for being in it", tostring(snap.tagsSmallest), tostring(snap.tagsLowered), tostring(snap.tagsTopped)))
	check("AI racers: five different outfits, each in a colour of its own that is also the edge of its name tag, and \"AI\" on every chest and back", snap.rivalOutfits == 5 and snap.rivalSigns == 5 and snap.rivalEdges == 5 and snap.rivalBibs == 5, string.format("%s outfits, %s colours, %s tag edges, %s with both bibs", tostring(snap.rivalOutfits), tostring(snap.rivalSigns), tostring(snap.rivalEdges), tostring(snap.rivalBibs)))
	-- every act of the figures, staged on this device only (nothing in the race changes)
	do
		local wanted = { "idle", "walk", "run", "carry", "cast", "joy", "stumble", "sit", "win", "cheer", "clap" }
		local reply = Driver.ask(P, "rivalShow", { acts = wanted, seconds = 1.3 }, 45)
		local acts = reply and reply.ok and type(reply.data) == "table" and reply.data.acts or {}
		local missing = {}
		for _, act in ipairs(wanted) do
			local seen = acts[act]
			if not (type(seen) == "table" and type(seen.seen) == "table" and seen.seen[act] == true) then
				table.insert(missing, act)
			end
		end
		check(string.format("AI racers: a figure shows each of its %d acts on the player's screen (standing, walking, running, carrying, casting, a leap for joy, caught, sitting out, the winner, the podium, clapping)", #wanted), #missing == 0, #missing > 0 and ("not shown: " .. table.concat(missing, ", ") .. (reply and not reply.ok and (" / " .. tostring(reply.data)) or "")) or nil)
		local function span(act, key)
			local seen = acts[act]
			return type(seen) == "table" and tonumber(seen[key]) or 0
		end
		check("AI racers: a run takes longer strides than a walk, and both move the legs and the arms", span("run", "LegLSpan") > span("walk", "LegLSpan") + 0.1 and span("walk", "LegLSpan") > 0.3 and span("walk", "ArmLSpan") > 0.2, string.format("leg swing %.2f rad walking, %.2f running; arm swing %.2f and %.2f", span("walk", "LegLSpan"), span("run", "LegLSpan"), span("walk", "ArmLSpan"), span("run", "ArmLSpan")))
		check("AI racers: carrying, both arms are held up; sitting out and caught, the body is down; the winner jumps and spins; a leap for joy turns right round", span("carry", "ArmLLow") > 2 and span("carry", "ArmRLow") > 2 and span("sit", "heightHigh") < span("idle", "heightLow") - 0.6 and span("stumble", "heightLow") < span("idle", "heightLow") - 0.5 and span("win", "heightSpan") > 0.7 and span("win", "turned") > 3 and span("joy", "turned") > 3, string.format("arms %.2f / %.2f rad up; body at %.2f standing, %.2f sitting, %.2f caught; winner's jump %.2f studs, turned %.1f rad; joy turned %.1f rad", span("carry", "ArmLLow"), span("carry", "ArmRLow"), span("idle", "heightLow"), span("sit", "heightHigh"), span("stumble", "heightLow"), span("win", "heightSpan"), span("win", "turned"), span("joy", "turned")))
		check("AI racers: casting throws an arm forward; on the podium and watching, the mittens clap", span("cast", "ArmRSpan") > 1.2 and span("cheer", "ArmLOutSpan") > 0.2 and span("clap", "ArmLOutSpan") > 0.2, string.format("cast arm %.2f rad; claps %.2f and %.2f rad", span("cast", "ArmRSpan"), span("cheer", "ArmLOutSpan"), span("clap", "ArmLOutSpan")))
	end
	check("headquarters: the race clock over the start line says READY?", world.hq.clock.Text == "READY?", world.hq.clock.Text)
	-- somebody cheating: the game's remote, before anything is allowed
	pressButton(P, "Open", true)
	task.wait(0.4)
	local denied = Hooks.lastDenied[P]
	check("abuse: OPEN sent to the server at headquarters does nothing", denied ~= nil and denied.action == "Open" and #p.toys == 0 and p.level == 1, denied and denied.reason)
	-- a first-time player who is still looking around is left alone
	task.wait(6)
	check("headquarters: a player who has not pressed the button is not put into a race", core.phase == "Lobby" and not p.racing and core.roundId == 0, core.phase .. " round " .. tostring(core.roundId))

	-- 2. READY TO RACE ----------------------------------------------------------------------------
	local pressedAt = os.clock()
	local reply = pressButton(P, "Ready")
	check("ready: the READY TO RACE button was on the screen and was pressed there", reply.visible == true and reply.label == "READY TO RACE", tostring(reply.visible) .. " / " .. tostring(reply.label))
	waitFor(function()
		return core.phase == "Countdown"
	end, 3)
	check("ready: one press starts the countdown", core.phase == "Countdown" and core:_wants(p), core.phase)
	settled(P)
	task.wait(0.8)
	at = here(P)
	local myPad = p.pad and layout.start.pads[p.pad]
	check("ready: the player is put on the start line, on the first place", p.pad == 1 and at ~= nil and myPad ~= nil and flat(at, myPad) < 3, at and myPad and flat(at, myPad))
	snap = snapshot(P) or {}
	check("ready: the button now says READY with a tick, and the screen counts down", has(snap.readyLabel, "READY!") and snap.readyAttr == true, tostring(snap.readyLabel))
	local clockText = world.hq.clock.Text
	waitFor(function()
		return core.deadline - Hooks.now() < 2.4
	end, 6)
	snap = snapshot(P) or {}
	check("ready: a big 3-2-1 is on the screen for the last seconds", snap.bigCount ~= nil and tonumber(snap.bigCount) ~= nil, tostring(snap.bigCount))
	check("ready: the race clock over the line counts the seconds", tonumber(clockText) ~= nil, clockText)
	local _, heldHumanoid = rootOf(P)
	check("ready: racers are held on the line for the last seconds (no false starts)", p.held == true and heldHumanoid ~= nil and heldHumanoid.WalkSpeed == 0, heldHumanoid and heldHumanoid.WalkSpeed)
	waitFor(function()
		return core.phase == "Racing"
	end, config.READY_COUNTDOWN_SECONDS + 6)
	local waited = os.clock() - pressedAt
	check(string.format("start: on your own the race starts within seconds of pressing the button (%.1fs)", waited), core.phase == "Racing" and waited < config.READY_COUNTDOWN_SECONDS + 5, waited)
	settled(P)
	task.wait(1)
	local racers, ai = 0, 0
	for _, other in pairs(core.players) do
		if other.racing then
			racers = racers + 1
			if other.bot then
				ai = ai + 1
			end
		end
	end
	check("start: six racers - one person and five AI racers", p.racing and racers == config.MAX_RACERS and ai == config.MAX_RACERS - 1, racers .. " / " .. ai)
	local equal = true
	for _, other in pairs(core.players) do
		if other.racing and not (other.level == 1 and other.lives == config.LIVES and #other.toys == 0 and other.speed == config.BASE_SPEED and other.grace == config.BASE_GRACE and next(other.powers) == nil) then
			equal = false
		end
	end
	check("start: everybody, person or AI, starts with the same and with nothing", equal)
	at = here(P)
	check("start: the player starts from the start line (nobody is moved to a workshop)", at ~= nil and math.abs(at.z - layout.start.pads[1].z) < 6, at and at.z)
	snap = snapshot(P) or {}
	check("start: the READY button has gone and the race screen is up: hearts, level 1, what to do", snap.lobbyOpen == false and snap.livesAttr == config.LIVES and snap.objectiveAttr == "GoToRegion" and has(snap.banner, "Level 1"), tostring(snap.lobbyOpen) .. " / " .. tostring(snap.objectiveAttr) .. " / " .. tostring(snap.banner))
	check("start: a first-time player is led step by step (1/5), with an arrow and a sparkling trail to Comet", snap.step == "1/5" and snap.marker == true and snap.trail == true and has(snap.objective, "COMET"), tostring(snap.step) .. " / " .. tostring(snap.objective))
	check("start: the race clock says GO!", world.hq.clock.Text == "GO!", world.hq.clock.Text)
	check("start: every AI racer shows in the standings, marked as AI", snap.aiRows == 5 and snap.standingsRows == 6, tostring(snap.aiRows) .. " of " .. tostring(snap.standingsRows))

	-- 3. Into Comet's territory -------------------------------------------------------------------
	local region = layout.regions[1]
	local deer = core.deer[1]
	local walkStarted = os.clock()
	check("territory: walking over the green line takes the player into Comet's territory", goToRegion(P))
	info(string.format("from the start line into Comet's territory: %.0f seconds of walking", os.clock() - walkStarted))
	local nearest, out = math.huge, 0
	for _, gift in ipairs(core.gifts[1]) do
		if gift.out then
			out = out + 1
			nearest = math.min(nearest, hypot(gift.x, gift.z) - R)
		end
	end
	check(string.format("territory: %d presents are out, and not one is nearer than %d studs to the safe line (nearest: %.0f)", out, config.GIFT_MIN_HOME_STUDS, nearest), out >= 18 and nearest >= config.GIFT_MIN_HOME_STUDS - 0.5, nearest)
	snap = snapshot(P) or {}
	check("territory: the hint changes to 'grab a present' (2/5) and the arrow points at one", snap.objectiveAttr == "GrabPresent" and snap.step == "2/5" and snap.hasTarget == true, tostring(snap.objectiveAttr) .. " " .. tostring(snap.step))

	-- 4-5. Take a present and escape (as often as it takes) -----------------------------------------
	local tries, escaped = 0, false
	local grabbedAt, exposure, chased, wakeSeen, carrySnap = 0, 0, false, nil, nil
	local refusedUnsafe = nil
	while not escaped and tries < 6 and core.phase == "Racing" do
		tries = tries + 1
		if p.timeoutUntil > 0 then
			waitFor(function()
				return p.timeoutUntil == 0
			end, config.TIMEOUT_SECONDS + 3)
		end
		settled(P)
		local index = pickGift(P, "green")
		local got = index and fetchGift(P, index)
		if got then
			grabbedAt = os.clock()
			local gift = core.gifts[1][index]
			if tries == 1 then
				carrySnap = snapshot(P) or {}
				wakeSeen = carrySnap.wakeBar
				-- somebody cheating: OPEN while the present is still out in the territory
				pressButton(P, "Open", true)
				task.wait(0.3)
				refusedUnsafe = Hooks.lastDenied[P] and Hooks.lastDenied[P].reason
				info(string.format("the first present taken was %.0f studs from the safe line and %.0f from the sleeping reindeer", hypot(gift.x, gift.z) - R, flat(gift, region.toWorld(region.deerHome.x, 0, region.deerHome.z))))
			end
			local watching = true
			task.spawn(function()
				while watching do
					if deer.mode == "chase" or deer.mode == "charge" or deer.mode == "leap" then
						chased = true
					end
					task.wait(0.05)
				end
			end)
			escaped = runHome(P)
			watching = false
			exposure = os.clock() - grabbedAt
			if not escaped then
				info(string.format("try %d: caught %.1fs after the grab (%s); %d hearts left", tries, exposure, tostring(p.lastCatchCause), p.lives))
			end
		end
	end
	check("theft: a present was taken from beside the sleeping reindeer", grabbedAt > 0)
	if carrySnap then
		check("theft: the screen shows the reindeer waking up (the bar that runs out), and step 3/5: RUN", carrySnap.carryAttr == "Carrying" and (wakeSeen ~= nil or carrySnap.objectiveAttr == "Run") and carrySnap.step == "3/5", tostring(wakeSeen) .. " / " .. tostring(carrySnap.objectiveAttr) .. " " .. tostring(carrySnap.step))
		check("abuse: OPEN sent to the server while the present is still in the territory is refused", refusedUnsafe == "NotSafeYet" and #p.toys == 0, refusedUnsafe)
	end
	check(string.format("escape: the player got the present over the green line (try %d; %.0f seconds on the run)", tries, exposure), escaped)
	check("escape: it was a real escape: the reindeer woke and came after the player", chased, deer.mode)
	check(string.format("escape: no trivial pickup - the run home took %.1f seconds (at least 5)", exposure), exposure >= 5, exposure)
	if not escaped then
		watch.running = false
		return
	end
	task.wait(0.8)
	snap = snapshot(P) or {}
	check("safe: a big OPEN PRESENT button appears right where the player stands", snap.openVisible == true and has(snap.openLabel, "OPEN PRESENT") and snap.safeAttr == true, tostring(snap.openVisible) .. " / " .. tostring(snap.openLabel))
	check("safe: the hint says to open it (4/5), and nothing sends the player to a workshop", snap.objectiveAttr == "OpenPresent" and snap.step == "4/5" and snap.marker == false, tostring(snap.objectiveAttr) .. " " .. tostring(snap.step) .. " marker " .. tostring(snap.marker))
	check("safe: the present is still in the player's hands, for everybody to see", P.Character ~= nil and P.Character:FindFirstChild("CarriedPresent") ~= nil)
	check("safe: the hint on the button says how (a key or a tap), and that it opens by itself after a while", has(snap.openHint, "opens by itself"), snap.openHint)

	-- back out over the line with the safe present: no opening out there
	do
		local outside = region.toWorld(0, 0, -16)
		walkTo(P, outside, { level = 1, radius = 3, timeout = 20, untilTrue = function()
			return p.safeNow == false
		end })
		task.wait(0.6)
		snap = snapshot(P) or {}
		pressButton(P, "Open", true)
		task.wait(0.3)
		local why = Hooks.lastDenied[P] and Hooks.lastDenied[P].reason
		check("safe: a safe present cannot be opened back out in the territory, and the screen says to step back", p.safeNow == false and why == "NotInSafeZone" and #p.toys == 0 and snap.objectiveAttr == "BackToSafe" and has(snap.openLabel, "GREEN LINE"), tostring(why) .. " / " .. tostring(snap.objectiveAttr) .. " / " .. tostring(snap.openLabel))
		check("safe: and the reindeer cannot take a present that is already safe", p.gift ~= nil and p.secured == true and p.lives >= 1)
		walkTo(P, nil, { level = 1, home = true, radius = 0.5, timeout = 25, untilTrue = function()
			return p.safeNow == true
		end })
		settled(P)
	end

	-- 6. OPEN PRESENT ---------------------------------------------------------------------------------
	task.wait(0.8) -- (the screen learns ten times a second where its player is)
	local opened, label = Driver.openPresent(P)
	check("open: pressing OPEN PRESENT on the screen opens it, there and then", opened and has(label, "OPEN PRESENT"), label)
	check("open: one present, one toy, one level", #p.toys == 1 and p.completed == 1 and p.level == 2, string.format("%d toys, level %d", #p.toys, p.level))
	pressButton(P, "Open", true)
	pressButton(P, "Open", true)
	task.wait(0.5)
	check("abuse: OPEN sent again and again gives nothing more", #p.toys == 1 and p.completed == 1 and p.level == 2 and p.gift == nil)
	local firstPower = nil
	for _, name in ipairs(config.FIRST_TOY_POWERS) do
		if core:powerLevel(p, name) > 0 then
			firstPower = name
		end
	end
	check("first toy: it has a magic button to press (Zoom or Dash), whatever the luck", firstPower ~= nil, P:GetAttribute("RRPowers"))
	task.wait(1.2)
	snap = snapshot(P) or {}
	check("first toy: a card shows the toy, how rare it is, and its power", snap.revealVisible == true and (snap.revealName or "") ~= "" and (snap.revealRarity or "") ~= "" and (snap.revealPower or "") ~= "", tostring(snap.revealName) .. " / " .. tostring(snap.revealRarity) .. " / " .. tostring(snap.revealPower))
	check("first toy: the card says exactly how to use it (which key or button) and what it does", (has(snap.revealKind, "PRESS") or has(snap.revealKind, "TAP")) and (snap.revealHow or "") ~= "" and (snap.revealNumbers or "") ~= "", tostring(snap.revealKind) .. " / " .. tostring(snap.revealHow) .. " / " .. tostring(snap.revealNumbers))
	info(string.format("the first toy was %s (%s): \"%s\" - %s - %s", tostring(snap.revealName), tostring(snap.revealRarity), tostring(snap.revealPower), tostring(snap.revealHow), tostring(snap.revealNumbers)))
	check("first toy: its button is on the screen with its key, and is ready", firstPower ~= nil and snap.powerStates ~= nil and snap.powerStates[firstPower] == "ready" and (snap.powerKeys[firstPower] == "Q" or snap.powerKeys[firstPower] == ""), firstPower and snap.powerStates and tostring(snap.powerStates[firstPower]))
	check("first toy: the screen invites the player to try it now (5/5)", snap.coachAttr == firstPower and snap.step == "5/5", tostring(snap.coachAttr) .. " " .. tostring(snap.step))

	-- 7. Use the magic ----------------------------------------------------------------------------------
	if firstPower then
		Driver.ask(P, "panel", { name = "close" })
		-- walk along the avenue, measure; press the button, measure again
		local _, humanoid = rootOf(P)
		local a0 = here(P)
		local away = { x = a0.x * 0.3, z = a0.z - 60 }
		humanoid:MoveTo(Vector3.new(away.x, a0.y, away.z))
		task.wait(0.6)
		local walkSpeed = humanoid.WalkSpeed
		local before = measureSpeed(P, 0.8)
		local fovBefore = (snapshot(P) or {}).fov
		humanoid:MoveTo(Vector3.new(away.x, a0.y, away.z))
		-- watch the character for the whole press: the fastest it was told to go, and the fastest it went
		local boosted, during, sawFx, sampling = walkSpeed, 0, nil, true
		task.spawn(function()
			local root = rootOf(P)
			local last, lastAt = root.Position, os.clock()
			while sampling do
				task.wait(0.1)
				local r, h = rootOf(P)
				if not r then
					break
				end
				boosted = math.max(boosted, h.WalkSpeed)
				local t = os.clock()
				during = math.max(during, Vector3.new(r.Position.X - last.X, 0, r.Position.Z - last.Z).Magnitude / (t - lastAt))
				last, lastAt = r.Position, t
				if P:GetAttribute("RRSpeed") and P:GetAttribute("RRSpeed") > walkSpeed + 2 then
					sawFx = true
				end
			end
		end)
		local used = pressPower(P, firstPower)
		task.wait(0.4)
		sampling = false
		snap = snapshot(P) or {}
		local stats = config.POWERS[firstPower].levels[1]
		check(string.format("magic: pressing %s works at once: the button lights up or rests, and the server agreed", firstPower), used.sent == true and used.before == "ready" and (used.state == "active" or used.state == "resting") and (snap.notes or {}).PowerUsed == 1, tostring(used.before) .. " -> " .. tostring(used.state))
		check(string.format("magic: the real character really moves faster (%.1f -> %.1f studs a second; walk speed %.0f -> %.0f)", before, during, walkSpeed, boosted), boosted > walkSpeed + 2 or during > before + 2, during)
		check("magic: every screen is told how fast the racer may go right now (what the gold streak is drawn from)", sawFx == true, tostring(P:GetAttribute("RRSpeed")))
		info(string.format("magic: streak on the player's own screen when looked at a second later: '%s'; view %s -> %s degrees", tostring(snap.fx), tostring(fovBefore), tostring(snap.fov)))
		check("magic: the try-it bubble goes away once the button has been used", snap.coachAttr == "", snap.coachAttr)
		task.wait(stats.seconds + 0.6)
		snap = snapshot(P) or {}
		check("magic: afterwards the button rests, with the seconds counting down on it", snap.powerStates ~= nil and snap.powerStates[firstPower] == "resting", snap.powerStates and tostring(snap.powerStates[firstPower]))
		local again = pressPower(P, firstPower)
		local why = Hooks.lastDenied[P] and Hooks.lastDenied[P].reason
		check("magic: pressing it while it rests does nothing, and the screen says why", again.state == "resting" and why == "PowerResting", tostring(why))
		check("magic: back to the ordinary speed afterwards", math.abs(humanoid.WalkSpeed - walkSpeed) < 0.01, humanoid.WalkSpeed)
		Driver.stop(P)
	end

	-- 8. On to the next reindeer --------------------------------------------------------------------------
	snap = snapshot(P) or {}
	local target = P:GetAttribute("RRTarget")
	local mouth2 = layout.regions[2].mouth
	check("next: the hint, the arrow and the trail lead straight on to the next reindeer", snap.objectiveAttr == "GoToRegion" and has(snap.banner, "Level 2") and snap.marker == true and typeof(target) == "Vector3" and flat({ x = target.X, z = target.Z }, mouth2) < 40, tostring(snap.objectiveAttr) .. " / " .. tostring(snap.banner))
	walkStarted = os.clock()
	check("next: and walking there takes the player into the second territory", goToRegion(P) and p.level == 2 and p.inArena == true)
	info(string.format("from opening the first present to standing in the second territory: %.0f seconds of walking", os.clock() - walkStarted))

	-- The AI racers, meanwhile -------------------------------------------------------------------------------
	local aiDone = 0
	for _ in pairs(watch.aiOpened) do
		aiDone = aiDone + 1
	end
	if aiDone == 0 then
		waitFor(function()
			return next(watch.aiOpened) ~= nil
		end, 90)
		for _ in pairs(watch.aiOpened) do
			aiDone = aiDone + 1
		end
	end
	check(string.format("AI racers: they play by the same rule - %d of them opened a present, every one inside the safe zone", aiDone), aiDone >= 1 and watch.aiOpenedOutside == nil, watch.aiOpenedOutside or aiDone)
	snap = snapshot(P) or {}
	check("AI racers: their figures are animated and moved smoothly on the player's screen", (snap.rivalsSeen or 0) >= 1 and snap.rivalsAnimated == snap.rivalsSeen and snap.rivalsSmooth == snap.rivalsSeen, string.format("%s seen, %s animated, %s smooth", tostring(snap.rivalsSeen), tostring(snap.rivalsAnimated), tostring(snap.rivalsSmooth)))

	-- Health --------------------------------------------------------------------------------------------------
	watch.running = false
	check(string.format("rules: nothing was ever duplicated, skipped or out of range (looked %d times)", watch.looks), watch.problem == nil, watch.problem)
	snap = snapshot(P) or {}
	check("client: no script errors during the whole session", snap.errors ~= nil and #snap.errors == 0, snap.errors and table.concat(snap.errors, " | "))
	local problems = Hooks.problems or {}
	check("server: no errors or warnings were logged during the session", #problems == 0, #problems)
	Driver.reportNoise()
	if health.beats > 0 then
		info(string.format("server: %.0f updates per second on average over %.0fs; %d slower than 100 ms", health.beats / health.time, health.time, health.slow))
	end
	if args.lingerSeconds then
		task.wait(args.lingerSeconds) -- (for the picture taker)
	end
end

return SliceSession
