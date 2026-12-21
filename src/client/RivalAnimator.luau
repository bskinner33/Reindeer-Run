--[[
	Reindeer Run - how the AI racers' figures move their arms and legs
	(client side, cosmetic only).

	The server moves each figure's Root and sets its "Mode" attribute:
	  idle   standing about (the lobby, admiring a new toy, wondering what next)
	  run    on its way somewhere with empty hands
	  carry  a present held over its head, running or standing
	  frozen sitting out a time-out
	  cheer  on the podium
	This module poses the Motor6D joints to match, in step with how fast the
	figure is really moving. Without it the figures still work; they just glide.
]]

local CollectionService = game:GetService("CollectionService")

local RivalAnimator = {}

local TAG = "ReindeerRunRival"

local rigs = {} -- [model] = rig
RivalAnimator.rigs = rigs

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
		rigs[model] = {
			model = model,
			root = root,
			joints = joints,
			seed = (#model.Name * 2.3) % 6.28,
			lastPosition = root.Position,
			speed = 0,
			phase = 0,
			mode = "",
			modeTime = 0,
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
	local alpha = 1 - math.exp(-14 * dt)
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

		local position = rig.root.Position
		local moved = (Vector3.new(position.X, 0, position.Z) - Vector3.new(rig.lastPosition.X, 0, rig.lastPosition.Z)).Magnitude
		rig.lastPosition = position
		if dt > 0 and moved < 12 then -- (a figure the game has just put somewhere else is not sprinting)
			rig.speed = rig.speed + (math.min(moved / dt, 45) - rig.speed) * 0.25
		end

		local t = clock + rig.seed
		local want = { bodyY = 0, bodyPitch = 0, bodyRoll = 0, neckX = 0, neckY = 0, armL = 0, armR = 0, armOut = 0, legL = 0, legR = 0 }
		local amount = math.clamp(rig.speed / 8, 0, 1)

		if mode == "frozen" then
			-- sitting in the snow, head down, catching its breath
			want.bodyY = -1.25
			want.bodyPitch = math.rad(8)
			want.neckX = math.rad(-22) + math.sin(t * 2.2) * math.rad(4)
			want.legL, want.legR = math.rad(82), math.rad(82)
			want.armL, want.armR = math.rad(20), math.rad(20)
		elseif mode == "cheer" then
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
			want.legL = swing * math.rad(46) * amount
			want.legR = -swing * math.rad(46) * amount
			want.bodyY = math.abs(math.cos(rig.phase)) * 0.16 * amount
			want.bodyPitch = math.rad(-7) * amount
			want.bodyRoll = swing * math.rad(2.5) * amount
			if mode == "carry" then
				-- a present held high over its head
				want.armL, want.armR = math.rad(172), math.rad(172)
				want.armOut = math.rad(7)
				want.neckX = math.rad(6)
				if amount < 0.2 then
					-- "I've got it! ...which way?"
					want.neckY = math.sin(t * 5.5) * math.rad(40)
				end
			else
				want.armL = -swing * math.rad(40) * amount
				want.armR = swing * math.rad(40) * amount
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
		end

		local pose = rig.pose
		for key, value in pairs(want) do
			pose[key] = pose[key] + (value - pose[key]) * alpha
		end
		local joints = rig.joints
		joints.body.Transform = CFrame.new(0, pose.bodyY, 0) * CFrame.Angles(pose.bodyPitch, 0, pose.bodyRoll)
		joints.neck.Transform = CFrame.Angles(pose.neckX, pose.neckY, 0)
		-- (the figure faces -Z: a positive turn about X swings a limb forwards and up)
		joints.armL.Transform = CFrame.Angles(pose.armL, 0, -pose.armOut)
		joints.armR.Transform = CFrame.Angles(pose.armR, 0, pose.armOut)
		joints.legL.Transform = CFrame.Angles(pose.legL, 0, 0)
		joints.legR.Transform = CFrame.Angles(pose.legR, 0, 0)
	end
end

return RivalAnimator
