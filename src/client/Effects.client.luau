--[[
	Reindeer Run - client-side world effects (all cosmetic).

	  * animates every reindeer (DeerAnimator) and every AI racer's figure (RivalAnimator)
	  * shows the magic toys at work on every racer: the shield bubble, the speed
	    streaks (PowerFx)
	  * keeps name tags from lying on top of each other (NameTags)
	  * gentle snowfall around the camera
	  * shows only the prompts that matter to you right now
	  * a floating arrow over the thing you should go to next, and a sparkling
	    trail along the ground that leads there by a way that can be walked
	    (round walls and round the winners' podium: the server works the way out
	    and sends its corners, RRPath)
	  * a tall, still column of light at the way into YOUR next reindeer's home
	  * the name of YOUR next reindeer's home floats over its entrance
	* stomp / charge / pounce sounds for the reindeer that is after you
	  * fireworks over the village when somebody wins: more and bigger ones for
	    the player who beat every reindeer. Never faster than two a second, and
	    nothing lights up the whole screen
	  * "Fewer effects" (Settings): less snow, no bloom, shadows or sparkles, and
	    only a few slow fireworks - for slow phones and sensitive eyes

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
-- A handful of emitters, made once and used in turn. One rocket at a time, with
-- at least FIREWORK_GAP seconds between them (0.6: under two a second), each a
-- burst of sparks that drifts down and fades: nothing blinks, nothing fills the screen.
local FIREWORK_COLORS = { Color3.fromRGB(255, 90, 100), Color3.fromRGB(90, 230, 140), Color3.fromRGB(255, 215, 90), Color3.fromRGB(110, 190, 255), Color3.fromRGB(255, 150, 230) }
local FIREWORK_GAP = math.max(0.5, Config.SCREEN_FIREWORK_GAP or 0.6)
local fireworkSpots, fireworkNext, fireworkShow = {}, 0, 0
local function fireworkSpot()
	fireworkNext = fireworkNext % 6 + 1
	local entry = fireworkSpots[fireworkNext]
	if not entry then
		local spot = Instance.new("Part")
		spot.Name = "ReindeerRunFirework"
		spot.Anchored = true
		spot.CanCollide = false
		spot.CanQuery = false
		spot.CanTouch = false
		spot.Transparency = 1
		spot.Size = Vector3.new(1, 1, 1)
		local burst = Instance.new("ParticleEmitter")
		burst.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		burst.Rate = 0
		burst.Lifetime = NumberRange.new(1.1, 1.9)
		burst.SpreadAngle = Vector2.new(180, 180)
		burst.Drag = 2.2
		burst.Acceleration = Vector3.new(0, -9, 0)
		burst.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.7, 0.2), NumberSequenceKeypoint.new(1, 1) })
		burst.LightEmission = 1
		burst.Parent = spot
		spot.Parent = workspace
		entry = { spot = spot, burst = burst }
		fireworkSpots[fireworkNext] = entry
	end
	return entry
end
-- `count` rockets, `gap` seconds apart. `grand`: for the player who has just beaten every reindeer.
local function fireworks(count, gap, grand)
	fireworkShow = fireworkShow + 1
	local show = fireworkShow
	for i = 1, count do
		task.delay((i - 1) * gap, function()
			if show ~= fireworkShow or remotes:GetAttribute("Phase") ~= "Results" then
				return
			end
			local entry = fireworkSpot()
			local angle = math.random() * math.pi * 2
			local far = grand and math.random(10, 60) or math.random(12, 44)
			entry.spot.CFrame = CFrame.new(math.cos(angle) * far, math.random(46, grand and 84 or 70), math.sin(angle) * far)
			entry.burst.Color = ColorSequence.new(FIREWORK_COLORS[(i - 1) % #FIREWORK_COLORS + 1])
			entry.burst.Speed = grand and NumberRange.new(20, 38) or NumberRange.new(16, 30)
			entry.burst.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, grand and 3.4 or 2.6), NumberSequenceKeypoint.new(1, 0.3) })
			entry.burst:Emit(grand and 64 or 46)
			Sfx.play("land", 0.5 + math.random() * 0.3, 0.5)
			workspace:SetAttribute("ReindeerRunFireworks", (workspace:GetAttribute("ReindeerRunFireworks") or 0) + 1)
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
				local mine = remotes:GetAttribute("WinnerId") == player.UserId
				if Settings.get("Calm") then
					-- "Fewer effects": a few, far apart
					fireworks(mine and (Config.SCREEN_FIREWORKS_CALM or 3) * 2 or (Config.SCREEN_FIREWORKS_CALM or 3), 1.8, false)
				elseif mine then
					-- I beat every reindeer: the sky is mine for as long as the results are up
					fireworks(Config.SCREEN_FIREWORKS_WINNER or 28, FIREWORK_GAP, true)
				else
					fireworks(Config.SCREEN_FIREWORKS or 12, FIREWORK_GAP, false)
				end
			end
		end)
	elseif phase ~= "Results" then
		fireworkShow = fireworkShow + 1 -- the show is over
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
-- The trail is a chain of short beams: from my feet to the first corner of the
-- way the server worked out, from corner to corner, and on to the goal. So it
-- goes round walls and round the podium, as I must.
local TRAIL_MAX = 12 -- corners of the way that are drawn (made once, used again)
local TRAIL_Y = 1.2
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
local trailPoints, trailBeams = {}, {}
for i = 1, TRAIL_MAX + 1 do
	local point = Instance.new("Attachment")
	point.Name = "TrailPoint" .. i
	point.Parent = markerSpot
	trailPoints[i] = point -- [1] follows my feet every frame
end
for i = 1, TRAIL_MAX do
	local beam = Instance.new("Beam")
	beam.Name = i == 1 and "ReindeerRunTrail" or ("ReindeerRunTrail" .. i)
	beam.Attachment0 = trailPoints[i]
	beam.Attachment1 = trailPoints[i + 1]
	beam.FaceCamera = true
	beam.Width0 = 1.6
	beam.Width1 = 1.6
	beam.Segments = 1
	beam.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	beam.TextureMode = Enum.TextureMode.Static
	beam.TextureLength = 3.5
	beam.TextureSpeed = 1.6
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.Transparency = NumberSequence.new(0.25)
	beam.Enabled = false
	beam.Parent = markerSpot
	trailBeams[i] = beam
end

-- The way to the goal as the server sent it (RRPath, "x,z;x,z;..."): where I was
-- when it was worked out, its corners, and the goal itself. Every stretch of it
-- can be walked. Without one, the goal alone (and the trail runs straight to it).
local way = { text = nil, sent = {}, points = {}, count = 0, first = 1, lit = 0 }
local markerTarget = nil
local testMode = remotes:GetAttribute("TestMode") == true

local function layTrail()
	-- corner `first` goes to the second attachment, the next to the third, and so on
	local used = 0
	for i = way.first, way.count do
		used = used + 1
		if used > TRAIL_MAX then
			used = TRAIL_MAX
			break
		end
		trailPoints[used + 1].WorldPosition = way.points[i]
	end
	way.used = used
end

local function setWay(goal)
	local textNow = player:GetAttribute("RRPath") or ""
	if textNow == way.text and way.goal ~= nil and (way.goal - goal).Magnitude < 0.5 then
		return -- nothing new: the corners already passed stay passed
	end
	way.goal = goal
	if textNow ~= way.text then
		way.text = textNow
		table.clear(way.sent)
		for x, z in string.gmatch(textNow, "(-?[%d%.]+),(-?[%d%.]+)") do
			table.insert(way.sent, Vector3.new(tonumber(x), TRAIL_Y, tonumber(z)))
		end
	end
	table.clear(way.points)
	local last = way.sent[#way.sent]
	-- (the corners are for this goal if they end at it)
	if last and math.abs(last.X - goal.X) + math.abs(last.Z - goal.Z) < 16 then
		for i, point in ipairs(way.sent) do
			way.points[i] = point
		end
	end
	way.points[math.max(#way.points, 1)] = Vector3.new(goal.X, TRAIL_Y, goal.Z)
	way.count = #way.points
	way.first = math.min(2, way.count)
	layTrail()
end

local function setMarker(position, label, height, color)
	if position then
		local moved = markerTarget == nil or (markerTarget - position).Magnitude > 3
		markerTarget = position
		markerSpot.CFrame = CFrame.new(position.X, TRAIL_Y, position.Z)
		marker.StudsOffsetWorldSpace = Vector3.new(0, height or 10, 0)
		markerText.Text = label
		markerText.TextColor3 = color
		markerArrow.TextColor3 = color
		local sequence = ColorSequence.new(color)
		for _, beam in ipairs(trailBeams) do
			beam.Color = sequence
		end
		marker.Enabled = true
		setWay(position)
		if moved then
			-- (when the arrow last moved to a new goal, by the server's clock: the tests measure how soon after a level it does)
			markerSpot:SetAttribute("RetargetAt", workspace:GetServerTimeNow())
			markerSpot:SetAttribute("Goal", position)
		end
	else
		markerTarget = nil
		marker.Enabled = false
		way.count = 0
		way.goal = nil
		for _, beam in ipairs(trailBeams) do
			if beam.Enabled then
				beam.Enabled = false
			end
		end
		way.lit = 0
	end
end

-- A tall, still column of light at the way into my next reindeer's home: seen
-- from anywhere in the village, over the roofs. One part, no blinking.
local WAY_LIGHT_HEIGHT = Config.SCREEN_WAY_LIGHT_HEIGHT or 260
local wayLight = Instance.new("Part")
wayLight.Name = "ReindeerRunWayLight"
wayLight.Shape = Enum.PartType.Cylinder
wayLight.Material = Enum.Material.Neon
wayLight.Color = Color3.fromRGB(140, 200, 255)
wayLight.Transparency = 0.6
wayLight.Size = Vector3.new(WAY_LIGHT_HEIGHT, 5, 5)
wayLight.Anchored = true
wayLight.CanCollide = false
wayLight.CanQuery = false
wayLight.CanTouch = false
wayLight.CastShadow = false
local wayLightAt = nil
local function setWayLight(position)
	if position then
		if wayLightAt ~= position then
			wayLightAt = position
			wayLight.CFrame = CFrame.new(position.X, WAY_LIGHT_HEIGHT / 2, position.Z) * CFrame.Angles(0, 0, math.rad(90))
		end
		if wayLight.Parent ~= workspace then
			wayLight.Parent = workspace
		end
	elseif wayLight.Parent then
		wayLight.Parent = nil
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
	local lightAt = nil
	if racing and objective == "Run" and position then
		-- where the walkable way home ends; or, if the server has sent none, the
		-- nearest bit of the village: straight towards the big tree
		local home = nil
		for x, z in string.gmatch(player:GetAttribute("RRPath") or "", "(-?[%d%.]+),(-?[%d%.]+)") do
			home = Vector3.new(tonumber(x), 0, tonumber(z))
		end
		local flat = Vector3.new(position.X, 0, position.Z)
		if home then
			setMarker(home, "SAFE HERE!", 9, GREEN)
		elseif flat.Magnitude > 1 then
			setMarker(flat.Unit * (Config.VILLAGE_RADIUS - 5), "SAFE HERE!", 9, GREEN)
		end
	elseif racing and typeof(target) == "Vector3" and objective == "GoToRegion" then
		setMarker(target, "THIS WAY!", 9, BLUE)
		-- (from far away the column of light shows the place; the words are for close by,
		-- where they are not behind the panels at the top of a small screen)
		local away = position and Vector3.new(target.X - position.X, 0, target.Z - position.Z).Magnitude or 0
		marker.MaxDistance = 150
		if away > 24 then
			lightAt = target
		end
	elseif racing and typeof(target) == "Vector3" and objective == "GrabPresent" then
		setMarker(target, "GRAB!", 6, GOLD)
	elseif racing and typeof(target) == "Vector3" and objective == "BackToSafe" then
		-- a present in my hands is safe, but I have wandered out again
		setMarker(target, "BACK HERE!", 9, GREEN)
	else
		setMarker(nil)
	end
	if objective ~= "GoToRegion" and marker.MaxDistance ~= 600 then
		marker.MaxDistance = 600
	end
	setWayLight(lightAt)
	if testMode then
		-- what is drawn right now, for the automated checks: the trail's points from my feet to the goal
		local drawn = {}
		for i = 1, way.lit > 0 and way.lit + 1 or 0 do
			local at = trailPoints[i].WorldPosition
			drawn[i] = string.format("%.1f,%.1f", at.X, at.Z)
		end
		markerSpot:SetAttribute("Way", table.concat(drawn, ";"))
		markerSpot:SetAttribute("Light", lightAt)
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

-- The arrow and the trail follow the server at once when my goal changes (a level
-- done, a present taken), not at this script's next look round.
local guideChanged = false
-- (the way itself is sent again every few steps I walk: that is picked up at the next look round)
for _, name in ipairs({ "RRTarget", "RRObjective", "RRLevel" }) do
	player:GetAttributeChangedSignal(name):Connect(function()
		guideChanged = true
	end)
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
	-- the sparkle trail runs along the ground from my feet, corner by corner, to the arrow
	local position = rootPosition()
	local lit = 0
	if markerTarget and position and way.count > 0 then
		local toGoal = Vector3.new(markerTarget.X - position.X, 0, markerTarget.Z - position.Z)
		if toGoal.Magnitude > 14 then
			local from, nextIndex = position, 1
			if way.count >= 2 then
				-- Where am I along the way? The trail starts at the nearest point of it, a
				-- few steps on, and keeps to it from there: it never leaves the lines the
				-- server found free, however far I have walked since they were worked out.
				local bestD, bestI, bestT = math.huge, 1, 0
				for i = 1, way.count - 1 do
					local a, b = way.points[i], way.points[i + 1]
					local abx, abz = b.X - a.X, b.Z - a.Z
					local lengthSq = abx * abx + abz * abz
					local t = lengthSq > 0.01 and math.clamp(((position.X - a.X) * abx + (position.Z - a.Z) * abz) / lengthSq, 0, 1) or 0
					local dx, dz = a.X + abx * t - position.X, a.Z + abz * t - position.Z
					local d = dx * dx + dz * dz
					if d < bestD then
						bestD, bestI, bestT = d, i, t
					end
				end
				local a, b = way.points[bestI], way.points[bestI + 1]
				local length = Vector3.new(b.X - a.X, 0, b.Z - a.Z).Magnitude
				from = length > 0.01 and a:Lerp(b, math.min(bestT + 4 / length, 1)) or b
				nextIndex = bestI + 1
			else
				-- no way was sent: straight from my feet
				from = position + toGoal.Unit * 5
			end
			if nextIndex ~= way.first then
				way.first = nextIndex
				layTrail()
			end
			trailPoints[1].WorldPosition = Vector3.new(from.X, TRAIL_Y, from.Z)
			lit = way.used or 0
		end
	end
	if lit ~= way.lit then
		way.lit = lit
		for i, beam in ipairs(trailBeams) do
			local on = i <= lit
			if beam.Enabled ~= on then
				beam.Enabled = on
			end
		end
	end
	-- the arrow bobs up and down
	markerArrow.Position = UDim2.fromScale(0, 0.45 + math.sin(os.clock() * 5) * 0.06)
	clock = clock + dt
	if clock >= 0.2 or guideChanged then
		clock = 0
		guideChanged = false
		local ok, err = pcall(refresh)
		if not ok then
			warn("[ReindeerRun] effects refresh failed: " .. tostring(err))
			markerSpot:SetAttribute("RefreshError", tostring(err)) -- (the automated checks count this as a script error)
		end
	end
end)
