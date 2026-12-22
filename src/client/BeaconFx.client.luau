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
	  * the finale: a race is won by beating Beacon, and when somebody has, the
	    northern lights come out over the village (a few long, still ribbons of
	    colour that fade in slowly) and a gold star with CHAMPION stands over the
	    winner, person or AI racer, until everybody is back at headquarters. An
	    ordinary level has neither. With "Fewer effects" the lights do not fade
	    in: they are simply there.

	Nothing here flashes: the light sweeps slowly and the star only breathes a
	little, and not at all with "Fewer effects" on.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Settings = require(script.Parent:WaitForChild("Settings"))

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Config = require(ReplicatedStorage:WaitForChild("ReindeerRun"):WaitForChild("Config"))
local remotes = ReplicatedStorage:WaitForChild("ReindeerRunRemotes")

local STAR_NAME = "ReindeerRunStarMark"
local CROWN_NAME = "ReindeerRunChampion"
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

-- The finale ---------------------------------------------------------------------

local finale = nil -- what is up while the results show: { folder = Folder, crown = BillboardGui? }

local function clearFinale()
	if finale then
		if finale.folder then
			finale.folder:Destroy()
		end
		if finale.crown then
			finale.crown:Destroy()
		end
		finale = nil
	end
end

local function winnersRoot(): BasePart?
	local id = remotes:GetAttribute("WinnerId")
	if type(id) == "number" and id ~= 0 then
		local who = Players:GetPlayerByUserId(id)
		local character = who and who.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		return (root and root:IsA("BasePart")) and root or nil
	end
	local name = remotes:GetAttribute("WinnerName")
	for _, model in ipairs(CollectionService:GetTagged("ReindeerRunRival")) do
		if model:GetAttribute("RivalName") == name then
			local root = model:FindFirstChild("Root")
			return (root and root:IsA("BasePart")) and root or nil
		end
	end
	return nil
end

local function showFinale()
	clearFinale()
	local last = Config.LEVELS[#Config.LEVELS]
	if not (last and last.boss) then
		return
	end
	local calm = Settings.get("Calm") == true
	local folder = Instance.new("Folder")
	folder.Name = "ReindeerRunFinale"
	-- the northern lights over the village
	local ribbons = {
		{ -70, 150, 40, 300, Color3.fromRGB(90, 255, 190), 14 },
		{ 30, 165, -30, 340, Color3.fromRGB(120, 200, 255), -10 },
		{ 90, 140, 60, 260, Color3.fromRGB(190, 130, 255), 24 },
		{ -20, 180, 90, 320, Color3.fromRGB(90, 255, 190), -18 },
		{ 0, 155, -90, 300, Color3.fromRGB(255, 220, 130), 6 },
	}
	for _, r in ipairs(ribbons) do
		local part = Instance.new("Part")
		part.Name = "FinaleAurora"
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Material = calm and Enum.Material.SmoothPlastic or Enum.Material.Neon
		part.Color = r[5]
		part.Size = Vector3.new(r[4], 34, 1.4)
		part.CFrame = CFrame.new(r[1], r[2], r[3]) * CFrame.Angles(0, math.rad(r[6]), math.rad(7))
		part.Transparency = calm and 0.78 or 1
		part.Parent = folder
		if not calm then
			TweenService:Create(part, TweenInfo.new(3, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { Transparency = 0.74 }):Play()
		end
	end
	folder.Parent = workspace
	finale = { folder = folder }
	-- the champion's star (their figure may take a moment to be put on the podium)
	task.spawn(function()
		local mine = finale
		for _ = 1, 20 do
			if finale ~= mine then
				return
			end
			local root = winnersRoot()
			if root then
				local gui = Instance.new("BillboardGui")
				gui.Name = CROWN_NAME
				gui.Size = UDim2.fromScale(11, 4.2)
				gui.StudsOffsetWorldSpace = Vector3.new(0, 8.4, 0)
				gui.MaxDistance = 400
				gui.LightInfluence = 0
				gui.AlwaysOnTop = true
				local star = Instance.new("TextLabel")
				star.Name = "Star"
				star.BackgroundTransparency = 1
				star.Size = UDim2.fromScale(1, 0.62)
				star.Text = "★"
				star.TextScaled = true
				star.Font = Enum.Font.GothamBlack
				star.TextColor3 = GOLD
				star.TextStrokeColor3 = Color3.fromRGB(60, 40, 0)
				star.TextStrokeTransparency = 0.2
				star.Parent = gui
				local words = Instance.new("TextLabel")
				words.Name = "Words"
				words.BackgroundTransparency = 1
				words.Position = UDim2.fromScale(0, 0.62)
				words.Size = UDim2.fromScale(1, 0.38)
				words.Text = string.format("CHAMPION - beat all %d reindeer", #Config.LEVELS)
				words.TextScaled = true
				words.Font = Enum.Font.GothamBold
				words.TextColor3 = Color3.new(1, 1, 1)
				words.TextStrokeColor3 = Color3.fromRGB(20, 20, 40)
				words.TextStrokeTransparency = 0.1
				words.Parent = gui
				gui.Parent = root
				mine.crown = gui
				return
			end
			task.wait(0.5)
		end
	end)
end

local function finaleCheck()
	local won = remotes:GetAttribute("Phase") == "Results" and (remotes:GetAttribute("WinnerName") or "") ~= "" and remotes:GetAttribute("EndReason") ~= "TimeUp"
	if won and not finale then
		showFinale()
	elseif not won and finale then
		clearFinale()
	end
end
remotes:GetAttributeChangedSignal("Phase"):Connect(finaleCheck)
remotes:GetAttributeChangedSignal("WinnerName"):Connect(finaleCheck)
task.defer(finaleCheck)
