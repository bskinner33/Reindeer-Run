--[[
	Reindeer Run - the figure of an AI racer, built from plain parts.

	A small winter character about as tall as a player, in its own colours and
	its own hat, with "AI" on its back and under its name. All original geometry.

	Structure (like the reindeer, see ReindeerModel):
	  Root (anchored, invisible, on the ground, faces -Z)
	   └ BodyJoint (Motor6D) ─ Torso
	        ├ NeckJoint (Motor6D) ─ Head + face + hat
	        ├ ArmL / ArmR (Motor6D, pivot at the shoulder)
	        └ LegL / LegR (Motor6D, pivot at the hip)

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

-- parent: where to put the model; entry: one line of Config.RIVAL_ROSTER;
-- at: ground CFrame (faces -Z)
function RivalModel.build(parent, entry, at)
	local look = entry.look or {}
	local coat = Build.fromTriple(look.coat or { 96, 170, 235 })
	local trim = Build.fromTriple(look.trim or { 255, 255, 255 })
	local skin = Build.fromTriple(look.skin or { 236, 200, 170 })
	local dark = coat:Lerp(Color3.new(0, 0, 0), 0.5)
	local boots = Build.rgb(60, 44, 36)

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

	-- Torso: a padded winter coat
	local torso = piece("Torso", CFrame.new(0, 3.0, 0), Vector3.new(2.0, 2.0, 1.2), coat, Enum.Material.Fabric)
	motor("BodyJoint", root, torso, CFrame.new(0, 3.0, 0))
	Build.weld(torso, piece("Hem", CFrame.new(0, 2.1, 0), Vector3.new(2.15, 0.35, 1.35), trim, Enum.Material.Fabric))
	Build.weld(torso, piece("Zip", CFrame.new(0, 3.05, -0.62), Vector3.new(0.18, 1.7, 0.06), trim))
	for i = 0, 2 do
		Build.weld(torso, piece("Button", CFrame.new(0, 3.6 - i * 0.55, -0.66), Vector3.new(0.3, 0.3, 0.3), Build.rgb(255, 215, 80), Enum.Material.Metal, Enum.PartType.Ball))
	end
	Build.weld(torso, piece("Scarf", CFrame.new(0, 4.02, 0), Vector3.new(1.7, 0.4, 1.5), trim, Enum.Material.Fabric))
	Build.weld(torso, piece("ScarfEnd", CFrame.new(0.55, 3.55, -0.68), Vector3.new(0.45, 1.0, 0.16), trim, Enum.Material.Fabric))
	-- "AI" on its back, so nobody takes it for a person
	local badge = piece("Badge", CFrame.new(0, 3.1, 0.62), Vector3.new(1.3, 1.0, 0.06), Build.rgb(30, 36, 56))
	Build.weld(torso, badge)
	Build.signFace(badge, Enum.NormalId.Back, "AI", { color = Build.rgb(255, 215, 80), pixelsPerStud = 40 })

	-- Head, face and hat
	local head = piece("Head", CFrame.new(0, 4.85, 0), Vector3.new(1.5, 1.4, 1.4), skin)
	motor("NeckJoint", torso, head, CFrame.new(0, 4.1, 0))
	local function onHead(pieceName, offset, size, color, material, shape)
		local p = piece(pieceName, CFrame.new(0, 4.85, 0) * offset, size, color, material, shape)
		Build.weld(head, p)
		return p
	end
	for _, side in ipairs({ -1, 1 }) do
		onHead("Eye", CFrame.new(side * 0.33, 0.12, -0.71), Vector3.new(0.24, 0.34, 0.06), Build.rgb(28, 24, 30))
		onHead("EyeShine", CFrame.new(side * 0.37, 0.2, -0.745), Vector3.new(0.08, 0.1, 0.03), Color3.new(1, 1, 1))
		onHead("Cheek", CFrame.new(side * 0.5, -0.2, -0.705), Vector3.new(0.3, 0.2, 0.04), Build.rgb(246, 150, 150))
	end
	onHead("Smile", CFrame.new(0, -0.32, -0.71), Vector3.new(0.5, 0.1, 0.05), Build.rgb(120, 50, 50))
	onHead("Nose", CFrame.new(0, -0.05, -0.76), Vector3.new(0.22, 0.22, 0.22), skin:Lerp(Color3.fromRGB(230, 120, 110), 0.5), nil, Enum.PartType.Ball)

	local hat = look.hat or "bobble"
	if hat == "elf" then
		-- a pointed elf hat that flops over, with a bell
		onHead("HatBrim", CFrame.new(0, 0.72, 0), Vector3.new(1.62, 0.34, 1.52), trim, Enum.Material.Fabric)
		onHead("Hat", CFrame.new(0, 1.2, 0.05) * CFrame.Angles(math.rad(-8), 0, 0), Vector3.new(1.2, 0.8, 1.1), coat, Enum.Material.Fabric)
		onHead("HatTip", CFrame.new(0, 1.75, 0.3) * CFrame.Angles(math.rad(-35), 0, 0), Vector3.new(0.7, 0.8, 0.65), coat, Enum.Material.Fabric)
		onHead("HatEnd", CFrame.new(0, 2.05, 0.75) * CFrame.Angles(math.rad(-70), 0, 0), Vector3.new(0.4, 0.6, 0.4), coat, Enum.Material.Fabric)
		onHead("HatBell", CFrame.new(0, 1.95, 1.1), Vector3.new(0.4, 0.4, 0.4), Build.rgb(255, 215, 80), Enum.Material.Metal, Enum.PartType.Ball)
		for _, side in ipairs({ -1, 1 }) do
			onHead("Ear", CFrame.new(side * 0.85, 0.1, 0.05) * CFrame.Angles(0, 0, math.rad(-side * 30)), Vector3.new(0.22, 0.6, 0.4), skin)
		end
	elseif hat == "flaps" then
		-- a trapper hat with ear flaps
		onHead("Hat", CFrame.new(0, 0.82, 0), Vector3.new(1.66, 0.7, 1.56), coat, Enum.Material.Fabric)
		onHead("HatFur", CFrame.new(0, 0.6, -0.72), Vector3.new(1.5, 0.45, 0.2), trim, Enum.Material.Fabric)
		for _, side in ipairs({ -1, 1 }) do
			onHead("Flap", CFrame.new(side * 0.82, 0.05, 0.05), Vector3.new(0.2, 1.1, 1.0), trim, Enum.Material.Fabric)
		end
		onHead("Goggles", CFrame.new(0, 0.95, -0.76), Vector3.new(1.2, 0.3, 0.12), Build.rgb(250, 190, 60), Enum.Material.Glass)
	elseif hat == "stripe" then
		-- a tall candy-striped stocking cap
		for i = 0, 3 do
			onHead("HatBand", CFrame.new(0, 0.82 + i * 0.36, 0.04 * i), Vector3.new(1.6 - i * 0.24, 0.37, 1.5 - i * 0.22), i % 2 == 0 and trim or coat, Enum.Material.Fabric)
		end
		onHead("HatPom", CFrame.new(0, 2.3, 0.14), Vector3.new(0.6, 0.6, 0.6), coat, Enum.Material.Fabric, Enum.PartType.Ball)
	elseif hat == "earmuffs" then
		-- fluffy earmuffs and a tuft of snowy hair
		onHead("Hair", CFrame.new(0, 0.76, 0.05), Vector3.new(1.56, 0.32, 1.46), Build.rgb(240, 244, 250), Enum.Material.Fabric)
		onHead("Tuft", CFrame.new(0, 1.0, -0.3), Vector3.new(0.6, 0.5, 0.6), Build.rgb(240, 244, 250), Enum.Material.Fabric, Enum.PartType.Ball)
		onHead("Band", CFrame.new(0, 0.86, 0.1), Vector3.new(1.8, 0.16, 0.24), dark)
		for _, side in ipairs({ -1, 1 }) do
			onHead("Muff", CFrame.new(side * 0.86, 0.05, 0.05), Vector3.new(0.75, 0.75, 0.75), trim, Enum.Material.Fabric, Enum.PartType.Ball)
		end
	else
		-- a bobble hat
		onHead("HatBrim", CFrame.new(0, 0.66, 0), Vector3.new(1.62, 0.36, 1.52), trim, Enum.Material.Fabric)
		onHead("Hat", CFrame.new(0, 1.08, 0), Vector3.new(1.46, 0.6, 1.36), coat, Enum.Material.Fabric)
		onHead("HatPom", CFrame.new(0, 1.6, 0), Vector3.new(0.66, 0.66, 0.66), trim, Enum.Material.Fabric, Enum.PartType.Ball)
	end

	-- Arms and legs (pivots at the shoulder and the hip, so the client can swing them)
	for _, info in ipairs({ { "ArmL", -1 }, { "ArmR", 1 } }) do
		local x = info[2] * 1.36
		local arm = piece(info[1], CFrame.new(x, 3.05, 0), Vector3.new(0.7, 1.9, 0.8), coat, Enum.Material.Fabric)
		motor(info[1], torso, arm, CFrame.new(x, 3.8, 0))
		Build.weld(arm, piece("Mitten", CFrame.new(x, 1.95, 0), Vector3.new(0.78, 0.6, 0.86), trim, Enum.Material.Fabric))
	end
	for _, info in ipairs({ { "LegL", -1 }, { "LegR", 1 } }) do
		local x = info[2] * 0.52
		local leg = piece(info[1], CFrame.new(x, 1.25, 0), Vector3.new(0.86, 1.7, 0.9), dark, Enum.Material.Fabric)
		motor(info[1], torso, leg, CFrame.new(x, 2.0, 0))
		Build.weld(leg, piece("Boot", CFrame.new(x, 0.3, -0.12), Vector3.new(0.92, 0.6, 1.2), boots))
	end

	model:SetAttribute("Mode", "idle")
	model:SetAttribute("RivalName", entry.name)
	model:SetAttribute("AI", true)
	-- with instance streaming the figure arrives on a player's device whole, or not at all
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model.Parent = parent
	root.CFrame = at * CFrame.new(0, 0.1, 0)
	CollectionService:AddTag(model, RivalModel.TAG)

	-- the name tag: like a player's, with "AI racer" underneath. It hangs over the
	-- body (which each device moves smoothly). Each device hides the tags of racers
	-- that are behind a wall or far away, and keeps tags from covering each other
	-- (client/NameTags).
	local label, gui = Build.billboard(root, entry.name, { name = "ReindeerRunTag", height = 5.3, size = UDim2.fromOffset(190, 62), maxDistance = 150, alwaysOnTop = true, richText = true })
	gui.Adornee = torso
	CollectionService:AddTag(gui, "ReindeerRunNameTag")

	return { model = model, root = root, torso = torso, label = label, coat = coat }
end

return RivalModel
