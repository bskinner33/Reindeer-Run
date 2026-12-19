--[[
	Reindeer Run - main server script.

	This script owns no rules. It builds the world, watches players and
	characters, forwards ProximityPrompt triggers to the rule engine
	(RaceCore), applies what the engine decides (teleports, messages, stats)
	and mirrors the engine's state into the world and into attributes that
	the client HUD reads.

	Client -> server input is limited to Roblox ProximityPrompts and ONE
	remote event, "UsePower" (a power button was pressed). It carries only the
	name of the power; the rule engine decides whether that player has the
	power, whether it has rested, and what it does.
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
-- which presents are out differs from server to server and from race to race
local seed = testArgs and (tonumber(testArgs.seed) or 1) or (os.time() % 100000 + 1)
for i = 1, #game.JobId do
	seed = (seed * 31 + string.byte(game.JobId, i)) % 1000003
end
local core = RaceCore.new(Config, layout, function()
	return rng:NextNumber()
end, seed)
local playerData = PlayerData.new(Config)

local remotes = Instance.new("Folder")
remotes.Name = "ReindeerRunRemotes"
local notifyEvent = Instance.new("RemoteEvent")
notifyEvent.Name = "Notify"
notifyEvent.Parent = remotes
local powerEvent = Instance.new("RemoteEvent")
powerEvent.Name = "UsePower"
powerEvent.Parent = remotes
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
	leapwind = "%s: POUNCE! Leave the ring!",
	leap = "%s: BOING!",
	recover = "%s: phew...",
	search = "%s: where did you go?",
	["return"] = "%s is going back to bed",
}
-- the animations know these poses; the new moves borrow the nearest one
local DEER_POSE = { search = "waking", leapwind = "windup", leap = "charge" }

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

-- The only thing a client may ask for directly: "I pressed a power button".
-- Anything that is not a short name is dropped, presses are rate-limited, and
-- the rule engine checks the rest. Nothing else a client sends is listened to.
local lastPowerAsk = {}
powerEvent.OnServerEvent:Connect(function(player, name)
	if type(name) ~= "string" or #name > 24 then
		return
	end
	local t = os.clock()
	if t - (lastPowerAsk[player] or 0) < 0.15 then
		return
	end
	lastPowerAsk[player] = t
	actions.power(player, name)
end)

for slot, base in ipairs(world.bases) do
	base.chestPrompt.Triggered:Connect(function(player)
		actions.open(player, slot)
	end)
end
for level, arena in ipairs(world.regions) do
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
	-- (on the root part: Roblox swaps the head when the avatar's looks arrive, and the tag would go with it)
	local tagLabel, tagGui = Build.billboard(root, session.player.DisplayName, { name = "ReindeerRunTag", height = 4.4, size = UDim2.fromOffset(170, 44), maxDistance = 900, alwaysOnTop = true, richText = true })
	tagGui.StudsOffsetWorldSpace = Vector3.new(0, 4.4, 0)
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
	lastPowerAsk[player] = nil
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
	local state = core:carryState(session.id)
	local wants = state == "Carrying" and session.alive and session.root and session.root.Parent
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

local function syncBases()
	local owners = {}
	for _, p in pairs(core.players) do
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
			base.flagLabel.Text = p and p.name or ""
		end
		local secured = p ~= nil and p.gift ~= nil and p.secured == true
		if base.securedVisible ~= secured then
			base.securedVisible = secured
			setPartsVisible(base.secured.parts, secured)
			base.chestLabel.Text = secured and "OPEN ME!" or "TOY CHEST"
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
	local t = now()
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
			setAttr(session, "RRHidden", p.hidden == true)
			setAttr(session, "RRHideUntil", p.hidden and p.hideUntil or 0)
			-- what the reindeer of this player's level is doing to THEM (drives the big warnings)
			local danger = ""
			if p.racing and p.gift and not p.secured then
				local deer = core.deer[p.level]
				if deer.known[session.id] and deer.mode ~= "sleep" then
					danger = deer.mode
				end
			end
			setAttr(session, "RRDanger", danger)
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
			elseif objective == "OpenPresent" and p.slot then
				local chest = layout.bases[p.slot].chest
				target = Vector3.new(chest.x, 3, chest.z)
			end
			if session.attrs.RRTarget ~= target then
				session.attrs.RRTarget = target
				session.player:SetAttribute("RRTarget", target)
			end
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
	Hooks.seed = seed
	Hooks.playTogether = playTogether
	Hooks.serverName = SERVER_NAME
end

print(string.format("[ReindeerRun] v%s ready: %d reindeer levels, %d workshops, %d parts in the world, lifetime stats %s.", Config.VERSION, #Config.LEVELS, #world.bases, world.partCount or 0, playerData:isSaving() and "saved between visits" or ("this visit only - saving " .. playerData.reason)))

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
