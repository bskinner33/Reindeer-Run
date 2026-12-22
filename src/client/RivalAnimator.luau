--[[
	Reindeer Run - how the AI racers' figures move (client side, cosmetic only).

	The server moves each figure's Root and sets a few attributes on the figure:
	  Mode   idle   standing about (headquarters, admiring a new toy)
	         run    on its way somewhere with empty hands
	         carry  a present held over its head, running or standing
	         frozen sitting out a time-out
	         cheer  on the podium
	  Cast   goes up by one each time it uses a magic toy (CastPower says which)
	  Joy    goes up by one each time it opens a present

	This module does three things with that:
	  1. Smooths the movement. The Root arrives over the network in little
	     jumps; the body glides after it, and turns round over a few frames
	     instead of snapping. Everything you can see (body, present, name tag)
	     hangs from the body, so all of it is smooth.
	  2. Poses the arms and legs in step with how fast the figure really moves:
	     a walk is a walk and a sprint leans forward; it leans into its turns.
	  3. Plays the little moments: a wave of the arm and a puff of sparkles for a
	     magic toy, a jump for joy for a new one.
	Without it the figures still work; they just glide.
]]

local CollectionService = game:GetService("CollectionService")

local RivalAnimator = {}

local TAG = "ReindeerRunRival"
local CAST_SECONDS = 0.7
local JOY_SECONDS = 1.3
local CAST_COLORS = {
	Zoom = Color3.fromRGB(255, 214, 90),
	Dash = Color3.fromRGB(255, 214, 90),
	Decoy = Color3.fromRGB(255, 150, 90),
	Flurry = Color3.fromRGB(170, 225, 255),
	Lullaby = Color3.fromRGB(255, 170, 215),
}

local rigs = {} -- [model] = rig
RivalAnimator.rigs = rigs
RivalAnimator.casts = 0 -- how many magic-toy waves have been shown on this screen (read by the automated tests)

local function yawOf(cf)
	local _, yaw = cf:ToOrientation()
	return yaw
end

local function turnBetween(from, to)
	return (to - from + math.pi) % (2 * math.pi) - math.pi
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
		rigs[model] = {
			model = model,
			root = root,
			torso = torso,
			joints = joints,
			sparkle = sparkle,
			seed = (#model.Name * 2.3) % 6.28,
			at = root.Position, -- where the body is drawn (glides after the Root)
			yaw = yawOf(root.CFrame),
			turning = 0, -- how fast it is turning, radians a second (smoothed)
			speed = 0,
			phase = 0,
			mode = "",
			modeTime = 0,
			cast = model:GetAttribute("Cast") or 0,
			castLeft = 0,
			joy = model:GetAttribute("Joy") or 0,
			joyLeft = 0,
			-- current (smoothed) pose
			pose = { bodyY = 0, bodyPitch = 0, bodyRoll = 0, neckX = 0, neckY = 0, armL = 0, armR = 0, armOut = 0, legL = 0, legR = 0 },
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
end

function RivalAnimator.step(dt, clock)
	if dt <= 0 then
		return
	end
	local alpha = 1 - math.exp(-14 * dt)
	local glide = 1 - math.exp(-13 * dt)
	local swivel = 1 - math.exp(-9 * dt)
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

		-- 1. the body glides after the Root
		local rootCf = rig.root.CFrame
		local target = rootCf.Position
		local before = rig.at
		if (target - rig.at).Magnitude > 12 then
			rig.at = target -- the game has just put it somewhere else: no gliding across the map
			rig.yaw = yawOf(rootCf)
			rig.speed = 0
			rig.turning = 0
		else
			rig.at = rig.at:Lerp(target, glide)
			local moved = Vector3.new(rig.at.X - before.X, 0, rig.at.Z - before.Z).Magnitude
			rig.speed = rig.speed + (math.min(moved / dt, 45) - rig.speed) * math.min(1, dt * 8)
			local turn = turnBetween(rig.yaw, yawOf(rootCf)) * swivel
			rig.yaw = rig.yaw + turn
			rig.turning = rig.turning + (turn / dt - rig.turning) * math.min(1, dt * 6)
		end
		local offset = rootCf:VectorToObjectSpace(rig.at - target)
		local yawOffset = turnBetween(yawOf(rootCf), rig.yaw)

		-- the little moments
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
		rig.castLeft = math.max(0, rig.castLeft - dt)
		rig.joyLeft = math.max(0, rig.joyLeft - dt)

		-- 2. the pose
		local t = clock + rig.seed
		local want = { bodyY = 0, bodyPitch = 0, bodyRoll = 0, neckX = 0, neckY = 0, armL = 0, armR = 0, armOut = 0, legL = 0, legR = 0 }
		local amount = math.clamp(rig.speed / 8, 0, 1) -- 0 standing ... 1 a brisk walk and up
		local sprint = math.clamp((rig.speed - 8) / 6, 0, 1) -- 0 walking ... 1 flat out

		if mode == "frozen" then
			-- sitting in the snow, head down, catching its breath
			want.bodyY = -1.25
			want.bodyPitch = math.rad(8)
			want.neckX = math.rad(-22) + math.sin(t * 2.2) * math.rad(4)
			want.legL, want.legR = math.rad(82), math.rad(82)
			want.armL, want.armR = math.rad(20), math.rad(20)
		elseif mode == "cheer" or rig.joyLeft > 0 then
			-- jumping for joy with both arms in the air
			local hop = math.abs(math.sin(t * 5))
			want.bodyY = hop * 0.9
			want.armL = math.rad(165) + math.sin(t * 10) * math.rad(14)
			want.armR = math.rad(165) + math.sin(t * 10 + 1.6) * math.rad(14)
			want.armOut = math.rad(16)
			want.neckX = math.rad(10)
			want.legL, want.legR = hop * math.rad(-14), hop * math.rad(14)
		else
			-- walking and running, in step with the real speed
			rig.phase = rig.phase + dt * (2 + rig.speed * 0.62)
			local swing = math.sin(rig.phase)
			local stride = math.rad(34 + 20 * sprint)
			want.legL = swing * stride * amount
			want.legR = -swing * stride * amount
			want.bodyY = math.abs(math.cos(rig.phase)) * (0.14 + 0.12 * sprint) * amount
			want.bodyPitch = math.rad(-5 - 9 * sprint) * amount
			-- it leans into its turns, like somebody running round a corner
			want.bodyRoll = swing * math.rad(2.5) * amount + math.clamp(rig.turning * 0.07, -0.3, 0.3) * amount
			if mode == "carry" then
				-- a present held high over its head
				want.armL, want.armR = math.rad(172), math.rad(172)
				want.armOut = math.rad(7)
				want.neckX = math.rad(6)
				want.bodyPitch = want.bodyPitch * 0.5 -- (upright: it is carrying something)
				if amount < 0.2 then
					-- "I've got it! ...which way?"
					want.neckY = math.sin(t * 5.5) * math.rad(40)
				elseif sprint > 0.3 then
					-- a look over its shoulder now and then: is it still coming?
					local glance = math.max(0, math.sin(t * 1.3)) ^ 6
					want.neckY = glance * math.rad(55)
				end
			else
				local pump = math.rad(34 + 24 * sprint)
				want.armL = -swing * pump * amount
				want.armR = swing * pump * amount
				want.armOut = math.rad(5) * sprint
				if amount < 0.2 then
					-- standing about: breathing, looking round, the odd little wave
					want.bodyY = math.sin(t * 1.7) * 0.04
					want.neckY = math.sin(t * 0.6) * math.rad(24)
					want.neckX = math.sin(t * 0.9) * math.rad(5)
					local wave = math.max(0, math.sin(t * 0.35)) ^ 10
					want.armR = wave * (math.rad(150) + math.sin(t * 9) * math.rad(16))
					want.armOut = wave * math.rad(18)
				end
			end
			if rig.castLeft > 0 then
				-- using a magic toy: one arm thrown forward, a little jump
				local beat = math.sin((1 - rig.castLeft / CAST_SECONDS) * math.pi)
				want.armR = math.rad(100) + beat * math.rad(25)
				want.armOut = math.rad(10)
				want.bodyY = want.bodyY + beat * 0.5
				want.neckX = math.rad(8)
			end
		end

		local pose = rig.pose
		for key, value in pairs(want) do
			pose[key] = pose[key] + (value - pose[key]) * alpha
		end
		local joints = rig.joints
		joints.body.Transform = CFrame.new(offset) * CFrame.Angles(0, yawOffset, 0) * CFrame.new(0, pose.bodyY, 0) * CFrame.Angles(pose.bodyPitch, 0, pose.bodyRoll)
		joints.neck.Transform = CFrame.Angles(pose.neckX, pose.neckY, 0)
		-- (the figure faces -Z: a positive turn about X swings a limb forwards and up)
		joints.armL.Transform = CFrame.Angles(pose.armL, 0, -pose.armOut)
		joints.armR.Transform = CFrame.Angles(pose.armR, 0, pose.armOut)
		joints.legL.Transform = CFrame.Angles(pose.legL, 0, 0)
		joints.legR.Transform = CFrame.Angles(pose.legR, 0, 0)
	end
end

return RivalAnimator
