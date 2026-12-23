--[[
	Reindeer Run - pictures for the game's page (real Roblox runtime).

	Started by `python tools/studio_test.py photo --shots --plain-avatars`. Not a
	test: it stages moments of the real game with four test clients (and the two
	AI racers that fill the other places on the start line) and holds
	each one long enough for tools/window_shots.py to photograph every client
	window. Each client is given a different camera, some with the screen display
	hidden and some with the game's title laid over the view.

	What is staged, so that nobody mistakes these for candid play:
	  * the players are test puppets dressed as plain figures
	  * Comet is made as fast as a carrier for the chase picture, so that she is
	    in the frame; in the game she is slower
	  * one puppet is moved to the last level to show the winner's fireworks
	  * the AI racers are kept waiting at the start line while the scenes with
	    Comet are set up, then let go and photographed playing by themselves
	Everything in view is drawn by the game itself.

	Every scene writes a line with the wall-clock time, so that pictures can be
	matched to scenes by their file times.

	Never part of the file built for playing and publishing.
]]

local Players = game:GetService("Players")

local Driver = require(script.Parent:WaitForChild("Driver"))
local info = Driver.info
local check = Driver.check
local waitFor = Driver.waitFor
local ask = Driver.ask
local record = Driver.record
local stop = Driver.stop
local walkTo = Driver.walkTo
local settled = Driver.settled
local goToRegion = Driver.goToRegion
local giftSpot = Driver.giftSpot
local fetchGift = Driver.fetchGift
local runHome = Driver.runHome
local openPresent = Driver.openPresent
local playLevel = Driver.playLevel

local PhotoSession = {}

local core, world, layout, config

local function v(x, y, z)
	return { x = x, y = y, z = z }
end

-- Where a reindeer is, in world coordinates.
local function deerWorld(level)
	local deer = core.deer[level]
	local at = layout.regions[level].toWorld(deer.x, 0, deer.z)
	return at.x, at.z
end

-- A camera that looks at a reindeer's den from the village side, a little to one side.
local function denCamera(level, distance, height, side)
	local dx, dz = deerWorld(level)
	local length = math.sqrt(dx * dx + dz * dz)
	local ux, uz = dx / length, dz / length -- from the tree out to the den
	local rx, rz = -uz, ux
	local eye = v(dx - ux * distance + rx * side, height, dz - uz * distance + rz * side)
	return { cam = "fixed", eye = eye, target = v(dx, 3, dz), fov = 50 }
end

local function with(base, extra)
	local out = {}
	for key, value in pairs(base) do
		out[key] = value
	end
	for key, value in pairs(extra) do
		out[key] = value
	end
	return out
end

function PhotoSession.main(args)
	core, world, layout, config = Driver.init()
	local wanted = args.players or 4
	waitFor(function()
		return #Players:GetPlayers() >= wanted
	end, 120)
	local players = Players:GetPlayers()
	table.sort(players, function(a, b)
		return a.Name < b.Name
	end)
	if not check(string.format("session: %d clients joined", wanted), #players == wanted, #players) then
		return
	end
	waitFor(function()
		for _, player in ipairs(players) do
			if not Driver.ready[player] then
				return false
			end
		end
		return true
	end, 40)
	local hold = args.hold or 7
	local started = os.clock()

	-- Give every client its camera and hold the moment.
	local function scene(name, setups, seconds)
		for i, player in ipairs(players) do
			local setup = setups[i] or setups[#setups]
			task.spawn(ask, player, "photo", setup, 5)
		end
		task.wait(0.8)
		info(string.format("SCENE %s from %d to %d (wall clock), %.0fs into the session", name, os.time(), os.time() + (seconds or hold), os.clock() - started))
		task.wait(seconds or hold)
	end
	local PLAIN = { hud = false, tags = false, logo = false }
	local PLAY = { cam = "free", hud = true, tags = true, logo = false }

	-- 1. Santa's Race Headquarters ------------------------------------------------------------------
	waitFor(function()
		return core.phase == "Lobby" and record(players[1]) ~= nil
	end, 30)
	for _, player in ipairs(players) do
		settled(player)
	end
	local lineZ = layout.start.z
	scene("headquarters: the READY TO RACE button, and the village", {
		with(PLAY, {}),
		with(PLAIN, { cam = "fixed", eye = v(96, 60, 128), target = v(0, 10, 20), fov = 50 }),
		with(PLAIN, { cam = "fixed", eye = v(26, 12, lineZ - 36), target = v(0, 7, lineZ + 4), fov = 55 }),
		with(PLAIN, { cam = "fixed", eye = v(96, 60, 128), target = v(0, 10, 20), fov = 50, logo = { place = "top" } }),
	})
	-- (rc4 look) the gateway as somebody walking up from the tree sees it, the start grid
	-- from straight above, and the AI racers on the line from in front
	local lineUp = { cam = "fixed", eye = v(3.5, 5.5, lineZ + 12.5), target = v(3.5, 4.2, lineZ - 3.5), fov = 60 }
	scene("headquarters (rc4 look): the gateway from the tree, the start grid from above, the AI racers' outfits", {
		with(PLAY, {}),
		with(PLAIN, { cam = "fixed", eye = v(0, 7, 27), target = v(0, 9.5, lineZ), fov = 60 }),
		with(PLAIN, { cam = "fixed", eye = v(0, 52, lineZ - 9), target = v(0, 0, lineZ - 1), fov = 60 }),
		with(PLAIN, lineUp),
	}, math.min(hold, 5))
	-- (staged on each screen by itself: every figure shows one of its acts; nothing in the race changes)
	if players[2] then
		task.spawn(ask, players[2], "rivalShow", { hold = { Frost = "carry", Jingle = "win", Blizzard = "run", Peppermint = "cheer", Snowball = "sit" }, seconds = 8 }, 5)
	end
	if players[3] then
		task.spawn(ask, players[3], "rivalShow", { hold = { Frost = "walk", Jingle = "clap", Blizzard = "carry", Peppermint = "win", Snowball = "run" }, seconds = 8 }, 5)
	end
	scene("AI racers (rc4 look): acts staged on screens 2 and 3 - carrying, winning, running, cheering, sitting out; walking, clapping, carrying, winning, running", {
		with(PLAY, {}),
		with(PLAIN, lineUp),
		with(PLAIN, lineUp),
		with(PLAIN, { cam = "fixed", eye = v(0, 13, lineZ - 44), target = v(0, 7, lineZ), fov = 55 }),
	}, 6)
	task.wait(2.5)
	-- three of the four press READY TO RACE and stand on the start line with the AI racers;
	-- the first player's screen still shows the button, and the countdown
	for i = 2, #players do
		task.spawn(Driver.getReady, players[i])
	end
	waitFor(function()
		return core.phase == "Countdown"
	end, 8)
	task.wait(1.5)
	scene("headquarters: racers gathering on the start line", {
		with(PLAY, {}),
		with(PLAIN, { cam = "fixed", eye = v(-20, 8, lineZ + 22), target = v(2, 5, lineZ - 4), fov = 55 }),
		with(PLAIN, { cam = "fixed", eye = v(24, 14, lineZ - 30), target = v(0, 7, lineZ + 6), fov = 50 }),
		with(PLAIN, { cam = "fixed", eye = v(22, 9, lineZ + 20), target = v(-2, 5, lineZ - 4), fov = 55, logo = { place = "top" } }),
	}, math.min(hold, 7))
	-- the last one presses too: 3, 2, 1 on the start line
	Driver.getReady(players[1])
	waitFor(function()
		return core.phase == "Racing" or (core.phase == "Countdown" and core.deadline - Driver.Hooks.now() < 3.2)
	end, config.LOBBY_WAIT_SECONDS + 5)
	info(string.format("SCENE the countdown on the start line from %d (wall clock), %.0fs into the session", os.time(), os.clock() - started))
	waitFor(function()
		return core.phase == "Racing"
	end, config.LOBBY_WAIT_SECONDS + 30)
	for _, player in ipairs(players) do
		settled(player)
	end
	-- (staged: the AI racers wait at the start line until the scenes with Comet are done,
	-- so that she is still asleep when the star of the pictures creeps up on her)
	local rivals = Driver.Hooks.rivals
	local function holdRivals(waiting)
		for _, bot in pairs(rivals and rivals.bots or {}) do
			bot.restUntil = waiting and math.huge or 0
		end
	end
	task.wait(1.5)
	holdRivals(true)
	local comet = { speed = config.LEVELS[1].speed, gallop = config.LEVELS[1].gallop, yawn = config.LEVELS[1].yawn }

	-- 2. The homes of all the reindeer, each asleep -------------------------------------------
	for first = 1, #config.LEVELS, 4 do
		local setups = {}
		for i = 0, 3 do
			local level = math.min(first + i, #config.LEVELS)
			setups[i + 1] = with(PLAIN, denCamera(level, 26, 9, 9))
		end
		scene(string.format("homes of reindeer %d to %d", first, math.min(first + 3, #config.LEVELS)), setups)
	end
	do
		-- the same again from further back and higher, for the wide pictures
		local setups = {}
		for i, level in ipairs({ 3, 6, 7, #config.LEVELS }) do
			setups[i] = with(PLAIN, denCamera(level, 46, 20, 16))
		end
		scene("wide views of homes 3, 6, 7 and the last", setups)
	end

	do
		-- close up, for the square icon: once with the title and once without
		local setups, plain = {}, {}
		for i, level in ipairs({ 1, #config.LEVELS, 3, 8 }) do
			plain[i] = with(PLAIN, with(denCamera(level, 14, 5, 6), { fov = 45 }))
			setups[i] = with(plain[i], { logo = { place = "top", width = 0.36, stacked = true } })
		end
		scene("close-ups of reindeer 1, the last, 3 and 8", plain, 5)
		scene("close-ups of reindeer 1, the last, 3 and 8 with the title", setups, 5)
	end

	-- 3. Sneaking up on Comet ------------------------------------------------------------------------
	local P = players[1]
	local p = record(P)
	local others = {}
	for i = 2, #players do
		others[i - 1] = players[i]
	end
	for _, player in ipairs(players) do
		task.spawn(goToRegion, player)
	end
	waitFor(function()
		return p.inArena == true
	end, 60)
	-- the star of the pictures goes for the gold present beside the reindeer; the others for green ones
	local gold = Driver.pickGift(P, "gold")
	local spot = giftSpot(1, gold)
	for i, player in ipairs(others) do
		local index = Driver.pickGift(player, "green", gold)
		if index then
			local at = giftSpot(1, index)
			task.spawn(walkTo, player, { x = at.x + i * 2, z = at.z + 3 }, { level = 1, radius = 3, timeout = 40 })
		end
	end
	walkTo(P, spot, { level = 1, radius = 6, timeout = 60 })
	stop(P)
	scene("sneaking up on Comet", {
		with(PLAY, {}),
		with(PLAIN, denCamera(1, 20, 6, 10)),
		with(PLAIN, { cam = "chase", who = P.UserId, back = 12, side = 8, up = 5, lean = 0.6 }),
		with(PLAIN, with(denCamera(1, 20, 6, -10), { logo = { place = "top" } })),
	})

	-- 4. The chase -------------------------------------------------------------------------------------
	-- (staged: Comet is made almost as fast as a carrier and wakes at once, so that she is in the
	-- picture; the same run is made three times, with the present put back in between)
	config.LEVELS[1].speed = config.BASE_SPEED - 0.15
	config.LEVELS[1].gallop = config.BASE_SPEED + 4
	config.LEVELS[1].yawn = 0
	local CHASES = {
		{
			with(PLAY, {}),
			with(PLAIN, { cam = "chase", who = P.UserId, back = 14, side = 7, up = 5, lean = 0.5 }),
			with(PLAIN, { cam = "chase", who = P.UserId, back = 11, side = -8, up = 4, lean = 0.5, logo = { place = "top" } }),
			with(PLAIN, { cam = "chase", who = P.UserId, back = 20, side = 4, up = 10, lean = 0.5 }),
		},
		{
			with(PLAIN, { cam = "chase", who = P.UserId, back = 9, side = 10, up = 4, lean = 0.6 }),
			with(PLAIN, { cam = "chase", who = P.UserId, back = 16, side = -5, up = 7, lean = 0.5 }),
			with(PLAIN, { cam = "chase", who = P.UserId, back = 12, side = 9, up = 6, lean = 0.5, logo = { place = "top" } }),
			with(PLAIN, { cam = "chase", who = P.UserId, back = 6, side = 13, up = 5, lean = 0.7 }),
		},
		{
			with(PLAY, {}),
			with(PLAIN, { cam = "chase", who = P.UserId, back = 12, side = 6, up = 8, lean = 0.6 }),
			with(PLAIN, { cam = "chase", who = P.UserId, back = 18, side = -7, up = 5, lean = 0.4, logo = { place = "top" } }),
			with(PLAIN, { cam = "chase", who = P.UserId, back = 10, side = -11, up = 5, lean = 0.6, logo = { place = "topleft", width = 0.4 } }),
		},
	}
	for round, setups in ipairs(CHASES) do
		for i, player in ipairs(players) do
			task.spawn(ask, player, "photo", setups[i], 5)
		end
		if p.timeoutUntil > 0 then
			waitFor(function()
				return p.timeoutUntil == 0
			end, config.TIMEOUT_SECONDS + 3)
		end
		settled(P)
		local index = round == 1 and gold or Driver.pickGift(P, round == 2 and "red" or "green") or Driver.pickGift(P, "green")
		p.grace = 0.5 -- (staged: hardly any head start, so that she is close behind)
		local got = index and fetchGift(P, index)
		p.grace = 0.5
		info(string.format("SCENE chase %d from %d (wall clock), %.0fs into the session; grabbed %s", round, os.time(), os.clock() - started, tostring(got)))
		local home = got and runHome(P)
		info(string.format("SCENE chase %d ended at %d (wall clock); home safe %s", round, os.time(), tostring(home)))
		if round < #CHASES and p.gift then
			core:_releaseGift(p) -- (staged: the present goes back so that the run can be made again)
			task.wait(1.5)
		end
	end
	for _ = 1, 3 do
		if p.gift and p.secured then
			break
		end
		-- caught on the last run: have another go, with a green present
		if p.timeoutUntil > 0 then
			waitFor(function()
				return p.timeoutUntil == 0
			end, config.TIMEOUT_SECONDS + 3)
		end
		settled(P)
		local index = Driver.pickGift(P, "green")
		if index and fetchGift(P, index) then
			runHome(P)
		end
	end

	-- 5. Opening the present, right where the racer stands in the safe zone ---------------------------------
	for i, player in ipairs(players) do
		local setup = ({
			with(PLAY, {}),
			with(PLAIN, { cam = "chase", who = P.UserId, back = 11, side = 6, up = 4, lean = 0.1 }),
			with(PLAIN, { cam = "chase", who = P.UserId, back = -12, side = 5, up = 5, lean = 0 }),
			with(PLAY, {}),
		})[i]
		task.spawn(ask, player, "photo", setup, 5)
	end
	if p.gift and p.secured then
		settled(P)
		info(string.format("SCENE safe with the present: the OPEN PRESENT button, from %d (wall clock), %.0fs into the session", os.time(), os.clock() - started))
		task.wait(math.min(hold, 5))
		local opened = openPresent(P)
		info(string.format("SCENE opening the present from %d (wall clock), %.0fs into the session; opened %s", os.time(), os.clock() - started, tostring(opened)))
		task.wait(hold)
	end

	-- 5b. The AI racers, playing by themselves ---------------------------------------------------------------
	-- (Comet is her usual self again; nothing about the AI racers is staged from here on)
	config.LEVELS[1].speed, config.LEVELS[1].gallop, config.LEVELS[1].yawn = comet.speed, comet.gallop, comet.yawn
	holdRivals(false)
	local list = core:_rivalList()
	if #list > 0 then
		local function follow(seconds, name)
			-- whoever is carrying a present is the one to watch
			table.sort(list, function(a, b)
				return (a.gift and 1 or 0) > (b.gift and 1 or 0)
			end)
			local setups = {}
			for i = 1, #players do
				local bot = list[(i - 1) % #list + 1]
				local side = (i % 2 == 0) and -7 or 7
				setups[i] = with(i == 1 and PLAY or PLAIN, { cam = "chase", who = bot.rival, back = 10 + i * 2, side = side, up = 4 + i, lean = 0.35 })
			end
			setups[#players] = with(setups[#players], { logo = { place = "top" } })
			scene(name, setups, seconds)
		end
		task.wait(6)
		follow(6, "AI racers setting off")
		waitFor(function()
			for _, bot in ipairs(list) do
				if bot.gift and not bot.secured then
					return true
				end
			end
			return false
		end, 40)
		follow(7, "an AI racer running home with a present")
		waitFor(function()
			for _, bot in ipairs(list) do
				if bot.gift and bot.secured then
					return true
				end
			end
			return false
		end, 30)
		follow(7, "an AI racer safe with its present")
		for _, player in ipairs(players) do
			task.spawn(ask, player, "photo", with(PLAY, {}), 5)
		end
	end

	-- 6. The Toy Book and a power button ----------------------------------------------------------------
	ask(P, "panel", { name = "book" })
	scene("the Toy Book", { with(PLAY, {}) }, 5)
	ask(P, "panel", { name = "close" })

	-- 7. The winner ---------------------------------------------------------------------------------------
	-- (staged: the star is moved to the last level, and Dancer is slowed, so that the last present can be opened)
	local last = #config.LEVELS
	config.LEVELS[last].speed = 4
	config.LEVELS[last].gallop = 4
	p.level = last
	p.completed = last - 1
	task.wait(1)
	-- 7a. (rc4) His light: the star takes one of his presents and stands in the open while he
	-- comes - slowly, as staged above - so that the cameras catch the sweep, the Star Mark and
	-- the lane of the Northern Lights Charge. It costs the star a heart; the win comes after.
	do
		local pick = Driver.pickGift(P, "green")
		if pick and fetchGift(P, pick) then
			local dx, dz = deerWorld(last)
			local root = Driver.rootOf(P)
			local px, pz = root and root.Position.X or dx, root and root.Position.Z or dz + 30
			local setups = {
				with(PLAY, {}),
				-- from behind and above the racer, looking at him and his light
				with(PLAIN, { cam = "fixed", eye = v(px + (px - dx) * 0.5, 24, pz + (pz - dz) * 0.5), target = v((px + dx) / 2, 2, (pz + dz) / 2), fov = 62 }),
				-- from the side, wide: the patch of light on the ground between them
				with(PLAIN, { cam = "fixed", eye = v((px + dx) / 2 - (pz - dz) * 0.9, 30, (pz + dz) / 2 + (px - dx) * 0.9), target = v((px + dx) / 2, 2, (pz + dz) / 2), fov = 60 }),
				with(PLAY, {}),
			}
			scene("Beacon's light: the sweep, the Star Mark and the Northern Lights Charge", setups, 10)
			waitFor(function()
				return not p.gift and not p.pending
			end, 14)
			task.wait(1.5)
		else
			info("SCENE Beacon's light could not be staged: no present was reached")
		end
	end
	local won = playLevel(P, "green", function()
		for i, player in ipairs(players) do
			local setup = ({
				with(PLAY, {}),
				with(PLAIN, { cam = "fixed", eye = v(96, 46, 128), target = v(0, 34, 0), fov = 55 }),
				with(PLAIN, { cam = "fixed", eye = v(layout.village.podium.x - 22, 9, layout.village.podium.z + 15), target = v(layout.village.podium.x, 8, layout.village.podium.z), fov = 55, logo = { place = "bottomleft", width = 0.42 } }),
				with(PLAY, {}),
			})[i]
			task.spawn(ask, player, "photo", setup, 5)
		end
		task.wait(1)
	end)
	info(string.format("SCENE the winner from %d (wall clock), %.0fs into the session; won %s, phase %s", os.time(), os.clock() - started, tostring(won), tostring(core.phase)))
	task.wait(math.min(hold + 2, math.max(2, config.RESULTS_SECONDS - 1)))

	-- 8. The title on its own -----------------------------------------------------------------------------
	scene("title cards", {
		with(PLAIN, { logo = { place = "center", backdrop = true, width = 0.8 } }),
		with(PLAIN, { logo = { place = "center", backdrop = true, width = 0.5, stacked = true } }),
		with(PLAIN, { cam = "fixed", eye = v(96, 60, 128), target = v(0, 10, 20), fov = 50, logo = { place = "center", width = 0.7 } }),
		with(PLAIN, { logo = { place = "center", backdrop = true, width = 0.8, tagline = false } }),
	}, 14)
	check("the photo session ran to the end", true)
end

return PhotoSession
