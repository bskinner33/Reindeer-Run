--[[
	Reindeer Run - builds the whole world from code: the Christmas village,
	every player's workshop base and one themed paddock per reindeer.

	Positions come from shared/Layout so the scenery always matches what the
	rule engine believes. Returns handles the server script needs (prompts,
	labels, presents, reindeer, ...).
]]

local Lighting = game:GetService("Lighting")

local Build = require(game:GetService("ReplicatedStorage"):WaitForChild("ReindeerRun"):WaitForChild("Build"))
local Props = require(script.Parent:WaitForChild("Props"))
local ReindeerModel = require(script.Parent:WaitForChild("ReindeerModel"))

local WorldBuilder = {}

local rgb = Build.rgb
local SNOW = rgb(240, 246, 255)
local WOOD = rgb(124, 84, 54)
local DARK_WOOD = rgb(88, 60, 42)
local RED = rgb(214, 50, 60)
local GREEN = rgb(46, 160, 98)
local GOLD = rgb(255, 210, 80)
local WHITE = rgb(250, 250, 255)

local THEMES = {
	meadow = { ground = rgb(226, 234, 246), fence = WOOD, accent = rgb(250, 220, 90), material = Enum.Material.Snow },
	candy = { ground = rgb(244, 214, 228), fence = rgb(250, 250, 255), accent = rgb(255, 120, 170), material = Enum.Material.Snow },
	ridge = { ground = rgb(214, 222, 236), fence = DARK_WOOD, accent = rgb(150, 160, 190), material = Enum.Material.Snow },
	woods = { ground = rgb(226, 240, 230), fence = DARK_WOOD, accent = rgb(150, 110, 220), material = Enum.Material.Snow },
	hollow = { ground = rgb(206, 212, 232), fence = rgb(70, 60, 70), accent = rgb(255, 70, 70), material = Enum.Material.Snow },
	lake = { ground = rgb(186, 224, 250), fence = rgb(120, 170, 210), accent = rgb(90, 200, 255), material = Enum.Material.Ice },
	stage = { ground = rgb(214, 198, 236), fence = rgb(200, 150, 230), accent = rgb(255, 150, 220), material = Enum.Material.SmoothPlastic },
	track = { ground = rgb(236, 246, 240), fence = rgb(60, 160, 110), accent = rgb(60, 200, 120), material = Enum.Material.Snow },
	peaks = { ground = rgb(250, 240, 228), fence = rgb(200, 140, 80), accent = rgb(255, 170, 60), material = Enum.Material.Snow },
}

local NORMAL_FRICTION = PhysicalProperties.new(0.7, 0.3, 0.5)

local function setupLighting()
	Lighting.ClockTime = 16.7
	Lighting.GeographicLatitude = 62
	Lighting.Brightness = 1.5
	Lighting.Ambient = rgb(110, 120, 150)
	Lighting.OutdoorAmbient = rgb(140, 150, 180)
	Lighting.ColorShift_Top = rgb(255, 220, 190)
	Lighting.ExposureCompensation = -0.25 -- bright snow everywhere: keep it from glaring
	Lighting.EnvironmentDiffuseScale = 0.6
	Lighting.EnvironmentSpecularScale = 0.4
	Lighting.GlobalShadows = true
	for _, child in ipairs(Lighting:GetChildren()) do
		if child.Name:sub(1, 11) == "ReindeerRun" then
			child:Destroy()
		end
	end
	local atmosphere = Instance.new("Atmosphere")
	atmosphere.Name = "ReindeerRunAtmosphere"
	atmosphere.Density = 0.26
	atmosphere.Offset = 0.2
	atmosphere.Color = rgb(205, 220, 255)
	atmosphere.Decay = rgb(120, 140, 200)
	atmosphere.Glare = 0.1
	atmosphere.Haze = 1.4
	atmosphere.Parent = Lighting
	local bloom = Instance.new("BloomEffect")
	bloom.Name = "ReindeerRunBloom"
	bloom.Intensity = 0.3
	bloom.Size = 22
	bloom.Threshold = 1.9
	bloom.Parent = Lighting
	local color = Instance.new("ColorCorrectionEffect")
	color.Name = "ReindeerRunColor"
	color.Saturation = 0.12
	color.Contrast = 0.05
	color.TintColor = rgb(255, 248, 240)
	color.Parent = Lighting
end

-- Village ---------------------------------------------------------------------

local function buildVillage(folder, config, layout)
	local village = Instance.new("Folder")
	village.Name = "Village"
	village.Parent = folder
	local radius = layout.village.radius
	local levelCount = #config.LEVELS

	Build.block(village, "SnowField", CFrame.new(0, -1, -150), Vector3.new(1900, 2, 1100), rgb(232, 240, 252), Enum.Material.Snow)
	Build.cylinder(village, "Plaza", CFrame.new(0, -0.9, 0), 2, radius * 2, SNOW, Enum.Material.Snow)
	Build.cylinder(village, "Path", CFrame.new(0, -0.8, 0), 2, 72, rgb(196, 206, 226), Enum.Material.Cobblestone)

	-- invisible wall and a ring of light posts and trees around the village
	local segments = 28
	local segmentLength = 2 * math.pi * (radius + 2) / segments + 2
	for i = 1, segments do
		local a = (i - 1) / segments * math.pi * 2
		local ring = CFrame.Angles(0, a, 0)
		Build.block(village, "Wall", ring * CFrame.new(0, 25, -(radius + 2)), Vector3.new(segmentLength, 50, 2), WHITE, nil, { Transparency = 1, CanQuery = false })
		local post = ring * CFrame.new(0, 0, -(radius - 1))
		for k = 0, 3 do
			Build.cylinder(village, "Post", post * CFrame.new(0, 0.6 + k * 1.2, 0), 1.2, 1.1, k % 2 == 0 and RED or WHITE, nil, { CanCollide = false })
		end
		local bulbColor = ({ rgb(255, 90, 90), rgb(255, 210, 80), rgb(110, 220, 140), rgb(110, 170, 255) })[(i % 4) + 1]
		local bulb = Build.ball(village, "Bulb", post * CFrame.new(0, 5.4, 0), 1.3, bulbColor, Enum.Material.Neon, { CanCollide = false })
		if i % 2 == 0 then
			Build.light(bulb, bulbColor, 20, 1.2)
		end
		local treeRadius = 4 + ((i * 7) % 5) * 0.6
		Props.pine(village, ring * CFrame.new(((i * 13) % 7) - 3, 0, -(radius + 10 + (i * 5) % 9)), treeRadius, treeRadius * 3.6, i % 3 == 0)
	end

	-- the big Christmas tree
	Props.pine(village, CFrame.new(0, 0, 0), 11, 42, true)
	local star = Build.ball(village, "TreeStar", CFrame.new(0, 43.5, 0), 3.4, GOLD, Enum.Material.Neon, { CanCollide = false })
	Build.block(village, "TreeStar", CFrame.new(0, 43.5, 0) * CFrame.Angles(0, 0, math.rad(45)), Vector3.new(5, 5, 0.6), GOLD, Enum.Material.Neon, { CanCollide = false })
	Build.block(village, "TreeStar", CFrame.new(0, 43.5, 0), Vector3.new(5, 5, 0.6), GOLD, Enum.Material.Neon, { CanCollide = false })
	Build.light(star, GOLD, 50, 0.9)
	local treeLight = Build.ghost(village, { Name = "TreeGlow", Size = Vector3.new(1, 1, 1), CFrame = CFrame.new(0, 14, 0), Transparency = 1 })
	Build.light(treeLight, rgb(255, 226, 190), 44, 0.55)
	local giftColors = { RED, GREEN, rgb(66, 135, 245), rgb(170, 100, 220), GOLD }
	for i = 1, 9 do
		local a = i / 9 * math.pi * 2 + 0.3
		local size = 1.6 + (i % 3) * 0.5
		Props.present(village, CFrame.new(math.sin(a) * 7.5, 0, math.cos(a) * 7.5) * CFrame.Angles(0, a * 2, 0), size, giftColors[(i % #giftColors) + 1], i % 2 == 0 and GOLD or WHITE, true)
	end

	-- winner's podium
	local podium = layout.village.podium
	local podiumBase = CFrame.new(podium.x, 0, podium.z)
	Build.cylinder(village, "Podium", podiumBase * CFrame.new(0, 0.7, 0), 1.4, 13, WHITE)
	Build.cylinder(village, "Podium", podiumBase * CFrame.new(0, 1.4, 0), 2.8, 10, RED)
	Build.cylinder(village, "Podium", podiumBase * CFrame.new(0, 2.1, 0), 4.2, 7, GOLD, Enum.Material.Metal)
	local podiumSign = Build.ghost(village, { Name = "PodiumSign", Size = Vector3.new(1, 1, 1), CFrame = podiumBase * CFrame.new(0, 2, 0), Transparency = 1 })
	Build.billboard(podiumSign, "WINNER'S PODIUM", { height = 1.2, size = UDim2.fromScale(9, 1.3), color = GOLD, maxDistance = 70 })

	-- lamp posts on the compass points
	for i = 0, 3 do
		Props.lampPost(village, CFrame.Angles(0, i * math.pi / 2, 0) * CFrame.new(0, 0, -41))
	end

	-- "How to play" board (east side, facing the tree)
	local board = Build.block(village, "HowToPlayBoard", CFrame.lookAt(Vector3.new(66, 9.5, 0), Vector3.new(0, 9.5, 0)), Vector3.new(26, 15, 0.8), rgb(24, 60, 44), Enum.Material.Wood)
	Build.block(village, "BoardFrame", board.CFrame * CFrame.new(0, 0, 0.3), Vector3.new(27.4, 16.4, 0.6), GOLD)
	for _, x in ipairs({ -11, 11 }) do
		Build.cylinder(village, "BoardPost", board.CFrame * CFrame.new(x, -8.5, 0.4), 4, 1.2, DARK_WOOD, Enum.Material.Wood)
	end
	Build.signFace(board, Enum.NormalId.Front, table.concat({
		'<font color="#FFD250">HOW TO PLAY</font>',
		"1. Go to <b>YOUR</b> workshop and use the glowing <b>Travel Gate</b>.",
		"2. Sneak up and <b>GRAB</b> a present. That wakes the reindeer!",
		'3. <b>RUN</b> to the green <font color="#7CFFA0">Safe Line</font>. If the reindeer stomps, step out of the glowing lane!',
		"4. <b>OPEN</b> your present at your Toy Chest to get a magic toy.",
		string.format("5. First to beat all <b>%d</b> reindeer wins!", levelCount),
		'<font color="#FF8090">3 lives. Lose all 3 and you sit out for 10 seconds.</font>',
	}, "\n"), { alignX = Enum.TextXAlignment.Left })

	-- "Meet the reindeer" board (west side)
	local roster = Build.block(village, "ReindeerBoard", CFrame.lookAt(Vector3.new(-66, 9.5, 0), Vector3.new(0, 9.5, 0)), Vector3.new(26, 15, 0.8), rgb(60, 28, 34), Enum.Material.Wood)
	Build.block(village, "BoardFrame", roster.CFrame * CFrame.new(0, 0, 0.3), Vector3.new(27.4, 16.4, 0.6), GOLD)
	for _, x in ipairs({ -11, 11 }) do
		Build.cylinder(village, "BoardPost", roster.CFrame * CFrame.new(x, -8.5, 0.4), 4, 1.2, DARK_WOOD, Enum.Material.Wood)
	end
	local lines = { '<font color="#FFD250">MEET THE REINDEER</font>' }
	for i, level in ipairs(config.LEVELS) do
		table.insert(lines, string.format("<b>%d. %s</b> - %s", i, level.name, level.blurb))
	end
	Build.signFace(roster, Enum.NormalId.Front, table.concat(lines, "\n"), { alignX = Enum.TextXAlignment.Left })

	-- Santa's sleigh (south side) with the friendly reindeer hitched to it
	local sleighAt = CFrame.new(8, 0, 61)
	Build.block(village, "Sleigh", sleighAt * CFrame.new(0, 2.2, 0), Vector3.new(11, 2.6, 6), RED)
	Build.block(village, "SleighBack", sleighAt * CFrame.new(4.6, 4.6, 0), Vector3.new(1.6, 4.4, 6), RED)
	Build.block(village, "SleighFront", sleighAt * CFrame.new(-5.6, 3.2, 0) * CFrame.Angles(0, 0, math.rad(30)), Vector3.new(3, 1.2, 6), RED)
	Build.block(village, "SleighTrim", sleighAt * CFrame.new(0, 3.55, 0), Vector3.new(11.2, 0.3, 6.2), GOLD, Enum.Material.Metal, { CanCollide = false })
	Build.block(village, "SleighSeat", sleighAt * CFrame.new(2.4, 3.2, 0), Vector3.new(2.6, 0.8, 5), rgb(60, 110, 70), Enum.Material.Fabric)
	for _, z in ipairs({ -2.6, 2.6 }) do
		Build.block(village, "Runner", sleighAt * CFrame.new(-0.4, 0.3, z), Vector3.new(14, 0.4, 0.5), GOLD, Enum.Material.Metal)
		Build.block(village, "RunnerCurl", sleighAt * CFrame.new(-7.8, 1.1, z) * CFrame.Angles(0, 0, math.rad(-50)), Vector3.new(2.6, 0.4, 0.5), GOLD, Enum.Material.Metal, { CanCollide = false })
		for _, x in ipairs({ -3, 3 }) do
			Build.block(village, "Strut", sleighAt * CFrame.new(x, 0.7, z), Vector3.new(0.4, 0.8, 0.4), GOLD, Enum.Material.Metal, { CanCollide = false })
		end
	end
	Build.ball(village, "ToySack", sleighAt * CFrame.new(-1.6, 4.6, 0), 4.4, rgb(120, 70, 40), Enum.Material.Fabric)
	Props.present(village, sleighAt * CFrame.new(-1.2, 6.4, 0.8) * CFrame.Angles(0.3, 0.5, 0.2), 1.5, GREEN, GOLD)
	Props.present(village, sleighAt * CFrame.new(-2.4, 6.1, -0.9) * CFrame.Angles(0.2, 1.1, -0.3), 1.3, rgb(66, 135, 245), WHITE)

	local friends = {}
	local friendNames = config.VILLAGE_REINDEER or {}
	for i, name in ipairs(friendNames) do
		local z = 61 + (i - (#friendNames + 1) / 2) * 6
		local at = CFrame.lookAt(Vector3.new(-9, 0, z), Vector3.new(-30, 0, z))
		local deer = ReindeerModel.build(village, name, at)
		deer.model:SetAttribute("Mode", "friendly")
		deer.label.Text = name
		deer.prompt = Build.prompt(deer.root, "Pet", name, config.PROMPT_DISTANCE)
		deer.prompt:SetAttribute("Kind", "Pet")
		local hearts = Instance.new("ParticleEmitter")
		hearts.Name = "Hearts"
		hearts.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		hearts.Rate = 0
		hearts.Lifetime = NumberRange.new(1, 1.6)
		hearts.Speed = NumberRange.new(4, 7)
		hearts.SpreadAngle = Vector2.new(40, 40)
		hearts.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(1, 0) })
		hearts.Color = ColorSequence.new(rgb(255, 120, 170), rgb(255, 220, 230))
		hearts.LightEmission = 0.6
		hearts.EmissionDirection = Enum.NormalId.Top
		local heartsAt = Instance.new("Attachment")
		heartsAt.Position = Vector3.new(0, 6, -2)
		heartsAt.Parent = deer.root
		hearts.Parent = heartsAt
		deer.hearts = hearts
		deer.name = name
		Build.block(village, "Harness", CFrame.new(-1, 3.4, z), Vector3.new(10, 0.15, 0.15), rgb(90, 60, 40), nil, { CanCollide = false })
		table.insert(friends, deer)
	end

	-- a few snowmen to make the plaza feel lived in
	for i, spot in ipairs({ { 30, -58 }, { -30, -58 }, { 0, -66 } }) do
		Props.snowman(village, CFrame.lookAt(Vector3.new(spot[1], 0, spot[2]), Vector3.new(0, 0, 0)), 2.2 + (i % 2) * 0.4)
	end

	-- players appear here first; the rules move them to the right place straight away
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "VillageSpawn"
	spawn.Size = Vector3.new(10, 1, 10)
	spawn.CFrame = CFrame.new(0, -0.6, 30)
	spawn.Anchored = true
	spawn.CanCollide = false
	spawn.Transparency = 1
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Parent = village

	return { friends = friends }
end

-- Bases -----------------------------------------------------------------------

local function buildBase(folder, config, base)
	local model = Instance.new("Model")
	model.Name = "Base" .. base.index
	model.Parent = folder
	local frame = CFrame.new(base.x, 0, base.z) * CFrame.Angles(0, base.yaw, 0)
	local color = Build.fromTriple(base.color)
	local pale = color:Lerp(Color3.new(1, 1, 1), 0.55)
	local size = base.size

	Build.block(model, "Pad", frame * CFrame.new(0, 0.2, 0), Vector3.new(size, 0.5, size), pale, Enum.Material.WoodPlanks)
	for _, s in ipairs({ -1, 1 }) do
		Build.block(model, "Trim", frame * CFrame.new(s * (size / 2 - 0.4), 0.3, 0), Vector3.new(0.8, 0.6, size), color, nil, { CanCollide = false })
		Build.block(model, "Trim", frame * CFrame.new(0, 0.3, s * (size / 2 - 0.4)), Vector3.new(size, 0.6, 0.8), color, nil, { CanCollide = false })
	end

	-- workshop hut at the back
	Build.block(model, "BackWall", frame * CFrame.new(0, 5.9, 11.6), Vector3.new(20, 11, 1), WOOD, Enum.Material.WoodPlanks)
	for _, s in ipairs({ -1, 1 }) do
		Build.block(model, "SideWall", frame * CFrame.new(s * 10, 5.9, 8.6), Vector3.new(1, 11, 7), WOOD, Enum.Material.WoodPlanks)
		local roof = frame * CFrame.new(s * 5.4, 13.6, 8.2) * CFrame.Angles(0, 0, math.rad(-s * 24))
		Build.block(model, "Roof", roof, Vector3.new(12.6, 0.8, 9.6), color, nil, { CanCollide = false })
		Build.block(model, "RoofSnow", roof * CFrame.new(0, 0.55, 0), Vector3.new(12.2, 0.5, 9.2), SNOW, Enum.Material.Snow, { CanCollide = false })
		Props.lantern(model, frame * CFrame.new(s * 11.3, 0.4, -11.3), 1.1, color)
	end
	Build.block(model, "Gable", frame * CFrame.new(0, 12.4, 12), Vector3.new(19, 3, 0.6), WOOD, Enum.Material.WoodPlanks, { CanCollide = false })
	local signPart = Build.block(model, "SignBoard", frame * CFrame.new(0, 12.2, 3.6), Vector3.new(15, 2.6, 0.5), rgb(40, 34, 40), Enum.Material.Wood, { CanCollide = false })
	local sign = Build.signFace(signPart, Enum.NormalId.Front, "Workshop " .. base.index, { color = pale })
	local warm = Build.ghost(model, { Name = "HutLight", Size = Vector3.new(1, 1, 1), CFrame = frame * CFrame.new(0, 9, 8), Transparency = 1 })
	Build.light(warm, rgb(255, 214, 160), 26, 1.5)

	-- toy shelves inside the hut
	local slots = {}
	Build.block(model, "Shelf", frame * CFrame.new(0, 3.5, 10.5), Vector3.new(18, 0.3, 1.8), DARK_WOOD, Enum.Material.Wood, { CanCollide = false })
	Build.block(model, "Shelf", frame * CFrame.new(0, 6.7, 10.5), Vector3.new(18, 0.3, 1.8), DARK_WOOD, Enum.Material.Wood, { CanCollide = false })
	for _, x in ipairs({ -7, -3.5, 0, 3.5, 7 }) do
		table.insert(slots, frame * CFrame.new(x, 3.65, 10.4))
	end
	for _, x in ipairs({ -5.25, -1.75, 1.75, 5.25 }) do
		table.insert(slots, frame * CFrame.new(x, 6.85, 10.4))
	end
	local toys = Instance.new("Folder")
	toys.Name = "Toys"
	toys.Parent = model

	-- travel gate (left)
	local gateAt = frame * CFrame.new(-8, 0, 3)
	for _, s in ipairs({ -1, 1 }) do
		for k = 0, 5 do
			Build.cylinder(model, "GatePillar", gateAt * CFrame.new(s * 2.5, 0.75 + k * 1.5, 0), 1.5, 1.1, k % 2 == 0 and RED or WHITE)
		end
	end
	Build.block(model, "GateBeam", gateAt * CFrame.new(0, 9.4, 0), Vector3.new(6.4, 0.9, 1.3), color)
	Build.block(model, "GateSnow", gateAt * CFrame.new(0, 10, 0), Vector3.new(6, 0.4, 1.1), SNOW, Enum.Material.Snow, { CanCollide = false })
	local portal = Build.block(model, "Portal", gateAt * CFrame.new(0, 4.5, 0), Vector3.new(4, 9, 0.5), color:Lerp(Color3.new(1, 1, 1), 0.3), Enum.Material.Neon, { CanCollide = false, Transparency = 0.35 })
	Build.light(portal, color, 14, 1.3)
	local gatePrompt = Build.prompt(portal, "Enter paddock", "Travel Gate", config.PROMPT_DISTANCE)
	gatePrompt:SetAttribute("OwnerSlot", base.index)
	gatePrompt:SetAttribute("Kind", "Gate")
	local gateLabel = Build.billboard(portal, "TRAVEL GATE", { height = 7.6, size = UDim2.fromScale(11, 2.4), maxDistance = 90 })

	-- toy chest (right)
	local chestAt = frame * CFrame.new(8, 0, 3)
	local chest = Build.block(model, "ToyChest", chestAt * CFrame.new(0, 1.3, 0), Vector3.new(4.6, 2.2, 3), RED, Enum.Material.WoodPlanks)
	Build.block(model, "ChestTrim", chestAt * CFrame.new(0, 2.3, 0), Vector3.new(4.8, 0.3, 3.2), GOLD, Enum.Material.Metal, { CanCollide = false })
	Build.block(model, "ChestTrim", chestAt * CFrame.new(0, 1.3, -1.52), Vector3.new(0.7, 0.9, 0.2), GOLD, Enum.Material.Metal, { CanCollide = false })
	Build.block(model, "ChestLid", chestAt * CFrame.new(0, 3.3, 1.9) * CFrame.Angles(math.rad(-70), 0, 0), Vector3.new(4.6, 0.5, 3), RED, Enum.Material.WoodPlanks, { CanCollide = false })
	Build.block(model, "ChestBase", chestAt * CFrame.new(0, 0.3, 0), Vector3.new(5.4, 0.3, 3.8), DARK_WOOD, Enum.Material.Wood)
	local chestPrompt = Build.prompt(chest, "Open present", "Toy Chest", config.PROMPT_DISTANCE)
	chestPrompt:SetAttribute("OwnerSlot", base.index)
	chestPrompt:SetAttribute("Kind", "Chest")
	local chestLabel = Build.billboard(chest, "TOY CHEST", { height = 6.4, size = UDim2.fromScale(9, 2), maxDistance = 90 })
	local secured = Props.present(model, chestAt * CFrame.new(0, 2.45, 0), 2.1, color, GOLD)
	for _, p in ipairs(secured.parts) do
		p.Transparency = 1
	end
	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Name = "OpenBurst"
	sparkle.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparkle.Rate = 0
	sparkle.Lifetime = NumberRange.new(0.8, 1.6)
	sparkle.Speed = NumberRange.new(10, 18)
	sparkle.SpreadAngle = Vector2.new(70, 70)
	sparkle.Acceleration = Vector3.new(0, -18, 0)
	sparkle.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0) })
	sparkle.LightEmission = 0.8
	sparkle.Color = ColorSequence.new(GOLD, WHITE)
	sparkle.EmissionDirection = Enum.NormalId.Top
	sparkle.Parent = secured.box

	-- where the owner stands at the start
	Build.cylinder(model, "HomeSpot", frame * CFrame.new(0, 0.5, -5), 0.12, 5, color, Enum.Material.Neon, { CanCollide = false, Transparency = 0.4 })

	return {
		model = model,
		frame = frame,
		color = color,
		sign = sign,
		gatePrompt = gatePrompt,
		gateLabel = gateLabel,
		chestPrompt = chestPrompt,
		chestLabel = chestLabel,
		chest = chest,
		secured = secured,
		securedVisible = false,
		burst = sparkle,
		slots = slots,
		toys = toys,
		shown = {},
	}
end

-- Paddocks ---------------------------------------------------------------------

local function buildArena(folder, config, layout, index)
	local level = config.LEVELS[index]
	local arena = layout.arenas[index]
	local theme = THEMES[level.theme] or THEMES.meadow
	local model = Instance.new("Model")
	model.Name = string.format("Paddock%d_%s", index, level.name)
	model.Parent = folder
	local origin = CFrame.new(arena.cx, 0, arena.cz)
	local halfW, halfD, safeZ = arena.halfW, arena.halfD, arena.safeZ
	local levelCount = #config.LEVELS

	Build.block(model, "Ground", origin * CFrame.new(0, -0.4, 0), Vector3.new(halfW * 2 + 10, 1, halfD * 2 + 10), theme.ground, theme.material, { CustomPhysicalProperties = NORMAL_FRICTION })
	if level.theme == "stage" then
		for ix = -3, 3 do
			for iz = -4, 2 do
				if (ix + iz) % 2 == 0 then
					Build.block(model, "Tile", origin * CFrame.new(ix * 11, 0.12, iz * 11 - 4), Vector3.new(10.4, 0.06, 10.4), theme.accent:Lerp(Color3.new(1, 1, 1), 0.55), Enum.Material.Neon, { CanCollide = false, Transparency = 0.55 })
				end
			end
		end
	end

	-- safe zone
	local safeDepth = halfD - safeZ
	Build.block(model, "SafeZone", origin * CFrame.new(0, 0.13, safeZ + safeDepth / 2), Vector3.new(halfW * 2, 0.1, safeDepth), rgb(150, 235, 175), nil, { CanCollide = false, Transparency = 0.25 })
	Build.block(model, "SafeLine", origin * CFrame.new(0, 0.2, safeZ), Vector3.new(halfW * 2, 0.2, 1.6), rgb(60, 255, 130), Enum.Material.Neon, { CanCollide = false })
	for _, s in ipairs({ -1, 1 }) do
		Props.candy(model, origin * CFrame.new(s * (halfW - 2), 0, safeZ) * CFrame.Angles(0, s > 0 and math.pi or 0, 0), 1.2)
	end
	local safeSign = Build.ghost(model, { Name = "SafeSign", Size = Vector3.new(1, 1, 1), CFrame = origin * CFrame.new(0, 1, safeZ), Transparency = 1 })
	safeSign:SetAttribute("Level", index)
	game:GetService("CollectionService"):AddTag(safeSign, "ReindeerRunSafeSign")
	Build.billboard(safeSign, "SAFE LINE", { height = 8, size = UDim2.fromScale(18, 3), color = rgb(120, 255, 160), maxDistance = 220 })

	-- title banner at the far end, facing the entrance
	local banner = Build.block(model, "Banner", origin * CFrame.new(0, 19, -halfD - 3) * CFrame.Angles(0, math.pi, 0), Vector3.new(46, 10, 0.8), rgb(28, 40, 70), Enum.Material.Wood, { CanCollide = false })
	Build.block(model, "BannerFrame", banner.CFrame * CFrame.new(0, 0, 0.3), Vector3.new(47.4, 11.4, 0.6), theme.accent, nil, { CanCollide = false })
	for _, x in ipairs({ -22, 22 }) do
		Build.cylinder(model, "BannerPost", origin * CFrame.new(x, 7, -halfD - 2.6), 14, 1.4, DARK_WOOD, Enum.Material.Wood, { CanCollide = false })
	end
	Build.signFace(banner, Enum.NormalId.Front, string.format('<font color="#FFD250">Level %d of %d</font>\n<b>%s</b> - %s\n%s', index, levelCount, string.upper(level.name), level.place, level.blurb))

	-- fence (visible) and tall invisible walls so nobody leaves except across the safe line
	local railY = { 1.4, 3.2 }
	for _, s in ipairs({ -1, 1 }) do
		for _, y in ipairs(railY) do
			Build.block(model, "Rail", origin * CFrame.new(s * (halfW + 0.5), y, 0), Vector3.new(0.5, 0.5, halfD * 2 + 1), theme.fence, Enum.Material.Wood, { CanCollide = false })
			Build.block(model, "Rail", origin * CFrame.new(0, y, s * (halfD + 0.5)), Vector3.new(halfW * 2 + 1, 0.5, 0.5), theme.fence, Enum.Material.Wood, { CanCollide = false })
		end
		Build.block(model, "Wall", origin * CFrame.new(s * (halfW + 1.5), 30, 0), Vector3.new(2, 60, halfD * 2 + 5), WHITE, nil, { Transparency = 1, CanQuery = false })
		Build.block(model, "Wall", origin * CFrame.new(0, 30, s * (halfD + 1.5)), Vector3.new(halfW * 2 + 5, 60, 2), WHITE, nil, { Transparency = 1, CanQuery = false })
		for z = -halfD, halfD, 14 do
			Build.block(model, "FencePost", origin * CFrame.new(s * (halfW + 0.5), 2.2, z), Vector3.new(0.9, 4.4, 0.9), theme.fence, Enum.Material.Wood, { CanCollide = false })
		end
		for x = -halfW, halfW, 16 do
			Build.block(model, "FencePost", origin * CFrame.new(x, 2.2, s * (halfD + 0.5)), Vector3.new(0.9, 4.4, 0.9), theme.fence, Enum.Material.Wood, { CanCollide = false })
		end
		Props.lantern(model, origin * CFrame.new(s * (halfW - 3), 0, safeZ - 22), 1.2, theme.accent)
		Props.lantern(model, origin * CFrame.new(s * (halfW - 3), 0, -halfD + 4), 1.2, theme.accent)
	end
	Build.block(model, "Ceiling", origin * CFrame.new(0, 60, 0), Vector3.new(halfW * 2 + 6, 2, halfD * 2 + 6), WHITE, nil, { Transparency = 1, CanQuery = false })

	-- backdrop trees behind the far fence
	for i = 1, 7 do
		local x = -halfW + (i - 0.5) * (halfW * 2 / 7)
		Props.pine(model, origin * CFrame.new(x, 0, -halfD - 9 - (i % 3) * 3), 4 + (i % 2), 15 + (i % 3) * 3, level.theme == "stage" or level.theme == "candy")
	end

	-- props
	for i, o in ipairs(arena.obstacles) do
		Props.obstacle(model, o.kind, origin * CFrame.new(o.x, 0, o.z), o.r, o.spin, i)
	end

	-- the reindeer's bed
	local home = arena.deerHome
	Build.cylinder(model, "Bed", origin * CFrame.new(home.x, 0.2, home.z), 0.25, 10, rgb(214, 180, 110), Enum.Material.Sand, { CanCollide = false })
	Build.cylinder(model, "BedRim", origin * CFrame.new(home.x, 0.15, home.z), 0.2, 11.4, theme.accent, nil, { CanCollide = false })

	-- presents: daring ones are red, careful ones are green
	local gifts = {}
	for j, spot in ipairs(arena.gifts) do
		local at = origin * CFrame.new(spot.x, 0.1, spot.z) * CFrame.Angles(0, j * 0.7, 0)
		local present = Props.present(model, at, 2.6, spot.daring and RED or GREEN, spot.daring and GOLD or WHITE)
		local glow = Build.light(present.box, spot.daring and rgb(255, 120, 90) or rgb(120, 255, 160), 12, 1.2)
		local prompt = Build.prompt(present.box, "Grab", spot.daring and "Daring present" or "Present", config.PROMPT_DISTANCE)
		prompt:SetAttribute("Kind", "Gift")
		prompt:SetAttribute("Level", index)
		prompt:SetAttribute("Index", j)
		gifts[j] = { model = present.model, box = present.box, parts = present.parts, prompt = prompt, glow = glow, visible = true }
	end

	-- the glowing lane that shows where a charge will go
	local lane = Build.ghost(model, {
		Name = "ChargeLane",
		Size = Vector3.new(config.CATCH_RADIUS * 2, 0.12, 10),
		CFrame = origin * CFrame.new(0, 0.25, 0),
		Color = rgb(255, 120, 40),
		Material = Enum.Material.Neon,
		Transparency = 1,
	})

	local deer = ReindeerModel.build(model, level.name, origin * CFrame.new(home.x, 0, home.z) * CFrame.Angles(0, math.pi, 0))
	deer.model:SetAttribute("Level", index)

	return { model = model, origin = origin, gifts = gifts, deer = deer, lane = lane, laneVisible = false }
end

function WorldBuilder.build(config, layout)
	local old = workspace:FindFirstChild("ReindeerRunWorld")
	if old then
		old:Destroy()
	end
	-- a stock Baseplate would poke through the village floor
	local baseplate = workspace:FindFirstChild("Baseplate")
	if baseplate and baseplate:IsA("BasePart") then
		baseplate:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "ReindeerRunWorld"
	-- parented first: welded models (the reindeer) only move as one piece
	-- once they are inside the Workspace
	folder.Parent = workspace

	setupLighting()
	local village = buildVillage(folder, config, layout)
	local world = { folder = folder, bases = {}, arenas = {}, friends = village.friends }
	for i, base in ipairs(layout.bases) do
		world.bases[i] = buildBase(folder, config, base)
	end
	for i in ipairs(layout.arenas) do
		world.arenas[i] = buildArena(folder, config, layout, i)
	end
	return world
end

return WorldBuilder
