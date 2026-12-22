--[[
	Reindeer Run - the figure of an AI racer, built from plain parts.

	A small winter character about as tall as a player. Each of the five has an
	outfit of its own (Config.RIVAL_ROSTER, `look.outfit`): a different hat, coat
	length, scarf and boots, so they can be told apart by their outline as well
	as by their colour. Each keeps one signature colour (`look.sign`), which is
	also the edge of its name tag. Every one wears a white race bib that says
	"AI" on its chest and on its back. All original geometry.

	Structure (like the reindeer, see ReindeerModel):
	  Root (anchored, invisible, on the ground, faces -Z)
	   └ BodyJoint (Motor6D) ─ Torso
	        ├ NeckJoint (Motor6D) ─ Head + face + hat
	        ├ ArmL / ArmR (Motor6D, pivot at the shoulder)
	        ├ LegL / LegR (Motor6D, pivot at the hip)
	        └ Sway (Motor6D, on the torso or the head; not every outfit has one):
	          a scarf end, the tip of a hat or a tuft of hair that trails behind

	The server only ever moves Root (server/Main, from where server/Rivals says
	the racer is). The client smooths that movement and swings the arms and legs
	(client/RivalAnimator) from the "Mode", "Cast" and "Joy" attributes and from
	how fast the figure is really moving. No
	part of it is solid: an AI racer can never block, push or trap anybody.
]]

local CollectionService = game:GetService("CollectionService")

local Build = require(game:GetService("ReplicatedStorage"):WaitForChild("ReindeerRun"):WaitForChild("Build"))

local RivalModel = {}

RivalModel.TAG = "ReindeerRunRival"

local GOLD = Build.rgb(255, 215, 80)
local INK = Build.rgb(24, 34, 58)
local FABRIC = Enum.Material.Fabric
local BALL = Enum.PartType.Ball

local function motor(name, part0, part1, pivot)
	local joint = Instance.new("Motor6D")
	joint.Name = name
	joint.Part0 = part0
	joint.Part1 = part1
	joint.C0 = part0.CFrame:ToObjectSpace(pivot)
	joint.C1 = part1.CFrame:ToObjectSpace(pivot)
	joint.Parent = part0
	return joint
end

-- The five outfits. Each gets a table of helpers:
--   kit.onTorso / kit.onHead / kit.onArms / kit.onLegs (name, offset or position, size, color, material, shape)
--   kit.sway(holder, part, pivot, dir)  a piece that trails behind (dir 1: it stands up, -1: it hangs down)
-- and returns how far the front and the back of its coat stand out (for the race bibs).
local OUTFITS = {}

-- A skater: bobble hat, a short jacket and a long scarf that streams out behind.
function OUTFITS.skater(kit, c)
	kit.onTorso("Hem", CFrame.new(0, 2.12, 0), Vector3.new(2.12, 0.3, 1.32), c.trim, FABRIC)
	kit.onTorso("Zip", CFrame.new(0, 3.75, -0.62), Vector3.new(0.16, 0.5, 0.06), c.trim)
	kit.onTorso("Scarf", CFrame.new(0, 4.03, 0), Vector3.new(1.74, 0.42, 1.54), c.trim, FABRIC)
	kit.onTorso("ScarfBand", CFrame.new(0, 4.03, 0), Vector3.new(1.78, 0.14, 1.58), c.coat, FABRIC)
	local tail = kit.onTorso("ScarfTail", CFrame.new(0.5, 3.3, 0.74), Vector3.new(0.5, 1.5, 0.16), c.trim, FABRIC, nil, true)
	kit.weld(tail, kit.piece("ScarfTip", CFrame.new(0.5, 2.62, 0.74), Vector3.new(0.54, 0.24, 0.2), c.coat, FABRIC))
	kit.sway(kit.torso, tail, CFrame.new(0.5, 4.0, 0.72), -1)
	kit.onHead("HatBrim", CFrame.new(0, 0.66, 0), Vector3.new(1.62, 0.36, 1.52), c.trim, FABRIC)
	kit.onHead("Hat", CFrame.new(0, 1.08, 0), Vector3.new(1.46, 0.6, 1.36), c.coat, FABRIC)
	kit.onHead("HatPom", CFrame.new(0, 1.62, 0), Vector3.new(0.7, 0.7, 0.7), c.trim, FABRIC, BALL)
	kit.onLegs("Cuff", 0.72, Vector3.new(1.0, 0.3, 1.04), c.trim, FABRIC)
	return 0.6, 0.6
end

-- An elf: a floppy pointed hat with a bell, pointed ears, a belted tunic and bells on its toes.
function OUTFITS.elf(kit, c)
	kit.onTorso("Tunic", CFrame.new(0, 1.92, 0), Vector3.new(2.3, 0.56, 1.5), c.coat, FABRIC)
	kit.onTorso("Belt", CFrame.new(0, 2.4, 0), Vector3.new(2.08, 0.3, 1.28), INK, Enum.Material.SmoothPlastic)
	kit.onTorso("Buckle", CFrame.new(0, 2.4, -0.64), Vector3.new(0.44, 0.4, 0.08), c.trim, Enum.Material.Metal)
	kit.onTorso("Collar", CFrame.new(0, 3.98, -0.3) * CFrame.Angles(0, math.rad(45), 0), Vector3.new(1.3, 0.2, 1.3), c.trim, FABRIC)
	kit.onHead("HatBrim", CFrame.new(0, 0.72, 0), Vector3.new(1.62, 0.34, 1.52), c.trim, FABRIC)
	kit.onHead("Hat", CFrame.new(0, 1.2, 0.05) * CFrame.Angles(math.rad(-8), 0, 0), Vector3.new(1.2, 0.8, 1.1), c.coat, FABRIC)
	local tip = kit.onHead("HatTip", CFrame.new(0, 1.75, 0.3) * CFrame.Angles(math.rad(-35), 0, 0), Vector3.new(0.7, 0.8, 0.65), c.coat, FABRIC, nil, true)
	kit.weld(tip, kit.pieceOnHead("HatEnd", CFrame.new(0, 2.05, 0.75) * CFrame.Angles(math.rad(-70), 0, 0), Vector3.new(0.4, 0.6, 0.4), c.coat, FABRIC))
	kit.weld(tip, kit.pieceOnHead("HatBell", CFrame.new(0, 1.95, 1.1), Vector3.new(0.4, 0.4, 0.4), GOLD, Enum.Material.Metal, BALL))
	kit.sway(kit.head, tip, CFrame.new(0, 4.85 + 1.45, 0.1), 1)
	for _, side in ipairs({ -1, 1 }) do
		kit.onHead("Ear", CFrame.new(side * 0.85, 0.1, 0.05) * CFrame.Angles(0, 0, math.rad(-side * 30)), Vector3.new(0.22, 0.6, 0.4), c.skin)
	end
	kit.onLegs("ToeBell", 0.36, Vector3.new(0.34, 0.34, 0.34), GOLD, Enum.Material.Metal, BALL, -0.78)
	return 0.6, 0.6
end

-- A sledge racer: a trapper hat with ear flaps and goggles, a long parka with
-- a high collar and broad shoulders, and heavy boots.
function OUTFITS.racer(kit, c)
	kit.onTorso("Parka", CFrame.new(0, 1.72, 0), Vector3.new(2.2, 1.0, 1.4), c.coat, FABRIC)
	kit.onTorso("ParkaHem", CFrame.new(0, 1.24, 0), Vector3.new(2.26, 0.2, 1.46), c.trim, FABRIC)
	kit.onTorso("Collar", CFrame.new(0, 4.08, 0.1), Vector3.new(1.8, 0.5, 1.5), c.trim, FABRIC)
	kit.onArms("Shoulder", 3.86, Vector3.new(0.96, 0.44, 1.04), c.trim, FABRIC)
	kit.onHead("Hat", CFrame.new(0, 0.82, 0), Vector3.new(1.66, 0.7, 1.56), c.coat, FABRIC)
	kit.onHead("HatFur", CFrame.new(0, 0.6, -0.72), Vector3.new(1.5, 0.45, 0.2), c.trim, FABRIC)
	for _, side in ipairs({ -1, 1 }) do
		kit.onHead("Flap", CFrame.new(side * 0.82, 0.05, 0.05), Vector3.new(0.2, 1.1, 1.0), c.trim, FABRIC)
	end
	kit.onHead("Goggles", CFrame.new(0, 0.95, -0.76), Vector3.new(1.2, 0.3, 0.12), Build.rgb(250, 190, 60), Enum.Material.Glass)
	kit.onLegs("Sole", 0.1, Vector3.new(1.04, 0.22, 1.34), INK, nil, nil, -0.12)
	return 0.6, 0.6
end

-- A candy cane: a tall striped stocking cap, and stripes all the way down.
function OUTFITS.candy(kit, c)
	kit.onTorso("Stripe", CFrame.new(0, 3.5, 0), Vector3.new(2.06, 0.34, 1.26), c.trim, FABRIC)
	kit.onTorso("Stripe", CFrame.new(0, 2.3, 0), Vector3.new(2.06, 0.34, 1.26), c.trim, FABRIC)
	kit.onArms("ArmStripe", 3.3, Vector3.new(0.76, 0.3, 0.86), c.trim, FABRIC)
	kit.onLegs("LegStripe", 1.5, Vector3.new(0.92, 0.3, 0.96), c.trim, FABRIC)
	kit.onHead("HatBand", CFrame.new(0, 0.82, 0), Vector3.new(1.6, 0.37, 1.5), c.trim, FABRIC)
	kit.onHead("HatBand", CFrame.new(0, 1.18, 0.04), Vector3.new(1.36, 0.37, 1.28), c.coat, FABRIC)
	local top = kit.onHead("HatBand", CFrame.new(0, 1.54, 0.08), Vector3.new(1.12, 0.37, 1.06), c.trim, FABRIC, nil, true)
	kit.weld(top, kit.pieceOnHead("HatBand", CFrame.new(0, 1.9, 0.12), Vector3.new(0.88, 0.37, 0.84), c.coat, FABRIC))
	kit.weld(top, kit.pieceOnHead("HatPom", CFrame.new(0, 2.3, 0.14), Vector3.new(0.62, 0.62, 0.62), c.trim, FABRIC, BALL))
	kit.sway(kit.head, top, CFrame.new(0, 4.85 + 1.36, 0.06), 1)
	return 0.6, 0.6
end

-- A snowball: earmuffs and a tuft of snowy hair over a round quilted coat with
-- a fluffy collar, and fluffy boots.
function OUTFITS.puffer(kit, c)
	for i, y in ipairs({ 2.34, 3.0, 3.66 }) do
		kit.onTorso("Quilt", CFrame.new(0, y, 0), Vector3.new(i == 2 and 2.42 or 2.26, 0.6, i == 2 and 1.66 or 1.5), c.coat, FABRIC)
	end
	kit.onTorso("Collar", CFrame.new(0, 4.06, 0), Vector3.new(1.9, 0.44, 1.7), c.trim, FABRIC)
	kit.onArms("Puff", 3.2, Vector3.new(0.9, 0.9, 1.0), c.coat, FABRIC)
	local snowy = Build.rgb(240, 244, 250)
	kit.onHead("Hair", CFrame.new(0, 0.76, 0.05), Vector3.new(1.56, 0.32, 1.46), snowy, FABRIC)
	local tuft = kit.onHead("Tuft", CFrame.new(0, 1.0, -0.3), Vector3.new(0.6, 0.5, 0.6), snowy, FABRIC, BALL, true)
	kit.sway(kit.head, tuft, CFrame.new(0, 4.85 + 0.8, -0.3), 1)
	kit.onHead("Band", CFrame.new(0, 0.86, 0.1), Vector3.new(1.8, 0.16, 0.24), c.dark)
	for _, side in ipairs({ -1, 1 }) do
		kit.onHead("Muff", CFrame.new(side * 0.86, 0.05, 0.05), Vector3.new(0.75, 0.75, 0.75), c.trim, FABRIC, BALL)
	end
	kit.onLegs("Fluff", 0.68, Vector3.new(1.06, 0.34, 1.1), c.trim, FABRIC)
	return 0.83, 0.83
end

RivalModel.OUTFITS = { "skater", "elf", "racer", "candy", "puffer" }
local OLD_HATS = { bobble = "skater", elf = "elf", flaps = "racer", stripe = "candy", earmuffs = "puffer" }

-- A white race bib with "AI" on it, edged in the racer's own colour.
local function bib(kit, name, at, size, face, sign)
	local plate = kit.onTorso(name, at, size, Build.rgb(250, 250, 252))
	local label = Build.signFace(plate, face, "AI", { color = INK, pixelsPerStud = 50, font = Enum.Font.GothamBlack })
	local edge = Instance.new("Frame")
	edge.Name = "Edge"
	edge.Size = UDim2.new(1, -6, 1, -6)
	edge.Position = UDim2.fromOffset(3, 3)
	edge.BackgroundTransparency = 1
	local stroke = Instance.new("UIStroke")
	stroke.Color = sign
	stroke.Thickness = 3
	stroke.Parent = edge
	edge.Parent = label.Parent
	return plate
end

-- parent: where to put the model; entry: one line of Config.RIVAL_ROSTER;
-- at: ground CFrame (faces -Z)
function RivalModel.build(parent, entry, at)
	local look = entry.look or {}
	local coat = Build.fromTriple(look.coat or { 96, 170, 235 })
	local trim = Build.fromTriple(look.trim or { 255, 255, 255 })
	local skin = Build.fromTriple(look.skin or { 236, 200, 170 })
	local sign = Build.fromTriple(look.sign or look.coat or { 96, 170, 235 })
	local dark = coat:Lerp(Color3.new(0, 0, 0), 0.5)
	local legs = look.legs and Build.fromTriple(look.legs) or dark
	local boots = look.boots and Build.fromTriple(look.boots) or Build.rgb(60, 44, 36)
	local mitts = look.mitts and Build.fromTriple(look.mitts) or trim
	local hair = look.hair and Build.fromTriple(look.hair) or Build.rgb(104, 72, 48)
	local outfit = look.outfit or OLD_HATS[look.hat or ""] or "skater"
	if not OUTFITS[outfit] then
		outfit = "skater"
	end

	local model = Instance.new("Model")
	model.Name = "Rival_" .. entry.key

	local function piece(pieceName, cf, size, color, material, shape)
		return Build.ghost(model, {
			Name = pieceName,
			Anchored = false,
			Massless = true,
			Size = size,
			CFrame = cf,
			Color = color,
			Material = material or Enum.Material.SmoothPlastic,
			Shape = shape or Enum.PartType.Block,
			CastShadow = true,
		})
	end

	local root = Build.ghost(model, {
		Name = "Root",
		Size = Vector3.new(2, 0.2, 2),
		CFrame = CFrame.new(0, 0.1, 0),
		Transparency = 1,
		Anchored = true,
	})
	model.PrimaryPart = root

	-- Torso, head and face: the same for all five
	local torso = piece("Torso", CFrame.new(0, 3.0, 0), Vector3.new(2.0, 2.0, 1.2), coat, FABRIC)
	motor("BodyJoint", root, torso, CFrame.new(0, 3.0, 0))
	local head = piece("Head", CFrame.new(0, 4.85, 0), Vector3.new(1.5, 1.4, 1.4), skin)
	motor("NeckJoint", torso, head, CFrame.new(0, 4.1, 0))
	local headAt = CFrame.new(0, 4.85, 0)

	-- Arms and legs (pivots at the shoulder and the hip, so the client can swing them)
	local arms, legParts = {}, {}
	for _, info in ipairs({ { "ArmL", -1 }, { "ArmR", 1 } }) do
		local x = info[2] * 1.36
		local arm = piece(info[1], CFrame.new(x, 3.05, 0), Vector3.new(0.7, 1.9, 0.8), coat, FABRIC)
		motor(info[1], torso, arm, CFrame.new(x, 3.8, 0))
		Build.weld(arm, piece("Mitten", CFrame.new(x, 1.95, 0), Vector3.new(0.78, 0.6, 0.86), mitts, FABRIC))
		table.insert(arms, { part = arm, x = x })
	end
	for _, info in ipairs({ { "LegL", -1 }, { "LegR", 1 } }) do
		local x = info[2] * 0.52
		local leg = piece(info[1], CFrame.new(x, 1.25, 0), Vector3.new(0.86, 1.7, 0.9), legs, FABRIC)
		motor(info[1], torso, leg, CFrame.new(x, 2.0, 0))
		Build.weld(leg, piece("Boot", CFrame.new(x, 0.3, -0.12), Vector3.new(0.92, 0.6, 1.2), boots))
		table.insert(legParts, { part = leg, x = x })
	end

	-- (loose = true: the caller joins the piece on with a Sway joint instead of a weld)
	local kit = { torso = torso, head = head, piece = piece, weld = Build.weld }
	function kit.onTorso(pieceName, cf, size, color, material, shape, loose)
		local p = piece(pieceName, cf, size, color, material, shape)
		if not loose then
			Build.weld(torso, p)
		end
		return p
	end
	function kit.pieceOnHead(pieceName, offset, size, color, material, shape)
		return piece(pieceName, headAt * offset, size, color, material, shape)
	end
	function kit.onHead(pieceName, offset, size, color, material, shape, loose)
		local p = piece(pieceName, headAt * offset, size, color, material, shape)
		if not loose then
			Build.weld(head, p)
		end
		return p
	end
	-- the same piece on both arms (at height y), or on both legs (z: how far forward)
	function kit.onArms(pieceName, y, size, color, material, shape)
		for _, arm in ipairs(arms) do
			Build.weld(arm.part, piece(pieceName, CFrame.new(arm.x, y, 0), size, color, material, shape))
		end
	end
	function kit.onLegs(pieceName, y, size, color, material, shape, z)
		for _, leg in ipairs(legParts) do
			Build.weld(leg.part, piece(pieceName, CFrame.new(leg.x, y, z or 0), size, color, material, shape))
		end
	end
	function kit.sway(holder, part, pivot, dir)
		local joint = motor("Sway", holder, part, pivot)
		joint:SetAttribute("Dir", dir)
		return joint
	end

	for _, side in ipairs({ -1, 1 }) do
		kit.onHead("Eye", CFrame.new(side * 0.33, 0.12, -0.71), Vector3.new(0.24, 0.34, 0.06), Build.rgb(28, 24, 30))
		kit.onHead("EyeShine", CFrame.new(side * 0.37, 0.2, -0.745), Vector3.new(0.08, 0.1, 0.03), Color3.new(1, 1, 1))
		kit.onHead("Cheek", CFrame.new(side * 0.5, -0.2, -0.705), Vector3.new(0.3, 0.2, 0.04), Build.rgb(246, 150, 150))
	end
	-- (hair down the back of the head, so that it is not bare from behind)
	kit.onHead("HairBack", CFrame.new(0, 0.12, 0.71), Vector3.new(1.52, 1.16, 0.14), hair, FABRIC)
	kit.onHead("Smile", CFrame.new(0, -0.32, -0.71), Vector3.new(0.5, 0.1, 0.05), Build.rgb(120, 50, 50))
	-- (a small nose in the colour of its face: no AI racer has a red or a glowing nose)
	kit.onHead("Nose", CFrame.new(0, -0.05, -0.76), Vector3.new(0.22, 0.22, 0.22), skin:Lerp(Color3.new(0, 0, 0), 0.12), nil, BALL)

	local front, back = OUTFITS[outfit](kit, { coat = coat, trim = trim, skin = skin, dark = dark, sign = sign })

	-- "AI" on its chest and on its back, so nobody takes it for a person
	bib(kit, "Bib", CFrame.new(0, 3.12, -(front + 0.035)), Vector3.new(1.16, 0.86, 0.06), Enum.NormalId.Front, sign)
	bib(kit, "Badge", CFrame.new(0, 3.1, back + 0.035), Vector3.new(1.4, 1.04, 0.06), Enum.NormalId.Back, sign)

	model:SetAttribute("Mode", "idle")
	model:SetAttribute("RivalName", entry.name)
	model:SetAttribute("AI", true)
	model:SetAttribute("Outfit", outfit)
	model:SetAttribute("Sign", sign)
	-- with instance streaming the figure arrives on a player's device whole, or not at all
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model.Parent = parent
	root.CFrame = at * CFrame.new(0, 0.1, 0)
	CollectionService:AddTag(model, RivalModel.TAG)

	-- the name tag: like a player's, with "AI racer" underneath. It hangs over the
	-- body (which each device moves smoothly). Each device draws it (a plate edged
	-- in the racer's colour, the name on one line, "AI racer" under it), hides the
	-- tags of racers that are behind a wall or far away, and keeps tags from
	-- covering each other (client/NameTags).
	local label, gui = Build.billboard(root, entry.name, { name = "ReindeerRunTag", height = 5.3, size = UDim2.fromOffset(190, 62), maxDistance = 150, alwaysOnTop = true, richText = true })
	gui.Adornee = torso
	gui:SetAttribute("Edge", sign)
	gui:SetAttribute("AI", true)
	-- (the tallest hat is 2.5 studs over the head: the tag hangs clear of it, and of a carried present)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 5.6, 0)
	CollectionService:AddTag(gui, "ReindeerRunNameTag")

	return { model = model, root = root, torso = torso, label = label, coat = coat, sign = sign, outfit = outfit }
end

return RivalModel
