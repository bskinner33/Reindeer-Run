--[[
	Reindeer Run - Beacon, the last level, met in a real session
	(real Roblox runtime: one server, one client, AI racers off).

	Started by `python tools/studio_test.py boss`. The rules of his light, his
	mark and his charge are rule tests (`unit --only "Beacon"`). This session
	checks what a rule test cannot: that the server's decisions reach the world
	and the player's own device - the patch of light on the ground, the spot
	light on his brow, the warnings, the star over a marked racer - and that a
	real character can stand in the light, be found, lose nothing by it, and
	then be caught by the charge it did not step out of. After that it tries,
	a few times, to bring one of his presents home for real, and says how that
	went: finishing his level ends the race.

	It gets to his level with the owner's review tools (a Studio-only shortcut:
	see ReviewSession), so that the eight levels before it need not be played.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local Driver = require(script.Parent:WaitForChild("Driver"))
local Hooks = require(script.Parent:WaitForChild("Hooks"))

local check, info, waitFor = Driver.check, Driver.info, Driver.waitFor
local snapshot, record, rootOf = Driver.snapshot, Driver.record, Driver.rootOf
local walkTo, settled = Driver.walkTo, Driver.settled

local BossSession = {}

function BossSession.main(args)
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
	local last = #config.LEVELS
	local cfg = config.LEVELS[last]
	local region = layout.regions[last]
	local deer = core.deer[last]

	local function review(word, number)
		return Driver.ask(P, "review", { word = word, number = number }, 6) or {}
	end
	local function toLastLevel()
		for _ = 1, 4 do
			review("Level", last)
			if waitFor(function()
				return core.phase == "Racing" and p.racing and p.level == last and not p.pending
			end, 6) then
				break
			end
		end
		task.wait(0.8)
		return p.level == last
	end

	-- 1. The level itself --------------------------------------------------------------------------
	check(string.format("levels: there are nine, and the last is %s, the boss", cfg.name), last == 9 and cfg.boss == true and cfg.beam ~= nil and cfg.charge ~= nil and cfg.charge.marked == true, last)
	if not check("review tools: the player is put at the way in to the last level", toLastLevel(), string.format("level %s, phase %s", tostring(p.level), tostring(core.phase))) then
		return
	end
	local lights, lamps = CollectionService:GetTagged("ReindeerRunBeamLight"), CollectionService:GetTagged("ReindeerRunSearchlight")
	check("world: his light has a patch on the ground and a lamp on his brow, both dark while he sleeps", #lights == 2 and #lamps == 1 and lights[1].Transparency == 1 and lights[2].Transparency == 1 and lamps[1].Enabled == false, string.format("%d patches, %d lamps", #lights, #lamps))
	check("world: he is asleep", deer.mode == "sleep", deer.mode)
	local snap

	-- 2. Stand in the open with one of his presents: the light, the mark, the charge ------------------
	-- (for this part only he walks slowly, so that his light finds the player before he
	-- does: a player who stands still beside his bed is simply caught. His light, his mark
	-- and his charge are as in the game. Part 3 is at his real speed.)
	local realSpeed, realGallop = cfg.speed, cfg.gallop
	cfg.speed, cfg.gallop = 4, 4
	local index = Driver.pickGift(P, "green")
	local got = index and Driver.fetchGift(P, index)
	if not check("took one of his green presents", got == true, tostring(got)) then
		return
	end
	local lives = p.lives
	local sawWind, sawBeam, patchLit, lampLit, dangerWind, dangerBeam = false, false, false, false, false, false
	local markedAt, livesWhenMarked, markAttr, starSeen, markWords = nil, nil, 0, false, nil
	local windupAt, laneSeen, chargeSeen = nil, false, false
	local began = os.clock()
	local windBegan, beamBegan, beamEnded = nil, nil, nil
	while os.clock() - began < 40 and p.lives == lives and p.gift do
		local mode = deer.mode
		if mode == "beamwind" then
			sawWind = true
			windBegan = windBegan or os.clock()
			dangerWind = dangerWind or P:GetAttribute("RRDanger") == "beamwind"
		elseif mode == "beam" then
			sawBeam = true
			beamBegan = beamBegan or os.clock()
			patchLit = patchLit or (lights[1].Transparency < 0.8 and lights[2].Transparency < 0.8)
			lampLit = lampLit or lamps[1].Enabled == true
			dangerBeam = dangerBeam or P:GetAttribute("RRDanger") == "beam"
		elseif beamBegan and not beamEnded then
			beamEnded = os.clock()
		end
		if p.markUntil and not markedAt then
			markedAt = os.clock()
			livesWhenMarked = p.lives
			task.wait(0.35)
			markAttr = P:GetAttribute("RRMarkUntil") or 0
			local s = snapshot(P) or {}
			starSeen = s.boss ~= nil and s.boss.star == true
			markWords = s.boss and s.boss.words or nil
		end
		if mode == "windup" and markedAt then
			windupAt = windupAt or os.clock()
			local lane = Driver.world.regions[last].lane
			laneSeen = laneSeen or lane.Transparency < 1
		elseif mode == "charge" then
			chargeSeen = true
		end
		task.wait(0.05)
	end
	check("Starlight Search: he stops and his antlers brighten before the light moves, and the player's screen is warned", sawWind and dangerWind, string.format("seen %s, warned %s", tostring(sawWind), tostring(dangerWind)))
	check("Starlight Search: then the light sweeps - the patch on the ground and the lamp on his brow are lit, and the screen says so", sawBeam and patchLit and lampLit and dangerBeam, string.format("sweep %s, patch %s, lamp %s, warned %s", tostring(sawBeam), tostring(patchLit), tostring(lampLit), tostring(dangerBeam)))
	if windBegan and beamBegan then
		info(string.format("Starlight Search: the warning lasted %.1f seconds (the rules: %.1f); the light found the player %.1f seconds into its sweep (a whole sweep takes %.1f)", beamBegan - windBegan, cfg.beam.windup, (markedAt or beamEnded or os.clock()) - beamBegan, cfg.beam.seconds))
	end
	check("Star Mark: standing in the open, the player was found - and it cost no heart and no present", markedAt ~= nil and livesWhenMarked == lives, tostring(livesWhenMarked))
	check("Star Mark: the player's device is told until when, and shows a star over the marked racer", markAttr > 0 and starSeen, string.format("until %s, star %s", tostring(markAttr), tostring(starSeen)))
	if markWords then
		info("Star Mark: the screen said '" .. tostring(markWords) .. "'")
	end
	check("Northern Lights Charge: announced with a lane of light after the mark, then the charge", windupAt ~= nil and laneSeen and chargeSeen, string.format("announced %s, lane %s, charge %s", tostring(windupAt ~= nil), tostring(laneSeen), tostring(chargeSeen)))
	if windupAt and markedAt then
		info(string.format("Northern Lights Charge: announced %.1f seconds after the mark (the warning itself is %.2f seconds)", windupAt - markedAt, cfg.charge.windup))
	end
	check("Northern Lights Charge: standing in the lane is what costs the heart", p.lives == lives - 1 and p.gift == nil, string.format("hearts %d of %d", p.lives, lives))
	cfg.speed, cfg.gallop = realSpeed, realGallop
	waitFor(function()
		return not p.pending
	end, 8)
	task.wait(1)
	check("afterwards the light is out and the mark is gone", lights[1].Transparency == 1 and (P:GetAttribute("RRMarkUntil") or 0) == 0, tostring(P:GetAttribute("RRMarkUntil")))

	-- 3. Now for real: bring one of his presents home ------------------------------------------------
	local tries, home = 0, false
	local caughtHow = {}
	for attempt = 1, 4 do
		if core.phase ~= "Racing" then
			break
		end
		review("Refill") -- (hearts back, so that a time-out does not eat the test's time; no toys are given)
		if p.level ~= last and not toLastLevel() then
			break
		end
		waitFor(function()
			return deer.mode == "sleep" and not p.pending
		end, 25)
		local pick = Driver.pickGift(P, "green")
		if pick and Driver.fetchGift(P, pick) then
			tries = attempt
			walkTo(P, nil, { level = last, home = true, radius = 0.5, timeout = 90, dodge = true, untilTrue = function()
				return p.secured or not p.gift
			end })
			if p.secured then
				home = true
				Driver.openPresent(P)
				break
			end
			table.insert(caughtHow, tostring(p.lastCatchCause or "?") .. "/" .. tostring(p.lastCatchInfo and p.lastCatchInfo.how or "?"))
			waitFor(function()
				return not p.pending
			end, 8)
		end
	end
	info(string.format("a present of his brought home with no toys, by a test player that dodges lanes but does not use cover: %s after %d tries%s", home and "yes" or "no", tries, #caughtHow > 0 and (" (caught: " .. table.concat(caughtHow, ", ") .. ")") or ""))
	if home then
		waitFor(function()
			return core.phase == "Results"
		end, 10)
		check("finishing his level ends the race: the player has beaten all nine", core.phase == "Results" and core.winnerId == P.UserId, tostring(core.phase))
		-- the finale, which an ordinary level does not have
		local said = nil
		waitFor(function()
			local s = snapshot(P)
			if s and s.boss then
				snap = s
				said = said or ((s.boss.words and string.find(s.boss.words, "IS BEATEN", 1, true)) and s.boss.words or nil)
			end
			return said ~= nil and snap.boss.lights > 0 and snap.boss.crown == true
		end, 8)
		local finale = snap and snap.boss or {}
		check(string.format("finale: every screen is told that %s is beaten, the northern lights come out over the village, and a champion's star stands over the winner", cfg.name), said ~= nil and (finale.lights or 0) >= 3 and finale.crown == true, string.format("words %s, lights %s, star %s", tostring(said), tostring(finale.lights), tostring(finale.crown)))
		if said then
			info("finale: the screen said '" .. string.gsub(said, "\n", " / ") .. "' and the star '" .. tostring(finale.crownWords) .. "'")
		end
	end
	check("movement: the server's two movement checks never judged the honest player too fast", core.tooFast.budget == 0 and core.tooFast.pace == 0, string.format("%d/%d", core.tooFast.budget, core.tooFast.pace))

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

return BossSession
