--[[
	Reindeer Run - automated play-session test (real Roblox runtime).

	Started by tools/studio_test.py through StudioTestService in a real test
	session: one server plus two clients with real characters, real physics,
	real replication, the real HUD and real ProximityPrompts. This script runs
	on the server and plays both players like puppets:

	  * walking uses Humanoid:MoveTo on the real characters
	  * prompts are pressed by each player's own client (client/TestAgent)
	  * each client is asked what it can see (HUD text, attributes, errors, FPS)

	It walks through the acceptance checklist in CLAUDE.md and reports every
	check through StudioTestService:EndTest. It never runs in normal play.

	What it cannot cover: how the game looks and feels, touch input on a real
	phone, and real network lag. Those need people.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local StudioTestService = game:GetService("StudioTestService")

local Hooks = require(script.Parent.Parent:WaitForChild("Hooks"))

local PlaySession = {}

local core, world, layout, config, actions
local remote
local lines = {}
local replies = {}
local nextId = 0

local function info(message)
	table.insert(lines, "INFO  " .. message)
	Hooks.lines = lines
end

local function check(name, condition, detail)
	if condition then
		Hooks.passed = (Hooks.passed or 0) + 1
		table.insert(lines, "PASS  " .. name)
	else
		Hooks.failed = (Hooks.failed or 0) + 1
		table.insert(lines, "FAIL  " .. name .. (detail and ("  [" .. tostring(detail) .. "]") or ""))
	end
	Hooks.lines = lines
	return condition
end

local function waitFor(predicate, timeout)
	local deadline = os.clock() + (timeout or 10)
	while os.clock() < deadline do
		local value = predicate()
		if value then
			return value
		end
		task.wait(0.1)
	end
	return predicate()
end

local function ask(player, command, data, timeout)
	nextId = nextId + 1
	local id = nextId
	data = data or {}
	data.id = id
	remote:FireClient(player, command, data)
	waitFor(function()
		return replies[id] ~= nil
	end, timeout or 8)
	local reply = replies[id]
	replies[id] = nil
	return reply
end

local function snapshot(player)
	local reply = ask(player, "snapshot", {}, 10)
	if reply and reply.ok and type(reply.data) == "table" then
		return reply.data
	end
	return nil, reply and tostring(reply.data) or "no reply"
end

local function record(player)
	return core.players[player.UserId]
end

local function rootOf(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and root and humanoid.Health > 0 then
		return root, humanoid
	end
	return nil, nil
end

local function flat(a, b)
	local dx, dz = a.x - b.x, a.z - b.z
	return math.sqrt(dx * dx + dz * dz)
end

local function here(player)
	local root = rootOf(player)
	if root then
		return { x = root.Position.X, y = root.Position.Y, z = root.Position.Z }
	end
	return nil
end

local function stop(player)
	local root, humanoid = rootOf(player)
	if root then
		humanoid:MoveTo(root.Position)
	end
end

-- Walk a real character to a spot, steering around paddock props and (when
-- asked) stepping out of the reindeer's charge lane like a player would.
-- Returns "arrived", "teleported", "gone" or "timeout".
local function walkTo(player, goal, options)
	options = options or {}
	local deadline = os.clock() + (options.timeout or 30)
	local p = record(player)
	local startRound = core.roundId
	while os.clock() < deadline do
		local root, humanoid = rootOf(player)
		if not root or not p or core.players[player.UserId] ~= p then
			return "gone"
		end
		if p.pending or core.roundId ~= startRound then
			stop(player)
			return "teleported"
		end
		if options.untilTrue and options.untilTrue() then
			stop(player)
			return "arrived"
		end
		local position = root.Position
		if options.straight then
			goal.x = position.X -- "run straight for the line from wherever I am now"
		end
		local dx, dz = goal.x - position.X, goal.z - position.Z
		local distance = math.sqrt(dx * dx + dz * dz)
		if distance < (options.radius or 2.5) then
			stop(player)
			return "arrived"
		end
		dx, dz = dx / distance, dz / distance
		if p.inArena then
			local arena = layout.arenas[p.level]
			local lx, lz = position.X - arena.cx, position.Z - arena.cz
			for _, o in ipairs(arena.obstacles) do
				local ox, oz = lx - o.x, lz - o.z
				local od = math.sqrt(ox * ox + oz * oz)
				local reach = o.r + 4
				-- only props that are in front of us matter
				if od < reach and od > 0.01 and (-ox * dx - oz * dz) > 0 then
					local nx, nz = ox / od, oz / od
					local tx, tz = -nz, nx
					if tx * dx + tz * dz < 0 then
						tx, tz = -tx, -tz
					end
					local weight = (reach - od) / reach
					dx, dz = dx + (nx * 0.6 + tx) * weight * 2.5, dz + (nz * 0.6 + tz) * weight * 2.5
				end
			end
			if options.dodge then
				local deer = core.deer[p.level]
				if deer.mode == "windup" or deer.mode == "charge" then
					local perpX, perpZ = -deer.dirZ, deer.dirX
					local offset = (lx - (deer.laneX or deer.x)) * perpX + (lz - (deer.laneZ or deer.z)) * perpZ
					if math.abs(offset) < 7.5 then
						local side = offset >= 0 and 1 or -1
						if math.abs(lx + perpX * side * 9) > arena.halfW - 2 then
							side = -side
						end
						dx, dz = perpX * side, perpZ * side
					end
				end
			end
			local length = math.sqrt(dx * dx + dz * dz)
			if length > 0.001 then
				dx, dz = dx / length, dz / length
			end
		end
		humanoid:MoveTo(Vector3.new(position.X + dx * 8, position.Y, position.Z + dz * 8))
		task.wait(0.1)
	end
	stop(player)
	return "timeout"
end

-- Presses a prompt as the player's own client. Returns: the client found the
-- prompt, and whether Roblox was showing it to the player at that moment.
local function press(player, query)
	local reply = ask(player, "prompt", query, 6)
	return reply ~= nil and reply.found == true, reply ~= nil and reply.shown == true
end

local function settled(player)
	return waitFor(function()
		local p = record(player)
		return p and p.alive and not p.pending
	end, 8)
end

-- Gate -> paddock. Returns true when the player is standing in the paddock.
local function enterPaddock(player)
	local p = record(player)
	settled(player)
	local base = layout.bases[p.slot]
	local walked = walkTo(player, { x = base.gate.x, z = base.gate.z }, { radius = 5, timeout = 15 })
	local pressed = 0
	for _ = 1, 3 do
		local _, wasShown = press(player, { kind = "Gate", slot = p.slot })
		if wasShown then
			pressed = pressed + 1
		end
		if waitFor(function()
			return p.inArena
		end, 2.5) then
			break
		end
	end
	local ok = waitFor(function()
		return p.inArena and not p.pending
	end, 6)
	if ok ~= true then
		local position = here(player)
		local denied = Hooks.lastDenied[player]
		info(string.format(
			"%s could not enter: walk=%s, %.0f studs from the gate, %d/3 presses while the prompt was on screen, last refusal=%s (%.1fs ago), alive=%s pending=%s timeout=%s objective=%s",
			player.Name,
			tostring(walked),
			position and flat(position, base.gate) or -1,
			pressed,
			denied and (denied.action .. ":" .. tostring(denied.reason)) or "none",
			denied and (os.clock() - denied.at) or -1,
			tostring(p.alive),
			tostring(p.pending ~= nil),
			tostring(p.timeoutUntil),
			tostring(player:GetAttribute("RRObjective"))
		))
	end
	return ok == true
end

local function giftSpot(level, index)
	local gift = core.gifts[level][index]
	return { x = gift.x, z = gift.z + 3.5 }
end

-- Walk to a present and grab it. Returns true when carrying.
local function fetchGift(player, index)
	local p = record(player)
	local result = walkTo(player, giftSpot(p.level, index), { radius = 2.5, timeout = 30 })
	if result ~= "arrived" then
		return false, "walk: " .. result
	end
	for _ = 1, 3 do
		press(player, { kind = "Gift", level = p.level, index = index })
		if waitFor(function()
			return p.gift ~= nil
		end, 2) then
			return true, "grab"
		end
		if core.gifts[p.level][index].owner ~= nil then
			break -- somebody else has it
		end
	end
	return p.gift ~= nil, "grab"
end

-- Run for the safe line. Returns true when the present is secured.
local function runHome(player)
	local p = record(player)
	local arena = layout.arenas[p.level]
	local position = here(player)
	walkTo(player, { x = position and position.x or arena.cx, z = arena.cz + arena.safeZ + 6 }, {
		dodge = true,
		straight = true,
		timeout = 30,
		radius = 1.5,
		untilTrue = function()
			return p.secured or not p.gift
		end,
	})
	settled(player)
	return p.gift ~= nil and p.secured == true
end

local function openPresent(player)
	local p = record(player)
	local base = layout.bases[p.slot]
	settled(player)
	walkTo(player, { x = base.chest.x, z = base.chest.z }, { radius = 6, timeout = 15 })
	local before = p.completed
	for _ = 1, 3 do
		press(player, { kind = "Chest", slot = p.slot })
		if waitFor(function()
			return p.completed > before
		end, 2.5) then
			return true
		end
	end
	return false
end

-- Play one whole level with the careful strategy, retrying after catches.
local function playLevel(player, preferred, holdFinalOpen)
	local p = record(player)
	for attempt = 1, 6 do
		if core.phase ~= "Racing" or not p.racing then
			return false, "race ended"
		end
		if p.timeoutUntil > 0 then
			waitFor(function()
				return p.timeoutUntil == 0
			end, config.TIMEOUT_SECONDS + 3)
		end
		if not (p.gift and p.secured) then
			if not p.inArena and not enterPaddock(player) then
				return false, "could not enter (attempt " .. attempt .. ")"
			end
			local index = preferred
			if core.gifts[p.level][index].owner ~= nil then
				index = preferred == 3 and 4 or 3
			end
			local got, why = fetchGift(player, index)
			if got then
				if not runHome(player) then
					local c = p.lastCatchInfo or {}
					info(string.format("%s lost a present on level %d (attempt %d): %s; reindeer was in '%s' mode, %.1fs after the grab, %.0f studs from the safe line", player.Name, p.level, attempt, tostring(p.lastCatchCause), tostring(c.mode), c.after or -1, (layout.arenas[p.level].safeZ - (c.z or 0))))
				end
			else
				info(string.format("%s could not fetch a present on level %d (attempt %d): %s", player.Name, p.level, attempt, tostring(why)))
			end
		end
		if p.gift and p.secured then
			if holdFinalOpen then
				holdFinalOpen()
			end
			if openPresent(player) then
				return true, attempt
			end
			return false, "could not open"
		end
		task.wait(0.5)
	end
	return false, "caught too many times"
end

local function partsVisible(parts)
	return parts[1].Transparency < 0.5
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
	core, world, layout, config, actions = Hooks.core, Hooks.world, Hooks.layout, Hooks.config, Hooks.actions
	local remotes = ReplicatedStorage:WaitForChild("ReindeerRunRemotes")
	remote = Instance.new("RemoteEvent")
	remote.Name = "TestRemote"
	local ready = {}
	remote.OnServerEvent:Connect(function(player, kind, data)
		if kind == "ready" then
			ready[player] = true
		elseif type(data) == "table" and data.id then
			replies[data.id] = data
		end
	end)
	remote.Parent = remotes
	if args.scenario == "levels" then
		levelsProbe(args, ready)
		return
	end

	local heartbeats, heartbeatTime, worstFrame, worstAt, slowFrames = 0, 0, 0, 0, 0
	local sessionStart = os.clock()
	RunService.Heartbeat:Connect(function(dt)
		heartbeats = heartbeats + 1
		heartbeatTime = heartbeatTime + dt
		if dt > worstFrame then
			worstFrame, worstAt = dt, os.clock() - sessionStart
		end
		if dt > 0.1 then
			slowFrames = slowFrames + 1
		end
	end)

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
	nextId = nextId + 2
	remote:FireClient(P1, "prompt", { kind = "Gift", level = 1, index = 3, id = nextId - 1 })
	remote:FireClient(P2, "prompt", { kind = "Gift", level = 1, index = 3, id = nextId })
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
	check("toy book: opens and lists this visit's toys and lifetime numbers", bookSnap.modalTitle == "My Toy Book" and string.find(lifetime, "Found [1-7] of 7 toys") ~= nil and string.find(lifetime, "Wins: 1", 1, true) ~= nil and string.find(lifetime, "Races: 1", 1, true) ~= nil, lifetime)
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
	if heartbeats > 0 then
		info(string.format("server: %.0f updates per second on average over %.0fs; %d updates slower than 100 ms; slowest %.0f ms at %.0fs into the session", heartbeats / heartbeatTime, heartbeatTime, slowFrames, worstFrame * 1000, worstAt))
	end
end

function PlaySession.run(args)
	task.spawn(function()
		local ok, err = pcall(main, args)
		if not ok then
			check("the test driver itself ran without crashing", false, err)
		end
		if Hooks.finished then
			return
		end
		Hooks.finished = true
		for _, problem in ipairs(Hooks.problems or {}) do
			local line = "LOG   " .. problem
			if not table.find(lines, line) then
				table.insert(lines, line)
			end
		end
		StudioTestService:EndTest({ passed = Hooks.passed or 0, failed = Hooks.failed or 0, lines = lines })
	end)
end

return PlaySession
