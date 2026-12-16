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

return Props
