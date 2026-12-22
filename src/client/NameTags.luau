--[[
	Reindeer Run - name tags that can always be read (client side, cosmetic only).

	Every racer, person or AI, has a name tag over their head (a BillboardGui
	the server made, tagged "ReindeerRunNameTag", with one label named "Text"
	that the server writes the words into). Left to itself a tag is drawn on top
	of everything, which reads well but shows racers through walls and piles the
	names of a pack of racers on top of each other. This module draws and looks
	after them on each screen:

	  * the tag   a dark plate with a coloured edge (an AI racer's own colour, a
	              person's place colour while racing), the name on ONE line in
	              letters of a fixed height - the plate is made as wide as the
	              name needs, so a long name is never squeezed or cut - and for
	              an AI racer a second line, "AI racer"
	  * walls     a tag whose racer is behind a wall, a hill or a building is
	              not shown at all (never half of one): the tag itself must be
	              in plain view, and so must the racer's head or chest
	  * distance  full size close by, smaller further off, then fading, and
	              gone beyond Config.TAG_GONE_STUDS; smaller on a small screen
	  * crowding  when two tags would cover each other the further one moves up
	              a row; if there is still no room, only the nearer ones are shown
	  * the top   the top of the screen belongs to the level dots: a tag is kept
	              below it (pushed down by at most its own height), or not shown

	My own tag is never shown to me.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("ReindeerRun"):WaitForChild("Config"))

local NameTags = {}

local TAG = "ReindeerRunNameTag"
local RIVAL_TAG = "ReindeerRunRival"
local NAME_PIXELS = Config.TAG_NAME_PIXELS or 21
local KIND_PIXELS = Config.TAG_KIND_PIXELS or 13
local SMALLEST_SCREEN = Config.TAG_SMALLEST_SCREEN or 0.62
local FULL_SIZE_STUDS = Config.TAG_FULL_SIZE_STUDS or 40
local SMALL_STUDS = Config.TAG_SMALL_STUDS or 105
local SMALLEST = Config.TAG_SMALLEST or 0.62
local FADE_STUDS = Config.TAG_FADE_STUDS or 110
local GONE_STUDS = Config.TAG_GONE_STUDS or 150
local ROWS = (Config.TAG_ROWS or 3) - 1 -- how many rows a tag may be moved up
local TOP_BAND = Config.TAG_TOP_BAND or 0.1
local TOP_BAND_MIN = Config.TAG_TOP_BAND_MIN_PIXELS or 56
local GAP = 8 -- pixels kept clear between two tags
local PLATE = Color3.fromRGB(16, 24, 44)
local PLAIN_EDGE = Color3.fromRGB(214, 224, 240)

NameTags.shown = 0 -- how many are on the screen right now (these are read by the automated tests)
NameTags.hidden = 0 -- how many were hidden for want of room
NameTags.blocked = 0 -- how many were hidden for being behind something
NameTags.raised = 0 -- how many were moved up a row
NameTags.lowered = 0 -- how many were pushed down, out of the top of the screen
NameTags.topped = 0 -- how many were hidden for being in the top of the screen
NameTags.topBand = 0 -- how many pixels at the top of the screen are kept clear

-- [gui] = what this screen knows about it. (Not a weak table: with nothing else in
-- this script holding a tag, its entry would be dropped while the tag is still in
-- the world, and the tag would be drawn a second time on top of itself.)
local memory = {}
CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(gui)
	memory[gui] = nil
end)
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
local frame = 0

-- Is there something solid between the camera and this spot? (Racers do not count.)
function NameTags.isBlocked(from, to)
	local ignore = {}
	for _, other in ipairs(Players:GetPlayers()) do
		if other.Character then
			table.insert(ignore, other.Character)
		end
	end
	for _, model in ipairs(CollectionService:GetTagged(RIVAL_TAG)) do
		table.insert(ignore, model)
	end
	rayParams.FilterDescendantsInstances = ignore
	local origin = from
	for _ = 1, 4 do
		local hit = workspace:Raycast(origin, to - origin, rayParams)
		if not hit then
			return false
		end
		if hit.Instance.Transparency < 0.5 then
			return true
		end
		-- (glass, the glowing safe line, a reindeer's warning lane: look on through it)
		origin = hit.Position + (to - origin).Unit * 0.1
		if (to - origin).Magnitude < 0.5 then
			return false
		end
	end
	return false
end

-- Can this racer be seen from `eye`? The tag's own spot must be in plain view,
-- and so must the racer's head or chest (`part` is what the tag hangs over).
function NameTags.inView(eye, part, spot)
	if NameTags.isBlocked(eye, spot) then
		return false
	end
	local chest = part.Position
	return not NameTags.isBlocked(eye, chest + Vector3.new(0, 1.8, 0)) or not NameTags.isBlocked(eye, chest)
end

local function show(gui, on)
	if gui.Enabled ~= on then
		gui.Enabled = on
	end
end

-- The words the server wrote: the first line is the name (with the place
-- colour, the level and the hearts while racing), a second line says what
-- kind of racer it is.
local function readWords(state)
	local text = state.source.Text
	if text == state.words then
		return
	end
	state.words = text
	local first, rest = string.match(text, "^(.-)<br%s*/>(.*)$")
	state.name.Text = first or text
	local kind = rest and (string.gsub(rest, "<[^>]->", "")) or ""
	if kind == "" and state.ai then
		kind = "AI racer"
	end
	state.kind.Text = kind
	state.kind.Visible = kind ~= ""
	state.hasKind = kind ~= ""
	-- a person's edge is the colour of their place, once the server writes it
	if not state.ownEdge then
		local hex = string.match(text, '^<font color="#(%x%x%x%x%x%x)">')
		local ok, color = pcall(function()
			return hex and Color3.fromHex(hex) or PLAIN_EDGE
		end)
		state.stroke.Color = ok and color or PLAIN_EDGE
	end
	state.sized = nil -- (measure it again)
end

-- Build this screen's drawing of a tag, once. Returns nil while the server's
-- label has not arrived.
local function adopt(gui)
	local state = memory[gui]
	if state then
		return state
	end
	local source = gui:FindFirstChild("Text")
	if not source or not source:IsA("TextLabel") then
		return nil
	end
	-- the server's label stays (it is where the words come from) but is not drawn
	source.Visible = false
	-- (never two drawings of one tag)
	for _, child in ipairs(gui:GetChildren()) do
		if child.Name == "Plate" then
			child:Destroy()
		end
	end
	local edge = gui:GetAttribute("Edge")
	local plate = Instance.new("Frame")
	plate.Name = "Plate"
	plate.Size = UDim2.fromScale(1, 1)
	plate.BackgroundColor3 = PLATE
	plate.BackgroundTransparency = 0.3
	plate.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 9)
	corner.Parent = plate
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2
	stroke.Color = typeof(edge) == "Color3" and edge or PLAIN_EDGE
	stroke.Parent = plate
	local name = Instance.new("TextLabel")
	name.Name = "Name"
	name.BackgroundTransparency = 1
	name.Font = Enum.Font.FredokaOne
	name.RichText = true
	name.TextColor3 = Color3.new(1, 1, 1)
	name.TextStrokeColor3 = Color3.fromRGB(12, 18, 34)
	name.TextStrokeTransparency = 0.4
	name.TextWrapped = false
	name.TextScaled = false
	name.TextXAlignment = Enum.TextXAlignment.Center
	name.TextYAlignment = Enum.TextYAlignment.Center
	name.Text = ""
	name.Parent = plate
	local kind = Instance.new("TextLabel")
	kind.Name = "Kind"
	kind.BackgroundTransparency = 1
	kind.Font = Enum.Font.GothamBold
	kind.TextColor3 = typeof(edge) == "Color3" and edge:Lerp(Color3.new(1, 1, 1), 0.55) or Color3.fromRGB(168, 216, 255)
	kind.TextWrapped = false
	kind.TextScaled = false
	kind.Text = ""
	kind.Visible = false
	kind.Parent = plate
	plate.Parent = gui
	state = {
		blocked = false,
		row = 0,
		source = source,
		plate = plate,
		stroke = stroke,
		name = name,
		kind = kind,
		ai = gui:GetAttribute("AI") == true,
		ownEdge = typeof(edge) == "Color3",
		words = nil,
		hasKind = false,
		scale = 0,
		fade = -1,
		w = 120,
		h = 30,
	}
	memory[gui] = state
	return state
end

-- Letters of the right height for this distance, and a plate that fits them.
local function size(gui, state, scale)
	local nameSize = math.max(10, math.floor(NAME_PIXELS * scale + 0.5))
	local kindSize = math.max(8, math.floor(KIND_PIXELS * scale + 0.5))
	if state.scale ~= scale then
		state.scale = scale
		state.name.TextSize = nameSize
		state.kind.TextSize = kindSize
		state.sized = nil
	end
	-- (the width of the words is known a frame after they change: keep looking until it settles)
	local nameWide = state.name.TextBounds.X
	local kindWide = state.hasKind and state.kind.TextBounds.X or 0
	local signature = nameWide * 4096 + kindWide
	if state.sized == signature then
		state.settled = true
		return
	end
	state.sized = signature
	state.settled = false
	local padX, padY = math.floor(9 * scale + 0.5), math.floor(3 * scale + 0.5)
	local nameHigh = math.floor(nameSize * 1.22 + 0.5)
	local kindHigh = state.hasKind and math.floor(kindSize * 1.3 + 0.5) or 0
	local wide = math.max(nameWide, kindWide, 24) + padX * 2
	local high = nameHigh + kindHigh + padY * 2
	state.w, state.h = wide, high
	gui.Size = UDim2.fromOffset(wide, high)
	state.name.Position = UDim2.fromOffset(0, padY)
	state.name.Size = UDim2.new(1, 0, 0, nameHigh)
	state.kind.Position = UDim2.fromOffset(0, padY + nameHigh - 1)
	state.kind.Size = UDim2.new(1, 0, 0, kindHigh)
end

local function fade(state, amount)
	if state.fade == amount then
		return
	end
	state.fade = amount
	state.plate.BackgroundTransparency = 0.3 + 0.7 * amount
	state.stroke.Transparency = amount
	state.name.TextTransparency = amount
	state.name.TextStrokeTransparency = 0.4 + 0.6 * amount
	state.kind.TextTransparency = amount
end

-- Is the name drawn whole, on one line? (For the automated tests.)
function NameTags.fits(gui)
	local state = memory[gui]
	if not state then
		return false
	end
	if not state.settled then
		return true -- (its words have just changed: the plate is fitted to them in the next frame)
	end
	local bounds = state.name.TextBounds
	return state.name.Text ~= "" and bounds.X <= state.name.AbsoluteSize.X + 1 and bounds.Y <= state.name.TextSize * 1.7 and bounds.Y <= state.name.AbsoluteSize.Y + 2 and state.name.TextSize >= 10
end

-- camera: the current camera; mine: my own character (its tag is never shown to me)
function NameTags.step(camera, mine)
	if not camera then
		return
	end
	frame = frame + 1
	local eye = camera.CFrame.Position
	local viewHeight = camera.ViewportSize.Y
	local studsPerPixelAtOne = 2 * math.tan(math.rad(camera.FieldOfView) / 2) / math.max(viewHeight, 1)
	local screenScale = math.clamp(viewHeight / 1080, SMALLEST_SCREEN, 1)
	local band = math.max(viewHeight * TOP_BAND, TOP_BAND_MIN)
	NameTags.topBand = band
	local list = {}
	local blocked = 0
	if frame % 600 == 0 then
		-- (a tag that left the world without a word: forget it)
		for gui in pairs(memory) do
			if not gui:IsDescendantOf(game) then
				memory[gui] = nil
			end
		end
	end
	for index, gui in ipairs(CollectionService:GetTagged(TAG)) do
		local part = gui.Adornee or gui.Parent
		if part and part:IsA("BasePart") then
			if mine and part:IsDescendantOf(mine) then
				show(gui, false)
			else
				local state = adopt(gui)
				local spot = part.Position + gui.StudsOffsetWorldSpace
				local point, onScreen = camera:WorldToViewportPoint(spot)
				if state and onScreen and point.Z > 0 and point.Z <= math.min(gui.MaxDistance, GONE_STUDS) then
					-- (one look every third frame for each tag is plenty, and a third of the work)
					if (frame + index) % 3 == 0 then
						state.blocked = not NameTags.inView(eye, part, spot)
					end
					if state.blocked then
						blocked = blocked + 1
						show(gui, false)
					else
						table.insert(list, { gui = gui, state = state, x = point.X, y = point.Y, d = point.Z })
					end
				elseif state then
					show(gui, true) -- out of sight: Roblox itself does not draw it
				end
			end
		end
	end
	table.sort(list, function(a, b)
		return a.d < b.d
	end)
	local placed, hidden, raised, lowered, topped = {}, 0, 0, 0, 0
	for _, item in ipairs(list) do
		local gui, state = item.gui, item.state
		readWords(state)
		-- size: with the distance and with the screen, in steps (so it is not changed every frame)
		local far = math.clamp((item.d - FULL_SIZE_STUDS) / (SMALL_STUDS - FULL_SIZE_STUDS), 0, 1)
		local scale = math.floor(screenScale * (1 - (1 - SMALLEST) * far) * 20 + 0.5) / 20
		size(gui, state, scale)
		fade(state, math.floor(math.clamp((item.d - FADE_STUDS) / (GONE_STUDS - FADE_STUDS), 0, 1) * 10 + 0.5) / 10)
		local wide, high = state.w, state.h
		item.w, item.h = wide, high
		-- the row it had last time first, so that tags do not hop about
		local order = { state.row }
		for row = 0, ROWS do
			if row ~= state.row then
				table.insert(order, row)
			end
		end
		local chosen, inTop, pushed = nil, false, false
		for _, row in ipairs(order) do
			local y = item.y - row * (high + 2)
			local down = band - (y - high / 2) -- how far it pokes into the top of the screen
			if down > high then
				inTop = true
			else
				if down > 0 then
					y = y + down
				end
				local clear = true
				for _, other in ipairs(placed) do
					if math.abs(item.x - other.x) < (wide + other.w) / 2 + GAP and math.abs(y - other.y) < (high + other.h) / 2 + 1 then
						clear = false
						break
					end
				end
				if clear then
					chosen = row
					pushed = down > 0
					item.lift = item.y - y
					item.y = y
					break
				end
			end
		end
		if chosen then
			state.row = chosen
			table.insert(placed, item)
			if chosen > 0 then
				raised = raised + 1
			end
			if pushed then
				lowered = lowered + 1
			end
			-- (a billboard is moved up or down the screen in studs: so many pixels at this distance)
			local lift = item.lift * studsPerPixelAtOne * item.d
			if math.abs(gui.StudsOffset.Y - lift) > 0.05 then
				gui.StudsOffset = Vector3.new(0, lift, 0)
			end
			show(gui, true)
		else
			if inTop then
				topped = topped + 1
			else
				hidden = hidden + 1
			end
			show(gui, false)
		end
	end
	NameTags.shown, NameTags.hidden, NameTags.blocked, NameTags.raised = #placed, hidden, blocked, raised
	NameTags.lowered, NameTags.topped = lowered, topped
end

return NameTags
