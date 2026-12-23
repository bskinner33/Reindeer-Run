--[[
	Reindeer Run - scenery props (trees, snowmen, candy canes, presents ...).
	Every prop is built upright on a ground CFrame `at`.

	Paddock obstacles are solid for players; their footprint matches the
	radius the rule engine uses for the reindeer (shared/Layout.OBSTACLE_RADIUS).
]]

local Build = require(game:GetService("ReplicatedStorage"):WaitForChild("ReindeerRun"):WaitForChild("Build"))

local Props = {}

local SNOW = Color3.fromRGB(240, 246, 255)
local PINE = Color3.fromRGB(36, 110, 70)
local WOOD = Color3.fromRGB(110, 74, 48)
local RED = Color3.fromRGB(214, 50, 60)
local GOLD = Color3.fromRGB(255, 210, 80)

local ORNAMENTS = {
	Color3.fromRGB(255, 80, 80),
	Color3.fromRGB(255, 210, 80),
	Color3.fromRGB(90, 170, 255),
	Color3.fromRGB(255, 130, 220),
	Color3.fromRGB(120, 255, 160),
}

-- Colours and small helpers shared by the region scenery further down.
local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new(0, 0, 0)
local STONE = Color3.fromRGB(120, 126, 140)
local DARK_ROCK = Color3.fromRGB(70, 66, 92)
local ICE = Color3.fromRGB(170, 225, 255)
local HEDGE = Color3.fromRGB(58, 140, 78)
local THICKET = Color3.fromRGB(28, 84, 58)
local STRAW = Color3.fromRGB(232, 196, 96)
local GINGER = Color3.fromRGB(176, 112, 62)
local CURTAIN = Color3.fromRGB(178, 34, 52)
local DARK = Color3.fromRGB(40, 36, 46)
local WINDOW = Color3.fromRGB(255, 226, 120)
local CAVE_GLOW = Color3.fromRGB(110, 235, 255)
local SHORTCUT = Color3.fromRGB(90, 255, 120) -- green always means "shortcut"
local HIDE_GLOW = Color3.fromRGB(170, 225, 255) -- every hiding place has this on the ground

local SWEETS = {
	Color3.fromRGB(255, 110, 170),
	Color3.fromRGB(120, 220, 140),
	Color3.fromRGB(255, 200, 90),
	Color3.fromRGB(150, 130, 255),
	Color3.fromRGB(90, 190, 255),
}

-- The Build helpers copy these tables, so they can be shared.
local SOFT = { CanCollide = false }
local DECOR = { CanCollide = false, CastShadow = false }

-- A repeatable "random" number from 0 to 1, so the world is built the same
-- way every time.
local function wob(i, k)
	return (math.sin(i * 12.9898 + (k or 0) * 78.233) * 43758.5453) % 1
end

-- For Build.cylinder: a cylinder lying along the local X (or Z) axis of `cf`.
local function lyingX(cf)
	return cf * CFrame.Angles(0, 0, math.rad(90))
end

local function lyingZ(cf)
	return cf * CFrame.Angles(math.rad(90), 0, 0)
end

-- An eight-pointed star made of two squares, facing along the local Z axis.
local function star(model, cf, size, color)
	local first = Build.block(model, "Star", cf, Vector3.new(size, size, size * 0.22), color, Enum.Material.Neon, DECOR)
	Build.block(model, "Star", cf * CFrame.Angles(0, 0, math.rad(45)), Vector3.new(size, size, size * 0.2), color, Enum.Material.Neon, DECOR)
	return first
end

-- A straight beam between two points (x1, y1) and (x2, y2) of the local XY
-- plane of `frame`; `depth` is its size along local Z.
local function beam(model, name, frame, x1, y1, x2, y2, thick, depth, color, material, extra)
	local dx, dy = x2 - x1, y2 - y1
	local length = math.sqrt(dx * dx + dy * dy)
	return Build.block(model, name, frame * CFrame.new((x1 + x2) / 2, (y1 + y2) / 2, 0) * CFrame.Angles(0, 0, math.atan2(dy, dx)), Vector3.new(length + thick * 0.5, thick, depth), color, material, extra)
end

-- The little green lamp that sits on every crawl gap. `cf` is where it stands.
local function shortcutLamp(model, cf)
	Build.cylinder(model, "ShortcutStem", cf * CFrame.new(0, 0.5, 0), 1, 0.35, DARK, nil, DECOR)
	return Build.ball(model, "ShortcutLamp", cf * CFrame.new(0, 1.5, 0), 1.4, SHORTCUT, Enum.Material.Neon, DECOR)
end

-- Dark or white writing, whichever shows better on `color`.
local function inkFor(color)
	local light = color.R * 0.299 + color.G * 0.587 + color.B * 0.114
	return light > 0.62 and Color3.fromRGB(30, 40, 70) or WHITE
end

-- A big first line and a smaller second line on one face of a sign.
local function twoLineSign(part, face, title, subtitle, titleColor, subtitleColor)
	local big = Build.signFace(part, face, title or "", { color = titleColor, pixelsPerStud = 40 })
	if subtitle and subtitle ~= "" then
		big.Size = UDim2.fromScale(1, 0.62)
		local small = Build.signFace(part, face, subtitle, { color = subtitleColor, pixelsPerStud = 40 })
		small.Size = UDim2.fromScale(1, 0.38)
		small.Position = UDim2.fromScale(0, 0.62)
	end
	return big
end

-- A 45 degree pitched roof. `frame` is a ground CFrame whose local X runs
-- across the roof and whose local Z runs along the ridge. The roof is one
-- square block standing on its edge (its lower half hides inside the walls),
-- a slab on each slope and a line of snow along the ridge. Four parts.
local function pitchedRoof(model, frame, eaves, span, ridgeLength, color, material, topColor, topMaterial)
	local side = span / math.sqrt(2)
	Build.block(model, "Roof", frame * CFrame.new(0, eaves, 0) * CFrame.Angles(0, 0, math.rad(45)), Vector3.new(side, side, ridgeLength - 0.1), color, material, SOFT)
	local ridge = frame * CFrame.new(0, eaves + span / 2, 0)
	local slope = side + 1.2
	for _, s in ipairs({ -1, 1 }) do
		Build.block(model, "RoofTop", ridge * CFrame.Angles(0, 0, math.rad(-45 * s)) * CFrame.new(s * (slope / 2 - 0.3), 0.3, 0), Vector3.new(slope, 0.6, ridgeLength + 1.2), topColor or SNOW, topMaterial or Enum.Material.Snow, SOFT)
	end
	Build.block(model, "RidgeSnow", ridge * CFrame.new(0, 0.35, 0), Vector3.new(1.3, 0.8, ridgeLength + 1.4), SNOW, Enum.Material.Snow, DECOR)
end

-- A stylised pine: trunk plus stacked, shrinking tiers with snow on each.
function Props.pine(parent, at, radius, height, lit)
	radius = radius or 3
	height = height or radius * 3.4
	local model = Instance.new("Model")
	model.Name = "Pine"
	Build.cylinder(model, "Trunk", at * CFrame.new(0, height * 0.12, 0), height * 0.24, radius * 0.5, WOOD, Enum.Material.Wood)
	local tiers = 4
	for i = 1, tiers do
		local t = (i - 1) / (tiers - 1)
		local d = radius * 2 * (1 - t * 0.68)
		local y = height * (0.26 + t * 0.56)
		local h = height * 0.2
		Build.cylinder(model, "Tier", at * CFrame.new(0, y, 0), h, d, PINE:Lerp(Color3.fromRGB(60, 150, 90), t), Enum.Material.Grass, { CanCollide = i == 1 })
		Build.cylinder(model, "Snow", at * CFrame.new(0, y + h * 0.5, 0), h * 0.22, d * 0.82, SNOW, Enum.Material.Snow, { CanCollide = false })
		if lit then
			for k = 1, 3 do
				local a = (i * 1.9 + k * 2.1)
				local orb = Build.ball(model, "Ornament", at * CFrame.new(math.cos(a) * d * 0.48, y - h * 0.2, math.sin(a) * d * 0.48), radius * 0.2, ORNAMENTS[((i + k) % #ORNAMENTS) + 1], Enum.Material.Neon, { CanCollide = false })
				orb.CastShadow = false
			end
		end
	end
	Build.cylinder(model, "Tip", at * CFrame.new(0, height * 0.97, 0), height * 0.12, radius * 0.35, Color3.fromRGB(60, 150, 90), Enum.Material.Grass, { CanCollide = false })
	model.Parent = parent
	return model
end

function Props.snowman(parent, at, radius)
	radius = radius or 2.4
	local model = Instance.new("Model")
	model.Name = "Snowman"
	local s = radius / 2.4
	Build.ball(model, "Bottom", at * CFrame.new(0, 2.0 * s, 0), 4.6 * s, SNOW, Enum.Material.Snow)
	Build.ball(model, "Middle", at * CFrame.new(0, 5.0 * s, 0), 3.4 * s, SNOW, Enum.Material.Snow)
	Build.ball(model, "Head", at * CFrame.new(0, 7.4 * s, 0), 2.4 * s, SNOW, Enum.Material.Snow)
	Build.cylinder(model, "HatBrim", at * CFrame.new(0, 8.5 * s, 0), 0.2 * s, 2.6 * s, Color3.fromRGB(30, 30, 40), nil, { CanCollide = false })
	Build.cylinder(model, "Hat", at * CFrame.new(0, 9.3 * s, 0), 1.5 * s, 1.7 * s, Color3.fromRGB(30, 30, 40), nil, { CanCollide = false })
	Build.cylinder(model, "HatBand", at * CFrame.new(0, 8.8 * s, 0), 0.3 * s, 1.76 * s, RED, nil, { CanCollide = false })
	Build.block(model, "Nose", at * CFrame.new(0, 7.4 * s, -1.5 * s), Vector3.new(0.3, 0.3, 1.1) * s, Color3.fromRGB(255, 140, 40), nil, { CanCollide = false })
	for _, x in ipairs({ -0.45, 0.45 }) do
		Build.ball(model, "Eye", at * CFrame.new(x * s, 7.8 * s, -1.05 * s), 0.3 * s, Color3.fromRGB(20, 20, 20), nil, { CanCollide = false })
	end
	for i = 0, 2 do
		Build.ball(model, "Button", at * CFrame.new(0, (4.4 + i * 0.7) * s, -1.68 * s), 0.3 * s, Color3.fromRGB(20, 20, 20), nil, { CanCollide = false })
	end
	Build.cylinder(model, "Scarf", at * CFrame.new(0, 6.35 * s, 0), 0.45 * s, 2.5 * s, RED, Enum.Material.Fabric, { CanCollide = false })
	model.Parent = parent
	return model
end

-- Tall striped candy cane with a hook.
function Props.candy(parent, at, radius)
	radius = radius or 1.6
	local model = Instance.new("Model")
	model.Name = "CandyCane"
	local d = radius * 1.1
	for i = 0, 7 do
		Build.cylinder(model, "Stripe", at * CFrame.new(0, 0.75 + i * 1.5, 0), 1.5, d, i % 2 == 0 and RED or SNOW, nil, { CanCollide = i < 5 })
	end
	local top = at * CFrame.new(0, 12, 0)
	for i = 1, 5 do
		local a = math.rad(i * 36)
		Build.ball(model, "Hook", top * CFrame.new(-(1 - math.cos(a)) * 1.6, math.sin(a) * 1.6, 0), d, i % 2 == 0 and RED or SNOW, nil, { CanCollide = false })
	end
	model.Parent = parent
	return model
end

function Props.gumdrop(parent, at, radius, index)
	radius = radius or 2.6
	local colors = { Color3.fromRGB(255, 110, 170), Color3.fromRGB(120, 220, 140), Color3.fromRGB(255, 200, 90), Color3.fromRGB(150, 130, 255) }
	local model = Instance.new("Model")
	model.Name = "Gumdrop"
	local color = colors[((index or 1) % #colors) + 1]
	Build.cylinder(model, "Base", at * CFrame.new(0, radius * 0.4, 0), radius * 0.8, radius * 2, color, Enum.Material.Plastic)
	Build.ball(model, "Dome", at * CFrame.new(0, radius * 0.8, 0), radius * 2, color, Enum.Material.Plastic)
	Build.ball(model, "Sugar", at * CFrame.new(0, radius * 1.25, 0), radius * 1.3, SNOW, Enum.Material.Snow, { CanCollide = false, Transparency = 0.35 })
	model.Parent = parent
	return model
end

function Props.rock(parent, at, radius, spin)
	radius = radius or 3
	local grey = Color3.fromRGB(120, 126, 140)
	local model = Instance.new("Model")
	model.Name = "Rock"
	local turn = at * CFrame.Angles(0, spin or 0, 0)
	Build.ball(model, "Boulder", turn * CFrame.new(0, radius * 0.7, 0), radius * 2, grey, Enum.Material.Slate)
	Build.ball(model, "Boulder", turn * CFrame.new(radius * 0.35, radius * 1.35, 0.3), radius * 1.3, grey:Lerp(Color3.new(1, 1, 1), 0.12), Enum.Material.Slate, { CanCollide = false })
	Build.ball(model, "SnowCap", turn * CFrame.new(radius * 0.3, radius * 1.85, 0.3), radius * 0.9, SNOW, Enum.Material.Snow, { CanCollide = false })
	model.Parent = parent
	return model
end

function Props.stump(parent, at, radius)
	radius = radius or 2
	local model = Instance.new("Model")
	model.Name = "Stump"
	Build.cylinder(model, "Wood", at * CFrame.new(0, 1.5, 0), 3, radius * 1.9, WOOD, Enum.Material.Wood)
	Build.cylinder(model, "Rings", at * CFrame.new(0, 3.02, 0), 0.06, radius * 1.6, Color3.fromRGB(190, 150, 100), Enum.Material.Wood, { CanCollide = false })
	Build.ball(model, "Snow", at * CFrame.new(radius * 0.4, 3.1, radius * 0.2), radius * 0.9, SNOW, Enum.Material.Snow, { CanCollide = false })
	model.Parent = parent
	return model
end

function Props.lantern(parent, at, radius, color)
	radius = radius or 1.4
	color = color or Color3.fromRGB(255, 190, 110)
	local model = Instance.new("Model")
	model.Name = "Lantern"
	Build.cylinder(model, "Base", at * CFrame.new(0, 0.4, 0), 0.8, radius * 1.8, Color3.fromRGB(50, 50, 60), Enum.Material.Metal)
	Build.cylinder(model, "Post", at * CFrame.new(0, 4.5, 0), 8, 0.6, Color3.fromRGB(50, 50, 60), Enum.Material.Metal)
	local glow = Build.block(model, "Glow", at * CFrame.new(0, 9.2, 0), Vector3.new(1.3, 1.5, 1.3), color, Enum.Material.Neon, { CanCollide = false })
	Build.block(model, "Cap", at * CFrame.new(0, 10.1, 0), Vector3.new(1.8, 0.3, 1.8), Color3.fromRGB(50, 50, 60), Enum.Material.Metal, { CanCollide = false })
	Build.ball(model, "Snow", at * CFrame.new(0, 10.4, 0), 1.2, SNOW, Enum.Material.Snow, { CanCollide = false })
	Build.light(glow, color, 30, 1.6)
	model.Parent = parent
	return model
end

function Props.crystal(parent, at, radius, spin)
	radius = radius or 2.2
	local ice = Color3.fromRGB(140, 215, 255)
	local model = Instance.new("Model")
	model.Name = "IceCrystal"
	local turn = at * CFrame.Angles(0, spin or 0, 0)
	Build.block(model, "Spike", turn * CFrame.new(0, 3.2, 0) * CFrame.Angles(0, math.rad(45), 0), Vector3.new(radius * 1.2, 6.4, radius * 1.2), ice, Enum.Material.Ice, { Transparency = 0.15 })
	Build.block(model, "Spike", turn * CFrame.new(radius * 0.55, 2.0, 0.3) * CFrame.Angles(0, 0, math.rad(-22)), Vector3.new(radius * 0.7, 4.4, radius * 0.7), ice, Enum.Material.Ice, { Transparency = 0.15, CanCollide = false })
	Build.block(model, "Spike", turn * CFrame.new(-radius * 0.5, 1.6, -0.3) * CFrame.Angles(math.rad(14), 0, math.rad(24)), Vector3.new(radius * 0.6, 3.4, radius * 0.6), ice, Enum.Material.Ice, { Transparency = 0.15, CanCollide = false })
	local core = Build.ball(model, "Glow", turn * CFrame.new(0, 3, 0), radius * 0.6, Color3.fromRGB(200, 240, 255), Enum.Material.Neon, { CanCollide = false })
	Build.light(core, ice, 16, 1.2)
	model.Parent = parent
	return model
end

function Props.giftbox(parent, at, radius, index)
	radius = radius or 2.6
	local colors = { Color3.fromRGB(150, 90, 220), Color3.fromRGB(60, 150, 230), Color3.fromRGB(230, 90, 150), Color3.fromRGB(60, 180, 120) }
	local color = colors[((index or 1) % #colors) + 1]
	local model = Instance.new("Model")
	model.Name = "GiantGift"
	local side = radius * 1.55
	Build.block(model, "Box", at * CFrame.new(0, side * 0.5, 0), Vector3.new(side, side, side), color)
	Build.block(model, "Ribbon", at * CFrame.new(0, side * 0.5, 0), Vector3.new(side * 1.02, side * 1.02, side * 0.2), GOLD, nil, { CanCollide = false })
	Build.block(model, "Ribbon", at * CFrame.new(0, side * 0.5, 0), Vector3.new(side * 0.2, side * 1.02, side * 1.02), GOLD, nil, { CanCollide = false })
	Build.ball(model, "Bow", at * CFrame.new(-0.5, side + 0.4, 0), 1.1, GOLD, nil, { CanCollide = false })
	Build.ball(model, "Bow", at * CFrame.new(0.5, side + 0.4, 0), 1.1, GOLD, nil, { CanCollide = false })
	model.Parent = parent
	return model
end

-- A round straw bale lying on its side, with snow on top.
function Props.haybale(parent, at, radius, spin)
	radius = radius or 2.8
	local model = Instance.new("Model")
	model.Name = "HayBale"
	local d = radius * 1.5
	local length = radius * 1.3
	local axis = at * CFrame.Angles(0, spin or 0, 0) * CFrame.new(0, d * 0.5, 0)
	Build.cylinder(model, "Bale", lyingX(axis), length, d, STRAW, Enum.Material.Sand)
	for _, s in ipairs({ -1, 1 }) do
		Build.cylinder(model, "End", lyingX(axis * CFrame.new(s * (length * 0.5 + 0.02), 0, 0)), 0.08, d * 0.62, Color3.fromRGB(204, 160, 70), Enum.Material.Sand, DECOR)
		Build.cylinder(model, "Twine", lyingX(axis * CFrame.new(s * length * 0.24, 0, 0)), 0.22, d * 1.03, RED, Enum.Material.Fabric, DECOR)
	end
	Build.cylinder(model, "Snow", lyingX(axis * CFrame.new(0, d * 0.2, 0)), length * 0.94, d * 0.76, SNOW, Enum.Material.Snow, DECOR)
	model.Parent = parent
	return model
end

local LOLLIES = {
	{ Color3.fromRGB(255, 105, 160), SNOW },
	{ Color3.fromRGB(90, 200, 150), SNOW },
	{ RED, SNOW },
	{ Color3.fromRGB(90, 170, 255), Color3.fromRGB(255, 225, 110) },
	{ Color3.fromRGB(170, 120, 255), Color3.fromRGB(255, 190, 220) },
}

-- A tall stick with a big two-colour disc on top.
function Props.lollipop(parent, at, radius, spin, index)
	radius = radius or 1.6
	local s = radius / 1.6
	local pair = LOLLIES[((index or 1) % #LOLLIES) + 1]
	local model = Instance.new("Model")
	model.Name = "Lollipop"
	local turn = at * CFrame.Angles(0, spin or 0, 0)
	Build.cylinder(model, "Base", turn * CFrame.new(0, 0.4, 0), 0.8, radius * 2, SNOW, Enum.Material.Snow)
	Build.cylinder(model, "Stick", turn * CFrame.new(0, 5.5, 0), 10.2, 0.7 * s, Color3.fromRGB(250, 244, 232))
	local face = turn * CFrame.new(0, 10.6, 0)
	Build.cylinder(model, "Sweet", lyingZ(face), 0.9 * s, 5.6 * s, pair[1], nil, SOFT)
	Build.cylinder(model, "Swirl", lyingZ(face), 1.0 * s, 3.9 * s, pair[2], nil, DECOR)
	Build.cylinder(model, "Swirl", lyingZ(face), 1.1 * s, 2.3 * s, pair[1], nil, DECOR)
	Build.cylinder(model, "Swirl", lyingZ(face), 1.2 * s, 0.9 * s, pair[2], nil, DECOR)
	Build.ball(model, "Snow", face * CFrame.new(0, 2.7 * s, 0), 1.5 * s, SNOW, Enum.Material.Snow, DECOR)
	model.Parent = parent
	return model
end

-- A cluster of three big boulders with snow on them.
function Props.boulder(parent, at, radius, spin)
	radius = radius or 4
	local r = radius
	local model = Instance.new("Model")
	model.Name = "Boulders"
	local turn = at * CFrame.Angles(0, spin or 0, 0)
	Build.ball(model, "Boulder", turn * CFrame.new(-0.2 * r, 0.5 * r, 0), 1.5 * r, STONE, Enum.Material.Slate)
	Build.ball(model, "Boulder", turn * CFrame.new(0.36 * r, 0.38 * r, 0.24 * r), 1.1 * r, STONE:Lerp(WHITE, 0.1), Enum.Material.Slate)
	Build.ball(model, "Boulder", turn * CFrame.new(0.1 * r, 0.28 * r, -0.55 * r), 0.8 * r, STONE:Lerp(BLACK, 0.12), Enum.Material.Slate)
	Build.ball(model, "SnowCap", turn * CFrame.new(-0.2 * r, 0.86 * r, 0), 1.0 * r, SNOW, Enum.Material.Snow, SOFT)
	Build.ball(model, "SnowCap", turn * CFrame.new(0.38 * r, 0.68 * r, 0.25 * r), 0.66 * r, SNOW, Enum.Material.Snow, DECOR)
	Build.ball(model, "SnowCap", turn * CFrame.new(0.1 * r, 0.5 * r, -0.56 * r), 0.48 * r, SNOW, Enum.Material.Snow, DECOR)
	model.Parent = parent
	return model
end

-- A big red toadstool with white spots.
function Props.mushroom(parent, at, radius, spin)
	radius = radius or 2.2
	local s = radius / 2.2
	local model = Instance.new("Model")
	model.Name = "Mushroom"
	local turn = at * CFrame.Angles(0, spin or 0, 0)
	Build.cylinder(model, "Stem", turn * CFrame.new(0, 1.9 * s, 0), 3.8 * s, 2.0 * s, Color3.fromRGB(250, 240, 222))
	Build.cylinder(model, "Cap", turn * CFrame.new(0, 4.1 * s, 0), 1.0 * s, 4.4 * s, RED)
	Build.cylinder(model, "Cap", turn * CFrame.new(0, 5.0 * s, 0), 0.8 * s, 3.4 * s, RED, nil, SOFT)
	Build.ball(model, "Cap", turn * CFrame.new(0, 5.0 * s, 0), 3.0 * s, RED, nil, SOFT)
	for i = 1, 3 do
		local a = i * math.rad(120) + 0.5
		Build.ball(model, "Spot", turn * CFrame.new(math.cos(a) * 1.95 * s, 4.6 * s, math.sin(a) * 1.95 * s), 0.7 * s, SNOW, nil, DECOR)
	end
	Build.ball(model, "Spot", turn * CFrame.new(0.75 * s, 6.12 * s, 0.65 * s), 0.8 * s, SNOW, nil, DECOR)
	Build.ball(model, "Spot", turn * CFrame.new(-0.9 * s, 6.05 * s, -0.58 * s), 0.7 * s, SNOW, nil, DECOR)
	model.Parent = parent
	return model
end

-- Three cave stalagmites: grey-purple rock, paler towards the tips.
function Props.stalagmite(parent, at, radius, spin)
	radius = radius or 2.4
	local r = radius
	local rock = Color3.fromRGB(112, 100, 138)
	local pale = rock:Lerp(WHITE, 0.24)
	local model = Instance.new("Model")
	model.Name = "Stalagmites"
	local turn = at * CFrame.Angles(0, spin or 0, 0)
	Build.cylinder(model, "Spike", turn * CFrame.new(0, 1.5, 0), 3, 1.0 * r, rock, Enum.Material.Slate)
	Build.cylinder(model, "Spike", turn * CFrame.new(0, 4.2, 0), 2.4, 0.66 * r, rock:Lerp(pale, 0.5), Enum.Material.Slate)
	Build.cylinder(model, "Spike", turn * CFrame.new(0, 6.4, 0), 2, 0.34 * r, pale, Enum.Material.Slate, SOFT)
	local right = turn * CFrame.new(0.45 * r, 0, 0.16 * r) * CFrame.Angles(0, 0, math.rad(-7))
	Build.cylinder(model, "Spike", right * CFrame.new(0, 1.1, 0), 2.4, 0.74 * r, rock, Enum.Material.Slate)
	Build.cylinder(model, "Spike", right * CFrame.new(0, 3.1, 0), 1.8, 0.4 * r, pale, Enum.Material.Slate, SOFT)
	local left = turn * CFrame.new(-0.42 * r, 0, -0.26 * r) * CFrame.Angles(0, 0, math.rad(8))
	Build.cylinder(model, "Spike", left * CFrame.new(0, 0.8, 0), 1.8, 0.7 * r, rock, Enum.Material.Slate)
	Build.cylinder(model, "Spike", left * CFrame.new(0, 2.3, 0), 1.4, 0.36 * r, pale, Enum.Material.Slate, SOFT)
	model.Parent = parent
	return model
end

-- A chunk of blue-white ice.
function Props.icerock(parent, at, radius, spin)
	radius = radius or 3
	local r = radius
	local model = Instance.new("Model")
	model.Name = "IceRock"
	local turn = at * CFrame.Angles(0, spin or 0, 0)
	local main = turn * CFrame.new(0, 0.5 * r, 0) * CFrame.Angles(math.rad(6), 0, math.rad(-8))
	Build.block(model, "Ice", main, Vector3.new(1.3 * r, 1.15 * r, 1.15 * r), ICE, Enum.Material.Ice, { Transparency = 0.12 })
	Build.block(model, "Ice", turn * CFrame.new(0.34 * r, 0.3 * r, 0.3 * r) * CFrame.Angles(0, math.rad(35), math.rad(14)), Vector3.new(0.8 * r, 0.75 * r, 0.7 * r), ICE:Lerp(WHITE, 0.35), Enum.Material.Ice, { Transparency = 0.12, CanCollide = false })
	Build.block(model, "Shard", turn * CFrame.new(-0.3 * r, 0.75 * r, -0.2 * r) * CFrame.Angles(math.rad(-12), math.rad(20), math.rad(22)), Vector3.new(0.4 * r, 1.3 * r, 0.4 * r), ICE:Lerp(WHITE, 0.5), Enum.Material.Ice, { Transparency = 0.2, CanCollide = false, CastShadow = false })
	Build.block(model, "Snow", main * CFrame.new(0, 0.62 * r, 0), Vector3.new(1.1 * r, 0.14 * r, 0.95 * r), SNOW, Enum.Material.Snow, DECOR)
	Build.ball(model, "Snow", turn * CFrame.new(-0.62 * r, 0.1 * r, 0.42 * r), 0.5 * r, SNOW, Enum.Material.Snow, DECOR)
	model.Parent = parent
	return model
end

-- A slim gold-and-white post with a glowing star on top.
function Props.starpost(parent, at, radius, spin)
	radius = radius or 1.5
	local model = Instance.new("Model")
	model.Name = "StarPost"
	local turn = at * CFrame.Angles(0, spin or 0, 0)
	Build.cylinder(model, "Base", turn * CFrame.new(0, 0.35, 0), 0.7, radius * 1.8, SNOW, Enum.Material.Snow)
	for i = 0, 3 do
		Build.cylinder(model, "Post", turn * CFrame.new(0, 1.7 + i * 2, 0), 2, 0.75, i % 2 == 0 and GOLD or SNOW, nil, i > 1 and SOFT or nil)
	end
	local top = turn * CFrame.new(0, 10.4, 0)
	star(model, top, 2.3, GOLD)
	local core = Build.ball(model, "Glow", top, 1.1, Color3.fromRGB(255, 240, 190), Enum.Material.Neon, DECOR)
	Build.light(core, GOLD, 14, 1.4)
	model.Parent = parent
	return model
end

function Props.obstacle(parent, kind, at, radius, spin, index)
	if kind == "pine" then
		return Props.pine(parent, at, radius, radius * 3.6, false)
	elseif kind == "snowman" then
		return Props.snowman(parent, at * CFrame.Angles(0, spin or 0, 0), radius)
	elseif kind == "candy" then
		return Props.candy(parent, at * CFrame.Angles(0, spin or 0, 0), radius)
	elseif kind == "gumdrop" then
		return Props.gumdrop(parent, at, radius, index)
	elseif kind == "rock" then
		return Props.rock(parent, at, radius, spin)
	elseif kind == "stump" then
		return Props.stump(parent, at, radius)
	elseif kind == "lantern" then
		return Props.lantern(parent, at, radius, Color3.fromRGB(255, 120, 100))
	elseif kind == "crystal" then
		return Props.crystal(parent, at, radius, spin)
	elseif kind == "giftbox" then
		return Props.giftbox(parent, at * CFrame.Angles(0, spin or 0, 0), radius, index)
	elseif kind == "haybale" then
		return Props.haybale(parent, at, radius, spin)
	elseif kind == "lollipop" then
		return Props.lollipop(parent, at, radius, spin, index)
	elseif kind == "boulder" then
		return Props.boulder(parent, at, radius, spin)
	elseif kind == "mushroom" then
		return Props.mushroom(parent, at, radius, spin)
	elseif kind == "stalagmite" then
		return Props.stalagmite(parent, at, radius, spin)
	elseif kind == "icerock" then
		return Props.icerock(parent, at, radius, spin)
	elseif kind == "starpost" then
		return Props.starpost(parent, at, radius, spin)
	end
	return Props.pine(parent, at, radius, radius * 3.6, false)
end

-- A wrapped present. Returns { model, box, parts } (parts = everything to hide/show).
function Props.present(parent, at, size, boxColor, ribbonColor, collide)
	size = size or 2.4
	local model = Instance.new("Model")
	model.Name = "Present"
	local extra = { CanCollide = collide == true, CanTouch = false }
	local box = Build.block(model, "Box", at * CFrame.new(0, size * 0.5, 0), Vector3.new(size, size, size), boxColor or RED, nil, extra)
	local parts = { box }
	table.insert(parts, Build.block(model, "Ribbon", at * CFrame.new(0, size * 0.5, 0), Vector3.new(size * 1.04, size * 1.04, size * 0.22), ribbonColor or GOLD, nil, { CanCollide = false, CanTouch = false }))
	table.insert(parts, Build.block(model, "Ribbon", at * CFrame.new(0, size * 0.5, 0), Vector3.new(size * 0.22, size * 1.04, size * 1.04), ribbonColor or GOLD, nil, { CanCollide = false, CanTouch = false }))
	for _, x in ipairs({ -1, 1 }) do
		table.insert(parts, Build.ball(model, "Bow", at * CFrame.new(x * size * 0.2, size * 1.12, 0), size * 0.36, ribbonColor or GOLD, nil, { CanCollide = false, CanTouch = false }))
	end
	model.PrimaryPart = box
	model.Parent = parent
	return { model = model, box = box, parts = parts }
end

function Props.lampPost(parent, at, color)
	return Props.lantern(parent, at, 1.2, color or Color3.fromRGB(255, 200, 130))
end

-- ---------------------------------------------------------------------------
-- Landmarks: one big thing in a region that can be seen from far away.
-- The main body is solid and stays inside `radius`; the details are not solid.
-- ---------------------------------------------------------------------------

local LANDMARKS = {}
local LANDMARK_RADIUS = { barn = 9, windmill = 6, fountain = 5, peak = 8, greattree = 6, geode = 6, lighthouse = 5, bandstand = 7, haystack = 5, candytower = 5, watchtower = 5, treehouse = 5, crystalspire = 5, igloo = 5, giantgift = 5, bigtop = 8, carousel = 5, northstar = 7 }

-- Red barn, snowy roof, big doors (on the local -Z end) and a wreath.
function LANDMARKS.barn(model, at, radius)
	local s = radius / 9
	local wide, tall, long = 10 * s, 9 * s, 13 * s
	local barnRed = Color3.fromRGB(178, 44, 48)
	local trim = Color3.fromRGB(250, 246, 238)
	Build.block(model, "Barn", at * CFrame.new(0, tall / 2, 0), Vector3.new(wide, tall, long), barnRed, Enum.Material.WoodPlanks)
	pitchedRoof(model, at, tall, wide, long, barnRed, Enum.Material.WoodPlanks)
	Build.block(model, "Footing", at * CFrame.new(0, 0.4 * s, 0), Vector3.new(wide + 0.6 * s, 0.8 * s, long + 0.6 * s), STONE, Enum.Material.Slate, SOFT)
	local front = at * CFrame.new(0, 0, -(long / 2 + 0.12 * s))
	for _, x in ipairs({ -1, 1 }) do
		local door = front * CFrame.new(x * 1.45 * s, 3.6 * s, 0)
		Build.block(model, "Door", door, Vector3.new(2.8 * s, 6.4 * s, 0.24 * s), Color3.fromRGB(120, 30, 34), Enum.Material.WoodPlanks, SOFT)
		beam(model, "Brace", door * CFrame.new(0, 0, -0.1 * s), -1.2 * s, -2.9 * s, 1.2 * s, 2.9 * s, 0.3 * s, 0.12 * s, trim, nil, DECOR)
		beam(model, "Brace", door * CFrame.new(0, 0, -0.1 * s), -1.2 * s, 2.9 * s, 1.2 * s, -2.9 * s, 0.3 * s, 0.12 * s, trim, nil, DECOR)
		Build.block(model, "Trim", at * CFrame.new(x * (wide / 2 - 0.3 * s), tall / 2, -(long / 2 + 0.06 * s)), Vector3.new(0.6 * s, tall, 0.2 * s), trim, nil, DECOR)
		Build.ball(model, "Drift", at * CFrame.new(x * (wide / 2 + 0.4 * s), 0.3 * s, x * long * 0.3), 2.6 * s, SNOW, Enum.Material.Snow, DECOR)
	end
	Build.block(model, "Lintel", front * CFrame.new(0, 7.1 * s, 0), Vector3.new(6.2 * s, 0.6 * s, 0.34 * s), trim, nil, DECOR)
	local gable = at * CFrame.new(0, tall + 1.9 * s, -(long / 2 + 0.2 * s))
	Build.cylinder(model, "Wreath", lyingZ(gable), 0.5 * s, 2.8 * s, PINE, Enum.Material.Grass, DECOR)
	Build.cylinder(model, "WreathMiddle", lyingZ(gable), 0.56 * s, 1.5 * s, barnRed, nil, DECOR)
	Build.ball(model, "WreathBow", gable * CFrame.new(0, -1.1 * s, -0.3 * s), 0.8 * s, RED, nil, DECOR)
end

-- Small windmill with four sails that do not turn (sails on the local -Z side).
function LANDMARKS.windmill(model, at, radius)
	local s = radius / 6
	local wall = Color3.fromRGB(244, 236, 220)
	Build.cylinder(model, "Tower", at * CFrame.new(0, 2.5 * s, 0), 5 * s, 7 * s, STONE, Enum.Material.Cobblestone)
	Build.cylinder(model, "Tower", at * CFrame.new(0, 7.5 * s, 0), 5 * s, 5.6 * s, wall)
	Build.cylinder(model, "Tower", at * CFrame.new(0, 12 * s, 0), 4 * s, 4.4 * s, wall)
	Build.cylinder(model, "Ledge", at * CFrame.new(0, 5.1 * s, 0), 0.3 * s, 6.6 * s, SNOW, Enum.Material.Snow, DECOR)
	Build.cylinder(model, "Ledge", at * CFrame.new(0, 10.1 * s, 0), 0.3 * s, 5.2 * s, SNOW, Enum.Material.Snow, DECOR)
	Build.cylinder(model, "Cap", at * CFrame.new(0, 14.4 * s, 0), 0.8 * s, 5.2 * s, RED, nil, SOFT)
	Build.ball(model, "Cap", at * CFrame.new(0, 14.6 * s, 0), 4.4 * s, RED, nil, SOFT)
	Build.ball(model, "CapSnow", at * CFrame.new(0, 15.5 * s, 0), 3.2 * s, SNOW, Enum.Material.Snow, DECOR)
	local hub = at * CFrame.new(0, 12.4 * s, -3 * s)
	Build.cylinder(model, "Axle", lyingZ(hub * CFrame.new(0, 0, 0.6 * s)), 2 * s, 0.9 * s, WOOD, Enum.Material.Wood, DECOR)
	for k = 0, 3 do
		local arm = hub * CFrame.Angles(0, 0, math.rad(25 + k * 90))
		Build.block(model, "Spar", arm * CFrame.new(0, 3.9 * s, 0), Vector3.new(0.35 * s, 7.4 * s, 0.25 * s), WOOD, Enum.Material.Wood, DECOR)
		Build.block(model, "Sail", arm * CFrame.new(0.95 * s, 4.6 * s, 0.02 * s), Vector3.new(1.6 * s, 5.4 * s, 0.12 * s), Color3.fromRGB(255, 250, 240), Enum.Material.Fabric, DECOR)
	end
	Build.block(model, "Door", at * CFrame.new(0, 1.9 * s, -3.45 * s), Vector3.new(2 * s, 3.8 * s, 0.3 * s), WOOD, Enum.Material.WoodPlanks, DECOR)
	Build.block(model, "Window", at * CFrame.new(0, 8 * s, -2.75 * s), Vector3.new(1.3 * s, 1.6 * s, 0.3 * s), WINDOW, Enum.Material.Neon, DECOR)
end

-- Frozen fountain: a basin, two bowls of ice, a frozen jet and a star.
function LANDMARKS.fountain(model, at, radius)
	local s = radius / 5
	local marble = Color3.fromRGB(206, 214, 230)
	local frozen = { CanCollide = false, CastShadow = false, Transparency = 0.25 }
	Build.cylinder(model, "Basin", at * CFrame.new(0, 0.8 * s, 0), 1.6 * s, 9.4 * s, marble, Enum.Material.Marble)
	Build.cylinder(model, "BasinIce", at * CFrame.new(0, 1.62 * s, 0), 0.16 * s, 8.4 * s, ICE, Enum.Material.Ice, DECOR)
	Build.cylinder(model, "Column", at * CFrame.new(0, 3 * s, 0), 2.8 * s, 2 * s, marble, Enum.Material.Marble)
	Build.cylinder(model, "Bowl", at * CFrame.new(0, 4.7 * s, 0), 0.7 * s, 5.2 * s, marble, Enum.Material.Marble, SOFT)
	Build.cylinder(model, "BowlIce", at * CFrame.new(0, 5.1 * s, 0), 0.14 * s, 4.6 * s, ICE, Enum.Material.Ice, DECOR)
	Build.cylinder(model, "Column", at * CFrame.new(0, 6.2 * s, 0), 2.4 * s, 1.3 * s, marble, Enum.Material.Marble, SOFT)
	Build.cylinder(model, "Bowl", at * CFrame.new(0, 7.6 * s, 0), 0.5 * s, 3 * s, marble, Enum.Material.Marble, SOFT)
	Build.cylinder(model, "FrozenJet", at * CFrame.new(0, 8.9 * s, 0), 2.2 * s, 0.9 * s, ICE:Lerp(WHITE, 0.4), Enum.Material.Ice, frozen)
	for i = 0, 3 do
		local side = at * CFrame.Angles(0, math.rad(45 + i * 90), 0)
		Build.block(model, "Icicle", side * CFrame.new(0, 3 * s, 2.45 * s), Vector3.new(0.6 * s, 2.9 * s, 0.5 * s), ICE:Lerp(WHITE, 0.3), Enum.Material.Ice, frozen)
		if i < 3 then
			Build.ball(model, "RimSnow", side * CFrame.new(1.2 * s, 1.6 * s, 4.3 * s), 1.3 * s, SNOW, Enum.Material.Snow, DECOR)
		end
	end
	star(model, at * CFrame.new(0, 10.9 * s, 0), 1.8 * s, GOLD)
end

-- A small rocky snow peak, about 26 studs tall, with a flag on top.
function LANDMARKS.peak(model, at, radius)
	local s = radius / 8
	local rock = Color3.fromRGB(128, 132, 150)
	local tiers = {
		-- width, height, depth, height of the middle, turn, lean
		{ 11, 8, 10.5, 4, 10, 0 },
		{ 8.4, 7.5, 8, 10.8, 38, 4 },
		{ 5.6, 7, 5.2, 17, 64, -5 },
		{ 3.2, 6, 2.9, 22.6, 20, 6 },
	}
	for i, t in ipairs(tiers) do
		local cf = at * CFrame.new(0, t[4] * s, 0) * CFrame.Angles(0, math.rad(t[5]), math.rad(t[6]))
		Build.block(model, "Rock", cf, Vector3.new(t[1], t[2], t[3]) * s, rock:Lerp(WHITE, (i - 1) * 0.08), Enum.Material.Slate, i > 2 and SOFT or nil)
		Build.block(model, "Snow", cf * CFrame.new(0, (t[2] / 2 + 0.3) * s, 0), Vector3.new(t[1] * 0.92, 0.7, t[3] * 0.92) * s, SNOW, Enum.Material.Snow, DECOR)
	end
	Build.block(model, "Crag", at * CFrame.new(3.6 * s, 4.5 * s, -3.4 * s) * CFrame.Angles(math.rad(-14), math.rad(40), math.rad(12)), Vector3.new(4, 10, 3.6) * s, rock:Lerp(BLACK, 0.1), Enum.Material.Slate, SOFT)
	Build.block(model, "Crag", at * CFrame.new(-3.8 * s, 3.5 * s, 3.2 * s) * CFrame.Angles(math.rad(12), math.rad(25), math.rad(-14)), Vector3.new(3.6, 8, 3.4) * s, rock:Lerp(BLACK, 0.06), Enum.Material.Slate, SOFT)
	for i = 1, 3 do
		local a = i * 2.1 + 0.4
		Build.ball(model, "Boulder", at * CFrame.new(math.cos(a) * 6.2 * s, 0.7 * s, math.sin(a) * 6.2 * s), 3 * s, rock, Enum.Material.Slate, DECOR)
	end
	Build.cylinder(model, "FlagPole", at * CFrame.new(0, 27.4 * s, 0), 3.6 * s, 0.25 * s, DARK, nil, DECOR)
	Build.block(model, "Flag", at * CFrame.new(1.2 * s, 28.4 * s, 0), Vector3.new(2.2 * s, 1.3 * s, 0.1 * s), RED, Enum.Material.Fabric, DECOR)
end

-- A giant old tree: thick trunk, broad snowy canopy about 30 studs up, and
-- three hanging lanterns (two of them carry a light).
function LANDMARKS.greattree(model, at, radius)
	local s = radius / 6
	local bark = Color3.fromRGB(96, 66, 46)
	local leaf = Color3.fromRGB(44, 120, 78)
	Build.cylinder(model, "Trunk", at * CFrame.new(0, 3 * s, 0), 6 * s, 7.4 * s, bark, Enum.Material.Wood)
	Build.cylinder(model, "Trunk", at * CFrame.new(0, 12 * s, 0), 13 * s, 5.4 * s, bark, Enum.Material.Wood)
	for i = 0, 2 do
		local a = i * 2.1 + 1.2
		Build.ball(model, "Root", at * CFrame.new(math.cos(a) * 3.6 * s, 0.5 * s, math.sin(a) * 3.6 * s), 3.4 * s, bark:Lerp(BLACK, 0.12), Enum.Material.Wood, SOFT)
	end
	Build.block(model, "Hollow", at * CFrame.new(0, 2.6 * s, -3.6 * s), Vector3.new(2 * s, 3.6 * s, 0.4 * s), DARK, nil, DECOR)
	Build.ball(model, "Canopy", at * CFrame.new(0, 22 * s, 0), 18 * s, leaf, Enum.Material.Grass, SOFT)
	Build.ball(model, "CanopySnow", at * CFrame.new(0, 25.2 * s, 0), 13 * s, SNOW, Enum.Material.Snow, DECOR)
	for i = 0, 3 do
		local arm = at * CFrame.Angles(0, math.rad(45 + i * 90), 0) * CFrame.new(0, 0, 7 * s)
		Build.ball(model, "Canopy", arm * CFrame.new(0, 19.5 * s, 0), 11 * s, leaf:Lerp(PINE, 0.4), Enum.Material.Grass, SOFT)
		Build.ball(model, "CanopySnow", arm * CFrame.new(0, 21.6 * s, 0.5 * s), 8 * s, SNOW, Enum.Material.Snow, DECOR)
		if i < 3 then
			local color = ORNAMENTS[(i % #ORNAMENTS) + 1]
			Build.block(model, "Cord", arm * CFrame.new(0, 12.4 * s, 1.5 * s), Vector3.new(0.14, 4 * s, 0.14), DARK, nil, DECOR)
			local glow = Build.block(model, "Lantern", arm * CFrame.new(0, 9.9 * s, 1.5 * s), Vector3.new(1.2, 1.4, 1.2) * s, color, Enum.Material.Neon, DECOR)
			if i < 2 then
				Build.light(glow, color, 22, 1.4)
			end
		end
	end
end

-- A giant geode, cracked open towards local -Z, full of glowing crystals.
function LANDMARKS.geode(model, at, radius)
	local s = radius / 6
	local shell = Color3.fromRGB(96, 92, 112)
	local purple = Color3.fromRGB(176, 96, 255)
	local pink = Color3.fromRGB(255, 120, 214)
	Build.cylinder(model, "Base", at * CFrame.new(0, 0.5 * s, 0), 1 * s, 10.4 * s, shell, Enum.Material.Slate)
	Build.cylinder(model, "Glow", at * CFrame.new(0, 1.04 * s, 0), 0.1 * s, 7 * s, purple, Enum.Material.Neon, { CanCollide = false, CastShadow = false, Transparency = 0.25 })
	for i = -2, 2 do
		local h = (8 - math.abs(i) * 1.3) * s
		local cf = at * CFrame.Angles(0, math.rad(i * 55), 0) * CFrame.new(0, h / 2 - 0.2 * s, 4 * s) * CFrame.Angles(math.rad(10), 0, 0)
		Build.block(model, "Shell", cf, Vector3.new(4.4 * s, h, 1.5 * s), shell:Lerp(WHITE, math.abs(i) * 0.05), Enum.Material.Slate)
		if math.abs(i) < 2 then
			Build.block(model, "ShellSnow", cf * CFrame.new(0, h / 2 + 0.2 * s, 0), Vector3.new(4.2 * s, 0.5 * s, 1.3 * s), SNOW, Enum.Material.Snow, DECOR)
		end
	end
	local spikes = {
		-- x, z, height, width, lean to the back, lean to the side
		{ 0, 0.6, 9, 1.7, 0, 0 },
		{ 1.6, 1.2, 6.5, 1.3, 8, -16 },
		{ -1.7, 1, 7, 1.3, 6, 18 },
		{ 0.9, -1.2, 4.6, 1.1, -18, -10 },
		{ -1, -1.4, 4, 1, -20, 12 },
		{ 2.6, -0.3, 3.6, 0.9, -6, -28 },
		{ -2.6, -0.2, 3.8, 0.9, -4, 30 },
	}
	for i, k in ipairs(spikes) do
		local foot = at * CFrame.new(k[1] * s, 0.8 * s, k[2] * s) * CFrame.Angles(math.rad(k[5]), 0, math.rad(k[6]))
		local bright = i % 3 == 0
		Build.block(model, "Crystal", foot * CFrame.new(0, k[3] / 2 * s, 0) * CFrame.Angles(0, math.rad(45), 0), Vector3.new(k[4], k[3], k[4]) * s, i % 2 == 0 and pink or purple, bright and Enum.Material.Neon or Enum.Material.Ice, { CanCollide = false, CastShadow = false, Transparency = bright and 0 or 0.1 })
	end
	local core = Build.ball(model, "Core", at * CFrame.new(0, 3.2 * s, 0.4 * s), 1.6 * s, pink, Enum.Material.Neon, DECOR)
	Build.light(core, purple, 26, 1.8)
end

-- A candy-striped little lighthouse, about 28 studs tall, with a glowing top.
function LANDMARKS.lighthouse(model, at, radius)
	local s = radius / 5
	Build.cylinder(model, "Rock", at * CFrame.new(0, 1 * s, 0), 2 * s, 8.6 * s, STONE, Enum.Material.Slate)
	for i = 0, 5 do
		Build.cylinder(model, "Stripe", at * CFrame.new(0, (3.6 + i * 3.2) * s, 0), 3.2 * s, (6.2 - i * 0.42) * s, i % 2 == 0 and RED or SNOW, nil, i > 2 and SOFT or nil)
	end
	Build.cylinder(model, "Gallery", at * CFrame.new(0, 21.5 * s, 0), 0.6 * s, 6.2 * s, DARK, nil, SOFT)
	local lamp = Build.cylinder(model, "Lamp", at * CFrame.new(0, 23.4 * s, 0), 3.2 * s, 3.2 * s, WINDOW, Enum.Material.Neon, DECOR)
	Build.light(lamp, WINDOW, 40, 2)
	Build.cylinder(model, "Roof", at * CFrame.new(0, 25.25 * s, 0), 0.5 * s, 4.6 * s, RED, nil, SOFT)
	Build.ball(model, "Roof", at * CFrame.new(0, 25.6 * s, 0), 3 * s, RED, nil, SOFT)
	Build.ball(model, "Tip", at * CFrame.new(0, 27.4 * s, 0), 0.9 * s, GOLD, nil, DECOR)
	for i = 0, 3 do
		Build.cylinder(model, "Rail", at * CFrame.Angles(0, math.rad(45 + i * 90), 0) * CFrame.new(0, 22.5 * s, 2.8 * s), 1.4 * s, 0.3 * s, GOLD, nil, DECOR)
	end
	Build.block(model, "Door", at * CFrame.new(0, 3.8 * s, -3.05 * s), Vector3.new(1.8 * s, 3.6 * s, 0.3 * s), WOOD, Enum.Material.WoodPlanks, DECOR)
	Build.block(model, "Window", at * CFrame.new(0, 10 * s, -2.66 * s), Vector3.new(1 * s, 1.4 * s, 0.3 * s), WINDOW, Enum.Material.Neon, DECOR)
	Build.block(model, "Window", at * CFrame.new(0, 16.4 * s, 2.24 * s), Vector3.new(1 * s, 1.4 * s, 0.3 * s), WINDOW, Enum.Material.Neon, DECOR)
	for _, x in ipairs({ -1, 1 }) do
		Build.ball(model, "RockSnow", at * CFrame.new(x * 3.4 * s, 2.2 * s, -x * 1.5 * s), 2.4 * s, SNOW, Enum.Material.Snow, DECOR)
	end
end

-- A round bandstand: a low step, six pillars and a star-topped roof.
-- Players walk in between the pillars (clear along local Z).
function LANDMARKS.bandstand(model, at, radius)
	local s = radius / 7
	Build.cylinder(model, "Base", at * CFrame.new(0, 0.5, 0), 1, 13 * s, Color3.fromRGB(250, 244, 236))
	Build.cylinder(model, "Floor", at * CFrame.new(0, 1.03, 0), 0.08, 11.6 * s, Color3.fromRGB(196, 150, 104), Enum.Material.WoodPlanks, DECOR)
	for i = 0, 5 do
		local cf = at * CFrame.Angles(0, math.rad(30 + i * 60), 0) * CFrame.new(0, 0, 5.6 * s)
		Build.cylinder(model, "Pillar", cf * CFrame.new(0, 5.5, 0), 9, 0.9 * s, i % 2 == 0 and RED or SNOW)
		Build.ball(model, "Bauble", cf * CFrame.new(0, 9.3, 0.9 * s), 0.9, ORNAMENTS[(i % #ORNAMENTS) + 1], Enum.Material.Neon, DECOR)
	end
	Build.cylinder(model, "Roof", at * CFrame.new(0, 10.4, 0), 0.8, 14 * s, RED, nil, SOFT)
	Build.cylinder(model, "RoofSnow", at * CFrame.new(0, 10.95, 0), 0.3, 13.4 * s, SNOW, Enum.Material.Snow, DECOR)
	Build.cylinder(model, "Roof", at * CFrame.new(0, 11.75, 0), 1.3, 10.4 * s, RED, nil, SOFT)
	Build.cylinder(model, "Roof", at * CFrame.new(0, 13, 0), 1.2, 6.6 * s, SNOW, Enum.Material.Snow, SOFT)
	Build.cylinder(model, "Roof", at * CFrame.new(0, 14.1, 0), 1, 3.2 * s, RED, nil, SOFT)
	Build.cylinder(model, "Spire", at * CFrame.new(0, 15.3, 0), 1.4, 0.4, GOLD, nil, DECOR)
	star(model, at * CFrame.new(0, 16.9, 0), 2.2, GOLD)
end

-- A big round haystack with a snowy top and a pitchfork.
function LANDMARKS.haystack(model, at, radius)
	local s = radius / 5
	Build.cylinder(model, "Hay", at * CFrame.new(0, 3 * s, 0), 6 * s, 9.2 * s, STRAW, Enum.Material.Grass)
	Build.cylinder(model, "Hay", at * CFrame.new(0, 7.2 * s, 0), 2.6 * s, 7.4 * s, STRAW:Lerp(WHITE, 0.1), Enum.Material.Grass, SOFT)
	Build.ball(model, "HayTop", at * CFrame.new(0, 8.2 * s, 0), 6.4 * s, STRAW, Enum.Material.Grass, SOFT)
	Build.ball(model, "HaySnow", at * CFrame.new(0, 9.6 * s, 0), 4.6 * s, SNOW, Enum.Material.Snow, DECOR)
	Build.cylinder(model, "Band", at * CFrame.new(0, 4 * s, 0), 0.4 * s, 9.4 * s, WOOD, Enum.Material.Wood, DECOR)
	Build.block(model, "Pitchfork", at * CFrame.new(4.9 * s, 3.2 * s, 0) * CFrame.Angles(0, 0, math.rad(-14)), Vector3.new(0.3, 6.4 * s, 0.3), WOOD, Enum.Material.Wood, DECOR)
end

-- A tall striped candy tower with a glowing sweet on top.
function LANDMARKS.candytower(model, at, radius)
	local s = radius / 5
	Build.cylinder(model, "Base", at * CFrame.new(0, 1 * s, 0), 2 * s, 9.4 * s, GINGER, Enum.Material.Sand)
	Build.cylinder(model, "Icing", at * CFrame.new(0, 2.1 * s, 0), 0.3 * s, 9.8 * s, WHITE, nil, DECOR)
	for i = 0, 5 do
		Build.cylinder(model, "Stripe", at * CFrame.new(0, (3.5 + i * 3) * s, 0), 3 * s, (6 - i * 0.5) * s, i % 2 == 0 and SWEETS[1] or WHITE, nil, i > 1 and SOFT or nil)
	end
	Build.cylinder(model, "Brim", at * CFrame.new(0, 20.3 * s, 0), 0.6 * s, 5.6 * s, GINGER, Enum.Material.Sand, SOFT)
	local sweet = Build.ball(model, "Sweet", at * CFrame.new(0, 22.6 * s, 0), 4 * s, SWEETS[3], Enum.Material.Neon, DECOR)
	Build.light(sweet, SWEETS[3], 30, 1.6)
	for i = 0, 3 do
		Build.ball(model, "Gumdrop", at * CFrame.Angles(0, math.rad(45 + i * 90), 0) * CFrame.new(0, 2.8 * s, 4.3 * s), 1.6 * s, SWEETS[(i % #SWEETS) + 1], nil, DECOR)
	end
end

-- A wooden look-out tower on four legs with a lantern.
function LANDMARKS.watchtower(model, at, radius)
	local s = radius / 5
	Build.block(model, "Footing", at * CFrame.new(0, 1.5 * s, 0), Vector3.new(7 * s, 3 * s, 7 * s), STONE, Enum.Material.Slate)
	for _, x in ipairs({ -1, 1 }) do
		for _, z in ipairs({ -1, 1 }) do
			Build.block(model, "Leg", at * CFrame.new(x * 2.8 * s, 9 * s, z * 2.8 * s), Vector3.new(0.9 * s, 12 * s, 0.9 * s), WOOD, Enum.Material.Wood, SOFT)
		end
	end
	Build.block(model, "Deck", at * CFrame.new(0, 15.3 * s, 0), Vector3.new(8.4 * s, 0.6 * s, 8.4 * s), WOOD:Lerp(WHITE, 0.1), Enum.Material.WoodPlanks, SOFT)
	Build.block(model, "Rail", at * CFrame.new(0, 16.6 * s, -4 * s), Vector3.new(8.4 * s, 2 * s, 0.4 * s), WOOD, Enum.Material.Wood, DECOR)
	Build.block(model, "Rail", at * CFrame.new(0, 16.6 * s, 4 * s), Vector3.new(8.4 * s, 2 * s, 0.4 * s), WOOD, Enum.Material.Wood, DECOR)
	pitchedRoof(model, at, 19.6 * s, 9 * s, 9 * s, RED)
	local lamp = Build.ball(model, "Lamp", at * CFrame.new(0, 17.4 * s, 0), 1.6 * s, WINDOW, Enum.Material.Neon, DECOR)
	Build.light(lamp, WINDOW, 34, 1.6)
end

-- A little house high up in a tree, with a ladder.
function LANDMARKS.treehouse(model, at, radius)
	local s = radius / 5
	local bark = Color3.fromRGB(96, 66, 46)
	Build.cylinder(model, "Trunk", at * CFrame.new(0, 7 * s, 0), 14 * s, 6 * s, bark, Enum.Material.Wood)
	Build.block(model, "Floor", at * CFrame.new(0, 13.6 * s, 0), Vector3.new(11 * s, 0.7 * s, 11 * s), WOOD, Enum.Material.WoodPlanks, SOFT)
	Build.block(model, "Cabin", at * CFrame.new(0, 17 * s, 0), Vector3.new(8 * s, 6 * s, 8 * s), WOOD:Lerp(WHITE, 0.12), Enum.Material.WoodPlanks, SOFT)
	pitchedRoof(model, at, 20 * s, 9.4 * s, 9.4 * s, PINE)
	local window = Build.block(model, "Window", at * CFrame.new(0, 17.4 * s, -4.05 * s), Vector3.new(2.2 * s, 2.2 * s, 0.2 * s), WINDOW, Enum.Material.Neon, DECOR)
	Build.light(window, WINDOW, 26, 1.4)
	Build.block(model, "Ladder", at * CFrame.new(0, 6.8 * s, -3.5 * s) * CFrame.Angles(math.rad(-8), 0, 0), Vector3.new(1.8 * s, 13.6 * s, 0.3 * s), WOOD, Enum.Material.Wood, DECOR)
	Build.ball(model, "Leaves", at * CFrame.new(0, 24 * s, 0), 13 * s, PINE, Enum.Material.Grass, SOFT)
	Build.ball(model, "LeavesSnow", at * CFrame.new(0, 26.4 * s, 0), 9 * s, SNOW, Enum.Material.Snow, DECOR)
end

-- A cluster of tall glowing crystals on a rock.
function LANDMARKS.crystalspire(model, at, radius)
	local s = radius / 5
	Build.cylinder(model, "Rock", at * CFrame.new(0, 1.2 * s, 0), 2.4 * s, 9.4 * s, DARK_ROCK, Enum.Material.Slate)
	local spikes = {
		-- x, z, height, width, lean (degrees) to the back and to the side
		{ 0, 0, 20, 2.6, 0, 0 },
		{ 2.2, 0.6, 13, 1.9, 6, -14 },
		{ -2.1, 0.9, 14, 1.9, 5, 15 },
		{ 0.6, -2.2, 10, 1.6, -16, -6 },
		{ -0.9, 2.3, 11, 1.6, 15, 8 },
	}
	for i, k in ipairs(spikes) do
		local foot = at * CFrame.new(k[1] * s, 2 * s, k[2] * s) * CFrame.Angles(math.rad(k[5]), 0, math.rad(k[6]))
		local glow = Build.block(model, "Crystal", foot * CFrame.new(0, k[3] / 2 * s, 0) * CFrame.Angles(0, math.rad(45), 0), Vector3.new(k[4], k[3], k[4]) * s, i % 2 == 1 and CAVE_GLOW or Color3.fromRGB(176, 96, 255), i == 1 and Enum.Material.Neon or Enum.Material.Ice, { CanCollide = i == 1, CastShadow = false, Transparency = i == 1 and 0 or 0.1 })
		if i == 1 then
			Build.light(glow, CAVE_GLOW, 40, 1.8)
		end
	end
end

-- A proper igloo with a little tunnel door and a flag.
function LANDMARKS.igloo(model, at, radius)
	local s = radius / 5
	Build.ball(model, "Dome", at * CFrame.new(0, 0.6 * s, 0), 9.6 * s, ICE:Lerp(WHITE, 0.55), Enum.Material.Ice)
	Build.cylinder(model, "Ring", at * CFrame.new(0, 0.5 * s, 0), 1 * s, 9.8 * s, ICE:Lerp(WHITE, 0.3), Enum.Material.Ice, SOFT)
	Build.block(model, "Tunnel", at * CFrame.new(0, 1.7 * s, -4.6 * s), Vector3.new(3.4 * s, 3.4 * s, 3 * s), ICE:Lerp(WHITE, 0.4), Enum.Material.Ice, SOFT)
	Build.block(model, "Door", at * CFrame.new(0, 1.4 * s, -6.15 * s), Vector3.new(2 * s, 2.6 * s, 0.2 * s), DARK, nil, DECOR)
	Build.ball(model, "DomeSnow", at * CFrame.new(0, 3.9 * s, 0), 5 * s, SNOW, Enum.Material.Snow, DECOR)
	Build.cylinder(model, "FlagPole", at * CFrame.new(0, 7.6 * s, 0), 4.4 * s, 0.25 * s, DARK, nil, DECOR)
	Build.block(model, "Flag", at * CFrame.new(1 * s, 9.2 * s, 0), Vector3.new(2 * s, 1.2 * s, 0.1 * s), Color3.fromRGB(90, 200, 255), Enum.Material.Fabric, DECOR)
	local lamp = Build.ball(model, "Lamp", at * CFrame.new(1.9 * s, 3.6 * s, -4.9 * s), 0.9 * s, WINDOW, Enum.Material.Neon, DECOR)
	Build.light(lamp, WINDOW, 20, 1.3)
end

-- A present as big as a house, with a bow.
function LANDMARKS.giantgift(model, at, radius)
	local s = radius / 5
	local wrap = SWEETS[(math.floor(at.Position.X + at.Position.Z) % #SWEETS) + 1]
	Build.block(model, "Box", at * CFrame.new(0, 4.5 * s, 0), Vector3.new(8 * s, 9 * s, 8 * s), wrap)
	Build.block(model, "Lid", at * CFrame.new(0, 9.5 * s, 0), Vector3.new(8.8 * s, 1.4 * s, 8.8 * s), wrap:Lerp(WHITE, 0.25), nil, SOFT)
	Build.block(model, "Ribbon", at * CFrame.new(0, 5 * s, 0), Vector3.new(1.6 * s, 10.5 * s, 8.9 * s), GOLD, nil, DECOR)
	Build.block(model, "Ribbon", at * CFrame.new(0, 5 * s, 0), Vector3.new(8.9 * s, 10.5 * s, 1.6 * s), GOLD, nil, DECOR)
	for _, x in ipairs({ -1, 1 }) do
		Build.ball(model, "Bow", at * CFrame.new(x * 1.6 * s, 11.4 * s, 0), 3 * s, GOLD, nil, DECOR)
	end
	local glow = Build.ball(model, "BowKnot", at * CFrame.new(0, 11 * s, 0), 1.6 * s, WINDOW, Enum.Material.Neon, DECOR)
	Build.light(glow, WINDOW, 24, 1.2)
end

-- rc4 territories: the fairground's big top - a round striped tent with a flag.
function LANDMARKS.bigtop(model, at, radius)
	local s = radius / 8
	local cream = Color3.fromRGB(255, 244, 226)
	Build.cylinder(model, "TentWall", at * CFrame.new(0, 4 * s, 0), 8 * s, 15.4 * s, RED, Enum.Material.Fabric)
	for i = 0, 7 do
		local cf = at * CFrame.Angles(0, i * math.pi / 4, 0) * CFrame.new(0, 4 * s, -7.72 * s)
		Build.block(model, "Stripe", cf, Vector3.new(3 * s, 8 * s, 0.2), cream, Enum.Material.Fabric, DECOR)
	end
	Build.cylinder(model, "Eaves", at * CFrame.new(0, 8.3 * s, 0), 0.8 * s, 16.6 * s, GOLD, nil, SOFT)
	Build.cylinder(model, "RoofLow", at * CFrame.new(0, 10 * s, 0), 3 * s, 12.6 * s, cream, Enum.Material.Fabric, SOFT)
	Build.cylinder(model, "RoofMid", at * CFrame.new(0, 12.8 * s, 0), 2.8 * s, 8 * s, RED, Enum.Material.Fabric, SOFT)
	Build.cylinder(model, "RoofTop", at * CFrame.new(0, 15.4 * s, 0), 2.6 * s, 3.6 * s, cream, Enum.Material.Fabric, SOFT)
	Build.cylinder(model, "Pole", at * CFrame.new(0, 19 * s, 0), 5 * s, 0.4 * s, DARK, nil, DECOR)
	Build.block(model, "Flag", at * CFrame.new(1.5 * s, 20.6 * s, 0), Vector3.new(3 * s, 1.6 * s, 0.15), GOLD, Enum.Material.Fabric, DECOR)
	Build.block(model, "Door", at * CFrame.new(0, 2.6 * s, -7.75 * s), Vector3.new(3.4 * s, 5.2 * s, 0.3), DARK, nil, DECOR)
	local lamp = Build.ball(model, "DoorLamp", at * CFrame.new(0, 6.2 * s, -8 * s), 1.1 * s, WINDOW, Enum.Material.Neon, DECOR)
	Build.light(lamp, WINDOW, 30, 1.4)
end

-- rc4 territories: a carousel - a round deck, a striped canopy, poles with ponies (plain blocks).
function LANDMARKS.carousel(model, at, radius)
	local s = radius / 5
	Build.cylinder(model, "Deck", at * CFrame.new(0, 0.5 * s, 0), 1 * s, 9.6 * s, Color3.fromRGB(96, 150, 210), Enum.Material.WoodPlanks)
	Build.cylinder(model, "Hub", at * CFrame.new(0, 4.5 * s, 0), 7 * s, 1.8 * s, GOLD, Enum.Material.Metal, SOFT)
	Build.cylinder(model, "Canopy", at * CFrame.new(0, 8.6 * s, 0), 1.2 * s, 10.4 * s, RED, Enum.Material.Fabric, SOFT)
	Build.cylinder(model, "CanopyTop", at * CFrame.new(0, 9.8 * s, 0), 1.4 * s, 6 * s, Color3.fromRGB(255, 244, 226), Enum.Material.Fabric, DECOR)
	Build.ball(model, "Finial", at * CFrame.new(0, 11 * s, 0), 1.2 * s, GOLD, Enum.Material.Metal, DECOR)
	for i = 0, 5 do
		local cf = at * CFrame.Angles(0, i * math.pi / 3, 0) * CFrame.new(0, 0, -3.6 * s)
		Build.cylinder(model, "Pole", cf * CFrame.new(0, 4.5 * s, 0), 7 * s, 0.22 * s, GOLD, Enum.Material.Metal, DECOR)
		local lift = (i % 2) * 0.9 * s
		Build.block(model, "Pony", cf * CFrame.new(0, 2.6 * s + lift, 0), Vector3.new(0.9 * s, 1.3 * s, 2.2 * s), SWEETS[(i % #SWEETS) + 1], nil, DECOR)
		Build.block(model, "PonyHead", cf * CFrame.new(0, 3.5 * s + lift, -1.1 * s), Vector3.new(0.7 * s, 1.1 * s, 0.8 * s), SWEETS[(i % #SWEETS) + 1], nil, DECOR)
	end
	local lamp = Build.ball(model, "Lamp", at * CFrame.new(0, 7.6 * s, 0), 1.2 * s, WINDOW, Enum.Material.Neon, DECOR)
	Build.light(lamp, WINDOW, 28, 1.3)
end

-- rc4 territories: the North Star - a tall spire of ice on a rock, with a great star on top.
function LANDMARKS.northstar(model, at, radius)
	local s = radius / 7
	local pale = Color3.fromRGB(196, 232, 255)
	Build.cylinder(model, "Rock", at * CFrame.new(0, 1.6 * s, 0), 3.2 * s, 13.4 * s, DARK_ROCK, Enum.Material.Slate)
	Build.block(model, "Spire", at * CFrame.new(0, 14 * s, 0) * CFrame.Angles(0, math.rad(45), 0), Vector3.new(4.4 * s, 22 * s, 4.4 * s), pale, Enum.Material.Glacier, SOFT)
	Build.block(model, "SpireTip", at * CFrame.new(0, 27.5 * s, 0) * CFrame.Angles(0, math.rad(45), 0), Vector3.new(2.6 * s, 6 * s, 2.6 * s), CAVE_GLOW, Enum.Material.Neon, DECOR)
	for i, k in ipairs({ { 4.2, 1.5, 11, 10 }, { -4, 2.4, 9, -12 }, { 1.2, -4.4, 8, 7 }, { -2.2, -3.8, 7, -9 } }) do
		Build.block(model, "Shard", at * CFrame.new(k[1] * s, (2.6 + k[3] / 2) * s, k[2] * s) * CFrame.Angles(0, math.rad(i * 37), math.rad(k[4])), Vector3.new(1.8 * s, k[3] * s, 1.8 * s), i % 2 == 0 and pale or CAVE_GLOW, i % 2 == 0 and Enum.Material.Glacier or Enum.Material.Neon, DECOR)
	end
	-- the star: two crossed plates and a bright heart
	local heart = at * CFrame.new(0, 34 * s, 0)
	Build.block(model, "Star", heart, Vector3.new(9 * s, 9 * s, 0.8 * s), GOLD, Enum.Material.Neon, DECOR)
	Build.block(model, "Star", heart * CFrame.Angles(0, 0, math.rad(45)), Vector3.new(9 * s, 9 * s, 0.8 * s), GOLD, Enum.Material.Neon, DECOR)
	local glow = Build.ball(model, "StarHeart", heart, 3 * s, Color3.fromRGB(255, 250, 220), Enum.Material.Neon, DECOR)
	Build.light(glow, Color3.fromRGB(255, 240, 190), 60, 2)
end

function Props.landmark(parent, kind, at, radius)
	local build = LANDMARKS[kind]
	if not build then
		radius = radius or 6
		return Props.pine(parent, at, radius, radius * 4.5, true)
	end
	local model = Instance.new("Model")
	model.Name = "Landmark_" .. kind
	build(model, at, radius or LANDMARK_RADIUS[kind])
	model.Parent = parent
	return model
end

-- ---------------------------------------------------------------------------
-- Walls. `at` is a ground CFrame at the middle of the wall whose local X axis
-- runs along it. Nothing here is solid: the caller adds the collision.
-- Every kind uses at most length / 6 + 6 parts.
-- ---------------------------------------------------------------------------

local WALLS = {}

-- Where the i-th of n things goes along a wall of the given length.
local function along(length, n, i)
	return -length / 2 + (i - 0.5) * (length / n)
end

-- Wooden posts about every 8 studs and two long rails. About 5 studs tall.
function WALLS.fence(model, at, length, half)
	local posts = math.max(2, math.floor(length / 8 + 0.5) + 1)
	local depth = math.clamp(half * 0.7, 0.3, 0.9)
	local inset = math.min(0.65, length / 4) -- keeps the end posts out of the gaps
	for _, y in ipairs({ 1.9, 3.8 }) do
		Build.block(model, "Rail", at * CFrame.new(0, y, 0), Vector3.new(length, 0.55, depth * 0.5), WOOD, Enum.Material.Wood, SOFT)
	end
	for i = 0, posts - 1 do
		local x = -length / 2 + inset + i * ((length - inset * 2) / (posts - 1))
		Build.block(model, "Post", at * CFrame.new(x, 2.5, 0), Vector3.new(0.9, 5, depth), WOOD:Lerp(WHITE, 0.08), Enum.Material.Wood, SOFT)
		if i % 3 == 1 then
			Build.ball(model, "PostSnow", at * CFrame.new(x, 5.05, 0), 1.3, SNOW, Enum.Material.Snow, DECOR)
		end
	end
end

-- One long green box with snow on top, a few round lumps and red berries.
function WALLS.hedge(model, at, length, half)
	local depth = math.max(half * 2, 1)
	Build.block(model, "Hedge", at * CFrame.new(0, 3.5, 0), Vector3.new(length, 7, depth), HEDGE, Enum.Material.Grass, SOFT)
	Build.block(model, "HedgeSnow", at * CFrame.new(0, 7.2, 0), Vector3.new(length, 0.6, depth * 0.88), SNOW, Enum.Material.Snow, DECOR)
	local n = math.floor(length / 14)
	for i = 1, n do
		local x = along(length, n, i)
		local side = i % 2 == 0 and 1 or -1
		Build.ball(model, "Lump", at * CFrame.new(x + (wob(i, 1) - 0.5) * 4, 6.4, side * depth * 0.2), math.min(depth * 0.95, 4), HEDGE:Lerp(PINE, 0.4), Enum.Material.Grass, DECOR)
		Build.ball(model, "Berry", at * CFrame.new(x + 3 + wob(i, 2) * 2, 2.5 + wob(i, 3) * 3, -side * depth / 2), 0.7, RED, nil, DECOR)
	end
end

-- A rocky ridge about 12 studs tall: a long slate block, boulders and snow.
function WALLS.rock(model, at, length, half)
	local depth = math.max(half * 2, 2)
	Build.block(model, "Ridge", at * CFrame.new(0, 4.6, 0), Vector3.new(length, 9.2, depth), STONE, Enum.Material.Slate, SOFT)
	Build.block(model, "RidgeSnow", at * CFrame.new(0, 9.45, 0), Vector3.new(length, 0.5, depth * 0.9), SNOW, Enum.Material.Snow, DECOR)
	local n = math.max(1, math.floor(length / 10))
	for i = 1, n do
		local d = math.min(5.2 + wob(i, 1) * 2.2, depth + 1.6, length)
		local cf = at * CFrame.new(along(length, n, i) + (wob(i, 3) - 0.5) * 2, 12.2 - d / 2 - wob(i, 2) * 1.6, (wob(i, 4) - 0.5) * depth * 0.2)
		Build.ball(model, "Boulder", cf, d, STONE:Lerp(WHITE, wob(i, 5) * 0.16), Enum.Material.Slate, SOFT)
		if i % 2 == 0 then
			Build.ball(model, "BoulderSnow", cf * CFrame.new(0, d * 0.2, 0), d * 0.72, SNOW, Enum.Material.Snow, DECOR)
		end
	end
end

-- A dense row of small dark pines and bushes about 9 studs tall, over brambles.
function WALLS.thicket(model, at, length, half)
	local depth = math.max(half * 2, 2)
	Build.block(model, "Brambles", at * CFrame.new(0, 2, 0), Vector3.new(length, 4, depth), Color3.fromRGB(52, 62, 44), Enum.Material.Grass, SOFT)
	Build.block(model, "Thicket", at * CFrame.new(0, 5.4, 0), Vector3.new(length, 2.8, depth * 0.72), THICKET, Enum.Material.Grass, SOFT)
	Build.block(model, "ThicketSnow", at * CFrame.new(0, 6.95, 0), Vector3.new(length, 0.4, depth * 0.6), SNOW, Enum.Material.Snow, DECOR)
	local n = math.max(1, math.floor(length / 6.5))
	for i = 1, n do
		local x = along(length, n, i)
		local z = (wob(i, 1) - 0.5) * depth * 0.16
		if i % 2 == 0 then
			local d = math.min(4.4 + wob(i, 2), depth + 1.2)
			Build.ball(model, "Bush", at * CFrame.new(x, 8.8 - d / 2, z), d, THICKET:Lerp(HEDGE, 0.25), Enum.Material.Grass, DECOR)
		else
			-- a square block on its edge: from the side it is the tip of a pine
			Build.block(model, "PineTip", at * CFrame.new(x, 6.6, z) * CFrame.Angles(0, 0, math.rad(45)), Vector3.new(4.2, 4.2, depth * 0.5), PINE:Lerp(THICKET, 0.5), Enum.Material.Grass, DECOR)
		end
	end
end

-- A dark rock wall about 16 studs tall with a jagged top and glowing crystals.
function WALLS.cave(model, at, length, half)
	local depth = math.max(half * 2, 2)
	Build.block(model, "CaveWall", at * CFrame.new(0, 6.6, 0), Vector3.new(length, 13.2, depth), DARK_ROCK, Enum.Material.Slate, SOFT)
	local crags = math.max(1, math.floor(length / 12))
	for i = 1, crags do
		local lean = (i % 2 == 0 and 1 or -1) * (16 + wob(i, 1) * 16)
		Build.block(model, "Crag", at * CFrame.new(along(length, crags, i) + (wob(i, 2) - 0.5) * 2, 12 + wob(i, 3), 0) * CFrame.Angles(0, 0, math.rad(lean)), Vector3.new(math.min(6.5, length / crags * 0.7), 5, depth * 0.92), DARK_ROCK:Lerp(WHITE, 0.05 + wob(i, 4) * 0.08), Enum.Material.Slate, SOFT)
	end
	local crystals = math.floor(length / 20)
	for i = 1, crystals do
		local side = i % 2 == 0 and 1 or -1
		Build.block(model, "Crystal", at * CFrame.new(along(length, crystals, i) + (wob(i, 6) - 0.5) * 6, 2 + wob(i, 7) * 5, side * (depth / 2 + 0.15)) * CFrame.Angles(math.rad(side * 25), 0, math.rad(20)), Vector3.new(0.7, 2, 0.7), i % 3 == 0 and Color3.fromRGB(230, 130, 255) or CAVE_GLOW, Enum.Material.Neon, DECOR)
	end
end

-- Open water in the ice: a dark slab on the ground with broken ice at the edges.
function WALLS.water(model, at, length, half)
	local width = math.max(half * 2, 2)
	Build.block(model, "Water", at * CFrame.new(0, 0.05, 0), Vector3.new(length, 0.2, width), Color3.fromRGB(24, 62, 120), nil, { CanCollide = false, CastShadow = false, Reflectance = 0.25 })
	local n = math.max(1, math.floor(length / 14))
	local slack = math.clamp(length / n - 7, 0, 7)
	for i = 1, n do
		for _, side in ipairs({ -1, 1 }) do
			local k = i * 2 + side
			local h = 0.5 + wob(k, 1) * 0.7
			Build.block(model, "BrokenIce", at * CFrame.new(along(length, n, i) + (wob(k, 2) - 0.5) * slack, h / 2 - 0.1, side * (half - 0.4 + wob(k, 3) * 0.8)) * CFrame.Angles(0, (wob(k, 4) - 0.5) * 0.8, math.rad((wob(k, 5) - 0.5) * 14)), Vector3.new(3 + wob(k, 6) * 3, h, 1.4 + wob(k, 7) * 1.2), ICE:Lerp(WHITE, 0.4), Enum.Material.Ice, DECOR)
		end
	end
end

-- rc4 territories: a crevasse in the mountain - a dark crack with a faint glow deep
-- down and broken ice along its lips. Flat, like the open water.
function WALLS.crevasse(model, at, length, half)
	local width = math.max(half * 2, 2)
	Build.block(model, "Crevasse", at * CFrame.new(0, 0.05, 0), Vector3.new(length, 0.2, width), Color3.fromRGB(16, 22, 48), nil, { CanCollide = false, CastShadow = false })
	Build.block(model, "CrevasseGlow", at * CFrame.new(0, 0.07, 0), Vector3.new(length, 0.2, width * 0.3), Color3.fromRGB(70, 150, 230), Enum.Material.Neon, { CanCollide = false, CastShadow = false, Transparency = 0.45 })
	local n = math.max(1, math.floor(length / 16))
	local slack = math.clamp(length / n - 7, 0, 7)
	for i = 1, n do
		for _, side in ipairs({ -1, 1 }) do
			local k = i * 2 + side
			local h = 0.8 + wob(k, 1) * 1.4
			Build.block(model, "IceLip", at * CFrame.new(along(length, n, i) + (wob(k, 2) - 0.5) * slack, h / 2 - 0.1, side * (half + 0.3 + wob(k, 3) * 0.8)) * CFrame.Angles(0, (wob(k, 4) - 0.5) * 0.8, math.rad((wob(k, 5) - 0.5) * 20)), Vector3.new(3 + wob(k, 6) * 3, h, 1.4 + wob(k, 7) * 1.4), ICE:Lerp(WHITE, 0.45), Enum.Material.Glacier, DECOR)
		end
	end
end

-- A tall red theatre curtain with gold trim, folds, and posts with gold balls.
function WALLS.curtain(model, at, length, half)
	local depth = math.clamp(half * 2, 0.4, 1.2)
	Build.block(model, "Curtain", at * CFrame.new(0, 7, 0), Vector3.new(length, 14, depth), CURTAIN, Enum.Material.Fabric, SOFT)
	Build.block(model, "Trim", at * CFrame.new(0, 13.7, 0), Vector3.new(length, 0.9, depth + 0.3), GOLD, nil, DECOR)
	local folds = math.floor(length / 15)
	for i = 1, folds do
		Build.block(model, "Fold", at * CFrame.new(along(length, folds, i), 6.6, 0), Vector3.new(0.7, 13.2, depth + 0.24), CURTAIN:Lerp(BLACK, 0.28), Enum.Material.Fabric, DECOR)
	end
	local posts = math.max(2, math.floor(length / 20 + 0.5) + 1)
	local inset = math.min(0.65, length / 4) -- keeps the end posts out of the gaps
	for i = 0, posts - 1 do
		local x = -length / 2 + inset + i * ((length - inset * 2) / (posts - 1))
		Build.cylinder(model, "Post", at * CFrame.new(x, 7.5, 0), 15, 0.8, Color3.fromRGB(84, 58, 50), Enum.Material.Wood, SOFT)
		Build.ball(model, "Finial", at * CFrame.new(x, 15.3, 0), 1.3, GOLD, nil, DECOR)
	end
end

function Props.wall(parent, kind, at, length, half)
	if not WALLS[kind] then
		kind = "fence"
	end
	local model = Instance.new("Model")
	model.Name = "Wall_" .. kind
	WALLS[kind](model, at, math.max(length or 10, 1), half or 1)
	model.Parent = parent
	return model
end

-- ---------------------------------------------------------------------------
-- A gingerbread house, `length` (local X) by `depth` (local Z) studs. The four
-- walls are one solid block; door and windows are on the local -Z side.
-- ---------------------------------------------------------------------------

-- rc4 territories: a market stall, `length` (local X) by `depth` (local Z): a counter
-- all round (the solid part is added by the caller), four posts, a striped awning.
function Props.stall(parent, at, length, depth, index)
	length = length or 12
	depth = depth or 7
	index = index or 1
	local cream = Color3.fromRGB(255, 244, 226)
	local stripe = SWEETS[(index % #SWEETS) + 1]
	local model = Instance.new("Model")
	model.Name = "Stall"
	Build.block(model, "Counter", at * CFrame.new(0, 1.7, 0), Vector3.new(length, 3.4, depth), WOOD, Enum.Material.WoodPlanks, SOFT)
	Build.block(model, "CounterTop", at * CFrame.new(0, 3.5, 0), Vector3.new(length + 0.8, 0.3, depth + 0.8), Color3.fromRGB(150, 104, 66), Enum.Material.Wood, SOFT)
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			Build.block(model, "Post", at * CFrame.new(sx * (length / 2 - 0.4), 5.6, sz * (depth / 2 - 0.4)), Vector3.new(0.6, 4.4, 0.6), cream, nil, DECOR)
		end
	end
	local stripes = 6
	for i = 1, stripes do
		local x = -(length + 1.6) / 2 + (i - 0.5) * (length + 1.6) / stripes
		Build.block(model, "Awning", at * CFrame.new(x, 8.2, 0) * CFrame.Angles(math.rad(8), 0, 0), Vector3.new((length + 1.6) / stripes, 0.4, depth + 2.4), i % 2 == 0 and stripe or cream, Enum.Material.Fabric, SOFT)
	end
	Build.block(model, "AwningSnow", at * CFrame.new(0, 8.6, 0.4), Vector3.new(length * 0.7, 0.4, depth * 0.6), SNOW, Enum.Material.Snow, DECOR)
	for i = 1, 3 do
		Build.ball(model, "Prize", at * CFrame.new(-length / 2 + i * length / 4, 4.3, 0), 1.3, SWEETS[((index + i) % #SWEETS) + 1], nil, DECOR)
	end
	local lamp = Build.ball(model, "StallLamp", at * CFrame.new(0, 7.4, -depth / 2 - 0.6), 0.8, WINDOW, Enum.Material.Neon, DECOR)
	if index % 2 == 0 then
		Build.light(lamp, WINDOW, 18, 1.1)
	end
	model.Parent = parent
	return model
end

function Props.house(parent, at, length, depth, index)
	length = length or 16
	depth = depth or 11
	index = index or 1
	local eaves = 12
	local icing = Color3.fromRGB(255, 250, 244)
	local cane = index % 2 == 0 and RED or Color3.fromRGB(60, 170, 100)
	local model = Instance.new("Model")
	model.Name = "GingerbreadHouse"
	Build.block(model, "Walls", at * CFrame.new(0, eaves / 2, 0), Vector3.new(length, eaves, depth), GINGER:Lerp(Color3.fromRGB(140, 84, 44), (index % 3) * 0.2))
	-- the ridge runs along the longer side, so the roof never gets too tall
	local roofFrame, span, ridgeLength = at, length, depth
	if length >= depth then
		roofFrame, span, ridgeLength = at * CFrame.Angles(0, math.rad(90), 0), depth, length
	end
	pitchedRoof(model, roofFrame, eaves, span, ridgeLength, Color3.fromRGB(140, 84, 44), nil, icing, Enum.Material.SmoothPlastic)
	local front = at * CFrame.new(0, 0, -(depth / 2 + 0.1))
	local k = math.clamp(length / 16, 0.6, 1.15)
	Build.block(model, "Door", front * CFrame.new(0, 3.3 * k, 0), Vector3.new(3.2 * k, 6.6 * k, 0.3), SWEETS[(index % #SWEETS) + 1]:Lerp(BLACK, 0.25), nil, DECOR)
	Build.ball(model, "Knob", front * CFrame.new(0.95 * k, 3.2 * k, -0.25), 0.5, GOLD, nil, DECOR)
	for _, s in ipairs({ -1, 1 }) do
		Build.block(model, "Window", front * CFrame.new(s * length * 0.3, 7.4, 0), Vector3.new(2.8 * k, 2.8 * k, 0.26), WINDOW, Enum.Material.Neon, DECOR)
		Build.block(model, "Sill", front * CFrame.new(s * length * 0.3, 7.4 - 1.65 * k, -0.1), Vector3.new(3.4 * k, 0.5, 0.5), icing, nil, DECOR)
		for j = 0, 2 do
			Build.cylinder(model, "CandyPost", at * CFrame.new(s * (length / 2 + 0.15), 2 + j * 4, -(depth / 2 + 0.15)), 4, 1.3, j % 2 == 0 and cane or SNOW, nil, DECOR)
		end
	end
	for j = -1, 1 do
		Build.ball(model, "Gumdrop", roofFrame * CFrame.new(0, eaves + span / 2 + 0.9, j * ridgeLength * 0.3), 1.6, SWEETS[((index + j + 1) % #SWEETS) + 1], Enum.Material.Plastic, DECOR)
	end
	if index % 3 == 0 then
		local across = span * 0.22
		local chimney = roofFrame * CFrame.new(across, eaves + span / 2 - across + 1, ridgeLength * 0.25)
		Build.block(model, "Chimney", chimney, Vector3.new(2, 4.4, 2), GINGER:Lerp(BLACK, 0.3), nil, DECOR)
		Build.block(model, "ChimneySnow", chimney * CFrame.new(0, 2.4, 0), Vector3.new(2.5, 0.5, 2.5), SNOW, Enum.Material.Snow, DECOR)
	end
	model.Parent = parent
	return model
end

-- ---------------------------------------------------------------------------
-- Gaps in walls. `at` is as for walls: people walk through along local Z.
-- Nothing is solid, and inside the opening nothing is lower than 7.5 studs
-- except flat things lying on the ground.
-- ---------------------------------------------------------------------------

-- Wide gap in a fence: two tall gate posts with lanterns and a board on top.
local function openFence(model, at, width)
	local hw = width / 2
	for _, s in ipairs({ -1, 1 }) do
		local x = s * (hw + 0.8)
		Build.block(model, "GatePost", at * CFrame.new(x, 5.2, 0), Vector3.new(1.3, 10.4, 1.3), WOOD, Enum.Material.Wood, SOFT)
		Build.block(model, "LanternGlow", at * CFrame.new(x, 7.2, -s * 1.1), Vector3.new(0.9, 1.1, 0.9), Color3.fromRGB(255, 200, 120), Enum.Material.Neon, DECOR)
		Build.block(model, "LanternCap", at * CFrame.new(x, 7.9, -s * 1.1), Vector3.new(1.2, 0.25, 1.2), DARK, nil, DECOR)
		Build.ball(model, "PostSnow", at * CFrame.new(x, 10.6, 0), 1.6, SNOW, Enum.Material.Snow, DECOR)
		beam(model, "Brace", at, s * (hw - 1.6), 9.4, s * (hw + 0.4), 7.9, 0.5, 0.5, WOOD, Enum.Material.Wood, DECOR)
	end
	Build.block(model, "ArchBoard", at * CFrame.new(0, 9.9, 0), Vector3.new(width + 3.6, 1.4, 0.6), WOOD:Lerp(WHITE, 0.12), Enum.Material.WoodPlanks, SOFT)
	Build.block(model, "ArchSnow", at * CFrame.new(0, 10.75, 0), Vector3.new(width + 3.2, 0.35, 0.9), SNOW, Enum.Material.Snow, DECOR)
end

-- Wide gap in a hedge or thicket: a leafy arch over the top.
local function openLeafy(model, at, width, kind)
	local hw = width / 2
	local leaf = kind == "thicket" and THICKET or HEDGE
	for _, s in ipairs({ -1, 1 }) do
		Build.block(model, "ArchSide", at * CFrame.new(s * (hw + 1.3), 4.6, 0), Vector3.new(2.4, 9.2, 3.2), leaf, Enum.Material.Grass, SOFT)
		beam(model, "ArchLeaves", at, s * width * 0.2, 11.2, s * (hw + 1.2), 9.2, 2.2, 3, leaf, Enum.Material.Grass, SOFT)
		Build.ball(model, "Lump", at * CFrame.new(s * (hw + 1.5), 9.4, 0), 3.4, leaf:Lerp(PINE, 0.3), Enum.Material.Grass, DECOR)
		Build.ball(model, "Berry", at * CFrame.new(s * width * 0.1, 11.2, s * 1.6), 0.8, RED, nil, DECOR)
		Build.ball(model, "Berry", at * CFrame.new(s * (hw + 1.3), 6, -s * 1.7), 0.8, RED, nil, DECOR)
	end
	Build.block(model, "ArchLeaves", at * CFrame.new(0, 11.2, 0), Vector3.new(width * 0.4 + 0.6, 2.2, 3), leaf, Enum.Material.Grass, SOFT)
	Build.block(model, "ArchSnow", at * CFrame.new(0, 12.5, 0), Vector3.new(width * 0.4, 0.5, 2.6), SNOW, Enum.Material.Snow, DECOR)
end

-- Wide gap in a rock or cave wall: two rock pillars and a lintel across the top.
local function openRock(model, at, width, kind)
	local hw = width / 2
	local cave = kind == "cave"
	local rock = cave and DARK_ROCK or STONE
	for _, s in ipairs({ -1, 1 }) do
		Build.block(model, "ArchPillar", at * CFrame.new(s * (hw + 2), 5, 0) * CFrame.Angles(0, math.rad(s * 8), 0), Vector3.new(3.2, 10, 4.2), rock, Enum.Material.Slate, SOFT)
		Build.ball(model, "ArchRock", at * CFrame.new(s * (hw + 2.4), 11.6, s * 0.4), 3.6, rock:Lerp(WHITE, 0.08), Enum.Material.Slate, DECOR)
		Build.ball(model, "FootRock", at * CFrame.new(s * (hw + 3.9), 0.7, -s * 1.6), 2.6, rock, Enum.Material.Slate, DECOR)
		if cave then
			Build.block(model, "Crystal", at * CFrame.new(s * (hw + 2), 4.5, -s * 2.2) * CFrame.Angles(math.rad(20), 0, math.rad(s * 18)), Vector3.new(0.7, 1.9, 0.7), CAVE_GLOW, Enum.Material.Neon, DECOR)
		else
			Build.ball(model, "ArchSnow", at * CFrame.new(s * (hw + 2.4), 12.9, s * 0.4), 2.4, SNOW, Enum.Material.Snow, DECOR)
		end
	end
	Build.block(model, "Lintel", at * CFrame.new(0, 10.7, 0), Vector3.new(width + 7.4, 2.6, 4.6), rock:Lerp(WHITE, 0.05), Enum.Material.Slate, SOFT)
	if cave then
		Build.block(model, "Crag", at * CFrame.new(1.5, 12.4, 0) * CFrame.Angles(0, 0, math.rad(14)), Vector3.new(5, 2.4, 3.8), rock:Lerp(WHITE, 0.1), Enum.Material.Slate, DECOR)
	else
		Build.block(model, "LintelSnow", at * CFrame.new(0, 12.25, 0), Vector3.new(width + 6.6, 0.5, 4), SNOW, Enum.Material.Snow, DECOR)
	end
end

-- Wide gap in open water: a flat wooden bridge lying on the ground. The deck
-- is `width` wide and long enough (local Z) to cross 12 studs of water.
local function openWater(model, at, width)
	local hw = width / 2
	local span = 14
	local plank = Color3.fromRGB(150, 104, 66)
	Build.block(model, "BridgeDeck", at * CFrame.new(0, 0.17, 0), Vector3.new(width, 0.25, span), plank, Enum.Material.WoodPlanks, SOFT)
	for i = 1, 4 do
		Build.block(model, "Seam", at * CFrame.new(-hw + i * width / 5, 0.175, 0), Vector3.new(0.14, 0.25, span - 0.04), plank:Lerp(BLACK, 0.35), nil, DECOR)
	end
	for _, s in ipairs({ -1, 1 }) do
		local x = s * (hw + 0.5)
		Build.block(model, "Rail", at * CFrame.new(x, 2.3, 0), Vector3.new(0.4, 0.4, span), plank, Enum.Material.Wood, DECOR)
		for _, e in ipairs({ -1, 1 }) do
			Build.block(model, "RailPost", at * CFrame.new(x, 1.4, e * (span / 2 - 0.4)), Vector3.new(0.6, 2.8, 0.6), WOOD, Enum.Material.Wood, DECOR)
			Build.ball(model, "RailSnow", at * CFrame.new(x, 2.95, e * (span / 2 - 0.4)), 0.9, SNOW, Enum.Material.Snow, DECOR)
		end
	end
end

-- rc4 territories: wide gap in a crevasse - a bridge of clear ice with low ice walls.
local function openCrevasse(model, at, width)
	local hw = width / 2
	local span = 14
	Build.block(model, "IceBridge", at * CFrame.new(0, 0.2, 0), Vector3.new(width, 0.3, span), ICE:Lerp(WHITE, 0.3), Enum.Material.Ice, { CanCollide = false, Transparency = 0.1 })
	Build.block(model, "BridgeGlow", at * CFrame.new(0, 0.37, 0), Vector3.new(width - 3, 0.05, span - 1), CAVE_GLOW, Enum.Material.Neon, { CanCollide = false, CastShadow = false, Transparency = 0.7 })
	for _, s in ipairs({ -1, 1 }) do
		local x = s * (hw + 0.6)
		Build.block(model, "IceRail", at * CFrame.new(x, 1.1, 0), Vector3.new(1, 2, span), ICE:Lerp(WHITE, 0.5), Enum.Material.Glacier, DECOR)
		for _, e in ipairs({ -1, 1 }) do
			Build.block(model, "IcePost", at * CFrame.new(x, 2.4, e * (span / 2 - 0.5)) * CFrame.Angles(0, math.rad(45), 0), Vector3.new(1.2, 4.8, 1.2), CAVE_GLOW, Enum.Material.Neon, { CanCollide = false, CastShadow = false, Transparency = 0.25 })
		end
	end
end

-- Wide gap in a curtain: the curtains tied back with gold ropes, a star above.
local function openCurtain(model, at, width)
	local hw = width / 2
	for _, s in ipairs({ -1, 1 }) do
		Build.block(model, "Drape", at * CFrame.new(s * (hw + 1.5), 10.6, 0), Vector3.new(2.8, 6.4, 1.1), CURTAIN, Enum.Material.Fabric, SOFT)
		Build.block(model, "Drape", at * CFrame.new(s * (hw + 1), 3.9, 0), Vector3.new(1.7, 7.8, 0.9), CURTAIN:Lerp(BLACK, 0.15), Enum.Material.Fabric, SOFT)
		Build.block(model, "Rope", at * CFrame.new(s * (hw + 1.1), 7.6, 0), Vector3.new(2, 0.4, 1.2), GOLD, nil, DECOR)
		Build.ball(model, "Tassel", at * CFrame.new(s * (hw + 2.3), 6.9, -0.5), 0.8, GOLD, nil, DECOR)
	end
	Build.block(model, "Valance", at * CFrame.new(0, 13, 0), Vector3.new(width + 5.8, 2.2, 1), CURTAIN, Enum.Material.Fabric, SOFT)
	Build.block(model, "ValanceTrim", at * CFrame.new(0, 11.8, 0), Vector3.new(width + 5.8, 0.45, 1.15), GOLD, nil, DECOR)
	star(model, at * CFrame.new(0, 15.6, 0), 2.6, GOLD)
end

-- Crawl gap in a fence, hedge or thicket: a big hollow log lying across the
-- wall. Seven blocks make a ring around a box `width` wide and 7.5 high.
local function crawlLog(model, at, width, kind)
	local hw = width / 2
	local middle = 3.75
	local inner = math.sqrt(hw * hw + middle * middle) + 0.2
	local thick = 1
	local side = 2 * (inner + thick) * math.tan(math.rad(22.5)) + 0.05
	local axis = at * CFrame.new(0, middle, 0)
	local bark = Color3.fromRGB(104, 70, 46)
	for i = -3, 3 do
		Build.block(model, "Log", axis * CFrame.Angles(0, 0, math.rad(i * 45)) * CFrame.new(0, inner + thick / 2, 0), Vector3.new(side, thick, 9), bark:Lerp(BLACK, (i % 2) * 0.1), Enum.Material.Wood, SOFT)
	end
	local top = middle + inner + thick
	Build.block(model, "LogSnow", at * CFrame.new(0, top + 0.2, 0), Vector3.new(side * 0.9, 0.45, 8.6), SNOW, Enum.Material.Snow, DECOR)
	local lump = kind == "fence" and SNOW or (kind == "thicket" and THICKET or HEDGE)
	for _, s in ipairs({ -1, 1 }) do
		Build.ball(model, "Lump", axis * CFrame.Angles(0, 0, math.rad(s * 45)) * CFrame.new(0, inner + thick + 0.2, s * 2), 2, lump, kind == "fence" and Enum.Material.Snow or Enum.Material.Grass, DECOR)
	end
	shortcutLamp(model, at * CFrame.new(0, top + 0.3, 0))
end

-- Crawl gap in a rock or cave wall: a crack between two leaning slabs with a
-- stone wedged between them, all of it above the opening.
local function crawlRock(model, at, width, kind)
	local hw = width / 2 + 0.1
	local cave = kind == "cave"
	local rock = cave and DARK_ROCK or STONE
	-- each slab's inner face goes through (hw, 7.5) and leans 25 degrees inwards
	for _, s in ipairs({ -1, 1 }) do
		Build.block(model, "LeaningSlab", at * CFrame.new(s * (hw + 1.76), 6.09, 0) * CFrame.Angles(0, 0, math.rad(s * 25)), Vector3.new(2, 13.5, 5), rock:Lerp(WHITE, s > 0 and 0.06 or 0), Enum.Material.Slate, SOFT)
		Build.ball(model, "FootRock", at * CFrame.new(s * (hw + 5.6), 0.6, s * 1.2), 2.4, rock, Enum.Material.Slate, DECOR)
		if cave then
			Build.block(model, "Crystal", at * CFrame.new(s * (hw + 2.9), 3.5, -2.55) * CFrame.Angles(0, 0, math.rad(s * 25)), Vector3.new(0.6, 1.6, 0.6), CAVE_GLOW, Enum.Material.Neon, DECOR)
		else
			Build.ball(model, "SlabSnow", at * CFrame.new(s * (hw - 1), 12.3, 0), 2.2, SNOW, Enum.Material.Snow, DECOR)
		end
	end
	local d = math.clamp(2 * hw - 2.5, 1.5, 5.6)
	Build.ball(model, "Chockstone", at * CFrame.new(0, 10.6, 0), d, rock:Lerp(WHITE, 0.12), Enum.Material.Slate, SOFT)
	shortcutLamp(model, at * CFrame.new(0, 10.5 + d / 2, 0))
end

-- Crawl gap in open water: a narrow line of flat ice floes to step across.
local function crawlWater(model, at, width)
	local hw = width / 2
	for i = -2, 2 do
		local odd = i % 2
		local h = 0.25 - odd * 0.03
		Build.cylinder(model, "IceFloe", at * CFrame.new(odd == 0 and 0.4 or -0.4, 0.045 + h / 2, i * 3.5), h, math.min(width * 0.5, 3.4) + odd * 0.4, ICE:Lerp(WHITE, 0.55), Enum.Material.Ice, DECOR)
	end
	for _, s in ipairs({ -1, 1 }) do
		local corner = at * CFrame.new(s * (hw + 0.9), 0, s * 7.5)
		Build.block(model, "IceChunk", corner * CFrame.new(0, 0.5, 0), Vector3.new(1.6, 1, 1.6), ICE:Lerp(WHITE, 0.4), Enum.Material.Ice, DECOR)
		shortcutLamp(model, corner * CFrame.new(0, 1, 0))
	end
end

-- rc4 territories: crawl gap in a crevasse - flat tops of ice pillars to step across.
local function crawlCrevasse(model, at, width)
	local hw = width / 2
	for i = -2, 2 do
		local odd = i % 2
		Build.cylinder(model, "IcePillar", at * CFrame.new(odd == 0 and 0.5 or -0.5, 0.2, i * 3.4), 0.3, math.min(width * 0.5, 3.4) + odd * 0.4, ICE:Lerp(WHITE, 0.4), Enum.Material.Glacier, DECOR)
	end
	for _, s in ipairs({ -1, 1 }) do
		local corner = at * CFrame.new(s * (hw + 0.9), 0, s * 7.5)
		Build.block(model, "IceChunk", corner * CFrame.new(0, 0.6, 0), Vector3.new(1.6, 1.2, 1.6), ICE:Lerp(WHITE, 0.4), Enum.Material.Glacier, DECOR)
		shortcutLamp(model, corner * CFrame.new(0, 1.2, 0))
	end
end

-- Crawl gap in a curtain: a small gold doorway with a star over it.
local function crawlCurtain(model, at, width)
	local hw = width / 2
	for _, s in ipairs({ -1, 1 }) do
		Build.cylinder(model, "DoorPost", at * CFrame.new(s * (hw + 0.55), 4.2, 0), 8.4, 0.8, GOLD, nil, SOFT)
		beam(model, "DoorArch", at, s * width * 0.22, 10.2, s * (hw + 0.55), 8.4, 0.8, 0.9, GOLD, nil, DECOR)
		Build.block(model, "Drape", at * CFrame.new(s * (hw + 1.9), 5, 0), Vector3.new(1.9, 10, 0.7), CURTAIN:Lerp(BLACK, 0.15), Enum.Material.Fabric, SOFT)
	end
	Build.block(model, "DoorArch", at * CFrame.new(0, 10.2, 0), Vector3.new(width * 0.44 + 0.4, 0.8, 0.9), GOLD, nil, DECOR)
	star(model, at * CFrame.new(0, 12.1, 0), 2.4, GOLD)
	shortcutLamp(model, at * CFrame.new(0, 13.5, 0))
end

local OPEN_GAPS = { fence = openFence, hedge = openLeafy, thicket = openLeafy, rock = openRock, cave = openRock, water = openWater, curtain = openCurtain, crevasse = openCrevasse }
local CRAWL_GAPS = { fence = crawlLog, hedge = crawlLog, thicket = crawlLog, rock = crawlRock, cave = crawlRock, water = crawlWater, curtain = crawlCurtain, crevasse = crawlCrevasse }

function Props.gap(parent, kind, at, width, crawl)
	local kinds = crawl and CRAWL_GAPS or OPEN_GAPS
	if not kinds[kind] then
		kind = "fence"
	end
	local model = Instance.new("Model")
	model.Name = (crawl and "CrawlGap_" or "OpenGap_") .. kind
	kinds[kind](model, at, width or (crawl and 7 or 18), kind)
	model.Parent = parent
	return model
end

-- ---------------------------------------------------------------------------
-- Hiding places: a ring of things a child can stand behind, with gaps, and
-- the same pale glowing disc on the ground everywhere. Nothing is solid.
-- ---------------------------------------------------------------------------

local HIDES = {}

-- Where the i-th of n things stands on the ring; its local +Z points outwards.
local function onRing(at, radius, n, i)
	return at * CFrame.Angles(0, math.rad((i + 0.5) * 360 / n), 0) * CFrame.new(0, 0, radius)
end

-- Snow fort.
function HIDES.meadow(model, at, radius)
	for i = 0, 7 do
		local cf = onRing(at, radius, 8, i)
		local h = 5.6 + wob(i, 1) * 1.3
		Build.block(model, "SnowBlock", cf * CFrame.new(0, h / 2, 0), Vector3.new(radius * 0.58, h, 1.5), SNOW:Lerp(Color3.fromRGB(214, 226, 244), (i % 2) * 0.6), Enum.Material.Snow, SOFT)
	end
	local corner = onRing(at, radius, 8, 0)
	Build.cylinder(model, "FlagPole", corner * CFrame.new(0, 6.9, 0), 4, 0.2, DARK, nil, DECOR)
	Build.block(model, "Flag", corner * CFrame.new(0.75, 8.4, 0), Vector3.new(1.4, 0.9, 0.08), RED, Enum.Material.Fabric, DECOR)
end

-- Giant gumdrops.
function HIDES.candy(model, at, radius)
	local d = radius * 0.72
	for i = 0, 5 do
		local cf = onRing(at, radius, 6, i)
		local color = SWEETS[(i % #SWEETS) + 1]
		Build.cylinder(model, "Gumdrop", cf * CFrame.new(0, 2.45, 0), 4.9, d, color, Enum.Material.Plastic, SOFT)
		Build.ball(model, "Gumdrop", cf * CFrame.new(0, 4.9, 0), d, color, Enum.Material.Plastic, SOFT)
	end
end

-- Standing stones.
function HIDES.ridge(model, at, radius)
	for i = 0, 7 do
		local h = 5.6 + wob(i, 2) * 2
		local cf = onRing(at, radius, 8, i) * CFrame.new(0, h / 2 - 0.2, 0) * CFrame.Angles(math.rad((wob(i, 3) - 0.5) * 10), 0, math.rad((wob(i, 4) - 0.5) * 12))
		Build.block(model, "StandingStone", cf, Vector3.new(radius * 0.52, h, 1.7), STONE:Lerp(WHITE, wob(i, 5) * 0.15), Enum.Material.Slate, SOFT)
		if i % 4 == 1 then
			Build.block(model, "StoneSnow", cf * CFrame.new(0, h / 2 + 0.15, 0), Vector3.new(radius * 0.56, 0.4, 1.9), SNOW, Enum.Material.Snow, DECOR)
		end
	end
end

-- Bushes.
function HIDES.woods(model, at, radius)
	for i = 0, 5 do
		local cf = onRing(at, radius, 6, i)
		Build.ball(model, "Bush", cf * CFrame.new(0, 1.9, 0), radius * 0.86, THICKET, Enum.Material.Grass, SOFT)
		Build.ball(model, "Bush", cf * CFrame.new((wob(i, 1) - 0.5) * 0.8, 4.7, 0), radius * 0.74, THICKET:Lerp(HEDGE, 0.3), Enum.Material.Grass, SOFT)
	end
end

-- Stalagmites.
function HIDES.hollow(model, at, radius)
	local rock = Color3.fromRGB(112, 100, 138)
	for i = 0, 5 do
		local cf = onRing(at, radius, 6, i)
		local tip = 2.6 + wob(i, 1)
		Build.cylinder(model, "Stalagmite", cf * CFrame.new(0, 1.9, 0), 3.8, radius * 0.66, rock, Enum.Material.Slate, SOFT)
		Build.cylinder(model, "Stalagmite", cf * CFrame.new(0, 3.7 + tip / 2, 0), tip, radius * 0.36, rock:Lerp(WHITE, 0.24), Enum.Material.Slate, SOFT)
	end
end

-- An igloo-like ring of ice blocks.
function HIDES.lake(model, at, radius)
	local frosty = { CanCollide = false, Transparency = 0.15 }
	for i = 0, 7 do
		local cf = onRing(at, radius, 8, i)
		Build.block(model, "IceBlock", cf * CFrame.new(0, 1.7, 0), Vector3.new(radius * 0.62, 3.4, 1.5), ICE:Lerp(WHITE, (i % 2) * 0.4), Enum.Material.Ice, frosty)
		if i % 2 == 0 then
			Build.block(model, "IceBlock", cf * CFrame.new(0, 4.8, -0.55) * CFrame.Angles(math.rad(-20), 0, 0), Vector3.new(radius * 0.7, 3.2, 1.4), ICE:Lerp(WHITE, 0.2), Enum.Material.Ice, frosty)
		end
	end
end

-- Giant gift boxes.
function HIDES.stage(model, at, radius)
	local wraps = { Color3.fromRGB(150, 90, 220), Color3.fromRGB(60, 150, 230), Color3.fromRGB(230, 90, 150), Color3.fromRGB(60, 180, 120) }
	local w = radius * 0.72
	for i = 0, 5 do
		local h = 5.6 + wob(i, 1) * 1.4
		local cf = onRing(at, radius, 6, i) * CFrame.new(0, h / 2, 0)
		Build.block(model, "GiftBox", cf, Vector3.new(w, h, 2.4), wraps[(i % #wraps) + 1], nil, SOFT)
		Build.block(model, "Ribbon", cf, Vector3.new(w * 0.2, h + 0.06, 2.46), GOLD, nil, DECOR)
	end
end

-- rc4 territories: the fairground - striped canvas screens, like the back of a stall.
function HIDES.fair(model, at, radius)
	local cream = Color3.fromRGB(255, 244, 226)
	for i = 0, 5 do
		local cf = onRing(at, radius, 6, i)
		Build.block(model, "Canvas", cf * CFrame.new(0, 2.6, 0), Vector3.new(radius * 0.74, 5.2, 0.5), i % 2 == 0 and RED or cream, Enum.Material.Fabric, SOFT)
		Build.block(model, "CanvasTop", cf * CFrame.new(0, 5.4, 0), Vector3.new(radius * 0.8, 0.5, 0.8), GOLD, nil, DECOR)
	end
end

-- rc4 territories: the summit - an ice cave: tall slabs of blue ice leaning inwards.
-- (Beacon's light does not reach into one: the rules say so, and it looks so.)
function HIDES.summit(model, at, radius)
	for i = 0, 6 do
		local cf = onRing(at, radius, 7, i)
		local h = 6.4 + wob(i, 1) * 2
		Build.block(model, "IceSlab", cf * CFrame.new(0, h / 2, 0) * CFrame.Angles(math.rad(-14), 0, 0), Vector3.new(radius * 0.7, h, 1.6), ICE:Lerp(WHITE, (i % 2) * 0.35), Enum.Material.Glacier, { CanCollide = false, Transparency = 0.1 })
	end
	Build.ball(model, "CaveSnow", at * CFrame.new(0, 7.4, 0), radius * 0.9, SNOW, Enum.Material.Snow, DECOR)
end

function Props.hide(parent, theme, at, radius)
	radius = radius or 4.5
	local model = Instance.new("Model")
	model.Name = "HidingPlace"
	Build.cylinder(model, "HideGlow", at * CFrame.new(0, 0.1, 0), 0.1, radius * 2, HIDE_GLOW, Enum.Material.Neon, { CanCollide = false, CastShadow = false, Transparency = 0.6 })
	local build = HIDES[theme] or HIDES.meadow
	build(model, at, radius)
	model.Parent = parent
	return model
end

-- ---------------------------------------------------------------------------
-- Ground patches (flat, not solid).
-- ---------------------------------------------------------------------------

-- Deep, slow snow: low blue-grey mounds covering the circle, at most 1.2 high.
-- Each mound is the top of a big ball that is mostly under the ground.
function Props.drift(parent, at, radius)
	radius = radius or 8
	local tint = Color3.fromRGB(214, 226, 244)
	local model = Instance.new("Model")
	model.Name = "DeepSnow"
	Build.cylinder(model, "DeepSnow", at * CFrame.new(0, 0.2, 0), 0.4, radius * 2, tint, Enum.Material.Snow, DECOR)
	local mounds = {
		-- x, z, how wide (all as a share of the radius), height in studs
		{ 0, 0, 0.62, 1.2 },
		{ 0.48, 0.2, 0.45, 0.95 },
		{ -0.42, 0.34, 0.42, 0.85 },
		{ -0.2, -0.5, 0.44, 1 },
		{ 0.36, -0.44, 0.38, 0.8 },
	}
	for i, m in ipairs(mounds) do
		local across = m[3] * radius
		local h = m[4]
		local r = math.min((across * across + h * h) / (2 * h), 9) -- keeps the hidden part of the ball modest
		Build.ball(model, "Mound", at * CFrame.new(m[1] * radius, h - r, m[2] * radius), r * 2, tint:Lerp(WHITE, (i % 2) * 0.35), Enum.Material.Snow, DECOR)
	end
	model.Parent = parent
	return model
end

-- Smooth, fast ice: a flat shiny disc with a few white streaks.
function Props.slide(parent, at, radius)
	radius = radius or 8
	local model = Instance.new("Model")
	model.Name = "SmoothIce"
	Build.cylinder(model, "IceRim", at * CFrame.new(0, 0.05, 0), 0.08, radius * 2 + 1, SNOW, Enum.Material.Snow, DECOR)
	Build.cylinder(model, "Ice", at * CFrame.new(0, 0.1, 0), 0.12, radius * 2, Color3.fromRGB(176, 226, 255), Enum.Material.Ice, { CanCollide = false, CastShadow = false, Reflectance = 0.3 })
	local streaks = {
		-- x, z, length (all as a share of the radius), turn in degrees
		{ -0.25, 0.2, 0.8, 24 },
		{ 0.2, -0.15, 0.6, 30 },
		{ 0.3, 0.4, 0.45, 18 },
	}
	for _, k in ipairs(streaks) do
		Build.block(model, "Streak", at * CFrame.new(k[1] * radius, 0.15, k[2] * radius) * CFrame.Angles(0, math.rad(k[4]), 0), Vector3.new(k[3] * radius, 0.05, 0.3), WHITE, nil, DECOR)
	end
	model.Parent = parent
	return model
end

-- A sledge run: a long strip of smooth, fast ice with green arrows that point
-- towards the village. `at` is a ground CFrame at its middle whose local X runs
-- along it (towards +X is "home"). Not solid.
function Props.lane(parent, at, length, half)
	local model = Instance.new("Model")
	model.Name = "SledgeRun"
	local width = (half or 4) * 2
	Build.block(model, "Rim", at * CFrame.new(0, 0.05, 0), Vector3.new(length + 1, 0.08, width + 1), SNOW, Enum.Material.Snow, DECOR)
	Build.block(model, "Ice", at * CFrame.new(0, 0.1, 0), Vector3.new(length, 0.12, width), Color3.fromRGB(176, 226, 255), Enum.Material.Ice, { CanCollide = false, CastShadow = false, Reflectance = 0.3 })
	local n = math.max(2, math.floor(length / 14))
	for i = 1, n do
		local x = -length / 2 + (i - 0.5) * (length / n)
		for _, side in ipairs({ -1, 1 }) do
			Build.block(model, "Arrow", at * CFrame.new(x, 0.18, side * width * 0.16) * CFrame.Angles(0, math.rad(side * 38), 0), Vector3.new(0.5, 0.05, width * 0.42), SHORTCUT, Enum.Material.Neon, DECOR)
		end
	end
	for _, x in ipairs({ -length / 2, length / 2 }) do
		shortcutLamp(model, at * CFrame.new(x, 0, width / 2 + 0.8))
	end
	model.Parent = parent
	return model
end

-- ---------------------------------------------------------------------------
-- A present bursting open.
-- ---------------------------------------------------------------------------

local BURST_COLORS = {
	green = { Color3.fromRGB(120, 255, 160), WHITE },
	red = { Color3.fromRGB(255, 120, 90), GOLD },
	gold = { GOLD, WHITE },
}

-- A puff of sparkles and paper over a racer's head (`root` is the part they are
-- built round), in the colours of the present. Everybody near sees it; nothing
-- is left behind.
function Props.openBurst(root, tier, lift)
	local colors = BURST_COLORS[tier or "gold"] or BURST_COLORS.gold
	local at = Instance.new("Attachment")
	at.Name = "OpenBurst"
	at.Position = Vector3.new(0, lift or 3.3, 0)
	at.Parent = root
	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Name = "Sparkle"
	sparkle.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparkle.Rate = 0
	sparkle.Lifetime = NumberRange.new(0.8, 1.5)
	sparkle.Speed = NumberRange.new(9, 17)
	sparkle.SpreadAngle = Vector2.new(180, 180)
	sparkle.Acceleration = Vector3.new(0, -14, 0)
	sparkle.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.0), NumberSequenceKeypoint.new(1, 0) })
	sparkle.LightEmission = 0.8
	sparkle.Color = ColorSequence.new(colors[1], colors[2])
	sparkle.Parent = at
	local paper = Instance.new("ParticleEmitter")
	paper.Name = "Paper"
	paper.Rate = 0
	paper.Lifetime = NumberRange.new(1.0, 1.8)
	paper.Speed = NumberRange.new(6, 12)
	paper.SpreadAngle = Vector2.new(60, 60)
	paper.EmissionDirection = Enum.NormalId.Top
	paper.Acceleration = Vector3.new(0, -22, 0)
	paper.Rotation = NumberRange.new(0, 360)
	paper.RotSpeed = NumberRange.new(-260, 260)
	paper.Size = NumberSequence.new(0.35)
	paper.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.8, 0), NumberSequenceKeypoint.new(1, 1) })
	paper.Color = ColorSequence.new(colors[1])
	paper.Parent = at
	sparkle:Emit(46)
	paper:Emit(18)
	game:GetService("Debris"):AddItem(at, 3)
	return at
end

-- ---------------------------------------------------------------------------
-- Signs.
-- ---------------------------------------------------------------------------

-- A festive arch across `width` studs of local X; people pass along local Z.
-- Only the two striped pillars are solid. The sign reads the same on both sides.
function Props.archway(parent, at, width, color, title, subtitle)
	width = width or 24
	color = color or RED
	local hw = width / 2
	local model = Instance.new("Model")
	model.Name = "Archway"
	for _, s in ipairs({ -1, 1 }) do
		for i = 0, 4 do
			Build.cylinder(model, "Pillar", at * CFrame.new(s * hw, 1.33 + i * 2.66, 0), 2.66, 2.2, i % 2 == 0 and RED or SNOW)
		end
		beam(model, "ArchTop", at, s * width * 0.2, 15.1, s * hw, 13.9, 1.6, 1.6, color, nil, SOFT)
		beam(model, "ArchSnow", at, s * width * 0.2, 16.1, s * hw, 14.9, 0.4, 1.9, SNOW, Enum.Material.Snow, DECOR)
		Build.ball(model, "Bauble", at * CFrame.new(s * width * 0.2, 13.9, 0), 1.1, GOLD, Enum.Material.Neon, DECOR)
	end
	Build.block(model, "ArchTop", at * CFrame.new(0, 15.1, 0), Vector3.new(width * 0.4 + 0.4, 1.6, 1.6), color, nil, SOFT)
	Build.block(model, "ArchSnow", at * CFrame.new(0, 16.1, 0), Vector3.new(width * 0.4 + 0.4, 0.4, 1.9), SNOW, Enum.Material.Snow, DECOR)
	local boardWidth = math.clamp(width * 0.36, 6, 16)
	local board = Build.block(model, "Sign", at * CFrame.new(0, 15, 0), Vector3.new(boardWidth, 3.4, 2), Color3.fromRGB(255, 248, 230), nil, SOFT)
	Build.block(model, "SignSnow", at * CFrame.new(0, 16.85, 0), Vector3.new(boardWidth + 0.3, 0.35, 2.3), SNOW, Enum.Material.Snow, DECOR)
	local titleColor = Color3.fromRGB(30, 40, 70)
	local subtitleColor = color:Lerp(BLACK, 0.4)
	twoLineSign(board, Enum.NormalId.Front, title, subtitle, titleColor, subtitleColor)
	twoLineSign(board, Enum.NormalId.Back, title, subtitle, titleColor, subtitleColor)
	model.Parent = parent
	return model
end

-- A wooden post, 9 studs tall, with an arrow board that points to local +X.
-- Not solid. The words are on both sides.
function Props.signpost(parent, at, text, color)
	color = color or RED
	local model = Instance.new("Model")
	model.Name = "Signpost"
	Build.cylinder(model, "Post", at * CFrame.new(0, 3.45, 0), 6.9, 0.7, WOOD, Enum.Material.Wood, SOFT)
	local board = Build.block(model, "Board", at * CFrame.new(0, 7.9, 0), Vector3.new(7, 2.2, 0.4), color, nil, SOFT)
	-- a square on its corner: the half that sticks out is the point of the arrow
	Build.block(model, "ArrowTip", at * CFrame.new(3.5, 7.9, 0) * CFrame.Angles(0, 0, math.rad(45)), Vector3.new(1.56, 1.56, 0.36), color, nil, DECOR)
	Build.block(model, "BoardSnow", at * CFrame.new(-0.2, 9.15, 0), Vector3.new(6.4, 0.3, 0.7), SNOW, Enum.Material.Snow, DECOR)
	Build.ball(model, "FootSnow", at * CFrame.new(0, 0.1, 0), 1.8, SNOW, Enum.Material.Snow, DECOR)
	local ink = inkFor(color)
	Build.signFace(board, Enum.NormalId.Front, text or "", { color = ink, pixelsPerStud = 40 })
	Build.signFace(board, Enum.NormalId.Back, text or "", { color = ink, pixelsPerStud = 40 })
	model.Parent = parent
	return model
end

return Props
