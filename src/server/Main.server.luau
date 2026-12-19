--[[
	Reindeer Run - main server script.

	This script owns no rules. It builds the world, watches players and
	characters, forwards ProximityPrompt triggers to the rule engine
	(RaceCore), applies what the engine decides (teleports, messages, stats)
	and mirrors the engine's state into the world and into attributes that
	the client HUD reads.

	Client -> server input is limited to Roblox ProximityPrompts; there are
	no client-callable remotes that change game state.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PhysicsService = game:GetService("PhysicsService")
local HttpService = game:GetService("HttpService")

local shared = ReplicatedStorage:WaitForChild("ReindeerRun")
local Config = require(shared:WaitForChild("Config"))
local Layout = require(shared:WaitForChild("Layout"))
local RaceCore = require(script.Parent:WaitForChild("RaceCore"))
local PlayerData = require(script.Parent:WaitForChild("PlayerData"))
local PlayTogether = require(script.Parent:WaitForChild("PlayTogether"))
local worldFolder = script.Parent:WaitForChild("World")
local WorldBuilder = require(worldFolder:WaitForChild("WorldBuilder"))
local ToyModels = require(shared:WaitForChild("ToyModels"))
local Props = require(worldFolder:WaitForChild("Props"))
local Build = require(shared:WaitForChild("Build"))

-- Automated tests. Everything they need lives in the "Tests" folders, which
-- tools/build_place.py leaves out of the file built for playing and
-- publishing. In the test build they still stay off unless Tests/TestGate
-- says the session was started by tools/studio_test.py in Studio.
local tests = script.Parent:FindFirstChild("Tests")
local Hooks = tests and require(tests:WaitForChild("Hooks")) or nil
local testArgs = tests and require(tests:WaitForChild("TestGate")).args() or nil
if testArgs and type(testArgs.config) == "table" then
	-- test sessions may shorten timers
	for key, value in pairs(testArgs.config) do
		(Config :: any)[key] = value
	end
end

local layout = Layout.build(Config)
local world = WorldBuilder.build(Config, layout)
local rng = Random.new()
local core = RaceCore.new(Config, layout, function()
	return rng:NextNumber()
end)
local playerData = PlayerData.new(Config)

local remotes = Instance.new("Folder")
remotes.Name = "ReindeerRunRemotes"
local notifyEvent = Instance.new("RemoteEvent")
notifyEvent.Name = "Notify"
notifyEvent.Parent = remotes
remotes:SetAttribute("Version", Config.VERSION)
remotes:SetAttribute("LevelCount", #Config.LEVELS)
remotes:SetAttribute("Phase", "Waiting")
remotes:SetAttribute("Saving", playerData:isSaving())
remotes:SetAttribute("TestMode", testArgs ~= nil)

-- "Are we in the same game?" Every server has a short name made from its
-- Roblox server id. Players who see the same name on their screens are in the
-- same server; different names mean Roblox put them in different servers.
local SLEIGH_WORDS = { "HOLLY", "SNOW", "STAR", "BELL", "PINE", "COCOA", "MITTEN", "CANDY", "FROST", "JINGLE", "TINSEL", "IGLOO", "GINGER", "CAROL", "IVY", "ANGEL" }
local function sleighName(jobId)
	if jobId == nil or jobId == "" then
		return "STUDIO"
	end
	local hash = 7
	for i = 1, #jobId do
		hash = (hash * 31 + string.byte(jobId, i)) % 1000003
	end
	return string.format("%s-%02d", SLEIGH_WORDS[hash % #SLEIGH_WORDS + 1], math.floor(hash / #SLEIGH_WORDS) % 100)
end
local SERVER_NAME = sleighName(game.JobId)
remotes:SetAttribute("ServerName", SERVER_NAME)
remotes:SetAttribute("ServerSize", Players.MaxPlayers)
remotes:SetAttribute("Together", "off")
remotes.Parent = ReplicatedStorage

Players.RespawnTime = 2

-- Characters do not bump into each other: no body-blocking, no shoving.
local PLAYER_GROUP = "ReindeerRunPlayers"
pcall(function()
	PhysicsService:RegisterCollisionGroup(PLAYER_GROUP)
	PhysicsService:CollisionGroupSetCollidable(PLAYER_GROUP, PLAYER_GROUP, false)
end)

local function now()
	return workspace:GetServerTimeNow()
end

local sessions = {} -- [Player] = session
local byId = {} -- [UserId] = session

local DEER_LABELS = {
	sleep = "%s  Zzz...",
	waking = "%s woke up!",
	chase = "%s is chasing!",
	windup = "%s: STOMP! Get out of the lane!",
	charge = "%s: CHARGE!",
	recover = "%s: phew...",
	["return"] = "%s is going back to bed",
}

-- Applying the rule engine's decisions --------------------------------------------

local function teleport(session, e)
	local root = session.root
	if not (session.alive and root and root.Parent) then
		return
	end
	local humanoid = session.humanoid
	if humanoid and humanoid.SeatPart then
		humanoid.Sit = false
	end
	local position = Vector3.new(e.x, e.y, e.z)
	local target = CFrame.new(position)
	if e.lookAt then
		local look = Vector3.new(e.lookAt.x, e.y, e.lookAt.z)
		if (look - position).Magnitude > 0.5 then
			target = CFrame.lookAt(position, look)
		end
	end
	root.CFrame = target
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
end

local function applyEvents()
	for _, e in ipairs(core:drainEvents()) do
		local session = e.id and byId[e.id]
		if e.type == "teleport" then
			if session then
				teleport(session, e)
			end
		elseif e.type == "notify" then
			if session and session.player.Parent then
				notifyEvent:FireClient(session.player, e.kind, e.data)
			end
			if e.kind == "ToyFound" and session then
				local p = core.players[e.id]
				local base = p and p.slot and world.bases[p.slot]
				if base then
					base.burst:Emit(60)
				end
			end
		elseif e.type == "stat" then
			if session then
				playerData:apply(session.player, e.key, e.amount, e.mode)
			end
		end
	end
end

local function positionOf(session)
	local root = session.root
	if session.alive and root and root.Parent then
		local p = root.Position
		return { x = p.X, y = p.Y, z = p.Z }
	end
	return nil
end

-- Interactions (called by ProximityPrompts; the engine validates everything) -------

local actions = {}

local function deny(player, action, reason)
	notifyEvent:FireClient(player, "Denied", { action = action, reason = reason })
	if Hooks then
		Hooks.lastDenied[player] = { action = action, reason = reason, at = os.clock() }
	end
end

function actions.enter(player, slot)
	local session = sessions[player]
	if not session then
		return false, "NoSession"
	end
	local ok, why = core:requestEnter(session.id, slot, positionOf(session), now())
	applyEvents()
	if not ok then
		deny(player, "Enter", why)
	end
	return ok, why
end

function actions.grab(player, level, index)
	local session = sessions[player]
	if not session then
		return false, "NoSession"
	end
	local ok, why = core:requestGrab(session.id, level, index, positionOf(session), now())
	applyEvents()
	if not ok then
		deny(player, "Grab", why)
	end
	return ok, why
end

function actions.open(player, slot)
	local session = sessions[player]
	if not session then
		return false, "NoSession"
	end
	local ok, why = core:requestOpen(session.id, slot, positionOf(session), now())
	applyEvents()
	if not ok then
		deny(player, "Open", why)
	end
	return ok, why
end

for slot, base in ipairs(world.bases) do
	base.gatePrompt.Triggered:Connect(function(player)
		actions.enter(player, slot)
	end)
	base.chestPrompt.Triggered:Connect(function(player)
		actions.open(player, slot)
	end)
end
for level, arena in ipairs(world.arenas) do
	for index, gift in ipairs(arena.gifts) do
		gift.prompt.Triggered:Connect(function(player)
			actions.grab(player, level, index)
		end)
	end
end
for _, friend in ipairs(world.friends) do
	local busy = false
	friend.prompt.Triggered:Connect(function(player)
		friend.hearts:Emit(14)
		notifyEvent:FireClient(player, "Petted", { name = friend.name })
		if not busy then
			busy = true
			friend.label.Text = friend.name .. " loves you!"
			task.delay(2.5, function()
				friend.label.Text = friend.name
				busy = false
			end)
		end
	end)
end

-- Players and characters -------------------------------------------------------------

local function setAttr(session, name, value)
	if session.attrs[name] ~= value then
		session.attrs[name] = value
		session.player:SetAttribute(name, value)
	end
end

local function onCharacter(session, character)
	local humanoid = character:WaitForChild("Humanoid", 15)
	local root = character:WaitForChild("HumanoidRootPart", 15)
	if not humanoid or not root or session.player.Character ~= character or sessions[session.player] ~= session then
		return
	end
	if session.character and session.character ~= character and session.alive then
		session.alive = false
		core:characterDied(session.id, now())
	end
	session.character = character
	session.humanoid = humanoid
	session.root = root
	session.carryVisual = nil
	session.jumpPower = humanoid.JumpPower
	session.jumpHeight = humanoid.JumpHeight
	session.frozen = false

	local function group(part)
		if part:IsA("BasePart") then
			part.CollisionGroup = PLAYER_GROUP
		end
	end
	for _, part in ipairs(character:GetDescendants()) do
		group(part)
	end
	character.DescendantAdded:Connect(group)

	-- A name tag that friends can see from far away and through scenery.
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	local head = character:FindFirstChild("Head") or root
	local tagLabel, tagGui = Build.billboard(head, session.player.DisplayName, { name = "ReindeerRunTag", height = 2.6, size = UDim2.fromOffset(170, 44), maxDistance = 900, alwaysOnTop = true, richText = true })
	tagGui.StudsOffsetWorldSpace = Vector3.new(0, 2.6, 0)
	session.tag = tagLabel
	session.tagText = nil

	local function gone()
		if session.character == character and session.alive then
			session.alive = false
			core:characterDied(session.id, now())
			applyEvents()
		end
	end
	humanoid.Died:Connect(gone)
	character.AncestryChanged:Connect(function(_, parent)
		if parent == nil then
			gone()
		end
	end)

	-- let Roblox finish its own spawn placement before the rules place the player
	if not character:IsDescendantOf(workspace) then
		character.AncestryChanged:Wait()
	end
	RunService.Heartbeat:Wait()
	RunService.Heartbeat:Wait()
	if session.character ~= character or sessions[session.player] ~= session or humanoid.Health <= 0 then
		return
	end
	session.alive = true
	core:characterSpawned(session.id, now())
	applyEvents()
end

-- One line in the server log whenever somebody comes or goes or a race starts,
-- so that "were we in the same server?" can be answered afterwards.
local function logSession(what)
	local names = {}
	for _, player in ipairs(Players:GetPlayers()) do
		local p = core.players[player.UserId]
		table.insert(names, string.format("%s(%s)", player.DisplayName, p and p.racing and ("level " .. p.level) or "waiting"))
	end
	print(string.format("[ReindeerRun] sleigh %s: %s. %d here: %s. Race %d, %s.", SERVER_NAME, what, #names, table.concat(names, ", "), core.roundId, core.phase))
end

local playTogether = nil
local lookSoon = nil

local function onPlayerAdded(player)
	if sessions[player] then
		return
	end
	local session = { player = player, id = player.UserId, alive = false, attrs = {} }
	sessions[player] = session
	byId[session.id] = session
	playerData:start(player)
	core:addPlayer(session.id, player.DisplayName, now())
	applyEvents()
	logSession(player.DisplayName .. " joined")
	if lookSoon then
		lookSoon()
	end
	player.CharacterAdded:Connect(function(character)
		onCharacter(session, character)
	end)
	if player.Character then
		task.spawn(onCharacter, session, player.Character)
	end
end

local function onPlayerRemoving(player)
	local session = sessions[player]
	if not session then
		return
	end
	session.alive = false
	core:removePlayer(session.id, now())
	applyEvents()
	sessions[player] = nil
	if byId[session.id] == session then
		byId[session.id] = nil
	end
	if playTogether then
		playTogether:playerLeft(player)
	end
	logSession(player.DisplayName .. " left")
	task.spawn(playerData.release, playerData, player)
end

-- Mirroring engine state into the world ------------------------------------------------

local function syncSpeeds()
	for _, session in pairs(sessions) do
		local humanoid = session.humanoid
		if session.alive and humanoid and humanoid.Parent then
			local speed, frozen = core:desiredSpeed(session.id)
			if humanoid.WalkSpeed ~= speed then
				humanoid.WalkSpeed = speed
			end
			if frozen ~= session.frozen then
				session.frozen = frozen
				humanoid.JumpPower = frozen and 0 or (session.jumpPower or 50)
				humanoid.JumpHeight = frozen and 0 or (session.jumpHeight or 7.2)
			end
		end
	end
end

local function syncDeer()
	for level, arenaView in ipairs(world.arenas) do
		local deer = core.deer[level]
		local arena = layout.arenas[level]
		local view = arenaView.deer
		if view.x ~= deer.x or view.z ~= deer.z or view.hx ~= deer.hx or view.hz ~= deer.hz then
			view.x, view.z, view.hx, view.hz = deer.x, deer.z, deer.hx, deer.hz
			local position = Vector3.new(arena.cx + deer.x, 0.1, arena.cz + deer.z)
			view.root.CFrame = CFrame.lookAt(position, position + Vector3.new(deer.hx, 0, deer.hz))
		end
		if view.mode ~= deer.mode then
			view.mode = deer.mode
			view.model:SetAttribute("Mode", deer.mode)
			view.label.Text = string.format(DEER_LABELS[deer.mode] or "%s", Config.LEVELS[level].name)
		end
		local lane = arenaView.lane
		local showLane = deer.mode == "windup" or deer.mode == "charge"
		if showLane then
			local length = deer.laneLength or 10
			local start = Vector3.new(arena.cx + (deer.laneX or deer.x), 0.25, arena.cz + (deer.laneZ or deer.z))
			local direction = Vector3.new(deer.dirX, 0, deer.dirZ)
			if arenaView.laneStamp ~= deer.modeUntil or not arenaView.laneVisible then
				arenaView.laneStamp = deer.modeUntil
				lane.Size = Vector3.new(Config.CATCH_RADIUS * 2, 0.12, length)
				lane.CFrame = CFrame.lookAt(start, start + direction) * CFrame.new(0, 0, -length / 2)
				lane.Transparency = deer.mode == "windup" and 0.4 or 0.7
				arenaView.laneVisible = true
			end
		elseif arenaView.laneVisible then
			arenaView.laneVisible = false
			lane.Transparency = 1
		end
	end
end

local function setPartsVisible(parts, visible)
	for _, part in ipairs(parts) do
		part.Transparency = visible and 0 or 1
	end
end

local function syncGifts()
	for level, arenaView in ipairs(world.arenas) do
		for index, giftView in ipairs(arenaView.gifts) do
			local visible = core.gifts[level][index].owner == nil
			if giftView.visible ~= visible then
				giftView.visible = visible
				setPartsVisible(giftView.parts, visible)
				giftView.prompt.Enabled = visible
				giftView.glow.Enabled = visible
			end
		end
	end
end

local function syncCarryVisual(session, p)
	local state = core:carryState(session.id)
	local wants = state == "Carrying" and session.alive and session.root and session.root.Parent
	if wants and not (session.carryVisual and session.carryVisual.Parent) then
		local spot = p and p.gift and layout.arenas[p.gift.level].gifts[p.gift.index]
		local daring = spot and spot.daring
		local present = Props.present(nil, session.root.CFrame * CFrame.new(0, 3.3, 0), 1.9, daring and Build.rgb(214, 50, 60) or Build.rgb(46, 160, 98), daring and Build.rgb(255, 210, 80) or Build.rgb(250, 250, 255))
		present.model.Name = "CarriedPresent"
		for _, part in ipairs(present.parts) do
			part.Anchored = false
			part.Massless = true
			part.CanCollide = false
			part.CanQuery = false
			Build.weld(session.root, part)
		end
		present.model.Parent = session.character
		session.carryVisual = present.model
	elseif not wants and session.carryVisual then
		session.carryVisual:Destroy()
		session.carryVisual = nil
	end
end

local function syncBases()
	local owners = {}
	for id, p in pairs(core.players) do
		if p.racing and p.slot then
			owners[p.slot] = p
		end
	end
	for slot, base in ipairs(world.bases) do
		local p = owners[slot]
		local title = p and (p.name .. "'s Workshop") or ("Workshop " .. slot)
		if base.titleText ~= title then
			base.titleText = title
			base.sign.Text = title
		end
		local gateText = "TRAVEL GATE"
		if p and core.phase == "Racing" then
			gateText = string.format("TRAVEL GATE\nLevel %d: %s", p.level, Config.LEVELS[p.level].name)
		end
		if base.gateText ~= gateText then
			base.gateText = gateText
			base.gateLabel.Text = gateText
		end
		local secured = p ~= nil and p.gift ~= nil and p.secured == true
		if base.securedVisible ~= secured then
			base.securedVisible = secured
			setPartsVisible(base.secured.parts, secured)
			base.chestLabel.Text = secured and "OPEN ME!" or "TOY CHEST"
		end
		-- toy shelf
		local toys = p and p.toys or {}
		local reset = #toys < #base.shown
		if not reset then
			for i, key in ipairs(base.shown) do
				if toys[i] ~= key then
					reset = true
					break
				end
			end
		end
		if reset then
			base.toys:ClearAllChildren()
			base.shown = {}
		end
		for i = #base.shown + 1, #toys do
			local slotFrame = base.slots[((i - 1) % #base.slots) + 1]
			ToyModels.build(base.toys, toys[i], slotFrame, 1.15)
			base.shown[i] = toys[i]
		end
	end
end

local lastPhase = nil
local function syncGlobals()
	if remotes:GetAttribute("Phase") ~= core.phase then
		remotes:SetAttribute("Phase", core.phase)
	end
	if remotes:GetAttribute("Deadline") ~= core.deadline then
		remotes:SetAttribute("Deadline", core.deadline)
	end
	if remotes:GetAttribute("Practice") ~= core.practice then
		remotes:SetAttribute("Practice", core.practice)
	end
	if remotes:GetAttribute("RoundId") ~= core.roundId then
		remotes:SetAttribute("RoundId", core.roundId)
	end
	if remotes:GetAttribute("RaceEndsAt") ~= core.raceEndsAt then
		remotes:SetAttribute("RaceEndsAt", core.raceEndsAt)
	end
	if lastPhase ~= core.phase then
		lastPhase = core.phase
		logSession("now " .. core.phase)
		remotes:SetAttribute("WinnerName", core.winnerName or "")
		remotes:SetAttribute("EndReason", core.endReason or "")
		local okJson, json = pcall(function()
			return HttpService:JSONEncode(core.standings or {})
		end)
		remotes:SetAttribute("Standings", okJson and json or "[]")
	end
end

local function syncPlayers()
	for _, session in pairs(sessions) do
		local p = core.players[session.id]
		if p then
			setAttr(session, "RRRacing", p.racing == true)
			setAttr(session, "RRSlot", p.slot or 0)
			setAttr(session, "RRLevel", p.level)
			setAttr(session, "RRCompleted", p.completed)
			setAttr(session, "RRLives", p.lives)
			setAttr(session, "RRSpeed", p.speed)
			setAttr(session, "RRGrace", p.grace)
			setAttr(session, "RRToys", table.concat(p.toys, ","))
			setAttr(session, "RRCarry", core:carryState(session.id))
			setAttr(session, "RRInArena", p.inArena == true)
			setAttr(session, "RRTimeoutUntil", p.timeoutUntil)
			setAttr(session, "RRObjective", core:objective(session.id))
			syncCarryVisual(session, p)
			if session.tag and session.tag.Parent then
				local text = session.player.DisplayName
				if p.racing and core.phase == "Racing" then
					local triple = Config.BASE_COLORS[((p.slot or 1) - 1) % #Config.BASE_COLORS + 1]
					text = string.format('<font color="#%02X%02X%02X">●</font> %s  <font color="#FFD250">%d</font> <font color="#FF5A6A">%s</font>', triple[1], triple[2], triple[3], text, p.level, string.rep("♥", p.lives))
				end
				if session.tagText ~= text then
					session.tagText = text
					session.tag.Text = text
				end
			end
		end
	end
end

local slowClock = 0
RunService.Heartbeat:Connect(function(dt)
	local positions = {}
	for _, session in pairs(sessions) do
		positions[session.id] = positionOf(session)
	end
	core:step(now(), dt, positions)
	applyEvents()
	syncSpeeds()
	syncDeer()
	slowClock = slowClock + dt
	if slowClock >= 0.1 then
		slowClock = 0
		syncGlobals()
		syncGifts()
		syncPlayers()
		syncBases()
	end
end)

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, player)
end

-- Play Together: on Roblox's own servers, a newer server sends its players to
-- the oldest one, so a family always ends up in the same game.
do
	local RunServiceIsStudio = RunService:IsStudio()
	local whyOff = nil
	if Config.PLAY_TOGETHER ~= true then
		whyOff = "switched off in Config"
	elseif RunServiceIsStudio or game.JobId == "" then
		whyOff = "not used in Studio"
	elseif game.PrivateServerId ~= "" then
		whyOff = "not used in private servers"
	end
	local map = nil
	if not whyOff then
		local ok, result = pcall(function()
			return game:GetService("MemoryStoreService"):GetSortedMap(Config.PLAY_TOGETHER_MEMORY_NAME)
		end)
		if ok then
			map = result
		else
			whyOff = "shared memory is not available: " .. tostring(result)
		end
	end
	local TeleportService = game:GetService("TeleportService")
	playTogether = PlayTogether.new({
		enabled = whyOff == nil,
		id = game.JobId,
		started = os.time(),
		capacity = Players.MaxPlayers,
		entrySeconds = Config.PLAY_TOGETHER_LOOK_SECONDS * 3,
		store = {
			set = function(key, value, seconds)
				map:SetAsync(key, value, seconds)
			end,
			remove = function(key)
				map:RemoveAsync(key)
			end,
			list = function()
				return map:GetRangeAsync(Enum.SortDirection.Ascending, 100)
			end,
		},
		getPlayers = function()
			local list = Players:GetPlayers()
			table.sort(list, function(a, b)
				local pa, pb = core.players[a.UserId], core.players[b.UserId]
				return (pa and pa.joinSeq or 0) < (pb and pb.joinSeq or 0)
			end)
			return list
		end,
		hopsOf = function(player)
			local ok, data = pcall(function()
				return player:GetJoinData().TeleportData
			end)
			return ok and type(data) == "table" and tonumber(data.rrHops) or 0
		end,
		teleport = function(player, serverId, hops)
			local options = Instance.new("TeleportOptions")
			options.ServerInstanceId = serverId
			options:SetTeleportData({ rrHops = hops })
			TeleportService:TeleportAsync(game.PlaceId, { player }, options)
		end,
		notify = function(player, kind, data)
			if kind == "Gathering" then
				data = { name = sleighName(data.home) }
			end
			notifyEvent:FireClient(player, kind, data)
		end,
		log = function(message)
			warn("[ReindeerRun] play together: " .. message)
		end,
	})
	local lastStatus = nil
	local function look()
		local status = playTogether:beat()
		if status ~= lastStatus then
			lastStatus = status
			remotes:SetAttribute("Together", status)
			print(string.format("[ReindeerRun] play together: sleigh %s is '%s' (%d server(s) seen, home is %s)%s", SERVER_NAME, status, playTogether.seen, sleighName(playTogether.homeId), playTogether.lastError and (" - " .. playTogether.lastError) or ""))
		end
	end
	if whyOff then
		print("[ReindeerRun] play together: " .. whyOff .. ".")
	else
		TeleportService.TeleportInitFailed:Connect(function(player, result, message)
			playTogether:teleportFailed(player, tostring(result) .. " " .. tostring(message))
		end)
		local looking = false
		lookSoon = function()
			task.delay(Config.PLAY_TOGETHER_FIRST_LOOK_SECONDS, function()
				if not looking then
					looking = true
					pcall(look)
					looking = false
				end
			end)
		end
		task.spawn(function()
			while true do
				task.wait(Config.PLAY_TOGETHER_LOOK_SECONDS)
				if not looking then
					looking = true
					pcall(look)
					looking = false
				end
			end
		end)
		game:BindToClose(function()
			playTogether:close()
		end)
		if #Players:GetPlayers() > 0 then
			lookSoon()
		end
	end
end

-- Save lifetime stats now and then, and when the server closes.
if playerData:isSaving() then
	task.spawn(function()
		while true do
			task.wait(Config.SAVE_INTERVAL_SECONDS)
			playerData:saveAll()
		end
	end)
	game:BindToClose(function()
		-- saves everybody at once and waits for the writes (bounded)
		playerData:shutdown(Config.SHUTDOWN_SAVE_SECONDS)
	end)
end

-- Test access ---------------------------------------------------------------------------

if Hooks then
	Hooks.core = core
	Hooks.world = world
	Hooks.layout = layout
	Hooks.config = Config
	Hooks.sessions = sessions
	Hooks.actions = actions
	Hooks.notifyEvent = notifyEvent
	Hooks.playTogether = playTogether
	Hooks.serverName = SERVER_NAME
end

print(string.format("[ReindeerRun] v%s ready: %d reindeer levels, %d bases, lifetime stats %s.", Config.VERSION, #Config.LEVELS, #world.bases, playerData:isSaving() and "saved between visits" or ("this visit only - saving " .. playerData.reason)))

if testArgs then
	local okTest, err = pcall(function()
		require(tests:WaitForChild("PlaySession")).run(testArgs)
	end)
	if not okTest then
		warn("[ReindeerRun] play-session test crashed: " .. tostring(err))
		Hooks.crashed = "play-session test crashed: " .. tostring(err)
		if Hooks.fail then
			Hooks.fail(Hooks.crashed) -- Tests/TestWatchdog ends the session with a failure
		end
	end
elseif tests and RunService:IsStudio() and Config.STUDIO_SELF_TEST then
	task.spawn(function()
		task.wait(1)
		local okRun, summary = pcall(function()
			return require(tests:WaitForChild("TestRunner")).runUnit()
		end)
		if not okRun then
			warn("[ReindeerRun] rule self-test could not run: " .. tostring(summary))
		elseif summary.failed > 0 then
			warn(string.format("[ReindeerRun] rule self-test: %d passed, %d FAILED", summary.passed, summary.failed))
			for _, failure in ipairs(summary.failures) do
				warn("  " .. failure)
			end
		else
			print(string.format("[ReindeerRun] rule self-test: all %d rule checks passed.", summary.passed))
		end
	end)
end
