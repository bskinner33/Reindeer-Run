--[[
	Reindeer Run - main server script.

	This script owns no rules. It builds the world, watches players and
	characters, forwards ProximityPrompt triggers to the rule engine
	(RaceCore), applies what the engine decides (teleports, messages, stats)
	and mirrors the engine's state into the world and into attributes that
	the client HUD reads.

	Client -> server input is limited to Roblox ProximityPrompts and ONE
	remote event, "Press" (a button on the screen was pressed). It carries one
	short word and nothing else: the name of a power, "Open" (the OPEN PRESENT
	button) or "Ready" (READY TO RACE). The rule engine decides whether that
	player has the power and whether it has rested; whether they have a present
	that the rules saw them carry to safety; and who is in the next race.

	AI racers (server/Rivals) fill the places no person is using. They are
	not Roblox players: each is a figure made of parts that this script moves to
	where Rivals says it is, and its position goes to the rule engine together
	with the players' positions. No client can speak for one.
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
local Rivals = require(script.Parent:WaitForChild("Rivals"))
local PlayerData = require(script.Parent:WaitForChild("PlayerData"))
local Achievements = require(script.Parent:WaitForChild("Achievements"))
local worldFolder = script.Parent:WaitForChild("World")
local WorldBuilder = require(worldFolder:WaitForChild("WorldBuilder"))
local ToyModels = require(shared:WaitForChild("ToyModels"))
local Props = require(worldFolder:WaitForChild("Props"))
local RivalModel = require(worldFolder:WaitForChild("RivalModel"))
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
-- which presents are out differs from server to server and from race to race
local seed = testArgs and (tonumber(testArgs.seed) or 1) or (os.time() % 100000 + 1)
for i = 1, #game.JobId do
	seed = (seed * 31 + string.byte(game.JobId, i)) % 1000003
end
local core = RaceCore.new(Config, layout, function()
	return rng:NextNumber()
end, seed)
local playerData = PlayerData.new(Config)
-- the AI racers: what they decide and where they walk (their figures are further down)
local rivals = Rivals.new(Config, layout, core, seed)
local rivalViews = {} -- [id] = the figure of one AI racer
local rivalFolder = Instance.new("Folder")
rivalFolder.Name = "ReindeerRunRivals"
rivalFolder.Parent = workspace

local remotes = Instance.new("Folder")
remotes.Name = "ReindeerRunRemotes"
local notifyEvent = Instance.new("RemoteEvent")
notifyEvent.Name = "Notify"
notifyEvent.Parent = remotes
local pressEvent = Instance.new("RemoteEvent")
pressEvent.Name = "Press"
pressEvent.Parent = remotes
remotes:SetAttribute("Version", Config.VERSION)
remotes:SetAttribute("LevelCount", #Config.LEVELS)
remotes:SetAttribute("Phase", "Waiting")
remotes:SetAttribute("Saving", playerData:isSaving())
remotes:SetAttribute("TestMode", testArgs ~= nil)
remotes:SetAttribute("TestMenu", testArgs ~= nil and testArgs.menu == true) -- test sessions skip the main menu unless they ask for it
remotes:SetAttribute("RivalsOn", core:rivalsOn()) -- are workshops without a person given to AI racers?
remotes:SetAttribute("Rivals", "[]") -- the AI racers that are here, for the standings on every screen
remotes:SetAttribute("Lobby", Config.LOBBY_READY ~= false) -- is a race only for people who pressed READY TO RACE?
remotes:SetAttribute("PeopleHere", 0)
remotes:SetAttribute("PeopleReady", 0)

-- Which server a player lands in is Roblox's business alone: its normal
-- matchmaking, "Join friend", invitations and private servers. This script never
-- moves anybody between servers, and every server runs its own races.
--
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
remotes:SetAttribute("PrivateServer", game.PrivateServerId ~= "")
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
	leapwind = "%s: POUNCE! Leave the ring!",
	leap = "%s: BOING!",
	recover = "%s: phew...",
	doze = "%s  Zzz... (lullaby)",
	search = "%s: where did you go?",
	beamwind = "%s: his antlers are glowing...",
	beam = "%s is searching with his light!",
	["return"] = "%s is going back to bed",
}
-- the animations know these poses; the new moves borrow the nearest one
local DEER_POSE = { search = "waking", leapwind = "windup", leap = "charge", doze = "sleep", beamwind = "waking", beam = "waking" }

-- A name shown in a label that understands colour tags: shown as it is written.
local function plainName(name)
	return (string.gsub(name, "[&<>]", { ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;" }))
end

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
	-- Instance streaming: ask Roblox to send that part of the world to the
	-- player's device first (their screen pauses for a moment if it is not there yet).
	if workspace.StreamingEnabled then
		local player = session.player
		task.spawn(function()
			pcall(function()
				player:RequestStreamAroundAsync(position, 4)
			end)
		end)
	end
end

-- AI racers' figures -----------------------------------------------------------------

local function addRivalFigure(e)
	if rivalViews[e.id] then
		return
	end
	for _, entry in ipairs(Config.RIVAL_ROSTER) do
		if entry.key == e.key then
			-- built out of sight; it is moved to where the racer is in the same step
			local view = RivalModel.build(rivalFolder, entry, CFrame.new(0, -60, 0))
			view.entry = entry
			view.toys = 0
			rivalViews[e.id] = view
			return
		end
	end
end

local function removeRivalFigure(id)
	local view = rivalViews[id]
	if view then
		rivalViews[id] = nil
		view.model:Destroy() -- (a present it was carrying is part of the figure, and goes with it)
	end
end

local function applyEvents()
	for _, e in ipairs(core:drainEvents()) do
		local session = e.id and byId[e.id]
		if e.type == "rival" then
			rivals:handle(e)
			if e.action == "joined" then
				addRivalFigure(e)
			else
				removeRivalFigure(e.id)
			end
		elseif rivals:handle(e) then
			-- the game placing an AI racer somewhere: Rivals knows, the figure follows
		elseif e.type == "teleport" then
			if session then
				teleport(session, e)
			end
		elseif e.type == "respawn" then
			-- a character that will not go where the game puts it is replaced
			if session and session.player.Parent then
				local who = session.player
				task.spawn(function()
					pcall(function()
						who:LoadCharacter()
					end)
				end)
			end
		elseif e.type == "notify" then
			if session and session.player.Parent then
				notifyEvent:FireClient(session.player, e.kind, e.data)
			end
			if e.kind == "ToyFound" and session then
				-- the present bursts open where the racer stands (everybody sees it),
				-- and the toy goes on the shelf of their workshop
				session.openedAt = now()
				local root = session.root
				if session.alive and root and root.Parent then
					Props.openBurst(root, e.data and e.data.tier)
				end
				local p = core.players[e.id]
				local base = p and p.slot and world.bases[p.slot]
				if base then
					base.burst:Emit(40)
				end
			end
		elseif e.type == "stat" then
			if session then
				local who = session.player
				playerData:apply(who, e.key, e.amount, e.mode)
				-- trophies: little pictures in the Toy Book, nothing else
				local earned = Achievements.newlyEarned(Config, function(key)
					return playerData:get(who, key)
				end)
				for _, trophy in ipairs(earned) do
					playerData:apply(who, "Ach:" .. trophy.key, 1, "max")
					if who.Parent then
						notifyEvent:FireClient(who, "Trophy", { key = trophy.key })
					end
				end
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

-- "No" answers are for the player's screen. A client that hammers the server
-- with requests gets at most a few of them a second.
local denyCount = {} -- [Player] = { second, count }
local function deny(player, action, reason)
	if Hooks then
		Hooks.lastDenied[player] = { action = action, reason = reason, at = os.clock() }
	end
	local second = math.floor(os.clock())
	local seen = denyCount[player]
	if not seen or seen.second ~= second then
		seen = { second = second, count = 0 }
		denyCount[player] = seen
	end
	seen.count = seen.count + 1
	if seen.count <= 4 then
		notifyEvent:FireClient(player, "Denied", { action = action, reason = reason })
	end
end

-- ProximityPrompts are fired by Roblox when a player holds one, but a modified
-- client can fire them as fast as it likes: more than a few a second are dropped
-- before they reach the rules (which would refuse them anyway).
local promptClock = {} -- [Player] = { second, count }
local function promptAllowed(player)
	local second = math.floor(os.clock())
	local seen = promptClock[player]
	if not seen or seen.second ~= second then
		seen = { second = second, count = 0 }
		promptClock[player] = seen
	end
	seen.count = seen.count + 1
	return seen.count <= 6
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

function actions.open(player)
	local session = sessions[player]
	if not session then
		return false, "NoSession"
	end
	local ok, why = core:requestOpen(session.id, positionOf(session), now())
	applyEvents()
	if not ok then
		deny(player, "Open", why)
	end
	return ok, why
end

function actions.ready(player)
	local session = sessions[player]
	if not session then
		return false, "NoSession"
	end
	local ok, why = core:requestReady(session.id, now())
	applyEvents()
	if not ok then
		deny(player, "Ready", why)
	end
	return ok, why
end

function actions.power(player, name)
	local session = sessions[player]
	if not session then
		return false, "NoSession"
	end
	local ok, why = core:requestPower(session.id, name, now())
	applyEvents()
	if not ok then
		deny(player, "Power", why)
	end
	return ok, why
end

-- The only thing a client may ask for directly: "I pressed this button". The
-- message is one short word - the name of a power, "Open" or "Ready" - and
-- nothing else: no position, no present, no toy, no level. Anything that is
-- not a short word is dropped, presses are rate-limited, and the rule engine
-- checks the rest against what the server itself has seen. Nothing else a
-- client sends is read.
-- (Roblox keeps messages sent to a channel nobody listens on, so the
-- server-to-client channel throws away, unread, anything sent up it.)
notifyEvent.OnServerEvent:Connect(function() end)
local lastPowerAsk = {}
pressEvent.OnServerEvent:Connect(function(player, name)
	if type(name) ~= "string" or #name > 24 then
		return
	end
	local t = os.clock()
	if t - (lastPowerAsk[player] or 0) < 0.15 then
		return
	end
	lastPowerAsk[player] = t
	if name == "Open" then
		actions.open(player)
	elseif name == "Ready" then
		actions.ready(player)
	else
		actions.power(player, name)
	end
end)

for level, arena in ipairs(world.regions) do
	for index, gift in ipairs(arena.gifts) do
		gift.prompt.Triggered:Connect(function(player)
			if promptAllowed(player) then
				actions.grab(player, level, index)
			end
		end)
	end
end
for _, friend in ipairs(world.friends) do
	local busy = false
	friend.prompt.Triggered:Connect(function(player)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local at = friend.prompt.Parent
		if not promptAllowed(player) or not root or not at or not at:IsA("BasePart") or (root.Position - at.Position).Magnitude > Config.INTERACT_RANGE + 6 then
			return
		end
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
	-- six characters at most: everybody always sees where their friends are
	pcall(function()
		character.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	end)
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
	-- (on the root part: Roblox swaps the head when the avatar's looks arrive, and the tag would go with it)
	-- (hidden behind walls like anything else; each device fades the far ones and
	-- keeps two tags from lying on top of each other: client/NameTags)
	local tagLabel, tagGui = Build.billboard(root, plainName(session.player.DisplayName), { name = "ReindeerRunTag", height = 5.1, size = UDim2.fromOffset(170, 44), maxDistance = 150, alwaysOnTop = true, richText = true })
	tagGui.StudsOffsetWorldSpace = Vector3.new(0, 4.4, 0)
	game:GetService("CollectionService"):AddTag(tagGui, "ReindeerRunNameTag")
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

-- How long the rules take (see the heartbeat at the end of this script).
local perf = { steps = 0, total = 0, worst = 0, allSteps = 0, allTotal = 0, allWorst = 0, searches = 0, rivalErrors = 0 }

-- The AI racers must never stop the race for people: if their code fails, the
-- failure is counted and written to the log (three times at most) and the rules carry on.
local function rivalsFailed(err)
	perf.rivalErrors = perf.rivalErrors + 1
	if perf.rivalErrors <= 3 then
		warn("[ReindeerRun] AI racers: " .. tostring(err))
	end
end

-- One line in the server log whenever somebody comes or goes or a race starts.
-- Numbers only: no names or ids of players are written to the log.
local function logSession(what)
	local here, racing, ai = 0, 0, 0
	for _, player in ipairs(Players:GetPlayers()) do
		here = here + 1
		local p = core.players[player.UserId]
		if p and p.racing then
			racing = racing + 1
		end
	end
	for _ in pairs(rivalViews) do
		ai = ai + 1
	end
	-- "too fast" counts how often the movement checks stepped in since this server
	-- started (teleport check / pace check). With honest players both stay at 0.
	-- "Rules" is how long one step of the rules and the AI racers took on this server
	-- since the last line: the average and the longest, in thousandths of a second.
	local average = perf.steps > 0 and perf.total / perf.steps * 1000 or 0
	print(string.format("[ReindeerRun] sleigh %s: %s. %d here, %d racing, %d AI racers. Race %d, %s. Too fast: %d/%d. Rules: %.2f ms, longest %.1f ms.", SERVER_NAME, what, here, racing, ai, core.roundId, core.phase, core.tooFast.budget, core.tooFast.pace, average, perf.worst * 1000))
	perf.steps, perf.total, perf.worst = 0, 0, 0
end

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
	logSession("a player joined")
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
	lastPowerAsk[player] = nil
	denyCount[player] = nil
	promptClock[player] = nil
	if byId[session.id] == session then
		byId[session.id] = nil
	end
	logSession("a player left")
	task.spawn(playerData.release, playerData, player)
end

-- Mirroring engine state into the world ------------------------------------------------

local function syncSpeeds()
	for _, session in pairs(sessions) do
		local humanoid = session.humanoid
		if session.alive and humanoid and humanoid.Parent then
			local speed, frozen = core:desiredSpeed(session.id, now())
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
	local t = now()
	for level, view in ipairs(world.regions) do
		local deer = core.deer[level]
		local region = layout.regions[level]
		local body = view.deer
		local height = deer.height or 0
		if body.x ~= deer.x or body.z ~= deer.z or body.hx ~= deer.hx or body.hz ~= deer.hz or body.height ~= height then
			body.x, body.z, body.hx, body.hz, body.height = deer.x, deer.z, deer.hx, deer.hz, height
			local at = region.toWorld(deer.x, 0, deer.z)
			local ahead = region.toWorld(deer.x + deer.hx, 0, deer.z + deer.hz)
			local position = Vector3.new(at.x, 0.1 + height, at.z)
			body.root.CFrame = CFrame.lookAt(position, Vector3.new(ahead.x, 0.1 + height, ahead.z))
		end
		if body.mode ~= deer.mode then
			body.mode = deer.mode
			body.model:SetAttribute("Mode", DEER_POSE[deer.mode] or deer.mode)
			body.model:SetAttribute("Doing", deer.mode)
			body.label.Text = string.format(DEER_LABELS[deer.mode] or "%s", Config.LEVELS[level].name)
		end
		local slowed = t < (deer.slowUntil or 0)
		if body.slowed ~= slowed then
			body.slowed = slowed
			body.model:SetAttribute("Slowed", slowed)
		end

		-- the lane a charge will take
		local lane = view.lane
		if deer.mode == "windup" or deer.mode == "charge" then
			if view.laneStamp ~= deer.modeUntil or not view.laneVisible then
				view.laneStamp = deer.modeUntil
				local length = deer.laneLength or 10
				local fromX, fromZ = deer.laneX or deer.x, deer.laneZ or deer.z
				local a = region.toWorld(fromX, 0, fromZ)
				local b = region.toWorld(fromX + deer.dirX * length, 0, fromZ + deer.dirZ * length)
				lane.Size = Vector3.new(Config.CATCH_RADIUS * 2, 0.12, length)
				lane.CFrame = CFrame.lookAt(Vector3.new(a.x, 0.25, a.z), Vector3.new(b.x, 0.25, b.z)) * CFrame.new(0, 0, -length / 2)
				lane.Transparency = deer.mode == "windup" and 0.35 or 0.7
				view.laneVisible = true
			end
		elseif view.laneVisible then
			view.laneVisible = false
			lane.Transparency = 1
		end

		-- the searchlight's patch of light (Beacon): dim while his antlers brighten,
		-- showing where the sweep will start, then bright and turning with the light
		local beam = view.beam
		if beam then
			local searching = deer.mode == "beamwind" or deer.mode == "beam"
			if searching then
				-- (the light points where the rules say, which is not always where he is walking)
				local angle = deer.beamAngle or math.atan2(deer.hx, deer.hz)
				local at = region.toWorld(deer.x, 0, deer.z)
				local ahead = region.toWorld(deer.x + math.sin(angle), 0, deer.z + math.cos(angle))
				local apex = Vector3.new(at.x, 0.3, at.z)
				local d = Vector3.new(ahead.x - at.x, 0, ahead.z - at.z).Unit
				local right = d:Cross(Vector3.yAxis)
				for side = 1, 2 do
					local n = side == 1 and right or -right
					beam[side].CFrame = CFrame.fromMatrix(apex + d * (beam.length / 2) + n * (beam.half / 2), n:Cross(d), n, d)
				end
				local dim = deer.mode == "beamwind"
				if view.beamVisible ~= deer.mode then
					view.beamVisible = deer.mode
					for side = 1, 2 do
						beam[side].Transparency = dim and 0.88 or 0.62
					end
					if body.searchlight then
						body.searchlight.Enabled = true
						body.searchlight.Brightness = dim and 1.2 or 3
					end
				end
			elseif view.beamVisible then
				view.beamVisible = false
				for side = 1, 2 do
					beam[side].Transparency = 1
				end
				if body.searchlight then
					body.searchlight.Enabled = false
				end
			end
		end

		-- the ring a pounce will land in
		local ring = view.ring
		if deer.mode == "leapwind" or deer.mode == "leap" then
			if view.ringStamp ~= deer.modeUntil or not view.ringVisible then
				view.ringStamp = deer.modeUntil
				local radius = Config.LEVELS[level].leap.radius
				local c = region.toWorld(deer.leapX, 0, deer.leapZ)
				ring.Size = Vector3.new(0.14, radius * 2, radius * 2)
				ring.CFrame = CFrame.new(c.x, 0.24, c.z) * CFrame.Angles(0, 0, math.rad(90))
				ring.Transparency = deer.mode == "leapwind" and 0.35 or 0.65
				view.ringVisible = true
			end
		elseif view.ringVisible then
			view.ringVisible = false
			ring.Transparency = 1
		end
	end
end

local function setPartsVisible(parts, visible)
	for _, part in ipairs(parts) do
		part.Transparency = visible and 0 or 1
	end
end

local function syncGifts()
	for level, view in ipairs(world.regions) do
		for index, giftView in ipairs(view.gifts) do
			local gift = core.gifts[level][index]
			local visible = gift.out and gift.owner == nil
			if giftView.visible ~= visible then
				giftView.visible = visible
				setPartsVisible(giftView.parts, visible)
				giftView.prompt.Enabled = visible
				giftView.glow.Enabled = visible
				if giftView.sparkles then
					giftView.sparkles.Enabled = visible
				end
			end
		end
	end
end

local function syncCarryVisual(session, p)
	-- the present stays in their hands until it is opened (it used to wait at a toy chest)
	local state = core:carryState(session.id)
	local wants = state ~= "None" and session.alive and session.root and session.root.Parent
	if wants and not (session.carryVisual and session.carryVisual.Parent) then
		local look = WorldBuilder.TIER_LOOK[p and p.gift and p.gift.tier or "green"] or WorldBuilder.TIER_LOOK.green
		local present = Props.present(nil, session.root.CFrame * CFrame.new(0, 3.3, 0), 1.9, look.box, look.ribbon)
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

-- The AI racers' figures go where server/Rivals says the racers are (every step).
local function syncRivalFigures()
	for id, view in pairs(rivalViews) do
		local bot = rivals:view(id)
		if bot and bot.x then
			if view.x ~= bot.x or view.z ~= bot.z or view.y ~= bot.y or view.fx ~= bot.fx or view.fz ~= bot.fz then
				view.x, view.y, view.z, view.fx, view.fz = bot.x, bot.y, bot.z, bot.fx, bot.fz
				local position = Vector3.new(bot.x, bot.y - layout.spawnHeight + 0.1, bot.z)
				view.root.CFrame = CFrame.lookAt(position, position + Vector3.new(bot.fx, 0, bot.fz))
			end
			if view.mode ~= bot.mode then
				view.mode = bot.mode
				view.model:SetAttribute("Mode", bot.mode)
			end
			-- the Star Mark shows on an AI racer as it does on a person
			local record = core.players[id]
			local marked = record ~= nil and record.markUntil ~= nil and now() < record.markUntil
			if view.marked ~= marked then
				view.marked = marked
				view.model:SetAttribute("Marked", marked)
			end
		end
	end
end

-- Their name tags, the presents they carry, and the list every screen shows (ten times a second).
local rivalsJson = "[]"
local function syncRivalInfo()
	local rows = {}
	for id, view in pairs(rivalViews) do
		local p = core.players[id]
		if p then
			local racing = p.racing == true and core.phase == "Racing"
			table.insert(rows, { name = p.name, racing = p.racing == true, slot = p.slot or 0, pad = p.pad or 0, level = p.level, completed = p.completed, lives = p.lives, seq = p.joinSeq })
				-- the present it is carrying, held over its head until it is opened
			local tier = p.gift and p.gift.tier or nil
			if view.carryTier ~= tier then
				view.carryTier = tier
				if view.carryVisual then
					view.carryVisual:Destroy()
					view.carryVisual = nil
				end
				if tier then
					local look = WorldBuilder.TIER_LOOK[tier] or WorldBuilder.TIER_LOOK.green
					local present = Props.present(nil, view.root.CFrame * CFrame.new(0, 6.3, -0.3), 1.9, look.box, look.ribbon)
					present.model.Name = "CarriedPresent"
					for _, part in ipairs(present.parts) do
						part.Anchored = false
						part.Massless = true
						part.CanCollide = false
						part.CanQuery = false
						Build.weld(view.torso, part) -- (the body: each device moves it smoothly)
					end
					present.model.Parent = view.model
					view.carryVisual = present.model
				end
			end
				-- a new toy: the same burst of sparkles a person's present gives
			if #p.toys > view.toys then
				Props.openBurst(view.root, nil, 3.5)
				view.joy = (view.joy or 0) + 1
				view.model:SetAttribute("Joy", view.joy) -- its figure jumps for joy
				if p.slot and world.bases[p.slot] then
					world.bases[p.slot].burst:Emit(40)
				end
			end
			view.toys = #p.toys
			-- it pressed one of its toy buttons: its figure waves the toy
			local bot = rivals:view(id)
			local casts = bot and bot.casts or 0
			if view.casts ~= casts then
				view.casts = casts
				view.model:SetAttribute("Cast", casts)
				view.model:SetAttribute("CastPower", bot and bot.lastPower or "")
			end
			local text = plainName(view.entry.name)
			if racing then
				local triple = Config.BASE_COLORS[((p.slot or 1) - 1) % #Config.BASE_COLORS + 1]
				text = string.format('<font color="#%02X%02X%02X">●</font> %s  <font color="#FFD250">%d</font> <font color="#FF5A6A">%s</font>', triple[1], triple[2], triple[3], text, p.level, string.rep("♥", p.lives))
			end
			text = text .. '<br/><font color="#A8D8FF">AI racer</font>'
			if view.tagText ~= text then
				view.tagText = text
				view.label.Text = text
			end
		end
	end
	table.sort(rows, function(a, b)
		return a.seq < b.seq
	end)
	local okJson, json = pcall(function()
		return HttpService:JSONEncode(rows)
	end)
	json = okJson and json or "[]"
	if json ~= rivalsJson then
		rivalsJson = json
		remotes:SetAttribute("Rivals", json)
	end
end

local function syncBases()
	local owners = {}
	for _, p in pairs(core.players) do
		if p.racing and p.slot then
			owners[p.slot] = p
		end
	end
	for slot, base in ipairs(world.bases) do
		local p = owners[slot]
		local title = p and (p.name .. "'s Toys") or ("Trophy Room " .. slot)
		if base.titleText ~= title then
			base.titleText = title
			base.sign.Text = title
			base.flagLabel.Text = p and p.name or ""
		end
		-- the decoy this racer has dropped, if any
		local decoy = p and p.decoy or nil
		local view = base.decoy
		local stamp = decoy and decoy.untilAt or nil
		if view.stamp ~= stamp then
			view.stamp = stamp
			view.root.CFrame = decoy and CFrame.new(decoy.wx, 1.4, decoy.wz) or view.rest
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

-- rc4 screen: the walkable way from a racer to where their arrow points, as a few
-- corners for the sparkle trail and the arrow on that racer's own screen
-- (RRPath: "x,z;x,z;..." in studs, the first being where the racer was when it
-- was worked out and the last the goal; "" when there is nowhere to point). It is read-only: worked out from the same maps
-- the reindeer and the AI racers use (shared/Nav, layout.route), it changes
-- nothing in the race, and nothing a device sends is read for it.
--   in the village     layout.route: along the ring road and round the winners' podium
--   in a territory     round the walls, by the ways a player fits through
-- Cheap by design: a way is worked out again only when the goal changes or the
-- racer has walked GUIDE_STEP studs; a straight line that is free needs no
-- search; and at most one search is made in any one sync, each racer at most
-- three a second (the AI racers' own limit is one search per update). The
-- longest search measured in a test session took 0.6 ms.
local GuideNav = require(shared:WaitForChild("Nav"))
local GUIDE_CORNERS = Config.SCREEN_TRAIL_CORNERS or 12 -- corners sent (the trail on a device has this many pieces)
local GUIDE_STEP = 3 -- studs a racer walks before their way is looked at again
local GUIDE_SEARCH_SECONDS = 0.35
local GUIDE_SEARCH_LIMIT = 30000 -- squares looked at, at most, in one search (as for the AI racers)
local guideSearches = 0 -- searches in this sync
local guideCounts = { searches = 0, straight = 0, worst = 0 } -- since the server started (for the tests' report; worst = the longest search, in seconds)

-- Adds the corners of the way from (lx, lz) to (tx, tz) inside a region to
-- `out` (world points). Returns false if it has to wait for its turn to search.
local function guideInRegion(session, region, lx, lz, tx, tz, t, out)
	local nav = region.nav
	local gx, gz = GuideNav.nearestFree(nav, "player", tx, tz, 4)
	tx, tz = gx or tx, gz or tz
	local sx, sz = GuideNav.nearestFree(nav, "player", lx, lz, 3)
	if not sx or GuideNav.clear(nav, "player", sx, sz, tx, tz) then
		-- nothing in the way (or the racer is off this map): straight there
		guideCounts.straight = guideCounts.straight + 1
		table.insert(out, region.toWorld(sx or lx, 0, sz or lz))
		table.insert(out, region.toWorld(tx, 0, tz))
		return true
	end
	if guideSearches >= 1 or t < (session.guideSearchAt or 0) then
		return false
	end
	table.insert(out, region.toWorld(sx, 0, sz)) -- where the way starts
	guideSearches = guideSearches + 1
	guideCounts.searches = guideCounts.searches + 1
	session.guideSearchAt = t + GUIDE_SEARCH_SECONDS
	local started = os.clock()
	local path = GuideNav.path(nav, "player", sx, sz, tx, tz, GUIDE_SEARCH_LIMIT)
	guideCounts.worst = math.max(guideCounts.worst, os.clock() - started)
	if not path or #path == 0 then
		table.insert(out, region.toWorld(tx, 0, tz))
		return true
	end
	local limit = #out + GUIDE_CORNERS
	-- the path is a string of squares: pull it tight. From where the racer is, the
	-- furthest square that can be walked to in a straight line is the first corner; and so on.
	local x, z, index = sx, sz, 0
	while index < #path and #out < limit do
		local reach = GuideNav.furthestVisible(nav, "player", x, z, path, index, 60)
		if reach <= index then
			reach = index + 1 -- (the next square can always be stepped to)
		end
		index = reach
		x, z = path[index].x, path[index].z
		table.insert(out, region.toWorld(x, 0, z))
	end
	return true
end

local function guidePath(session, p, objective, target, t)
	local wanted = objective == "GoToRegion" or objective == "GrabPresent" or objective == "Run" or objective == "BackToSafe"
	local position = wanted and positionOf(session) or nil
	if not position or (objective ~= "Run" and not target) then
		session.guide = nil
		return ""
	end
	local key = objective .. (target and string.format(":%d:%d", math.floor(target.X + 0.5), math.floor(target.Z + 0.5)) or "")
	local guide = session.guide
	if guide and guide.key == key and (position.x - guide.x) ^ 2 + (position.z - guide.z) ^ 2 < GUIDE_STEP * GUIDE_STEP then
		return guide.text
	end
	local out = {}
	local done = true
	local inVillage = layout.inVillage(position.x, position.z, 0)
	local region = layout.regions[inVillage and p.level or layout.regionAt(position.x, position.z)]
	local lx, lz = region.toLocal(position.x, position.z)
	if objective == "GoToRegion" then
		if inVillage then
			table.insert(out, position)
			for _, point in ipairs(layout.route(position.x, position.z, target.X, target.Z)) do
				table.insert(out, point)
			end
		elseif region.index == p.level then
			local tx, tz = region.toLocal(target.X, target.Z)
			done = guideInRegion(session, region, lx, lz, tx, tz, t, out)
		else
			-- in somebody else's territory: out of it by its own way in, then round the village
			done = guideInRegion(session, region, lx, lz, 0, 6, t, out)
			local door = out[#out]
			if done and door then
				for _, point in ipairs(layout.route(door.x, door.z, target.X, target.Z)) do
					table.insert(out, point)
				end
			end
		end
	elseif objective == "Run" then
		-- home: the nearest bit of the village, as the AI racers reckon it
		local hx, hz = Rivals.homePoint(Config.VILLAGE_RADIUS, lx, lz)
		done = guideInRegion(session, region, lx, lz, hx, hz, t, out)
	else
		local tx, tz = region.toLocal(target.X, target.Z)
		done = guideInRegion(session, region, lx, lz, tx, tz, t, out)
	end
	if not done then
		-- (waiting for its turn to search: the way it had, or none, until then)
		return guide and guide.key == key and guide.text or ""
	end
	local pieces = {}
	for i = 1, math.min(#out, GUIDE_CORNERS + 1) do
		pieces[i] = string.format("%.1f,%.1f", out[i].x, out[i].z)
	end
	local text = table.concat(pieces, ";")
	session.guide = { key = key, x = position.x, z = position.z, text = text }
	return text
end
-- rc4 screen: (end of the block)

local lastPhase = nil
local function syncGlobals()
	if remotes:GetAttribute("Phase") ~= core.phase then
		remotes:SetAttribute("Phase", core.phase)
	end
	if remotes:GetAttribute("Deadline") ~= core.deadline then
		remotes:SetAttribute("Deadline", core.deadline)
	end
	-- on the results screen: was it a race? (it was, if there were ever opponents)
	local practice = core.practice
	if core.phase == "Results" then
		practice = not core.contest
	end
	if remotes:GetAttribute("Practice") ~= practice then
		remotes:SetAttribute("Practice", practice)
	end
	if remotes:GetAttribute("RoundId") ~= core.roundId then
		remotes:SetAttribute("RoundId", core.roundId)
	end
	if remotes:GetAttribute("RaceEndsAt") ~= core.raceEndsAt then
		remotes:SetAttribute("RaceEndsAt", core.raceEndsAt)
	end
	local here, ready = core:lobbyCounts()
	if remotes:GetAttribute("PeopleHere") ~= here then
		remotes:SetAttribute("PeopleHere", here)
	end
	if remotes:GetAttribute("PeopleReady") ~= ready then
		remotes:SetAttribute("PeopleReady", ready)
	end
	-- the big clock over the start line
	local clock = ""
	if core.phase == "Lobby" then
		clock = "READY?"
	elseif core.phase == "Countdown" then
		clock = tostring(math.max(0, math.ceil(core.deadline - now())))
	elseif core.phase == "Racing" then
		clock = "GO!"
	elseif core.phase == "Results" then
		clock = "★"
	end
	if world.hq and world.hq.clockText ~= clock then
		world.hq.clockText = clock
		world.hq.clock.Text = clock
	end
	if lastPhase ~= core.phase then
		lastPhase = core.phase
		logSession("now " .. core.phase)
		remotes:SetAttribute("WinnerName", core.winnerName or "")
		-- (an AI racer has no Roblox account number: 0, and its name says "(AI)")
		local winnerIsPlayer = core.phase == "Results" and type(core.winnerId) == "number"
		remotes:SetAttribute("WinnerId", winnerIsPlayer and core.winnerId or 0)
		remotes:SetAttribute("EndReason", core.endReason or "")
		local okJson, json = pcall(function()
			return HttpService:JSONEncode(core.standings or {})
		end)
		remotes:SetAttribute("Standings", okJson and json or "[]")
	end
end

local function syncPlayers()
	local t = now()
	guideSearches = 0 -- rc4 screen: (see guidePath)
	for _, session in pairs(sessions) do
		local p = core.players[session.id]
		if p then
			setAttr(session, "RRRacing", p.racing == true)
			setAttr(session, "RRSlot", p.slot or 0)
			setAttr(session, "RRLevel", p.level)
			setAttr(session, "RRCompleted", p.completed)
			setAttr(session, "RRLives", p.lives)
			setAttr(session, "RRToys", table.concat(p.toys, ","))
			setAttr(session, "RRCarry", core:carryState(session.id))
			setAttr(session, "RRTier", p.gift and p.gift.tier or "")
			setAttr(session, "RRInArena", p.inArena == true)
			setAttr(session, "RRTimeoutUntil", p.timeoutUntil)
			-- headquarters: have they said they are ready, and where on the line do they stand?
			setAttr(session, "RRReady", core:_wants(p))
			setAttr(session, "RRPad", p.pad or 0)
			setAttr(session, "RRHeld", p.held == true and core.phase == "Countdown")
			-- a present that is safe: may it be opened here, and when does it open by itself?
			setAttr(session, "RRSafe", p.safeNow == true)
			local opensAt = 0
			if p.gift and p.secured and (Config.AUTO_OPEN_SECONDS or 0) > 0 then
				opensAt = (p.securedAt or t) + Config.AUTO_OPEN_SECONDS
			end
			setAttr(session, "RROpensAt", opensAt)
			-- what the automatic powers are doing right now, as numbers for the screen
			local speedNow = core:desiredSpeed(session.id, t)
			setAttr(session, "RRSpeed", math.floor(speedNow * 100 + 0.5) / 100)
			setAttr(session, "RRGrace", math.floor((p.grace or 0) * 100 + 0.5) / 100)
			setAttr(session, "RRCarryAt", (p.gift and not p.secured) and p.carryAt or 0)
			setAttr(session, "RRWake", (p.gift and not p.secured) and (p.carryAt + p.grace + (p.wakeExtra or 0)) or 0)
			local objective = core:objective(session.id)
			setAttr(session, "RRObjective", objective)
			-- powers: "Zoom:2,Shield:1" and, for buttons that are resting, when they are ready again
			local powers, resting = {}, {}
			for _, name in ipairs(Config.POWER_ORDER) do
				local level = core:powerLevel(p, name)
				if level > 0 then
					table.insert(powers, name .. ":" .. level)
					local ready = p.cooldowns[name]
					if ready and ready > t then
						table.insert(resting, string.format("%s:%.2f", name, ready))
					end
				end
			end
			setAttr(session, "RRPowers", table.concat(powers, ","))
			setAttr(session, "RRResting", table.concat(resting, ","))
			setAttr(session, "RRShield", p.shield or 0)
			local sparkMax = core:sparkMax(p)
			setAttr(session, "RRSparkMax", sparkMax)
			setAttr(session, "RRSparks", (p.gift and not p.secured) and (p.sparks or 0) or sparkMax)
			setAttr(session, "RRHidden", p.hidden == true)
			setAttr(session, "RRHideUntil", p.hidden and p.hideUntil or 0)
			-- what the reindeer of this player's level is doing to THEM (drives the big warnings)
			local danger = ""
			if p.racing and p.gift and not p.secured then
				local deer = core.deer[p.level]
				if deer.known[session.id] and deer.mode ~= "sleep" and deer.mode ~= "doze" then
					danger = deer.mode
				elseif deer.mode == "beamwind" or deer.mode == "beam" then
					danger = deer.mode -- the light is looking for anybody with a present, known or not
				end
			end
			setAttr(session, "RRDanger", danger)
			-- the Star Mark (Beacon's light found them): until when, on the server's clock
			setAttr(session, "RRMarkUntil", (p.markUntil and p.racing and p.gift and not p.secured and now() < p.markUntil) and p.markUntil or 0)
			-- where the arrow on the screen should point
			local target = nil
			if objective == "GoToRegion" then
				local mouth = layout.regions[p.level].toWorld(0, 0, -10)
				target = Vector3.new(mouth.x, 3, mouth.z)
			elseif objective == "GrabPresent" then
				local position = positionOf(session)
				local best, bestScore = nil, math.huge
				for _, gift in ipairs(core.gifts[p.level]) do
					if gift.out and gift.owner == nil then
						local score = position and ((gift.x - position.x) ^ 2 + (gift.z - position.z) ^ 2) or 0
						if gift.tier ~= "green" then
							score = score + 1e6 -- point beginners at the easier ones first
						end
						if score < bestScore then
							best, bestScore = gift, score
						end
					end
				end
				if best then
					target = Vector3.new(best.x, 3, best.z)
				end
			elseif objective == "BackToSafe" then
				-- a safe present is opened inside the safe zone: the nearest bit of it
				local position = positionOf(session)
				if position then
					local d = math.max(1, math.sqrt(position.x ^ 2 + position.z ^ 2))
					local r = Config.VILLAGE_RADIUS - 6
					target = Vector3.new(position.x / d * r, 3, position.z / d * r)
				end
			end
			if session.attrs.RRTarget ~= target then
				session.attrs.RRTarget = target
				session.player:SetAttribute("RRTarget", target)
			end
			-- rc4 screen: the walkable way there, for the trail and the arrow on this racer's screen
			setAttr(session, "RRPath", guidePath(session, p, objective, target, t))
			syncCarryVisual(session, p)
			if session.tag and session.tag.Parent then
				local text = plainName(session.player.DisplayName)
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
	local t = now()
	local started = os.clock()
	-- the AI racers decide and take their step, then everybody's position goes to the rules together
	local ok, err = pcall(rivals.step, rivals, t, dt)
	if not ok then
		rivalsFailed(err)
	end
	applyEvents()
	ok, err = pcall(rivals.fill, rivals, positions)
	if not ok then
		rivalsFailed(err)
	end
	core:step(t, dt, positions)
	applyEvents()
	local took = os.clock() - started
	perf.steps, perf.total, perf.worst = perf.steps + 1, perf.total + took, math.max(perf.worst, took)
	if took > perf.allWorst then
		perf.allWorstPhase = core.phase -- when the longest one was, for the tests' report
	end
	perf.allSteps, perf.allTotal, perf.allWorst = perf.allSteps + 1, perf.allTotal + took, math.max(perf.allWorst, took)
	perf.searches = rivals.counts.searches
	syncSpeeds()
	syncDeer()
	syncRivalFigures()
	slowClock = slowClock + dt
	if slowClock >= 0.1 then
		slowClock = 0
		syncGlobals()
		syncGifts()
		syncPlayers()
		syncRivalInfo()
		syncBases()
	end
end)

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, player)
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
	Hooks.seed = seed
	Hooks.rivals = rivals
	Hooks.rivalViews = rivalViews
	Hooks.perf = perf
	Hooks.guideCounts = guideCounts -- rc4 screen: how many ways were searched for, and how many were straight
	Hooks.serverName = SERVER_NAME
	Hooks.now = now
	-- (a test session cannot add or bring back a client, so the tests call these two themselves)
	Hooks.playerAdded = onPlayerAdded
	Hooks.playerRemoving = onPlayerRemoving
end

print(string.format("[ReindeerRun] v%s ready: %d reindeer levels, room for %d players, %d parts in the world, AI racers %s, lifetime stats %s.", Config.VERSION, #Config.LEVELS, Players.MaxPlayers, world.partCount or 0, core:rivalsOn() and string.format("on (%s, up to %d racers)", tostring(Config.RIVAL_DIFFICULTY), math.min(Config.RIVAL_TARGET_RACERS or Config.MAX_RACERS, Config.MAX_RACERS)) or "off", playerData:isSaving() and "saved between visits" or ("this visit only - saving " .. playerData.reason)))

do
	-- The owner's review tools (jump to any level, every magic toy) live in folders
	-- named "Review", which the file for playing and publishing does not contain.
	-- Where the folder exists they still start only inside Studio, and only in a
	-- local file that was never published (ReviewTools.allowed).
	local review = script.Parent:FindFirstChild("Review")
	if review then
		local okReview, problem = pcall(function()
			local ReviewTools = require(review:WaitForChild("ReviewTools"))
			if ReviewTools.allowed(RunService:IsStudio(), game.PlaceId, testArgs) then
				ReviewTools.start({ core = core, layout = layout, config = Config, sessions = sessions, actions = actions, applyEvents = applyEvents, now = now })
			end
		end)
		if not okReview then
			warn("[ReindeerRun] the review tools did not start: " .. tostring(problem)) -- the game goes on without them
		end
	end
end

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
