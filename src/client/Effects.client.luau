--[[
	Reindeer Run - client-side world effects (all cosmetic).

	  * animates every reindeer (DeerAnimator) and every AI racer's figure (RivalAnimator)
	  * shows the magic toys at work on every racer: the shield bubble, the speed
	    streaks (PowerFx)
	  * keeps name tags from lying on top of each other (NameTags)
	  * gentle snowfall around the camera
	  * shows only the prompts that matter to you right now
	  * a floating arrow over the thing you should go to next, and a sparkling
	    trail along the ground that leads there
	  * the name of YOUR next reindeer's home floats over its entrance
	* stomp / charge / pounce sounds for the reindeer that is after you
	  * fireworks over the village when somebody wins
	  * "Fewer effects" (Settings): less snow, no bloom, shadows, sparkles or
	    fireworks - for slow phones and sensitive eyes

	Written for instance streaming: nothing here assumes that a far-away part of
	the world exists on this device. Things are found by tag when they arrive.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("ReindeerRunRemotes")
local Config = require(ReplicatedStorage:WaitForChild("ReindeerRun"):WaitForChild("Config"))
local DeerAnimator = require(script.Parent:WaitForChild("DeerAnimator"))
local RivalAnimator = require(script.Parent:WaitForChild("RivalAnimator"))
local PowerFx = require(script.Parent:WaitForChild("PowerFx"))
local NameTags = require(script.Parent:WaitForChild("NameTags"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))
local Settings = require(script.Parent:WaitForChild("Settings"))
local Lighting = game:GetService("Lighting")

DeerAnimator.start()
RivalAnimator.start()
PowerFx.start(Config)

-- Snow ------------------------------------------------------------------------------
local snowPart = Instance.new("Part")
snowPart.Name = "ReindeerRunSnow"
snowPart.Anchored = true
snowPart.CanCollide = false
snowPart.CanQuery = false
snowPart.CanTouch = false
snowPart.Transparency = 1
snowPart.Size = Vector3.new(140, 1, 140)
local snow = Instance.new("ParticleEmitter")
snow.Texture = "rbxasset://textures/particles/sparkles_main.dds"
snow.Rate = 70
snow.Lifetime = NumberRange.new(6, 9)
snow.Speed = NumberRange.new(6, 9)
snow.SpreadAngle = Vector2.new(12, 12)
snow.EmissionDirection = Enum.NormalId.Bottom
snow.Size = NumberSequence.new(0.35)
snow.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(0.8, 0.3), NumberSequenceKeypoint.new(1, 1) })
snow.Color = ColorSequence.new(Color3.new(1, 1, 1))
snow.LightEmission = 0.3
snow.Rotation = NumberRange.new(0, 360)
snow.RotSpeed = NumberRange.new(-40, 40)
snow.Parent = snowPart
snowPart.Parent = workspace

-- "Fewer effects" --------------------------------------------------------------------
-- Changes made here stay on this device; the server and other players never see them.
local SNOW_RATE, SNOW_RATE_CALM = 70, 16
local calmApplied = nil
local function applyCalm()
	local calm = Settings.get("Calm")
	if calm == calmApplied then
		return
	end
	calmApplied = calm
	snow.Rate = calm and SNOW_RATE_CALM or SNOW_RATE
	Lighting.GlobalShadows = not calm
	local bloom = Lighting:FindFirstChild("ReindeerRunBloom")
	if bloom then
		bloom.Enabled = not calm
	end
end
-- Sparkles on presents and scenery: found as they arrive on this device.
local function calmEmitter(item)
	if item:IsA("ParticleEmitter") and (item.Rate > 0 or item:GetAttribute("FullRate") ~= nil) and item.Name ~= "Flurry" and item.Parent ~= snowPart then
		if item:GetAttribute("FullRate") == nil then
			item:SetAttribute("FullRate", item.Rate)
		end
		item.Rate = Settings.get("Calm") and 0 or item:GetAttribute("FullRate")
	end
end
local function calmWorld()
	local world = workspace:FindFirstChild("ReindeerRunWorld")
	if world then
		for _, item in ipairs(world:GetDescendants()) do
			calmEmitter(item)
		end
	end
end
task.spawn(function()
	local world = workspace:WaitForChild("ReindeerRunWorld", 60)
	if world then
		world.DescendantAdded:Connect(function(item)
			if Settings.get("Calm") then
				calmEmitter(item)
			end
		end)
	end
end)
Settings.Changed:Connect(function(name)
	if name == "Calm" then
		applyCalm()
		calmWorld()
	end
end)
applyCalm()

-- Fireworks over the village for the winner ---------------------------------------------
local FIREWORK_COLORS = { Color3.fromRGB(255, 90, 100), Color3.fromRGB(90, 230, 140), Color3.fromRGB(255, 215, 90), Color3.fromRGB(110, 190, 255), Color3.fromRGB(255, 150, 230) }
local function fireworks(count)
	for i = 1, count do
		task.delay((i - 1) * 0.45, function()
			if Settings.get("Calm") or remotes:GetAttribute("Phase") ~= "Results" then
				return
			end
			local angle = math.random() * math.pi * 2
			local spot = Instance.new("Part")
			spot.Name = "ReindeerRunFirework"
			spot.Anchored = true
			spot.CanCollide = false
			spot.CanQuery = false
			spot.CanTouch = false
			spot.Transparency = 1
			spot.Size = Vector3.new(1, 1, 1)
			spot.CFrame = CFrame.new(math.cos(angle) * math.random(12, 44), math.random(46, 70), math.sin(angle) * math.random(12, 44))
			local burst = Instance.new("ParticleEmitter")
			burst.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			burst.Rate = 0
			burst.Lifetime = NumberRange.new(1.1, 1.9)
			burst.Speed = NumberRange.new(16, 30)
			burst.SpreadAngle = Vector2.new(180, 180)
			burst.Drag = 2.2
			burst.Acceleration = Vector3.new(0, -9, 0)
			burst.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.6), NumberSequenceKeypoint.new(1, 0.3) })
			burst.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.7, 0.2), NumberSequenceKeypoint.new(1, 1) })
			burst.Color = ColorSequence.new(FIREWORK_COLORS[(i - 1) % #FIREWORK_COLORS + 1])
			burst.LightEmission = 1
			burst.Parent = spot
			spot.Parent = workspace
			burst:Emit(46)
			Sfx.play("land", 0.5 + math.random() * 0.3, 0.5)
			task.delay(2.4, function()
				spot:Destroy()
			end)
		end)
	end
end
local lastPhaseSeen = remotes:GetAttribute("Phase")
remotes:GetAttributeChangedSignal("Phase"):Connect(function()
	local phase = remotes:GetAttribute("Phase")
	if phase == "Results" and lastPhaseSeen ~= "Results" then
		task.delay(0.4, function()
			-- only when somebody really won (not when the time ran out)
			if (remotes:GetAttribute("WinnerName") or "") ~= "" and remotes:GetAttribute("EndReason") ~= "TimeUp" then
				fireworks(12)
			end
		end)
	end
	lastPhaseSeen = phase
end)

-- Objective arrow -------------------------------------------------------------------------
local marker = Instance.new("BillboardGui")
marker.Name = "ReindeerRunMarker"
marker.Size = UDim2.fromOffset(190, 84)
marker.AlwaysOnTop = true
marker.LightInfluence = 0
marker.MaxDistance = 600
marker.ResetOnSpawn = false
marker.Enabled = false
local markerText = Instance.new("TextLabel")
markerText.BackgroundTransparency = 1
markerText.Size = UDim2.fromScale(1, 0.5)
markerText.Font = Enum.Font.FredokaOne
markerText.TextScaled = true
markerText.TextColor3 = Color3.fromRGB(255, 230, 120)
markerText.TextStrokeTransparency = 0.1
markerText.TextStrokeColor3 = Color3.fromRGB(20, 30, 50)
markerText.Parent = marker
local markerArrow = Instance.new("TextLabel")
markerArrow.BackgroundTransparency = 1
markerArrow.Position = UDim2.fromScale(0, 0.45)
markerArrow.Size = UDim2.fromScale(1, 0.55)
markerArrow.Font = Enum.Font.FredokaOne
markerArrow.TextScaled = true
markerArrow.Text = "▼"
markerArrow.TextColor3 = Color3.fromRGB(255, 230, 120)
markerArrow.TextStrokeTransparency = 0.1
markerArrow.TextStrokeColor3 = Color3.fromRGB(20, 30, 50)
markerArrow.Parent = marker
marker.Parent = player:WaitForChild("PlayerGui")

-- The arrow hangs over a spot in the world; a trail of sparkles leads there.
local markerSpot = Instance.new("Part")
markerSpot.Name = "ReindeerRunMarkerSpot"
markerSpot.Anchored = true
markerSpot.CanCollide = false
markerSpot.CanQuery = false
markerSpot.CanTouch = false
markerSpot.Transparency = 1
markerSpot.Size = Vector3.new(1, 1, 1)
markerSpot.Parent = workspace
marker.Adornee = markerSpot
local trailEnd = Instance.new("Attachment")
trailEnd.Parent = markerSpot
local trailStart = Instance.new("Attachment")
trailStart.Position = Vector3.new(0, 2, 0)
trailStart.Parent = markerSpot -- moved to follow the player every frame
local trail = Instance.new("Beam")
trail.Name = "ReindeerRunTrail"
trail.Attachment0 = trailStart
trail.Attachment1 = trailEnd
trail.FaceCamera = true
trail.Width0 = 1.6
trail.Width1 = 1.6
trail.Segments = 1
trail.Texture = "rbxasset://textures/particles/sparkles_main.dds"
trail.TextureMode = Enum.TextureMode.Static
trail.TextureLength = 3.5
trail.TextureSpeed = 1.6
trail.LightEmission = 1
trail.LightInfluence = 0
trail.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.08, 0.25), NumberSequenceKeypoint.new(0.92, 0.25), NumberSequenceKeypoint.new(1, 1) })
trail.Enabled = false
trail.Parent = markerSpot

local markerTarget = nil
local function setMarker(position, label, height, color)
	if position then
		markerTarget = position
		markerSpot.CFrame = CFrame.new(position.X, 1.2, position.Z)
		marker.StudsOffsetWorldSpace = Vector3.new(0, height or 10, 0)
		markerText.Text = label
		markerText.TextColor3 = color
		markerArrow.TextColor3 = color
		trail.Color = ColorSequence.new(color)
		marker.Enabled = true
	else
		markerTarget = nil
		marker.Enabled = false
		trail.Enabled = false
	end
end

local GOLD = Color3.fromRGB(255, 230, 120)
local GREEN = Color3.fromRGB(120, 240, 150)
local BLUE = Color3.fromRGB(140, 200, 255)

local function rootPosition()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return root and root.Position or nil
end

-- Prompts and marker ------------------------------------------------------------------------
local function refresh()
	local phase = remotes:GetAttribute("Phase")
	local racing = player:GetAttribute("RRRacing") == true and phase == "Racing"
	local level = player:GetAttribute("RRLevel") or 1
	local objective = player:GetAttribute("RRObjective") or "None"
	for _, prompt in ipairs(CollectionService:GetTagged("ReindeerRunPrompt")) do
		local kind = prompt:GetAttribute("Kind")
		local parent = prompt.Parent
		if kind == "Gift" then
			local visible = parent and parent:IsA("BasePart") and parent.Transparency < 0.5
			prompt.Enabled = racing and objective == "GrabPresent" and prompt:GetAttribute("Level") == level and visible == true
		end
	end
	-- my own name tag is for the others: on my screen it would only be in the way
	local mine = player.Character and player.Character:FindFirstChild("ReindeerRunTag", true)
	if mine and mine.Enabled then
		mine.Enabled = false
	end
	-- only the name of MY next reindeer's home floats over its entrance during a race
	for _, beacon in ipairs(CollectionService:GetTagged("ReindeerRunBeacon")) do
		local sign = beacon:FindFirstChildOfClass("BillboardGui")
		if sign then
			sign.Enabled = not racing or beacon:GetAttribute("Level") == level
		end
	end
	local target = player:GetAttribute("RRTarget")
	local position = rootPosition()
	if racing and objective == "Run" and position then
		-- the nearest bit of the village: straight towards the big tree
		local flat = Vector3.new(position.X, 0, position.Z)
		if flat.Magnitude > 1 then
			setMarker(flat.Unit * (Config.VILLAGE_RADIUS - 5), "SAFE HERE!", 9, GREEN)
		end
	elseif racing and typeof(target) == "Vector3" and objective == "GoToRegion" then
		setMarker(target, "THIS WAY!", 9, BLUE)
	elseif racing and typeof(target) == "Vector3" and objective == "GrabPresent" then
		setMarker(target, "GRAB!", 6, GOLD)
	elseif racing and typeof(target) == "Vector3" and objective == "BackToSafe" then
		-- a present in my hands is safe, but I have wandered out again
		setMarker(target, "BACK HERE!", 9, GREEN)
	else
		setMarker(nil)
	end
	PowerFx.refresh(Settings.get("Calm") == true)
	-- snow swirling round a reindeer that has been slowed by a Snow Flurry
	for model, rig in pairs(DeerAnimator.rigs) do
		local slowed = model:GetAttribute("Slowed") == true
		local flurry = rig.root:FindFirstChild("Flurry")
		if slowed and not flurry then
			flurry = Instance.new("ParticleEmitter")
			flurry.Name = "Flurry"
			flurry.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			flurry.Rate = 60
			flurry.Lifetime = NumberRange.new(0.6, 1.1)
			flurry.Speed = NumberRange.new(5, 9)
			flurry.SpreadAngle = Vector2.new(180, 180)
			flurry.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0.2) })
			flurry.Color = ColorSequence.new(Color3.fromRGB(170, 225, 255))
			flurry.LightEmission = 0.8
			flurry.Parent = rig.root
		end
		if flurry then
			flurry.Enabled = slowed
		end
		-- sleepy sparkles drifting up from a reindeer that was sung to sleep
		local dozing = model:GetAttribute("Doing") == "doze"
		local dream = rig.root:FindFirstChild("Dream")
		if dozing and not dream then
			dream = Instance.new("ParticleEmitter")
			dream.Name = "Dream"
			dream.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			dream.Rate = 9
			dream.Lifetime = NumberRange.new(1.4, 2)
			dream.Speed = NumberRange.new(2.5, 4)
			dream.SpreadAngle = Vector2.new(18, 18)
			dream.EmissionDirection = Enum.NormalId.Top
			dream.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1.5) })
			dream.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
			dream.Color = ColorSequence.new(Color3.fromRGB(255, 170, 215))
			dream.LightEmission = 0.7
			dream.Parent = rig.root
		end
		if dream then
			dream.Enabled = dozing
		end
	end
end

-- Reindeer sounds ----------------------------------------------------------------------------
local lastDanger = ""
local function deerSounds()
	local danger = player:GetAttribute("RRDanger") or ""
	if danger == lastDanger then
		return
	end
	lastDanger = danger
	if danger == "windup" then
		Sfx.stomp()
		task.delay(0.3, Sfx.stomp)
	elseif danger == "charge" then
		Sfx.charge()
	elseif danger == "leapwind" then
		Sfx.leapWarn()
	elseif danger == "leap" then
		Sfx.leap()
	end
end

local clock = 0
RunService.RenderStepped:Connect(function(dt)
	DeerAnimator.step(dt, os.clock())
	RivalAnimator.step(dt, os.clock())
	local camera = workspace.CurrentCamera
	PowerFx.step(dt, camera, Settings.get("Calm") == true)
	NameTags.step(camera, player.Character)
	if camera then
		snowPart.CFrame = CFrame.new(camera.CFrame.Position + Vector3.new(0, 38, 0))
	end
	deerSounds()
	-- the sparkle trail runs along the ground from my feet to the arrow
	local position = rootPosition()
	if markerTarget and position then
		local away = Vector3.new(markerTarget.X - position.X, 0, markerTarget.Z - position.Z)
		local show = away.Magnitude > 14
		if show then
			local from = position + away.Unit * 5
			trailStart.WorldPosition = Vector3.new(from.X, 1.2, from.Z)
		end
		if trail.Enabled ~= show then
			trail.Enabled = show
		end
	elseif trail.Enabled then
		trail.Enabled = false
	end
	-- the arrow bobs up and down
	markerArrow.Position = UDim2.fromScale(0, 0.45 + math.sin(os.clock() * 5) * 0.06)
	clock = clock + dt
	if clock >= 0.2 then
		clock = 0
		local ok, err = pcall(refresh)
		if not ok then
			warn("[ReindeerRun] effects refresh failed: " .. tostring(err))
		end
	end
end)
