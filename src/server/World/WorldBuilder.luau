--[[
	Reindeer Run - builds the whole world from code.

	One round world: the Christmas village (the safe zone) round the big tree,
	every racer's workshop (a trophy room for their toys) on a ring inside it,
	Santa's Race Headquarters - the start line, the countdown and the winners'
	podium - in front of the way to the first reindeer, and one wedge-shaped
	region per reindeer all the way round. No gates: you walk out of the village
	straight into a region, across the glowing green safe line.

	Positions come from shared/Layout so the scenery always matches what the
	rule engine believes. Returns handles the server script needs (prompts,
	labels, presents, reindeer, ...).
]]

local Lighting = game:GetService("Lighting")

local shared = game:GetService("ReplicatedStorage"):WaitForChild("ReindeerRun")
local Build = require(shared:WaitForChild("Build"))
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
local SAFE = rgb(60, 255, 130)

local THEMES = {
	meadow = { ground = rgb(228, 238, 248), accent = rgb(250, 220, 90), material = Enum.Material.Snow },
	candy = { ground = rgb(246, 216, 230), accent = rgb(255, 120, 170), material = Enum.Material.Snow },
	fair = { ground = rgb(238, 232, 220), accent = rgb(255, 170, 60), material = Enum.Material.Snow },
	ridge = { ground = rgb(206, 214, 230), accent = rgb(150, 160, 190), material = Enum.Material.Slate },
	woods = { ground = rgb(214, 234, 214), accent = rgb(150, 110, 220), material = Enum.Material.Snow },
	hollow = { ground = rgb(126, 122, 156), accent = rgb(60, 200, 120), material = Enum.Material.Slate },
	lake = { ground = rgb(186, 224, 250), accent = rgb(90, 200, 255), material = Enum.Material.Ice },
	stage = { ground = rgb(216, 200, 238), accent = rgb(255, 150, 220), material = Enum.Material.SmoothPlastic },
	summit = { ground = rgb(188, 200, 236), accent = rgb(150, 220, 255), material = Enum.Material.Glacier },
}

local TIER_LOOK = {
	green = { box = GREEN, ribbon = WHITE, glow = rgb(120, 255, 160), size = 2.6, label = "Present" },
	red = { box = RED, ribbon = GOLD, glow = rgb(255, 120, 90), size = 2.8, label = "Lucky present" },
	gold = { box = GOLD, ribbon = RED, glow = rgb(255, 230, 120), size = 3.0, label = "Golden present" },
}
WorldBuilder.TIER_LOOK = TIER_LOOK

-- Every walking surface uses the same grip, whatever it is made of (ice would
-- otherwise be slippery; the rules decide where the ground is fast or slow).
local NORMAL_FRICTION = PhysicalProperties.new(0.7, 0.3, 0.5)
local UNSEEN = { Transparency = 1, CanQuery = false, CastShadow = false }
local SOFT = { CanCollide = false }
local DECOR = { CanCollide = false, CastShadow = false }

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
	atmosphere.Density = 0.2
	atmosphere.Offset = 0.2
	atmosphere.Color = rgb(205, 220, 255)
	atmosphere.Decay = rgb(120, 140, 200)
	atmosphere.Glare = 0.1
	atmosphere.Haze = 1.2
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

-- Scenery that must never be in anybody's way.
local function soften(model)
	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") then
			part.CanCollide = false
			part.CanQuery = false
		end
	end
	return model
end

-- A ground CFrame at world (x, z) whose local +Z points along (dx, dz).
local function facing(x, z, dx, dz)
	return CFrame.lookAt(Vector3.new(x, 0, z), Vector3.new(x - dx, 0, z - dz))
end

-- Santa's Race Headquarters ---------------------------------------------------
-- rc4 look: the whole of this block (to "Village" below) is the headquarters of
-- the North Pole Racing Club, in one palette (Config.CLUB_COLORS): deep red,
-- evergreen, gold and snow white, with candy stripes on the posts.
--   * the gateway on the avenue, for somebody walking up from the big tree
--   * places to wait, marked on the avenue
--   * the start grid: a numbered lane for each racer, and the chequered line
--   * the gantry over the line with the place's name on it, and on a bracket at
--     each end, a little way beyond the line and lower than the gantry, a race
--     clock that the racers on the line and the people waiting behind them can
--     both see
--   * the winners' podium beside the avenue, its top step lit
--   * a plate on the ring road in front of every territory's way in, with its
--     level number and the name of the place
-- Nothing here is solid except the gantry's two posts, the two lamp posts and
-- the podium (its steps and the wall behind them, see Layout's podiumBox).
-- Flat paint (the grid, the chequers, the plates) is one part each with the
-- drawing on it, and so is each string of bunting.

local function clubColors(config)
	local c = config.CLUB_COLORS or {}
	return {
		red = Build.fromTriple(c.red or { 170, 30, 44 }),
		green = Build.fromTriple(c.green or { 22, 92, 60 }),
		gold = Build.fromTriple(c.gold or { 248, 198, 76 }),
		snow = Build.fromTriple(c.snow or { 246, 248, 252 }),
		ink = Build.fromTriple(c.ink or { 24, 34, 58 }),
	}
end

local function hex(color)
	return string.format("#%02X%02X%02X", math.floor(color.R * 255 + 0.5), math.floor(color.G * 255 + 0.5), math.floor(color.B * 255 + 0.5))
end

-- An empty drawing on one face of a part: `rect` and `words` put things on it,
-- placed in shares (0..1) of the face.
local function canvas(part, face, pixelsPerStud, lightInfluence)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Art"
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = pixelsPerStud or 20
	gui.LightInfluence = lightInfluence or 0
	gui.Parent = part
	return gui
end

local function rect(gui, x, y, w, h, color, transparency)
	local frame = Instance.new("Frame")
	frame.BorderSizePixel = 0
	frame.BackgroundColor3 = color
	frame.BackgroundTransparency = transparency or 0
	frame.Position = UDim2.fromScale(x, y)
	frame.Size = UDim2.fromScale(w, h)
	frame.Parent = gui
	return frame
end

local function words(gui, x, y, w, h, text, color, font)
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromScale(x, y)
	label.Size = UDim2.fromScale(w, h)
	label.Text = text
	label.RichText = true
	label.TextScaled = true
	label.TextWrapped = true
	label.Font = font or Enum.Font.FredokaOne
	label.TextColor3 = color
	label.Parent = gui
	return label
end

-- Flat paint on the ground: an unseen slab `wide` across by `deep` along the way
-- `cf` faces, with a drawing on top. The drawing is `wide` by `deep` too, and
-- its top is the far edge for somebody looking along cf's -Z, who reads it the
-- right way up.
-- (A drawing on the top of a part is as wide as the part's Z side and as high as
-- its X side, with its top towards the part's -X - seen in Studio, candidate 4 -
-- so the slab is turned a quarter round under the drawing.)
local function groundArt(parent, name, cf, wide, deep, pixelsPerStud, lightInfluence)
	local part = Build.ghost(parent, { Name = name, Size = Vector3.new(deep, 0.1, wide), CFrame = cf * CFrame.Angles(0, -math.pi / 2, 0), Transparency = 1, CastShadow = false })
	return canvas(part, Enum.NormalId.Top, pixelsPerStud, lightInfluence), part
end

-- A string of little flags between two points, in the club's colours. One part.
local function bunting(parent, from, to, club, drop)
	local length = (to - from).Magnitude
	local mid = (from + to) / 2 - Vector3.new(0, (drop or 1.3) / 2, 0)
	local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	local part = Build.ghost(parent, { Name = "Bunting", Size = Vector3.new(length, drop or 1.3, 0.1), CFrame = CFrame.lookAt(mid, mid + Vector3.new(-flat.Z, 0, flat.X)) * CFrame.Angles(0, 0, -math.asin(math.clamp((to.Y - from.Y) / math.max(length, 0.1), -1, 1))), Transparency = 1, CastShadow = false })
	local count = math.max(4, math.floor(length))
	local colors = { club.red, club.snow, club.green, club.gold }
	local flags = {}
	for i = 1, count do
		flags[i] = string.format('<font color="%s">▼</font>', hex(colors[(i - 1) % #colors + 1]))
	end
	local text = table.concat(flags)
	for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
		local gui = canvas(part, face, 24, 0.5)
		rect(gui, 0, 0, 1, 0.06, club.ink)
		local label = words(gui, 0, 0.02, 1, 0.98, text, club.snow, Enum.Font.SourceSansBold)
		label.TextWrapped = false
	end
	return part
end

-- A candy-striped post standing on a green plinth, `top` studs tall.
local function clubPost(parent, at, top, diameter, club, solid)
	local extra = solid and {} or SOFT
	Build.block(parent, "PostFoot", at * CFrame.new(0, 0.5, 0), Vector3.new(diameter + 0.9, 1, diameter + 0.9), club.green, nil, extra)
	local each = (top - 1) / 4
	for i = 0, 3 do
		Build.cylinder(parent, "Post", at * CFrame.new(0, 1 + each * (i + 0.5), 0), each, diameter, i % 2 == 0 and club.red or club.snow, nil, extra)
	end
end

-- A sign board with a gold strip above and below and snow on top; the writing is
-- a big line and a smaller one. `cf` is its middle; its long side runs along
-- local X and it is read from local -Z (front) and +Z (back).
local function clubBoard(parent, name, cf, size, color, club, front, back)
	local board = Build.block(parent, name, cf, size, color, Enum.Material.Wood, SOFT)
	for _, s in ipairs({ -1, 1 }) do
		Build.block(parent, name .. "Trim", cf * CFrame.new(0, s * (size.Y / 2 + 0.12), 0), Vector3.new(size.X + 0.4, 0.26, size.Z + 0.24), club.gold, Enum.Material.Metal, DECOR)
	end
	Build.block(parent, name .. "Snow", cf * CFrame.new(0, size.Y / 2 + 0.42, 0), Vector3.new(size.X + 0.2, 0.36, size.Z + 0.5), SNOW, Enum.Material.Snow, DECOR)
	for face, lines in pairs({ [Enum.NormalId.Front] = front, [Enum.NormalId.Back] = back }) do
		local gui = canvas(board, face, 40, 0)
		words(gui, 0.02, 0.06, 0.96, 0.56, lines[1], club.gold)
		words(gui, 0.02, 0.62, 0.96, 0.32, lines[2], club.snow)
	end
	return board
end

local function buildHeadquarters(village, config, layout)
	local start = layout.start
	local lineZ = start.z
	local half = start.half + 3
	local radius = layout.village.radius
	local club = clubColors(config)
	local hqName = string.upper(config.HQ_NAME or "Santa's Race Headquarters")
	local clubName = string.upper(config.CLUB_NAME or "North Pole Racing Club")
	local crest = "★ " .. clubName .. " ★"
	local warm = rgb(255, 214, 160)

	-- the avenue: from the tree's plaza to the safe line, with a red kerb
	Build.block(village, "Avenue", CFrame.new(0, -0.1, (36 + radius) / 2), Vector3.new(half * 2 + 6, 0.5, radius - 36), rgb(206, 196, 214), Enum.Material.Cobblestone, { CustomPhysicalProperties = NORMAL_FRICTION, CastShadow = false })
	for _, s in ipairs({ -1, 1 }) do
		Build.block(village, "AvenueEdge", CFrame.new(s * (half + 3), 0.2, (40 + lineZ) / 2), Vector3.new(0.8, 0.3, lineZ - 40), club.red, nil, DECOR)
	end

	-- the gateway: two striped posts with lanterns and the name of the place
	local gateZ, gateHalf = 44, 11.5
	for _, s in ipairs({ -1, 1 }) do
		clubPost(village, CFrame.new(s * gateHalf, 0, gateZ), 11.4, 1.4, club, false)
		local bulb = Build.ball(village, "Bulb", CFrame.new(s * gateHalf, 16.9, gateZ), 1.8, club.gold, Enum.Material.Neon, DECOR)
		Build.light(bulb, warm, 22, 1)
	end
	clubBoard(village, "HeadquartersGate", CFrame.new(0, 13.5, gateZ), Vector3.new(gateHalf * 2 + 2.4, 4.2, 0.7), club.green, club, { hqName, crest .. "   Races start here" }, { clubName, "Good luck, racers!" })

	-- a lamp post each side of the avenue, and bunting from the gateway to them
	for _, s in ipairs({ -1, 1 }) do
		local lampX, lampZ = s * (half + 5), lineZ - 26.5
		Props.lampPost(village, CFrame.new(lampX, 0, lampZ))
		bunting(village, Vector3.new(s * gateHalf, 11.2, gateZ), Vector3.new(lampX, 10.2, lampZ), club)
	end

	-- places to wait: a ring painted on the avenue for each
	do
		local low, high = lineZ, 0
		for index = 1, 10 do
			local spot = layout.lobbySpot(index)
			low, high = math.min(low, spot.z), math.max(high, spot.z)
		end
		local wide, deep = half * 2, high - low + 6
		local midZ = (low + high) / 2
		local gui = groundArt(village, "WaitingPlaces", CFrame.new(0, 0.18, midZ), wide, deep, 10, 0.6)
		for index = 1, 10 do
			local spot = layout.lobbySpot(index)
			local ring = rect(gui, (spot.x + wide / 2 - 1.5) / wide, (spot.z - 1.5 - (midZ - deep / 2)) / deep, 3 / wide, 3 / deep, club.green, 1)
			local round = Instance.new("UICorner")
			round.CornerRadius = UDim.new(0.5, 0)
			round.Parent = ring
			local stroke = Instance.new("UIStroke")
			stroke.Color = club.green
			stroke.Thickness = 3
			stroke.Transparency = 0.15
			stroke.Parent = ring
		end
	end

	-- the start grid: a lane and a number for every racer, behind their place.
	-- (The drawing is turned round so that it reads the right way up for somebody
	-- standing behind the line: its left is the world's +X.)
	local gridBack, gridFront = start.pads[1].z - 5.5, lineZ - 1.5
	do
		local wide, deep = half * 2, gridFront - gridBack
		local gui = groundArt(village, "StartGrid", CFrame.new(0, 0.19, (gridBack + gridFront) / 2) * CFrame.Angles(0, math.pi, 0), wide, deep, 16, 0.35)
		local function across(x) -- world x -> share of the drawing
			return (wide / 2 - x) / wide
		end
		local spacing = #start.pads > 1 and math.abs(start.pads[2].x - start.pads[1].x) or 6
		-- (dark paint: the cobbles are pale, and paler still under the lamps)
		rect(gui, 0, 1 - 0.3 / deep, 1, 0.3 / deep, club.ink, 0.15) -- the back of the grid
		for i, pad in ipairs(start.pads) do
			for _, edge in ipairs(i == 1 and { -0.5, 0.5 } or { 0.5 }) do
				rect(gui, across(pad.x + edge * spacing) - 0.14 / wide, 0, 0.28 / wide, 1, club.ink, 0.15)
			end
			-- its number, on a gold plate just behind its place
			local plate = rect(gui, across(pad.x) - 1.3 / wide, 1 - 3.2 / deep, 2.6 / wide, 2.6 / deep, club.gold)
			local round = Instance.new("UICorner")
			round.CornerRadius = UDim.new(0.25, 0)
			round.Parent = plate
			words(gui, across(pad.x) - 1.1 / wide, 1 - 3.05 / deep, 2.2 / wide, 2.3 / deep, tostring(i), club.ink, Enum.Font.GothamBlack)
		end
	end
	-- one place each, in the racers' colours
	for i, pad in ipairs(start.pads) do
		local color = Build.fromTriple(config.BASE_COLORS[((i - 1) % #config.BASE_COLORS) + 1])
		Build.cylinder(village, "StartPlace", CFrame.new(pad.x, 0.2, pad.z), 0.12, 4.8, color, Enum.Material.Neon, { CanCollide = false, CastShadow = false, Transparency = 0.25 })
	end
	-- the start line, chequered
	do
		local line = Build.block(village, "StartLine", CFrame.new(0, 0.2, lineZ), Vector3.new(half * 2, 0.12, 3), club.snow, nil, DECOR)
		-- (on the top of a part a drawing's height runs along the part's long X side here)
		local gui = canvas(line, Enum.NormalId.Top, 8, 1)
		local squares = math.floor(half * 2 / 1.5 + 0.5)
		for column = 0, squares - 1 do
			rect(gui, (column % 2) * 0.5, column / squares, 0.5, 1 / squares, rgb(26, 30, 42))
		end
	end

	-- the gantry over the line: two solid striped posts, the name of the place
	-- across the top, the club's crest above it, a lantern at each end
	local postX = half + 0.5
	local headerY = 14.5
	for _, s in ipairs({ -1, 1 }) do
		clubPost(village, CFrame.new(s * postX, 0, lineZ), headerY - 1.75, 1.7, club, true)
		local bulb = Build.ball(village, "Bulb", CFrame.new(s * postX, headerY + 3.15, lineZ), 1.9, club.gold, Enum.Material.Neon, DECOR)
		Build.light(bulb, warm, 26, 1)
	end
	clubBoard(village, "StartGantry", CFrame.new(0, headerY, lineZ), Vector3.new(postX * 2 + 2, 3.5, 1), club.red, club, { hqName, crest }, { clubName, "START LINE" })
	do
		local at = CFrame.new(0, headerY + 4.5, lineZ) * CFrame.Angles(0, math.rad(90), 0)
		Build.part(village, { Name = "CrestRim", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.5, 5.6, 5.6), CFrame = at, Color = club.gold, Material = Enum.Material.Metal, CanCollide = false })
		local disc = Build.part(village, { Name = "Crest", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.7, 4.9, 4.9), CFrame = at, Color = club.green, CanCollide = false, CastShadow = false })
		for _, face in ipairs({ Enum.NormalId.Right, Enum.NormalId.Left }) do
			local gui = canvas(disc, face, 30, 0)
			words(gui, 0.2, 0.12, 0.6, 0.4, "❄", club.snow)
			words(gui, 0.14, 0.5, 0.72, 0.3, "N·P·R·C", club.gold, Enum.Font.GothamBlack)
		end
	end

	-- the race clocks: one on a bracket at each end of the gantry, eight studs
	-- beyond the line and below the gantry's board (so that from the places to
	-- wait the board does not hide them), facing the line. The server
	-- writes the first; the second copies it.
	local clock, copies = nil, {}
	local clockZ, clockX = lineZ + 8, postX - 5
	for _, s in ipairs({ -1, 1 }) do
		local from, to = Vector3.new(s * postX, 12.3, lineZ), Vector3.new(s * clockX, 12.8, clockZ)
		Build.block(village, "ClockArm", CFrame.lookAt((from + to) / 2, to), Vector3.new(0.5, 0.5, (to - from).Magnitude + 0.4), club.gold, Enum.Material.Metal, DECOR)
		local low = Vector3.new(s * postX, 8.6, lineZ)
		local brace = (from + to) / 2
		Build.block(village, "ClockBrace", CFrame.lookAt((low + brace) / 2, brace), Vector3.new(0.36, 0.36, (brace - low).Magnitude), club.gold, Enum.Material.Metal, DECOR)
		Build.block(village, "ClockYard", CFrame.new(s * clockX, 12.8, clockZ), Vector3.new(9.6, 0.4, 0.4), club.gold, Enum.Material.Metal, DECOR)
		Build.block(village, "ClockSnow", CFrame.new(s * clockX, 13.12, clockZ), Vector3.new(9.4, 0.26, 0.7), SNOW, Enum.Material.Snow, DECOR)
		local board = Build.block(village, "RaceClock", CFrame.new(s * clockX, 10.4, clockZ), Vector3.new(9, 4.4, 0.5), club.green, Enum.Material.Wood, SOFT)
		local gui = canvas(board, Enum.NormalId.Front, 30, 0)
		rect(gui, 0.02, 0.03, 0.96, 0.7, club.ink, 0.15)
		local label = words(gui, 0.05, 0.05, 0.9, 0.66, "", club.gold, Enum.Font.GothamBlack)
		label.Name = "Clock"
		words(gui, 0.03, 0.76, 0.94, 0.2, crest, club.snow)
		local behind = canvas(board, Enum.NormalId.Back, 30, 0)
		words(behind, 0.05, 0.12, 0.9, 0.45, clubName, club.gold)
		words(behind, 0.05, 0.6, 0.9, 0.28, "RACE CLOCK", club.snow)
		if clock then
			table.insert(copies, label)
		else
			clock = label
		end
	end
	clock:GetPropertyChangedSignal("Text"):Connect(function()
		for _, copy in ipairs(copies) do
			copy.Text = clock.Text
		end
	end)

	-- soft warm light over the grid and over the places to wait, so that nobody
	-- at headquarters stands in the dark at dusk (steady: nothing here flickers)
	for _, z in ipairs({ start.pads[1].z - 1, lineZ - 22 }) do
		local glow = Build.ghost(village, { Name = "HeadquartersGlow", Size = Vector3.new(1, 1, 1), CFrame = CFrame.new(0, 11, z), Transparency = 1 })
		Build.light(glow, warm, 40, 0.35)
	end

	-- the winners' podium: three steps side by side, facing the avenue, each with
	-- its number; the wall behind them; a lamp over the winner's step
	local podiums = layout.village.podiums
	local medals = { club.gold, rgb(206, 214, 226), rgb(205, 140, 90) }
	for place, spot in ipairs(podiums) do
		local top = spot.y - layout.spawnHeight
		local step = Build.block(village, "Podium", CFrame.new(spot.x, top / 2, spot.z), Vector3.new(6, top, 6.5), place == 1 and club.red or club.green, Enum.Material.WoodPlanks)
		Build.block(village, "PodiumTop", CFrame.new(spot.x, top + 0.1, spot.z), Vector3.new(6.3, 0.3, 6.8), medals[place], Enum.Material.Metal, SOFT)
		local gui = canvas(step, Enum.NormalId.Left, 30, 0)
		local across = math.min(top * 0.8, 2.6) -- (studs: a round plate with the number on it)
		local high, wide = across / top, across / 6.5
		local plate = rect(gui, 0.5 - wide / 2, 0.5 - high / 2, wide, high, medals[place])
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(0.5, 0)
		round.Parent = plate
		words(gui, 0.5 - wide / 2, 0.5 - high * 0.42, wide, high * 0.84, tostring(place), club.ink, Enum.Font.GothamBlack)
	end
	local first = podiums[1]
	local wall = Build.block(village, "PodiumBoard", CFrame.new(first.x + 4.2, 6.4, first.z), Vector3.new(0.8, 12.8, 21), club.green, Enum.Material.WoodPlanks)
	Build.block(village, "PodiumBoardTrim", CFrame.new(first.x + 4.2, 12.93, first.z), Vector3.new(1.04, 0.26, 21.3), club.gold, Enum.Material.Metal, DECOR)
	Build.block(village, "PodiumBoardSnow", CFrame.new(first.x + 4.2, 13.22, first.z), Vector3.new(1.3, 0.4, 21.4), SNOW, Enum.Material.Snow, DECOR)
	do
		local gui = canvas(wall, Enum.NormalId.Left, 30, 0)
		words(gui, 0.08, 0.05, 0.84, 0.17, "★ WINNERS ★", club.gold)
		words(gui, 0.2, 0.225, 0.6, 0.07, clubName, club.snow)
	end
	bunting(village, Vector3.new(first.x + 3.7, 12.7, first.z - 10.2), Vector3.new(first.x + 3.7, 12.7, first.z + 10.2), club, 1.1)
	-- a lamp on an arm over the winner's step, and a lantern at each end of the wall
	Build.block(village, "PodiumLampArm", CFrame.new(first.x + 2.3, 13.7, first.z), Vector3.new(4.4, 0.3, 0.3), club.gold, Enum.Material.Metal, DECOR)
	local lamp = Build.block(village, "PodiumLamp", CFrame.new(first.x + 0.2, 13.5, first.z), Vector3.new(1.3, 0.7, 1.3), club.gold, Enum.Material.Metal, DECOR)
	local spot = Instance.new("SpotLight")
	spot.Face = Enum.NormalId.Bottom
	spot.Angle = 55
	spot.Range = 20
	spot.Brightness = 1.4
	spot.Color = rgb(255, 232, 190)
	spot.Shadows = false
	spot.Parent = lamp
	for _, s in ipairs({ -1, 1 }) do
		local bulb = Build.ball(village, "Bulb", CFrame.new(first.x + 4.2, 14.1, first.z + s * 10), 1.6, club.gold, Enum.Material.Neon, DECOR)
		Build.light(bulb, warm, 18, 1)
	end

	-- every territory's way in: a plate on the ring road in front of it, the same
	-- for all, with the level's number and the name of the place (read by
	-- somebody walking out of the village)
	for index, region in ipairs(layout.regions) do
		local level = config.LEVELS[index]
		local frame = CFrame.new(region.ox, 0, region.oz) * CFrame.Angles(0, region.yaw, 0)
		local gui = groundArt(village, "WayInPlate", frame * CFrame.new(0, 0.17, 13.5), 17, 3.4, 16, 0.3)
		local plate = rect(gui, 0.01, 0.06, 0.98, 0.88, club.ink, 0.2)
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(0.5, 0)
		round.Parent = plate
		local stroke = Instance.new("UIStroke")
		stroke.Color = club.gold
		stroke.Thickness = 3
		stroke.Parent = plate
		words(gui, 0.06, 0.16, 0.88, 0.68, string.format('▲  <font color="%s">%d</font>  ·  %s  ▲', hex(club.gold), index, string.upper(level and level.place or "")), club.snow)
	end

	return { clock = clock, clockText = "" }
end

-- Village ---------------------------------------------------------------------

local function buildVillage(folder, config, layout)
	local village = Instance.new("Folder")
	village.Name = "Village"
	village.Parent = folder
	local radius = layout.village.radius
	local ring = config.RING_ROAD_RADIUS
	local alpha = math.pi / #config.LEVELS

	local reach = 0
	for _, region in ipairs(layout.regions) do
		reach = math.max(reach, (radius + region.depth) / math.cos(alpha))
	end
	layout.worldRadius = reach

	Build.cylinder(village, "SnowField", CFrame.new(0, -1, 0), 2, (reach + 70) * 2, rgb(232, 240, 252), Enum.Material.Snow, { CustomPhysicalProperties = NORMAL_FRICTION })
	Build.cylinder(village, "RingRoad", CFrame.new(0, -0.92, 0), 2, (ring + 7) * 2, rgb(196, 206, 226), Enum.Material.Cobblestone, { CustomPhysicalProperties = NORMAL_FRICTION })
	Build.cylinder(village, "Plaza", CFrame.new(0, -0.9, 0), 2, (ring - 7) * 2, SNOW, Enum.Material.Snow, { CustomPhysicalProperties = NORMAL_FRICTION })
	Build.cylinder(village, "Path", CFrame.new(0, -0.88, 0), 2, 72, rgb(196, 206, 226), Enum.Material.Cobblestone, { CustomPhysicalProperties = NORMAL_FRICTION })

	-- The glowing green ring: inside it you are safe.
	local segments = 84
	local segmentLength = 2 * math.pi * radius / segments + 0.3
	for i = 1, segments do
		local a = (i - 0.5) / segments * math.pi * 2
		Build.block(village, "SafeRing", CFrame.Angles(0, a, 0) * CFrame.new(0, 0.16, -radius), Vector3.new(segmentLength, 0.14, 2.6), SAFE, Enum.Material.Neon, DECOR)
	end
	for i = 0, 5 do
		local a = i / 6 * math.pi * 2
		local sign = Build.ghost(village, { Name = "SafeSign", Size = Vector3.new(1, 1, 1), CFrame = CFrame.new(math.sin(a) * (radius - 6), 1, math.cos(a) * (radius - 6)), Transparency = 1 })
		game:GetService("CollectionService"):AddTag(sign, "ReindeerRunSafeSign")
	end

	-- the big Christmas tree
	Props.pine(village, CFrame.new(0, 0, 0), 11, 42, true)
	local star = Build.ball(village, "TreeStar", CFrame.new(0, 43.5, 0), 3.4, GOLD, Enum.Material.Neon, SOFT)
	Build.block(village, "TreeStar", CFrame.new(0, 43.5, 0) * CFrame.Angles(0, 0, math.rad(45)), Vector3.new(5, 5, 0.6), GOLD, Enum.Material.Neon, SOFT)
	Build.block(village, "TreeStar", CFrame.new(0, 43.5, 0), Vector3.new(5, 5, 0.6), GOLD, Enum.Material.Neon, SOFT)
	Build.light(star, GOLD, 50, 0.9)
	local treeLight = Build.ghost(village, { Name = "TreeGlow", Size = Vector3.new(1, 1, 1), CFrame = CFrame.new(0, 14, 0), Transparency = 1 })
	Build.light(treeLight, rgb(255, 226, 190), 44, 0.55)
	local giftColors = { RED, GREEN, rgb(66, 135, 245), rgb(170, 100, 220), GOLD }
	for i = 1, 9 do
		local a = i / 9 * math.pi * 2 + 0.3
		local size = 1.6 + (i % 3) * 0.5
		Props.present(village, CFrame.new(math.sin(a) * 7.5, 0, math.cos(a) * 7.5) * CFrame.Angles(0, a * 2, 0), size, giftColors[(i % #giftColors) + 1], i % 2 == 0 and GOLD or WHITE, true)
	end

	local hq = buildHeadquarters(village, config, layout)

	-- Santa's sleigh, between two workshops, with the friendly reindeer hitched to it
	local sleighAt = CFrame.new(0, 0, -47) * CFrame.Angles(0, math.pi / 2, 0) -- its front (-X) points at the tree
	Build.block(village, "Sleigh", sleighAt * CFrame.new(0, 2.2, 0), Vector3.new(11, 2.6, 6), RED)
	Build.block(village, "SleighBack", sleighAt * CFrame.new(4.6, 4.6, 0), Vector3.new(1.6, 4.4, 6), RED)
	Build.block(village, "SleighFront", sleighAt * CFrame.new(-5.6, 3.2, 0) * CFrame.Angles(0, 0, math.rad(30)), Vector3.new(3, 1.2, 6), RED)
	Build.block(village, "SleighTrim", sleighAt * CFrame.new(0, 3.55, 0), Vector3.new(11.2, 0.3, 6.2), GOLD, Enum.Material.Metal, SOFT)
	Build.block(village, "SleighSeat", sleighAt * CFrame.new(2.4, 3.2, 0), Vector3.new(2.6, 0.8, 5), rgb(60, 110, 70), Enum.Material.Fabric)
	for _, z in ipairs({ -2.6, 2.6 }) do
		Build.block(village, "Runner", sleighAt * CFrame.new(-0.4, 0.3, z), Vector3.new(14, 0.4, 0.5), GOLD, Enum.Material.Metal)
		Build.block(village, "RunnerCurl", sleighAt * CFrame.new(-7.8, 1.1, z) * CFrame.Angles(0, 0, math.rad(-50)), Vector3.new(2.6, 0.4, 0.5), GOLD, Enum.Material.Metal, SOFT)
	end
	Build.ball(village, "ToySack", sleighAt * CFrame.new(-1.6, 4.6, 0), 4.4, rgb(120, 70, 40), Enum.Material.Fabric)
	Props.present(village, sleighAt * CFrame.new(-1.2, 6.4, 0.8) * CFrame.Angles(0.3, 0.5, 0.2), 1.5, GREEN, GOLD)
	Props.present(village, sleighAt * CFrame.new(-2.4, 6.1, -0.9) * CFrame.Angles(0.2, 1.1, -0.3), 1.3, rgb(66, 135, 245), WHITE)

	local friends = {}
	local friendNames = config.VILLAGE_REINDEER or {}
	for i, name in ipairs(friendNames) do
		local side = (i - (#friendNames + 1) / 2) * 6
		local spot = (sleighAt * CFrame.new(-17, 0, side)).Position
		local ahead = (sleighAt * CFrame.new(-40, 0, side)).Position
		local deer = ReindeerModel.build(village, name, CFrame.lookAt(spot, ahead))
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
		Build.block(village, "Harness", sleighAt * CFrame.new(-9, 3.4, side), Vector3.new(10, 0.15, 0.15), rgb(90, 60, 40), nil, SOFT)
		table.insert(friends, deer)
	end

	-- lamp posts round the ring road, between the workshops
	local n = #layout.bases
	for i = 1, n do
		local a = (i - 1) * (2 * math.pi / n)
		if i > 1 then -- (the first would stand on the start line)
			Props.lampPost(village, CFrame.new(math.sin(a) * (ring - 9), 0, math.cos(a) * (ring - 9)))
		end
		if i % 2 == 0 then
			Props.snowman(village, CFrame.lookAt(Vector3.new(math.sin(a + 0.16) * (ring - 12), 0, math.cos(a + 0.16) * (ring - 12)), Vector3.new(0, 0, 0)), 2.3)
		end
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

	return { friends = friends, hq = hq }
end

-- Borders between the regions, and the ends of the world ------------------------------

local function buildBorders(folder, config, layout)
	local model = Instance.new("Model")
	model.Name = "Borders"
	model.Parent = folder
	local radius = layout.village.radius
	local count = #layout.regions
	local alpha = math.pi / count
	for i, region in ipairs(layout.regions) do
		local nextRegion = layout.regions[i % count + 1]
		local beta = region.angle + alpha
		local outer = math.max(radius + region.depth, radius + nextRegion.depth) / math.cos(alpha) + 2
		local length = outer - radius
		local dirX, dirZ = math.sin(beta), math.cos(beta)
		local mid = radius + length / 2
		local frame = facing(dirX * mid, dirZ * mid, dirX, dirZ)
		Build.block(model, "Wall", frame * CFrame.new(0, 30, 0), Vector3.new(2, 60, length + 2), WHITE, nil, UNSEEN)
		Build.block(model, "SnowBank", frame * CFrame.new(0, 1.1, 0), Vector3.new(5.6, 2.6, length), SNOW, Enum.Material.Snow, SOFT)
		Build.block(model, "SnowBankTop", frame * CFrame.new(0, 2.6, 0), Vector3.new(3.4, 1, length), WHITE, Enum.Material.Snow, DECOR)
		-- candy-cane gate posts where the border meets the village
		local post = frame * CFrame.new(0, 0, -length / 2 - 1)
		for k = 0, 4 do
			Build.cylinder(model, "Post", post * CFrame.new(0, 0.9 + k * 1.8, 0), 1.8, 1.6, k % 2 == 0 and RED or WHITE, nil, SOFT)
		end
		local bulb = Build.ball(model, "Bulb", post * CFrame.new(0, 9.8, 0), 2, GOLD, Enum.Material.Neon, DECOR)
		Build.light(bulb, GOLD, 22, 1.1)
		-- a line of trees and lights along the border
		local trees = math.max(3, math.floor(length / 26))
		for t = 1, trees do
			local along = -length / 2 + (t - 0.4) * (length / trees)
			local size = 3.4 + ((i * 7 + t * 3) % 5) * 0.5
			soften(Props.pine(model, frame * CFrame.new(((t % 2) * 2 - 1) * 0.6, 1.5, along), size, size * 3.8, (t + i) % 3 == 0))
			if t % 2 == 0 then
				local lampColor = ({ rgb(255, 90, 90), rgb(255, 210, 80), rgb(110, 220, 140), rgb(110, 170, 255) })[(t + i) % 4 + 1]
				Build.ball(model, "Bulb", frame * CFrame.new(0, 4.2, along + length / trees / 2), 1.3, lampColor, Enum.Material.Neon, DECOR)
			end
		end
	end
	return model
end

-- Bases -----------------------------------------------------------------------

local function buildBase(folder, config, base)
	local model = Instance.new("Model")
	model.Name = "Base" .. base.index
	model.Parent = folder
	-- local +Z points out of the village: the hut stands with its back to the tree
	local frame = CFrame.new(base.x, 0, base.z) * CFrame.Angles(0, base.yaw, 0)
	local color = Build.fromTriple(base.color)
	local pale = color:Lerp(Color3.new(1, 1, 1), 0.55)
	local size = base.size

	Build.block(model, "Pad", frame * CFrame.new(0, 0.2, 0), Vector3.new(size, 0.5, size), pale, Enum.Material.WoodPlanks, { CustomPhysicalProperties = NORMAL_FRICTION })
	for _, s in ipairs({ -1, 1 }) do
		Build.block(model, "Trim", frame * CFrame.new(s * (size / 2 - 0.4), 0.3, 0), Vector3.new(0.8, 0.6, size), color, nil, SOFT)
		Build.block(model, "Trim", frame * CFrame.new(0, 0.3, s * (size / 2 - 0.4)), Vector3.new(size, 0.6, 0.8), color, nil, SOFT)
	end

	-- workshop hut on the inner side
	local backWall = Build.block(model, "BackWall", frame * CFrame.new(0, 5.9, -9.6), Vector3.new(20, 11, 1), WOOD, Enum.Material.WoodPlanks)
	for _, s in ipairs({ -1, 1 }) do
		Build.block(model, "SideWall", frame * CFrame.new(s * 10, 5.9, -6.6), Vector3.new(1, 11, 7), WOOD, Enum.Material.WoodPlanks)
		local roof = frame * CFrame.new(s * 5.4, 13.6, -6.2) * CFrame.Angles(0, 0, math.rad(-s * 24))
		Build.block(model, "Roof", roof, Vector3.new(12.6, 0.8, 9.6), color, nil, SOFT)
		Build.block(model, "RoofSnow", roof * CFrame.new(0, 0.55, 0), Vector3.new(12.2, 0.5, 9.2), SNOW, Enum.Material.Snow, SOFT)
		Props.lantern(model, frame * CFrame.new(s * 9.2, 0.4, 9.2), 1.1, color)
	end
	Build.block(model, "Gable", frame * CFrame.new(0, 12.4, -10), Vector3.new(19, 3, 0.6), WOOD, Enum.Material.WoodPlanks, SOFT)
	local signPart = Build.block(model, "SignBoard", frame * CFrame.new(0, 12.2, -1.6), Vector3.new(15, 2.6, 0.5), rgb(40, 34, 40), Enum.Material.Wood, SOFT)
	local sign = Build.signFace(signPart, Enum.NormalId.Back, "Trophy Room " .. base.index, { color = pale })
	local warm = Build.ghost(model, { Name = "HutLight", Size = Vector3.new(1, 1, 1), CFrame = frame * CFrame.new(0, 9, -6), Transparency = 1 })
	Build.light(warm, rgb(255, 214, 160), 26, 1.5)
	-- how to play, in four pictures, on the wall that faces the tree
	Build.signFace(backWall, Enum.NormalId.Front, '<font color="#FFD250">HOW TO PLAY</font>\n🎁 GRAB a present\n🏃 RUN over the green line\n✨ OPEN it: a magic toy!\n⭐ Beat all 7 reindeer!', { pixelsPerStud = 24 })

	-- a tall flag in the owner's colour, so the workshop is easy to find
	Build.cylinder(model, "FlagPole", frame * CFrame.new(-9.2, 10, -9.2), 20, 0.6, DARK_WOOD, Enum.Material.Wood, SOFT)
	Build.block(model, "Flag", frame * CFrame.new(-6.4, 18.2, -9.2), Vector3.new(5.2, 3.2, 0.2), color, Enum.Material.Fabric, DECOR)
	local flagTop = Build.ball(model, "FlagTop", frame * CFrame.new(-9.2, 20.4, -9.2), 1.2, GOLD, Enum.Material.Neon, DECOR)
	local flagLabel = Build.billboard(flagTop, "", { height = 3.2, size = UDim2.fromScale(20, 3.4), color = pale, maxDistance = 260 })

	-- toy shelves inside the hut
	local slots = {}
	Build.block(model, "Shelf", frame * CFrame.new(0, 3.5, -8.5), Vector3.new(18, 0.3, 1.8), DARK_WOOD, Enum.Material.Wood, SOFT)
	Build.block(model, "Shelf", frame * CFrame.new(0, 6.7, -8.5), Vector3.new(18, 0.3, 1.8), DARK_WOOD, Enum.Material.Wood, SOFT)
	local turn = CFrame.Angles(0, math.pi, 0)
	for _, x in ipairs({ -7, -3.5, 0, 3.5, 7 }) do
		table.insert(slots, frame * CFrame.new(x, 3.65, -8.4) * turn)
	end
	for _, x in ipairs({ -5.25, -1.75, 1.75, 5.25 }) do
		table.insert(slots, frame * CFrame.new(x, 6.85, -8.4) * turn)
	end
	local toys = Instance.new("Folder")
	toys.Name = "Toys"
	toys.Parent = model

	-- a toy chest by the door (decoration now: presents are opened wherever their
	-- owner stands in the safe zone, and the toys they hold go on the shelves here)
	local chestAt = frame * CFrame.new(5.5, 0.45, 6) * turn
	local chest = Build.block(model, "ToyChest", chestAt * CFrame.new(0, 1.3, 0), Vector3.new(4.6, 2.2, 3), RED, Enum.Material.WoodPlanks)
	Build.block(model, "ChestTrim", chestAt * CFrame.new(0, 2.3, 0), Vector3.new(4.8, 0.3, 3.2), GOLD, Enum.Material.Metal, SOFT)
	Build.block(model, "ChestTrim", chestAt * CFrame.new(0, 1.3, -1.52), Vector3.new(0.7, 0.9, 0.2), GOLD, Enum.Material.Metal, SOFT)
	Build.block(model, "ChestLid", chestAt * CFrame.new(0, 3.3, 1.9) * CFrame.Angles(math.rad(-70), 0, 0), Vector3.new(4.6, 0.5, 3), RED, Enum.Material.WoodPlanks, SOFT)
	Build.block(model, "ChestBase", chestAt * CFrame.new(0, 0.2, 0), Vector3.new(5.4, 0.3, 3.8), DARK_WOOD, Enum.Material.Wood)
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
	sparkle.Parent = chest

	-- this racer's decoy (a jolly jack-in-the-box), kept out of sight until it is used
	local decoy = Instance.new("Model")
	decoy.Name = "Decoy"
	local decoyRoot = Build.ghost(decoy, { Name = "Root", Size = Vector3.new(2.6, 2.6, 2.6), CFrame = CFrame.new(base.x, -40, base.z), Color = color })
	local function decoyPiece(offset, sizeVector, pieceColor, shape, material)
		local piece = Build.ghost(decoy, { Name = "Piece", Size = sizeVector, CFrame = decoyRoot.CFrame * offset, Color = pieceColor, Shape = shape or Enum.PartType.Block, Material = material or Enum.Material.SmoothPlastic, Anchored = false, Massless = true })
		Build.weld(decoyRoot, piece)
		return piece
	end
	decoyPiece(CFrame.new(0, 2.2, 0), Vector3.new(0.7, 1.8, 0.7), rgb(190, 190, 200), nil, Enum.Material.Metal)
	decoyPiece(CFrame.new(0, 3.9, 0), Vector3.new(2.4, 2.4, 2.4), rgb(255, 224, 196), Enum.PartType.Ball)
	decoyPiece(CFrame.new(0, 5.5, 0), Vector3.new(1.5, 1.5, 1.5), color, Enum.PartType.Ball)
	local decoyGlow = decoyPiece(CFrame.new(0, 6.6, 0), Vector3.new(0.9, 0.9, 0.9), GOLD, Enum.PartType.Ball, Enum.Material.Neon)
	Build.light(decoyGlow, GOLD, 12, 1.2)
	Build.billboard(decoyRoot, "DECOY", { height = 8.4, size = UDim2.fromScale(7, 1.6), color = GOLD, maxDistance = 120 })
	decoy.PrimaryPart = decoyRoot
	decoy.Parent = model

	return {
		model = model,
		frame = frame,
		color = color,
		sign = sign,
		flagLabel = flagLabel,
		chest = chest,
		burst = sparkle,
		slots = slots,
		toys = toys,
		shown = {},
		decoy = { model = decoy, root = decoyRoot, rest = decoyRoot.CFrame, visible = false },
	}
end

-- Regions ----------------------------------------------------------------------

local function buildRegion(folder, config, layout, index)
	local level = config.LEVELS[index]
	local region = layout.regions[index]
	local theme = THEMES[level.theme] or THEMES.meadow
	local spec = region.spec
	local model = Instance.new("Model")
	model.Name = string.format("Region%d_%s", index, level.name)
	model.Parent = folder
	local frame = CFrame.new(region.ox, 0, region.oz) * CFrame.Angles(0, region.yaw, 0)
	local depth = region.depth
	local levelCount = #config.LEVELS

	-- A ground CFrame at a place in the region whose local X runs along (dx, dz).
	local function along(x, z, dx, dz)
		return frame * CFrame.new(x, 0, z) * CFrame.Angles(0, math.atan2(-dz, dx), 0)
	end

	-- ground: strips that widen with the wedge (their stepped edges are under the border snow)
	local strip = 8
	local lift = 0.04 + (index % 2) * 0.01
	local z = 10
	while z > -depth - 2 do
		local nextZ = math.max(z - strip, -depth - 2)
		local midZ = (z + nextZ) / 2
		local half = region.halfWidth(midZ) + 0.4
		Build.block(model, "Ground", frame * CFrame.new(0, lift - 0.5, midZ), Vector3.new(half * 2, 1, z - nextZ), theme.ground, theme.material, { CustomPhysicalProperties = NORMAL_FRICTION, CastShadow = false })
		z = nextZ
	end

	-- the end of the world: an unseen wall and a row of big trees behind it
	local endHalf = region.halfWidth(-depth) + 6
	Build.block(model, "EndWall", frame * CFrame.new(0, 30, -depth - 1.5), Vector3.new(endHalf * 2, 60, 2), WHITE, nil, UNSEEN)
	Build.block(model, "EndBank", frame * CFrame.new(0, 1.3, -depth - 3), Vector3.new(endHalf * 2, 3, 5), SNOW, Enum.Material.Snow, SOFT)
	local backdrop = math.max(5, math.floor(endHalf / 14))
	for i = 1, backdrop do
		local x = -endHalf + (i - 0.5) * (endHalf * 2 / backdrop)
		soften(Props.pine(model, frame * CFrame.new(x, 0, -depth - 9 - (i % 3) * 4), 5 + (i % 2), 19 + (i % 3) * 4, level.theme == "stage" or level.theme == "candy"))
	end

	-- the safe line, written on the ground for somebody running home
	-- (a drawing on a part's top face is as wide as the part's Z side, with its top towards
	-- the part's -X: so the part is long in Z and turned a quarter round)
	for _, x in ipairs({ -0.5, 0, 0.5 }) do
		local word = Build.block(model, "SafeWord", frame * CFrame.new(x * region.halfWidth(0), 0.14, 7) * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(0, -math.pi / 2, 0), Vector3.new(4, 0.1, 16), WHITE, nil, { CanCollide = false, CanQuery = false, CastShadow = false, Transparency = 1 })
		Build.signFace(word, Enum.NormalId.Top, '<font color="#3CFF82">✔ SAFE ZONE</font>', { pixelsPerStud = 16 })
	end

	-- the way in: a festive arch just inside the village, and the name high above it
	Props.archway(model, frame * CFrame.new(0, 0, 1.5), 30, theme.accent, string.format("%d  %s", index, string.upper(level.name)), level.place)
	local beacon = Build.ghost(model, { Name = "Beacon", Size = Vector3.new(1, 1, 1), CFrame = frame * CFrame.new(0, 19, 1.5), Transparency = 1 })
	beacon:SetAttribute("Level", index)
	game:GetService("CollectionService"):AddTag(beacon, "ReindeerRunBeacon")
	Build.billboard(beacon, string.format("%d · %s", index, string.upper(level.name)), { height = 4, size = UDim2.fromScale(30, 5), color = theme.accent:Lerp(Color3.new(1, 1, 1), 0.35), maxDistance = 520 })

	-- a banner at the far end, facing the village
	local banner = Build.block(model, "Banner", frame * CFrame.new(0, 19, -depth - 4), Vector3.new(46, 10, 0.8), rgb(28, 40, 70), Enum.Material.Wood, SOFT)
	Build.block(model, "BannerFrame", banner.CFrame * CFrame.new(0, 0, -0.3), Vector3.new(47.4, 11.4, 0.6), theme.accent, nil, SOFT)
	Build.signFace(banner, Enum.NormalId.Back, string.format('<font color="#FFD250">Level %d of %d</font>\n<b>%s</b> - %s\n%s', index, levelCount, string.upper(level.name), level.place, level.blurb))

	-- walls, with their gaps
	local houses = 0
	for _, rect in ipairs(region.walls) do
		local at = along(rect.x, rect.z, rect.dx, rect.dz)
		if rect.block then
			houses = houses + 1
			if rect.kind == "stall" then
				Props.stall(model, at, rect.hl * 2, rect.ht * 2, houses + index)
				Build.block(model, "StallBlock", at * CFrame.new(0, 7, 0), Vector3.new(rect.hl * 2, 14, rect.ht * 2), WHITE, nil, UNSEEN)
			else
				Props.house(model, at, rect.hl * 2, rect.ht * 2, houses + index)
			end
		elseif rect.solid then
			Props.wall(model, rect.kind, at, rect.hl * 2, rect.ht)
			Build.block(model, "WallBlock", at * CFrame.new(0, 7, 0), Vector3.new(rect.hl * 2, 14, rect.ht * 2), WHITE, nil, UNSEEN)
		end
	end
	for _, gap in ipairs(region.gaps) do
		Props.gap(model, gap.kind, along(gap.x, gap.z, gap.dx, gap.dz), gap.width, gap.crawl)
	end

	-- hiding places, deep snow, smooth ice
	for _, hide in ipairs(region.hides) do
		Props.hide(model, level.theme, frame * CFrame.new(hide.x, 0, hide.z), config.HIDE_RADIUS)
	end
	for _, drift in ipairs(region.drifts) do
		Props.drift(model, frame * CFrame.new(drift.x, 0, drift.z), drift.r)
	end
	for _, slide in ipairs(region.slides) do
		Props.slide(model, frame * CFrame.new(slide.x, 0, slide.z), slide.r)
	end
	for _, lane in ipairs(region.lanes) do
		-- its arrows point at whichever end is nearer the village
		local dx, dz = lane.dx, lane.dz
		if dz < 0 then
			dx, dz = -dx, -dz
		end
		Props.lane(model, along(lane.x, lane.z, dx, dz), lane.hl * 2, lane.ht)
	end

	-- scenery. Landmarks are solid all the way through, so nobody can stand
	-- inside one where the reindeer cannot follow.
	for i, o in ipairs(region.obstacles) do
		local at = frame * CFrame.new(o.x, 0, o.z)
		if o.mark then
			Props.landmark(model, o.kind, at, o.r)
			Build.cylinder(model, "LandmarkBlock", at * CFrame.new(0, 8, 0), 16, (o.r - 0.4) * 2, WHITE, nil, UNSEEN)
		else
			Props.obstacle(model, o.kind, at, o.r, o.spin, i)
		end
	end

	-- a cave has rock ribs and glowing crystals overhead
	if spec.roof then
		local from = spec.roof.from * depth
		local ribs = math.floor((depth - from) / 22)
		for i = 0, ribs do
			local rz = -from - i * 22
			local half = region.halfWidth(rz)
			Build.block(model, "CaveRib", frame * CFrame.new(0, 27 + (i % 2) * 2, rz), Vector3.new(half * 2, 5, 6), rgb(70, 66, 92), Enum.Material.Slate, { CanCollide = false, CanQuery = false })
			for k = -1, 1 do
				local drop = 5 + ((i + k) % 3) * 2
				Build.block(model, "Stalactite", frame * CFrame.new(k * half * 0.55, 25 - drop / 2 + (i % 2) * 2, rz), Vector3.new(2.2, drop, 2.2), rgb(84, 80, 108), Enum.Material.Slate, { CanCollide = false, CanQuery = false, CastShadow = false })
			end
			local glow = Build.ball(model, "CaveGlow", frame * CFrame.new(((i % 2) * 2 - 1) * half * 0.3, 23, rz), 1.6, rgb(110, 235, 255), Enum.Material.Neon, { CanCollide = false, CanQuery = false, CastShadow = false })
			Build.light(glow, rgb(110, 235, 255), 34, 1.3)
		end
	end
	if spec.sky == "aurora" then
		-- the northern lights over the summit: a few long, still ribbons of soft colour
		-- high above (nothing moves or flashes; they are scenery, not light sources)
		local ribbons = { { -0.5, 0.45, 96, rgb(90, 255, 190), 18 }, { 0.15, 0.6, 108, rgb(120, 200, 255), -12 }, { 0.55, 0.8, 100, rgb(190, 130, 255), 22 }, { -0.2, 0.9, 116, rgb(90, 255, 190), -8 } }
		for _, r in ipairs(ribbons) do
			local rz = -r[2] * depth
			local half = region.halfWidth(rz)
			Build.block(model, "Aurora", frame * CFrame.new(r[1] * half * 0.5, r[3], rz) * CFrame.Angles(0, math.rad(r[5]), math.rad(8)), Vector3.new(half * 1.5, 26, 1.2), r[4], Enum.Material.Neon, { CanCollide = false, CanQuery = false, CastShadow = false, Transparency = 0.8 })
		end
	end
	if level.theme == "stage" then
		-- a glowing dance floor round the reindeer
		for ix = -2, 2 do
			for iz = -2, 2 do
				if (ix + iz) % 2 == 0 then
					Build.block(model, "Tile", frame * CFrame.new(region.deerHome.x + ix * 11, 0.14, region.deerHome.z + iz * 11), Vector3.new(10.4, 0.06, 10.4), theme.accent:Lerp(Color3.new(1, 1, 1), 0.55), Enum.Material.Neon, { CanCollide = false, Transparency = 0.6, CastShadow = false })
				end
			end
		end
	end

	-- the reindeer's bed
	local home = region.deerHome
	Build.cylinder(model, "Bed", frame * CFrame.new(home.x, 0.2, home.z), 0.25, 10, rgb(214, 180, 110), Enum.Material.Sand, DECOR)
	Build.cylinder(model, "BedRim", frame * CFrame.new(home.x, 0.15, home.z), 0.2, 11.4, theme.accent, nil, DECOR)

	-- presents: every place one can be. The server shows the ones that are out.
	local gifts = {}
	for j, spot in ipairs(region.gifts) do
		local look = TIER_LOOK[spot.tier] or TIER_LOOK.green
		local at = frame * CFrame.new(spot.x, 0.1, spot.z) * CFrame.Angles(0, j * 0.7, 0)
		local present = Props.present(model, at, look.size, look.box, look.ribbon)
		local glow = Build.light(present.box, look.glow, spot.tier == "gold" and 18 or 12, 1.2)
		local prompt = Build.prompt(present.box, "Grab", look.label, config.PROMPT_DISTANCE)
		prompt:SetAttribute("Kind", "Gift")
		prompt:SetAttribute("Level", index)
		prompt:SetAttribute("Index", j)
		prompt:SetAttribute("Tier", spot.tier)
		prompt.Enabled = false
		glow.Enabled = false
		for _, part in ipairs(present.parts) do
			part.Transparency = 1
		end
		local sparkles = nil
		if spot.tier ~= "green" then
			sparkles = Instance.new("ParticleEmitter")
			sparkles.Name = "Twinkle"
			sparkles.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			sparkles.Rate = spot.tier == "gold" and 7 or 3
			sparkles.Lifetime = NumberRange.new(0.8, 1.4)
			sparkles.Speed = NumberRange.new(1.5, 3)
			sparkles.SpreadAngle = Vector2.new(180, 180)
			sparkles.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) })
			sparkles.LightEmission = 0.8
			sparkles.Color = ColorSequence.new(look.glow, WHITE)
			sparkles.Enabled = false
			sparkles.Parent = present.box
		end
		gifts[j] = { model = present.model, box = present.box, parts = present.parts, prompt = prompt, glow = glow, sparkles = sparkles, visible = false, tier = spot.tier }
	end

	-- the glowing lane that shows where a charge will go, and the ring that
	-- shows where a pounce will land
	local lane = Build.ghost(model, {
		Name = "ChargeLane",
		Size = Vector3.new(config.CATCH_RADIUS * 2, 0.12, 10),
		CFrame = frame * CFrame.new(0, -6, -depth / 2),
		Color = rgb(255, 120, 40),
		Material = Enum.Material.Neon,
		Transparency = 1,
	})
	local ring = Build.ghost(model, {
		Name = "PounceRing",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.14, 10, 10),
		CFrame = frame * CFrame.new(0, -6, -depth / 2) * CFrame.Angles(0, 0, math.rad(90)),
		Color = rgb(255, 90, 160),
		Material = Enum.Material.Neon,
		Transparency = 1,
	})

	local deer = ReindeerModel.build(model, level.name, frame * CFrame.new(home.x, 0, home.z))
	deer.model:SetAttribute("Level", index)

	-- the searchlight's patch of light on the ground (Beacon): two flat wedges that
	-- make one long triangle with its point at the reindeer. The server turns it as
	-- the light sweeps; what is inside it is what the rules call "in the light".
	local beam = nil
	if level.beam then
		beam = {}
		local length = level.beam.range
		local half = length * math.tan(level.beam.half)
		for side = 1, 2 do
			local wedge = Instance.new("WedgePart")
			wedge.Name = "SearchBeam"
			wedge.Anchored = true
			wedge.CanCollide = false
			wedge.CanQuery = false
			wedge.CanTouch = false
			wedge.CastShadow = false
			wedge.Massless = true
			wedge.Material = Enum.Material.Neon
			wedge.Color = rgb(196, 236, 255)
			wedge.Transparency = 1
			wedge.Size = Vector3.new(0.1, half, length)
			wedge.CFrame = frame * CFrame.new(0, -6, -depth / 2)
			wedge.Parent = model
			game:GetService("CollectionService"):AddTag(wedge, "ReindeerRunBeamLight")
			beam[side] = wedge
		end
		beam.length, beam.half = length, half
	end

	return { model = model, frame = frame, gifts = gifts, deer = deer, lane = lane, laneVisible = false, ring = ring, ringVisible = false, beam = beam, beamVisible = false }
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
	buildBorders(folder, config, layout)
	local world = { folder = folder, bases = {}, regions = {}, friends = village.friends, hq = village.hq }
	for i, base in ipairs(layout.bases) do
		world.bases[i] = buildBase(folder, config, base)
	end
	for i in ipairs(layout.regions) do
		world.regions[i] = buildRegion(folder, config, layout, i)
	end
	world.arenas = world.regions -- the old name
	local parts = 0
	for _, item in ipairs(folder:GetDescendants()) do
		if item:IsA("BasePart") then
			parts = parts + 1
		end
	end
	world.partCount = parts
	return world
end

return WorldBuilder
