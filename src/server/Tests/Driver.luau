--[[
	Reindeer Run - shared helpers for the automated real-session tests.

	The tests run on the server inside a real Studio test session and play the
	connected players like puppets:
	  * walking uses Humanoid:MoveTo on the real characters
	  * prompts are pressed by each player's own client (client/Tests/TestAgent)
	  * each client is asked what it can see (HUD text, layout, errors, FPS)

	Never part of the file built for playing and publishing.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StudioTestService = game:GetService("StudioTestService")

local Hooks = require(script.Parent:WaitForChild("Hooks"))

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
	-- (every helper gives up at once when the race is over, so that a puppet
	-- never carries on into the results or the next race)
	for _ = 1, 3 do
		if core.phase ~= "Racing" then
			break
		end
		local _, wasShown = press(player, { kind = "Gate", slot = p.slot })
		if wasShown then
			pressed = pressed + 1
		end
		if waitFor(function()
			return p.inArena or core.phase ~= "Racing"
		end, 2.5) then
			break
		end
	end
	waitFor(function()
		return (p.inArena and not p.pending) or core.phase ~= "Racing"
	end, 6)
	local ok = p.inArena == true and not p.pending
	if ok ~= true and core.phase == "Racing" then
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
		if core.phase ~= "Racing" then
			break
		end
		press(player, { kind = "Gift", level = p.level, index = index })
		waitFor(function()
			return p.gift ~= nil or core.phase ~= "Racing"
		end, 2)
		if p.gift ~= nil then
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
		if core.phase ~= "Racing" then
			break
		end
		press(player, { kind = "Chest", slot = p.slot })
		waitFor(function()
			return p.completed > before or core.phase ~= "Racing"
		end, 2.5)
		if p.completed > before then
			return true
		end
	end
	return p.completed > before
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
		if p.speed > config.MAX_SPEED + 1e-6 or p.grace > config.MAX_GRACE + 1e-6 then
			return "a toy power went over its cap"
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
	enterPaddock = enterPaddock,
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
