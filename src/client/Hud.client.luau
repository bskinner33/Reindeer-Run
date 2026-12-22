--[[
	Reindeer Run - heads-up display (client).

	Reads everything from replicated attributes:
	  ReplicatedStorage.ReindeerRunRemotes  : Phase, Deadline, Practice, WinnerName, Standings ...
	  each Player                           : RRRacing, RRLevel, RRLives, RRToys, RRObjective,
	                                          RRPowers, RRResting, RRShield, RRDanger, RRTarget ...
	and from the one server->client RemoteEvent "Notify" for moments such as
	"you found a toy". The HUD sends exactly one thing to the server: "I pressed
	this button" (RemoteEvent "Press") - one word: the name of a power, "Open"
	or "Ready". The server decides the rest.

	Made for children who cannot read much yet: a picture and a few words say
	what to do next, an arrow turns to point the way, and warnings are big.

	There is no menu in front of the game. A player arrives at Santa's Race
	Headquarters and sees it: the start line, whoever else is there, and one big
	button, READY TO RACE. Nobody is put in a race before they press it, and a
	race does not wait for people who have not.

	The three things a player presses, always in the same places:
	  READY TO RACE   bottom centre, at headquarters            (Enter)
	  OPEN PRESENT    bottom centre, once a present is safe      (E)
	  magic buttons   bottom centre, beside the hearts           (Q R F C V)

	Where things go (the same on PC, tablet and phone):
	  top centre     level banner, the row of level numbers, and warnings
	  top right      standings, with the Help and Toy Book buttons underneath
	  bottom centre  hearts and power buttons, and what to do next; at
	                 headquarters, the READY TO RACE button and its helpers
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
local pressEvent = remotes:WaitForChild("Press")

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
local BOARD_WIDTH = 292 -- (wide enough for "AI Peppermint" and its hearts)
-- How far down the screen (in our own pixels) the standings and the two buttons
-- under them may reach. On a short phone Roblox's jump button is below them: with
-- six racers the rows are made lower there, so that the buttons stay clear of it.
local boardRoom = math.huge
local boardMaxRows = 8 -- how many rows of standings this screen has room for (six at least)
-- Pop-up messages ("Got it! RUN!") use the middle of the screen, between the
-- space kept for chat on the left and the standings on the right.
local TOAST_HEIGHT = 132
local toastWidth, toastHeight = 760, TOAST_HEIGHT
local toast = nil
local REVEAL_W, REVEAL_H = 470, 440
local revealHolder = nil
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
	-- (a wide tablet at full size: the banner in the middle must not reach the standings)
	scale = math.min(scale, math.max(0.45, usable.X / (2 * (BANNER_WIDTH / 2 + BOARD_WIDTH + 16))))
	uiScale.Scale = scale
	-- Roblox's jump button starts 90 pixels above the bottom of a small screen,
	-- and 210 above it on a screen whose shorter side is over 500 pixels
	local jumpRoom = math.min(usable.X, usable.Y + 58) <= 500 and 96 or 216
	boardRoom = (usable.Y - jumpRoom) / scale
	-- at headquarters the standings can list more than six (people who are not
	-- ready yet, and the AI racers on the line): only as many rows as fit
	boardMaxRows = math.clamp(math.floor((boardRoom - (6 + 66 + 8 + 74) + 6) / 27), 6, 8)
	toastWidth = math.clamp(usable.X / scale - 2 * (BOARD_WIDTH + 26), 360, 760)
	-- on a very short phone the message is squeezed between the warning line
	-- (ends at 196) and the hearts-and-powers strip with the AUTO chips over it
	-- (starts 212 above the bottom)
	local rootHeight = usable.Y / scale
	toastHeight = math.clamp(rootHeight - 212 - 204 - 6, 64, TOAST_HEIGHT)
	if toast then
		toast.Size = UDim2.fromOffset(toastWidth, toastHeight)
		-- in the middle of a tall screen; on a short one, just below the warning line
		toast.Position = UDim2.new(0.5, 0, 0, math.max(0.42 * rootHeight, 204 + toastHeight / 2))
	end
	if revealHolder then
		-- (on the shortest phones the toy card is as tall as the screen: keep its top on it)
		revealHolder.Position = UDim2.new(0.5, 0, 0, math.max(0.46 * rootHeight, REVEAL_H / 2 + 2))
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

local STATS_BASE_WIDTH = 150
local POWER_BUTTON = 84
local livesLabel = text({ Name = "Lives", Font = TITLE_FONT, TextSize = 28, TextColor3 = RED, RichText = true, TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(10, 10), Size = UDim2.fromOffset(136, 34) })
-- magic sparks: how many more magic buttons I may press while I carry this present
local extrasLabel = text({ Name = "Extras", TextSize = 19, RichText = true, TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(10, 50), Size = UDim2.fromOffset(136, 28) })
extrasLabel:SetAttribute("CanTruncate", true)
local powerRow = new("Frame", { Name = "Powers", BackgroundTransparency = 1, Position = UDim2.fromOffset(STATS_BASE_WIDTH - 4, 4), Size = UDim2.new(1, -STATS_BASE_WIDTH, 1, -8) })
local statsCard = panel({ Name = "Stats", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -82), Size = UDim2.fromOffset(STATS_BASE_WIDTH, 92) }, { livesLabel, extrasLabel, powerRow })
statsCard.Parent = root

-- The powers that work by themselves, in a strip just above: each one marked
-- AUTO, with what it is doing for me right now. Tap one to be told what it is.
local autoStrip = new("Frame", { Name = "Auto", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -178), Size = UDim2.fromOffset(420, 32), Visible = false }, {
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }),
})
autoStrip.Parent = root
local AUTO_ORDER = { "Shield", "Swift", "HeadStart", "Trail", "Spark" }
local autoChips = {} -- [name] = TextButton
local autoSignature = nil
local showToast -- defined further down

-- What a power that works by itself is doing right now, in a few characters.
local function autoValue(name, level, shieldLeft)
	local stats = POWERS[name].levels[math.clamp(level, 1, #POWERS[name].levels)]
	if name == "Shield" then
		return shieldLeft > 0 and "READY" or "used"
	elseif name == "Swift" then
		return string.format("+%d%%", math.floor(stats.speed / Config.BASE_SPEED * 100 + 0.5))
	elseif name == "HeadStart" then
		return string.format("+%.1fs", stats.grace)
	elseif name == "Trail" then
		return string.format("+%d%%", math.floor(stats.speed / Config.TRAVEL_SPEED * 100 + 0.5))
	elseif name == "Spark" then
		return string.format("+%d", stats.sparks or 1)
	end
	return ""
end

local function buildAutoChips(owned, shieldLeft)
	autoStrip:ClearAllChildren()
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }).Parent = autoStrip
	autoChips = {}
	local any = false
	for order, name in ipairs(AUTO_ORDER) do
		local level = owned[name] or 0
		if level > 0 then
			if not any then
				any = true
				new("TextLabel", { Name = "AutoTag", LayoutOrder = 0, Text = "AUTO", Font = TITLE_FONT, TextSize = 19, TextColor3 = NIGHT, BackgroundColor3 = Color3.fromRGB(150, 235, 175), Size = UDim2.fromOffset(58, 28) }, { corner(10) }).Parent = autoStrip
			end
			local chip = new("TextButton", { Name = "Auto_" .. name, LayoutOrder = order, Text = "", Font = TITLE_FONT, TextSize = 19, TextColor3 = SNOW, TextWrapped = false, BackgroundColor3 = NIGHT, BackgroundTransparency = 0.15, AutoButtonColor = true, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 30) }, { corner(10), new("UIPadding", { PaddingLeft = UDim.new(0, 7), PaddingRight = UDim.new(0, 7) }) })
			stroke(Color3.fromRGB(150, 235, 175), 2, 0.3).Parent = chip
			chip.Activated:Connect(function()
				Sfx.tick()
				showToast(string.format("%s %s works by itself: %s", POWERS[name].icon, POWERS[name].title, POWERS[name].how), Color3.fromRGB(150, 235, 175), 4.5)
			end)
			chip.Parent = autoStrip
			autoChips[name] = chip
		end
	end
	autoStrip:SetAttribute("Count", (function()
		local n = 0
		for _ in pairs(autoChips) do
			n = n + 1
		end
		return n
	end)())
end

-- Power buttons: one for every button power I own, each with its picture, its
-- name and the key that works it. Tap it (or press the key) and the server is
-- asked to use it.
local POWER_KEYS = { Enum.KeyCode.Q, Enum.KeyCode.R, Enum.KeyCode.F, Enum.KeyCode.C, Enum.KeyCode.V }
local POWER_KEY_NAMES = { "Q", "R", "F", "C", "V" }
local NUMBER_KEYS = { Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Four, Enum.KeyCode.Five }
local powerButtons = {} -- [name] = { button, cover, count, squeeze, ring, caption, coach }
local powerList = {} -- names in button order
local powerSignature = nil
local powerActive = {} -- [name] = when its effect ends (from the server's "PowerUsed")
local coach = nil -- { power, untilAt }: "try your new magic button!"
local function powerKeyName(name)
	for index, other in ipairs(powerList) do
		if other == name then
			return POWER_KEY_NAMES[index]
		end
	end
	return nil
end
-- "Press Q" on a keyboard, "Tap ⚡" on a touch screen.
local function howToPress(name)
	local key = powerKeyName(name)
	if TOUCH or not key then
		return "Tap " .. POWERS[name].icon
	end
	return "Press " .. key
end
local function usePower(name)
	local entry = powerButtons[name]
	if not entry then
		return
	end
	pressEvent:FireServer(name)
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
	-- four or five buttons (five only with the Mythic toy) are a little smaller, so
	-- that the strip stays clear of the thumbstick on a small phone
	local size = #wanted >= 5 and 62 or (#wanted >= 4 and 72 or POWER_BUTTON)
	for _, name in ipairs(wanted) do
		local power = POWERS[name]
		table.insert(powerList, name)
		local index = #powerList
		local squeeze = new("UIScale", { Scale = 1 })
		local button = new("TextButton", {
			Name = "Power_" .. name,
			Text = "",
			BackgroundColor3 = POWER_COLORS[name] or BLUE,
			AutoButtonColor = true,
			Position = UDim2.fromOffset((index - 1) * (size + 6), (POWER_BUTTON - size) / 2),
			Size = UDim2.fromOffset(size, size),
		}, { corner(18), squeeze })
		local ring = stroke(SNOW, 3, 0.25)
		ring.Parent = button
		text({ Name = "Icon", Font = TITLE_FONT, TextSize = size >= 80 and 40 or 30, TextWrapped = false, Position = UDim2.fromOffset(0, size >= 80 and 8 or 14), Size = UDim2.new(1, 0, 0, size - 38), Text = power.icon }).Parent = button
		-- its name (the smaller buttons have room for the picture only)
		local caption = text({ Name = "Caption", Font = TITLE_FONT, TextSize = 19, TextColor3 = NIGHT, TextWrapped = false, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -2), Size = UDim2.new(1, 0, 0, 22), Text = power.short or power.title, Visible = size >= 72 })
		caption.Parent = button
		-- how strong it is
		text({ Name = "Level", Font = TITLE_FONT, TextSize = 19, TextColor3 = NIGHT, TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -4, 0, 0), Size = UDim2.fromOffset(50, 20), Text = string.rep("★", owned[name]) }).Parent = button
		if not TOUCH then
			new("TextLabel", { Name = "Key", Font = TITLE_FONT, TextSize = 19, TextColor3 = SNOW, BackgroundColor3 = NIGHT, Position = UDim2.fromOffset(3, 3), Size = UDim2.fromOffset(24, 24), Text = POWER_KEY_NAMES[index] }, { corner(7) }).Parent = button
		end
		local count = text({ Name = "Count", Font = TITLE_FONT, TextSize = 30, TextColor3 = SNOW, TextWrapped = false, Size = UDim2.fromScale(1, 1) })
		local cover = new("Frame", { Name = "Resting", BackgroundColor3 = NIGHT, BackgroundTransparency = 0.25, Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 3 }, { corner(18), count })
		count.ZIndex = 4
		cover.Parent = button
		-- "TRY IT!" for the very first one (see the coach, further down)
		local bubble = new("TextLabel", { Name = "Coach", Font = TITLE_FONT, TextSize = 22, TextColor3 = NIGHT, BackgroundColor3 = GOLD, TextWrapped = false, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -10), Size = UDim2.fromOffset(196, 44), Visible = false, ZIndex = 40 }, { corner(14) })
		stroke(SNOW, 3, 0).Parent = bubble
		bubble.Parent = button
		button.Activated:Connect(function()
			usePower(name)
		end)
		button.Parent = powerRow
		powerButtons[name] = { button = button, cover = cover, count = count, squeeze = squeeze, ring = ring, caption = caption, coach = bubble, short = power.short or power.title }
	end
	statsCard.Size = UDim2.fromOffset(STATS_BASE_WIDTH + #powerList * (size + 6), 92)
end

-- OPEN PRESENT: the big button that appears once my present is safe ------------------------------
local openSqueeze = new("UIScale", { Scale = 1 })
local openHint = text({ Name = "Hint", TextSize = 19, TextColor3 = NIGHT, TextWrapped = false, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -4), Size = UDim2.new(1, -16, 0, 22) })
local openButton = new("TextButton", { Name = "OpenPresent", Text = "", BackgroundColor3 = GOLD, AutoButtonColor = true, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -84), Size = UDim2.fromOffset(440, 92), Visible = false, ZIndex = 14 }, { corner(22), openSqueeze, openHint })
local openStroke = stroke(SNOW, 4, 0)
openStroke.Parent = openButton
local openLabel = text({ Name = "Label", Font = TITLE_FONT, TextSize = 38, TextColor3 = NIGHT, TextWrapped = false, Position = UDim2.fromOffset(0, 8), Size = UDim2.new(1, 0, 0, 52), Text = "🎁 OPEN PRESENT" })
openLabel.Parent = openButton
openButton.Parent = root
local openPressedAt = 0
local function pressOpen()
	if not openButton.Visible then
		return
	end
	pressEvent:FireServer("Open")
	openPressedAt = os.clock()
	openSqueeze.Scale = 0.9
	TweenService:Create(openSqueeze, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end
openButton.Activated:Connect(pressOpen)

-- Santa's Race Headquarters: what is on the screen while I am not in a race -------------------
-- One big button, and its three helpers. No sheet over the game: the player
-- sees the start line and whoever else is there.
local DOCK_W = 620
local dock = new("Frame", { Name = "Lobby", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -8), Size = UDim2.fromOffset(DOCK_W, 228), Visible = false, ZIndex = 12 })
dock.Parent = root
local dockLogo = text({ Name = "Logo", Font = TITLE_FONT, TextSize = 46, TextColor3 = GOLD, TextStrokeColor3 = RED, TextStrokeTransparency = 0, TextWrapped = false, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 0), Size = UDim2.fromOffset(440, 50), Text = "REINDEER RUN" })
dockLogo.Parent = dock
local readySqueeze = new("UIScale", { Scale = 1 })
local readyButton = new("TextButton", { Name = "ReadyButton", Text = "", BackgroundColor3 = GREEN, AutoButtonColor = true, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 52), Size = UDim2.fromOffset(440, 82), ZIndex = 13 }, { corner(22), readySqueeze })
local readyStroke = stroke(SNOW, 4, 0.1)
readyStroke.Parent = readyButton
local readyLabel = text({ Name = "Label", Font = TITLE_FONT, TextSize = 38, TextWrapped = false, Size = UDim2.fromScale(1, 1), Text = "READY TO RACE", ZIndex = 13 })
readyLabel.Parent = readyButton
if not TOUCH then
	new("TextLabel", { Name = "Key", Font = TITLE_FONT, TextSize = 19, TextColor3 = SNOW, BackgroundColor3 = NIGHT, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 8), Size = UDim2.fromOffset(62, 24), Text = "Enter", ZIndex = 14 }, { corner(7) }).Parent = readyButton
end
readyButton.Parent = dock
local readyNote = text({ Name = "ReadyNote", TextSize = 19, TextColor3 = SNOW, TextStrokeColor3 = NIGHT, TextStrokeTransparency = 0.3, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(0, 136), Size = UDim2.new(1, 0, 0, 26) })
readyNote:SetAttribute("CanTruncate", true) -- a long list of friends' names
readyNote.Parent = dock
local function dockButton(name, label, color, x, width)
	local b = new("TextButton", { Name = name, Text = label, Font = TITLE_FONT, TextSize = 22, TextColor3 = SNOW, TextWrapped = false, BackgroundColor3 = color, AutoButtonColor = true, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, x, 0, 166), Size = UDim2.fromOffset(width, 58), ZIndex = 13 }, { corner(16) })
	stroke(SNOW, 2, 0.35).Parent = b
	b.Parent = dock
	return b
end
local friendsButton = dockButton("PlayWithFriends", "🤝 Play with friends", BLUE, -172, 268)
local controlsButton = dockButton("Controls", "Controls", Color3.fromRGB(60, 140, 150), 58, 172)
local settingsButton = dockButton("Settings", "Settings", Color3.fromRGB(96, 108, 136), 232, 160)
local readyPressedAt = 0
local function pressReady()
	if not dock.Visible and not (gui:GetAttribute("ResultsReady") == true) then
		return
	end
	if player:GetAttribute("RRReady") == true then
		return
	end
	pressEvent:FireServer("Ready")
	readyPressedAt = os.clock()
	Sfx.go()
	readySqueeze.Scale = 0.9
	TweenService:Create(readySqueeze, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end
readyButton.Activated:Connect(pressReady)

-- 3 ... 2 ... 1 on the start line
local bigCount = text({ Name = "BigCount", Font = TITLE_FONT, TextSize = 150, TextColor3 = GOLD, TextStrokeColor3 = NIGHT, TextStrokeTransparency = 0, TextWrapped = false, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.4), Size = UDim2.fromOffset(300, 170), Visible = false, ZIndex = 22 })
bigCount.Parent = root

UserInputService.InputBegan:Connect(function(input, typing)
	if typing then
		return
	end
	if input.UserInputType == Enum.UserInputType.Keyboard then
		for index = 1, #POWER_KEYS do
			if (input.KeyCode == POWER_KEYS[index] or input.KeyCode == NUMBER_KEYS[index]) and powerList[index] then
				usePower(powerList[index])
			end
		end
		if input.KeyCode == Enum.KeyCode.E then
			pressOpen()
		elseif input.KeyCode == Enum.KeyCode.Return or input.KeyCode == Enum.KeyCode.KeypadEnter then
			if openButton.Visible then
				pressOpen()
			else
				pressReady()
			end
		end
	elseif input.UserInputType == Enum.UserInputType.Gamepad1 then
		if input.KeyCode == Enum.KeyCode.ButtonX then
			pressOpen()
		elseif input.KeyCode == Enum.KeyCode.ButtonY then
			pressReady()
		elseif input.KeyCode == Enum.KeyCode.ButtonL1 and powerList[1] then
			usePower(powerList[1])
		elseif input.KeyCode == Enum.KeyCode.ButtonR1 and powerList[2] then
			usePower(powerList[2])
		end
	end
end)

-- A big warning under the level numbers while the reindeer winds up a special move.
-- (short words at a fixed size: text that shrinks to fit was cut off on small phones)
local alert = text({ Name = "Alert", Font = TITLE_FONT, TextSize = 26, TextWrapped = false, TextColor3 = SNOW, TextStrokeColor3 = NIGHT, TextStrokeTransparency = 0, BackgroundColor3 = RED, BackgroundTransparency = 0.1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 144), Size = UDim2.fromOffset(420, 52), Visible = false, ZIndex = 18 })
corner(14).Parent = alert
alert.Parent = root
-- "It is waking up!": the moment between taking a present and the chase, as a
-- bar that runs out. A Head Start toy makes it longer, and says so.
local wakeFill = new("Frame", { Name = "Fill", BackgroundColor3 = Color3.fromRGB(150, 120, 235), BorderSizePixel = 0, Size = UDim2.fromScale(1, 1) }, { corner(12) })
local wakeLabel = text({ Name = "Text", Font = TITLE_FONT, TextSize = 22, TextWrapped = false, TextStrokeColor3 = NIGHT, TextStrokeTransparency = 0.2, Size = UDim2.fromScale(1, 1), ZIndex = 18 })
local wakeBar = new("Frame", { Name = "WakeBar", BackgroundColor3 = NIGHT, BackgroundTransparency = 0.25, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 150), Size = UDim2.fromOffset(400, 40), Visible = false, ZIndex = 17 }, { corner(12), wakeFill, wakeLabel })
stroke(SNOW, 2, 0.4).Parent = wakeBar
wakeBar.Parent = root

local ALERTS = {
	windup = { "STOMP! Leave the red lane!", RED },
	charge = { "CHARGE! Leave the lane!", RED },
	leapwind = { "POUNCE! Leave the ring!", Color3.fromRGB(225, 120, 40) },
	leap = { "POUNCE! Leave the ring!", Color3.fromRGB(225, 120, 40) },
	search = { "It lost you! Go go go!", GREEN },
	recover = { "It is dizzy! Go go go!", GREEN },
}

-- Toast (transient messages) -------------------------------------------------------------
-- The text shrinks (40 down to 14 pixels) rather than spill over the standings
-- when a long message meets a short, narrow phone.
toast = text({ Name = "Toast", Font = TITLE_FONT, TextSize = 40, TextScaled = true, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromOffset(toastWidth, TOAST_HEIGHT), TextTransparency = 1, TextStrokeTransparency = 1, TextStrokeColor3 = NIGHT, ZIndex = 20 })
new("UITextSizeConstraint", { MaxTextSize = 40, MinTextSize = 14 }).Parent = toast
toast.Parent = root
local toastToken = 0
local toastFade = nil -- the last message fading out
function showToast(message, color, seconds)
	toastToken = toastToken + 1
	local token = toastToken
	if toastFade then
		-- (a message that arrives while the last one fades must not be faded out with it)
		toastFade:Cancel()
		toastFade = nil
	end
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
			toastFade = TweenService:Create(toast, TweenInfo.new(0.4), { TextTransparency = 1, TextStrokeTransparency = 1 })
			toastFade:Play()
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
-- Shows the toy, how rare it is, what its power is called, whether it has a
-- button (and which) or works by itself, what it does in plain words, and the
-- exact numbers in small print. Tap it to put it away.

-- The exact numbers of a power at a level, for the small print.
local function powerNumbers(name, level)
	local power = POWERS[name]
	local stats = power and power.levels[math.clamp(level or 1, 1, #power.levels)]
	if not stats then
		return ""
	end
	if name == "Zoom" then
		return string.format("+%d%% speed for %.1f seconds. Rests %d seconds.", math.floor(stats.speed / Config.BASE_SPEED * 100 + 0.5), stats.seconds, stats.cooldown)
	elseif name == "Dash" then
		return string.format("A leap of about %d steps. Rests %d seconds.", math.floor(stats.speed * stats.seconds + 0.5), stats.cooldown)
	elseif name == "Decoy" then
		return string.format("Fools the reindeer for up to %.1f seconds. Rests %d seconds.", stats.seconds, stats.cooldown)
	elseif name == "Freeze" then
		return string.format("Reindeer at %d%% speed for up to %.1f seconds. Rests %d seconds.", math.floor(stats.factor * 100 + 0.5), stats.seconds, stats.cooldown)
	elseif name == "Lullaby" then
		return string.format("The reindeer sleeps for up to %.1f seconds. Rests %d seconds.", stats.seconds, stats.cooldown)
	elseif name == "Shield" then
		return "Blocks 1 catch for each present. Uses 1 magic spark."
	elseif name == "Swift" then
		return string.format("+%d%% running speed, all the time.", math.floor(stats.speed / Config.BASE_SPEED * 100 + 0.5))
	elseif name == "HeadStart" then
		return string.format("+%.1f seconds before the reindeer wakes.", stats.grace)
	elseif name == "Trail" then
		return string.format("+%d%% speed with empty hands.", math.floor(stats.speed / Config.TRAVEL_SPEED * 100 + 0.5))
	elseif name == "Spark" then
		return string.format("%d magic sparks for each present, not %d.", Config.MAGIC_PER_PRESENT + (stats.sparks or 1), Config.MAGIC_PER_PRESENT)
	end
	return ""
end

revealHolder = new("Frame", { Name = "ToyReveal", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.46), Size = UDim2.fromOffset(REVEAL_W, REVEAL_H), Visible = false, ZIndex = 30 })
revealHolder.Parent = root
local revealToken = 0
local hideReveal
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
	text({ Name = "Heading", Font = TITLE_FONT, TextSize = 24, TextColor3 = data.isNew and GOLD or SNOW, Size = UDim2.new(1, 0, 0, 30), Position = UDim2.fromOffset(0, 8), Text = data.isNew and "NEW magic toy!" or "You found a magic toy!" }).Parent = card
	local viewport, camera = toyViewport(data.toy, true)
	viewport.Size = UDim2.fromOffset(128, 128)
	viewport.AnchorPoint = Vector2.new(0.5, 0)
	viewport.Position = UDim2.new(0.5, 0, 0, 36)
	viewport.Parent = card
	spinning[camera] = true
	text({ Name = "ToyName", Font = TITLE_FONT, TextSize = 30, TextColor3 = color, TextWrapped = false, Size = UDim2.new(1, -20, 0, 36), Position = UDim2.fromOffset(10, 164), Text = data.name or data.toy }).Parent = card
	-- what it does
	local gains = type(data.gains) == "table" and data.gains or {}
	local headline, detail, numbers = "", "", ""
	local kind, kindColor = "", GOLD -- "PRESS Q" for a button power, "AUTO" for one that works by itself
	if #gains == 1 then
		local gain = gains[1]
		local power = POWERS[gain.power]
		if power then
			headline = string.format("%s  %s%s", power.icon, power.title, (gain.level or 1) > 1 and "  " .. string.rep("★", gain.level or 1) or "")
			detail = (gain.was or 0) > 0 and ("Stronger now! " .. power.how) or power.how
			numbers = powerNumbers(gain.power, gain.level or 1)
			if power.button then
				kind = TOUCH and "TAP ITS BUTTON" or ("PRESS " .. (powerKeyName(gain.power) or POWER_KEY_NAMES[math.min(#powerList + 1, #POWER_KEY_NAMES)]))
			elseif not power.instant then
				kind, kindColor = "AUTO", Color3.fromRGB(150, 235, 175)
			end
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
		kind, kindColor = "AUTO", Color3.fromRGB(150, 235, 175)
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
	-- how rare, and how it is used: two pills side by side
	local pillWidth = kind ~= "" and 150 or 0
	local pill = new("TextLabel", { Name = "RarityPill", Font = TITLE_FONT, TextSize = 19, TextColor3 = NIGHT, BackgroundColor3 = color, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, kind ~= "" and -(pillWidth / 2 + 4) or 0, 0, 202), Size = UDim2.fromOffset(150, 28), Text = string.upper(data.rarity or "") }, { corner(14) })
	pill.Parent = card
	if kind ~= "" then
		new("TextLabel", { Name = "KindPill", Font = TITLE_FONT, TextSize = 19, TextColor3 = NIGHT, BackgroundColor3 = kindColor, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 79, 0, 202), Size = UDim2.fromOffset(150, 28), Text = kind }, { corner(14) }).Parent = card
	end
	text({ Name = "Power", Font = TITLE_FONT, TextSize = 26, TextColor3 = GOLD, TextWrapped = false, Size = UDim2.new(1, -20, 0, 34), Position = UDim2.fromOffset(10, 238), Text = headline }).Parent = card
	text({ Name = "Powers", TextSize = 20, TextColor3 = SNOW, Size = UDim2.new(1, -24, 0, 72), Position = UDim2.fromOffset(12, 274), Text = detail }).Parent = card
	text({ Name = "Numbers", TextSize = 19, TextColor3 = SUB_COLOR, Size = UDim2.new(1, -24, 0, 46), Position = UDim2.fromOffset(12, 348), Text = numbers }).Parent = card
	text({ Name = "Close", TextSize = 19, TextColor3 = DIM, TextWrapped = false, Size = UDim2.new(1, -24, 0, 24), Position = UDim2.fromOffset(12, 408), Text = data.finished and "" or (TOUCH and "Tap to carry on" or "Click to carry on") }).Parent = card
	-- a tap anywhere on the card puts it away
	local tap = new("TextButton", { Name = "Tap", Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 31 })
	tap.Activated:Connect(function()
		hideReveal()
	end)
	tap.Parent = card
	card.Parent = revealHolder
	revealHolder.Visible = true
	if Settings.get("Calm") then
		revealHolder.Size = UDim2.fromOffset(REVEAL_W, REVEAL_H)
	else
		revealHolder.Size = UDim2.fromOffset(REVEAL_W * 0.6, REVEAL_H * 0.6)
		TweenService:Create(revealHolder, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = UDim2.fromOffset(REVEAL_W, REVEAL_H) }):Play()
	end
	task.delay(data.finished and 2.6 or 7, function()
		if token == revealToken then
			hideReveal()
		end
	end)
end
function hideReveal()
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

local openControls -- defined just below

local HOW_TO = {
	{ "🎁", "Follow the arrow. Sneak up to the sleeping reindeer and GRAB a present!" },
	{ "🦌", "That wakes it. RUN back over the green line - you are safe there!" },
	{ "✨", "Press OPEN PRESENT. Every toy inside has a magic power!" },
	{ "🏆", string.format("Beat all %d reindeer before the other racers do!", LEVEL_COUNT) },
}

local LIVES_NOTE = "♥♥♥  Caught? You lose the present and a heart. Green presents are easier, red are luckier, gold are the riskiest - and never hold a Common toy!"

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
	local back = new("TextButton", { Name = "ControlsButton", Text = "Controls", Font = TITLE_FONT, TextSize = 24, TextColor3 = SNOW, BackgroundColor3 = BLUE, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 16, 1, -6), Size = UDim2.fromOffset(130, 50) }, { corner(14) })
	back.Activated:Connect(function()
		closeModal()
		openControls()
	end)
	back.Parent = card
	text({ Name = "Sleigh", TextSize = 19, TextColor3 = Color3.fromRGB(150, 235, 175), AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -16, 1, -6), Size = UDim2.new(1, -176, 0, 50), Text = string.format("Playing with friends? You are all in the same game if you all see the same sleigh name: %s", tostring(remotes:GetAttribute("ServerName") or "?")) }).Parent = card
end

-- How the buttons work on this device.
local CONTROLS_TOUCH = {
	{ "🕹", "MOVE: slide the thumbstick on the left." },
	{ "⬆", "JUMP: the round button on the right." },
	{ "🎁", "GRAB and OPEN: tap the big button that pops up." },
	{ "⚡", "MAGIC: tap the picture buttons next to your hearts." },
	{ "👀", "LOOK AROUND: drag a finger across the screen." },
}
local CONTROLS_KEYS = {
	{ "🕹", "MOVE: the W A S D keys, or the arrow keys." },
	{ "⬆", "JUMP: the space bar." },
	{ "🎁", "GRAB and OPEN: press E.  READY TO RACE: press Enter." },
	{ "⚡", "MAGIC: press Q, R, F, C or V - or click the buttons." },
	{ "👀", "LOOK AROUND: hold the right mouse button and move." },
}
function openControls()
	local card = openModal("controls", "Controls", BLUE)
	for i, row in ipairs(TOUCH and CONTROLS_TOUCH or CONTROLS_KEYS) do
		local y = 62 + (i - 1) * 62
		new("TextLabel", { Text = row[1], Font = TITLE_FONT, TextSize = 28, TextColor3 = NIGHT, BackgroundColor3 = GOLD, Position = UDim2.fromOffset(24, y + 5), Size = UDim2.fromOffset(50, 50) }, { corner(25) }).Parent = card
		text({ TextSize = 22, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(90, y), Size = UDim2.new(1, -110, 0, 60), Text = row[2] }).Parent = card
	end
	text({ Name = "Other", TextSize = 19, TextColor3 = SUB_COLOR, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -8), Size = UDim2.new(1, -40, 0, 72), Text = "With a gamepad: left stick to move, A to jump, X to grab and open, Y for READY, the bumpers for magic. You have 2 magic sparks for every present you carry - choose your moment!" }).Parent = card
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
	elseif kind == "ready" or kind == "play" then
		pressReady() -- the same thing the READY TO RACE button does
	elseif kind == "open" then
		pressOpen() -- the same thing the OPEN PRESENT button does
	else
		closeModal()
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
		local y = 60 + (i - 1) * 50
		local line = panel({ Name = "Place" .. i, Position = UDim2.fromOffset(40, y), Size = UDim2.new(1, -80, 0, 46), BackgroundColor3 = i == 1 and Color3.fromRGB(96, 78, 24) or PANEL }, {})
		text({ Font = TITLE_FONT, TextSize = 24, TextColor3 = i == 1 and GOLD or SNOW, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(14, 0), Size = UDim2.fromOffset(70, 46), Text = medals[i] or tostring(i) }).Parent = line
		local who = text({ Name = "Who", Font = TITLE_FONT, TextSize = 22, TextColor3 = row.bot and Color3.fromRGB(168, 216, 255) or SNOW, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, TextWrapped = false, Position = UDim2.fromOffset(86, 0), Size = UDim2.new(1, -300, 1, 0), Text = tostring(row.name) })
		who:SetAttribute("CanTruncate", true)
		who.Parent = line
		text({ Name = "Score", TextSize = 19, TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.new(1, -214, 0, 0), Size = UDim2.fromOffset(200, 46), Text = string.format("%d/%d levels   %d %s", row.completed or 0, LEVEL_COUNT, row.toys or 0, (row.toys or 0) == 1 and "toy" or "toys") }).Parent = line
		line.Parent = card
	end
	if timeUp then
		text({ Name = "Why", TextSize = 19, TextColor3 = SNOW, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -64), Size = UDim2.new(1, -40, 0, 44), Text = string.format("Nobody beat all %d reindeer in time, so there is no winner. This is how far everyone got.", LEVEL_COUNT) }).Parent = card
	end
	-- RACE AGAIN: the same as READY TO RACE, pressed early
	if remotes:GetAttribute("Lobby") == true then
		local again = new("TextButton", { Name = "RaceAgain", Text = "RACE AGAIN", Font = TITLE_FONT, TextSize = 28, TextColor3 = SNOW, BackgroundColor3 = GREEN, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 40, 1, -8), Size = UDim2.fromOffset(250, 54) }, { corner(16) })
		stroke(SNOW, 3, 0.2).Parent = again
		again.Activated:Connect(function()
			gui:SetAttribute("ResultsReady", true)
			pressReady()
		end)
		again.Parent = card
		text({ Name = "Next", Font = TITLE_FONT, TextSize = 20, TextColor3 = SNOW, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -40, 1, -8), Size = UDim2.new(1, -350, 0, 54), Text = "" }).Parent = card
	else
		text({ Name = "Next", Font = TITLE_FONT, TextSize = 22, TextColor3 = SNOW, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -12), Size = UDim2.new(1, -40, 0, 30), Text = "" }).Parent = card
	end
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
	GetReady = { "On your marks... the race is about to start!", BLUE },
	PressReady = { "Press READY TO RACE to join in!", GREEN },
	GoToRegion = { "Follow the arrow to %s!", BLUE },
	GrabPresent = { "Sneak up to the reindeer and GRAB a present!", GOLD },
	Run = { "RUN back over the green line!", RED },
	Hiding = { "Shh! You are hidden...", GREEN },
	OpenPresent = { TOUCH and "SAFE! Tap OPEN PRESENT!" or "SAFE! Press E to open your present!", GREEN },
	BackToSafe = { "Step back over the green line to open it!", GREEN },
	Timeout = { "Time out... back soon!", DIM },
	Spectate = { "Every place is taken. You are first in line!", DIM },
	Results = { "What a race!", GOLD },
	None = { "Welcome to Reindeer Run!", SNOW },
}
-- objectives where the arrow should point somewhere
local ARROW_FOR = { GoToRegion = true, GrabPresent = true, Run = true, BackToSafe = true }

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
			ready = other:GetAttribute("RRReady") == true,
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
			ready = (tonumber(row.pad) or 0) > 0,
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
	-- (when there are more names than rows, my own is always among those shown)
	for index = boardMaxRows + 1, #entries do
		if entries[index].me then
			entries[boardMaxRows], entries[index] = entries[index], entries[boardMaxRows]
			break
		end
	end
	local atHeadquarters = phase == "Lobby" or phase == "Countdown"
	boardTitle.Text = phase == "Racing" and (remotes:GetAttribute("Practice") and "PRACTICE RUN" or "RACE STANDINGS") or (atHeadquarters and remotes:GetAttribute("Lobby") == true and "ON THE START LINE" or "PLAYERS")
	local here = string.format("%d here", #everyone)
	if #rivals > 0 then
		here = here .. string.format(" + %d AI", #rivals)
	end
	sessionLabel.Text = string.format("%s %s · %s", remotes:GetAttribute("PrivateServer") and "Private" or "Sleigh", tostring(remotes:GetAttribute("ServerName") or "?"), here)
	-- only rebuild the rows when something they show has changed
	-- rows 34 high with 4 between them where there is room; lower (never under 24: the text is 19) on a short screen
	local rowCount = math.clamp(#entries, 1, boardMaxRows)
	local rowPitch = math.clamp(math.floor((boardRoom - (6 + 66 + 8 + 74)) / rowCount), 27, 38)
	local rowHeight = rowPitch - (rowPitch < 38 and 3 or 4)
	local signature = { phase, tostring(remotes:GetAttribute("Practice")), tostring(rowPitch), tostring(boardMaxRows) }
	for _, entry in ipairs(entries) do
		signature[#signature + 1] = string.format("%s:%s:%s:%s:%s:%s:%s", entry.key, tostring(entry.racing), tostring(entry.slot), tostring(entry.completed), tostring(entry.lives), entry.name, tostring(entry.ready))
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
		if i > boardMaxRows then
			break
		end
		local slot = entry.slot
		local colorTriple = Config.BASE_COLORS[((math.max(slot, 1) - 1) % #Config.BASE_COLORS) + 1]
		local color = slot > 0 and Color3.fromRGB(colorTriple[1], colorTriple[2], colorTriple[3]) or DIM
		local row = new("Frame", { Name = "Row_" .. entry.key, LayoutOrder = i, BackgroundColor3 = entry.me and Color3.fromRGB(50, 80, 120) or NIGHT, BackgroundTransparency = 0.3, Size = UDim2.new(1, 0, 0, rowHeight) }, { corner(8) })
		row:SetAttribute("AI", entry.ai == true)
		new("Frame", { BackgroundColor3 = color, Position = UDim2.fromOffset(6, (rowHeight - 16) / 2), Size = UDim2.fromOffset(16, 16) }, { corner(8) }).Parent = row
		local who = text({ Name = "Who", TextSize = 19, TextColor3 = entry.ai and Color3.fromRGB(168, 216, 255) or SNOW, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, TextWrapped = false, Position = UDim2.fromOffset(28, 0), Size = UDim2.new(1, -122, 1, 0), Text = entry.name })
		who:SetAttribute("CanTruncate", true)
		who.Parent = row
		local detail = ""
		if entry.racing and racing then
			detail = string.format('%d/%d <font color="#FF5A6A">%s</font>', entry.completed, LEVEL_COUNT, string.rep("♥", entry.lives))
		elseif remotes:GetAttribute("Lobby") == true then
			-- headquarters: who has said they are ready (the AI racers always are)
			if atHeadquarters then
				detail = entry.ready and '<font color="#96EBAF">READY ✔</font>' or '<font color="#96A5BE">not yet</font>'
			elseif phase == "Racing" then
				detail = entry.ready and "next" or '<font color="#96A5BE">at HQ</font>'
			end
		elseif phase == "Racing" then
			detail = "next race"
		end
		text({ Name = "Detail", TextSize = 19, RichText = true, TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.new(1, -98, 0, 0), Size = UDim2.fromOffset(94, rowHeight), Text = detail }).Parent = row
		row.Parent = boardList
		table.insert(boardRows, row)
	end
	boardLayout.Padding = UDim.new(0, rowPitch - rowHeight)
	board.Size = UDim2.fromOffset(BOARD_WIDTH, 66 + math.max(1, #boardRows) * rowPitch)
	placeButtons()
end

-- Santa's Race Headquarters ------------------------------------------------------------------------
-- Roblox's own invitation window: Roblox decides who may be invited and who
-- may accept, with every age, privacy and parental setting applied by Roblox.
local canInvite = nil
task.spawn(function()
	local ok, result = pcall(function()
		return SocialService:CanSendGameInviteAsync(player)
	end)
	canInvite = ok and result == true
end)
local inviteNote, inviteNoteUntil = nil, 0 -- shown under the big button for a while after the invite button was pressed
friendsButton.Activated:Connect(function()
	Sfx.tick()
	inviteNoteUntil = os.clock() + 12
	if canInvite then
		local ok = pcall(function()
			SocialService:PromptGameInvite(player)
		end)
		if ok then
			inviteNote = "Pick friends in the Roblox window. They join YOUR game - look for them in the list!"
			return
		end
	end
	inviteNote = "Invitations are off for this account. Friends can still join from their Roblox Friends list."
end)
controlsButton.Activated:Connect(function()
	openControls()
end)
settingsButton.Activated:Connect(openSettings)

-- The buttons at the bottom of the screen for somebody who is not in a race.
local function refreshLobby(phase, racing)
	local lobbyOn = remotes:GetAttribute("Lobby") == true
	local ready = player:GetAttribute("RRReady") == true
	local show = lobbyOn and modalKind == nil and (phase == "Lobby" or phase == "Countdown" or phase == "Results" or (phase == "Racing" and not racing))
	if dock.Visible ~= show then
		dock.Visible = show
		gui:SetAttribute("LobbyOpen", show)
	end
	if not show then
		return
	end
	local left = secondsLeft()
	local here = remotes:GetAttribute("PeopleHere") or 1
	if phase == "Racing" then
		readyLabel.Text = ready and "✔ YOU ARE NEXT" or "JOIN THE RACE"
	elseif phase == "Results" then
		readyLabel.Text = ready and "✔ READY!" or "RACE AGAIN"
	elseif ready then
		readyLabel.Text = phase == "Countdown" and string.format("✔ READY!   %d", left) or "✔ READY!"
	else
		readyLabel.Text = "READY TO RACE"
	end
	readyButton.BackgroundColor3 = ready and Color3.fromRGB(40, 104, 74) or GREEN
	readyButton.AutoButtonColor = not ready
	readyButton:SetAttribute("Ready", ready)
	local key = readyButton:FindFirstChild("Key")
	if key then
		key.Visible = not ready
	end
	dockLogo.Visible = phase == "Lobby" or phase == "Countdown"
	local note
	if inviteNote and os.clock() < inviteNoteUntil then
		note = inviteNote
	elseif ready then
		if phase == "Racing" then
			note = "Every place is taken. You are first in line!"
		elseif phase == "Countdown" then
			note = "On your marks... the race is about to start!"
		else
			note = "You are in the next race. Here it comes..."
		end
	elseif phase == "Countdown" then
		note = string.format("A race starts in %d. Press the button to be in it!", left)
	elseif phase == "Racing" then
		note = "A race is on. Press the button to jump in at level 1!"
	elseif phase == "Results" then
		note = "Press the button for another race!"
	else
		local friends = {}
		for _, other in ipairs(Players:GetPlayers()) do
			if isFriend(other) then
				table.insert(friends, other.DisplayName)
			end
		end
		if #friends > 0 then
			note = FRIEND_MARK .. "Friends here: " .. table.concat(friends, ", ")
		elseif here > 1 then
			note = string.format("%d players are here. Press the button when you want to race!", here)
		elseif remotes:GetAttribute("RivalsOn") == true then
			note = "You race the AI racers (computer players). Friends can join any time!"
		else
			note = "On your own you get a practice run. Invite a friend to race!"
		end
	end
	readyNote.Text = note
end

-- A player's first present on this visit is a guided one: numbered steps, and
-- words that name the button to press on this device.
local firstRun = true
local FIRST_STEPS = 5
local FIRST_STEP = { GoToRegion = 1, GrabPresent = 2, Run = 3, Hiding = 3, OpenPresent = 4, BackToSafe = 4 }
local FIRST_TEXT = {
	GrabPresent = TOUCH and "Sneak up to a present and tap GRAB!" or "Sneak up to a present and press E!",
	Run = "It is awake! RUN back over the green line!",
	OpenPresent = TOUCH and "SAFE! Tap the big OPEN PRESENT button!" or "SAFE! Press E to open your present!",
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
local function refresh()
	local phase = remotes:GetAttribute("Phase") or "Waiting"
	local racing = player:GetAttribute("RRRacing") == true
	local level = math.clamp(player:GetAttribute("RRLevel") or 1, 1, LEVEL_COUNT)
	local completed = player:GetAttribute("RRCompleted") or 0
	local lives = player:GetAttribute("RRLives") or Config.LIVES
	local objectiveKey = player:GetAttribute("RRObjective") or "None"
	local practice = remotes:GetAttribute("Practice") == true

	local lobbyOn = remotes:GetAttribute("Lobby") == true
	local ready = player:GetAttribute("RRReady") == true
	if phase ~= lastPhase then
		if phase == "Results" then
			hideReveal() -- the results take over the middle of the screen
			gui:SetAttribute("ResultsReady", false)
			local winner = remotes:GetAttribute("WinnerName") or ""
			if lobbyOn and winner ~= "" and remotes:GetAttribute("EndReason") ~= "TimeUp" then
				-- the ceremony first: a look at the podium, then the board
				showToast("🏆 " .. winner .. " wins!", GOLD, 2.4)
				task.delay(2.6, function()
					if remotes:GetAttribute("Phase") == "Results" and modalKind == nil then
						openResults()
					end
				end)
			else
				openResults()
			end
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
		lastPhase = phase
	end
	refreshLobby(phase, racing)
	if completed > 0 then
		firstRun = false
	end

	-- 3 ... 2 ... 1 for whoever is on the start line
	local counting = phase == "Countdown" and (ready or not lobbyOn) and secondsLeft() <= 3 and secondsLeft() > 0
	bigCount.Visible = counting
	if counting then
		bigCount.Text = tostring(secondsLeft())
	end

	-- banner
	if phase == "Lobby" then
		bannerTitle.Text = "Santa's Race Headquarters"
		bannerSub.Text = "Press READY TO RACE when you want to start!"
		bannerSub.TextColor3 = SUB_COLOR
	elseif phase == "Countdown" then
		local left = secondsLeft()
		bannerTitle.Text = string.format("Race starts in %d", left)
		bannerSub.TextColor3 = SUB_COLOR
		if lobbyOn then
			bannerSub.Text = ready and "You are in! Get set..." or "Press READY TO RACE to join in!"
		elseif #Players:GetPlayers() > 1 then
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
			bannerTitle.Text = "A race is on"
			bannerSub.Text = lobbyOn and (ready and "Every place is taken. You are next!" or "Press JOIN THE RACE to jump in!") or "You are in the next race!"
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
		bannerSub.Text = string.format(lobbyOn and "Back to headquarters in %d" or "Next race in %d", secondsLeft())
		local card = modal:FindFirstChild("Card")
		local nextLabel = modalKind == "results" and card and card:FindFirstChild("Next")
		if nextLabel then
			nextLabel.Text = string.format(lobbyOn and "Back to headquarters in %d ..." or "Next race in %d ...", secondsLeft())
		end
		local again = modalKind == "results" and card and card:FindFirstChild("RaceAgain")
		if again then
			again.Text = ready and "✔ READY!" or "RACE AGAIN"
			again.BackgroundColor3 = ready and Color3.fromRGB(40, 104, 74) or GREEN
		end
	else
		bannerTitle.Text = "Reindeer Run"
		bannerSub.Text = "Waiting for players..."
		bannerSub.TextColor3 = SUB_COLOR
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

	-- OPEN PRESENT: there as soon as my present is safe
	local secured = racing and phase == "Racing" and player:GetAttribute("RRCarry") == "Secured"
	openButton.Visible = secured and modalKind == nil
	if secured then
		local safe = player:GetAttribute("RRSafe") == true
		openLabel.Text = safe and "🎁 OPEN PRESENT" or "↩ BACK OVER THE GREEN LINE"
		openLabel.TextSize = safe and 38 or 26
		openButton.BackgroundColor3 = safe and GOLD or Color3.fromRGB(150, 165, 190)
		openButton:SetAttribute("Safe", safe)
		local opensAt = player:GetAttribute("RROpensAt") or 0
		if not safe then
			openHint.Text = "Presents open in the safe zone only"
		elseif opensAt > 0 then
			openHint.Text = string.format("%s  (opens by itself in %d)", TOUCH and "Tap here!" or "Press E, or click here!", math.max(0, math.ceil(opensAt - now())))
		else
			openHint.Text = TOUCH and "Tap here!" or "Press E, or click here!"
		end
	end

	-- stats: hearts, magic sparks and the power buttons; above them, the powers that work by themselves
	-- (out of the way while a new toy is being shown: the card is about that toy's button)
	statsCard.Visible = racing and (phase == "Racing" or phase == "Results") and not secured and not revealHolder.Visible
	livesLabel.Text = string.rep("♥", lives) .. '<font color="#51607A">' .. string.rep("♥", math.max(0, Config.LIVES - lives)) .. "</font>"
	local owned = parsePairs(player:GetAttribute("RRPowers"))
	local sparks = player:GetAttribute("RRSparks") or Config.MAGIC_PER_PRESENT
	local sparkMax = player:GetAttribute("RRSparkMax") or Config.MAGIC_PER_PRESENT
	local hasMagic = (owned.Shield or 0) > 0
	for name in pairs(owned) do
		if POWERS[name] and POWERS[name].button then
			hasMagic = true
		end
	end
	local toyCount = 0
	for _ in string.gmatch(player:GetAttribute("RRToys") or "", "[^,]+") do
		toyCount = toyCount + 1
	end
	if hasMagic then
		-- magic sparks, under the hearts: how many more powers may be used on this present
		extrasLabel.Text = string.format('<font color="#FFD250">%s</font><font color="#51607A">%s</font> magic', string.rep(POWERS.Spark.icon, math.max(0, sparks)), string.rep(POWERS.Spark.icon, math.max(0, sparkMax - sparks)))
	else
		extrasLabel.Text = string.format('<font color="#96A5BE">Toys %d</font>', toyCount)
	end
	local shield = player:GetAttribute("RRShield") or 0
	local signature = player:GetAttribute("RRPowers") or ""
	if signature ~= powerSignature then
		powerSignature = signature
		buildPowerButtons(owned)
	end
	if signature ~= autoSignature then
		autoSignature = signature
		buildAutoChips(owned, shield)
	end
	autoStrip.Visible = statsCard.Visible and next(autoChips) ~= nil
	for name, chip in pairs(autoChips) do
		local value = autoValue(name, owned[name] or 1, shield)
		chip.Text = POWERS[name].icon .. " " .. value
		chip.TextColor3 = (name == "Shield" and shield <= 0) and DIM or SNOW
		chip:SetAttribute("Value", value)
	end
	local headStart = owned.HeadStart or 0
	wakeLabel.Text = headStart > 0 and string.format("%s HEAD START!  %s", POWERS.HeadStart.icon, autoValue("HeadStart", headStart, 0)) or "Shh... it is waking up!"
	wakeFill.BackgroundColor3 = headStart > 0 and Color3.fromRGB(150, 235, 175) or Color3.fromRGB(150, 120, 235)
	wakeLabel.TextColor3 = SNOW
	local resting = parsePairs(player:GetAttribute("RRResting"))
	local spent = sparks <= 0 and player:GetAttribute("RRCarry") == "Carrying"
	-- (its button is built a moment after the toy is found: give it that moment)
	if coach and (now() > coach.untilAt or (not powerButtons[coach.power] and now() > coach.since + 3) or not racing or phase ~= "Racing") then
		coach = nil
	end
	gui:SetAttribute("Coach", coach and coach.power or "")
	for name, entry in pairs(powerButtons) do
		local left = (resting[name] or 0) - now()
		local activeLeft = (powerActive[name] or 0) - now()
		local state = "ready"
		if activeLeft > 0 then
			state = "active"
		elseif left > 0 then
			state = "resting"
		elseif spent then
			state = "nosparks"
		end
		entry.cover.Visible = state == "resting" or state == "nosparks"
		if state == "resting" then
			entry.count.Text = tostring(math.ceil(left))
		elseif state == "nosparks" then
			entry.count.Text = POWERS.Spark.icon .. "0" -- no magic sparks left for this present
		end
		entry.ring.Color = state == "active" and GOLD or SNOW
		entry.ring.Thickness = state == "active" and 6 or 3
		entry.ring.Transparency = state == "active" and 0 or 0.25
		entry.caption.Text = state == "active" and "ON!" or entry.short
		entry.button:SetAttribute("State", state)
		local coaching = coach ~= nil and coach.power == name and not revealHolder.Visible
		entry.coach.Visible = coaching
		if coaching then
			entry.coach.Text = "TRY IT!  " .. howToPress(name)
		end
	end

	-- objective
	local info = OBJECTIVES[objectiveKey] or OBJECTIVES.None
	local guided = firstRun and racing and phase == "Racing" and completed == 0
	local step = guided and FIRST_STEP[objectiveKey] or nil
	local coaching = coach ~= nil and racing and phase == "Racing" and objectiveKey == "GoToRegion"
	if coaching then
		step = FIRST_STEPS
	end
	objectiveStep.Visible = step ~= nil
	if step then
		objectiveStep.Text = string.format("%d/%d", step, FIRST_STEPS)
	end
	if coaching then
		-- the last step of the first present: try the new magic button (the arrow already points the way on)
		objectiveLabel.Text = string.format("Try your new magic: %s!", string.lower(howToPress(coach.power)))
	elseif objectiveKey == "GoToRegion" then
		objectiveLabel.Text = string.format(info[1], string.upper(LEVELS[level].name))
	else
		objectiveLabel.Text = guided and FIRST_TEXT[objectiveKey] or info[1]
	end
	objective.Visible = not dock.Visible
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
	AlreadyTaken = "Someone already grabbed that one!",
	AlreadyCarrying = "You can only carry one present!",
	TooFar = "Get a little closer!",
	TimedOut = "Wait for your time-out to finish.",
	NotSafeYet = "Run over the green line first!",
	NotInSafeZone = "Step back over the green line to open it!",
	PowerResting = "That magic is resting. Watch its number count down!",
	NotARacer = "Press READY TO RACE to join in!",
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
			if remotes:GetAttribute("Lobby") == true then
				showToast("A race has started. Press JOIN THE RACE to jump in!", SNOW, 3)
			else
				showToast("Race started - you are in the next one!", SNOW, 2.5)
			end
		elseif data.back then
			showToast("Welcome back! Carry on where you were.", GREEN, 3)
		elseif data.late then
			showToast("You joined the race - GO!", GOLD, 3)
		end
	elseif kind == "RaceFull" then
		showToast("Every place is taken. You are first in line!", SNOW, 3)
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
			tipOnce("magic", 1.8, string.format("%s for magic when it chases you! %d sparks per present.", howToPress(powerList[1]), Config.MAGIC_PER_PRESENT))
		end
	elseif kind == "Escaped" then
		Sfx.escaped()
		showToast(TOUCH and "SAFE! Tap OPEN PRESENT!" or "SAFE! Press E to open it!", GREEN, 2.2)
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
		powerActive[data.power] = now() + (tonumber(data.seconds) or 0)
		if coach and coach.power == data.power then
			-- the first press of the first magic button: that is the lesson
			coach = nil
			showToast("That is your magic! Use it when the reindeer chases you.", GOLD, 3.5)
		else
			showToast(POWER_TOAST[data.power] or "Magic!", POWER_COLORS[data.power] or GOLD, 1.2)
		end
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
		-- the first toy of a race has a button: have them press it once, there and then
		-- (with nothing in hand it costs no magic spark)
		local gain = type(data.gains) == "table" and data.gains[1] or nil
		if data.first and not data.finished and gain and POWERS[gain.power] and POWERS[gain.power].button and not tipped["coach"] then
			tipped["coach"] = true
			coach = { power = gain.power, since = now(), untilAt = now() + 40 }
		end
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
	-- the two big buttons breathe, so that they are found
	if not calm then
		local breathe = 1 + math.sin(spin * 5) * 0.03
		if openButton.Visible and os.clock() - openPressedAt > 0.4 then
			openSqueeze.Scale = breathe
		end
		if dock.Visible and player:GetAttribute("RRReady") ~= true and os.clock() - readyPressedAt > 0.4 then
			readySqueeze.Scale = breathe
		end
	end
	-- the reindeer is waking: how long is left of the head start
	local wakeAt, carryAt = player:GetAttribute("RRWake") or 0, player:GetAttribute("RRCarryAt") or 0
	local serverNow = workspace:GetServerTimeNow()
	if carryAt > 0 and wakeAt > serverNow and wakeAt - carryAt > 0.05 then
		wakeBar.Visible = true
		wakeFill.Size = UDim2.fromScale(math.clamp((wakeAt - serverNow) / (wakeAt - carryAt), 0, 1), 1)
	elseif wakeBar.Visible then
		wakeBar.Visible = false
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
