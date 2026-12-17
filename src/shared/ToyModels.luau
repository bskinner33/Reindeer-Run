--[[
	Reindeer Run - the magic toys, built from plain parts.
	ToyModels.build(parent, key, at, scale) -> Model resting on `at` (a ground CFrame).
	Shared so the client can show toys in the reveal card and collection book.
]]

local Build = require(script.Parent:WaitForChild("Build"))

local ToyModels = {}

local GOLD = Color3.fromRGB(255, 210, 80)
local RED = Color3.fromRGB(214, 50, 60)
local GREEN = Color3.fromRGB(40, 160, 90)
local WHITE = Color3.fromRGB(250, 250, 255)

local builders = {}

-- ctx.block / ctx.ball / ctx.cyl place a piece relative to the toy's base.
function builders.Train(ctx)
	ctx.block(CFrame.new(0, 0.55, 0), Vector3.new(1.7, 0.6, 0.9), GREEN)
	ctx.block(CFrame.new(-0.55, 1.05, 0), Vector3.new(0.6, 0.7, 0.9), RED)
	ctx.block(CFrame.new(-0.55, 1.45, 0), Vector3.new(0.75, 0.12, 1.0), GOLD)
	ctx.cyl(CFrame.new(0.5, 1.1, 0), 0.55, 0.3, Color3.fromRGB(40, 40, 50))
	ctx.cyl(CFrame.new(0.5, 1.42, 0), 0.12, 0.42, GOLD)
	for _, x in ipairs({ -0.5, 0.5 }) do
		for _, z in ipairs({ -0.5, 0.5 }) do
			ctx.cyl(CFrame.new(x, 0.28, z) * CFrame.Angles(math.rad(90), 0, 0), 0.14, 0.56, GOLD, Enum.Material.Metal)
		end
	end
	-- wind-up key
	ctx.block(CFrame.new(-0.95, 0.9, 0), Vector3.new(0.3, 0.1, 0.1), Color3.fromRGB(190, 190, 200), Enum.Material.Metal)
	ctx.block(CFrame.new(-1.12, 0.9, 0), Vector3.new(0.08, 0.4, 0.3), Color3.fromRGB(190, 190, 200), Enum.Material.Metal)
end

function builders.Teddy(ctx)
	local fur = Color3.fromRGB(176, 120, 70)
	local pale = Color3.fromRGB(232, 200, 160)
	ctx.ball(CFrame.new(0, 0.6, 0), 1.1, fur)
	ctx.ball(CFrame.new(0, 1.4, 0), 0.85, fur)
	ctx.ball(CFrame.new(0, 1.3, -0.35), 0.4, pale)
	ctx.ball(CFrame.new(0, 1.38, -0.55), 0.14, Color3.fromRGB(30, 20, 20))
	for _, s in ipairs({ -1, 1 }) do
		ctx.ball(CFrame.new(s * 0.33, 1.82, 0), 0.34, fur)
		ctx.ball(CFrame.new(s * 0.18, 1.52, -0.38), 0.1, Color3.fromRGB(30, 20, 20))
		ctx.ball(CFrame.new(s * 0.6, 0.8, -0.1), 0.42, fur)
		ctx.ball(CFrame.new(s * 0.38, 0.22, -0.3), 0.46, fur)
	end
	ctx.block(CFrame.new(0, 1.02, -0.4), Vector3.new(0.5, 0.18, 0.12), RED, Enum.Material.Fabric)
end

function builders.Drum(ctx)
	ctx.cyl(CFrame.new(0, 0.55, 0), 0.8, 1.3, RED)
	ctx.cyl(CFrame.new(0, 0.18, 0), 0.14, 1.4, GOLD, Enum.Material.Metal)
	ctx.cyl(CFrame.new(0, 0.92, 0), 0.14, 1.4, GOLD, Enum.Material.Metal)
	ctx.cyl(CFrame.new(0, 0.99, 0), 0.04, 1.2, WHITE)
	for _, s in ipairs({ -1, 1 }) do
		local stick = CFrame.new(s * 0.25, 1.15, 0) * CFrame.Angles(0, math.rad(s * 25), math.rad(90 + s * 12))
		ctx.cyl(stick, 1.0, 0.09, Color3.fromRGB(230, 200, 150))
		ctx.ball(stick * CFrame.new(0, 0.5, 0), 0.2, Color3.fromRGB(230, 200, 150))
	end
end

function builders.SnowGlobe(ctx)
	ctx.cyl(CFrame.new(0, 0.2, 0), 0.4, 1.3, Color3.fromRGB(120, 80, 50), Enum.Material.Wood)
	ctx.cyl(CFrame.new(0, 0.43, 0), 0.08, 1.15, GOLD, Enum.Material.Metal)
	ctx.cyl(CFrame.new(0, 0.6, 0), 0.25, 0.14, Color3.fromRGB(110, 70, 40))
	ctx.cyl(CFrame.new(0, 0.85, 0), 0.35, 0.6, GREEN)
	ctx.cyl(CFrame.new(0, 1.12, 0), 0.3, 0.4, GREEN)
	ctx.ball(CFrame.new(0, 1.35, 0), 0.16, GOLD, Enum.Material.Neon)
	ctx.ball(CFrame.new(0.3, 0.58, 0.1), 0.26, WHITE)
	local glass = ctx.ball(CFrame.new(0, 1.05, 0), 1.45, Color3.fromRGB(170, 215, 255), Enum.Material.Glass)
	glass.Transparency = 0.6
	Build.light(glass, Color3.fromRGB(120, 190, 255), 9, 1.4)
end

function builders.JackBox(ctx)
	local purple = Color3.fromRGB(150, 90, 220)
	ctx.block(CFrame.new(0, 0.5, 0), Vector3.new(1.0, 1.0, 1.0), purple)
	ctx.block(CFrame.new(0, 0.5, 0), Vector3.new(1.04, 0.3, 1.04), GOLD)
	ctx.block(CFrame.new(0, 1.05, 0.5) * CFrame.Angles(math.rad(-60), 0, 0) * CFrame.new(0, 0, 0.5), Vector3.new(1.0, 0.1, 1.0), purple)
	for i = 0, 3 do
		ctx.cyl(CFrame.new(0, 1.1 + i * 0.14, 0), 0.07, 0.5 - i * 0.04, Color3.fromRGB(190, 190, 200), Enum.Material.Metal)
	end
	ctx.ball(CFrame.new(0, 1.9, 0), 0.6, Color3.fromRGB(255, 220, 190))
	ctx.ball(CFrame.new(0, 1.82, -0.3), 0.14, RED)
	for _, s in ipairs({ -1, 1 }) do
		ctx.ball(CFrame.new(s * 0.12, 1.98, -0.27), 0.08, Color3.fromRGB(30, 20, 20))
		ctx.block(CFrame.new(s * 0.25, 2.3, 0) * CFrame.Angles(0, 0, math.rad(-s * 35)), Vector3.new(0.22, 0.6, 0.22), s < 0 and RED or GREEN)
		ctx.ball(CFrame.new(s * 0.42, 2.56, 0), 0.16, GOLD, Enum.Material.Neon)
	end
	ctx.handle.Color = purple
end

function builders.Sleigh(ctx)
	ctx.block(CFrame.new(0, 0.65, 0), Vector3.new(1.9, 0.5, 1.0), RED)
	ctx.block(CFrame.new(-0.75, 1.05, 0), Vector3.new(0.4, 0.8, 1.0), RED)
	ctx.block(CFrame.new(0.9, 0.95, 0) * CFrame.Angles(0, 0, math.rad(-35)), Vector3.new(0.6, 0.3, 1.0), RED)
	ctx.block(CFrame.new(0, 0.93, 0), Vector3.new(1.94, 0.1, 1.04), GOLD, Enum.Material.Metal)
	for _, z in ipairs({ -0.45, 0.45 }) do
		ctx.block(CFrame.new(0.05, 0.12, z), Vector3.new(2.3, 0.1, 0.12), GOLD, Enum.Material.Metal)
		ctx.block(CFrame.new(1.2, 0.3, z) * CFrame.Angles(0, 0, math.rad(55)), Vector3.new(0.5, 0.1, 0.12), GOLD, Enum.Material.Metal)
		ctx.block(CFrame.new(-0.5, 0.33, z), Vector3.new(0.1, 0.4, 0.1), GOLD, Enum.Material.Metal)
		ctx.block(CFrame.new(0.5, 0.33, z), Vector3.new(0.1, 0.4, 0.1), GOLD, Enum.Material.Metal)
	end
	ctx.ball(CFrame.new(-0.15, 1.15, 0), 0.8, GREEN, Enum.Material.Fabric)
	local glow = ctx.ball(CFrame.new(-0.15, 1.6, 0), 0.22, GOLD, Enum.Material.Neon)
	Build.light(glow, GOLD, 10, 1.6)
end

function builders.Star(ctx)
	ctx.cyl(CFrame.new(0, 0.12, 0), 0.24, 0.8, Color3.fromRGB(90, 70, 150))
	ctx.cyl(CFrame.new(0, 0.95, 0), 1.5, 0.14, WHITE)
	for i = 0, 2 do
		ctx.cyl(CFrame.new(0, 0.5 + i * 0.3, 0), 0.08, 0.2, RED)
	end
	local star = CFrame.new(0, 2.0, 0)
	local a = ctx.block(star, Vector3.new(0.75, 0.75, 0.22), GOLD, Enum.Material.Neon)
	ctx.block(star * CFrame.Angles(0, 0, math.rad(45)), Vector3.new(0.75, 0.75, 0.22), GOLD, Enum.Material.Neon)
	ctx.block(star * CFrame.Angles(0, 0, math.rad(22.5)), Vector3.new(0.5, 0.5, 0.3), Color3.fromRGB(255, 245, 200), Enum.Material.Neon)
	Build.light(a, GOLD, 12, 2)
end

function ToyModels.has(key)
	return builders[key] ~= nil
end

function ToyModels.build(parent, key, at, scale)
	scale = scale or 1
	local model = Instance.new("Model")
	model.Name = "Toy_" .. tostring(key)
	local handle = Build.ghost(model, {
		Name = "Handle",
		Size = Vector3.new(1.4, 0.1, 1.4) * scale,
		CFrame = at * CFrame.new(0, 0.05 * scale, 0),
		Color = Color3.fromRGB(240, 240, 250),
		Shape = Enum.PartType.Block,
	})
	model.PrimaryPart = handle
	local ctx = { handle = handle }
	local function place(offset)
		return at * CFrame.new(offset.Position * scale) * offset.Rotation
	end
	function ctx.block(offset, size, color, material)
		return Build.ghost(model, { Name = "Piece", CFrame = place(offset), Size = size * scale, Color = color, Material = material or Enum.Material.SmoothPlastic })
	end
	function ctx.ball(offset, diameter, color, material)
		return Build.ghost(model, { Name = "Piece", Shape = Enum.PartType.Ball, CFrame = place(offset), Size = Vector3.new(diameter, diameter, diameter) * scale, Color = color, Material = material or Enum.Material.SmoothPlastic })
	end
	function ctx.cyl(offset, height, diameter, color, material)
		return Build.ghost(model, {
			Name = "Piece",
			Shape = Enum.PartType.Cylinder,
			CFrame = place(offset) * CFrame.Angles(0, 0, math.rad(90)),
			Size = Vector3.new(height, diameter, diameter) * scale,
			Color = color,
			Material = material or Enum.Material.SmoothPlastic,
		})
	end
	local builder = builders[key] or builders.Train
	builder(ctx)
	model.Parent = parent
	return model
end

return ToyModels
