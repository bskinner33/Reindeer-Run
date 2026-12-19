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

-- Common toys.
function builders.Top(ctx)
	local blue = Color3.fromRGB(60, 130, 230)
	ctx.cyl(CFrame.new(0, 0.2, 0), 0.2, 0.12, Color3.fromRGB(190, 190, 200), Enum.Material.Metal)
	ctx.cyl(CFrame.new(0, 0.38, 0), 0.18, 0.45, RED)
	ctx.cyl(CFrame.new(0, 0.56, 0), 0.18, 0.85, GOLD)
	ctx.cyl(CFrame.new(0, 0.78, 0), 0.26, 1.3, blue)
	ctx.cyl(CFrame.new(0, 0.96, 0), 0.1, 1.36, WHITE)
	ctx.cyl(CFrame.new(0, 1.1, 0), 0.18, 1.1, GREEN)
	ctx.cyl(CFrame.new(0, 1.25, 0), 0.12, 0.7, RED)
	ctx.cyl(CFrame.new(0, 1.6, 0), 0.6, 0.14, Color3.fromRGB(230, 200, 150), Enum.Material.Wood)
	ctx.ball(CFrame.new(0, 1.95, 0), 0.3, GOLD)
end

function builders.Yoyo(ctx)
	local blue = Color3.fromRGB(60, 130, 230)
	local side = CFrame.Angles(0, 0, math.rad(90))
	for _, s in ipairs({ -1, 1 }) do
		ctx.cyl(CFrame.new(s * 0.24, 0.8, 0) * side, 0.3, 1.2, blue)
		ctx.cyl(CFrame.new(s * 0.24, 0.8, 0) * side, 0.1, 1.26, WHITE)
		ctx.cyl(CFrame.new(s * 0.41, 0.8, 0) * side, 0.06, 0.5, GOLD)
	end
	ctx.cyl(CFrame.new(0, 0.8, 0) * side, 0.2, 0.3, Color3.fromRGB(230, 200, 150), Enum.Material.Wood)
	-- string and finger loop
	ctx.cyl(CFrame.new(0, 1.75, 0), 0.9, 0.06, WHITE)
	ctx.ball(CFrame.new(0, 2.26, 0), 0.22, GOLD)
end

function builders.Ball(ctx)
	local blue = Color3.fromRGB(60, 130, 230)
	local centre = CFrame.new(0, 0.85, 0) * CFrame.Angles(0, 0, math.rad(20))
	ctx.ball(centre, 1.5, RED)
	ctx.cyl(centre, 0.22, 1.52, WHITE)
	for _, s in ipairs({ -1, 1 }) do
		ctx.cyl(centre * CFrame.new(0, s * 0.4, 0), 0.12, 1.36, blue)
		ctx.ball(centre * CFrame.new(0, s * 0.64, 0), 0.3, GOLD)
		-- a star on the front and on the back
		ctx.block(CFrame.new(0, 0.85, s * 0.74), Vector3.new(0.4, 0.4, 0.1), GOLD)
		ctx.block(CFrame.new(0, 0.85, s * 0.74) * CFrame.Angles(0, 0, math.rad(45)), Vector3.new(0.4, 0.4, 0.1), GOLD)
	end
end

function builders.Blocks(ctx)
	local blue = Color3.fromRGB(60, 130, 230)
	local cream = Color3.fromRGB(255, 240, 210)
	local function cube(at, color)
		ctx.block(at, Vector3.new(0.8, 0.8, 0.8), color, Enum.Material.Wood)
		ctx.block(at * CFrame.new(0, 0, -0.41), Vector3.new(0.62, 0.62, 0.05), cream)
	end
	-- T
	local t = CFrame.new(0.48, 0.5, 0) * CFrame.Angles(0, math.rad(-8), 0)
	cube(t, RED)
	ctx.block(t * CFrame.new(0, 0.17, -0.45), Vector3.new(0.42, 0.11, 0.05), RED)
	ctx.block(t * CFrame.new(0, -0.06, -0.45), Vector3.new(0.11, 0.38, 0.05), RED)
	-- Y
	local y = CFrame.new(-0.48, 0.5, 0) * CFrame.Angles(0, math.rad(8), 0)
	cube(y, GREEN)
	ctx.block(y * CFrame.new(0, -0.12, -0.45), Vector3.new(0.11, 0.26, 0.05), GREEN)
	for _, s in ipairs({ -1, 1 }) do
		ctx.block(y * CFrame.new(s * 0.1, 0.11, -0.45) * CFrame.Angles(0, 0, math.rad(-s * 35)), Vector3.new(0.11, 0.3, 0.05), GREEN)
	end
	-- O, on top
	local o = CFrame.new(0, 1.3, 0) * CFrame.Angles(0, math.rad(14), 0)
	cube(o, blue)
	ctx.cyl(o * CFrame.new(0, 0, -0.45) * CFrame.Angles(math.rad(90), 0, 0), 0.05, 0.44, blue)
	ctx.cyl(o * CFrame.new(0, 0, -0.46) * CFrame.Angles(math.rad(90), 0, 0), 0.05, 0.22, cream)
end

function builders.Duck(ctx)
	local yellow = Color3.fromRGB(255, 215, 50)
	local orange = Color3.fromRGB(255, 140, 30)
	ctx.cyl(CFrame.new(0, 0.13, 0), 0.06, 1.7, Color3.fromRGB(110, 190, 255))
	ctx.ball(CFrame.new(0, 0.68, 0.1), 1.15, yellow)
	ctx.ball(CFrame.new(0, 0.95, 0.6), 0.45, yellow)
	ctx.ball(CFrame.new(0, 1.45, -0.25), 0.8, yellow)
	ctx.block(CFrame.new(0, 1.4, -0.7), Vector3.new(0.36, 0.1, 0.3), orange)
	ctx.block(CFrame.new(0, 1.31, -0.66), Vector3.new(0.3, 0.08, 0.22), orange)
	for _, s in ipairs({ -1, 1 }) do
		ctx.ball(CFrame.new(s * 0.2, 1.58, -0.57), 0.1, Color3.fromRGB(30, 20, 20))
		ctx.ball(CFrame.new(s * 0.5, 0.75, 0.15), 0.55, yellow)
	end
end

function builders.Boat(ctx)
	local blue = Color3.fromRGB(60, 130, 230)
	local wood = Color3.fromRGB(150, 100, 60)
	ctx.cyl(CFrame.new(0, 0.13, 0), 0.06, 2.0, Color3.fromRGB(110, 190, 255))
	ctx.block(CFrame.new(-0.15, 0.36, 0), Vector3.new(1.5, 0.4, 0.7), RED)
	ctx.block(CFrame.new(0.6, 0.36, 0) * CFrame.Angles(0, math.rad(45), 0), Vector3.new(0.5, 0.4, 0.5), RED)
	ctx.block(CFrame.new(-0.15, 0.48, 0), Vector3.new(1.52, 0.1, 0.72), WHITE)
	ctx.block(CFrame.new(-0.15, 0.58, 0), Vector3.new(1.4, 0.06, 0.6), wood, Enum.Material.Wood)
	ctx.cyl(CFrame.new(0, 1.55, 0), 1.9, 0.1, wood, Enum.Material.Wood)
	-- main sail, then the small front sail
	for i = 0, 3 do
		local w = 0.8 - i * 0.2
		ctx.block(CFrame.new(-0.07 - w / 2, 0.95 + i * 0.35, 0), Vector3.new(w, 0.35, 0.06), WHITE, Enum.Material.Fabric)
	end
	for i = 0, 2 do
		local w = 0.5 - i * 0.16
		ctx.block(CFrame.new(0.07 + w / 2, 0.95 + i * 0.35, 0), Vector3.new(w, 0.35, 0.06), blue, Enum.Material.Fabric)
	end
	ctx.block(CFrame.new(-0.2, 2.4, 0), Vector3.new(0.3, 0.16, 0.05), RED)
end

function builders.Kite(ctx)
	local blue = Color3.fromRGB(60, 130, 230)
	local wood = Color3.fromRGB(150, 100, 60)
	ctx.cyl(CFrame.new(0, 0.17, 0.08), 0.14, 0.6, wood, Enum.Material.Wood)
	ctx.cyl(CFrame.new(0, 0.65, 0.08), 0.9, 0.07, wood, Enum.Material.Wood)
	local diamond = CFrame.new(0, 1.7, 0) * CFrame.Angles(0, 0, math.rad(45))
	ctx.block(diamond, Vector3.new(1.0, 1.0, 0.06), blue)
	ctx.block(diamond * CFrame.new(0, 0, -0.02), Vector3.new(0.5, 0.5, 0.08), GOLD)
	ctx.block(CFrame.new(0, 1.7, -0.06), Vector3.new(0.06, 1.4, 0.05), RED)
	ctx.block(CFrame.new(0, 1.7, -0.06), Vector3.new(1.4, 0.06, 0.05), RED)
	-- tail of bows
	ctx.cyl(CFrame.new(0.2, 0.645, -0.06) * CFrame.Angles(0, 0, math.rad(30)), 0.8, 0.05, WHITE)
	for i, color in ipairs({ RED, GREEN, GOLD }) do
		local t = 0.25 + (i - 1) * 0.3
		local tilt = CFrame.Angles(0, 0, math.rad(i % 2 == 0 and 25 or -25))
		ctx.block(CFrame.new(0.4 * t, 0.99 - 0.69 * t, -0.06) * tilt, Vector3.new(0.3, 0.1, 0.07), color)
	end
end

function builders.Whistle(ctx)
	local tin = Color3.fromRGB(120, 190, 235)
	local dark = Color3.fromRGB(40, 40, 50)
	local flat = CFrame.Angles(math.rad(90), 0, 0)
	ctx.cyl(CFrame.new(-0.3, 0.7, 0) * flat, 0.6, 1.0, tin, Enum.Material.Metal)
	for _, s in ipairs({ -1, 1 }) do
		ctx.cyl(CFrame.new(-0.3, 0.7, s * 0.31) * flat, 0.05, 0.6, GOLD, Enum.Material.Metal)
	end
	ctx.block(CFrame.new(0.3, 0.99, 0), Vector3.new(1.1, 0.4, 0.6), tin, Enum.Material.Metal)
	ctx.block(CFrame.new(0.9, 0.99, 0), Vector3.new(0.14, 0.3, 0.5), RED)
	ctx.block(CFrame.new(0.05, 1.2, 0), Vector3.new(0.25, 0.05, 0.4), dark)
	-- ring and ribbon
	ctx.cyl(CFrame.new(-0.88, 0.7, 0) * flat, 0.1, 0.3, GOLD, Enum.Material.Metal)
	ctx.block(CFrame.new(-0.95, 0.4, 0) * CFrame.Angles(0, 0, math.rad(-15)), Vector3.new(0.1, 0.5, 0.14), RED, Enum.Material.Fabric)
	-- a music note
	ctx.ball(CFrame.new(0.3, 1.75, 0), 0.24, dark)
	ctx.block(CFrame.new(0.39, 2.0, 0), Vector3.new(0.06, 0.5, 0.06), dark)
	ctx.block(CFrame.new(0.48, 2.2, 0), Vector3.new(0.2, 0.1, 0.06), dark)
end

function builders.Car(ctx)
	local dark = Color3.fromRGB(40, 40, 50)
	ctx.block(CFrame.new(-0.1, 0.5, 0), Vector3.new(1.5, 0.32, 0.8), RED)
	ctx.block(CFrame.new(0.85, 0.45, 0), Vector3.new(0.5, 0.22, 0.5), RED)
	ctx.block(CFrame.new(1.0, 0.31, 0), Vector3.new(0.2, 0.06, 0.95), GOLD)
	ctx.block(CFrame.new(-0.1, 0.67, 0), Vector3.new(1.52, 0.05, 0.25), WHITE)
	ctx.block(CFrame.new(-0.15, 0.8, 0), Vector3.new(0.6, 0.26, 0.6), Color3.fromRGB(60, 130, 230))
	ctx.ball(CFrame.new(-0.15, 0.98, 0), 0.36, GOLD)
	-- spoiler
	ctx.block(CFrame.new(-0.75, 1.0, 0), Vector3.new(0.25, 0.08, 0.95), GOLD)
	for _, s in ipairs({ -1, 1 }) do
		ctx.block(CFrame.new(-0.75, 0.81, s * 0.3), Vector3.new(0.08, 0.3, 0.08), dark)
	end
	for _, x in ipairs({ -0.6, 0.55 }) do
		for _, s in ipairs({ -1, 1 }) do
			ctx.cyl(CFrame.new(x, 0.38, s * 0.5) * CFrame.Angles(math.rad(90), 0, 0), 0.2, 0.56, dark)
			ctx.cyl(CFrame.new(x, 0.38, s * 0.61) * CFrame.Angles(math.rad(90), 0, 0), 0.05, 0.25, GOLD, Enum.Material.Metal)
		end
	end
end

-- Rare toys.
function builders.Robot(ctx)
	local steel = Color3.fromRGB(190, 190, 200)
	local teal = Color3.fromRGB(60, 170, 190)
	local dark = Color3.fromRGB(40, 40, 50)
	local metal = Enum.Material.Metal
	ctx.block(CFrame.new(0, 1.05, 0), Vector3.new(1.0, 0.9, 0.7), teal, metal)
	ctx.block(CFrame.new(0, 1.1, -0.36), Vector3.new(0.5, 0.4, 0.05), GOLD)
	ctx.cyl(CFrame.new(0, 1.54, 0), 0.1, 0.3, steel, metal)
	ctx.block(CFrame.new(0, 1.85, 0), Vector3.new(0.7, 0.55, 0.6), teal, metal)
	ctx.block(CFrame.new(0, 1.7, -0.3), Vector3.new(0.36, 0.06, 0.05), dark)
	for _, s in ipairs({ -1, 1 }) do
		ctx.block(CFrame.new(s * 0.25, 0.16, -0.08), Vector3.new(0.36, 0.12, 0.55), dark)
		ctx.block(CFrame.new(s * 0.25, 0.42, 0), Vector3.new(0.28, 0.4, 0.36), steel, metal)
		ctx.block(CFrame.new(s * 0.62, 1.1, 0), Vector3.new(0.2, 0.7, 0.25), steel, metal)
		ctx.ball(CFrame.new(s * 0.62, 0.7, 0), 0.26, RED)
		ctx.ball(CFrame.new(s * 0.17, 1.9, -0.3), 0.16, Color3.fromRGB(255, 240, 120), Enum.Material.Neon)
	end
	-- antenna
	ctx.cyl(CFrame.new(0, 2.27, 0), 0.3, 0.06, steel, metal)
	local bulb = ctx.ball(CFrame.new(0, 2.46, 0), 0.16, RED, Enum.Material.Neon)
	Build.light(bulb, RED, 8, 1.4)
	-- wind-up key
	ctx.block(CFrame.new(0, 1.1, 0.45), Vector3.new(0.1, 0.1, 0.25), steel, metal)
	ctx.block(CFrame.new(0, 1.1, 0.6), Vector3.new(0.4, 0.3, 0.06), steel, metal)
end

function builders.Rocket(ctx)
	local flat = CFrame.Angles(math.rad(90), 0, 0)
	ctx.cyl(CFrame.new(0, 1.15, 0), 1.3, 0.8, WHITE)
	ctx.cyl(CFrame.new(0, 0.62, 0), 0.14, 0.84, RED)
	ctx.ball(CFrame.new(0, 1.8, 0), 0.8, RED)
	ctx.cyl(CFrame.new(0, 2.2, 0), 0.25, 0.3, RED)
	ctx.ball(CFrame.new(0, 2.36, 0), 0.16, GOLD)
	-- window
	ctx.cyl(CFrame.new(0, 1.35, -0.38) * flat, 0.1, 0.36, GOLD, Enum.Material.Metal)
	ctx.cyl(CFrame.new(0, 1.35, -0.4) * flat, 0.1, 0.24, Color3.fromRGB(60, 130, 230))
	for i = 0, 2 do
		local fin = CFrame.Angles(0, math.rad(30 + i * 120), 0)
		ctx.block(fin * CFrame.new(0.5, 0.6, 0), Vector3.new(0.4, 0.6, 0.1), RED)
		ctx.block(fin * CFrame.new(0.72, 0.3, 0), Vector3.new(0.24, 0.4, 0.12), RED)
	end
	ctx.cyl(CFrame.new(0, 0.38, 0), 0.25, 0.5, Color3.fromRGB(40, 40, 50), Enum.Material.Metal)
	local flame = ctx.ball(CFrame.new(0, 0.26, 0), 0.3, Color3.fromRGB(255, 150, 40), Enum.Material.Neon)
	Build.light(flame, Color3.fromRGB(255, 170, 60), 8, 1.4)
end

function builders.Skates(ctx)
	local steel = Color3.fromRGB(200, 210, 225)
	local sole = Color3.fromRGB(90, 60, 40)
	local function skate(o)
		ctx.block(o * CFrame.new(0, 0.17, 0), Vector3.new(1.4, 0.1, 0.08), steel, Enum.Material.Metal)
		ctx.block(o * CFrame.new(0.74, 0.26, 0) * CFrame.Angles(0, 0, math.rad(40)), Vector3.new(0.28, 0.1, 0.08), steel, Enum.Material.Metal)
		for _, x in ipairs({ -0.4, 0.4 }) do
			ctx.block(o * CFrame.new(x, 0.32, 0), Vector3.new(0.14, 0.2, 0.1), steel, Enum.Material.Metal)
		end
		ctx.block(o * CFrame.new(0.05, 0.47, 0), Vector3.new(1.25, 0.1, 0.42), sole)
		ctx.block(o * CFrame.new(0.1, 0.74, 0), Vector3.new(1.1, 0.44, 0.4), WHITE)
		ctx.block(o * CFrame.new(-0.2, 1.31, 0), Vector3.new(0.5, 0.7, 0.4), WHITE)
		ctx.block(o * CFrame.new(-0.2, 1.7, 0), Vector3.new(0.58, 0.16, 0.48), RED, Enum.Material.Fabric)
		ctx.block(o * CFrame.new(0.07, 1.25, 0), Vector3.new(0.06, 0.6, 0.26), GOLD)
	end
	skate(CFrame.new(-0.08, 0, -0.32))
	skate(CFrame.new(0.08, 0, 0.32) * CFrame.Angles(0, math.rad(10), 0))
end

function builders.Horse(ctx)
	local coat = Color3.fromRGB(200, 150, 100)
	local mane = Color3.fromRGB(110, 70, 40)
	-- curved rockers and legs
	for _, z in ipairs({ -0.22, 0.22 }) do
		ctx.block(CFrame.new(0, 0.16, z), Vector3.new(0.9, 0.1, 0.1), RED, Enum.Material.Wood)
		for _, s in ipairs({ -1, 1 }) do
			ctx.block(CFrame.new(s * 0.767, 0.308, z) * CFrame.Angles(0, 0, math.rad(s * 25)), Vector3.new(0.7, 0.1, 0.1), RED, Enum.Material.Wood)
			ctx.block(CFrame.new(s * 0.42, 0.55, z) * CFrame.Angles(0, 0, math.rad(s * 15)), Vector3.new(0.14, 0.7, 0.14), coat)
		end
	end
	ctx.cyl(CFrame.new(0, 1.05, 0) * CFrame.Angles(0, 0, math.rad(90)), 1.2, 0.6, coat)
	ctx.block(CFrame.new(-0.05, 1.3, 0), Vector3.new(0.5, 0.16, 0.56), RED, Enum.Material.Fabric)
	local neck = CFrame.new(0.45, 1.45, 0) * CFrame.Angles(0, 0, math.rad(-25))
	ctx.block(neck, Vector3.new(0.3, 0.7, 0.3), coat)
	ctx.block(neck * CFrame.new(-0.19, 0.05, 0), Vector3.new(0.1, 0.7, 0.14), mane)
	local head = CFrame.new(0.75, 1.8, 0) * CFrame.Angles(0, 0, math.rad(-25))
	ctx.block(head, Vector3.new(0.55, 0.28, 0.3), coat)
	for _, s in ipairs({ -1, 1 }) do
		ctx.block(head * CFrame.new(-0.2, 0.2, s * 0.1), Vector3.new(0.08, 0.2, 0.08), coat)
		ctx.ball(head * CFrame.new(0.02, 0.05, s * 0.15), 0.08, Color3.fromRGB(30, 20, 20))
	end
	ctx.block(CFrame.new(-0.7, 0.95, 0) * CFrame.Angles(0, 0, math.rad(-20)), Vector3.new(0.12, 0.6, 0.12), mane)
end

function builders.MusicBox(ctx)
	local teal = Color3.fromRGB(40, 130, 150)
	local pink = Color3.fromRGB(255, 150, 190)
	local skin = Color3.fromRGB(255, 220, 190)
	local steel = Color3.fromRGB(190, 190, 200)
	ctx.block(CFrame.new(0, 0.45, 0), Vector3.new(1.3, 0.7, 1.0), teal, Enum.Material.Wood)
	ctx.block(CFrame.new(0, 0.45, 0), Vector3.new(1.34, 0.14, 1.04), GOLD, Enum.Material.Metal)
	-- open lid with a mirror
	local lid = CFrame.new(0, 0.8, 0.5) * CFrame.Angles(math.rad(-75), 0, 0) * CFrame.new(0, 0, 0.5)
	ctx.block(lid, Vector3.new(1.3, 0.1, 1.0), teal, Enum.Material.Wood)
	ctx.block(lid * CFrame.new(0, 0.06, 0), Vector3.new(1.0, 0.05, 0.7), Color3.fromRGB(190, 225, 255), Enum.Material.Glass)
	-- tiny dancer on a turntable
	ctx.cyl(CFrame.new(0, 0.84, -0.05), 0.08, 0.7, GOLD, Enum.Material.Metal)
	ctx.cyl(CFrame.new(0, 1.02, -0.05), 0.28, 0.1, WHITE)
	ctx.cyl(CFrame.new(0, 1.14, -0.05), 0.06, 0.46, pink)
	ctx.cyl(CFrame.new(0, 1.27, -0.05), 0.2, 0.16, pink)
	ctx.block(CFrame.new(0, 1.33, -0.05) * CFrame.Angles(0, 0, math.rad(20)), Vector3.new(0.5, 0.05, 0.05), skin)
	ctx.ball(CFrame.new(0, 1.45, -0.05), 0.2, skin)
	ctx.ball(CFrame.new(0, 1.56, -0.02), 0.1, Color3.fromRGB(110, 70, 40))
	-- crank
	ctx.cyl(CFrame.new(0.72, 0.45, 0) * CFrame.Angles(0, 0, math.rad(90)), 0.16, 0.1, steel, Enum.Material.Metal)
	ctx.block(CFrame.new(0.82, 0.55, 0), Vector3.new(0.06, 0.3, 0.08), steel, Enum.Material.Metal)
	ctx.ball(CFrame.new(0.9, 0.7, 0), 0.16, RED)
end

function builders.Cocoa(ctx)
	local pink = Color3.fromRGB(255, 190, 210)
	ctx.cyl(CFrame.new(0, 0.13, 0), 0.06, 1.7, WHITE)
	ctx.cyl(CFrame.new(0, 0.7, 0), 1.1, 1.2, RED)
	ctx.cyl(CFrame.new(0, 0.7, 0), 0.2, 1.23, WHITE)
	ctx.cyl(CFrame.new(0, 1.25, 0), 0.06, 1.26, WHITE)
	ctx.cyl(CFrame.new(0, 1.24, 0), 0.1, 1.05, Color3.fromRGB(110, 65, 40))
	-- handle
	ctx.block(CFrame.new(0.765, 1.0, 0), Vector3.new(0.39, 0.12, 0.2), RED)
	ctx.block(CFrame.new(0.9, 0.7, 0), Vector3.new(0.12, 0.48, 0.2), RED)
	ctx.block(CFrame.new(0.765, 0.4, 0), Vector3.new(0.39, 0.12, 0.2), RED)
	-- marshmallows
	ctx.block(CFrame.new(-0.2, 1.36, -0.1) * CFrame.Angles(0, math.rad(20), math.rad(10)), Vector3.new(0.3, 0.22, 0.3), WHITE)
	ctx.block(CFrame.new(0.12, 1.36, -0.22) * CFrame.Angles(0, math.rad(-30), math.rad(-8)), Vector3.new(0.28, 0.22, 0.28), pink)
	ctx.block(CFrame.new(-0.05, 1.36, 0.22) * CFrame.Angles(0, math.rad(50), 0), Vector3.new(0.28, 0.22, 0.28), WHITE)
	-- candy cane stirrer
	local cane = CFrame.new(0.3, 1.6, 0.15) * CFrame.Angles(0, 0, math.rad(-15))
	ctx.cyl(cane, 0.9, 0.1, WHITE)
	ctx.cyl(cane * CFrame.new(0, 0.05, 0), 0.12, 0.12, RED)
	ctx.cyl(cane * CFrame.new(0, 0.3, 0), 0.12, 0.12, RED)
	-- steam
	for i, at in ipairs({ CFrame.new(-0.25, 1.85, 0), CFrame.new(-0.12, 2.15, -0.05) }) do
		local puff = ctx.ball(at, 0.26 - i * 0.04, WHITE)
		puff.Transparency = 0.5
	end
end

function builders.Penguin(ctx)
	local navy = Color3.fromRGB(40, 50, 90)
	local orange = Color3.fromRGB(255, 150, 40)
	ctx.ball(CFrame.new(0, 0.75, 0), 1.2, navy)
	ctx.ball(CFrame.new(0, 0.7, -0.2), 0.95, WHITE)
	ctx.ball(CFrame.new(0, 1.6, 0), 0.85, navy)
	ctx.ball(CFrame.new(0, 1.55, -0.2), 0.6, WHITE)
	ctx.block(CFrame.new(0, 1.52, -0.52), Vector3.new(0.2, 0.12, 0.2), orange)
	for _, s in ipairs({ -1, 1 }) do
		ctx.ball(CFrame.new(s * 0.15, 1.68, -0.44), 0.1, Color3.fromRGB(30, 20, 20))
		ctx.block(CFrame.new(s * 0.25, 0.16, -0.35), Vector3.new(0.36, 0.1, 0.5), orange)
		ctx.block(CFrame.new(s * 0.62, 0.85, 0) * CFrame.Angles(0, 0, math.rad(s * 25)), Vector3.new(0.14, 0.7, 0.4), navy)
	end
	-- scarf
	ctx.cyl(CFrame.new(0, 1.22, 0), 0.16, 0.8, RED, Enum.Material.Fabric)
	ctx.block(CFrame.new(0.25, 0.95, -0.56) * CFrame.Angles(math.rad(20), 0, 0), Vector3.new(0.2, 0.5, 0.08), RED, Enum.Material.Fabric)
	-- bobble hat
	ctx.cyl(CFrame.new(0, 1.9, 0), 0.12, 0.75, WHITE, Enum.Material.Fabric)
	ctx.ball(CFrame.new(0, 1.95, 0), 0.6, RED, Enum.Material.Fabric)
	ctx.ball(CFrame.new(0, 2.3, 0), 0.2, WHITE, Enum.Material.Fabric)
end

-- Epic toys.
function builders.Snowman(ctx)
	local coal = Color3.fromRGB(40, 40, 50)
	local glow = Color3.fromRGB(120, 230, 255)
	ctx.ball(CFrame.new(0, 0.65, 0), 1.1, WHITE)
	ctx.ball(CFrame.new(0, 1.35, 0), 0.8, WHITE)
	ctx.ball(CFrame.new(0, 1.9, 0), 0.6, WHITE)
	ctx.cyl(CFrame.new(0, 1.66, 0), 0.12, 0.6, GREEN, Enum.Material.Fabric)
	-- top hat
	ctx.cyl(CFrame.new(0, 2.15, 0), 0.06, 0.7, coal)
	ctx.cyl(CFrame.new(0, 2.36, 0), 0.36, 0.44, coal)
	ctx.cyl(CFrame.new(0, 2.23, 0), 0.08, 0.47, RED)
	-- carrot nose, eyes and twig arms
	ctx.cyl(CFrame.new(0, 1.9, -0.38) * CFrame.Angles(math.rad(90), 0, 0), 0.3, 0.1, Color3.fromRGB(255, 140, 30))
	for _, s in ipairs({ -1, 1 }) do
		ctx.ball(CFrame.new(s * 0.11, 1.98, -0.27), 0.08, coal)
		ctx.cyl(CFrame.new(s * 0.6, 1.5, 0) * CFrame.Angles(0, 0, math.rad(-s * 60)), 0.6, 0.06, Color3.fromRGB(110, 70, 40))
	end
	-- glowing buttons
	ctx.ball(CFrame.new(0, 1.5, -0.38), 0.14, glow, Enum.Material.Neon)
	local button = ctx.ball(CFrame.new(0, 1.3, -0.4), 0.14, glow, Enum.Material.Neon)
	ctx.ball(CFrame.new(0, 0.85, -0.52), 0.14, glow, Enum.Material.Neon)
	Build.light(button, glow, 10, 1.6)
end

function builders.Mittens(ctx)
	local cloth = Enum.Material.Fabric
	local function mitten(s)
		local o = CFrame.new(s * 0.4, 0, 0) * CFrame.Angles(0, 0, math.rad(-s * 4))
		ctx.block(o * CFrame.new(0, 0.38, 0), Vector3.new(0.68, 0.45, 0.42), WHITE, cloth)
		ctx.block(o * CFrame.new(0, 1.0, 0), Vector3.new(0.6, 0.8, 0.35), RED, cloth)
		ctx.cyl(o * CFrame.new(0, 1.4, 0) * CFrame.Angles(math.rad(90), 0, 0), 0.35, 0.6, RED, cloth)
		local thumb = o * CFrame.new(s * 0.36, 0.95, 0) * CFrame.Angles(0, 0, math.rad(-s * 25))
		ctx.block(thumb, Vector3.new(0.2, 0.45, 0.28), RED, cloth)
		ctx.ball(thumb * CFrame.new(0, 0.225, 0), 0.22, RED, cloth)
		-- lucky star
		local star = ctx.block(o * CFrame.new(0, 1.1, -0.19), Vector3.new(0.26, 0.26, 0.06), GOLD, Enum.Material.Neon)
		ctx.block(o * CFrame.new(0, 1.1, -0.19) * CFrame.Angles(0, 0, math.rad(45)), Vector3.new(0.26, 0.26, 0.06), GOLD, Enum.Material.Neon)
		return star
	end
	local star = mitten(-1)
	mitten(1)
	-- the string that keeps the pair together
	ctx.cyl(CFrame.new(0, 0.42, 0) * CFrame.Angles(0, 0, math.rad(90)), 0.3, 0.06, GOLD)
	Build.light(star, GOLD, 10, 1.6)
end

function builders.Dragon(ctx)
	local ice = Color3.fromRGB(170, 220, 255)
	local deep = Color3.fromRGB(90, 160, 230)
	local frost = Color3.fromRGB(235, 248, 255)
	local icy = Enum.Material.Ice
	local body = ctx.ball(CFrame.new(0, 0.75, 0), 1.0, ice, icy)
	for _, x in ipairs({ -0.3, 0.3 }) do
		for _, z in ipairs({ -0.3, 0.3 }) do
			ctx.block(CFrame.new(x, 0.3, z), Vector3.new(0.22, 0.4, 0.22), deep, icy)
		end
	end
	-- neck, head and snout
	ctx.block(CFrame.new(0.45, 1.3, 0) * CFrame.Angles(0, 0, math.rad(-25)), Vector3.new(0.32, 0.8, 0.32), ice, icy)
	ctx.block(CFrame.new(0.68, 1.8, 0), Vector3.new(0.6, 0.36, 0.4), ice, icy)
	ctx.block(CFrame.new(0.94, 1.74, 0), Vector3.new(0.28, 0.22, 0.3), deep, icy)
	for _, s in ipairs({ -1, 1 }) do
		ctx.ball(CFrame.new(0.72, 1.88, s * 0.2), 0.1, Color3.fromRGB(120, 255, 240), Enum.Material.Neon)
		ctx.block(CFrame.new(0.44, 2.08, s * 0.12) * CFrame.Angles(0, 0, math.rad(30)), Vector3.new(0.08, 0.3, 0.08), frost, icy)
		local wing = CFrame.new(-0.1, 1.4, s * 0.6) * CFrame.Angles(math.rad(-s * 35), 0, 0)
		local membrane = ctx.block(wing, Vector3.new(0.7, 0.06, 0.8), frost, icy)
		membrane.Transparency = 0.3
		ctx.block(wing * CFrame.new(0.3, 0.02, 0), Vector3.new(0.1, 0.1, 0.82), deep, icy)
	end
	-- tail
	ctx.ball(CFrame.new(-0.5, 0.5, 0), 0.5, ice, icy)
	ctx.ball(CFrame.new(-0.76, 0.36, 0), 0.36, ice, icy)
	ctx.ball(CFrame.new(-0.94, 0.3, 0), 0.24, deep, icy)
	-- back spikes
	ctx.block(CFrame.new(-0.22, 1.2, 0) * CFrame.Angles(0, 0, math.rad(45)), Vector3.new(0.2, 0.2, 0.08), frost, icy)
	ctx.block(CFrame.new(0.03, 1.25, 0) * CFrame.Angles(0, 0, math.rad(45)), Vector3.new(0.2, 0.2, 0.08), frost, icy)
	Build.light(body, ice, 9, 1.4)
end

-- Legendary toys.
function builders.Nutcracker(ctx)
	local skin = Color3.fromRGB(255, 220, 190)
	local dark = Color3.fromRGB(30, 20, 20)
	local metal = Enum.Material.Metal
	ctx.block(CFrame.new(0, 1.1, 0), Vector3.new(0.6, 0.65, 0.4), GOLD, metal)
	ctx.block(CFrame.new(0, 0.84, 0), Vector3.new(0.64, 0.1, 0.44), dark)
	ctx.block(CFrame.new(0, 1.655, 0), Vector3.new(0.46, 0.46, 0.4), skin)
	ctx.block(CFrame.new(0, 1.53, -0.2), Vector3.new(0.26, 0.1, 0.06), WHITE)
	-- tall hat
	ctx.cyl(CFrame.new(0, 2.1, 0), 0.44, 0.48, GOLD, metal)
	ctx.cyl(CFrame.new(0, 1.92, 0), 0.08, 0.54, RED)
	local plume = ctx.ball(CFrame.new(0, 2.39, 0), 0.18, RED, Enum.Material.Neon)
	for i = 0, 1 do
		ctx.ball(CFrame.new(0, 1.0 + i * 0.2, -0.21), 0.09, RED)
	end
	for _, s in ipairs({ -1, 1 }) do
		ctx.block(CFrame.new(s * 0.15, 0.44, 0), Vector3.new(0.22, 0.68, 0.26), WHITE)
		ctx.block(CFrame.new(s * 0.15, 0.19, -0.03), Vector3.new(0.24, 0.18, 0.34), dark)
		ctx.block(CFrame.new(s * 0.4, 1.1, 0), Vector3.new(0.18, 0.6, 0.22), GOLD, metal)
		ctx.ball(CFrame.new(s * 0.4, 0.76, 0), 0.2, skin)
		ctx.block(CFrame.new(s * 0.4, 1.43, 0), Vector3.new(0.26, 0.08, 0.3), RED)
		ctx.ball(CFrame.new(s * 0.11, 1.73, -0.2), 0.08, dark)
	end
	Build.light(plume, GOLD, 12, 1.8)
end

function builders.Bell(ctx)
	local dark = Color3.fromRGB(60, 40, 20)
	local metal = Enum.Material.Metal
	local cloth = Enum.Material.Fabric
	local bell = ctx.ball(CFrame.new(0, 0.85, 0), 1.4, GOLD, metal)
	ctx.cyl(CFrame.new(0, 0.85, 0), 0.1, 1.44, Color3.fromRGB(255, 230, 140), metal)
	ctx.cyl(CFrame.new(0, 0.55, 0), 0.06, 1.3, dark)
	ctx.cyl(CFrame.new(0, 1.6, 0), 0.16, 0.3, GOLD, metal)
	-- red ribbon and bow
	ctx.ball(CFrame.new(0, 1.78, 0), 0.26, RED, cloth)
	ctx.block(CFrame.new(0, 2.15, 0), Vector3.new(0.14, 0.6, 0.06), RED, cloth)
	for _, s in ipairs({ -1, 1 }) do
		ctx.ball(CFrame.new(s * 0.3, 0.55, -0.54), 0.16, dark)
		ctx.block(CFrame.new(s * 0.3, 1.84, 0) * CFrame.Angles(0, 0, math.rad(s * 20)), Vector3.new(0.5, 0.28, 0.12), RED, cloth)
		-- holly leaf and berry
		ctx.block(CFrame.new(s * 0.3, 1.47, -0.18) * CFrame.Angles(0, math.rad(-s * 20), math.rad(-s * 25)), Vector3.new(0.45, 0.06, 0.22), GREEN)
		ctx.ball(CFrame.new(s * 0.1, 1.44, -0.32), 0.14, RED)
	end
	ctx.ball(CFrame.new(0, 1.5, -0.26), 0.14, RED)
	Build.light(bell, GOLD, 12, 1.8)
end

function builders.Lantern(ctx)
	local iron = Color3.fromRGB(50, 50, 65)
	local aurora = Color3.fromRGB(90, 255, 170)
	local violet = Color3.fromRGB(180, 110, 255)
	local metal = Enum.Material.Metal
	ctx.cyl(CFrame.new(0, 0.2, 0), 0.2, 1.0, iron, metal)
	ctx.cyl(CFrame.new(0, 0.35, 0), 0.1, 0.84, GOLD, metal)
	-- the aurora inside
	local core = ctx.ball(CFrame.new(0, 0.8, 0), 0.4, aurora, Enum.Material.Neon)
	ctx.ball(CFrame.new(0.08, 1.12, 0.05), 0.34, violet, Enum.Material.Neon)
	ctx.ball(CFrame.new(-0.08, 1.38, -0.04), 0.26, aurora, Enum.Material.Neon)
	ctx.ball(CFrame.new(0.04, 1.56, 0.02), 0.16, violet, Enum.Material.Neon)
	local glass = ctx.cyl(CFrame.new(0, 1.05, 0), 1.3, 0.8, Color3.fromRGB(200, 240, 255), Enum.Material.Glass)
	glass.Transparency = 0.6
	for _, x in ipairs({ -0.3, 0.3 }) do
		for _, z in ipairs({ -0.3, 0.3 }) do
			ctx.block(CFrame.new(x, 1.05, z), Vector3.new(0.07, 1.3, 0.07), iron, metal)
		end
	end
	-- roof and carrying ring
	ctx.cyl(CFrame.new(0, 1.76, 0), 0.12, 1.0, iron, metal)
	ctx.cyl(CFrame.new(0, 1.92, 0), 0.2, 0.7, iron, metal)
	ctx.cyl(CFrame.new(0, 2.08, 0), 0.14, 0.4, GOLD, metal)
	ctx.cyl(CFrame.new(0, 2.32, 0) * CFrame.Angles(math.rad(90), 0, 0), 0.06, 0.4, GOLD, metal)
	Build.light(core, aurora, 14, 2)
end

-- Mythic toy.
function builders.Sack(ctx)
	local fur = Color3.fromRGB(176, 120, 70)
	local cloth = Enum.Material.Fabric
	ctx.ball(CFrame.new(0, 0.9, 0), 1.6, RED, cloth)
	ctx.ball(CFrame.new(-0.4, 0.62, 0), 1.0, RED, cloth)
	ctx.ball(CFrame.new(0.4, 0.62, 0), 1.0, RED, cloth)
	ctx.ball(CFrame.new(0, 0.6, -0.35), 0.9, RED, cloth)
	ctx.cyl(CFrame.new(0, 1.65, 0), 0.3, 0.8, RED, cloth)
	ctx.cyl(CFrame.new(0, 1.84, 0), 0.16, 1.0, WHITE, cloth)
	-- gold rope
	ctx.cyl(CFrame.new(0, 1.66, 0), 0.1, 0.9, GOLD)
	ctx.ball(CFrame.new(0, 1.66, -0.46), 0.2, GOLD)
	-- teddy peeking out
	ctx.ball(CFrame.new(-0.24, 2.08, -0.05), 0.44, fur)
	ctx.ball(CFrame.new(-0.24, 2.04, -0.26), 0.18, Color3.fromRGB(232, 200, 160))
	for _, s in ipairs({ -1, 1 }) do
		ctx.ball(CFrame.new(s * 0.14, 1.48, -0.53), 0.16, GOLD)
		ctx.ball(CFrame.new(-0.24 + s * 0.16, 2.28, -0.05), 0.16, fur)
	end
	-- wrapped present
	local gift = CFrame.new(0.25, 2.06, 0) * CFrame.Angles(0, math.rad(20), math.rad(-12))
	ctx.block(gift, Vector3.new(0.4, 0.4, 0.4), GREEN)
	ctx.block(gift, Vector3.new(0.1, 0.42, 0.42), GOLD)
	-- candy cane
	local cane = CFrame.new(0.02, 2.15, -0.3) * CFrame.Angles(0, 0, math.rad(10))
	ctx.cyl(cane, 0.6, 0.08, WHITE)
	ctx.cyl(cane * CFrame.new(0, 0.05, 0), 0.08, 0.1, RED)
	ctx.cyl(cane * CFrame.new(0, 0.22, 0), 0.08, 0.1, RED)
	-- glowing star
	local star = CFrame.new(0.02, 2.35, 0.2)
	local a = ctx.block(star, Vector3.new(0.34, 0.34, 0.12), GOLD, Enum.Material.Neon)
	ctx.block(star * CFrame.Angles(0, 0, math.rad(45)), Vector3.new(0.34, 0.34, 0.12), GOLD, Enum.Material.Neon)
	Build.light(a, GOLD, 14, 2.2)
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
