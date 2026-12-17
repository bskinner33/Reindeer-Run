--[[
	Reindeer Run - procedural reindeer animation (client side, cosmetic only).

	The server moves each reindeer's Root and sets its "Mode" attribute:
	sleep, waking, chase, windup, charge, recover, return (or "friendly" for
	the village reindeer). This module poses the Motor6D joints to match:
	curled up asleep, a startled wake-up hop, a gallop whose pace follows the
	real movement speed, a pawing stomp before a charge, a dizzy wobble after
	one, and a relaxed walk home.
]]

local CollectionService = game:GetService("CollectionService")

local DeerAnimator = {}

local TAG = "ReindeerRunDeer"
local LEGS = { "LegFL", "LegFR", "LegBL", "LegBR" }

local rigs = {} -- [model] = rig
DeerAnimator.rigs = rigs

local function addRig(model)
	if rigs[model] then
		return
	end
	task.spawn(function()
		local root = model:WaitForChild("Root", 10)
		local body = model:WaitForChild("Body", 10)
		if not root or not body then
			return
		end
		local bodyJoint = root:WaitForChild("BodyJoint", 10)
		local neckJoint = body:WaitForChild("NeckJoint", 10)
		if not bodyJoint or not neckJoint then
			return
		end
		local legs = {}
		for i, name in ipairs(LEGS) do
			legs[i] = body:WaitForChild(name, 10)
			if not legs[i] or not legs[i]:IsA("Motor6D") then
				return
			end
		end
		rigs[model] = {
			model = model,
			root = root,
			bodyJoint = bodyJoint,
			neckJoint = neckJoint,
			legs = legs,
			scale = model:GetAttribute("Scale") or 1,
			seed = (#model.Name * 1.7) % 6.28,
			lastPosition = root.Position,
			speed = 0,
			phase = 0,
			modeTime = 0,
			mode = "",
			-- current (smoothed) pose
			bodyY = 0,
			bodyPitch = 0,
			bodyRoll = 0,
			neckX = 0,
			neckZ = 0,
			leg = { 0, 0, 0, 0 },
		}
	end)
end

function DeerAnimator.start()
	for _, model in ipairs(CollectionService:GetTagged(TAG)) do
		addRig(model)
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(addRig)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(model)
		rigs[model] = nil
	end)
end

local function approach(current, target, alpha)
	return current + (target - current) * alpha
end

function DeerAnimator.step(dt, clock)
	local alpha = 1 - math.exp(-12 * dt)
	for model, rig in pairs(rigs) do
		if not model.Parent or not rig.root.Parent then
			rigs[model] = nil
			continue
		end
		local mode = model:GetAttribute("Mode") or "sleep"
		if mode ~= rig.mode then
			rig.mode = mode
			rig.modeTime = 0
		end
		rig.modeTime = rig.modeTime + dt

		local position = rig.root.Position
		local moved = (position - rig.lastPosition).Magnitude
		rig.lastPosition = position
		if dt > 0 then
			rig.speed = approach(rig.speed, math.min(moved / dt, 60), 0.3)
		end

		local t = clock + rig.seed
		local s = rig.scale
		local bodyY, bodyPitch, bodyRoll, neckX, neckZ = 0, 0, 0, 0, 0
		local leg = { 0, 0, 0, 0 }

		if mode == "sleep" then
			-- curled up on the bed, breathing slowly
			bodyY = -2.2 * s + math.sin(t * 1.4) * 0.05
			neckX = math.rad(-58)
			neckZ = math.rad(8)
			leg[1], leg[2] = math.rad(82), math.rad(82)
			leg[3], leg[4] = math.rad(-82), math.rad(-82)
		elseif mode == "waking" then
			-- a startled little hop, head up, looking around
			local hop = math.max(0, math.sin(math.min(rig.modeTime, 0.5) / 0.5 * math.pi)) * 0.9
			bodyY = hop
			neckX = math.rad(14)
			neckZ = math.sin(t * 9) * math.rad(10)
			leg[1], leg[2] = math.rad(-12), math.rad(-12)
		elseif mode == "windup" then
			-- head down, pawing the snow with a front hoof
			bodyPitch = math.rad(-7)
			neckX = math.rad(-34)
			leg[1] = math.rad(18) + math.sin(t * 16) * math.rad(30)
			bodyRoll = math.sin(t * 30) * math.rad(1.2)
		elseif mode == "charge" then
			rig.phase = rig.phase + dt * 26
			local swing = math.rad(52)
			leg[1], leg[4] = math.sin(rig.phase) * swing, math.sin(rig.phase) * swing
			leg[2], leg[3] = math.sin(rig.phase + math.pi) * swing, math.sin(rig.phase + math.pi) * swing
			bodyPitch = math.rad(-5)
			neckX = math.rad(-38)
			bodyY = math.abs(math.sin(rig.phase)) * 0.2
		elseif mode == "recover" then
			-- dizzy after the dash
			bodyY = -0.15
			neckX = math.rad(-12)
			neckZ = math.sin(t * 4.5) * math.rad(18)
			bodyRoll = math.sin(t * 4.5) * math.rad(4)
		elseif mode == "friendly" then
			-- village reindeer: relaxed, with the odd happy prance
			neckX = math.rad(4) + math.sin(t * 1.3) * math.rad(5)
			neckZ = math.sin(t * 0.7) * math.rad(6)
			local prance = math.max(0, math.sin(t * 0.9)) ^ 6
			bodyY = prance * 0.7
			leg[1] = prance * math.rad(40)
			leg[2] = prance * math.rad(25)
		else
			-- chase / return: gallop or walk in time with the real speed
			local pace = math.clamp(rig.speed, 0, 40)
			rig.phase = rig.phase + dt * (3 + pace * 0.62)
			local amount = math.clamp(pace / 9, 0, 1)
			local swing = math.rad(mode == "chase" and 40 or 28) * amount
			leg[1], leg[4] = math.sin(rig.phase) * swing, math.sin(rig.phase) * swing
			leg[2], leg[3] = math.sin(rig.phase + math.pi) * swing, math.sin(rig.phase + math.pi) * swing
			bodyY = math.abs(math.sin(rig.phase)) * 0.22 * amount
			bodyPitch = math.sin(rig.phase * 2) * math.rad(2.5) * amount
			neckX = (mode == "chase" and math.rad(-6) or math.rad(6)) + math.sin(rig.phase * 2) * math.rad(4) * amount
		end

		rig.bodyY = approach(rig.bodyY, bodyY, alpha)
		rig.bodyPitch = approach(rig.bodyPitch, bodyPitch, alpha)
		rig.bodyRoll = approach(rig.bodyRoll, bodyRoll, alpha)
		rig.neckX = approach(rig.neckX, neckX, alpha)
		rig.neckZ = approach(rig.neckZ, neckZ, alpha)
		rig.bodyJoint.Transform = CFrame.new(0, rig.bodyY, 0) * CFrame.Angles(rig.bodyPitch, 0, rig.bodyRoll)
		rig.neckJoint.Transform = CFrame.Angles(rig.neckX, 0, rig.neckZ)
		for i = 1, 4 do
			rig.leg[i] = approach(rig.leg[i], leg[i], alpha)
			rig.legs[i].Transform = CFrame.Angles(rig.leg[i], 0, 0)
		end
	end
end

return DeerAnimator
