--[[
	Reindeer Run - tiny helpers for building the world out of plain parts.
	All art in this game is original primitive geometry made by these helpers.
]]

local Build = {}

function Build.rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

function Build.fromTriple(t)
	return Color3.fromRGB(t[1], t[2], t[3])
end

-- Generic part. `props` may contain any Part property; sensible defaults for
-- static scenery are applied first (anchored, smooth, collidable).
function Build.part(parent, props)
	local p = Instance.new(props.ClassName or "Part")
	p.Anchored = true
	p.CanCollide = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for key, value in pairs(props) do
		if key ~= "ClassName" then
			(p :: any)[key] = value
		end
	end
	p.Parent = parent
	return p
end

-- Scenery that players and cameras should ignore completely.
function Build.ghost(parent, props)
	props.CanCollide = false
	props.CanTouch = false
	props.CanQuery = false
	return Build.part(parent, props)
end

-- Upright cylinder: `at` is the centre, with its Y axis as the cylinder axis.
function Build.cylinder(parent, name, at, height, diameter, color, material, extra)
	local props = {
		Name = name,
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(height, diameter, diameter),
		CFrame = at * CFrame.Angles(0, 0, math.rad(90)),
		Color = color,
		Material = material or Enum.Material.SmoothPlastic,
	}
	if extra then
		for k, v in pairs(extra) do
			props[k] = v
		end
	end
	return Build.part(parent, props)
end

function Build.ball(parent, name, at, diameter, color, material, extra)
	local props = {
		Name = name,
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(diameter, diameter, diameter),
		CFrame = at,
		Color = color,
		Material = material or Enum.Material.SmoothPlastic,
	}
	if extra then
		for k, v in pairs(extra) do
			props[k] = v
		end
	end
	return Build.part(parent, props)
end

function Build.block(parent, name, at, size, color, material, extra)
	local props = {
		Name = name,
		Size = size,
		CFrame = at,
		Color = color,
		Material = material or Enum.Material.SmoothPlastic,
	}
	if extra then
		for k, v in pairs(extra) do
			props[k] = v
		end
	end
	return Build.part(parent, props)
end

function Build.light(parent, color, range, brightness)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = range or 16
	light.Brightness = brightness or 1.5
	light.Shadows = false
	light.Parent = parent
	return light
end

-- Floating text above a part. Returns the TextLabel.
function Build.billboard(parent, text, options)
	options = options or {}
	local gui = Instance.new("BillboardGui")
	gui.Name = options.name or "Label"
	gui.Size = options.size or UDim2.fromScale(12, 2.4) -- in studs, so it shrinks with distance
	gui.StudsOffsetWorldSpace = Vector3.new(0, options.height or 4, 0)
	gui.AlwaysOnTop = options.alwaysOnTop or false
	gui.MaxDistance = options.maxDistance or 160
	gui.LightInfluence = 0
	gui.ResetOnSpawn = false
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextScaled = true
	label.RichText = options.richText or false
	label.Font = options.font or Enum.Font.FredokaOne
	label.TextColor3 = options.color or Color3.new(1, 1, 1)
	label.TextStrokeColor3 = options.strokeColor or Color3.fromRGB(20, 30, 50)
	label.TextStrokeTransparency = 0.2
	label.Parent = gui
	gui.Parent = parent
	return label, gui
end

-- A flat sign with text on one face. Returns the TextLabel.
function Build.signFace(part, face, text, options)
	options = options or {}
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Sign"
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = options.pixelsPerStud or 30
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = options.backgroundTransparency or 1
	label.BackgroundColor3 = options.backgroundColor or Color3.new(0, 0, 0)
	label.Text = text
	label.RichText = true
	label.TextScaled = true
	label.TextWrapped = true
	label.Font = options.font or Enum.Font.FredokaOne
	label.TextColor3 = options.color or Color3.new(1, 1, 1)
	label.TextXAlignment = options.alignX or Enum.TextXAlignment.Center
	label.TextYAlignment = options.alignY or Enum.TextYAlignment.Center
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0.04, 0)
	padding.PaddingRight = UDim.new(0.04, 0)
	padding.PaddingTop = UDim.new(0.04, 0)
	padding.PaddingBottom = UDim.new(0.04, 0)
	padding.Parent = label
	label.Parent = gui
	gui.Parent = part
	return label
end

function Build.prompt(part, actionText, objectText, distance)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = actionText
	prompt.ObjectText = objectText
	prompt.MaxActivationDistance = distance
	prompt.RequiresLineOfSight = false
	prompt.HoldDuration = 0
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.Parent = part
	game:GetService("CollectionService"):AddTag(prompt, "ReindeerRunPrompt")
	return prompt
end

-- Rigidly attach `child` to `parent` at their current relative position.
function Build.weld(parent, child)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = parent
	weld.Part1 = child
	weld.Parent = child
	return weld
end

return Build
