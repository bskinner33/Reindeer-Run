--[[
	Reindeer Run - the owner's review tools, tried in a real session
	(real Roblox runtime: one server, one client, AI racers off so that every
	reindeer is asleep and every present is out when the player arrives).

	Started by `python tools/studio_test.py review`. The review tools
	(src/server/Review, src/client/Review) are a Studio-only shortcut for
	looking at every territory and every magic toy without playing a whole
	race. This session checks that they do what the panel says, that they
	are switched on only where they should be, and that rubbish sent to them
	changes nothing.

	That the file for playing and publishing does not contain them at all is
	checked by the build and by the `release` suite, not here.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Driver = require(script.Parent:WaitForChild("Driver"))
local Nav = require(ReplicatedStorage:WaitForChild("ReindeerRun"):WaitForChild("Nav"))
local Hooks = require(script.Parent:WaitForChild("Hooks"))

local check, info, waitFor = Driver.check, Driver.info, Driver.waitFor
local snapshot, record, rootOf = Driver.snapshot, Driver.record, Driver.rootOf
local walkTo, settled, pressPower = Driver.walkTo, Driver.settled, Driver.pressPower

local ReviewSession = {}

function ReviewSession.main(args)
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

	local function review(word, number)
		return Driver.ask(P, "review", { word = word, number = number }, 6) or {}
	end

	-- 1. Where the tools may be on ----------------------------------------------------------
	local folder = script.Parent.Parent:FindFirstChild("Review")
	local ReviewTools = folder and require(folder:WaitForChild("ReviewTools"))
	if not check("tools: the review module is in this test file", ReviewTools ~= nil) then
		return
	end
	check("gate: never outside Studio", ReviewTools.allowed(false, 0, nil) == false)
	check("gate: never in a published place, even inside Studio", ReviewTools.allowed(true, 12345, nil) == false)
	check("gate: off in an automated test that did not ask for them", ReviewTools.allowed(true, 0, { reindeerRunTest = true }) == false)
	check("gate: on in Studio, in a local file, for a person's own session", ReviewTools.allowed(true, 0, nil) == true and ReviewTools.allowed(true, 0, { review = true }) == true)
	check("tools: they are on in this session", ReplicatedStorage:FindFirstChild(ReviewTools.REMOTE_NAME) ~= nil)
	local snap = snapshot(P) or {}
	local panel = snap.review or {}
	local wanted = { "Refill", "Toys" }
	for level in ipairs(config.LEVELS) do
		table.insert(wanted, "Level" .. level)
	end
	local missing = {}
	for _, name in ipairs(wanted) do
		if not (panel.buttons and panel.buttons[name]) then
			table.insert(missing, name)
		end
	end
	check("panel: on the player's screen, with a button for every level (the last one marked as the final boss), ALL MAGIC TOYS and REFILL", panel.shown == true and #missing == 0, "missing: " .. table.concat(missing, ", "))
	check("panel: it says that it is for Studio only", type(panel.where) == "string" and string.find(panel.where, "Studio only", 1, true) ~= nil, tostring(panel.where))

	-- 2. At headquarters: a press starts a race ----------------------------------------------
	check("headquarters: no race yet", core.phase ~= "Racing", tostring(core.phase))
	review("Level", 3)
	waitFor(function()
		return core.phase == "Racing"
	end, (config.READY_COUNTDOWN_SECONDS or 5) + 12)
	check("headquarters: pressing a panel button before a race starts one, as READY TO RACE would", core.phase == "Racing" and p.racing == true, tostring(core.phase))
	settled(P)
	task.wait(1)

	-- 3. Every level ------------------------------------------------------------------------------
	local hearts = p.lives
	for level, levelInfo in ipairs(config.LEVELS) do
		local region = layout.regions[level]
		review("Level", level)
		waitFor(function()
			return p.level == level and not p.pending
		end, 8)
		task.wait(0.6)
		local at = Driver.here(P)
		local lx, lz = 0, 0
		if at then
			lx, lz = region.toLocal(at.x, at.z)
		end
		check(string.format("level %d (%s): the player is put at the way in, at that level", level, levelInfo.name), p.level == level and p.completed == level - 1 and at ~= nil and math.abs(lz - 9) < 10 and math.abs(lx) < 20, string.format("level %s, %.0f across and %.0f out", tostring(p.level), lx, lz))
		local fx, fz = Nav.nearestFree(region.nav, "player", 0, -28, 6)
		local walked = walkTo(P, region.toWorld(fx or 0, 0, fz or -28), { level = level, radius = 4, timeout = 25 })
		at = Driver.here(P)
		if at then
			lx, lz = region.toLocal(at.x, at.z)
		end
		local out = 0
		for _, gift in ipairs(core.gifts[level]) do
			if gift.out and gift.owner == nil then
				out = out + 1
			end
		end
		local total = 0
		for _, count in pairs(config.GIFTS_OUT) do
			total = total + count
		end
		check(string.format("level %d (%s): walking in works - the territory is there, its reindeer asleep, %d presents out", level, levelInfo.name, out), walked == "arrived" and lz < -12 and core.deer[level].mode == "sleep" and out == total, string.format("walk %s, %.0f out, reindeer %s, %d presents", tostring(walked), lz, tostring(core.deer[level].mode), out))
	end
	check("levels: jumping about cost no heart and tripped neither movement check", p.lives == hearts and core.tooFast.budget == 0 and core.tooFast.pace == 0, string.format("%d hearts, teleport check %d, pace check %d", p.lives, core.tooFast.budget, core.tooFast.pace))

	-- 4. Rubbish changes nothing --------------------------------------------------------------------
	local before = p.level
	review("Level", 99)
	review("Level", 0)
	review("Level", 2.5)
	review("Level", "seven")
	review("Nope", 1)
	review(string.rep("A", 5000), 1)
	review(42, 1)
	task.wait(0.5)
	check("rubbish: a level that does not exist, a word it does not know, a huge word and a number for a word change nothing", p.level == before and not p.pending, tostring(p.level))

	-- 5. Every magic toy ------------------------------------------------------------------------------
	review("Toys")
	task.wait(0.8)
	local short = {}
	for _, name in ipairs(config.POWER_ORDER) do
		if name ~= "Heart" and core:powerLevel(p, name) ~= #config.POWERS[name].levels then
			table.insert(short, name)
		end
	end
	check("toys: ALL MAGIC TOYS gives every power at full strength", #short == 0, table.concat(short, ", "))
	snap = snapshot(P) or {}
	local buttons = snap.powerButtons or ""
	local chips = snap.autoChips or {}
	local need = {}
	for _, name in ipairs({ "Zoom", "Dash", "Decoy", "Freeze", "Lullaby" }) do
		if not string.find(buttons, name, 1, true) then
			table.insert(need, name)
		end
	end
	for _, name in ipairs({ "Shield", "Swift", "HeadStart", "Trail", "Spark" }) do
		if chips[name] == nil then
			table.insert(need, name)
		end
	end
	check("toys: the screen shows all five buttons and all five automatic powers", #need == 0, "missing: " .. table.concat(need, ", ") .. " (buttons: " .. tostring(buttons) .. ")")
	local zoomed = pressPower(P, "Zoom")
	check("toys: a button works straight away (Zoom)", zoomed.before == "ready" and (zoomed.state == "active" or zoomed.state == "resting"), tostring(zoomed.before) .. " -> " .. tostring(zoomed.state))
	task.wait(3.2)
	snap = snapshot(P) or {}
	local resting = snap.powerStates and snap.powerStates.Zoom
	review("Refill")
	local readyAgain = waitFor(function()
		local s = snapshot(P) or {}
		return s.powerStates and s.powerStates.Zoom == "ready"
	end, 5)
	check("refill: a resting button is ready again at once", resting == "resting" and readyAgain == true, tostring(resting))

	-- 6. The last level, and the winner's celebration ---------------------------------------------------
	-- (staged for the test only: Dancer is slowed so that the test's walker gets home every time;
	-- the review tools themselves never change a reindeer)
	local last = #config.LEVELS
	config.LEVELS[last].speed = 4
	config.LEVELS[last].gallop = 4
	local won = false
	for _ = 1, 3 do
		if core.phase ~= "Racing" then
			break
		end
		review("Level", last)
		waitFor(function()
			return p.level == last and not p.pending
		end, 8)
		task.wait(0.6)
		local index = Driver.pickGift(P, "green")
		if index and Driver.fetchGift(P, index) then
			walkTo(P, nil, { level = last, home = true, radius = 0.5, timeout = 60, dodge = true, untilTrue = function()
				return p.secured or not p.gift
			end })
			if p.secured then
				Driver.openPresent(P)
			end
		end
		if core.phase == "Results" then
			won = true
			break
		end
		review("Refill")
		task.wait(1)
	end
	check("finish: from the last level, one present brought home is the winner's celebration", won and core.winnerId == P.UserId, string.format("phase %s, winner %s", tostring(core.phase), tostring(core.winnerId)))

	-- Health ---------------------------------------------------------------------------------------------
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

return ReviewSession
