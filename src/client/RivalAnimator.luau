--[[
	Reindeer Run - how the AI racers' figures move (client side, cosmetic only).

	The server moves each figure's Root and sets a few attributes on the figure:
	  Mode   idle   standing about (headquarters, admiring a new toy)
	         run    on its way somewhere with empty hands
	         carry  a present held over its head, running or standing
	         frozen sitting out a time-out
	         cheer  on the podium, or showing off a new toy
	  Cast   goes up by one each time it uses a magic toy (CastPower says which)
	  Joy    goes up by one each time it opens a present
	and the list of AI racers every screen gets (the "Rivals" attribute of the
	remotes folder) says how many hearts each has left: one fewer means the
	reindeer has just caught it. Three more attributes are read if the server
	ever sets them, and worked out here if it does not: Caught (goes up by one
	for every catch), Place (1, 2 or 3 on the podium) and Applaud (true for
	somebody watching the winners).

	This module does three things with that:
	  1. Smooths the movement. The Root arrives over the network in little
	     jumps; the body glides after it, and turns round over a few frames
	     instead of snapping. Everything you can see (body, present, name tag)
	     hangs from the body, so all of it is smooth.
	  2. Poses the arms and legs in step with the ground it really covers: its
	     feet take a step for every few studs it moves, so a walk is a walk, a
	     run has both feet off the ground, and neither slides. It leans into
	     its turns and looks where it is turning.
	  3. Plays the moments (what a figure is showing is its `act`):
	       idle     breathing, looking about, now and then a wave, a stretch,
	                warming its hands or bouncing on the spot
	       walk/run empty hands
	       carry    a present held up in both mittens
	       cast     a wind-up and a throw of the arm, with sparkles, for a magic toy
	       joy      a leap with a spin for a new toy
	       stumble  caught: flat on its front, a shake of the head, up again
	       sit      sitting out a time-out
	       win      the winner on the podium: big jumps, arms up, a spin
	       cheer    second and third on the podium: hops and claps overhead
	       clap     everybody else, watching the winners
	Figures far from the camera, or behind it, are posed less often (beyond
	Config.RIVAL_ANIMATION_FAR_STUDS only a few times a second); all of them glide
	every frame.
	Without this module the figures still work; they just glide.
]]

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("ReindeerRun"):WaitForChild("Config"))

local RivalAnimator = {}

local TAG = "ReindeerRunRival"
local CAST_SECONDS = 0.9
local JOY_SECONDS = 1.5
local STUMBLE_SECONDS = 1.5
local NEAR = Config.RIVAL_ANIMATION_NEAR_STUDS or 110
local FAR = Config.RIVAL_ANIMATION_FAR_STUDS or 240
local TWO_PI = math.pi * 2
local CAST_COLORS = {
	Zoom = Color3.fromRGB(255, 214, 90),
	Dash = Color3.fromRGB(255, 214, 90),
	Decoy = Color3.fromRGB(255, 150, 90),
	Flurry = Color3.fromRGB(170, 225, 255),
	Lullaby = Color3.fromRGB(255, 170, 215),
}
local POSE_KEYS = { "bodyY", "bodyPitch", "bodyRoll", "bodyYaw", "neckX", "neckY", "armL", "armR", "outL", "outR", "legL", "legR", "sway" }

local rigs = {} -- [model] = rig
RivalAnimator.rigs = rigs
RivalAnimator.casts = 0 -- how many magic-toy waves have been shown on this screen (read by the automated tests)
RivalAnimator.acts = {} -- [act] = how many frames some figure has shown it on this screen (read by the automated tests)

local remotes = nil
local hearts, heartsJson = {}, nil -- [name] = hearts left, from the server's list

local function yawOf(cf)
	local _, yaw = cf:ToOrientation()
	return yaw
end

local function turnBetween(from, to)
	return (to - from + math.pi) % TWO_PI - math.pi
end

-- 0 below `from`, 1 above `to`, and a smooth curve between
local function ramp(value, from, to)
	local x = math.clamp((value - from) / (to - from), 0, 1)
	return x * x * (3 - 2 * x)
end

-- 0 .. 1 .. 0 over the stretch from `from` to `to`
local function bell(value, from, to)
	if value <= from or value >= to then
		return 0
	end
	return math.sin((value - from) / (to - from) * math.pi)
end

local function plainName(name)
	return (string.gsub(tostring(name or ""), " %(AI%)$", ""))
end

local function readHearts()
	if not remotes then
		return
	end
	local json = remotes:GetAttribute("Rivals")
	if json == heartsJson then
		return
	end
	heartsJson = json
	local ok, rows = pcall(function()
		return HttpService:JSONDecode(json or "[]")
	end)
	hearts = {}
	if ok and type(rows) == "table" then
		for _, row in ipairs(rows) do
			if type(row) == "table" and row.name ~= nil and tonumber(row.lives) then
				hearts[plainName(row.name)] = tonumber(row.lives)
			end
		end
	end
end

local function newPose()
	local pose = {}
	for _, key in ipairs(POSE_KEYS) do
		pose[key] = 0
	end
	return pose
end

local function addRig(model)
	if rigs[model] then
		return
	end
	task.spawn(function()
		local root = model:WaitForChild("Root", 10)
		local torso = model:WaitForChild("Torso", 10)
		if not root or not torso then
			return
		end
		local joints = {
			body = root:WaitForChild("BodyJoint", 10),
			neck = torso:WaitForChild("NeckJoint", 10),
			armL = torso:WaitForChild("ArmL", 10),
			armR = torso:WaitForChild("ArmR", 10),
			legL = torso:WaitForChild("LegL", 10),
			legR = torso:WaitForChild("LegR", 10),
		}
		for _, name in ipairs({ "body", "neck", "armL", "armR", "legL", "legR" }) do
			if not joints[name] or not joints[name]:IsA("Motor6D") then
				return
			end
		end
		-- (a scarf end, the tip of a hat: not every outfit has one)
		local sway = model:FindFirstChild("Sway", true)
		if sway and sway:IsA("Motor6D") then
			joints.sway = sway
		end
		local sparkle = Instance.new("ParticleEmitter")
		sparkle.Name = "Magic"
		sparkle.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		sparkle.Rate = 0
		sparkle.Lifetime = NumberRange.new(0.5, 0.9)
		sparkle.Speed = NumberRange.new(7, 13)
		sparkle.SpreadAngle = Vector2.new(180, 180)
		sparkle.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.1), NumberSequenceKeypoint.new(1, 0) })
		sparkle.LightEmission = 1
		sparkle.Parent = torso
		local seed = (#model.Name * 2.3) % 6.28
		rigs[model] = {
			model = model,
			root = root,
			torso = torso,
			joints = joints,
			sparkle = sparkle,
			name = plainName(model:GetAttribute("RivalName")),
			seed = seed,
			habit = math.floor(seed * 7) % 5, -- which of the idle habits it starts with
			swayDir = joints.sway and (joints.sway:GetAttribute("Dir") or 1) or 1,
			at = root.Position, -- where the body is drawn (glides after the Root)
			yaw = yawOf(root.CFrame),
			turning = 0, -- how fast it is turning, radians a second (smoothed)
			speed = 0,
			push = 0, -- how hard it is speeding up (+) or slowing down (-), smoothed
			phase = 0,
			mode = "",
			modeTime = 0,
			act = "idle",
			actTime = 0,
			cast = model:GetAttribute("Cast") or 0,
			castLeft = 0,
			joy = model:GetAttribute("Joy") or 0,
			joyLeft = 0,
			caught = model:GetAttribute("Caught") or 0,
			stumbleLeft = 0,
			hearts = nil,
			wait = 0, -- frames since its limbs were last posed
			waited = 0, -- seconds since then
			pose = newPose(), -- the current (smoothed) pose
			spin = 0, -- a whole turn of the body in a leap (not smoothed)
		}
	end)
end

function RivalAnimator.start()
	for _, model in ipairs(CollectionService:GetTagged(TAG)) do
		addRig(model)
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(addRig)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(model)
		rigs[model] = nil
	end)
	task.spawn(function()
		remotes = ReplicatedStorage:WaitForChild("ReindeerRunRemotes", 60)
	end)
end

-- What is this figure showing? (rig.mode and the timers are up to date.)
local function chooseAct(rig, model, results)
	if rig.stumbleLeft > 0 then
		return "stumble"
	end
	local mode = rig.mode
	if mode == "frozen" then
		return "sit"
	end
	if mode == "cheer" then
		local place = model:GetAttribute("Place")
		if place == nil and results then
			place = (remotes and plainName(remotes:GetAttribute("WinnerName")) == rig.name) and 1 or 2
		end
		if place == 1 then
			return "win"
		elseif place ~= nil then
			return "cheer"
		end
		return "joy" -- (showing off the toy it has just found)
	end
	if rig.joyLeft > 0 then
		return "joy"
	end
	local applaud = model:GetAttribute("Applaud")
	if applaud == true or (applaud == nil and results and mode == "idle") then
		return "clap"
	end
	if mode == "carry" then
		return "carry"
	end
	if rig.speed < 0.8 then
		return "idle"
	end
	return rig.speed > 8.5 and "run" or "walk"
end

-- The pose a figure wants this frame. `t` is the clock plus its own offset.
local function wantedPose(rig, act, t, dt)
	local want = newPose()
	local speed = rig.speed
	local amount = math.clamp(speed / 3, 0, 1) -- 0 standing ... 1 moving
	local run = ramp(speed, 6, 11) -- 0 walking ... 1 running
	local spin = 0
	local at = rig.actTime

	if act == "sit" then
		-- sitting in the snow, head down, catching its breath; a hopeful look up now and then
		local lookUp = bell((t * 0.22) % 1, 0.7, 0.95)
		want.bodyY = -1.25
		want.bodyPitch = math.rad(8)
		want.bodyRoll = math.sin(t * 1.2) * math.rad(3)
		want.neckX = math.rad(-24) + lookUp * math.rad(34) + math.sin(t * 2.2) * math.rad(3)
		want.neckY = lookUp * math.sin(t * 2) * math.rad(30)
		want.legL, want.legR = math.rad(82), math.rad(82)
		want.armL, want.armR = math.rad(24), math.rad(24)
		want.outL, want.outR = math.rad(10), math.rad(10)
	elseif act == "stumble" then
		-- caught: flat on its front in the snow, propped on its mittens, a shake of
		-- the head, up again
		local p = 1 - rig.stumbleLeft / STUMBLE_SECONDS
		local down = ramp(p, 0, 0.2) * (1 - ramp(p, 0.62, 0.95))
		want.bodyY = -1.15 * down
		want.bodyPitch = math.rad(-58) * down
		want.armL, want.armR = math.rad(70) * down, math.rad(76) * down
		want.outL, want.outR = math.rad(14) * down, math.rad(14) * down
		want.legL, want.legR = math.rad(6) * down, math.rad(15) * down
		want.neckX = math.rad(30) * down
		want.neckY = math.sin(at * 9) * math.rad(26) * bell(p, 0.25, 0.7)
		want.bodyRoll = math.sin(at * 11) * math.rad(5) * bell(p, 0.7, 1) -- (shaking the snow off)
	elseif act == "win" then
		-- the winner: big jumps with both arms in the air, and a spin on every other one
		local beat = at / 0.62
		local hop = math.abs(math.sin(beat * math.pi)) ^ 0.8
		want.bodyY = hop * 1.35
		want.armL = math.rad(168) + math.sin(at * 7) * math.rad(14)
		want.armR = math.rad(168) + math.sin(at * 7 + 1.7) * math.rad(14)
		want.outL, want.outR = math.rad(22), math.rad(22)
		want.neckX = math.rad(12)
		want.legL, want.legR = hop * math.rad(-22), hop * math.rad(26)
		want.bodyPitch = math.rad(4) * hop
		local turn = beat % 2
		if turn > 1 then
			spin = ramp(turn, 1.05, 1.95) * TWO_PI
		end
	elseif act == "cheer" then
		-- second and third: smaller hops, clapping over their heads
		local hop = math.abs(math.sin(at * 4.2))
		local clap = (math.sin(at * 11) + 1) / 2
		want.bodyY = hop * 0.55
		want.armL, want.armR = math.rad(150), math.rad(150)
		want.outL, want.outR = math.rad(26) * (1 - clap) - math.rad(12), math.rad(26) * (1 - clap) - math.rad(12)
		want.neckX = math.rad(8)
		want.neckY = math.sin(at * 1.4) * math.rad(20)
		want.legL, want.legR = hop * math.rad(-10), hop * math.rad(10)
	elseif act == "clap" then
		-- watching the winners: clapping, a little bounce
		local clap = (math.sin(at * 11 + rig.seed) + 1) / 2
		want.bodyY = math.abs(math.sin(at * 3.1 + rig.seed)) * 0.16
		want.armL, want.armR = math.rad(74), math.rad(74)
		want.outL, want.outR = math.rad(22) * (1 - clap) - math.rad(24), math.rad(22) * (1 - clap) - math.rad(24)
		want.neckX = math.rad(6)
		want.bodyPitch = math.rad(-3)
	elseif act == "joy" then
		-- a new toy: a crouch, a leap with a whole turn and both arms up, a landing
		local left = rig.joyLeft > 0 and rig.joyLeft or (JOY_SECONDS - (at % JOY_SECONDS))
		local p = 1 - left / JOY_SECONDS
		local crouch = bell(p, 0, 0.2) + bell(p, 0.78, 1) * 0.6
		local leap = bell(p, 0.16, 0.8)
		want.bodyY = leap * 1.5 - crouch * 0.35
		want.armL = math.rad(165) * ramp(p, 0.1, 0.3) + math.sin(at * 8) * math.rad(10)
		want.armR = math.rad(165) * ramp(p, 0.1, 0.3) + math.sin(at * 8 + 1.6) * math.rad(10)
		want.outL, want.outR = math.rad(18), math.rad(18)
		want.neckX = math.rad(12) * leap
		want.legL, want.legR = leap * math.rad(-26) + crouch * math.rad(20), leap * math.rad(20) + crouch * math.rad(20)
		want.bodyPitch = math.rad(-10) * crouch
		spin = ramp(p, 0.2, 0.76) * TWO_PI
	else
		-- on its feet: standing, walking, running, with or without a present.
		-- One step for every so many studs of ground, so the feet do not slide.
		local carrying = act == "carry"
		local swing = math.sin(rig.phase)
		local stride = math.rad(24 + 22 * run) * (carrying and 0.85 or 1)
		want.legL = swing * stride * amount
		want.legR = -swing * stride * amount
		-- a walk is highest when the legs pass each other, a run when they are furthest apart
		local walkBob = math.abs(math.cos(rig.phase)) * 0.1
		local runBob = math.abs(swing) * 0.32
		want.bodyY = (walkBob + (runBob - walkBob) * run) * amount
		-- leaning forward with speed, and a little more while it is still speeding up
		want.bodyPitch = (math.rad(-3 - 11 * run) + math.clamp(-rig.push * 0.012, -0.14, 0.16)) * amount
		-- it leans into its turns, like somebody running round a corner, and looks where it is going
		local lean = math.clamp(rig.turning * 0.07, -0.3, 0.3)
		want.bodyRoll = (swing * math.rad(2.5) + lean) * amount
		want.neckY = math.clamp(rig.turning * 0.22, -0.6, 0.6) * amount
		want.neckX = math.sin(rig.phase * 2) * math.rad(2) * amount
		if carrying then
			-- a present held up in both mittens
			want.armL = math.rad(170) + swing * math.rad(3) * amount
			want.armR = math.rad(170) - swing * math.rad(3) * amount
			want.outL, want.outR = math.rad(-8), math.rad(-8)
			want.neckX = want.neckX + math.rad(6)
			want.bodyPitch = want.bodyPitch * 0.45 -- (upright: it is carrying something)
			if amount < 0.3 then
				-- "I've got it! ...which way?"
				want.neckY = math.sin(t * 5.5) * math.rad(40)
				want.bodyY = math.abs(math.sin(t * 4)) * 0.12
			elseif run > 0.3 then
				-- a look over its shoulder now and then: is it still coming?
				local glance = math.max(0, math.sin(t * 1.3)) ^ 6
				want.neckY = want.neckY + glance * math.rad(55)
			end
		else
			local pump = math.rad(26 + 34 * run)
			want.armL = -swing * pump * amount
			want.armR = swing * pump * amount
			want.outL, want.outR = math.rad(6) * run, math.rad(6) * run
			if amount < 0.3 then
				-- standing about: breathing, shifting its weight, looking round, and every
				-- few seconds one of its habits
				local still = 1 - amount / 0.3
				want.bodyY = math.sin(t * 1.7) * 0.04
				want.bodyRoll = want.bodyRoll + math.sin(t * 0.45) * math.rad(2.5) * still
				want.neckY = math.sin(t * 0.6) * math.rad(24) * still
				want.neckX = math.sin(t * 0.9) * math.rad(5) * still
				local slot = math.floor(t / 7)
				local doing = bell((t / 7) % 1, 0.5, 0.92) * still
				local habit = (slot * 3 + rig.habit) % 5
				if habit == 0 then
					-- a wave
					want.armR = doing * (math.rad(150) + math.sin(t * 8) * math.rad(16))
					want.outR = doing * math.rad(18)
				elseif habit == 1 then
					-- a big stretch
					want.armL, want.armR = doing * math.rad(172), doing * math.rad(172)
					want.outL, want.outR = doing * math.rad(16), doing * math.rad(16)
					want.bodyPitch = doing * math.rad(7)
					want.neckX = doing * math.rad(14)
					want.bodyY = want.bodyY + doing * 0.1
				elseif habit == 2 then
					-- warming its mittens
					want.armL, want.armR = doing * math.rad(62), doing * math.rad(62)
					want.outL = doing * (math.rad(-26) + math.sin(t * 9) * math.rad(5))
					want.outR = doing * (math.rad(-26) - math.sin(t * 9) * math.rad(5))
					want.neckX = doing * math.rad(-12)
				elseif habit == 3 then
					-- bouncing on the spot, ready to go
					local bounce = math.abs(math.sin(t * 5.5))
					want.bodyY = want.bodyY + doing * bounce * 0.4
					want.armL, want.armR = doing * math.rad(40), doing * math.rad(40)
					want.legL, want.legR = doing * bounce * math.rad(-12), doing * bounce * math.rad(12)
				else
					-- a good look round
					want.neckY = want.neckY + doing * math.sin(t * 1.8) * math.rad(40)
					want.bodyRoll = want.bodyRoll + doing * math.sin(t * 1.8) * math.rad(3)
				end
			end
		end
		if rig.castLeft > 0 then
			-- using a magic toy: the arm drawn back, then thrown forward with a little jump
			local p = 1 - rig.castLeft / CAST_SECONDS
			local back = bell(p, 0, 0.36)
			local throw = ramp(p, 0.26, 0.46) * (1 - ramp(p, 0.72, 1))
			want.armR = math.rad(-48) * back + math.rad(112) * throw
			want.outR = math.rad(12) * throw
			want.armL = want.armL * (1 - throw) + math.rad(-20) * throw
			want.bodyY = want.bodyY - back * 0.16 + throw * 0.5
			want.bodyPitch = want.bodyPitch + math.rad(5) * back - math.rad(8) * throw
			want.neckX = math.rad(8) * throw
		end
	end

	-- the scarf end or the tip of the hat trails behind, and bobs with each step
	want.sway = math.clamp(speed / 14, 0, 1) * math.rad(40) + math.sin(rig.phase * 2) * math.rad(7) * amount + math.sin(t * 1.3) * math.rad(4) + math.max(0, want.bodyY) * math.rad(14)
	return want, spin
end

function RivalAnimator.step(dt, clock)
	if dt <= 0 then
		return
	end
	readHearts()
	local glide = 1 - math.exp(-13 * dt)
	local swivel = 1 - math.exp(-9 * dt)
	local camera = workspace.CurrentCamera
	local eye = camera and camera.CFrame.Position
	local results = remotes ~= nil and remotes:GetAttribute("Phase") == "Results" and remotes:GetAttribute("EndReason") == "Won"
	for model, rig in pairs(rigs) do
		if not model.Parent or not rig.root.Parent then
			rigs[model] = nil
			continue
		end
		local mode = model:GetAttribute("Mode") or "idle"
		if mode ~= rig.mode then
			rig.mode = mode
			rig.modeTime = 0
		end
		rig.modeTime = rig.modeTime + dt

		-- 1. the body glides after the Root (every frame, however far away it is)
		local rootCf = rig.root.CFrame
		local target = rootCf.Position
		local before = rig.at
		if (target - rig.at).Magnitude > 12 then
			rig.at = target -- the game has just put it somewhere else: no gliding across the map
			rig.yaw = yawOf(rootCf)
			rig.speed = 0
			rig.push = 0
			rig.turning = 0
		else
			rig.at = rig.at:Lerp(target, glide)
			local moved = Vector3.new(rig.at.X - before.X, 0, rig.at.Z - before.Z).Magnitude
			local speedBefore = rig.speed
			rig.speed = rig.speed + (math.min(moved / dt, 45) - rig.speed) * math.min(1, dt * 8)
			rig.push = rig.push + ((rig.speed - speedBefore) / dt - rig.push) * math.min(1, dt * 5)
			local turn = turnBetween(rig.yaw, yawOf(rootCf)) * swivel
			rig.yaw = rig.yaw + turn
			rig.turning = rig.turning + (turn / dt - rig.turning) * math.min(1, dt * 6)
			-- a step for every so many studs: 3.4 for the two steps of a walk, 8.6 of a run
			-- (in a run both feet are off the ground for part of each step)
			local cycle = 3.4 + 5.2 * ramp(rig.speed, 6, 11)
			rig.phase = (rig.phase + moved / cycle * TWO_PI) % (TWO_PI * 64)
		end
		local offset = rootCf:VectorToObjectSpace(rig.at - target)
		local yawOffset = turnBetween(yawOf(rootCf), rig.yaw)

		-- the moments
		local cast = model:GetAttribute("Cast") or 0
		if cast ~= rig.cast then
			if cast > rig.cast then
				rig.castLeft = CAST_SECONDS
				rig.sparkle.Color = ColorSequence.new(CAST_COLORS[model:GetAttribute("CastPower") or ""] or CAST_COLORS.Zoom, Color3.new(1, 1, 1))
				rig.sparkle:Emit(16)
				RivalAnimator.casts = RivalAnimator.casts + 1
			end
			rig.cast = cast
		end
		local joy = model:GetAttribute("Joy") or 0
		if joy ~= rig.joy then
			if joy > rig.joy then
				rig.joyLeft = JOY_SECONDS
			end
			rig.joy = joy
		end
		-- caught by the reindeer: the server says so, or it has a heart fewer than it had
		local stumbled = false
		local caught = model:GetAttribute("Caught")
		if caught ~= nil then
			stumbled = caught > rig.caught
			rig.caught = caught
		else
			local now = hearts[rig.name]
			stumbled = now ~= nil and rig.hearts ~= nil and now < rig.hearts
			rig.hearts = now
		end
		if stumbled then
			rig.stumbleLeft = STUMBLE_SECONDS
			rig.joyLeft, rig.castLeft = 0, 0
		end
		rig.castLeft = math.max(0, rig.castLeft - dt)
		rig.joyLeft = math.max(0, rig.joyLeft - dt)
		rig.stumbleLeft = math.max(0, rig.stumbleLeft - dt)

		local act = chooseAct(rig, model, results)
		if act ~= rig.act then
			rig.act = act
			rig.actTime = 0
		end
		rig.actTime = rig.actTime + dt
		RivalAnimator.acts[act] = (RivalAnimator.acts[act] or 0) + 1
		if rig.castLeft > 0 then
			RivalAnimator.acts.cast = (RivalAnimator.acts.cast or 0) + 1
		end

		-- 2. the pose: every frame close by, every other frame further off, and
		-- far away (or behind the camera) only now and then
		local away = eye and (rig.at - eye).Magnitude or 0
		local every = 1
		if away > FAR then
			every = 12
		elseif away > NEAR then
			every = 2
		elseif camera then
			local _, onScreen = camera:WorldToViewportPoint(rig.at + Vector3.new(0, 3, 0))
			if not onScreen then
				every = 4
			end
		end
		rig.tier = every
		rig.wait = rig.wait + 1
		rig.waited = rig.waited + dt
		local pose = rig.pose
		local joints = rig.joints
		if rig.wait >= every then
			local want, spin = wantedPose(rig, act, clock + rig.seed, rig.waited)
			local alpha = 1 - math.exp(-14 * rig.waited)
			for _, key in ipairs(POSE_KEYS) do
				pose[key] = pose[key] + (want[key] - pose[key]) * alpha
			end
			rig.spin = spin
			rig.wait, rig.waited = 0, 0
			joints.neck.Transform = CFrame.Angles(pose.neckX, pose.neckY, 0)
			-- (the figure faces -Z: a positive turn about X swings a limb forwards and up)
			joints.armL.Transform = CFrame.Angles(pose.armL, 0, -pose.outL)
			joints.armR.Transform = CFrame.Angles(pose.armR, 0, pose.outR)
			joints.legL.Transform = CFrame.Angles(pose.legL, 0, 0)
			joints.legR.Transform = CFrame.Angles(pose.legR, 0, 0)
			if joints.sway then
				joints.sway.Transform = CFrame.Angles(pose.sway * rig.swayDir, 0, 0)
			end
		end
		joints.body.Transform = CFrame.new(offset) * CFrame.Angles(0, yawOffset + rig.spin, 0) * CFrame.new(0, pose.bodyY, 0) * CFrame.Angles(pose.bodyPitch, 0, pose.bodyRoll)
	end
end

return RivalAnimator
