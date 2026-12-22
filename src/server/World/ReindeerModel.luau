--[[
	Reindeer Run - builds a recognisable four-legged reindeer from plain parts.

	Structure (all original geometry):
	  Root (anchored, invisible, on the ground, faces -Z)
	   └ BodyJoint (Motor6D) ─ Body
	        ├ LegFL / LegFR / LegBL / LegBR (Motor6D, pivot at the hip)
	        ├ NeckJoint (Motor6D, pivot at the shoulders) ─ Neck + head, antlers, nose ...
	        └ welded details (tail, blanket, chest fluff)

	The server only ever moves Root. The client animates the Motor6D joints
	(client/DeerAnimator) from the model's "Mode" attribute, so animation is
	smooth and costs the server nothing. If the client script is missing the
	reindeer still works; it just stands stiffly.
]]

local CollectionService = game:GetService("CollectionService")

local Build = require(game:GetService("ReplicatedStorage"):WaitForChild("ReindeerRun"):WaitForChild("Build"))

local ReindeerModel = {}

ReindeerModel.TAG = "ReindeerRunDeer"

local LOOKS = {
	Comet = { coat = { 176, 128, 86 }, accent = { 250, 220, 90 }, nose = { 60, 40, 34 } },
	Cupid = { coat = { 196, 140, 110 }, accent = { 255, 120, 170 }, nose = { 255, 130, 170 } },
	Donner = { coat = { 122, 84, 58 }, accent = { 120, 130, 160 }, nose = { 50, 36, 30 }, big = true },
	Vixen = { coat = { 176, 96, 60 }, accent = { 130, 90, 200 }, nose = { 50, 36, 30 } },
	-- Beacon is this game's own reindeer, the legendary ninth: bigger than the rest,
	-- frost-white, a midnight-blue cape with gold trim, a gold star on his brow, and
	-- antlers that glow like the northern lights. His nose is dark, like any reindeer's.
	Beacon = { coat = { 226, 232, 246 }, accent = { 36, 48, 110 }, nose = { 44, 44, 60 }, antler = { 130, 235, 255 }, glowAntlers = true, boss = true },
	Blitzen = { coat = { 112, 100, 110 }, accent = { 90, 200, 255 }, nose = { 40, 40, 60 } },
	Dancer = { coat = { 214, 170, 120 }, accent = { 255, 150, 220 }, nose = { 70, 46, 40 } },
	Dasher = { coat = { 160, 112, 74 }, accent = { 60, 200, 120 }, nose = { 50, 36, 30 } },
	Prancer = { coat = { 200, 160, 124 }, accent = { 255, 170, 60 }, nose = { 60, 40, 34 } },
}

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

-- parent: where to put the model; name: reindeer name; at: ground CFrame (faces -Z)
function ReindeerModel.build(parent, name, at)
	local look = LOOKS[name] or LOOKS.Comet
	local coat = Build.fromTriple(look.coat)
	local dark = coat:Lerp(Color3.new(0, 0, 0), 0.45)
	local pale = coat:Lerp(Color3.new(1, 1, 1), 0.55)
	local accent = Build.fromTriple(look.accent)
	local antlerColor = Build.rgb(226, 204, 160)
	local scale = look.boss and 1.3 or (look.big and 1.12 or 1)

	local model = Instance.new("Model")
	model.Name = name

	local function piece(pieceName, cf, size, color, material, shape)
		return Build.ghost(model, {
			Name = pieceName,
			Anchored = false,
			Massless = true,
			Size = size * scale,
			CFrame = CFrame.new(cf.Position * scale) * cf.Rotation,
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

	-- Body
	local body = piece("Body", CFrame.new(0, 3.7, 0), Vector3.new(2.4, 2.2, 4.8), coat)
	motor("BodyJoint", root, body, CFrame.new(0, 3.7 * scale, 0))
	Build.weld(body, piece("Belly", CFrame.new(0, 2.75, 0.1), Vector3.new(2.0, 0.5, 4.0), pale))
	Build.weld(body, piece("Chest", CFrame.new(0, 3.45, -2.3), Vector3.new(2.0, 1.6, 0.6), pale))
	Build.weld(body, piece("Rump", CFrame.new(0, 3.9, 2.35), Vector3.new(1.8, 1.4, 0.4), pale))
	Build.weld(body, piece("Tail", CFrame.new(0, 4.5, 2.6) * CFrame.Angles(math.rad(35), 0, 0), Vector3.new(0.7, 0.9, 0.5), Color3.new(1, 1, 1)))
	Build.weld(body, piece("Blanket", CFrame.new(0, 4.82, 0.2), Vector3.new(2.5, 0.2, 2.4), accent, Enum.Material.Fabric))
	Build.weld(body, piece("BlanketTrim", CFrame.new(0, 4.3, 0.2), Vector3.new(2.52, 0.9, 0.5), Color3.fromRGB(255, 240, 200), Enum.Material.Fabric))

	-- Legs (pivot at the hip so the client can swing them)
	local legs = {
		{ "LegFL", -0.8, -1.7 },
		{ "LegFR", 0.8, -1.7 },
		{ "LegBL", -0.8, 1.7 },
		{ "LegBR", 0.8, 1.7 },
	}
	for _, info in ipairs(legs) do
		local leg = piece(info[1], CFrame.new(info[2], 1.55, info[3]), Vector3.new(0.6, 2.5, 0.6), coat)
		motor(info[1], body, leg, CFrame.new(info[2] * scale, 2.8 * scale, info[3] * scale))
		Build.weld(leg, piece("Hoof", CFrame.new(info[2], 0.25, info[3]), Vector3.new(0.7, 0.5, 0.75), dark))
	end

	-- Neck and head (everything here follows the neck joint)
	local neckPivot = CFrame.new(0, 4.3, -2.0)
	local neckFrame = neckPivot * CFrame.Angles(math.rad(-28), 0, 0)
	local neck = piece("Neck", neckFrame * CFrame.new(0, 1.1, 0), Vector3.new(1.2, 2.6, 1.3), coat)
	motor("NeckJoint", body, neck, CFrame.new(neckPivot.Position * scale))
	local headPos = (neckFrame * CFrame.new(0, 2.5, 0)).Position
	local head = CFrame.new(headPos)
	local function headPiece(pieceName, offset, size, color, material, shape)
		local p = piece(pieceName, head * offset, size, color, material, shape)
		Build.weld(neck, p)
		return p
	end
	local collar = piece("Collar", neckFrame * CFrame.new(0, 0.55, 0), Vector3.new(1.45, 0.4, 1.55), accent, Enum.Material.Fabric)
	Build.weld(neck, collar)
	local bell = piece("Bell", neckFrame * CFrame.new(0, 0.35, -0.85), Vector3.new(0.5, 0.5, 0.5), Color3.fromRGB(255, 215, 80), Enum.Material.Metal, Enum.PartType.Ball)
	Build.weld(neck, bell)

	headPiece("Head", CFrame.new(0, 0.15, -0.2), Vector3.new(1.5, 1.4, 1.8), coat)
	headPiece("Snout", CFrame.new(0, -0.1, -1.45), Vector3.new(1.05, 0.9, 1.1), pale)
	headPiece("Nose", CFrame.new(0, 0.05, -2.1), Vector3.new(0.62, 0.62, 0.62), Build.fromTriple(look.nose), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	local antlerMaterial = look.glowAntlers and Enum.Material.Neon or nil
	if look.glowAntlers then
		antlerColor = Build.fromTriple(look.antler)
	end
	for _, side in ipairs({ -1, 1 }) do
		headPiece("Eye", CFrame.new(side * 0.76, 0.4, -0.75), Vector3.new(0.12, 0.42, 0.42), Color3.fromRGB(25, 20, 20))
		headPiece("EyeShine", CFrame.new(side * 0.8, 0.5, -0.82), Vector3.new(0.08, 0.14, 0.14), Color3.new(1, 1, 1))
		headPiece("Ear", CFrame.new(side * 0.95, 0.85, 0.35) * CFrame.Angles(0, 0, math.rad(-side * 35)), Vector3.new(0.3, 0.8, 0.55), coat)
		headPiece("EarInner", CFrame.new(side * 1.0, 0.85, 0.3) * CFrame.Angles(0, 0, math.rad(-side * 35)), Vector3.new(0.18, 0.55, 0.3), pale)
		-- antler: a main beam leaning out and back, with two tines
		local beam = CFrame.new(side * 0.45, 0.8, 0.25) * CFrame.Angles(math.rad(12), 0, math.rad(-side * 24))
		local main = headPiece("Antler", beam * CFrame.new(0, 1.1, 0), Vector3.new(0.28, 2.2, 0.28), antlerColor, antlerMaterial)
		if look.glowAntlers and side == 1 then
			Build.light(main, antlerColor, 18, 2.0)
		end
		headPiece("AntlerTine", beam * CFrame.new(0, 1.2, 0) * CFrame.Angles(math.rad(-55), 0, 0) * CFrame.new(0, 0.5, 0), Vector3.new(0.22, 1.0, 0.22), antlerColor, antlerMaterial)
		headPiece("AntlerTine", beam * CFrame.new(0, 2.0, 0) * CFrame.Angles(0, 0, math.rad(-side * 50)) * CFrame.new(0, 0.5, 0), Vector3.new(0.22, 1.0, 0.22), antlerColor, antlerMaterial)
		headPiece("AntlerTine", beam * CFrame.new(0, 2.1, 0) * CFrame.Angles(math.rad(40), 0, 0) * CFrame.new(0, 0.45, 0), Vector3.new(0.2, 0.9, 0.2), antlerColor, antlerMaterial)
	end

	if look.boss then
		-- the star on his brow, wider antlers, gold on his cape, and the searchlight:
		-- a spot light that the server switches on while he searches with it
		local gold = Color3.fromRGB(255, 214, 96)
		headPiece("BrowStar", CFrame.new(0, 0.95, -0.9), Vector3.new(0.7, 0.7, 0.12), gold, Enum.Material.Neon)
		headPiece("BrowStar", CFrame.new(0, 0.95, -0.9) * CFrame.Angles(0, 0, math.rad(45)), Vector3.new(0.7, 0.7, 0.12), gold, Enum.Material.Neon)
		for _, side in ipairs({ -1, 1 }) do
			local beam = CFrame.new(side * 0.45, 0.8, 0.25) * CFrame.Angles(math.rad(12), 0, math.rad(-side * 24))
			headPiece("AntlerCrown", beam * CFrame.new(0, 2.6, 0) * CFrame.Angles(0, 0, math.rad(side * 20)) * CFrame.new(0, 0.6, 0), Vector3.new(0.24, 1.4, 0.24), antlerColor, antlerMaterial)
			headPiece("AntlerCrown", beam * CFrame.new(0, 1.6, 0) * CFrame.Angles(0, 0, math.rad(-side * 70)) * CFrame.new(0, 0.6, 0), Vector3.new(0.22, 1.2, 0.22), antlerColor, antlerMaterial)
			Build.weld(body, piece("CapeStar", CFrame.new(side * 1.27, 4.3, 0.2), Vector3.new(0.06, 0.6, 0.6), gold, Enum.Material.Neon))
		end
		Build.weld(body, piece("CapeHem", CFrame.new(0, 3.82, 0.2), Vector3.new(2.56, 0.16, 2.44), gold, Enum.Material.Fabric))
		local lamp = headPiece("Searchlight", CFrame.new(0, 0.9, -1.1), Vector3.new(0.3, 0.3, 0.3), Color3.fromRGB(210, 240, 255), Enum.Material.Neon, Enum.PartType.Ball)
		lamp.Transparency = 1
		local spot = Instance.new("SpotLight")
		spot.Name = "Beam"
		spot.Face = Enum.NormalId.Front
		spot.Color = Color3.fromRGB(190, 230, 255)
		spot.Range = 60
		spot.Angle = 24
		spot.Brightness = 3
		spot.Shadows = false
		spot.Enabled = false
		spot.Parent = lamp
		CollectionService:AddTag(spot, "ReindeerRunSearchlight")
	end

	model:SetAttribute("Mode", "sleep")
	model:SetAttribute("DeerName", name)
	model:SetAttribute("Scale", scale)
	-- with instance streaming a reindeer arrives on a player's device whole, or not at all
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model.Parent = parent
	-- Welds are live now that the model is in the world; move the whole
	-- assembly by moving its anchored root.
	root.CFrame = at * CFrame.new(0, 0.1, 0)
	CollectionService:AddTag(model, ReindeerModel.TAG)

	local label = Build.billboard(root, name, {
		name = "NameTag",
		height = 9.5 * scale,
		size = UDim2.fromScale(11, 2.2),
		maxDistance = 140,
	})

	return { model = model, root = root, label = label, accent = accent, scale = scale, searchlight = model:FindFirstChild("Beam", true) }
end

return ReindeerModel
