--[[
	Reindeer Run - name tags that can always be read (client side, cosmetic only).

	Every racer, person or AI, has a name tag over their head (a BillboardGui
	the server made, tagged "ReindeerRunNameTag"). Left to itself a tag is drawn
	on top of everything, which reads well but shows racers through walls and
	piles the names of a pack of racers on top of each other. This module looks
	after them on each screen:

	  * walls     a tag whose racer is behind a wall, a hill or a building is
	              not shown at all (never half of one)
	  * distance  Roblox stops showing a tag beyond its MaxDistance; before that
	              it gets smaller, so a far-away name is not bigger than its racer
	  * crowding  when two tags would cover each other the further one moves up
	              a row (two rows at most); if there is still no room, only the
	              nearer ones are shown

	My own tag is never shown to me.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local NameTags = {}

local TAG = "ReindeerRunNameTag"
local RIVAL_TAG = "ReindeerRunRival"
-- full size up to this many studs away, then smaller, down to this share of full size
local FULL_SIZE_STUDS, SMALLEST = 45, 0.55
local GAP = 8 -- pixels kept clear between two tags
local ROWS = 2 -- how many rows a tag may be moved up

NameTags.shown = 0 -- how many are on the screen right now (the next three are read by the automated tests)
NameTags.hidden = 0 -- how many were hidden for want of room
NameTags.blocked = 0 -- how many were hidden for being behind something
NameTags.raised = 0 -- how many were moved up a row

local memory = setmetatable({}, { __mode = "k" }) -- [gui] = { blocked, row }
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

local function show(gui, on)
	if gui.Enabled ~= on then
		gui.Enabled = on
	end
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
	local list = {}
	local blocked = 0
	for index, gui in ipairs(CollectionService:GetTagged(TAG)) do
		local part = gui.Adornee or gui.Parent
		if part and part:IsA("BasePart") then
			if mine and part:IsDescendantOf(mine) then
				show(gui, false)
			else
				local spot = part.Position + gui.StudsOffsetWorldSpace
				local point, onScreen = camera:WorldToViewportPoint(spot)
				local state = memory[gui]
				if not state then
					state = { blocked = false, row = 0 }
					memory[gui] = state
				end
				if onScreen and point.Z > 0 and point.Z <= gui.MaxDistance then
					-- (one look every third frame for each tag is plenty, and a third of the work)
					if (frame + index) % 3 == 0 then
						state.blocked = NameTags.isBlocked(eye, spot)
					end
					if state.blocked then
						blocked = blocked + 1
						show(gui, false)
					else
						local scale = math.clamp(FULL_SIZE_STUDS / point.Z, SMALLEST, 1)
						table.insert(list, { gui = gui, state = state, x = point.X, y = point.Y, d = point.Z, scale = scale })
					end
				else
					show(gui, true) -- out of sight: Roblox itself does not draw it
				end
			end
		end
	end
	table.sort(list, function(a, b)
		return a.d < b.d
	end)
	local placed, hidden, raised = {}, 0, 0
	for _, item in ipairs(list) do
		local gui = item.gui
		local full = gui:GetAttribute("FullSize")
		if typeof(full) ~= "Vector2" then
			full = Vector2.new(gui.Size.X.Offset, gui.Size.Y.Offset)
			gui:SetAttribute("FullSize", full)
		end
		local step = math.floor(item.scale * 20 + 0.5) / 20 -- (in steps, so the size is not changed every frame)
		if gui:GetAttribute("Shown") ~= step then
			gui:SetAttribute("Shown", step)
			gui.Size = UDim2.fromOffset(full.X * step, full.Y * step)
		end
		-- how much of its box the words really fill
		local label = gui:FindFirstChild("Text")
		local wide = label and math.max(label.TextBounds.X, 40) or full.X * step
		local high = full.Y * step
		item.w, item.h = wide, high
		-- the row it had last time first, so that tags do not hop about
		local order = { item.state.row }
		for row = 0, ROWS do
			if row ~= item.state.row then
				table.insert(order, row)
			end
		end
		local chosen = nil
		for _, row in ipairs(order) do
			local y = item.y - row * (high + 2)
			local clear = true
			for _, other in ipairs(placed) do
				if math.abs(item.x - other.x) < (wide + other.w) / 2 + GAP and math.abs(y - other.y) < (high + other.h) / 2 then
					clear = false
					break
				end
			end
			if clear then
				chosen = row
				item.y = y
				break
			end
		end
		if chosen then
			item.state.row = chosen
			table.insert(placed, item)
			if chosen > 0 then
				raised = raised + 1
			end
			-- (a billboard is moved up the screen in studs: so many pixels at this distance)
			local lift = chosen * (high + 2) * studsPerPixelAtOne * item.d
			if math.abs(gui.StudsOffset.Y - lift) > 0.05 then
				gui.StudsOffset = Vector3.new(0, lift, 0)
			end
			show(gui, true)
		else
			hidden = hidden + 1
			show(gui, false)
		end
	end
	NameTags.shown, NameTags.hidden, NameTags.blocked, NameTags.raised = #placed, hidden, blocked, raised
end

return NameTags
