--[[
	Reindeer Run - automated play-session test (real Roblox runtime).

	Started by tools/studio_test.py through StudioTestService in a real test
	session: one server plus two clients with real characters, real physics,
	real replication, the real HUD and real ProximityPrompts. This script runs
	on the server and plays both players like puppets (see Tests/Driver).

	It walks through the acceptance checklist in CLAUDE.md and reports every
	check through StudioTestService:EndTest. It never runs in normal play.

	What it cannot cover: how the game looks and feels, touch input on a real
	phone, and real network lag. Those need people.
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
local stop = Driver.stop
local walkTo = Driver.walkTo
local press = Driver.press
local pressTogether = Driver.pressTogether
local settled = Driver.settled
local enterPaddock = Driver.enterPaddock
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
		local ok, detail = playLevel(player, 3)
		check(string.format("probe: level %d (%s) completed", level, config.LEVELS[level].name), ok, detail)
		info(string.format("level %d %s: %s, caught %d times, %.0fs, speed now %.1f", level, config.LEVELS[level].name, ok and "done" or "FAILED", p.catches - caughtBefore, os.clock() - levelStart, p.speed))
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

	-- 1. World ----------------------------------------------------------------
	check("world: one paddock per reindeer and one workshop per racer", #world.arenas == levelCount and #world.bases == config.MAX_RACERS)
	local partCount, motorCount = 0, 0
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("BasePart") then
			partCount = partCount + 1
		elseif d:IsA("Motor6D") and d:IsDescendantOf(world.folder) then
			motorCount = motorCount + 1
		end
	end
	info(string.format("world has %d parts; %d reindeer joints", partCount, motorCount))
	check("world: every reindeer (race + village) is rigged with 6 joints", motorCount == (levelCount + #world.friends) * 6, motorCount)
	check("world: streaming is off so far-away paddocks are always loaded", workspace.StreamingEnabled == false)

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
		check("lobby: first-time welcome card is shown", snap ~= nil and snap.modalTitle ~= nil and string.find(snap.modalTitle, "Welcome") ~= nil, snap and snap.modalTitle)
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
	check("start: both players are racers in a real race (not practice)", a.racing and b.racing and core.practice == false)
	check("start: separate bases", a.slot ~= b.slot and a.slot ~= nil and b.slot ~= nil)
	check("start: equal stats", a.level == 1 and b.level == 1 and a.lives == 3 and b.lives == 3 and a.speed == b.speed and a.grace == b.grace)
	for _, player in ipairs({ P1, P2 }) do
		local p = record(player)
		local position = here(player)
		local home = layout.bases[p.slot].home
		check("start: " .. player.Name .. " is physically standing at their own base", position ~= nil and flat(position, home) < 8, position and flat(position, home))
		local _, humanoid = rootOf(player)
		check("start: " .. player.Name .. " walks at the base speed on the server", humanoid ~= nil and math.abs(humanoid.WalkSpeed - config.BASE_SPEED) < 0.01, humanoid and humanoid.WalkSpeed)
	end
	do
		local snap = snapshot(P1)
		check("start: client sees the speed, lives and objective", snap ~= nil and snap.walkSpeed == config.BASE_SPEED and snap.livesAttr == 3 and snap.objectiveAttr == "UseGate", snap and (tostring(snap.walkSpeed) .. "/" .. tostring(snap.objectiveAttr)))
		check("start: HUD shows level 1 and a guide arrow to the gate", snap ~= nil and snap.banner ~= nil and string.find(snap.banner, "Level 1") ~= nil and snap.marker == true, snap and snap.banner)
		check("start: all reindeer are animated on the client and asleep ones lie down", snap ~= nil and snap.deerAnimated == snap.deer and snap.deerSleepingLow >= levelCount, snap and (snap.deerAnimated .. "/" .. snap.deer .. " low " .. snap.deerSleepingLow))
		check("start: HUD standings list both racers", snap ~= nil and snap.standingsRows == 2, snap and snap.standingsRows)
		info("client viewport " .. tostring(snap and snap.viewport) .. ", HUD scale " .. tostring(snap and snap.scale))
	end

	-- 5. Into the paddock ---------------------------------------------------------------
	local deer1 = core.deer[1]
	local threadDone = false
	task.spawn(function()
		enterPaddock(P2)
		threadDone = true
	end)
	check("gate: pressing your own Travel Gate prompt takes you to the paddock", enterPaddock(P1))
	waitFor(function()
		return threadDone
	end, 20)
	local arena1 = layout.arenas[1]
	local position1 = here(P1)
	check("gate: the character really is at the paddock entrance", position1 ~= nil and math.abs(position1.x - arena1.cx) < arena1.halfW and position1.z > arena1.cz + arena1.safeZ, position1 and position1.z)
	check("gate: reindeer is asleep until a present is taken", deer1.mode == "sleep", deer1.mode)

	-- 6. Competing for one present ---------------------------------------------------------
	threadDone = false
	task.spawn(function()
		local spot = giftSpot(1, 3)
		walkTo(P2, { x = spot.x + 2, z = spot.z }, { radius = 2.5 })
		threadDone = true
	end)
	walkTo(P1, giftSpot(1, 3), { radius = 2.5 })
	waitFor(function()
		return threadDone
	end, 30)
	-- an out-of-range grab first: the far present on the other side of the paddock
	press(P2, { kind = "Gift", level = 1, index = 4 })
	task.wait(0.6)
	check("abuse: a prompt pressed from across the paddock is rejected", b.gift == nil and core.gifts[1][4].owner == nil)
	-- now both press the same present at the same moment
	pressTogether({ P1, P2 }, { kind = "Gift", level = 1, index = 3 })
	waitFor(function()
		return core.gifts[1][3].owner ~= nil
	end, 5)
	task.wait(0.7)
	local holders = (a.gift and 1 or 0) + (b.gift and 1 or 0)
	check("presents: two simultaneous grabs give the present to exactly one player", holders == 1 and core.gifts[1][3].owner ~= nil, holders)
	local W, L = P1, P2
	if b.gift then
		W, L = P2, P1
	end
	local w, l = record(W), record(L)
	info(W.Name .. " won the present; " .. L.Name .. " did not")
	check("presents: the taken present disappears from the paddock for everyone", not partsVisible(world.arenas[1].gifts[3].parts) and world.arenas[1].gifts[3].prompt.Enabled == false)
	check("presents: the carrier visibly holds a present", W.Character ~= nil and W.Character:FindFirstChild("CarriedPresent") ~= nil)
	waitFor(function()
		return deer1.mode ~= "sleep"
	end, 3)
	check("reindeer: taking a present wakes the reindeer", deer1.mode ~= "sleep", deer1.mode)

	-- 7. Escape -------------------------------------------------------------------------------
	local modesSeen = {}
	local watching = true
	task.spawn(function()
		while watching do
			modesSeen[deer1.mode] = true
			task.wait(0.05)
		end
	end)
	local homeSpot = arena1.deerHome
	local movedFromHome = 0
	task.spawn(function()
		while watching do
			movedFromHome = math.max(movedFromHome, flat({ x = deer1.x, z = deer1.z }, homeSpot))
			task.wait(0.05)
		end
	end)
	local escaped = runHome(W)
	check("escape: crossing the safe line secures the present", escaped, w.lives)
	check("reindeer: it chased the carrier (left its bed)", modesSeen.chase == true and movedFromHome > 3, movedFromHome)
	local deerRootMoved = (world.arenas[1].deer.root.Position - Vector3.new(arena1.cx + homeSpot.x, 0.1, arena1.cz + homeSpot.z)).Magnitude
	info(string.format("reindeer model was %.1f studs from its bed when the player escaped", deerRootMoved))
	task.wait(1)
	local wPos = here(W)
	check("escape: the player is back at their own base with the present on the chest", wPos ~= nil and flat(wPos, layout.bases[w.slot].home) < 8 and partsVisible(world.bases[w.slot].secured.parts), wPos and flat(wPos, layout.bases[w.slot].home))
	check("escape: no present is carried on the character any more", W.Character:FindFirstChild("CarriedPresent") == nil)
	local livesBefore = w.lives
	task.wait(2)
	check("escape: no catch is possible after crossing", w.lives == livesBefore and w.gift ~= nil)
	waitFor(function()
		return deer1.mode == "sleep"
	end, 25)
	watching = false
	check("reindeer: it walked home and went back to sleep", deer1.mode == "sleep" and modesSeen["return"] == true, deer1.mode)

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
	forgedOk, forgedWhy = actions.grab(L, 1, 4)
	check("abuse: a forged grab for a present 50 studs away is refused", forgedOk == false and forgedWhy == "TooFar" and l.gift == nil, forgedWhy)
	forgedOk, forgedWhy = actions.grab(W, 3, 1)
	check("abuse: a forged grab in a paddock you are not in is refused", forgedOk == false and w.gift ~= nil and core.gifts[3][1].owner == nil, forgedWhy)
	local speedBefore = w.speed
	check("open: opening at your own Toy Chest works", openPresent(W))
	check("open: exactly one level unlocked and one toy awarded", w.level == 2 and w.completed == 1 and #w.toys == 1, w.level)
	task.wait(0.5)
	check("open: the toy is displayed on the workshop shelf", #world.bases[w.slot].toys:GetChildren() == 1, #world.bases[w.slot].toys:GetChildren())
	local _, wHumanoid = rootOf(W)
	check("open: the toy's speed boost is applied to the real character", w.speed > speedBefore and wHumanoid ~= nil and math.abs(wHumanoid.WalkSpeed - w.speed) < 0.01, wHumanoid and wHumanoid.WalkSpeed)
	do
		local snap = snapshot(W)
		check("open: the client shows the toy reveal card and got one toy message", snap ~= nil and snap.revealVisible == true and snap.notes.ToyFound == 1, snap and tostring(snap.revealVisible))
		check("open: the client was told about rejected prompts", snap ~= nil and (snap.notes.Denied or 0) >= 1, snap and snap.notes.Denied)
	end
	press(W, { kind = "Chest", slot = w.slot })
	task.wait(0.6)
	check("open: pressing the chest again gives nothing", w.level == 2 and #w.toys == 1)

	-- 9. The winner-to-be plays on in the background ---------------------------------------------------
	local loserDone = false
	local winnerReport = { levels = {}, failed = nil }
	local winnerFinished = false
	task.spawn(function()
		while w.level <= levelCount and core.phase == "Racing" and w.completed < levelCount do
			local levelBefore = w.level
			local isLast = levelBefore == levelCount
			local ok, detail = playLevel(W, 3, isLast and function()
				waitFor(function()
					return loserDone
				end, 240)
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

	-- 10. The other player: finish level 1, then get caught three times ---------------------------------
	check("level: the second player can complete level 1 too", (playLevel(L, 4)))
	check("level: the second player is on level 2 with one toy", l.level == 2 and #l.toys == 1, l.level)
	local lSpeed, lGrace, lToys = l.speed, l.grace, #l.toys

	-- catch 1: teleport cheat towards the safe line (server-observed position jump)
	check("catch 1 setup: enter paddock 2", enterPaddock(L))
	local gotGift = fetchGift(L, 3)
	check("catch 1 setup: carrying a present", gotGift)
	local arena2 = layout.arenas[2]
	local lRoot = rootOf(L)
	if lRoot then
		lRoot.CFrame = CFrame.new(lRoot.Position.X, lRoot.Position.Y, arena2.cz + arena2.safeZ + 5)
	end
	task.wait(1.2)
	check("abuse: teleporting to the safe line is rejected and costs the present and a life", l.gift == nil and l.secured == false and l.lives == 2 and l.level == 2, l.lives)
	settled(L)
	local lPos = here(L)
	check("abuse: the teleporter is sent back to base", lPos ~= nil and flat(lPos, layout.bases[l.slot].home) < 8)
	check("presents: the lost present is back in the paddock", core.gifts[2][3].owner == nil and partsVisible(world.arenas[2].gifts[3].parts))

	-- catch 2: stand still beside the reindeer
	check("catch 2 setup: enter paddock 2", enterPaddock(L))
	gotGift = fetchGift(L, 1)
	check("catch 2 setup: carrying a daring present", gotGift)
	waitFor(function()
		return l.gift == nil
	end, 12)
	check("catch: the reindeer catches a player who stands still: present and one life lost", l.gift == nil and l.lives == 1 and l.timeoutUntil == 0, l.lives)
	settled(L)
	lPos = here(L)
	check("catch: the caught player is returned to base", lPos ~= nil and flat(lPos, layout.bases[l.slot].home) < 8)
	do
		local snap = snapshot(L)
		check("catch: the client was told and shows one heart left", snap ~= nil and (snap.notes.Caught or 0) >= 1 and snap.livesAttr == 1, snap and snap.livesAttr)
	end

	-- catch 3: reset (die) while carrying -> counts as a catch -> time-out
	check("catch 3 setup: enter paddock 2", enterPaddock(L))
	gotGift = fetchGift(L, 2)
	check("catch 3 setup: carrying a present", gotGift)
	local _, lHumanoid = rootOf(L)
	local diedAt = os.clock()
	if lHumanoid then
		lHumanoid.Health = 0
	end
	task.wait(0.6)
	check("reset: dying while carrying counts as a catch (present returned, life lost)", l.gift == nil and l.lives == 0 and core.gifts[2][2].owner == nil, l.lives)
	check("timeout: the third catch starts the time-out", l.timeoutUntil > 0)
	waitFor(function()
		return rootOf(L) ~= nil and l.alive and not l.pending
	end, 10)
	task.wait(0.5)
	lPos = here(L)
	check("reset: the player respawns at their own base, not in the paddock", lPos ~= nil and flat(lPos, layout.bases[l.slot].home) < 8 and l.inArena == false, lPos and flat(lPos, layout.bases[l.slot].home))
	_, lHumanoid = rootOf(L)
	check("timeout: the player cannot move (even after respawning)", lHumanoid ~= nil and lHumanoid.WalkSpeed == 0 and l.timeoutUntil > 0, lHumanoid and lHumanoid.WalkSpeed)
	press(L, { kind = "Gate", slot = l.slot })
	task.wait(0.5)
	check("timeout: the gate is refused during the time-out", l.inArena == false)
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
	check("timeout: three lives restored; level, toys and powers kept", l.lives == 3 and l.level == 2 and #l.toys == lToys and l.speed == lSpeed and l.grace == lGrace, l.lives)
	check("timeout: the player can move again", lHumanoid ~= nil and math.abs(lHumanoid.WalkSpeed - l.speed) < 0.01, lHumanoid and lHumanoid.WalkSpeed)
	check("timeout: and can use the gate again", enterPaddock(L))
	loserDone = true

	-- 11. Finish the race ----------------------------------------------------------------------------
	waitFor(function()
		return winnerFinished
	end, 300)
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
	info(string.format("the leading player needed %d extra attempts against the real reindeer; was caught %d times", retries, w.catches))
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
	press(L, { kind = "Gate", slot = l.slot })
	task.wait(0.4)
	check("race: nothing can be done during the results", l.inArena == false)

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
		if not (p.racing and p.level == 1 and p.completed == 0 and p.lives == 3 and #p.toys == 0 and p.speed == config.BASE_SPEED and p.grace == config.BASE_GRACE and p.gift == nil and humanoid and math.abs(humanoid.WalkSpeed - config.BASE_SPEED) < 0.01) then
			resetOk = false
		end
	end
	check("rematch: every round stat is reset for both players (no carried-over advantage)", resetOk)
	local shelvesEmpty, giftsBack, deerHome = true, true, true
	for _, base in ipairs(world.bases) do
		if #base.toys:GetChildren() > 0 or partsVisible(base.secured.parts) then
			shelvesEmpty = false
		end
	end
	for level, arenaView in ipairs(world.arenas) do
		for index, gift in ipairs(arenaView.gifts) do
			if core.gifts[level][index].owner ~= nil or not partsVisible(gift.parts) then
				giftsBack = false
			end
		end
		if core.deer[level].mode ~= "sleep" then
			deerHome = false
		end
	end
	check("rematch: shelves are empty, every present is back, every reindeer is asleep", shelvesEmpty and giftsBack and deerHome)
	check("rematch: the game is playable again (level 1 completed in round two)", (playLevel(W, 3)))

	-- 13. Toy book, help, and the clients' view of the whole session ---------------------------------------------
	ask(W, "panel", { name = "book" })
	ask(L, "panel", { name = "help" })
	task.wait(4.5) -- (long enough for the picture taker)
	local bookSnap = snapshot(W) or {}
	local lifetime = tostring(bookSnap.lifetime)
	check("toy book: opens and lists this visit's toys and lifetime numbers", bookSnap.modalTitle == "My Toy Book" and string.find(lifetime, "Found [1-7] of 7 toys") ~= nil and string.find(lifetime, "Wins 1", 1, true) ~= nil and string.find(lifetime, "Races 1", 1, true) ~= nil, lifetime)
	local helpSnap = snapshot(L) or {}
	check("help: the How to play panel opens", helpSnap.modalTitle == "How to play", helpSnap.modalTitle)
	ask(W, "panel", { name = "close" })
	ask(L, "panel", { name = "close" })
	local soundReply = ask(W, "sounds", {}, 10) or {}
	check("sounds: every built-in sound file the game uses loads on the client", soundReply.total ~= nil and soundReply.total >= 6 and #(soundReply.missing or { "?" }) == 0, soundReply.missing and table.concat(soundReply.missing, ",") or "no reply")
	check("toy book: a returning player's collection gives no race power", w.speed <= config.BASE_SPEED + 1.3 and l.speed == config.BASE_SPEED, w.speed)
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
		if enterPaddock(L) then
			fetchGift(L, 4)
		end
	end)
	waitFor(function()
		return l.gift ~= nil
	end, 40)
	local heldLevel, heldIndex = l.gift and l.gift.level, l.gift and l.gift.index
	L:Kick("automated test: player leaves")
	waitFor(function()
		return core.players[L.UserId] == nil
	end, 15)
	task.wait(1)
	check("leave: the departed player is removed from the race", core.players[L.UserId] == nil)
	check("leave: their carried present is returned, not lost or duplicated", heldLevel ~= nil and core.gifts[heldLevel][heldIndex].owner == nil and partsVisible(world.arenas[heldLevel].gifts[heldIndex].parts), heldLevel)
	check("leave: the remaining player keeps playing (as practice)", core.phase == "Racing" and w.racing and core.practice == true, core.phase)
	check("leave: the empty workshop is unclaimed again", world.bases[leaverSlot].sign.Text == "Workshop " .. leaverSlot, world.bases[leaverSlot].sign.Text)
	check("leave: the remaining player can still play", enterPaddock(W))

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
	elseif scenario == "crowd" or scenario == "soak" then
		Driver.run(require(script.Parent:WaitForChild("CrowdSession"))[scenario], args)
	else
		Driver.run(main, args)
	end
end

return PlaySession
