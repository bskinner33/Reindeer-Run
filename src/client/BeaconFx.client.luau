--[[
	Reindeer Run - what Beacon's light looks like on this device.

	The server decides everything: where the searchlight points, who it finds, who
	carries the Star Mark. It moves the patch of light on the ground itself (two flat
	parts tagged "ReindeerRunBeamLight") and switches the spot light on his brow on
	and off ("ReindeerRunSearchlight"). This script only adds, on this device:

	  * the Star Mark: a gold star over the head of every racer who carries it,
	    person or AI racer, for as long as the server says (people: the attribute
	    RRMarkUntil on the player, on the server's clock; AI racers: the attribute
	    Marked on their figure). It does not blink.
	  * "Fewer effects" (Settings.Calm): the patch of light is drawn flat, with no
	    glow, and the spot light stays off. What is in the light is the same.

	Nothing here flashes: the light sweeps slowly and the star only breathes a
	little, and not at all with "Fewer effects" on.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Settings = require(script.Parent:WaitForChild("Settings"))

local STAR_NAME = "ReindeerRunStarMark"
local GOLD = Color3.fromRGB(255, 220, 110)

local function starOn(part: BasePart): BillboardGui
	local old = part:FindFirstChild(STAR_NAME)
	if old and old:IsA("BillboardGui") then
		return old
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = STAR_NAME
	gui.Size = UDim2.fromScale(3.4, 3.4)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 5.2, 0)
	gui.MaxDistance = 260
	gui.LightInfluence = 0
	gui.AlwaysOnTop = false
	local label = Instance.new("TextLabel")
	label.Name = "Star"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Text = "★"
	label.TextScaled = true
	label.Font = Enum.Font.GothamBlack
	label.TextColor3 = GOLD
	label.TextStrokeColor3 = Color3.fromRGB(60, 40, 0)
	label.TextStrokeTransparency = 0.2
	label.Parent = gui
	gui.Parent = part
	return gui
end

local function setStar(part: BasePart?, marked: boolean)
	if not part then
		return
	end
	local gui = part:FindFirstChild(STAR_NAME)
	if marked then
		starOn(part).Enabled = true
	elseif gui and gui:IsA("BillboardGui") then
		gui.Enabled = false
	end
end

local calmApplied: boolean? = nil
local function applyCalm()
	local calm = Settings.get("Calm") == true
	for _, part in ipairs(CollectionService:GetTagged("ReindeerRunBeamLight")) do
		if part:IsA("BasePart") then
			part.Material = calm and Enum.Material.SmoothPlastic or Enum.Material.Neon
		end
	end
	if calm then
		for _, light in ipairs(CollectionService:GetTagged("ReindeerRunSearchlight")) do
			if light:IsA("Light") and light.Enabled then
				light.Enabled = false -- (the server switches it on again for the next sweep; so do we, off)
			end
		end
	end
	calmApplied = calm
end
CollectionService:GetInstanceAddedSignal("ReindeerRunBeamLight"):Connect(function()
	calmApplied = nil
end)

local elapsed = 0
RunService.Heartbeat:Connect(function(dt)
	elapsed += dt
	if elapsed < 0.2 then
		return
	end
	elapsed = 0
	local now = workspace:GetServerTimeNow()
	for _, player in ipairs(Players:GetPlayers()) do
		local untilAt = player:GetAttribute("RRMarkUntil")
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		setStar(root :: BasePart?, type(untilAt) == "number" and untilAt > now)
	end
	for _, model in ipairs(CollectionService:GetTagged("ReindeerRunRival")) do
		local root = model:FindFirstChild("Root")
		if root and root:IsA("BasePart") then
			setStar(root, model:GetAttribute("Marked") == true)
		end
	end
	local calm = Settings.get("Calm") == true
	if calm or calmApplied ~= calm then
		applyCalm()
	end
end)
