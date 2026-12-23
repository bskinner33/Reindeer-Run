--[[
	Reindeer Run - every toy power, used in a real session and measured
	(real Roblox runtime: one server, one client, no AI racers).

	Started by `python tools/studio_test.py powers`. The rule tests already show
	that each power does what the rules say. This session asks a different
	question: when a real client uses the power in the real game, does anything
	happen that a player could notice? It measures the character's real
	movement, the reindeer's real movement, how long things last, and what that
	client's own screen shows.

	The powers are handed to the player by the test (staged: `core:_giveToy`, the
	same step that opening a present takes), because waiting for luck to deal
	each of the eleven powers would take hours. Everything after that is the
	game as it is played: real walking, the real buttons, the real remote.

	Results are numbers on this PC in Studio. They say that an effect exists
	and how big it is - not whether a child will notice it or enjoy it.
]]

local Players = game:GetService("Players")

local Driver = require(script.Parent:WaitForChild("Driver"))
local Hooks = require(script.Parent:WaitForChild("Hooks"))

local check, info, waitFor = Driver.check, Driver.info, Driver.waitFor
local snapshot, record, rootOf = Driver.snapshot, Driver.record, Driver.rootOf
local walkTo, settled, pressPower = Driver.walkTo, Driver.settled, Driver.pressPower

local PowerSession = {}

local function has(text, piece)
	return type(text) == "string" and string.find(text, piece, 1, true) ~= nil
end

local function near(value, target, slack)
	return type(value) == "number" and math.abs(value - target) <= slack
end

local function hypot(x, z)
	return math.sqrt(x * x + z * z)
end

function PowerSession.main(args)
	local core, _, layout, config = Driver.init()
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
	waitFor(function()
		return record(P) ~= nil and rootOf(P) ~= nil
	end, 20)
	settled(P)
	local p = record(P)

	local watch = { running = true, problem = nil, looks = 0 }
	task.spawn(function()
		while watch.running do
			watch.looks = watch.looks + 1
			local problem = Driver.invariantProblem()
			if problem and not watch.problem then
				watch.problem = problem
			end
			task.wait(0.05)
		end
	end)

	-- Staging -------------------------------------------------------------------------
	-- Hands the player points in one power, by the step that opening a present takes.
	local function give(power, points)
		core:_giveToy(p, { key = "Staged", name = power, rarity = "Common", gives = { { power, points or 1 } } })
	end

	-- Measuring -----------------------------------------------------------------------
	-- The real character over a stretch of time: the studs it really covered each
	-- second (along its path), and the speed the rules allowed it, as it is on
	-- the ground it crossed and as it would be on plain ground.
	local paceNote = ""
	local paceLegs = 0 -- the walk speed the server had set on the character during the last measurement
	local said = {} -- the words on the screen just after each button power was pressed
	local function pace(seconds)
		local root = rootOf(P)
		if not root then
			return 0, 0, 0
		end
		local last = root.Position
		local first = last
		local started, covered, allowed, plain, looks = os.clock(), 0, 0, 0, 0
		local legs, stalls = 0, 0
		while os.clock() - started < seconds do
			task.wait(0.1)
			root = rootOf(P)
			if not root then
				break
			end
			local step = hypot(root.Position.X - last.X, root.Position.Z - last.Z)
			covered = covered + step
			if step < 0.3 then
				stalls = stalls + 1
			end
			last = root.Position
			local _, humanoid = rootOf(P)
			legs = legs + (humanoid and humanoid.WalkSpeed or 0)
			local speed = core:desiredSpeed(P.UserId)
			allowed = allowed + speed
			plain = plain + speed / (p.ground or 1)
			looks = looks + 1
		end
		looks = math.max(looks, 1)
		paceLegs = legs / looks
		paceNote = string.format("walk speed %.1f, %d of %d looks standing, %.1f studs as the crow flies of %.1f walked", legs / looks, stalls, looks, hypot(last.X - first.X, last.Z - first.Z), covered)
		return covered / math.max(os.clock() - started, 0.01), allowed / looks, plain / looks
	end

	-- Watches the real character from now on, in the background, twenty times a second.
	local function watchRun(seconds)
		local w = { done = false, t = {}, x = {}, z = {} }
		task.spawn(function()
			local started = os.clock()
			while os.clock() - started < seconds do
				local root = rootOf(P)
				if not root then
					break
				end
				table.insert(w.t, os.clock() - started)
				table.insert(w.x, root.Position.X)
				table.insert(w.z, root.Position.Z)
				task.wait(0.05)
			end
			w.done = true
		end)
		return w
	end

	-- Of a finished watch: for how long the character moved faster than `above`
	-- (its speed over a fifth of a second), its fastest moment, and the ground covered.
	local function fast(w, above)
		local span, seconds, peak, covered = 4, 0, 0, 0
		for i = 2, #w.t do
			covered = covered + hypot(w.x[i] - w.x[i - 1], w.z[i] - w.z[i - 1])
			if i > span then
				local v = hypot(w.x[i] - w.x[i - span], w.z[i] - w.z[i - span]) / math.max(w.t[i] - w.t[i - span], 0.01)
				peak = math.max(peak, v)
				if v > above then
					seconds = seconds + (w.t[i] - w.t[i - 1])
				end
			end
		end
		return seconds, peak, covered
	end

	-- The reindeer of a level over a stretch of time: studs a second, from the rules' own record.
	local function deerPace(level, seconds)
		local deer = core.deer[level]
		local lastX, lastZ = deer.x, deer.z
		local started, covered = os.clock(), 0
		while os.clock() - started < seconds do
			task.wait(0.1)
			covered = covered + hypot(deer.x - lastX, deer.z - lastZ)
			lastX, lastZ = deer.x, deer.z
		end
		return covered / math.max(os.clock() - started, 0.01)
	end

	-- Seconds from the grab until the reindeer is up and coming, by the rules' own clock.
	local function sleptOn(deer)
		local limit = os.clock() + 8
		while (deer.mode == "sleep" or deer.mode == "waking") and p.gift ~= nil and os.clock() < limit do
			task.wait()
		end
		return (core.clock or 0) - (p.carryAt or 0)
	end

	local function denied()
		local last = Hooks.lastDenied[P]
		return last and (os.clock() - last.at) < 3 and last.reason or nil
	end

	-- Walks somewhere in the background. `halt` stops it.
	local function walking(goal, options)
		local state = { going = true, result = nil, halt = false }
		options = options or {}
		local inner = options.untilTrue
		options.untilTrue = function()
			return state.halt or (inner ~= nil and inner())
		end
		task.spawn(function()
			state.result = walkTo(P, goal, options)
			state.going = false
		end)
		return state
	end

	-- Asks the player's screen, four times a second, until a button says "ready".
	local function readyAfter(name, pressedAt, expect)
		task.wait(math.max(expect - (os.clock() - pressedAt) - 2.5, 0))
		while os.clock() < pressedAt + expect + 4 do
			local s = snapshot(P) or {}
			if s.powerStates and s.powerStates[name] == "ready" then
				return os.clock() - pressedAt
			end
			task.wait(0.2)
		end
		return nil
	end

	local function farthestGift(level)
		local best, bestAway = nil, -1
		for index, gift in ipairs(core.gifts[level]) do
			if gift.out and gift.owner == nil and hypot(gift.x, gift.z) > bestAway then
				best, bestAway = index, hypot(gift.x, gift.z)
			end
		end
		return best, bestAway - config.VILLAGE_RADIUS
	end

	-- 0. Into the race --------------------------------------------------------------------
	check("start: the race begins when the player says ready", Driver.startRace({ P }, 40) and core.phase == "Racing")
	local region = layout.regions[1]
	local deer = core.deer[1]
	local snap

	-- 1. Nothing in the bag: the speeds everything else is compared with ------------------
	local walk = walking(region.toWorld(0, 0, -60), { level = 1, radius = 3, timeout = 40 })
	task.wait(2.5)
	local plainTravel, plainTravelAllowed, plainTravelRule = pace(1.5)
	waitFor(function()
		return not walk.going
	end, 40)
	check(string.format("no toys: with empty hands the character covers %.1f studs a second (the rules allow %.1f)", plainTravel, plainTravelAllowed), near(plainTravel, plainTravelAllowed, plainTravelAllowed * 0.15) and near(plainTravelRule, config.TRAVEL_SPEED, 0.1), plainTravel)
	snap = snapshot(P) or {}
	check("no toys: no power buttons and no AUTO strip on the screen yet", (snap.powerButtons or "") == "" and next(snap.autoChips or {}) == nil, tostring(snap.powerButtons))

	-- the first present: how long the reindeer sleeps on, how fast a carrier runs, and a catch
	local index = Driver.pickGift(P, "green")
	local got = index and Driver.fetchGift(P, index)
	check("no toys: took a present from beside the sleeping reindeer", got == true)
	local plainSleep = sleptOn(deer)
	local run = walking(nil, { level = 1, home = true, radius = 0.5, timeout = 30, untilTrue = function()
		return p.secured or not p.gift
	end })
	-- (a trace of the first steps of a run: studs covered in each tenth of a second, and what the character is doing)
	do
		local trace = {}
		local root, humanoid = rootOf(P)
		local last, lastAt = root.Position, os.clock()
		for _ = 1, 16 do
			task.wait(0.1)
			root, humanoid = rootOf(P)
			if not root then
				break
			end
			local t = os.clock()
			table.insert(trace, string.format("%.1f%s", hypot(root.Position.X - last.X, root.Position.Z - last.Z) / (t - lastAt), humanoid:GetState() == Enum.HumanoidStateType.Running and "" or ("(" .. humanoid:GetState().Name .. ")")))
			last, lastAt = root.Position, t
		end
		local lx, lz = region.toLocal(last.X, last.Z)
		info(string.format("no toys: the first 1.6 seconds of the run, studs a second in each tenth: %s; ground %s, floor %s, reindeer %s %.0f studs away", table.concat(trace, " "), tostring(p.ground), humanoid and humanoid.FloorMaterial.Name or "?", deer.mode, hypot(deer.x - lx, deer.z - lz)))
	end
	local seenCarry, plainCarryAllowed, plainCarryRule = pace(1.2)
	-- (the player's own device says how its character really moved; the server sees it late and in lumps)
	local own = Driver.ask(P, "motion", { seconds = 2.2 }) or {}
	local plainCarry = own.mean or 0
	check(string.format("no toys: carrying a present the character covers %.1f studs a second on its own device (the rules allow %.1f)", plainCarry, plainCarryAllowed), near(plainCarry, plainCarryAllowed, plainCarryAllowed * 0.2) and (own.peak or 0) <= plainCarryAllowed * 1.08 + 0.5 and near(plainCarryRule, config.BASE_SPEED, 0.1), string.format("%.1f studs in %.2f s over %d steps, standing for %.2f s, fastest %.1f; as the server saw it %.1f: %s", own.covered or 0, own.seconds or 0, own.steps or 0, own.stalled or 0, own.peak or 0, seenCarry, paceNote))
	info(string.format("no toys: that stretch on the device: %.1f studs in %.2f s, standing for %.2f s of it, %.1f at its fastest (the test's walker steers round the bed here; a straight carry is measured with the Swift toys below); as the server saw it: %.1f studs a second (%s)", own.covered or 0, own.seconds or 0, own.stalled or 0, own.peak or 0, seenCarry, paceNote))
	info(string.format("no toys: the reindeer was up and coming %.2f seconds after the grab", plainSleep))
	-- now stop and let the reindeer have it: a heart for the Warm Heart to give back
	run.halt = true
	waitFor(function()
		return p.gift == nil or p.secured
	end, 40)
	settled(P)
	check("no toys: standing still with a present, the reindeer takes it and a heart", p.gift == nil and p.lives == config.LIVES - 1 and p.completed == 0, string.format("%d hearts", p.lives))
	task.wait(0.8)
	local heartsBefore = (snapshot(P) or {}).lives

	-- 2. Warm Heart ---------------------------------------------------------------------------
	give("Heart")
	task.wait(0.8)
	snap = snapshot(P) or {}
	check("Warm Heart: a lost heart is back at once, in the rules and on the screen", p.lives == config.LIVES and snap.lives ~= heartsBefore, tostring(heartsBefore) .. " -> " .. tostring(snap.lives))

	-- 3. The automatic powers: on the screen, named and numbered -------------------------------
	local swiftTop = #config.POWERS.Swift.levels
	give("Trail")
	give("Swift", swiftTop)
	give("HeadStart", 2)
	give("Shield")
	give("Spark")
	give("Freeze")
	give("Decoy")
	task.wait(0.8)
	snap = snapshot(P) or {}
	local chips = snap.autoChips or {}
	local listed = {}
	for _, name in ipairs({ "Shield", "Swift", "HeadStart", "Trail", "Spark" }) do
		table.insert(listed, name .. " '" .. tostring(chips[name]) .. "'")
	end
	check("automatic powers: each has its own chip on the AUTO strip", chips.Shield ~= nil and chips.Swift ~= nil and chips.HeadStart ~= nil and chips.Trail ~= nil and chips.Spark ~= nil, table.concat(listed, ", "))
	info("automatic powers, as the screen words them: " .. table.concat(listed, ", "))
	check("button powers: Snow Flurry and Decoy have a button and a key each", snap.powerStates ~= nil and snap.powerStates.Freeze ~= nil and snap.powerStates.Decoy ~= nil and (snap.powerKeys.Freeze or "") ~= (snap.powerKeys.Decoy or "x"), tostring(snap.powerButtons))
	check("sparks: with empty hands no spark tokens are on the screen (a button costs nothing then)", snap.screen ~= nil and snap.screen.sparks ~= nil and snap.screen.sparks.shown == false, snap.screen and snap.screen.sparks and tostring(snap.screen.sparks.shown))

	-- a power that has nothing to work on says so
	waitFor(function()
		return deer.mode == "sleep"
	end, 45)
	task.wait(0.6)
	snap = snapshot(P) or {}
	do
		local why = (snap.screen or {}).powerWhy or {}
		check("reasons: before anything is pressed the buttons already say why they cannot be used: Decoy \"chase only\", Snow Flurry \"it is asleep\"", snap.powerStates.Decoy == "unavailable" and why.Decoy == "nochase" and snap.powerStates.Freeze == "unavailable" and why.Freeze == "asleep", string.format("Decoy %s/%s, Snow Flurry %s/%s", tostring(snap.powerStates.Decoy), tostring(why.Decoy), tostring(snap.powerStates.Freeze), tostring(why.Freeze)))
	end
	pressPower(P, "Decoy")
	local whyDecoy = denied()
	snap = snapshot(P) or {}
	check("reasons: Decoy with no reindeer after you is refused, and the screen says to save it for the chase", whyDecoy == "NothingChasing" and has(snap.toast, "chasing"), tostring(whyDecoy) .. " / " .. tostring(snap.toast))
	task.wait(3)
	pressPower(P, "Freeze")
	local whyFreeze = denied()
	snap = snapshot(P) or {}
	check("reasons: Snow Flurry on a sleeping reindeer is refused, and the screen says it is asleep", whyFreeze == "ReindeerAsleep" and has(snap.toast, "asleep"), tostring(whyFreeze) .. " / " .. tostring(snap.toast))

	-- 4. Trail Boots: out to the furthest present in the territory ------------------------------
	local away
	index, away = farthestGift(1)
	local fetch = { done = false, got = false }
	task.spawn(function()
		fetch.got = index ~= nil and Driver.fetchGift(P, index) == true
		fetch.done = true
	end)
	task.wait(3)
	local bootTravel, bootAllowed, bootRule = pace(1.5)
	local bootLegs = paceLegs
	snap = snapshot(P) or {}
	local bootStep = config.POWERS.Trail.levels[1].speed
	-- (two short measurements of a character that steers round things differ by more than the boots add,
	-- so the proof is the walk speed the server set, and that the character covers about that much)
	check(string.format("Trail Boots: with empty hands the server sets a walk speed of %.1f, from %.1f without them (the rules: +%d), and the character covers %.1f studs a second", bootLegs, config.TRAVEL_SPEED, bootStep, bootTravel), near(bootRule, config.TRAVEL_SPEED + bootStep, 0.1) and near(bootLegs, bootAllowed, 0.3) and bootLegs > config.TRAVEL_SPEED + bootStep * 0.5 and near(bootTravel, bootAllowed, bootAllowed * 0.15), string.format("%.2f at walk speed %.2f, allowed %.2f", bootTravel, bootLegs, bootAllowed))
	check("Trail Boots: a streak at the player's heels shows it on their own screen", snap.fx == "trail", tostring(snap.fx))
	waitFor(function()
		return fetch.done
	end, 90)
	check(string.format("took the furthest present, %.0f studs from the safe line", away or -1), fetch.got == true)

	-- 5. Head Start, Extra Spark, Lucky Shield: at the grab ---------------------------------------
	task.wait(0.25)
	snap = snapshot(P) or {}
	local longSleep = sleptOn(deer)
	local headStart = config.POWERS.HeadStart.levels[2].grace
	check(string.format("Head Start: the reindeer was up and coming after %.2f seconds, from %.2f without it (the rules: +%.2f)", longSleep, plainSleep, headStart), near(longSleep - plainSleep, headStart, 0.15), longSleep)
	check("Head Start: a bar on the screen counts the head start down", snap.wakeBar ~= nil, tostring(snap.wakeBar))
	check("Extra Spark: three sparks for this present instead of two, in the rules and on the screen", p.sparks == config.MAGIC_PER_PRESENT + 1 and snap.sparksAttr == config.MAGIC_PER_PRESENT + 1, tostring(snap.sparksAttr))
	do
		local tokens = (snap.screen or {}).sparks or {}
		check("sparks: carrying a present, the screen shows them as tokens: three, all bright", tokens.shown == true and tokens.max == config.MAGIC_PER_PRESENT + 1 and tokens.left == config.MAGIC_PER_PRESENT + 1, string.format("shown %s, %s of %s", tostring(tokens.shown), tostring(tokens.left), tostring(tokens.max)))
	end
	check("Lucky Shield: a bubble is round the player while it is ready", snap.bubble == true and p.shield == 1)
	local breaksBefore = snap.shieldBreaks or 0

	-- stand and let the reindeer come: the shield takes the catch. Then run.
	waitFor(function()
		return p.shield == 0 or p.gift == nil
	end, 40)
	run = walking(nil, { level = 1, home = true, dodge = true, radius = 0.5, timeout = 70, untilTrue = function()
		return p.secured or not p.gift
	end })
	snap = snapshot(P) or {}
	local dizzy = deerPace(1, 0.9)
	check("Lucky Shield: the reindeer reached the player, and the present and every heart are still there", p.gift ~= nil and p.shield == 0 and p.lives == config.LIVES, string.format("%d hearts, present %s", p.lives, tostring(p.gift ~= nil)))
	check("Lucky Shield: the bubble bursts on the player's screen, and it cost one spark", (snap.shieldBreaks or 0) == breaksBefore + 1 and snap.bubble == false and p.sparks == config.MAGIC_PER_PRESENT, string.format("bursts %s, bubble %s, sparks %s", tostring(snap.shieldBreaks), tostring(snap.bubble), tostring(p.sparks)))
	check(string.format("Lucky Shield: the reindeer stands dizzy (%.1f studs a second), and the player's device shows it so", dizzy), dizzy < 1 and snap.deerSeen ~= nil and snap.deerSeen.doing == "recover", snap.deerSeen and tostring(snap.deerSeen.doing))

	-- 6. Swift, Snow Flurry, Decoy: on the run home -------------------------------------------------
	local swiftCarry, _, swiftRule = pace(1.2)
	snap = snapshot(P) or {}
	local swiftStep = config.POWERS.Swift.levels[swiftTop].speed
	check(string.format("Swift (all %d): carrying, %.1f studs a second on a straight run (the rules: %d + %.2f)", swiftTop, swiftCarry, config.BASE_SPEED, swiftStep), near(swiftRule, config.BASE_SPEED + swiftStep, 0.1) and near(swiftCarry, config.BASE_SPEED + swiftStep, 0.7), swiftCarry)
	check("Swift: a streak at the player's heels shows it on their own screen", snap.fx == "swift", tostring(snap.fx))
	info(string.format("Swift: one toy adds %.2f to a carrier's %d (%.0f%%): too little to see in the running itself; the streak and the AUTO chip are what show it", config.POWERS.Swift.levels[1].speed, config.BASE_SPEED, config.POWERS.Swift.levels[1].speed / config.BASE_SPEED * 100))

	-- the reindeer is up again and after the player
	waitFor(function()
		return deer.mode == "chase" or not p.gift or p.secured
	end, 8)
	task.wait(0.3)
	local chasing = deerPace(1, 0.7)
	local freezeAt = os.clock()
	local frozen = pressPower(P, "Freeze")
	said.Freeze = frozen.toast
	local slowed = deerPace(1, 1.2)
	snap = snapshot(P) or {}
	local freezeStats = config.POWERS.Freeze.levels[1]
	check(string.format("Snow Flurry: the reindeer drops from %.1f to %.1f studs a second (the rules: to %.0f%%)", chasing, slowed, freezeStats.factor * 100), frozen.before == "ready" and chasing > 4 and slowed < chasing * (freezeStats.factor + 0.2), slowed)
	check("Snow Flurry: snow swirls round the reindeer on the player's device, and the button shows it working", snap.deerSeen ~= nil and snap.deerSeen.slowed == true and snap.deerSeen.flurry == true and (frozen.state == "active" or frozen.state == "resting"), snap.deerSeen and (tostring(snap.deerSeen.slowed) .. "/" .. tostring(snap.deerSeen.flurry) .. " " .. tostring(frozen.state)) or "no reindeer on the device")
	local flurryLasted = nil
	while os.clock() - freezeAt < freezeStats.seconds + 3 do
		local s = snapshot(P) or {}
		if s.deerSeen and s.deerSeen.slowed == false then
			flurryLasted = os.clock() - freezeAt
			break
		end
		task.wait(0.15)
	end
	check(string.format("Snow Flurry: on the player's device it lasted %.1f seconds (the rules: %.1f), and it used a spark", flurryLasted or -1, freezeStats.seconds), near(flurryLasted, freezeStats.seconds, 0.7) and p.sparks == config.MAGIC_PER_PRESENT - 1, tostring(p.sparks))

	local stillRunning = p.gift ~= nil and not p.secured
	check("still out in the territory with the present, for the decoy", stillRunning, string.format("present %s, safe %s", tostring(p.gift ~= nil), tostring(p.secured)))
	if stillRunning then
		local lx0, lz0 = region.toLocal(p.x, p.z)
		local startAway = hypot(deer.x - lx0, deer.z - lz0)
		local decoyed = pressPower(P, "Decoy")
		said.Decoy = decoyed.toast
		local spot = p.decoy
		snap = snapshot(P) or {}
		check("Decoy: a decoy stands where the player was, and the player's device shows it", spot ~= nil and snap.decoySeen ~= nil and hypot(snap.decoySeen.x - spot.wx, snap.decoySeen.z - spot.wz) < 3 and (decoyed.state == "active" or decoyed.state == "resting"), snap.decoySeen and string.format("seen at %.0f, %.0f", snap.decoySeen.x, snap.decoySeen.z) or "no decoy on the device")
		local toDecoy = startAway
		local decoySeconds = config.POWERS.Decoy.levels[1].seconds
		local watched = os.clock()
		while spot ~= nil and p.decoy == spot and os.clock() - watched < decoySeconds + 1 do
			toDecoy = math.min(toDecoy, hypot(deer.x - spot.x, deer.z - spot.z))
			task.wait(0.1)
		end
		local lx, lz = region.toLocal(p.x, p.z)
		local toPlayer = hypot(deer.x - lx, deer.z - lz)
		check(string.format("Decoy: the reindeer goes for the decoy (from %.0f studs to %.0f from it) while the player gets %.0f studs clear", startAway, toDecoy, toPlayer), spot ~= nil and (toDecoy < startAway - 3 or toDecoy <= config.DECOY_POP_RADIUS + 1) and toPlayer > toDecoy, toDecoy)
		check("Decoy: it used the last spark", p.sparks == 0, tostring(p.sparks))
		do
			task.wait(0.4)
			local s2 = snapshot(P) or {}
			local tokens = (s2.screen or {}).sparks or {}
			local why = (s2.screen or {}).powerWhy or {}
			check("sparks: the tokens have emptied one by one (none bright now), and a button that is not resting says NO SPARKS", tokens.shown == true and tokens.left == 0 and (p.gift == nil or p.secured or why.Freeze == "nosparks" or (s2.powerStates or {}).Freeze == "resting"), string.format("left %s, Snow Flurry %s/%s", tostring(tokens.left), tostring((s2.powerStates or {}).Freeze), tostring(why.Freeze)))
		end
		task.wait(0.5)
		snap = snapshot(P) or {}
		check("Decoy: and is gone from the world afterwards", p.decoy == nil and snap.decoySeen == nil)
	end

	-- no sparks left: the next button says so
	if p.gift and not p.secured then
		give("Zoom")
		task.wait(0.5)
		local refused = pressPower(P, "Zoom")
		local whyZoom = denied()
		snap = snapshot(P) or {}
		check("reasons: with no sparks left for this present a button is refused, and the screen says so: on the button (before it is pressed, too) and in words", whyZoom == "NoSparks" and has(snap.toast, "sparks") and refused.before == "unavailable" and refused.why == "nosparks" and has(refused.whyText, "SPARKS"), tostring(whyZoom) .. " / " .. tostring(snap.toast) .. " / " .. tostring(refused.before) .. " " .. tostring(refused.whyText))
	else
		check("reasons: with no sparks left for this present a button is refused (not reached: the player was home first)", false)
	end

	waitFor(function()
		return not run.going
	end, 75)
	settled(P)
	check("home with the present", p.gift ~= nil and p.secured == true, string.format("present %s", tostring(p.gift ~= nil)))
	task.wait(0.8)
	check("opened it where the player stood: level two", Driver.openPresent(P) == true and p.level == 2)
	task.wait(1.0)
	Driver.ask(P, "panel", { name = "close" })

	-- 7. Zoom and Dash, with empty hands, on the way to the next reindeer ------------------------
	if core:powerLevel(p, "Zoom") == 0 then
		give("Zoom")
	end
	if core:powerLevel(p, "Dash") == 0 then
		give("Dash")
	end
	give("Lullaby")
	waitFor(function()
		return (core.clock or 0) >= (p.cooldowns.Zoom or 0) and (core.clock or 0) >= (p.cooldowns.Dash or 0)
	end, 25)
	task.wait(0.8)
	local zoomStats = config.POWERS.Zoom.levels[core:powerLevel(p, "Zoom")]
	local dashStats = config.POWERS.Dash.levels[core:powerLevel(p, "Dash")]
	-- a long walk round the village's ring road, to the way in that is furthest off
	local from = Driver.here(P)
	local farDoor, farAway = nil, -1
	for _, other in ipairs(layout.regions) do
		local door = other.toWorld(0, 0, 9)
		if from and hypot(door.x - from.x, door.z - from.z) > farAway then
			farDoor, farAway = { x = door.x, z = door.z }, hypot(door.x - from.x, door.z - from.z)
		end
	end
	walk = walking(farDoor, { radius = 3, timeout = 120 })
	task.wait(1.4)
	local beforeZoom = pace(0.8)
	local ownBefore = Driver.ask(P, "motion", { seconds = 0.8 }) or {}
	if (ownBefore.mean or 0) > 1 then
		beforeZoom = ownBefore.mean -- (as the player's own device moved it)
	end
	local before = snapshot(P) or {}
	local sparksBefore = p.sparks
	local zoomWatch = watchRun(zoomStats.seconds + 1.4)
	local zoomAt = os.clock()
	local zoomed = pressPower(P, "Zoom")
	said.Zoom = zoomed.toast
	snap = snapshot(P) or {}
	waitFor(function()
		return zoomWatch.done
	end, zoomStats.seconds + 4)
	local zoomSeen, zoomPeak = fast(zoomWatch, beforeZoom + zoomStats.speed * 0.5)
	own = Driver.ask(P, "motion", { seconds = os.clock() - zoomAt + 0.3, above = beforeZoom + zoomStats.speed * 0.5 }) or {}
	local zoomFast = own.fast or 0
	if (own.peak or 0) > 1 then
		zoomPeak = own.peak
	end
	info(string.format("Zoom: on the player's own device the character ran faster for %.2f seconds, %.1f studs a second at its fastest; as the server saw it, %.1f seconds", zoomFast, own.peak or 0, zoomSeen))
	check(string.format("Zoom: the character goes from %.1f to %.1f studs a second (the rules: +%d)", beforeZoom, zoomPeak, zoomStats.speed), zoomed.before == "ready" and near(zoomPeak, beforeZoom + zoomStats.speed, zoomStats.speed * 0.4), zoomPeak)
	check(string.format("Zoom: it ran faster for %.1f seconds (the rules: %.1f)", zoomFast, zoomStats.seconds), near(zoomFast, zoomStats.seconds, 0.6), zoomFast)
	check("Zoom: the button lights up at once (ON!), and the player's own view shows the rush (a wider view and a gold streak)", zoomed.state == "active" and zoomed.caption ~= nil and (zoomed.uses or 0) == 1 and (snap.fov or 0) > (before.fov or 0) + 3 and snap.fx == "boost", string.format("%s, view %s -> %s, streak %s", tostring(zoomed.state), tostring(before.fov), tostring(snap.fov), tostring(snap.fx)))
	check("Zoom: with empty hands it costs no spark", p.sparks == sparksBefore, tostring(p.sparks))
	snap = snapshot(P) or {}
	check("Zoom: afterwards the button rests", snap.powerStates ~= nil and snap.powerStates.Zoom == "resting", tostring(snap.powerStates and snap.powerStates.Zoom))

	-- Dash: a third of a second, so the character is watched right through the press
	local walkingPace = pace(0.6)
	check("still walking the ring road, for the dash", walk.going and walkingPace > 8, string.format("%s, %.1f studs a second", tostring(walk.result), walkingPace))
	local dashWatch = watchRun(1.2)
	local dashAt = os.clock()
	local dashed = pressPower(P, "Dash")
	said.Dash = dashed.toast
	waitFor(function()
		return dashWatch.done
	end, 4)
	-- As the server saw it (late and in lumps: a rough reading) ...
	local dashSeen, dashSeenPeak, dashSeenCovered = fast(dashWatch, walkingPace + dashStats.speed * 0.3)
	-- ... and as the player's own device moved the character, step by step: the
	-- ground covered over the whole burst, its fastest tenth of a second, the
	-- fastest the physics engine ever had it, and the walk speed the server had set.
	own = Driver.ask(P, "motion", { seconds = os.clock() - dashAt + 0.2, above = walkingPace + dashStats.speed * 0.3 }) or {}
	local dashFast, dashPeak, dashCovered = own.fast or 0, own.peak or 0, own.covered or 0
	local burstSpeed = dashFast > 0.05 and (own.fastCovered or 0) / dashFast or 0
	local usual = walkingPace * (own.seconds or 1.2)
	info(string.format("Dash: on the player's own device the burst was %.1f studs in %.2f seconds (%.1f studs a second over the whole burst), %.1f at its fastest tenth of a second, %.1f as the physics engine had it at its fastest, %.1f in its fastest single frame; the server had set a walk speed of %.0f. As the server saw it: %.0f at the fastest for %.2f seconds, %.0f studs", own.fastCovered or 0, dashFast, burstSpeed, dashPeak, own.peakVelocity or 0, own.peakFrame or 0, own.walkSpeedMax or 0, dashSeenPeak, dashSeen, dashSeenCovered))
	check(string.format("Dash: a burst of %.0f studs a second for %.2f seconds (walking: %.0f; the rules: +%d for %.2f s)", dashPeak, dashFast, walkingPace, dashStats.speed, dashStats.seconds), dashed.before == "ready" and dashPeak > walkingPace + dashStats.speed * 0.4 and near(dashFast, dashStats.seconds, 0.3), dashPeak)
	-- (a tenth of a second measured over six frames can be a frame's worth out: 8%)
	check(string.format("Dash: the character never goes faster than the speed the server set (%.1f on the device at its fastest, %.1f over the whole burst; set: %.0f)", math.max(dashPeak, own.peakVelocity or 0), burstSpeed, own.walkSpeedMax or 0), (own.walkSpeedMax or 0) > 0 and (own.peakVelocity or 0) <= own.walkSpeedMax * 1.03 + 0.5 and dashPeak <= own.walkSpeedMax * 1.08 + 0.5 and burstSpeed <= own.walkSpeedMax * 1.03 + 0.5, string.format("velocity %.1f, tenth %.1f, burst %.1f, set %.1f", own.peakVelocity or 0, dashPeak, burstSpeed, own.walkSpeedMax or 0))
	check(string.format("Dash: %.0f studs covered in %.1f seconds where walking covers %.0f", dashCovered, own.seconds or 0, usual), dashCovered > usual + dashStats.speed * dashStats.seconds * 0.3, dashCovered) -- (0.3: the walking pace it is compared with is itself a measurement)
	check("Dash: its button rests afterwards", dashed.state == "resting" or dashed.state == "active", tostring(dashed.state))

	-- the rest: the number on the button, and when it is ready again
	local again = pressPower(P, "Zoom")
	local whyResting = denied()
	local toastResting = again.toast
	local left = zoomStats.cooldown - (os.clock() - zoomAt)
	check("reasons: a resting button pressed again is refused, and the screen says it is resting", whyResting == "PowerResting" and has(toastResting, "resting"), tostring(whyResting) .. " / " .. tostring(toastResting))
	local shownSeconds = tonumber(string.match(tostring(again.count), "^(%d+)s$"))
	check(string.format("Zoom: the resting button counts the seconds down beside a bar that fills (it says '%s' with about %.0f to go)", tostring(again.count), left), again.resting == true and shownSeconds ~= nil and near(shownSeconds, left, 2), tostring(again.count))
	local rested = readyAfter("Zoom", zoomAt, zoomStats.cooldown)
	check(string.format("Zoom: the button is ready again %.1f seconds after the press (the rules: %d)", rested or -1, zoomStats.cooldown), near(rested, zoomStats.cooldown, 1.5), tostring(rested))
	waitFor(function()
		return not walk.going
	end, 120)

	-- 8. Lullaby: the reindeer of level two, sung back to sleep ---------------------------------------
	local deer2 = core.deer[2]
	index = Driver.pickGift(P, "green")
	got = index and Driver.fetchGift(P, index)
	check("Lullaby: took a present on level two", got == true)
	run = walking(nil, { level = 2, home = true, dodge = true, radius = 0.5, timeout = 80, untilTrue = function()
		return p.secured or not p.gift
	end })
	waitFor(function()
		return (deer2.mode ~= "sleep" and deer2.mode ~= "waking" and deer2.known[p.id]) or not p.gift or p.secured
	end, 10)
	task.wait(0.5)
	local awakeMode = deer2.mode
	local awake = deerPace(2, 0.5)
	local sungAt = os.clock()
	local sung = pressPower(P, "Lullaby")
	said.Lullaby = sung.toast
	do
		local words, allSaid = {}, true
		for _, name in ipairs({ "Zoom", "Dash", "Freeze", "Decoy", "Lullaby" }) do
			table.insert(words, name .. " '" .. tostring(said[name]) .. "'")
			allSaid = allSaid and type(said[name]) == "string" and #said[name] > 0
		end
		check("in words: every button power says what it is doing on the screen the moment it is pressed (" .. table.concat(words, ", ") .. ")", allSaid, table.concat(words, ", "))
	end
	local asleep = deerPace(2, 1.5)
	snap = snapshot(P) or {}
	local lullaby = config.POWERS.Lullaby.levels[1].seconds * (config.LEVELS[2].magic or 1)
	check(string.format("Lullaby: the reindeer after the player (%s, %.1f studs a second) stops (%.1f)", tostring(awakeMode), awake, asleep), sung.before == "ready" and awakeMode ~= "sleep" and asleep < 1, asleep)
	check("Lullaby: the player's device shows it asleep again, and the button shows it working", snap.deerSeen ~= nil and snap.deerSeen.doing == "doze" and (sung.state == "active" or sung.state == "resting"), snap.deerSeen and tostring(snap.deerSeen.doing))
	local limit = os.clock() + 8
	while deer2.mode == "doze" and os.clock() < limit do
		task.wait()
	end
	local slept = os.clock() - sungAt
	check(string.format("Lullaby: it slept for %.1f seconds (the rules: %.1f), then woke and came on again", slept, lullaby), near(slept, lullaby, 0.6) and deer2.mode ~= "doze", tostring(deer2.mode))
	waitFor(function()
		return not run.going
	end, 85)
	settled(P)
	local home = p.gift ~= nil and p.secured == true
	info(string.format("Lullaby: the run home on level two %s", home and "was made" or "ended in a catch"))
	if home then
		task.wait(0.8)
		check("the second present opens too: level three", Driver.openPresent(P) == true and p.level == 3)
	end

	-- Health ---------------------------------------------------------------------------------------------
	watch.running = false
	check("movement: with Zoom, Dash, Swift and Trail Boots all used, the server's two movement checks never judged the honest player too fast", core.tooFast.budget == 0 and core.tooFast.pace == 0, string.format("teleport check %d, pace check %d", core.tooFast.budget, core.tooFast.pace))
	check(string.format("rules: nothing was ever duplicated, skipped or over its cap (looked %d times)", watch.looks), watch.problem == nil, watch.problem)
	snap = snapshot(P) or {}
	check("client: no script errors during the whole session", snap.errors ~= nil and #snap.errors == 0, snap.errors and table.concat(snap.errors, " | "))
	local problems = Hooks.problems or {}
	check("server: no errors or warnings were logged during the session", #problems == 0, #problems)
	Driver.reportNoise()
	if health.beats > 0 then
		info(string.format("server: %.0f updates per second on average over %.0fs; %d slower than 100 ms", health.beats / health.time, health.time, health.slow))
	end
	if args.lingerSeconds then
		task.wait(args.lingerSeconds)
	end
end

return PowerSession
