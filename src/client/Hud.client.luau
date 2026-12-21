--[[
	Reindeer Run - heads-up display (client).

	Reads everything from replicated attributes:
	  ReplicatedStorage.ReindeerRunRemotes  : Phase, Deadline, Practice, WinnerName, Standings ...
	  each Player                           : RRRacing, RRLevel, RRLives, RRToys, RRObjective,
	                                          RRPowers, RRResting, RRShield, RRDanger, RRTarget ...
	and from the one server->client RemoteEvent "Notify" for moments such as
	"you found a toy". The HUD sends exactly one thing to the server: "I pressed
	this power button" (RemoteEvent "UsePower"). The server decides the rest.

	Made for children who cannot read much yet: a picture and a few words say
	what to do next, an arrow turns to point the way, and warnings are big.

	When a player arrives, the main menu covers the screen: PLAY NOW, PLAY WITH
	FRIENDS (Roblox's own invitation window), how to play, controls, settings.
	The game never waits for the menu - the countdown and the race go on behind it.

	Where things go (the same on PC, tablet and phone):
	  top centre     level banner, the row of level numbers, and warnings
	  top right      standings, with the Help and Toy Book buttons underneath
	  bottom centre  hearts and power buttons, and what to do next
	  left side      nothing of ours: the top-left belongs to Roblox's chat and
	                 the bottom-left to the on-screen thumbstick
	  bottom right   nothing of ours: Roblox's jump button lives there

	Sized with one UIScale so that the smallest text is still about 11 pixels
	tall on a 360-pixel-high phone.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
local TextChatService = game:GetService("TextChatService")
local SocialService = game:GetService("SocialService")

local player = Players.LocalPlayer
local shared = ReplicatedStorage:WaitForChild("ReindeerRun")
local Config = require(shared:WaitForChild("Config"))
local ToyModels = require(shared:WaitForChild("ToyModels"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))
local Settings = require(script.Parent:WaitForChild("Settings"))
local Music = require(script.Parent:WaitForChild("Music"))
local remotes = ReplicatedStorage:WaitForChild("ReindeerRunRemotes")
local notifyEvent = remotes:WaitForChild("Notify")
local powerEvent = remotes:WaitForChild("UsePower")

local LEVELS = Config.LEVELS
local LEVEL_COUNT = #LEVELS

-- Palette ------------------------------------------------------------------------
local NIGHT = Color3.fromRGB(18, 32, 56)
local PANEL = Color3.fromRGB(24, 46, 76)
local SNOW = Color3.fromRGB(245, 248, 255)
local RED = Color3.fromRGB(224, 60, 70)
local GREEN = Color3.fromRGB(52, 176, 108)
local GOLD = Color3.fromRGB(255, 210, 80)
local BLUE = Color3.fromRGB(90, 170, 255)
local DIM = Color3.fromRGB(150, 165, 190)
local TITLE_FONT = Enum.Font.FredokaOne
local BODY_FONT = Enum.Font.GothamBold

local TOY_BY_KEY = {}
for _, toy in ipairs(Config.TOYS) do
	TOY_BY_KEY[toy.key] = toy
end
local POWERS = Config.POWERS
local POWER_COLORS = {
	Zoom = Color3.fromRGB(245, 180, 50),
	Dash = Color3.fromRGB(80, 170, 240),
	Decoy = Color3.fromRGB(190, 110, 230),
	Freeze = Color3.fromRGB(90, 200, 215),
	Lullaby = Color3.fromRGB(240, 120, 170),
}
local TOUCH = UserInputService.TouchEnabled
-- "Zoom:2,Dash:1" -> { Zoom = 2, Dash = 1 }
local function parsePairs(value)
	local out = {}
	for name, number in string.gmatch(value or "", "(%a+):([%d%.]+)") do
		out[name] = tonumber(number)
	end
	return out
end
local function rarityColor(rarity)
	local c = Config.RARITIES[rarity] and Config.RARITIES[rarity].color or { 255, 255, 255 }
	return Color3.fromRGB(c[1], c[2], c[3])
end

-- Small UI builder --------------------------------------------------------------
local function new(className, props, children)
	local instance = Instance.new(className)
	for key, value in pairs(props or {}) do
		(instance :: any)[key] = value
	end
	for _, child in ipairs(children or {}) do
		child.Parent = instance
	end
	return instance
end

local function corner(radius)
	return new("UICorner", { CornerRadius = UDim.new(0, radius or 12) })
end

local function stroke(color, thickness, transparency)
	return new("UIStroke", { Color = color or SNOW, Thickness = thickness or 2, Transparency = transparency or 0.2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
end

local function text(props)
	local base = {
		BackgroundTransparency = 1,
		Font = BODY_FONT,
		TextColor3 = SNOW,
		TextSize = 20,
		TextWrapped = true,
		Text = "",
	}
	for key, value in pairs(props) do
		base[key] = value
	end
	return new("TextLabel", base)
end

local function panel(props, children)
	local base = { BackgroundColor3 = PANEL, BackgroundTransparency = 0.12, BorderSizePixel = 0 }
	for key, value in pairs(props) do
		base[key] = value
	end
	local frame = new("Frame", base, children)
	corner(14).Parent = frame
	stroke(SNOW, 2, 0.55).Parent = frame
	return frame
end

-- Root ----------------------------------------------------------------------------
pcall(function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false) -- replaced by our standings
end)

local gui = new("ScreenGui", {
	Name = "ReindeerRunHud",
	ResetOnSpawn = false,
	IgnoreGuiInset = false,
	DisplayOrder = 5,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
})
local uiScale = new("UIScale", { Scale = 1 })
local root = new("Frame", { Name = "Root", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, { uiScale })
root.Parent = gui

-- Roblox's chat window sits in the top-left corner. It is made a little
-- narrower so that it and the level banner never share the same space.
local CHAT_WIDTH_SCALE = 0.7
local BANNER_WIDTH = 420
local BOARD_WIDTH = 258
-- How far down the screen (in our own pixels) the standings and the two buttons
-- under them may reach. On a short phone Roblox's jump button is below them: with
-- six racers the rows are made lower there, so that the buttons stay clear of it.
local boardRoom = math.huge
-- Pop-up messages ("Got it! RUN!") use the middle of the screen, between the
-- space kept for chat on the left and the standings on the right.
local TOAST_HEIGHT = 132
local toastWidth, toastHeight = 760, TOAST_HEIGHT
local toast = nil
task.spawn(function()
	local ok = pcall(function()
		local window = TextChatService:FindFirstChildOfClass("ChatWindowConfiguration") or TextChatService:WaitForChild("ChatWindowConfiguration", 10)
		window.WidthScale = CHAT_WIDTH_SCALE
	end)
	gui:SetAttribute("ChatNarrowed", ok)
end)

local function updateScale()
	-- the part of the screen we may draw on: below Roblox's top bar, inside any notch
	local usable = gui.AbsoluteSize
	-- Layout checks can ask the HUD to lay itself out for another screen size:
	-- X, Y = that screen in pixels, Z = height of Roblox's top bar on it.
	local pretend = gui:GetAttribute("PretendScreen")
	local box = nil
	if typeof(pretend) == "Vector3" then
		usable = Vector2.new(pretend.X, pretend.Y - pretend.Z)
		box = usable
	end
	if usable.X < 50 or usable.Y < 50 then
		return -- not laid out yet
	end
	-- Designed on a 760-tall screen. Never below 0.6, so that the smallest text
	-- (19) stays about 11 pixels tall; the tallest panel (470) still fits a
	-- 360-pixel-high phone.
	local scale = math.clamp((usable.Y + 58) / 760, 0.6, 1.35)
	-- a phone only 338 pixels high leaves 280 under Roblox's top bar: a touch
	-- smaller there, so that the tallest panel is not cut off (text stays above 11)
	scale = math.min(scale, math.max(0.585, (usable.Y - 2) / 470))
	-- narrow screens: the banner must stay clear of the chat window on its left
	-- (40% of the width, narrowed as above) and of the standings on its right
	local roomForBanner = usable.X * (0.5 - 0.4 * CHAT_WIDTH_SCALE) - 14
	scale = math.min(scale, math.max(0.45, roomForBanner / (BANNER_WIDTH / 2)))
	uiScale.Scale = scale
	boardRoom = (usable.Y - 96) / scale -- Roblox's jump button starts 90 pixels above the bottom of a small screen
	toastWidth = math.clamp(usable.X / scale - 2 * (BOARD_WIDTH + 26), 360, 760)
	-- on a very short phone the message is squeezed between the warning line
	-- (ends at 196) and the hearts-and-powers strip (starts 160 above the bottom)
	local rootHeight = usable.Y / scale
	toastHeight = math.clamp(rootHeight - 160 - 204 - 6, 64, TOAST_HEIGHT)
	if toast then
		toast.Size = UDim2.fromOffset(toastWidth, toastHeight)
		-- in the middle of a tall screen; on a short one, just below the warning line
		toast.Position = UDim2.new(0.5, 0, 0, math.max(0.42 * rootHeight, 204 + toastHeight / 2))
	end
	-- a scaled frame needs to be larger so that it still covers the screen
	if box then
		root.Size = UDim2.fromOffset(box.X / scale, box.Y / scale)
	else
		root.Size = UDim2.fromScale(1 / scale, 1 / scale)
	end
end
gui:GetAttributeChangedSignal("PretendScreen"):Connect(updateScale)
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateScale)

-- Top banner + level track -----------------------------------------------------------
local SUB_COLOR = Color3.fromRGB(205, 220, 245)
local bannerTitle = text({ Name = "Title", Font = TITLE_FONT, TextSize = 30, Size = UDim2.new(1, -16, 0, 36), Position = UDim2.fromOffset(8, 4), TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd })
bannerTitle:SetAttribute("CanTruncate", true) -- a very long player name in "... wins!"
local bannerSub = text({ Name = "Sub", TextSize = 19, TextColor3 = SUB_COLOR, Size = UDim2.new(1, -16, 0, 44), Position = UDim2.fromOffset(8, 40) })
local banner = panel({ Name = "Banner", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 6), Size = UDim2.fromOffset(BANNER_WIDTH, 88) }, { bannerTitle, bannerSub })
banner.Parent = root

local track = new("Frame", { Name = "Track", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 98), Size = UDim2.fromOffset(LEVEL_COUNT * 46, 40) }, {
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
})
track.Parent = root
local pips = {}
for i = 1, LEVEL_COUNT do
	local pip = new("TextLabel", {
		Name = "Pip" .. i,
		LayoutOrder = i,
		Size = UDim2.fromOffset(38, 38),
		BackgroundColor3 = NIGHT,
		BackgroundTransparency = 0.2,
		Font = TITLE_FONT,
		TextSize = 20,
		TextColor3 = DIM,
		Text = tostring(i),
	}, { corner(19) })
	local ring = stroke(DIM, 2, 0.3)
	ring.Parent = pip
	pip.Parent = track
	pips[i] = { label = pip, ring = ring }
end

-- Standings (top right), with the two buttons underneath ---------------------------------
local boardTitle = text({ Name = "Title", Font = TITLE_FONT, TextSize = 20, TextColor3 = GOLD, Size = UDim2.new(1, 0, 0, 26), Position = UDim2.fromOffset(0, 5) })
local boardLayout = new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder })
local boardList = new("Frame", { Name = "List", BackgroundTransparency = 1, Position = UDim2.fromOffset(8, 34), Size = UDim2.new(1, -16, 1, -40) }, { boardLayout })
-- "Are we in the same game?": the server's short name. Same name on every
-- screen = same server.
local sessionLabel = text({ Name = "Session", TextSize = 19, TextColor3 = Color3.fromRGB(205, 220, 245), TextWrapped = false, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -4), Size = UDim2.new(1, 0, 0, 24) })
local board = panel({ Name = "Standings", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 6), Size = UDim2.fromOffset(BOARD_WIDTH, 104) }, { boardTitle, boardList, sessionLabel })
board.Parent = root

-- Big enough to tap on a phone (about 74 x 44 pixels at the smallest scale).
local function button(label, color, position)
	local b = new("TextButton", {
		Text = label,
		Font = TITLE_FONT,
		TextSize = 22,
		TextColor3 = SNOW,
		BackgroundColor3 = color,
		AutoButtonColor = true,
		AnchorPoint = Vector2.new(1, 0),
		Position = position,
		Size = UDim2.fromOffset(124, 74),
	}, { corner(14) })
	stroke(SNOW, 2, 0.4).Parent = b
	return b
end
local helpButton = button("? Help", BLUE, UDim2.new(1, -144, 0, 92))
helpButton.Name = "HelpButton"
helpButton.Parent = root
local bookButton = button("Toy Book", Color3.fromRGB(170, 100, 220), UDim2.new(1, -10, 0, 92))
bookButton.Name = "BookButton"
bookButton.Parent = root
local function placeButtons()
	local y = 6 + board.Size.Y.Offset + 8
	helpButton.Position = UDim2.new(1, -144, 0, y)
	bookButton.Position = UDim2.new(1, -10, 0, y)
end

-- What to do next (bottom centre): a few words and an arrow that turns to point
-- the way. Just above it: my hearts and my power buttons.
local objectiveArrow = text({ Name = "Arrow", Font = TITLE_FONT, TextSize = 36, Text = "▲", TextColor3 = GOLD, TextWrapped = false, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 36, 0.5, 0), Size = UDim2.fromOffset(48, 48), Visible = false })
local objectiveLabel = text({ Name = "Text", Font = TITLE_FONT, TextSize = 24, Size = UDim2.new(1, -132, 1, 0), Position = UDim2.fromOffset(66, 0) })
-- during a player's very first present: "1/4" ... "4/4"
local objectiveStep = new("TextLabel", { Name = "Step", Font = TITLE_FONT, TextSize = 22, TextColor3 = NIGHT, BackgroundColor3 = GOLD, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(50, 50), Text = "1/4", Visible = false }, { corner(25) })
local objective = panel({ Name = "Objective", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -12), Size = UDim2.fromOffset(560, 64), BackgroundColor3 = NIGHT }, { objectiveArrow, objectiveLabel, objectiveStep })
local objectiveStroke = objective:FindFirstChildOfClass("UIStroke")
objective.Parent = root

local STATS_BASE_WIDTH = 176
local POWER_BUTTON = 70
local livesLabel = text({ Name = "Lives", Font = TITLE_FONT, TextSize = 28, TextColor3 = RED, RichText = true, TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(10, 5), Size = UDim2.fromOffset(160, 34) })
-- shield and the powers that work by themselves, as little pictures
local extrasLabel = text({ Name = "Extras", TextSize = 19, RichText = true, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(8, 42), Size = UDim2.fromOffset(160, 28) })
extrasLabel:SetAttribute("CanTruncate", true)
local powerRow = new("Frame", { Name = "Powers", BackgroundTransparency = 1, Position = UDim2.fromOffset(STATS_BASE_WIDTH - 4, 4), Size = UDim2.new(1, -STATS_BASE_WIDTH, 1, -8) })
local statsCard = panel({ Name = "Stats", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -82), Size = UDim2.fromOffset(STATS_BASE_WIDTH, 78) }, { livesLabel, extrasLabel, powerRow })
statsCard.Parent = root

-- Power buttons: one for every button power I own. Tap it (or press its
-- number key) and the server is asked to use it.
local POWER_KEYS = { Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Four, Enum.KeyCode.Five }
local powerButtons = {} -- [name] = { button, cover, count, squeeze }
local powerList = {} -- names in button order
local powerSignature = nil
local function usePower(name)
	local entry = powerButtons[name]
	if not entry then
		return
	end
	powerEvent:FireServer(name)
	-- a little squeeze so that the tap is felt at once
	entry.squeeze.Scale = 0.86
	TweenService:Create(entry.squeeze, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end
local function buildPowerButtons(owned)
	powerRow:ClearAllChildren()
	powerButtons, powerList = {}, {}
	local wanted = {}
	for _, name in ipairs(Config.POWER_ORDER) do
		if POWERS[name].button and (owned[name] or 0) > 0 then
			table.insert(wanted, name)
		end
	end
	-- five buttons (only with the Mythic toy) are a little smaller, so that the
	-- strip stays clear of the thumbstick on a small phone
	local size = #wanted >= 5 and 60 or POWER_BUTTON
	for _, name in ipairs(wanted) do
		local power = POWERS[name]
		do
			table.insert(powerList, name)
			local index = #powerList
			local squeeze = new("UIScale", { Scale = 1 })
			local button = new("TextButton", {
				Name = "Power_" .. name,
				Text = power.icon,
				Font = TITLE_FONT,
				TextSize = 34,
				TextColor3 = SNOW,
				BackgroundColor3 = POWER_COLORS[name] or BLUE,
				AutoButtonColor = true,
				Position = UDim2.fromOffset((index - 1) * (size + 6), (POWER_BUTTON - size) / 2),
				Size = UDim2.fromOffset(size, size),
			}, { corner(16), squeeze })
			stroke(SNOW, 2, 0.25).Parent = button
			-- how strong it is
			text({ Name = "Level", Font = TITLE_FONT, TextSize = 19, TextColor3 = NIGHT, TextWrapped = false, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 0), Size = UDim2.new(1, 0, 0, 20), Text = string.rep("★", owned[name]) }).Parent = button
			if not UserInputService.TouchEnabled then
				text({ Name = "Key", Font = TITLE_FONT, TextSize = 19, TextColor3 = NIGHT, TextWrapped = false, Position = UDim2.fromOffset(3, 0), Size = UDim2.fromOffset(18, 20), Text = tostring(index) }).Parent = button
			end
			local count = text({ Name = "Count", Font = TITLE_FONT, TextSize = 30, TextColor3 = SNOW, TextWrapped = false, Size = UDim2.fromScale(1, 1) })
			local cover = new("Frame", { Name = "Resting", BackgroundColor3 = NIGHT, BackgroundTransparency = 0.25, Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 3 }, { corner(16), count })
			count.ZIndex = 4
			cover.Parent = button
			button.Activated:Connect(function()
				usePower(name)
			end)
			button.Parent = powerRow
			powerButtons[name] = { button = button, cover = cover, count = count, squeeze = squeeze }
		end
	end
	statsCard.Size = UDim2.fromOffset(STATS_BASE_WIDTH + #powerList * (size + 6), 78)
end
UserInputService.InputBegan:Connect(function(input, typing)
	if typing or input.UserInputType ~= Enum.UserInputType.Keyboard then
		return
	end
	for index, key in ipairs(POWER_KEYS) do
		if input.KeyCode == key and powerList[index] then
			usePower(powerList[index])
		end
	end
end)

-- A big warning under the level numbers while the reindeer winds up a special move.
-- (short words at a fixed size: text that shrinks to fit was cut off on small phones)
local alert = text({ Name = "Alert", Font = TITLE_FONT, TextSize = 26, TextWrapped = false, TextColor3 = SNOW, TextStrokeColor3 = NIGHT, TextStrokeTransparency = 0, BackgroundColor3 = RED, BackgroundTransparency = 0.1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 144), Size = UDim2.fromOffset(420, 52), Visible = false, ZIndex = 18 })
corner(14).Parent = alert
alert.Parent = root
local ALERTS = {
	windup = { "STOMP! Leave the red lane!", RED },
	charge = { "CHARGE! Leave the lane!", RED },
	leapwind = { "POUNCE! Leave the ring!", Color3.fromRGB(225, 120, 40) },
	leap = { "POUNCE! Leave the ring!", Color3.fromRGB(225, 120, 40) },
	search = { "It lost you! Go go go!", GREEN },
	recover = { "It is dizzy! Go go go!", GREEN },
}

-- Toast (transient messages) -------------------------------------------------------------
-- The text shrinks (40 down to 26) rather than spill over the standings when a
-- long message meets a narrow phone.
toast = text({ Name = "Toast", Font = TITLE_FONT, TextSize = 40, TextScaled = true, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromOffset(toastWidth, TOAST_HEIGHT), TextTransparency = 1, TextStrokeTransparency = 1, TextStrokeColor3 = NIGHT, ZIndex = 20 })
new("UITextSizeConstraint", { MaxTextSize = 40, MinTextSize = 26 }).Parent = toast
toast.Parent = root
local toastToken = 0
local function showToast(message, color, seconds)
	toastToken = toastToken + 1
	local token = toastToken
	toast.Text = message
	toast.TextColor3 = color or SNOW
	toast.TextTransparency = 0
	toast.TextStrokeTransparency = 0.1
	if Settings.get("Calm") then
		toast.Size = UDim2.fromOffset(toastWidth, toastHeight)
	else
		toast.Size = UDim2.fromOffset(toastWidth * 0.8, toastHeight * 0.8)
		TweenService:Create(toast, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = UDim2.fromOffset(toastWidth, toastHeight) }):Play()
	end
	task.delay(seconds or 2.2, function()
		if token == toastToken then
			TweenService:Create(toast, TweenInfo.new(0.4), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
	end)
end

-- Time-out overlay -------------------------------------------------------------------------
local timeoutCount = text({ Name = "Count", Font = TITLE_FONT, TextSize = 120, TextColor3 = GOLD, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(300, 140) })
local timeoutOverlay = new("Frame", { Name = "Timeout", BackgroundColor3 = NIGHT, BackgroundTransparency = 0.35, Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 15 }, {
	text({ Font = TITLE_FONT, TextSize = 46, TextColor3 = SNOW, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.3), Size = UDim2.fromOffset(700, 60), Text = "TIME OUT!" }),
	timeoutCount,
	text({ TextSize = 24, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.68), Size = UDim2.fromOffset(700, 60), Text = "Catch your breath. You keep your level and your toys!" }),
})
timeoutOverlay.Parent = root

-- Toy viewport helper ------------------------------------------------------------------------
local spinning = {} -- [camera] = true
local function toyViewport(key, known)
	local viewport = new("ViewportFrame", {
		BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(210, 210, 220),
		LightColor = Color3.new(1, 1, 1),
		LightDirection = Vector3.new(-1, -2, -1),
		ImageColor3 = known and Color3.new(1, 1, 1) or Color3.new(0, 0, 0),
		ImageTransparency = known and 0 or 0.45,
	})
	local camera = new("Camera", { FieldOfView = 28 })
	camera.CFrame = CFrame.lookAt(Vector3.new(3.4, 3.4, -6), Vector3.new(0, 1.15, 0))
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	local ok = pcall(function()
		ToyModels.build(viewport, key, CFrame.new(), 1)
	end)
	if not ok then
		viewport.Visible = false
	end
	return viewport, camera
end

-- Toy reveal card ------------------------------------------------------------------------------
-- Shows the toy, how rare it is, and - in a picture and one short line - what
-- its power does and how to use it.
local REVEAL_W, REVEAL_H = 460, 392
local revealHolder = new("Frame", { Name = "ToyReveal", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.46), Size = UDim2.fromOffset(REVEAL_W, REVEAL_H), Visible = false, ZIndex = 30 })
revealHolder.Parent = root
local revealToken = 0
local function showReveal(data)
	revealToken = revealToken + 1
	local token = revealToken
	revealHolder:ClearAllChildren()
	spinning = {}
	local color = rarityColor(data.rarity)
	local card = panel({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = NIGHT, BackgroundTransparency = 0.05 }, {})
	card:FindFirstChildOfClass("UIStroke").Color = color
	card:FindFirstChildOfClass("UIStroke").Thickness = 4
	card:FindFirstChildOfClass("UIStroke").Transparency = 0
	text({ Name = "Heading", Font = TITLE_FONT, TextSize = 24, TextColor3 = data.isNew and GOLD or SNOW, Size = UDim2.new(1, 0, 0, 30), Position = UDim2.fromOffset(0, 10), Text = data.isNew and "NEW magic toy!" or "You found a magic toy!" }).Parent = card
	local viewport, camera = toyViewport(data.toy, true)
	viewport.Size = UDim2.fromOffset(150, 150)
	viewport.AnchorPoint = Vector2.new(0.5, 0)
	viewport.Position = UDim2.new(0.5, 0, 0, 40)
	viewport.Parent = card
	spinning[camera] = true
	text({ Name = "ToyName", Font = TITLE_FONT, TextSize = 30, TextColor3 = color, TextWrapped = false, Size = UDim2.new(1, -20, 0, 36), Position = UDim2.fromOffset(10, 190), Text = data.name or data.toy }).Parent = card
	local pill = new("TextLabel", { Font = TITLE_FONT, TextSize = 19, TextColor3 = NIGHT, BackgroundColor3 = color, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 228), Size = UDim2.fromOffset(150, 28), Text = string.upper(data.rarity or "") }, { corner(14) })
	pill.Parent = card
	-- what it does
	local gains = type(data.gains) == "table" and data.gains or {}
	local headline, detail = "", ""
	if #gains == 1 then
		local gain = gains[1]
		local power = POWERS[gain.power]
		if power then
			headline = string.format("%s  %s%s", power.icon, power.title, (gain.was or 0) > 0 and "  " .. string.rep("★", gain.level or 1) or "")
			detail = (gain.was or 0) > 0 and "Your power got stronger!" or power.how
		end
	elseif #gains > 1 then
		local names = {}
		for _, gain in ipairs(gains) do
			local power = POWERS[gain.power]
			if power then
				table.insert(names, power.icon .. " " .. power.title)
			end
		end
		headline = string.format("%d powers at once!", #names)
		detail = table.concat(names, "   ")
	end
	if data.heart then
		if headline == "" then
			headline, detail = "❤  +1 HEART", "You got a heart back!"
		else
			detail = detail .. "   ❤ +1"
		end
	end
	if headline == "" then
		headline, detail = "★ FULL POWER ★", "You already have all of this toy's magic."
	end
	text({ Name = "Power", Font = TITLE_FONT, TextSize = 26, TextColor3 = GOLD, TextWrapped = false, Size = UDim2.new(1, -20, 0, 34), Position = UDim2.fromOffset(10, 266), Text = headline }).Parent = card
	text({ Name = "Powers", TextSize = 20, TextColor3 = SNOW, Size = UDim2.new(1, -24, 0, 76), Position = UDim2.fromOffset(12, 304), Text = detail }).Parent = card
	card.Parent = revealHolder
	revealHolder.Visible = true
	if Settings.get("Calm") then
		revealHolder.Size = UDim2.fromOffset(REVEAL_W, REVEAL_H)
	else
		revealHolder.Size = UDim2.fromOffset(REVEAL_W * 0.6, REVEAL_H * 0.6)
		TweenService:Create(revealHolder, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = UDim2.fromOffset(REVEAL_W, REVEAL_H) }):Play()
	end
	task.delay(data.finished and 2.6 or 5.5, function()
		if token == revealToken then
			revealHolder.Visible = false
			revealHolder:ClearAllChildren()
			spinning = {}
		end
	end)
end
local function hideReveal()
	if revealHolder.Visible then
		revealToken = revealToken + 1
		revealHolder.Visible = false
		revealHolder:ClearAllChildren()
		spinning = {}
	end
end
-- Never let the card cover the view once the player is back among the reindeer.
player:GetAttributeChangedSignal("RRInArena"):Connect(function()
	if player:GetAttribute("RRInArena") == true then
		hideReveal()
	end
end)

-- Pop-up panels (help, toy book, welcome, results) ---------------------------------------------
local modal = new("Frame", { Name = "Modal", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(660, 470), Visible = false, ZIndex = 60 })
modal.Parent = root
local modalKind = nil
local function closeModal()
	modal.Visible = false
	modal:ClearAllChildren()
	modalKind = nil
end
local function openModal(kind, title, accent)
	closeModal()
	modalKind = kind
	local card = panel({ Name = "Card", Size = UDim2.fromScale(1, 1), BackgroundColor3 = NIGHT, BackgroundTransparency = 0.04 }, {})
	card:FindFirstChildOfClass("UIStroke").Color = accent or GOLD
	card:FindFirstChildOfClass("UIStroke").Transparency = 0
	card:FindFirstChildOfClass("UIStroke").Thickness = 3
	local title_ = text({ Name = "Title", Font = TITLE_FONT, TextSize = 32, TextColor3 = accent or GOLD, Size = UDim2.new(1, -160, 0, 44), Position = UDim2.fromOffset(80, 10), TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd, Text = title })
	title_:SetAttribute("CanTruncate", true)
	title_.Parent = card
	-- large enough to tap on a phone
	local close = new("TextButton", { Name = "Close", Text = "X", Font = TITLE_FONT, TextSize = 28, TextColor3 = SNOW, BackgroundColor3 = RED, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -6, 0, 6), Size = UDim2.fromOffset(66, 56) }, { corner(18) })
	close.Activated:Connect(closeModal)
	close.Parent = card
	card.Parent = modal
	modal.Visible = true
	return card
end

local openMenu -- defined with the main menu, further down

local HOW_TO = {
	{ "🎁", "Follow the arrow. Sneak up and GRAB a present!" },
	{ "🦌", "That wakes the reindeer. RUN back to the village!" },
	{ "🧰", "OPEN it at YOUR toy chest. Every toy has a magic power!" },
	{ "🏆", string.format("Beat all %d reindeer before your friends do!", LEVEL_COUNT) },
}

local LIVES_NOTE = "♥♥♥  Caught? You lose the present and a heart. Green presents are easier, red are risky, gold are for the brave - and luckier!"

local function fillHowTo(card, top, rowHeight)
	for i, row in ipairs(HOW_TO) do
		local y = top + (i - 1) * rowHeight
		new("TextLabel", { Text = row[1], Font = TITLE_FONT, TextSize = 30, TextColor3 = NIGHT, BackgroundColor3 = GOLD, Position = UDim2.fromOffset(24, y + 6), Size = UDim2.fromOffset(52, 52) }, { corner(26) }).Parent = card
		text({ TextSize = 23, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(92, y), Size = UDim2.new(1, -112, 0, rowHeight - 2), Text = row[2] }).Parent = card
	end
	text({ Name = "LivesNote", TextSize = 19, TextColor3 = Color3.fromRGB(255, 170, 178), Position = UDim2.fromOffset(20, top + #HOW_TO * rowHeight + 2), Size = UDim2.new(1, -40, 0, 70), Text = LIVES_NOTE }).Parent = card
end

local function openHelp()
	local card = openModal("help", "How to play", GOLD)
	fillHowTo(card, 60, 66)
	local back = new("TextButton", { Name = "MenuButton", Text = "Menu", Font = TITLE_FONT, TextSize = 24, TextColor3 = SNOW, BackgroundColor3 = BLUE, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 16, 1, -6), Size = UDim2.fromOffset(130, 50) }, { corner(14) })
	back.Activated:Connect(function()
		closeModal()
		openMenu()
	end)
	back.Parent = card
	text({ Name = "Sleigh", TextSize = 19, TextColor3 = Color3.fromRGB(150, 235, 175), AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -16, 1, -6), Size = UDim2.new(1, -176, 0, 50), Text = string.format("Playing with friends? You are all in the same game if you all see the same sleigh name: %s", tostring(remotes:GetAttribute("ServerName") or "?")) }).Parent = card
end

-- How the buttons work on this device.
local CONTROLS_TOUCH = {
	{ "🕹", "MOVE: slide the thumbstick on the left." },
	{ "⬆", "JUMP: the round button on the right." },
	{ "🎁", "GRAB, OPEN, PET: tap the button that pops up." },
	{ "⚡", "MAGIC: tap the big buttons next to your hearts." },
	{ "👀", "LOOK AROUND: drag a finger across the screen." },
}
local CONTROLS_KEYS = {
	{ "🕹", "MOVE: the W A S D keys, or the arrow keys." },
	{ "⬆", "JUMP: the space bar." },
	{ "🎁", "GRAB, OPEN, PET: press E when the button pops up." },
	{ "⚡", "MAGIC: press 1, 2, 3, 4 or 5 - or click the buttons." },
	{ "👀", "LOOK AROUND: hold the right mouse button and move." },
}
local function openControls()
	local card = openModal("controls", "Controls", BLUE)
	for i, row in ipairs(TOUCH and CONTROLS_TOUCH or CONTROLS_KEYS) do
		local y = 62 + (i - 1) * 62
		new("TextLabel", { Text = row[1], Font = TITLE_FONT, TextSize = 28, TextColor3 = NIGHT, BackgroundColor3 = GOLD, Position = UDim2.fromOffset(24, y + 5), Size = UDim2.fromOffset(50, 50) }, { corner(25) }).Parent = card
		text({ TextSize = 22, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(90, y), Size = UDim2.new(1, -110, 0, 60), Text = row[2] }).Parent = card
	end
	text({ Name = "Other", TextSize = 19, TextColor3 = SUB_COLOR, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -8), Size = UDim2.new(1, -40, 0, 72), Text = "With a gamepad: left stick to move, A to jump, X to grab and open. You have 2 magic sparks for every present you carry - choose your moment!" }).Parent = card
end

local SETTINGS_ROWS = {
	{ "Music", "Music", "Christmas tunes while you play." },
	{ "Sound", "Sounds", "Jingles, stomps and whooshes." },
	{ "Calm", "Fewer effects", "Less snow and sparkle, no confetti or flashing. Smoother on slow phones, gentler on the eyes." },
}
local function openSettings()
	local card = openModal("settings", "Settings", BLUE)
	for i, row in ipairs(SETTINGS_ROWS) do
		local y = 62 + (i - 1) * 108
		text({ Name = row[1] .. "Name", Font = TITLE_FONT, TextSize = 28, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false, Position = UDim2.fromOffset(28, y), Size = UDim2.fromOffset(400, 36), Text = row[2] }).Parent = card
		text({ Name = row[1] .. "About", TextSize = 19, TextColor3 = SUB_COLOR, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(28, y + 38), Size = UDim2.fromOffset(420, 66), Text = row[3] }).Parent = card
		local toggle = new("TextButton", { Name = "Toggle_" .. row[1], Font = TITLE_FONT, TextSize = 30, TextColor3 = SNOW, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -28, 0, y + 8), Size = UDim2.fromOffset(160, 72) }, { corner(18) })
		stroke(SNOW, 2, 0.4).Parent = toggle
		local function paint()
			local on = Settings.get(row[1])
			toggle.Text = on and "ON" or "OFF"
			toggle.BackgroundColor3 = on and GREEN or Color3.fromRGB(86, 98, 122)
		end
		toggle.Activated:Connect(function()
			Settings.set(row[1], not Settings.get(row[1]))
			paint()
			Sfx.tick()
		end)
		paint()
		toggle.Parent = card
	end
	text({ Name = "Note", TextSize = 19, TextColor3 = DIM, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -8), Size = UDim2.new(1, -40, 0, 52), Text = "These switches are for this visit, on this device. They change nothing about the race." }).Parent = card
end

local LIFETIME = {
	{ "RacesPlayed", "Races" },
	{ "Wins", "Wins" },
	{ "PresentsOpened", "Presents" },
	{ "Escapes", "Escapes" },
	{ "TimesCaught", "Caught" },
}

local function openBook()
	local card = openModal("book", "My Toy Book", Color3.fromRGB(200, 140, 255))
	local found = 0
	local columns = 5
	local cellW, cellH = 118, 128
	-- any number of toys: the page scrolls (swipe or mouse wheel)
	local page = new("ScrollingFrame", {
		Name = "Page",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(14, 60),
		Size = UDim2.new(1, -28, 0, 300),
		CanvasSize = UDim2.fromOffset(0, math.ceil(#Config.TOYS / columns) * (cellH + 6) + 34 + math.ceil(#Config.TROPHIES / 2) * 78),
		ScrollBarThickness = 10,
		ScrollBarImageColor3 = SNOW,
		ScrollingDirection = Enum.ScrollingDirection.Y,
	})
	for i, toy in ipairs(Config.TOYS) do
		local count = player:GetAttribute("RRLife_Toy_" .. toy.key) or 0
		local known = count > 0
		if known then
			found = found + 1
		end
		local col, rowIndex = (i - 1) % columns, math.floor((i - 1) / columns)
		local cell = panel({ Name = "Toy_" .. toy.key, Position = UDim2.fromOffset(2 + col * (cellW + 6), 2 + rowIndex * (cellH + 6)), Size = UDim2.fromOffset(cellW, cellH), BackgroundColor3 = PANEL }, {})
		cell:FindFirstChildOfClass("UIStroke").Color = known and rarityColor(toy.rarity) or DIM
		local viewport = toyViewport(toy.key, known)
		viewport.Size = UDim2.fromOffset(62, 62)
		viewport.AnchorPoint = Vector2.new(0.5, 0)
		viewport.Position = UDim2.new(0.5, 0, 0, 2)
		viewport.Parent = cell
		local icons = {}
		for _, give in ipairs(toy.gives) do
			local power = POWERS[give[1]]
			if power then
				table.insert(icons, power.icon)
			end
		end
		local name = text({ Name = "ToyName", TextSize = 19, TextColor3 = known and SNOW or DIM, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(3, 62), Size = UDim2.new(1, -6, 0, 40), Text = known and toy.name or "???" })
		name:SetAttribute("CanTruncate", true)
		name.Parent = cell
		local line = text({ Name = "Rarity", TextSize = 19, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd, TextColor3 = known and rarityColor(toy.rarity) or DIM, Position = UDim2.fromOffset(3, 102), Size = UDim2.new(1, -6, 0, 24), Text = known and string.format("%s x%d", table.concat(icons, ""), count) or toy.rarity })
		line:SetAttribute("CanTruncate", true)
		line.Parent = cell
		cell.Parent = page
	end
	-- trophies, under the toys on the same scrolling page: pictures only, no powers
	local top = math.ceil(#Config.TOYS / columns) * (cellH + 6) + 4
	local held = 0
	for _, trophy in ipairs(Config.TROPHIES) do
		if (player:GetAttribute("RRLife_Ach_" .. trophy.key) or 0) > 0 then
			held = held + 1
		end
	end
	text({ Name = "TrophyTitle", Font = TITLE_FONT, TextSize = 21, TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(6, top), Size = UDim2.new(1, -24, 0, 26), Text = string.format("Trophies  %d of %d", held, #Config.TROPHIES) }).Parent = page
	for i, trophy in ipairs(Config.TROPHIES) do
		local has = (player:GetAttribute("RRLife_Ach_" .. trophy.key) or 0) > 0
		local col, rowIndex = (i - 1) % 2, math.floor((i - 1) / 2)
		local cell = panel({ Name = "Trophy_" .. trophy.key, Position = UDim2.fromOffset(2 + col * 310, top + 30 + rowIndex * 78), Size = UDim2.fromOffset(304, 72), BackgroundColor3 = PANEL }, {})
		cell:FindFirstChildOfClass("UIStroke").Color = has and GOLD or DIM
		text({ Name = "Icon", TextSize = 34, TextTransparency = has and 0 or 0.6, Position = UDim2.fromOffset(4, 10), Size = UDim2.fromOffset(52, 52), Text = trophy.icon }).Parent = cell
		text({ Name = "TrophyName", Font = TITLE_FONT, TextSize = 19, TextColor3 = has and SNOW or DIM, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false, Position = UDim2.fromOffset(60, 3), Size = UDim2.new(1, -66, 0, 24), Text = trophy.name }).Parent = cell
		text({ Name = "TrophyText", TextSize = 19, TextColor3 = has and GOLD or DIM, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(60, 26), Size = UDim2.new(1, -66, 0, 44), Text = trophy.text }).Parent = cell
		cell.Parent = page
	end
	page.Parent = card
	local parts = { string.format("Found %d of %d toys", found, #Config.TOYS) }
	for _, entry in ipairs(LIFETIME) do
		table.insert(parts, string.format("%s %d", entry[2], player:GetAttribute("RRLife_" .. entry[1]) or 0))
	end
	local best = player:GetAttribute("RRLife_BestTime")
	if best then
		table.insert(parts, string.format("Best %d:%02d", math.floor(best / 60), math.floor(best % 60)))
	end
	text({ Name = "Lifetime", TextSize = 19, TextColor3 = SNOW, Position = UDim2.fromOffset(16, 366), Size = UDim2.new(1, -32, 0, 48), Text = table.concat(parts, "  ·  ") }).Parent = card
	text({ Name = "Note", TextSize = 19, TextColor3 = DIM, Position = UDim2.fromOffset(16, 416), Size = UDim2.new(1, -32, 0, 48), Text = "Just for fun: every race starts equal for everyone. " .. (remotes:GetAttribute("Saving") and "Your book is saved between visits." or "Your book is kept for this visit.") }).Parent = card
end

local function openWelcome()
	local card = openModal("welcome", "Welcome to Reindeer Run!", GREEN)
	fillHowTo(card, 60, 66)
	local go = new("TextButton", { Name = "GotIt", Text = "Got it!", Font = TITLE_FONT, TextSize = 26, TextColor3 = SNOW, BackgroundColor3 = GREEN, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -6), Size = UDim2.fromOffset(240, 60) }, { corner(16) })
	go.Activated:Connect(closeModal)
	go.Parent = card
end

helpButton.Activated:Connect(function()
	if modalKind == "help" then
		closeModal()
	else
		openHelp()
	end
end)
bookButton.Activated:Connect(function()
	if modalKind == "book" then
		closeModal()
	else
		openBook()
	end
end)
-- Lets other client scripts (and the automated tests) open or close a panel.
local openResults
local closeMenu
local playNow
local openPanel = Instance.new("BindableEvent")
openPanel.Name = "OpenPanel"
openPanel.Event:Connect(function(kind)
	if kind == "help" then
		openHelp()
	elseif kind == "book" then
		openBook()
	elseif kind == "welcome" then
		openWelcome()
	elseif kind == "results" then
		openResults()
	elseif kind == "controls" then
		openControls()
	elseif kind == "settings" then
		openSettings()
	elseif kind == "menu" then
		closeModal()
		openMenu()
	elseif kind == "play" then
		playNow() -- the same thing the PLAY NOW button does
	else
		closeModal()
		closeMenu()
	end
end)
openPanel.Parent = gui

-- Results --------------------------------------------------------------------------------------
local confettiFolder = new("Frame", { Name = "Confetti", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 35, ClipsDescendants = true })
confettiFolder.Parent = root
local function confetti(amount)
	if Settings.get("Calm") then
		return
	end
	local colors = { RED, GREEN, GOLD, BLUE, SNOW, Color3.fromRGB(255, 140, 220) }
	for i = 1, amount do
		local piece = new("Frame", {
			BackgroundColor3 = colors[(i % #colors) + 1],
			BorderSizePixel = 0,
			Size = UDim2.fromOffset(math.random(8, 16), math.random(8, 16)),
			Position = UDim2.new(math.random(), 0, -0.05 - math.random() * 0.3, 0),
			Rotation = math.random(0, 360),
			ZIndex = 35,
		})
		piece.Parent = confettiFolder
		local tween = TweenService:Create(piece, TweenInfo.new(2.2 + math.random() * 2, Enum.EasingStyle.Sine, Enum.EasingDirection.In), {
			Position = UDim2.new(piece.Position.X.Scale + (math.random() - 0.5) * 0.2, 0, 1.1, 0),
			Rotation = piece.Rotation + math.random(-360, 360),
		})
		tween.Completed:Connect(function()
			piece:Destroy()
		end)
		tween:Play()
	end
end

function openResults()
	local practice = remotes:GetAttribute("Practice")
	local winner = remotes:GetAttribute("WinnerName") or ""
	local timeUp = remotes:GetAttribute("EndReason") == "TimeUp"
	local title = timeUp and "Time's up!" or (practice and "Practice complete!" or (winner .. " wins!"))
	local card = openModal("results", title, GOLD)
	local standings = {}
	pcall(function()
		standings = HttpService:JSONDecode(remotes:GetAttribute("Standings") or "[]")
	end)
	local medals = { "1st", "2nd", "3rd", "4th", "5th", "6th" }
	for i, row in ipairs(standings) do
		if i > 6 then
			break
		end
		local y = 64 + (i - 1) * 52
		local line = panel({ Position = UDim2.fromOffset(40, y), Size = UDim2.new(1, -80, 0, 46), BackgroundColor3 = i == 1 and Color3.fromRGB(96, 78, 24) or PANEL }, {})
		text({ Font = TITLE_FONT, TextSize = 24, TextColor3 = i == 1 and GOLD or SNOW, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(14, 0), Size = UDim2.fromOffset(70, 46), Text = medals[i] or tostring(i) }).Parent = line
		local who = text({ Font = TITLE_FONT, TextSize = 22, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, TextWrapped = false, Position = UDim2.fromOffset(86, 0), Size = UDim2.new(1, -330, 1, 0), Text = tostring(row.name) })
		who:SetAttribute("CanTruncate", true)
		who.Parent = line
		text({ TextSize = 19, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.new(1, -244, 0, 0), Size = UDim2.fromOffset(230, 46), Text = string.format("%d/%d levels   %d toys", row.completed or 0, LEVEL_COUNT, row.toys or 0) }).Parent = line
		line.Parent = card
	end
	if timeUp then
		text({ Name = "Why", TextSize = 19, TextColor3 = SNOW, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -44), Size = UDim2.new(1, -40, 0, 48), Text = string.format("Nobody beat all %d reindeer in time, so there is no winner. This is how far everyone got.", LEVEL_COUNT) }).Parent = card
	end
	text({ Name = "Next", Font = TITLE_FONT, TextSize = 22, TextColor3 = SNOW, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -12), Size = UDim2.new(1, -40, 0, 30), Text = "" }).Parent = card
	if timeUp then
		Sfx.results()
	elseif remotes:GetAttribute("WinnerId") == player.UserId and not practice then
		confetti(140)
		Sfx.win()
		task.delay(1.2, confetti, 80)
	else
		confetti(30)
		Sfx.results()
	end
end

-- Refresh -------------------------------------------------------------------------------------------
local OBJECTIVES = {
	GetReady = { "Get ready! The race is about to start.", BLUE },
	GoToRegion = { "Follow the arrow to %s!", BLUE },
	GrabPresent = { "Sneak up and GRAB a present!", GOLD },
	Run = { "RUN back to the village!", RED },
	Hiding = { "Shh! You are hidden...", GREEN },
	OpenPresent = { "SAFE! Open it at YOUR toy chest!", GREEN },
	Timeout = { "Time out... back soon!", DIM },
	Spectate = { "You are next in line. Cheer them on!", DIM },
	Results = { "What a race!", GOLD },
	None = { "Welcome to Reindeer Run!", SNOW },
}
-- objectives where the arrow should point somewhere
local ARROW_FOR = { GoToRegion = true, GrabPresent = true, Run = true, OpenPresent = true }

local function now()
	return workspace:GetServerTimeNow()
end

local function secondsLeft()
	return math.max(0, math.ceil((remotes:GetAttribute("Deadline") or 0) - now()))
end

-- Which of the players here are my Roblox friends? Asked once per player, from
-- Roblox itself; shown as a little mark in the standings and listed in the menu.
local friendOf = {} -- [UserId] = true / false
local function isFriend(other)
	if other == player then
		return false
	end
	local known = friendOf[other.UserId]
	if known == nil then
		friendOf[other.UserId] = false
		task.spawn(function()
			local ok, result = pcall(function()
				return player:IsFriendsWithAsync(other.UserId)
			end)
			if not ok then
				ok, result = pcall(function()
					return (player :: any):IsFriendsWith(other.UserId)
				end)
			end
			if ok and result == true then
				friendOf[other.UserId] = true
			end
		end)
		return false
	end
	return known
end
local FRIEND_MARK = "🤝 "

-- The AI racers that are here (the server lists them; they are not Roblox players).
local rivalRows, rivalJson = {}, nil
local function rivalList()
	local json = remotes:GetAttribute("Rivals") or "[]"
	if json ~= rivalJson then
		rivalJson = json
		local ok, rows = pcall(function()
			return HttpService:JSONDecode(json)
		end)
		rivalRows = ok and type(rows) == "table" and rows or {}
	end
	return rivalRows
end
-- In the narrow standings an AI racer is "AI Frost", in pale blue: the letters
-- come first, so they are still there when a long name is cut short.
local AI_MARK = "AI "

local boardRows = {}
local boardSignature = nil
local function refreshBoard(phase)
	-- one line for everybody: people first read from their attributes, AI racers from the server's list
	local everyone = Players:GetPlayers()
	local entries = {}
	for _, other in ipairs(everyone) do
		table.insert(entries, {
			key = other.Name,
			name = (isFriend(other) and FRIEND_MARK or "") .. other.DisplayName,
			me = other == player,
			racing = other:GetAttribute("RRRacing") == true,
			slot = other:GetAttribute("RRSlot") or 0,
			completed = other:GetAttribute("RRCompleted") or 0,
			lives = other:GetAttribute("RRLives") or 0,
		})
	end
	local rivals = rivalList()
	for _, row in ipairs(rivals) do
		table.insert(entries, {
			key = "AI_" .. tostring(row.name),
			name = AI_MARK .. (string.gsub(tostring(row.name), " %(AI%)$", "")),
			ai = true,
			racing = row.racing == true,
			slot = tonumber(row.slot) or 0,
			completed = tonumber(row.completed) or 0,
			lives = tonumber(row.lives) or 0,
		})
	end
	local racing = phase == "Racing" or phase == "Results"
	-- racers first, in race order; then anyone who is waiting for a turn
	for index, entry in ipairs(entries) do
		entry.order = index
	end
	if racing then
		table.sort(entries, function(a, b)
			if a.racing ~= b.racing then
				return a.racing
			end
			if a.racing and a.completed ~= b.completed then
				return a.completed > b.completed
			end
			if a.racing and a.slot ~= b.slot then
				return a.slot < b.slot
			end
			return a.order < b.order
		end)
	end
	boardTitle.Text = phase == "Racing" and (remotes:GetAttribute("Practice") and "PRACTICE RUN" or "RACE STANDINGS") or "PLAYERS"
	local here = string.format("%d here", #everyone)
	if #rivals > 0 then
		here = here .. string.format(" + %d AI", #rivals)
	end
	sessionLabel.Text = string.format("%s %s · %s", remotes:GetAttribute("PrivateServer") and "Private" or "Sleigh", tostring(remotes:GetAttribute("ServerName") or "?"), here)
	-- only rebuild the rows when something they show has changed
	-- rows 34 high with 4 between them where there is room; lower (never under 24: the text is 19) on a short screen
	local rowCount = math.clamp(#entries, 1, 8)
	local rowPitch = math.clamp(math.floor((boardRoom - (6 + 66 + 8 + 74)) / rowCount), 27, 38)
	local rowHeight = rowPitch - (rowPitch < 38 and 3 or 4)
	local signature = { phase, tostring(remotes:GetAttribute("Practice")), tostring(rowPitch) }
	for _, entry in ipairs(entries) do
		signature[#signature + 1] = string.format("%s:%s:%s:%s:%s:%s", entry.key, tostring(entry.racing), tostring(entry.slot), tostring(entry.completed), tostring(entry.lives), entry.name)
	end
	local joined = table.concat(signature, "|")
	if joined == boardSignature then
		return
	end
	boardSignature = joined
	for _, row in ipairs(boardRows) do
		row:Destroy()
	end
	boardRows = {}
	for i, entry in ipairs(entries) do
		if i > 8 then
			break
		end
		local slot = entry.slot
		local colorTriple = Config.BASE_COLORS[((math.max(slot, 1) - 1) % #Config.BASE_COLORS) + 1]
		local color = slot > 0 and Color3.fromRGB(colorTriple[1], colorTriple[2], colorTriple[3]) or DIM
		local row = new("Frame", { Name = "Row_" .. entry.key, LayoutOrder = i, BackgroundColor3 = entry.me and Color3.fromRGB(50, 80, 120) or NIGHT, BackgroundTransparency = 0.3, Size = UDim2.new(1, 0, 0, rowHeight) }, { corner(8) })
		row:SetAttribute("AI", entry.ai == true)
		new("Frame", { BackgroundColor3 = color, Position = UDim2.fromOffset(6, (rowHeight - 16) / 2), Size = UDim2.fromOffset(16, 16) }, { corner(8) }).Parent = row
		local who = text({ Name = "Who", TextSize = 19, TextColor3 = entry.ai and Color3.fromRGB(168, 216, 255) or SNOW, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, TextWrapped = false, Position = UDim2.fromOffset(28, 0), Size = UDim2.new(1, -134, 1, 0), Text = entry.name })
		who:SetAttribute("CanTruncate", true)
		who.Parent = row
		local detail = ""
		if entry.racing then
			detail = string.format('%d/%d <font color="#FF5A6A">%s</font>', entry.completed, LEVEL_COUNT, string.rep("♥", entry.lives))
		elseif phase == "Racing" then
			detail = "next race"
		end
		text({ Name = "Detail", TextSize = 19, RichText = true, TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.new(1, -106, 0, 0), Size = UDim2.fromOffset(102, rowHeight), Text = detail }).Parent = row
		row.Parent = boardList
		table.insert(boardRows, row)
	end
	boardLayout.Padding = UDim.new(0, rowPitch - rowHeight)
	board.Size = UDim2.fromOffset(BOARD_WIDTH, 66 + math.max(1, #boardRows) * rowPitch)
	placeButtons()
end

-- Main menu -------------------------------------------------------------------------------------
-- A dark sheet over the game with the menu card on top of it. Pop-up panels
-- (how to play, controls, settings) open above the menu.
local menuShade = new("Frame", { Name = "Menu", Active = true, BackgroundColor3 = NIGHT, BackgroundTransparency = 0.1, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 50 })
menuShade.Parent = root
local menuCard = new("Frame", { Name = "MenuCard", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(660, 466), Visible = false, ZIndex = 51 })
menuCard.Parent = root
text({ Name = "Logo", Font = TITLE_FONT, TextSize = 70, TextColor3 = GOLD, TextStrokeColor3 = RED, TextStrokeTransparency = 0, TextWrapped = false, Position = UDim2.fromOffset(0, 0), Size = UDim2.new(1, 0, 0, 80), Text = "REINDEER RUN" }).Parent = menuCard
text({ Name = "Tagline", TextSize = 22, TextWrapped = false, Position = UDim2.fromOffset(0, 80), Size = UDim2.new(1, 0, 0, 28), Text = "A Christmas race for presents and magic toys!" }).Parent = menuCard
local menuStatus = text({ Name = "Status", Font = TITLE_FONT, TextSize = 22, TextColor3 = Color3.fromRGB(150, 235, 175), TextWrapped = false, Position = UDim2.fromOffset(0, 110), Size = UDim2.new(1, 0, 0, 28) })
menuStatus.Parent = menuCard
local function menuButton(name, label, color, x, y, width, height, textSize)
	local b = new("TextButton", { Name = name, Text = label, Font = TITLE_FONT, TextSize = textSize, TextColor3 = SNOW, TextWrapped = false, BackgroundColor3 = color, AutoButtonColor = true, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, x, 0, y), Size = UDim2.fromOffset(width, height) }, { corner(18) })
	stroke(SNOW, 3, 0.25).Parent = b
	b.Parent = menuCard
	return b
end
local playButton = menuButton("PlayNow", "PLAY NOW", GREEN, 0, 144, 400, 88, 44)
local friendsButton = menuButton("PlayWithFriends", "PLAY WITH FRIENDS", BLUE, 0, 242, 400, 62, 26)
local menuNote = text({ Name = "FriendsNote", TextSize = 19, TextColor3 = SUB_COLOR, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(16, 308), Size = UDim2.new(1, -32, 0, 48) })
menuNote:SetAttribute("CanTruncate", true) -- a long list of friends' names
menuNote.Parent = menuCard
local howButton = menuButton("HowToPlay", "How to play", Color3.fromRGB(170, 100, 220), -222, 362, 206, 60, 24)
local controlsButton = menuButton("Controls", "Controls", Color3.fromRGB(60, 140, 150), 0, 362, 206, 60, 24)
local settingsButton = menuButton("Settings", "Settings", Color3.fromRGB(96, 108, 136), 222, 362, 206, 60, 24)
local menuFoot = text({ Name = "Foot", TextSize = 19, TextColor3 = DIM, TextWrapped = false, Position = UDim2.fromOffset(0, 432), Size = UDim2.new(1, 0, 0, 26) })
menuFoot.Parent = menuCard

local menuOpen = false
local inviteNote = nil -- shown instead of the list of friends after the invite button was pressed
function openMenu()
	menuOpen = true
	menuShade.Visible = true
	menuCard.Visible = true
	gui:SetAttribute("MenuOpen", true)
end
function closeMenu()
	menuOpen = false
	menuShade.Visible = false
	menuCard.Visible = false
	gui:SetAttribute("MenuOpen", false)
end
function playNow()
	Sfx.go()
	closeModal()
	closeMenu()
end
playButton.Activated:Connect(playNow)
-- Roblox's own invitation window: Roblox decides who may be invited and who
-- may accept, with every age, privacy and parental setting applied by Roblox.
local canInvite = nil
task.spawn(function()
	local ok, result = pcall(function()
		return SocialService:CanSendGameInviteAsync(player)
	end)
	canInvite = ok and result == true
end)
friendsButton.Activated:Connect(function()
	Sfx.tick()
	if canInvite then
		local ok = pcall(function()
			SocialService:PromptGameInvite(player)
		end)
		inviteNote = ok and "Pick friends in the Roblox window. They join YOUR game - look for them in the list on the right!" or nil
		if ok then
			return
		end
	end
	inviteNote = "Invitations are not switched on for this account. Friends can still join from their Roblox Friends list - or ask a grown-up to help."
end)
howButton.Activated:Connect(openHelp)
controlsButton.Activated:Connect(openControls)
settingsButton.Activated:Connect(openSettings)

local function refreshMenu(phase, racing)
	if phase == "Countdown" then
		menuStatus.Text = string.format("The next race starts in %d", secondsLeft())
	elseif phase == "Racing" then
		menuStatus.Text = racing and "Your race is on - jump in!" or "A race is on. You are in the next one!"
	elseif phase == "Results" then
		menuStatus.Text = string.format("The next race starts in %d", secondsLeft() + Config.COUNTDOWN_SECONDS)
	else
		menuStatus.Text = "Getting the sleigh ready..."
	end
	local everyone = Players:GetPlayers()
	local friends = {}
	for _, other in ipairs(everyone) do
		if isFriend(other) then
			table.insert(friends, other.DisplayName)
		end
	end
	if inviteNote then
		menuNote.Text = inviteNote
	elseif #friends > 0 then
		menuNote.Text = FRIEND_MARK .. "Friends in this game: " .. table.concat(friends, ", ")
	elseif #everyone > 1 then
		menuNote.Text = string.format("%d players are here. Race them - or invite your friends!", #everyone)
	elseif remotes:GetAttribute("RivalsOn") == true then
		menuNote.Text = "Nobody else is here yet, so you race the AI racers (computer players, marked AI). Friends can join any time!"
	else
		menuNote.Text = "Nobody else is here yet: you get a practice run. Invite a friend to race!"
	end
	menuFoot.Text = string.format("%s %s  ·  %d of %d players  ·  v%s", remotes:GetAttribute("PrivateServer") and "Private server" or "Sleigh", tostring(remotes:GetAttribute("ServerName") or "?"), #everyone, remotes:GetAttribute("ServerSize") or Config.MAX_RACERS, tostring(remotes:GetAttribute("Version") or Config.VERSION))
end

-- A player's first present on this visit is a guided one: numbered steps, and
-- words that name the button to press on this device.
local firstRun = true
local FIRST_STEP = { GoToRegion = 1, GrabPresent = 2, Run = 3, Hiding = 3, OpenPresent = 4 }
local FIRST_TEXT = {
	GrabPresent = TOUCH and "Walk up to a present and tap GRAB!" or "Walk up to a present and press E!",
	Run = "It is awake! RUN to the village!",
	OpenPresent = TOUCH and "SAFE! Tap OPEN at YOUR toy chest!" or "SAFE! Press E at YOUR toy chest!",
}
local tipped = {}
local trophiesWaiting = 0

local function tipOnce(key, delay, message)
	if tipped[key] then
		return
	end
	tipped[key] = true
	task.delay(delay, function()
		showToast(message, GOLD, 4.5)
	end)
end

local lastPhase = nil
local lastCountdownTick = nil
local welcomed = false
local function refresh()
	local phase = remotes:GetAttribute("Phase") or "Waiting"
	local racing = player:GetAttribute("RRRacing") == true
	local level = math.clamp(player:GetAttribute("RRLevel") or 1, 1, LEVEL_COUNT)
	local completed = player:GetAttribute("RRCompleted") or 0
	local lives = player:GetAttribute("RRLives") or Config.LIVES
	local objectiveKey = player:GetAttribute("RRObjective") or "None"
	local practice = remotes:GetAttribute("Practice") == true

	if phase ~= lastPhase then
		if phase == "Results" then
			hideReveal() -- the results board takes over the middle of the screen
			openResults()
		elseif lastPhase == "Results" and modalKind == "results" then
			closeModal()
		end
		if phase == "Racing" then
			if modalKind == "welcome" then
				closeModal()
			end
			Sfx.go()
			if racing then
				showToast(practice and "Practice run - GO!" or "GO GO GO!", GOLD, 1.8)
			end
		end
		if not welcomed then
			-- the main menu greets a new arrival, whatever the game is doing
			-- (automated test sessions drive the screen themselves)
			welcomed = true
			if remotes:GetAttribute("TestMode") ~= true or remotes:GetAttribute("TestMenu") == true then
				openMenu()
			end
		end
		lastPhase = phase
	end
	if menuOpen then
		refreshMenu(phase, racing)
	end
	if completed > 0 then
		firstRun = false
	end

	-- banner
	if phase == "Countdown" then
		local left = secondsLeft()
		bannerTitle.Text = string.format("Race starts in %d", left)
		if #Players:GetPlayers() > 1 then
			bannerSub.Text = "Get ready to run!"
		elseif remotes:GetAttribute("RivalsOn") == true then
			bannerSub.Text = "Get ready to race the AI racers!"
		else
			bannerSub.Text = "On your own? You get a practice run."
		end
		if left <= 3 and left > 0 and lastCountdownTick ~= left then
			lastCountdownTick = left
			Sfx.tick()
		end
	elseif phase == "Racing" then
		if racing then
			bannerTitle.Text = string.format("Level %d of %d:  %s", level, LEVEL_COUNT, string.upper(LEVELS[level].name))
			bannerSub.Text = LEVELS[level].place .. " - " .. LEVELS[level].blurb
		else
			bannerTitle.Text = "Race in progress"
			bannerSub.Text = "You are in the next race!"
		end
		-- the last two minutes of a race that is running out of time
		local endsAt = remotes:GetAttribute("RaceEndsAt") or 0
		local left = endsAt > 0 and math.max(0, math.ceil(endsAt - now())) or nil
		if left and left <= 120 then
			bannerSub.Text = string.format("Time left  %d:%02d", math.floor(left / 60), left % 60)
			bannerSub.TextColor3 = left <= 30 and RED or GOLD
		else
			bannerSub.TextColor3 = SUB_COLOR
		end
	elseif phase == "Results" then
		bannerSub.TextColor3 = SUB_COLOR
		if remotes:GetAttribute("EndReason") == "TimeUp" then
			bannerTitle.Text = "Time's up!"
		else
			bannerTitle.Text = practice and "Practice complete!" or ((remotes:GetAttribute("WinnerName") or "") .. " wins!")
		end
		bannerSub.Text = string.format("Next race in %d", secondsLeft())
		local card = modal:FindFirstChild("Card")
		local nextLabel = modalKind == "results" and card and card:FindFirstChild("Next")
		if nextLabel then
			nextLabel.Text = string.format("Next race in %d ...", secondsLeft())
		end
	else
		bannerTitle.Text = "Reindeer Run"
		bannerSub.Text = "Waiting for players..."
	end

	-- level track
	for i, pip in ipairs(pips) do
		local done = racing and i <= completed
		local current = racing and phase == "Racing" and i == level and not done
		pip.label.Text = done and "✓" or tostring(i)
		pip.label.BackgroundColor3 = done and GOLD or (current and RED or NIGHT)
		pip.label.TextColor3 = done and NIGHT or (current and SNOW or DIM)
		pip.ring.Color = done and GOLD or (current and SNOW or DIM)
		pip.ring.Thickness = current and 3 or 2
	end
	track.Visible = phase == "Racing" or phase == "Results"

	-- stats: hearts, shield, the powers that work by themselves, and the power buttons
	statsCard.Visible = racing and (phase == "Racing" or phase == "Results")
	livesLabel.Text = string.rep("♥", lives) .. '<font color="#51607A">' .. string.rep("♥", math.max(0, Config.LIVES - lives)) .. "</font>"
	local owned = parsePairs(player:GetAttribute("RRPowers"))
	local extras = {}
	local sparks = player:GetAttribute("RRSparks") or Config.MAGIC_PER_PRESENT
	local hasMagic = (owned.Shield or 0) > 0
	for name in pairs(owned) do
		if POWERS[name] and POWERS[name].button then
			hasMagic = true
		end
	end
	if hasMagic then
		-- magic sparks, beside the hearts: how many more powers may be used on this present
		livesLabel.Text = livesLabel.Text .. string.format(' <font color="%s">%s%d</font>', sparks > 0 and "#FFD250" or "#51607A", POWERS.Spark.icon, sparks)
	end
	local shield = player:GetAttribute("RRShield") or 0
	if (owned.Shield or 0) > 0 then
		table.insert(extras, string.format('<font color="%s">%s%d</font>', shield > 0 and "#FFD250" or "#51607A", POWERS.Shield.icon, shield))
	end
	for _, name in ipairs({ "Swift", "HeadStart", "Trail" }) do
		if (owned[name] or 0) > 0 then
			table.insert(extras, string.format("%s%d", POWERS[name].icon, owned[name]))
		end
	end
	local toyCount = 0
	for _ in string.gmatch(player:GetAttribute("RRToys") or "", "[^,]+") do
		toyCount = toyCount + 1
	end
	if #extras == 0 then
		table.insert(extras, string.format('<font color="#96A5BE">Toys %d</font>', toyCount))
	end
	extrasLabel.Text = table.concat(extras, " ")
	local signature = player:GetAttribute("RRPowers") or ""
	if signature ~= powerSignature then
		powerSignature = signature
		buildPowerButtons(owned)
	end
	local resting = parsePairs(player:GetAttribute("RRResting"))
	local spent = sparks <= 0 and player:GetAttribute("RRCarry") == "Carrying"
	for name, entry in pairs(powerButtons) do
		local left = (resting[name] or 0) - now()
		entry.cover.Visible = left > 0 or spent
		if left > 0 then
			entry.count.Text = tostring(math.ceil(left))
		elseif spent then
			entry.count.Text = "-" -- no magic sparks left for this present
		end
	end

	-- objective
	local info = OBJECTIVES[objectiveKey] or OBJECTIVES.None
	local guided = firstRun and racing and phase == "Racing" and completed == 0
	local step = guided and FIRST_STEP[objectiveKey] or nil
	objectiveStep.Visible = step ~= nil
	if step then
		objectiveStep.Text = string.format("%d/4", step)
	end
	if objectiveKey == "GoToRegion" then
		objectiveLabel.Text = string.format(info[1], string.upper(LEVELS[level].name))
	else
		objectiveLabel.Text = guided and FIRST_TEXT[objectiveKey] or info[1]
	end
	objectiveLabel.TextColor3 = info[2]
	objectiveArrow.TextColor3 = info[2]
	if objectiveStroke then
		objectiveStroke.Color = info[2]
		objectiveStroke.Transparency = 0.1
	end

	-- warning while the reindeer winds up a special move at ME
	local warning = racing and phase == "Racing" and ALERTS[player:GetAttribute("RRDanger") or ""] or nil
	alert.Visible = warning ~= nil
	if warning then
		alert.Text = warning[1]
		alert.BackgroundColor3 = warning[2]
	end

	-- time-out overlay
	local timeoutUntil = player:GetAttribute("RRTimeoutUntil") or 0
	local inTimeout = racing and phase == "Racing" and timeoutUntil > 0
	timeoutOverlay.Visible = inTimeout
	if inTimeout then
		timeoutCount.Text = tostring(math.max(0, math.ceil(timeoutUntil - now())))
	end

	refreshBoard(phase)
end

-- Notifications -----------------------------------------------------------------------------------
local DENIED = {
	NotYourBase = "That is not your workshop!",
	AlreadyTaken = "Someone already grabbed that one!",
	AlreadyCarrying = "You can only carry one present!",
	TooFar = "Get a little closer!",
	TimedOut = "Wait for your time-out to finish.",
	NoSecuredPresent = "Bring a present here first!",
	NotARacer = "You are next in line!",
	NotRacing = "The race has not started yet.",
	WrongRegion = "That present is for another level. Follow the arrow!",
	NoSuchPresent = "That one is gone. Find another!",
	NothingChasing = "Save that for when the reindeer is chasing you!",
	NoSparks = "No magic sparks left for this present!",
	ReindeerAsleep = "The reindeer is asleep. Save it for the chase!",
}

local TIER_GRAB = {
	green = { "Got it! RUN!", GOLD },
	red = { "A RED one! RUN!", Color3.fromRGB(255, 120, 130) },
	gold = { "A GOLDEN one! RUN!!", GOLD },
}
local POWER_TOAST = {
	Zoom = "ZOOM!",
	Dash = "WHOOSH!",
	Decoy = "Decoy out! Keep running!",
	Freeze = "Brrr! The reindeer is slow!",
	Lullaby = "Hush-a-bye... it nods off! RUN!",
}

local counts = {} -- how many of each notification arrived (read by the automated test)
notifyEvent.OnClientEvent:Connect(function(kind, data)
	data = data or {}
	counts[kind] = (counts[kind] or 0) + 1
	gui:SetAttribute("Notify_" .. kind, counts[kind])
	if kind == "RaceStart" then
		if data.racing == false then
			showToast("Race started - you are in the next one!", SNOW, 2.5)
		elseif data.back then
			showToast("Welcome back! Carry on where you were.", GREEN, 3)
		elseif data.late then
			showToast("You joined the race - GO!", GOLD, 3)
		end
	elseif kind == "RacerJoined" then
		Sfx.tick()
		showToast((data.name or "A friend") .. (data.back and " is back in the race!" or " joined the race!"), data.bot and BLUE or GREEN, 2.6)
	elseif kind == "Trophy" then
		-- after the toy has been shown; two at once take turns
		local trophy = nil
		for _, entry in ipairs(Config.TROPHIES) do
			if entry.key == data.key then
				trophy = entry
			end
		end
		if trophy then
			trophiesWaiting = trophiesWaiting + 1
			task.delay(1 + trophiesWaiting * 3.2, function()
				trophiesWaiting = math.max(0, trophiesWaiting - 1)
				Sfx.tick()
				showToast(trophy.icon .. " Trophy: " .. trophy.name .. "!", GOLD, 3)
			end)
		end
	elseif kind == "PutBack" then
		Sfx.denied()
		showToast("Whoa, too fast! Back you go.", SNOW, 2.2)
	elseif kind == "Grabbed" then
		Sfx.grab()
		local grab = TIER_GRAB[data.tier] or TIER_GRAB.green
		showToast(grab[1], grab[2], 1.6)
		if #powerList > 0 then
			tipOnce("magic", 1.8, TOUCH and "Tap a magic button when it chases you! 2 sparks per present." or "Press 1 for magic when it chases you! 2 sparks per present.")
		end
	elseif kind == "Escaped" then
		Sfx.escaped()
		showToast("SAFE! Open it at your toy chest!", GREEN, 2.2)
	elseif kind == "Caught" then
		Sfx.caught()
		showToast(string.format("Caught! %d %s left", data.lives or 0, (data.lives == 1) and "life" or "lives"), RED, 2.4)
		tipOnce("caught", 2.6, "Tip: green presents are the easiest. Jump out of red lanes and rings!")
	elseif kind == "Timeout" then
		Sfx.caught()
		showToast("Caught! Time out...", RED, 2.4)
	elseif kind == "TimeoutOver" then
		Sfx.go()
		showToast("You are back in the race!", GREEN, 2)
	elseif kind == "PowerUsed" then
		Sfx.power(data.power)
		showToast(POWER_TOAST[data.power] or "Magic!", POWER_COLORS[data.power] or GOLD, 1.2)
	elseif kind == "ShieldSaved" then
		Sfx.shield()
		showToast("Your Lucky Shield saved you! RUN!", GOLD, 2.2)
	elseif kind == "DecoyPopped" then
		Sfx.denied()
		showToast("It popped your decoy! RUN!", RED, 1.8)
	elseif kind == "Hidden" then
		Sfx.pet()
		showToast("Shh! Hidden. It cannot see you...", GREEN, 2.2)
	elseif kind == "HideSeen" then
		showToast("It saw you go in! Keep running!", RED, 2)
	elseif kind == "HideOver" then
		if data.reason == "Sniffed" then
			Sfx.stomp()
			showToast("It sniffed you out! RUN!", RED, 2)
		end
	elseif kind == "Spotted" then
		Sfx.stomp()
		showToast("It spotted you! RUN!", RED, 1.6)
	elseif kind == "ToyFound" then
		Sfx.toy(data.rarity)
		showReveal(data)
	elseif kind == "Challenger" then
		showToast("A challenger arrived! New race starting...", GOLD, 3)
	elseif kind == "TimeWarning" then
		Sfx.tick()
		showToast("One minute left!", GOLD, 3)
	elseif kind == "IdleWarning" then
		Sfx.tick()
		showToast("Is anyone playing? Walk a few steps to keep this race going!", GOLD, 5)
	elseif kind == "IdleRestart" then
		showToast("Nobody was playing - starting a fresh race!", SNOW, 3)
	elseif kind == "NowPractice" then
		showToast("Everyone else left - keep practising!", SNOW, 3)
	elseif kind == "Denied" then
		local message = DENIED[data.reason]
		if message then
			Sfx.denied()
			showToast(message, SNOW, 1.8)
		end
	elseif kind == "Petted" then
		Sfx.pet()
		showToast((data.name or "The reindeer") .. " loves you!", Color3.fromRGB(255, 150, 190), 1.8)
	end
end)

-- Go --------------------------------------------------------------------------------------------------
gui.Parent = player:WaitForChild("PlayerGui")
updateScale()
if UserInputService.TouchEnabled then
	gui:SetAttribute("Touch", true)
end
Music.start(Config)
Settings.Changed:Connect(function(name, value, byItself)
	if name == "Calm" and value and byItself then
		showToast("Switched to fewer effects to keep the game smooth.", SNOW, 4)
	end
end)

-- A device that cannot keep up gets "Fewer effects" by itself, once (the player
-- can switch it back in Settings). Two slow ten-second stretches in a row.
local fpsFrames, fpsTime, slowStretches, calmDecided = 0, 0, 0, remotes:GetAttribute("TestMode") == true

local clock = 0
local spin = 0
RunService.RenderStepped:Connect(function(dt)
	if not calmDecided then
		fpsFrames, fpsTime = fpsFrames + 1, fpsTime + dt
		if fpsTime >= 10 then
			slowStretches = (fpsFrames / fpsTime < 22) and slowStretches + 1 or 0
			fpsFrames, fpsTime = 0, 0
			if slowStretches >= 2 then
				calmDecided = true
				Settings.set("Calm", true, true)
			end
		end
	end
	local calm = Settings.get("Calm")
	spin = spin + (calm and 0 or dt)
	for cam in pairs(spinning) do
		cam.CFrame = CFrame.Angles(0, spin * 1.6, 0) * CFrame.lookAt(Vector3.new(3.4, 3.4, -6), Vector3.new(0, 1.15, 0))
	end
	-- the arrow turns to point at where to go next
	local objectiveKey = player:GetAttribute("RRObjective")
	local target = player:GetAttribute("RRTarget")
	local camera = workspace.CurrentCamera
	local character = player.Character
	local rootPart = character and character:FindFirstChild("HumanoidRootPart")
	if objectiveKey == "Run" and rootPart then
		-- the nearest bit of the village: straight towards the big tree
		target = Vector3.new(0, rootPart.Position.Y, 0)
	end
	if ARROW_FOR[objectiveKey] and typeof(target) == "Vector3" and camera and rootPart then
		local to = Vector3.new(target.X - rootPart.Position.X, 0, target.Z - rootPart.Position.Z)
		local look = Vector3.new(camera.CFrame.LookVector.X, 0, camera.CFrame.LookVector.Z)
		if to.Magnitude > 4 and look.Magnitude > 0.01 then
			to, look = to.Unit, look.Unit
			local angle = math.atan2(look.X * to.Z - look.Z * to.X, look.X * to.X + look.Z * to.Z)
			objectiveArrow.Rotation = math.deg(angle)
			objectiveArrow.Visible = true
		else
			objectiveArrow.Visible = false
		end
	else
		objectiveArrow.Visible = false
	end
	-- pulse the objective while being chased
	if objectiveKey == "Run" and not calm then
		objective.BackgroundTransparency = 0.12 + (math.sin(spin * 10) + 1) * 0.15
	else
		objective.BackgroundTransparency = 0.12
	end
	clock = clock + dt
	if clock >= 0.2 then
		clock = 0
		local ok, err = pcall(refresh)
		if not ok then
			warn("[ReindeerRun] HUD refresh failed: " .. tostring(err))
		end
	end
end)
pcall(refresh)
gui:SetAttribute("Ready", true)
