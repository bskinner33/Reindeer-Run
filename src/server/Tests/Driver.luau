--[[
	Reindeer Run - shared helpers for the automated real-session tests.

	The tests run on the server inside a real Studio test session and play the
	connected players like puppets:
	  * walking uses Humanoid:MoveTo on the real characters
	  * prompts and the screen's buttons (READY TO RACE, OPEN PRESENT, the magic
	    buttons) are pressed by each player's own client (client/Tests/TestAgent)
	  * each client is asked what it can see (HUD text, layout, errors, FPS)

	Never part of the file built for playing and publishing.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StudioTestService = game:GetService("StudioTestService")

local Hooks = require(script.Parent:WaitForChild("Hooks"))
local BotSim = require(script.Parent:WaitForChild("BotSim"))
local Nav = require(ReplicatedStorage:WaitForChild("ReindeerRun"):WaitForChild("Nav"))

local core, world, layout, config, actions
local remote
local lines = {}
local replies = {}
local ready = {}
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

--[[
	Walk a real character somewhere, the way a player has to: round the ring
	road in the village (not through the workshops), and round walls and
	scenery in a region, using the same map of squares as the rule-engine bots.

	  goal    : { x, z } in the world (not needed with options.home)
	  options : level    - the region whose map to use (the player's level)
	            home     - run for the nearest bit of the village instead
	            dodge    - step out of telegraphed charge lanes and pounce rings
	            radius, timeout, untilTrue

	Returns "arrived", "teleported", "gone", "stuck" or "timeout".
]]
local REACTION = 0.3 -- seconds before a puppet reacts to a telegraphed move

-- The first point of a route that is not already underfoot (the last one at the latest).
local function nextOnRoute(route, px, pz)
	for index, point in ipairs(route) do
		if index == #route or math.sqrt((point.x - px) ^ 2 + (point.z - pz) ^ 2) >= 4 then
			return point
		end
	end
	return route[#route]
end
-- The way round by the ring road: in to the road first, along it, then out to the
-- place. For a walker that has bumped into something on the straight way (a gate
-- post, a lamp, a sign at the village edge): a person would go round by the road.
local function ringRoute(fromX, fromZ, toX, toZ)
	local ring = config.RING_ROAD_RADIUS
	local a1, a2 = math.atan2(fromX, fromZ), math.atan2(toX, toZ)
	local turn = (a2 - a1 + math.pi) % (2 * math.pi) - math.pi
	local points = {}
	local steps = math.max(1, math.ceil(math.abs(turn) / math.rad(18)))
	for s = 0, steps do
		local a = a1 + turn * s / steps
		table.insert(points, { x = math.sin(a) * ring, z = math.cos(a) * ring })
	end
	table.insert(points, { x = toX, z = toZ })
	return points
end

local function walkTo(player, goal, options)
	options = options or {}
	local deadline = os.clock() + (options.timeout or 40)
	local p = record(player)
	local startRound = core.roundId
	local state = {}
	local dangerKey, dangerAt = nil, 0
	local lastSpot, lastMovedAt, jumps = nil, os.clock(), 0
	local bumped = false -- hung up on the straight way across the village: round by the ring road from now on
	local function villageRoute(px, pz, toX, toZ)
		if bumped then
			return ringRoute(px, pz, toX, toZ)
		end
		return layout.route(px, pz, toX, toZ)
	end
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
		local px, pz = position.X, position.Z
		local region = options.level and layout.regions[options.level] or nil
		local lx, lz = 0, 0
		if region then
			lx, lz = region.toLocal(px, pz)
		end
		local goalX, goalZ
		local homeX, homeZ = 0, 0
		if region then
			homeX, homeZ = BotSim.homePoint(region, config.VILLAGE_RADIUS, lx, lz)
		end
		if options.home then
			local world = region.toWorld(homeX, 0, homeZ)
			goalX, goalZ = world.x, world.z
		else
			goalX, goalZ = goal.x, goal.z
		end
		local distance = math.sqrt((goalX - px) ^ 2 + (goalZ - pz) ^ 2)
		if distance < (options.radius or 2.5) then
			stop(player)
			return "arrived"
		end

		local inVillage = layout.inVillage(px, pz, 1)
		local goalInVillage = layout.inVillage(goalX, goalZ, 0)
		local onMap = region ~= nil and Nav.index(region.nav, lx, lz) ~= nil and not Nav.blocked(region.nav, "player", lx, lz)
		local aimX, aimZ = goalX, goalZ
		if region and not goalInVillage then
			if onMap then
				local glx, glz = region.toLocal(goalX, goalZ)
				local ax, az = BotSim.aim(state, region, lx, lz, glx, glz, os.clock())
				local world = region.toWorld(ax, 0, az)
				aimX, aimZ = world.x, world.z
			else
				-- round the village to the way in
				local door = region.toWorld(0, 0, 7)
				local point = nextOnRoute(villageRoute(px, pz, door.x, door.z), px, pz)
				aimX, aimZ = point.x, point.z
			end
		elseif region and not inVillage and onMap then
			-- out in a region, heading for the village: round whatever is in the way
			local ax, az = BotSim.aim(state, region, lx, lz, homeX, homeZ, os.clock())
			local world = region.toWorld(ax, 0, az)
			aimX, aimZ = world.x, world.z
		else
			local point = nextOnRoute(villageRoute(px, pz, goalX, goalZ), px, pz)
			aimX, aimZ = point.x, point.z
		end

		local dx, dz = aimX - px, aimZ - pz
		local length = math.sqrt(dx * dx + dz * dz)
		if length > 0.001 then
			dx, dz = dx / length, dz / length
		end
		if options.dodge and region and p.gift and not p.secured then
			local danger = BotSim.danger(config, p.level, core.deer[p.level], lx, lz, homeX, homeZ)
			if not danger then
				dangerKey = nil
			else
				if dangerKey ~= danger.key then
					dangerKey, dangerAt = danger.key, os.clock()
				end
				if os.clock() - dangerAt >= REACTION then
					local sx, sz = danger.x, danger.z
					if Nav.blocked(region.nav, "player", lx + sx * 2.5, lz + sz * 2.5) and danger.either and not Nav.blocked(region.nav, "player", lx - sx * 2.5, lz - sz * 2.5) then
						sx, sz = -sx, -sz
					end
					local a = region.toWorld(lx, 0, lz)
					local b = region.toWorld(lx + sx, 0, lz + sz)
					dx, dz = b.x - a.x, b.z - a.z
					length = 8
				end
			end
		end
		local stride = math.max(math.min(length, 8), 3)
		humanoid:MoveTo(Vector3.new(px + dx * stride, position.Y, pz + dz * stride))

		-- a real character can get hung up on a corner: hop, as a player would
		if lastSpot == nil or (position - lastSpot).Magnitude > 1.2 then
			lastSpot, lastMovedAt = position, os.clock()
		elseif os.clock() - lastMovedAt > 1.2 and humanoid.WalkSpeed > 0 then
			humanoid.Jump = true
			jumps = jumps + 1
			lastMovedAt = os.clock()
			state.path = nil
			if not bumped and not onMap and jumps >= 2 then
				bumped = true
				info(string.format("%s bumped into something at world (%.0f, %.0f), %.0f from the tree, on the straight way to (%.0f, %.0f): going round by the ring road instead", player.Name, px, pz, math.sqrt(px * px + pz * pz), goalX, goalZ))
			end
			if jumps >= 8 then
				stop(player)
				-- where, for whoever reads the log
				info(string.format("%s is stuck at world (%.0f, %.0f), %.0f from the tree; in the level-%s plan that is (%.0f, %.0f), on its map: %s; in the village: %s; going to (%.0f, %.0f), aiming at (%.0f, %.0f)", player.Name, px, pz, math.sqrt(px * px + pz * pz), tostring(options.level), lx, lz, tostring(onMap), tostring(inVillage), goalX, goalZ, aimX, aimZ))
				return "stuck"
			end
		end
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

-- Presses a power button as the player's own client (the real remote).
-- Returns what that client's screen showed for the button.
local function pressPower(player, name)
	return ask(player, "power", { name = name }, 6) or {}
end

local function settled(player)
	return waitFor(function()
		local p = record(player)
		return p and p.alive and not p.pending
	end, 8)
end

-- Presses one of the screen's big buttons as the player's own client: "Ready"
-- (READY TO RACE), "Open" (OPEN PRESENT) or "RaceAgain" (on the results card).
-- Returns the reply: { visible = was the button on the screen, label = what it said }.
-- With forge = true the request goes straight to the game's remote, whatever
-- the screen shows - what somebody cheating would do.
local function pressButton(player, what, forge)
	return ask(player, "press", { what = what, forge = forge == true }, 6) or {}
end

-- Several players press the same big button on their own screens at the same
-- moment (nobody waits for anybody's answer).
local function pressButtonTogether(players, what, forge)
	for _, player in ipairs(players) do
		nextId = nextId + 1
		remote:FireClient(player, "press", { id = nextId, what = what, forge = forge == true })
	end
end

-- Says "ready" for a player, through their own screen. Returns true once the rules agree.
local function getReady(player)
	local p = record(player)
	if not p then
		return false
	end
	if config.LOBBY_READY == false or (p.racing and core.phase == "Racing") then
		return true
	end
	for _ = 1, 4 do
		if core:_wants(p) then
			return true
		end
		-- (the button is there once this player's screen has caught up with the lobby)
		pressButton(player, "Ready")
		waitFor(function()
			return core:_wants(p)
		end, 1.5)
	end
	return core:_wants(p)
end

-- Everybody says "ready" and the race starts. Returns true when it is on.
local function startRace(players, timeout)
	local done = 0
	for _, player in ipairs(players) do
		task.spawn(function()
			getReady(player)
			done = done + 1
		end)
	end
	waitFor(function()
		return done == #players
	end, 12)
	waitFor(function()
		return core.phase == "Racing"
	end, timeout or ((config.LOBBY_WAIT_SECONDS or 20) + 12))
	for _, player in ipairs(players) do
		settled(player)
	end
	return core.phase == "Racing"
end

-- For the long sessions: whenever a race is being got ready (the first one, and
-- every rematch), these players say "ready" - each on their own screen. Stops
-- when the returned function is called.
local function keepReady(players)
	local on = true
	task.spawn(function()
		while on do
			if config.LOBBY_READY ~= false and (core.phase == "Lobby" or core.phase == "Countdown") then
				for _, player in ipairs(players) do
					local p = record(player)
					if on and p and player.Parent and ready[player] and not core:_wants(p) then
						pressButton(player, "Ready")
					end
				end
			end
			task.wait(0.5)
		end
	end)
	return function()
		on = false
	end
end

-- Walk out of the village into the region of the player's level (there is no
-- gate: you just walk). Returns true when the rules say they are in it.
local function goToRegion(player)
	local p = record(player)
	settled(player)
	local region = layout.regions[p.level]
	local inside = region.toWorld(0, 0, -14)
	local result = walkTo(player, inside, {
		level = p.level,
		radius = 3,
		timeout = 60,
		untilTrue = function()
			return p.inArena == true or core.phase ~= "Racing"
		end,
	})
	if p.inArena ~= true and core.phase == "Racing" then
		local position = here(player)
		info(string.format("%s did not reach region %d: walk=%s, %.0f studs from its way in, alive=%s pending=%s timeout=%s objective=%s", player.Name, p.level, tostring(result), position and flat(position, region.mouth) or -1, tostring(p.alive), tostring(p.pending ~= nil), tostring(p.timeoutUntil), tostring(player:GetAttribute("RRObjective"))))
	end
	return p.inArena == true
end

-- A place to stand beside a present (on the village side of it).
local function giftSpot(level, index)
	local region = layout.regions[level]
	local gift = core.gifts[level][index]
	local gx, gz = Nav.nearestFree(region.nav, "player", gift.lx, gift.lz + 2.5, 4)
	local world = region.toWorld(gx or gift.lx, 0, gz or (gift.lz + 2.5))
	return { x = world.x, z = world.z }
end

-- The nearest present of a tier that is out and free (any tier if none), or nil.
local function pickGift(player, tier, skip)
	local p = record(player)
	local position = here(player) or { x = 0, z = 0 }
	local best, bestScore = nil, math.huge
	for index, gift in ipairs(core.gifts[p.level]) do
		if gift.out and gift.owner == nil and index ~= skip then
			local score = flat(position, gift)
			if tier and gift.tier ~= tier then
				score = score + 10000
			end
			if score < bestScore then
				best, bestScore = index, score
			end
		end
	end
	return best
end

-- Walk to a present and grab it. Returns true when carrying.
local function fetchGift(player, index)
	local p = record(player)
	local level = p.level
	local gift = core.gifts[level][index]
	local result = walkTo(player, giftSpot(level, index), {
		level = level,
		radius = 2.5,
		timeout = 75,
		untilTrue = function()
			return gift.owner ~= nil or not gift.out or core.phase ~= "Racing"
		end,
	})
	if gift.owner ~= nil or not gift.out then
		return false, "taken"
	end
	if result ~= "arrived" then
		return false, "walk: " .. result
	end
	for _ = 1, 3 do
		if core.phase ~= "Racing" then
			break
		end
		press(player, { kind = "Gift", level = level, index = index })
		waitFor(function()
			return p.gift ~= nil or core.phase ~= "Racing"
		end, 2)
		if p.gift ~= nil then
			return true, "grab"
		end
		if gift.owner ~= nil then
			break -- somebody else has it
		end
	end
	return p.gift ~= nil, "grab"
end

-- Run for the village. Returns true when the present is secured.
local function runHome(player)
	local p = record(player)
	walkTo(player, nil, {
		level = p.level,
		home = true,
		dodge = true,
		timeout = 75,
		radius = 0.5,
		untilTrue = function()
			return p.secured or not p.gift
		end,
	})
	settled(player)
	return p.gift ~= nil and p.secured == true
end

-- Open the present that has just been carried to safety: the OPEN PRESENT
-- button on the player's own screen, pressed where they stand. Returns true
-- when the rules have opened it (and, second, what the button said).
local function openPresent(player)
	local p = record(player)
	settled(player)
	local before = p.completed
	local reply = {}
	for _ = 1, 4 do
		if core.phase ~= "Racing" or p.completed > before then
			break
		end
		reply = pressButton(player, "Open")
		waitFor(function()
			return p.completed > before or core.phase ~= "Racing"
		end, 2)
	end
	if p.completed <= before and core.phase == "Racing" then
		info(string.format("%s could not open their present: button on screen=%s saying '%s', carrying=%s safe=%s in the safe zone=%s", player.Name, tostring(reply.visible), tostring(reply.label), tostring(p.gift ~= nil), tostring(p.secured), tostring(p.safeNow)))
	end
	return p.completed > before, reply.label
end

-- Play one whole level, retrying after catches. `tier` is the kind of
-- present to go for ("green" by default).
local function playLevel(player, tier, holdFinalOpen)
	local p = record(player)
	tier = tier or "green"
	for attempt = 1, 9 do
		if core.phase ~= "Racing" or not p.racing then
			return false, "race ended"
		end
		if p.timeoutUntil > 0 then
			waitFor(function()
				return p.timeoutUntil == 0
			end, config.TIMEOUT_SECONDS + 3)
		end
		settled(player)
		if not p.gift then
			local index = pickGift(player, tier)
			if not index then
				info(string.format("%s found no present out on level %d (attempt %d)", player.Name, p.level, attempt))
			else
				local got, why = fetchGift(player, index)
				if not got and why ~= "taken" then
					info(string.format("%s could not fetch a present on level %d (attempt %d): %s", player.Name, p.level, attempt, tostring(why)))
				end
			end
		end
		if p.gift and not p.secured then
			if not runHome(player) then
				local c = p.lastCatchInfo or {}
				info(string.format("%s lost a present on level %d (attempt %d): %s; reindeer was in '%s' mode, %.1fs after the grab", player.Name, p.level, attempt, tostring(p.lastCatchCause), tostring(c.mode), c.after or -1))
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

-- Press the same prompt as several players at the same moment.
local function pressTogether(players, query)
	for _, player in ipairs(players) do
		nextId = nextId + 1
		local data = table.clone(query)
		data.id = nextId
		remote:FireClient(player, "prompt", data)
	end
end

-- Press a prompt of their own as several players at the same moment.
local function pressEach(players, queryFor)
	for _, player in ipairs(players) do
		nextId = nextId + 1
		local data = table.clone(queryFor(player))
		data.id = nextId
		remote:FireClient(player, "prompt", data)
	end
end

-- Rules that must hold at every moment in the live game, whatever the players do.
-- Returns nil when all is well, or a description of what is wrong.
local function invariantProblem()
	local owned, holding = 0, 0
	for level, gifts in ipairs(core.gifts) do
		for index, gift in ipairs(gifts) do
			if gift.owner ~= nil then
				owned = owned + 1
				local p = core.players[gift.owner]
				if not p or p.gift ~= gift then
					return string.format("present %d/%d is owned by someone who is not holding it", level, index)
				end
			end
		end
	end
	local slots = {}
	for id, p in pairs(core.players) do
		if p.gift then
			holding = holding + 1
			if p.gift.owner ~= id then
				return "a player holds a present registered to someone else"
			end
		end
		if p.lives < 0 or p.lives > config.LIVES then
			return "lives out of range"
		end
		if p.speed > config.MAX_SPEED + 1e-6 or (p.grace or 0) > config.MAX_GRACE + 1e-6 then
			return "a toy power went over its cap"
		end
		for name, power in pairs(config.POWERS) do
			if core:powerLevel(p, name) > #power.levels then
				return "the power " .. name .. " went over its top level"
			end
		end
		if p.racing and p.slot then
			if slots[p.slot] then
				return "two racers share workshop " .. p.slot
			end
			slots[p.slot] = true
		end
	end
	if owned ~= holding then
		return string.format("%d presents are owned but %d are held", owned, holding)
	end
	local most = 0
	for _, count in pairs(config.GIFTS_OUT) do
		most = most + count
	end
	for level, gifts in ipairs(core.gifts) do
		local out = 0
		for _, gift in ipairs(gifts) do
			if gift.out then
				out = out + 1
			end
		end
		if out > most then
			return string.format("region %d has %d presents out (at most %d)", level, out, most)
		end
	end
	return nil
end

-- Server health while a test runs.
local function startHealth()
	local health = { beats = 0, time = 0, worst = 0, worstAt = 0, slow = 0, started = os.clock() }
	health.connection = RunService.Heartbeat:Connect(function(dt)
		health.beats = health.beats + 1
		health.time = health.time + dt
		if dt > health.worst then
			health.worst, health.worstAt = dt, os.clock() - health.started
		end
		if dt > 0.1 then
			health.slow = health.slow + 1
		end
	end)
	return health
end

-- Warnings that came from Studio itself are listed, never silently dropped.
local function reportNoise()
	local noise = Hooks.noise or {}
	if #noise > 0 then
		info(string.format("%d warning(s) from Studio itself were set aside (not from the game), for example: %s", #noise, noise[1]))
	end
end

local Driver = {
	Hooks = Hooks,
	reportNoise = reportNoise,
	lines = lines,
	ready = ready,
	info = info,
	check = check,
	waitFor = waitFor,
	ask = ask,
	snapshot = snapshot,
	record = record,
	rootOf = rootOf,
	flat = flat,
	here = here,
	stop = stop,
	walkTo = walkTo,
	press = press,
	pressTogether = pressTogether,
	pressEach = pressEach,
	settled = settled,
	pressPower = pressPower,
	pressButton = pressButton,
	pressButtonTogether = pressButtonTogether,
	getReady = getReady,
	startRace = startRace,
	keepReady = keepReady,
	goToRegion = goToRegion,
	pickGift = pickGift,
	giftSpot = giftSpot,
	fetchGift = fetchGift,
	runHome = runHome,
	openPresent = openPresent,
	playLevel = playLevel,
	partsVisible = partsVisible,
	invariantProblem = invariantProblem,
	startHealth = startHealth,
}

-- Connects to the running game and creates the test-only remote the client
-- test agents answer on. Returns the game objects the tests look at.
function Driver.init()
	core, world, layout, config, actions = Hooks.core, Hooks.world, Hooks.layout, Hooks.config, Hooks.actions
	Driver.core, Driver.world, Driver.layout, Driver.config, Driver.actions = core, world, layout, config, actions
	Driver.notifyEvent = Hooks.notifyEvent
	local remotes = ReplicatedStorage:WaitForChild("ReindeerRunRemotes")
	Driver.remotes = remotes
	remote = Instance.new("RemoteEvent")
	remote.Name = "TestRemote"
	remote.OnServerEvent:Connect(function(player, kind, data)
		if kind == "ready" then
			ready[player] = true
		elseif type(data) == "table" and data.id then
			replies[data.id] = data
		end
	end)
	remote.Parent = remotes
	return core, world, layout, config, actions
end

-- For pictures that will be shared: Studio dresses every test player in the
-- avatar of whoever is signed in to Studio. This swaps that for a plain
-- figure in one flat colour per player, so no real account's look is shown.
function Driver.plainAvatars()
	local Players = game:GetService("Players")
	local colours = {
		Color3.fromRGB(214, 69, 65),
		Color3.fromRGB(46, 160, 90),
		Color3.fromRGB(66, 135, 245),
		Color3.fromRGB(240, 180, 40),
		Color3.fromRGB(170, 100, 220),
		Color3.fromRGB(240, 130, 60),
	}
	local function dress(player, character)
		local humanoid = character:WaitForChild("Humanoid", 10)
		if not humanoid then
			return
		end
		if not character:IsDescendantOf(workspace) then
			character.AncestryChanged:Wait()
		end
		local number = tonumber(string.match(player.Name, "%d+")) or 1
		local colour = colours[(number - 1) % #colours + 1]
		local description = Instance.new("HumanoidDescription")
		description.HeadColor = Color3.fromRGB(245, 205, 160)
		description.TorsoColor = colour
		description.LeftArmColor = colour
		description.RightArmColor = colour
		description.LeftLegColor = Color3.fromRGB(40, 50, 80)
		description.RightLegColor = Color3.fromRGB(40, 50, 80)
		pcall(function()
			humanoid:ApplyDescription(description)
		end)
	end
	local function watch(player)
		player.CharacterAdded:Connect(function(character)
			dress(player, character)
		end)
		if player.Character then
			task.spawn(dress, player, player.Character)
		end
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in ipairs(Players:GetPlayers()) do
		watch(player)
	end
end

-- Runs a scenario and always ends the test session with a result.
function Driver.run(main, args)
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

return Driver
