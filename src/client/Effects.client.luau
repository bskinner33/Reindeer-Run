--[[
	Reindeer Run - client-side world effects (all cosmetic).

	  * animates every reindeer (DeerAnimator)
	  * gentle snowfall around the camera
	  * shows only the prompts that matter to you right now
	  * a floating arrow over the thing you should go to next
	  * stomp / charge sounds for the reindeer you are facing
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("ReindeerRunRemotes")
local DeerAnimator = require(script.Parent:WaitForChild("DeerAnimator"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))

DeerAnimator.start()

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

local function setMarker(part, label, height)
	if part then
		marker.Adornee = part
		marker.StudsOffsetWorldSpace = Vector3.new(0, height or 10, 0)
		markerText.Text = label
		marker.Enabled = true
	else
		marker.Enabled = false
		marker.Adornee = nil
	end
end

-- Prompts and marker ------------------------------------------------------------------------
local function refresh()
	local phase = remotes:GetAttribute("Phase")
	local racing = player:GetAttribute("RRRacing") == true and phase == "Racing"
	local slot = player:GetAttribute("RRSlot") or 0
	local level = player:GetAttribute("RRLevel") or 1
	local objective = player:GetAttribute("RRObjective") or "None"
	local gate, chest = nil, nil
	for _, prompt in ipairs(CollectionService:GetTagged("ReindeerRunPrompt")) do
		local kind = prompt:GetAttribute("Kind")
		local parent = prompt.Parent
		if kind == "Gate" then
			local mine = prompt:GetAttribute("OwnerSlot") == slot
			prompt.Enabled = racing and mine and objective == "UseGate"
			if mine then
				gate = parent
			end
		elseif kind == "Chest" then
			local mine = prompt:GetAttribute("OwnerSlot") == slot
			prompt.Enabled = racing and mine and objective == "OpenPresent"
			if mine then
				chest = parent
			end
		elseif kind == "Gift" then
			local visible = parent and parent:IsA("BasePart") and parent.Transparency < 0.5
			prompt.Enabled = racing and objective == "GrabPresent" and prompt:GetAttribute("Level") == level and visible == true
		end
	end
	if racing and objective == "UseGate" then
		setMarker(gate, "YOUR GATE", 11)
	elseif racing and objective == "OpenPresent" then
		setMarker(chest, "OPEN HERE", 8)
	elseif racing and objective == "Run" then
		local target = nil
		for _, sign in ipairs(CollectionService:GetTagged("ReindeerRunSafeSign")) do
			if sign:GetAttribute("Level") == level then
				target = sign
			end
		end
		setMarker(target, "RUN HERE", 13)
	else
		setMarker(nil)
	end
end

-- Reindeer sounds ----------------------------------------------------------------------------
local lastModes = {}
local function deerSounds()
	if not player:GetAttribute("RRInArena") then
		return
	end
	local level = player:GetAttribute("RRLevel")
	for model, rig in pairs(DeerAnimator.rigs) do
		if model:GetAttribute("Level") == level then
			local mode = rig.mode
			if lastModes[model] ~= mode then
				lastModes[model] = mode
				if mode == "windup" then
					Sfx.stomp()
					task.delay(0.3, Sfx.stomp)
				elseif mode == "charge" then
					Sfx.charge()
				end
			end
		end
	end
end

local clock = 0
RunService.RenderStepped:Connect(function(dt)
	DeerAnimator.step(dt, os.clock())
	local camera = workspace.CurrentCamera
	if camera then
		snowPart.CFrame = CFrame.new(camera.CFrame.Position + Vector3.new(0, 38, 0))
	end
	deerSounds()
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
