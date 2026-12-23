--[[
	Reindeer Run - heads-up display (client).

	Reads everything from replicated attributes:
	  ReplicatedStorage.ReindeerRunRemotes  : Phase, Deadline, Practice, WinnerName, Standings ...
	  each Player                           : RRRacing, RRLevel, RRLives, RRToys, RRObjective,
	                                          RRPowers, RRResting, RRShield, RRDanger, RRTarget,
	                                          RRPath ...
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

	The three big buttons are the same shape, each with its key on a key cap:
	  READY TO RACE   bottom centre, at headquarters            (ENTER)
	  OPEN PRESENT    bottom centre, once a present is safe      (E)
	  RACE AGAIN      on the results card                         (ENTER)
	and the magic buttons (Q R F C V) are on the card with the hearts: see PowerBar.

	Where things go (the same on PC, tablet and phone):
	  top centre     the level banner, the row of level numbers, and warnings
	                 (all on solid backings: name tags in the world never show
	                 through them)
	  top right      standings, with the Help and Toy Book buttons underneath
	  bottom centre  from the bottom up: hearts, sparks and magic buttons (on a
	                 phone, beside the right thumb); the AUTO strip; what to do
	                 next. At headquarters: the READY TO RACE button and its helpers
	  left side      nothing of ours: the top-left belongs to Roblox's chat and
	                 the bottom-left to the on-screen thumbstick
	  bottom right   nothing of ours: Roblox's jump button lives there

	Sized with one UIScale so that the smallest text is still about 11 pixels
	tall on a 360-pixel-high phone. The looks (colours, corners, buttons, key
	caps) are in HudKit; the magic buttons in PowerBar; the results in ResultsCard.

	Nothing here hard-codes how many levels there are or what they are called:
	it all follows Config.LEVELS.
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
local CollectionService = game:GetService("CollectionService")
local Kit = require(script.Parent:WaitForChild("HudKit"))
local PowerBar = require(script.Parent:WaitForChild("PowerBar"))
local ResultsCard = require(script.Parent:WaitForChild("ResultsCard"))

local LEVELS = Config.LEVELS
local LEVEL_COUNT = #LEVELS

-- Palette and builders: one set for the whole screen (HudKit) ----------------------------
local NIGHT, PANEL, SNOW, RED, GREEN, GOLD, BLUE, DIM = Kit.NIGHT, Kit.PANEL, Kit.SNOW, Kit.RED, Kit.GREEN, Kit.GOLD, Kit.BLUE, Kit.DIM
local TITLE_FONT = Kit.TITLE_FONT
local new, corner, stroke, text, panel = Kit.new, Kit.corner, Kit.stroke, Kit.text, Kit.panel

local POWERS = Config.POWERS
local POWER_COLORS = PowerBar.COLORS
local TOUCH = UserInputService.TouchEnabled
local PRESS = TOUCH and "Tap" or "Press" -- the same word for the same action, everywhere
-- how long the screen's own little ceremonies last (Config, "The player's screen")
local CEREMONY = {
	levelComplete = Config.SCREEN_LEVEL_COMPLETE_SECONDS or 2.4, -- "LEVEL 3 COMPLETE!"
	nextLevel = Config.SCREEN_NEXT_LEVEL_SECONDS or 5, -- "NEXT: LEVEL 4 - DONNER", counted from when the toy card has gone
	longest = Config.SCREEN_TRANSITION_MAX_SECONDS or 14, -- the two together, at most
	winner = Config.SCREEN_WINNER_SECONDS or 2.6, -- the winner's name, before the results card
}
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
-- What a level's reindeer is known for, in a few words.
local function signatureOf(level)
	return level.signature or level.blurb or ""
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

-- The room the magic buttons have on this screen (see PowerBar.place).
local barRoom = { width = 1000, left = 0, right = 1000, phone = false, scale = 1 }
local objective -- (built further down; moved by updateScale)
local OBJECTIVE_WIDTH, OBJECTIVE_HEIGHT = 560, 60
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
	local small = math.min(usable.X, usable.Y + 58) <= 500
	local jumpRoom = small and 96 or 216
	boardRoom = (usable.Y - jumpRoom) / scale
	-- at headquarters the standings can list more than six (people who are not
	-- ready yet, and the AI racers on the line): only as many rows as fit
	boardMaxRows = math.clamp(math.floor((boardRoom - (6 + 66 + 8 + 74) + 6) / 27), 6, 8)
	local rootWidth, rootHeight = usable.X / scale, usable.Y / scale
	toastWidth = math.clamp(rootWidth - 2 * (BOARD_WIDTH + 26), 360, 760)
	-- on a very short phone the message is squeezed between the warning line
	-- (ends at 196) and the line that says what to do next
	local bottomStack = PowerBar.TOP + OBJECTIVE_HEIGHT + 6
	toastHeight = math.clamp(rootHeight - bottomStack - 204 - 6, 58, TOAST_HEIGHT)
	if toast then
		toast.Size = UDim2.fromOffset(toastWidth, toastHeight)
		-- in the middle of a tall screen; on a short one, just below the warning line
		toast.Position = UDim2.new(0.5, 0, 0, math.max(0.42 * rootHeight, 204 + toastHeight / 2))
	end
	if revealHolder then
		-- (on the shortest phones the toy card is as tall as the screen: keep its top on it)
		revealHolder.Position = UDim2.new(0.5, 0, 0, math.max(0.46 * rootHeight, REVEAL_H / 2 + 2))
	end
	-- The magic buttons stay between Roblox's thumbstick (the left quarter of a
	-- touch screen) and its jump button (95 pixels from the right-hand edge of a
	-- small screen, 170 on a big one: measured in the Device Simulator). On a
	-- phone they sit right beside the jump button, where the right thumb is.
	barRoom.width = rootWidth
	barRoom.left = usable.X * 0.24 / scale
	barRoom.right = (usable.X - (small and 95 or 170) - 10) / scale
	barRoom.phone = small
	barRoom.scale = scale
	if objective then
		-- what to do next: in the middle, but never under the two buttons below the standings
		local x = math.min(rootWidth / 2, rootWidth - (10 + 124 + 10 + 124 + 14) - OBJECTIVE_WIDTH / 2)
		objective.Position = UDim2.new(0, x, 1, -PowerBar.TOP)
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
-- Solid backings: the name tags over the racers in the world are drawn under
-- these panels, never through them.
local SUB_COLOR = Kit.SUB
local bannerTitle = text({ Name = "Title", Font = TITLE_FONT, TextSize = 30, Size = UDim2.new(1, -16, 0, 36), Position = UDim2.fromOffset(8, 4), TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd })
bannerTitle:SetAttribute("CanTruncate", true) -- a very long player name in "... wins!"
local bannerSub = text({ Name = "Sub", TextSize = 19, TextColor3 = SUB_COLOR, Size = UDim2.new(1, -16, 0, 44), Position = UDim2.fromOffset(8, 40) })
local bannerPop = new("UIScale", { Scale = 1 })
local banner = panel({ Name = "Banner", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 6), Size = UDim2.fromOffset(BANNER_WIDTH, 88), BackgroundTransparency = 0 }, { bannerTitle, bannerSub, bannerPop })
local bannerStroke = banner:FindFirstChildOfClass("UIStroke")
banner.Parent = root
-- (at headquarters the banner is one line, 46 high: the view of the start line stays open)

-- The row of level numbers: as many as there are levels, sized so that they
-- always fit under the banner (nine fit at full size; more get smaller).
local track, pips = nil, {}
local function buildTrack(count)
	if track then
		track:Destroy()
	end
	pips = {}
	local gap = count > 9 and 5 or 8
	local pipSize = math.clamp(math.floor((BANNER_WIDTH - 12 - (count - 1) * gap) / count), 24, 36)
	track = new("Frame", { Name = "Track", BackgroundColor3 = NIGHT, BackgroundTransparency = 0, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 97), Size = UDim2.fromOffset(count * (pipSize + gap) - gap + 12, 44), Visible = false }, {
		corner(22),
		new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, gap), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	stroke(SNOW, 2, 0.55).Parent = track
	track.Parent = root
	for i = 1, count do
		local pip = new("TextLabel", {
			Name = "Pip" .. i,
			LayoutOrder = i,
			Size = UDim2.fromOffset(pipSize, pipSize),
			BackgroundColor3 = PANEL,
			BorderSizePixel = 0,
			Font = TITLE_FONT,
			TextSize = 19,
			TextColor3 = DIM,
			Text = tostring(i),
		}, { corner(pipSize / 2) })
		local ring = stroke(DIM, 2, 0.3)
		ring.Parent = pip
		pip.Parent = track
		pips[i] = { label = pip, ring = ring }
	end
end
buildTrack(LEVEL_COUNT)
-- (the layout checks can ask for the row as it would be with another number of levels)
gui:GetAttributeChangedSignal("PretendLevels"):Connect(function()
	local visible = track.Visible
	buildTrack(math.clamp(tonumber(gui:GetAttribute("PretendLevels")) or LEVEL_COUNT, 1, 16))
	track.Visible = visible
end)

-- Standings (top right), with the two buttons underneath ---------------------------------
local boardTitle = text({ Name = "Title", Font = TITLE_FONT, TextSize = 20, TextColor3 = GOLD, Size = UDim2.new(1, 0, 0, 26), Position = UDim2.fromOffset(0, 5) })
local boardLayout = new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder })
local boardList = new("Frame", { Name = "List", BackgroundTransparency = 1, Position = UDim2.fromOffset(8, 34), Size = UDim2.new(1, -16, 1, -40) }, { boardLayout })
-- "Are we in the same game?": the server's short name. Same name on every
-- screen = same server.
local sessionLabel = text({ Name = "Session", TextSize = 19, TextColor3 = Kit.SUB, TextWrapped = false, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -4), Size = UDim2.new(1, 0, 0, 24) })
local board = panel({ Name = "Standings", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 6), Size = UDim2.fromOffset(BOARD_WIDTH, 104), BackgroundTransparency = 0 }, { boardTitle, boardList, sessionLabel })
board.Parent = root

-- Big enough to tap on a phone (about 74 x 44 pixels at the smallest scale).
local helpButton = Kit.button({ Name = "HelpButton", Text = "? Help", BackgroundColor3 = BLUE, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -144, 0, 92), Size = UDim2.fromOffset(124, 74) })
helpButton.Parent = root
local bookButton = Kit.button({ Name = "BookButton", Text = "Toy Book", BackgroundColor3 = Color3.fromRGB(170, 100, 220), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 92), Size = UDim2.fromOffset(124, 74) })
bookButton.Parent = root
local function placeButtons()
	local y = 6 + board.Size.Y.Offset + 8
	helpButton.Position = UDim2.new(1, -144, 0, y)
	bookButton.Position = UDim2.new(1, -10, 0, y)
end

-- What to do next: a few words and an arrow that turns to point the way. It sits
-- just above my hearts and my magic buttons.
local objectiveArrow = text({ Name = "Arrow", Font = TITLE_FONT, TextSize = 36, Text = "▲", TextColor3 = GOLD, TextWrapped = false, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 36, 0.5, 0), Size = UDim2.fromOffset(48, 48), Visible = false })
local objectiveLabel = text({ Name = "Text", Font = TITLE_FONT, TextSize = 24, Size = UDim2.new(1, -132, 1, 0), Position = UDim2.fromOffset(66, 0) })
-- during a player's very first present: "1/5" ... "5/5"
local objectiveStep = new("TextLabel", { Name = "Step", Font = TITLE_FONT, TextSize = 22, TextColor3 = NIGHT, BackgroundColor3 = GOLD, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(50, 50), Text = "1/5", Visible = false }, { corner(25) })
objective = panel({ Name = "Objective", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -PowerBar.TOP), Size = UDim2.fromOffset(OBJECTIVE_WIDTH, OBJECTIVE_HEIGHT), BackgroundColor3 = NIGHT }, { objectiveArrow, objectiveLabel, objectiveStep })
local objectiveStroke = objective:FindFirstChildOfClass("UIStroke")
-- (the last reindeer can mark a racer: the seconds the mark still lasts)
local markBadge = new("TextLabel", { Name = "Mark", Font = TITLE_FONT, TextSize = 22, TextColor3 = NIGHT, TextWrapped = false, BackgroundColor3 = GOLD, BorderSizePixel = 0, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0), Size = UDim2.fromOffset(58, 44), Text = "", Visible = false, ZIndex = 2 }, { corner(Kit.RADIUS.chip) })
stroke(RED, 3, 0).Parent = markBadge
markBadge.Parent = objective
objective.Parent = root

-- My hearts, my sparks and my magic buttons; the AUTO strip above them (PowerBar).
local showToast -- defined further down
local bar = PowerBar.new({
	root = root,
	Kit = Kit,
	Config = Config,
	Sfx = Sfx,
	Settings = Settings,
	pressEvent = pressEvent,
	touch = TOUCH,
	now = function()
		return workspace:GetServerTimeNow()
	end,
	showToast = function(...)
		showToast(...)
	end,
})
local barState = { owned = {}, resting = {}, room = barRoom }

-- OPEN PRESENT: the big button that appears once my present is safe ------------------------------
local openParts = Kit.bigButton({ name = "OpenPresent", label = "🎁 OPEN PRESENT", color = GOLD, textColor = NIGHT, key = "E", touch = TOUCH, hint = true, height = 104, zIndex = 14 })
local openButton = openParts.button
openButton.AnchorPoint = Vector2.new(0.5, 1)
openButton.Position = UDim2.new(0.5, 0, 1, -16)
openButton.Visible = false
openButton.Parent = root
local openPressedAt = 0
local function pressOpen()
	if not openButton.Visible then
		return
	end
	pressEvent:FireServer("Open")
	openPressedAt = os.clock()
	openParts.squeeze.Scale = 0.9
	TweenService:Create(openParts.squeeze, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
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
local readyParts = Kit.bigButton({ name = "ReadyButton", label = "READY TO RACE", color = GREEN, key = "Enter", touch = TOUCH, height = 82, zIndex = 13 })
local readyButton, readyLabel = readyParts.button, readyParts.label
readyButton.AnchorPoint = Vector2.new(0.5, 0)
readyButton.Position = UDim2.new(0.5, 0, 0, 52)
readyButton.Parent = dock
local readyNote = text({ Name = "ReadyNote", TextSize = 19, TextColor3 = SNOW, TextStrokeColor3 = NIGHT, TextStrokeTransparency = 0.3, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(0, 136), Size = UDim2.new(1, 0, 0, 26) })
readyNote:SetAttribute("CanTruncate", true) -- a long list of friends' names
readyNote.Parent = dock
local function dockButton(name, label, color, x, width)
	local b = Kit.button({ Name = name, Text = label, BackgroundColor3 = color, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, x, 0, 166), Size = UDim2.fromOffset(width, 58), ZIndex = 13 })
	b.Parent = dock
	return b
end
local friendsButton = dockButton("PlayWithFriends", "🤝 Play with friends", BLUE, -172, 268)
local controlsButton = dockButton("Controls", "Controls", Color3.fromRGB(60, 140, 150), 58, 172)
local settingsButton = dockButton("Settings", "Settings", Kit.GREY, 232, 160)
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
	readyParts.squeeze.Scale = 0.9
	TweenService:Create(readyParts.squeeze, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end
readyButton.Activated:Connect(pressReady)

-- 3 ... 2 ... 1 on the start line
local bigCount = text({ Name = "BigCount", Font = TITLE_FONT, TextSize = 150, TextColor3 = GOLD, TextStrokeColor3 = NIGHT, TextStrokeTransparency = 0, TextWrapped = false, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.4), Size = UDim2.fromOffset(300, 170), Visible = false, ZIndex = 22 })
bigCount.Parent = root

local modalKind = nil -- which pop-up card is open (set further down)
UserInputService.InputBegan:Connect(function(input, typing)
	if typing then
		return
	end
	if input.UserInputType == Enum.UserInputType.Keyboard then
		for index = 1, #PowerBar.KEYCODES do
			if input.KeyCode == PowerBar.KEYCODES[index] or input.KeyCode == PowerBar.NUMBER_KEYCODES[index] then
				bar:useIndex(index)
			end
		end
		if input.KeyCode == Enum.KeyCode.E then
			pressOpen()
		elseif input.KeyCode == Enum.KeyCode.Return or input.KeyCode == Enum.KeyCode.KeypadEnter then
			if openButton.Visible then
				pressOpen()
			else
				if modalKind == "results" then
					gui:SetAttribute("ResultsReady", true) -- ENTER on the results card is RACE AGAIN
				end
				pressReady()
			end
		end
	elseif input.UserInputType == Enum.UserInputType.Gamepad1 then
		if input.KeyCode == Enum.KeyCode.ButtonX then
			pressOpen()
		elseif input.KeyCode == Enum.KeyCode.ButtonY then
			if modalKind == "results" then
				gui:SetAttribute("ResultsReady", true)
			end
			pressReady()
		elseif input.KeyCode == Enum.KeyCode.ButtonL1 then
			bar:useIndex(1)
		elseif input.KeyCode == Enum.KeyCode.ButtonR1 then
			bar:useIndex(2)
		end
	end
end)

-- A big warning under the level numbers while the reindeer is after me. While it
-- simply chases, the line says so and an arrow in it turns to point at the
-- reindeer, with how far away it is: readable whatever is in the way in the world.
-- (short words at a fixed size: text that shrinks to fit was cut off on small phones)
local alert = text({ Name = "Alert", Font = TITLE_FONT, TextSize = 26, TextWrapped = false, TextColor3 = SNOW, TextStrokeColor3 = NIGHT, TextStrokeTransparency = 0, BackgroundColor3 = RED, BackgroundTransparency = 0, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 146), Size = UDim2.fromOffset(420, 50), Visible = false, ZIndex = 18 })
corner(14).Parent = alert
local chasePointer = text({ Name = "Pointer", Font = TITLE_FONT, TextSize = 30, Text = "▲", TextWrapped = false, TextStrokeColor3 = NIGHT, TextStrokeTransparency = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 30, 0.5, 0), Size = UDim2.fromOffset(40, 40), Visible = false, ZIndex = 19 })
chasePointer.Parent = alert
local chaseFar = text({ Name = "Far", Font = TITLE_FONT, TextSize = 19, TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(84, 30), Visible = false, ZIndex = 19 })
chaseFar.Parent = alert
-- "It is waking up!": the moment between taking a present and the chase, as a
-- bar that runs out. A Head Start toy makes it longer, and says so.
local wakeFill = new("Frame", { Name = "Fill", BackgroundColor3 = Color3.fromRGB(150, 120, 235), BorderSizePixel = 0, Size = UDim2.fromScale(1, 1) }, { corner(12) })
local wakeLabel = text({ Name = "Text", Font = TITLE_FONT, TextSize = 22, TextWrapped = false, TextStrokeColor3 = NIGHT, TextStrokeTransparency = 0.2, Size = UDim2.fromScale(1, 1), ZIndex = 18 })
local wakeBar = new("Frame", { Name = "WakeBar", BackgroundColor3 = NIGHT, BackgroundTransparency = 0.1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 150), Size = UDim2.fromOffset(400, 40), Visible = false, ZIndex = 17 }, { corner(12), wakeFill, wakeLabel })
stroke(SNOW, 2, 0.4).Parent = wakeBar
wakeBar.Parent = root
alert.Parent = root

local CHASE_COLOR = Color3.fromRGB(196, 78, 30)
local ALERTS = {
	chase = { "%s is chasing!", CHASE_COLOR },
	windup = { "STOMP! Leave the red lane!", RED },
	charge = { "CHARGE! Leave the lane!", RED },
	leapwind = { "POUNCE! Leave the ring!", Color3.fromRGB(225, 120, 40) },
	leap = { "POUNCE! Leave the ring!", Color3.fromRGB(225, 120, 40) },
	search = { "It lost you! Go go go!", GREEN },
	recover = { "It is dizzy! Go go go!", GREEN },
	-- the last reindeer's searchlight: about to sweep, and sweeping (two lines of smaller words;
	-- %s is the reindeer's own name, from Config)
	beamwind = { "%s's antlers are glowing - get behind something!", Color3.fromRGB(150, 96, 20), true },
	beam = { "The light is searching - stay in the shadow!", Color3.fromRGB(150, 96, 20), true },
}
-- The reindeer of my level, as it is on this device (it arrives with its part of the world).
local myDeer = { model = nil, level = 0, root = nil }
local function deerOfLevel(level)
	if myDeer.level ~= level or not (myDeer.model and myDeer.model.Parent) then
		myDeer.model, myDeer.level, myDeer.root = nil, level, nil
		for _, model in ipairs(CollectionService:GetTagged("ReindeerRunDeer")) do
			if model:GetAttribute("Level") == level and model:IsDescendantOf(workspace) then
				myDeer.model = model
				myDeer.root = model.PrimaryPart or model:FindFirstChild("Root")
			end
		end
	end
	return myDeer.model
end

-- Toast (transient messages) -------------------------------------------------------------
-- The text shrinks (40 down to 14 pixels) rather than spill over the standings
-- when a long message meets a short, narrow phone. A dark plate the size of the
-- words lies behind them, so that they can be read over snow, name tags and the
-- present in the player's hands. While a toy card is up, a message waits for it
-- to be put away: the card has the middle of the screen.
toast = text({ Name = "Toast", Font = TITLE_FONT, TextSize = 40, TextScaled = true, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromOffset(toastWidth, TOAST_HEIGHT), TextTransparency = 1, TextStrokeTransparency = 1, TextStrokeColor3 = NIGHT, ZIndex = 20 })
new("UITextSizeConstraint", { MaxTextSize = 40, MinTextSize = 14 }).Parent = toast
local toastBack = new("Frame", { Name = "ToastBack", BackgroundColor3 = NIGHT, BackgroundTransparency = 1, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(10, 10), ZIndex = 19 }, { corner(14) })
toastBack.Parent = root
toast.Parent = root
local toastToken = 0
local toastFade = nil -- the last message fading out
local toastWaiting = nil -- { message, color, seconds, at }: held back while a toy card is up
local toastNow = nil -- the message on the screen: { message, color, untilAt }
function showToast(message, color, seconds, evenOverCard)
	if ((revealHolder and revealHolder.Visible) or modalKind == "results") and not evenOverCard then
		-- (the results card has the middle of the screen to itself, as a toy card does)
		toastWaiting = { message = message, color = color, seconds = seconds, at = os.clock() }
		return
	end
	toastToken = toastToken + 1
	local token = toastToken
	if toastFade then
		-- (a message that arrives while the last one fades must not be faded out with it)
		toastFade:Cancel()
		toastFade = nil
	end
	toastNow = { message = message, color = color, untilAt = os.clock() + (seconds or 2.2) }
	toast.Text = message
	toast.TextColor3 = color or SNOW
	toast.TextTransparency = 0
	toast.TextStrokeTransparency = 0.1
	toastBack.BackgroundTransparency = 0.25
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
			TweenService:Create(toastBack, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play()
		end
	end)
end

-- Time-out overlay -------------------------------------------------------------------------
-- The dimming is a layer of its own that covers the whole screen, edge to edge,
-- under Roblox's top bar and into the notches of a phone; the words are with
-- the rest of the display.
local dimGui = new("ScreenGui", { Name = "ReindeerRunDim", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 4, Enabled = false })
pcall(function()
	(dimGui :: any).ScreenInsets = Enum.ScreenInsets.None
end)
new("Frame", { Name = "Shade", BackgroundColor3 = NIGHT, BackgroundTransparency = 0.35, BorderSizePixel = 0, Position = UDim2.fromOffset(-2, -2), Size = UDim2.new(1, 4, 1, 4) }).Parent = dimGui
local timeoutCount = text({ Name = "Count", Font = TITLE_FONT, TextSize = 120, TextColor3 = GOLD, TextStrokeColor3 = NIGHT, TextStrokeTransparency = 0.2, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(300, 140) })
local timeoutOverlay = new("Frame", { Name = "Timeout", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 15 }, {
	text({ Font = TITLE_FONT, TextSize = 46, TextColor3 = SNOW, TextStrokeColor3 = NIGHT, TextStrokeTransparency = 0.2, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.3), Size = UDim2.fromOffset(700, 60), Text = "TIME OUT!" }),
	timeoutCount,
	text({ TextSize = 24, TextStrokeColor3 = NIGHT, TextStrokeTransparency = 0.2, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.68), Size = UDim2.fromOffset(700, 60), Text = "Catch your breath. You keep your level and your toys!" }),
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
-- exact numbers in small print. Its heading says which level that present
-- completed. Tap it to put it away.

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
	-- the card has the middle of the screen: a message that is up makes way at once,
	-- and comes back when the card has gone if it had more than a moment left
	if toastNow and toast.TextTransparency < 0.9 then
		toastToken = toastToken + 1
		if toastFade then
			toastFade:Cancel()
			toastFade = nil
		end
		toast.TextTransparency, toast.TextStrokeTransparency, toastBack.BackgroundTransparency = 1, 1, 1
		local left = toastNow.untilAt - os.clock()
		toastWaiting = left > 1 and { message = toastNow.message, color = toastNow.color, seconds = left, at = os.clock() } or nil
	else
		toastWaiting = nil
	end
	toastNow = nil
	revealHolder:ClearAllChildren()
	spinning = {}
	local color = rarityColor(data.rarity)
	local card = panel({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = NIGHT, BackgroundTransparency = 0.05 }, {})
	card:FindFirstChildOfClass("UIStroke").Color = color
	card:FindFirstChildOfClass("UIStroke").Thickness = 4
	card:FindFirstChildOfClass("UIStroke").Transparency = 0
	local levelDone = tonumber(data.level)
	local heading = data.isNew and "NEW magic toy!" or "You found a magic toy!"
	if levelDone and data.finished then
		heading = string.format("ALL %d LEVELS COMPLETE!", LEVEL_COUNT)
	elseif levelDone then
		heading = string.format("LEVEL %d COMPLETE!", levelDone)
	end
	text({ Name = "Heading", Font = TITLE_FONT, TextSize = 24, TextColor3 = (levelDone or data.isNew) and GOLD or SNOW, TextWrapped = false, Size = UDim2.new(1, 0, 0, 30), Position = UDim2.fromOffset(0, 8), Text = heading }).Parent = card
	local viewport, camera = toyViewport(data.toy, true)
	viewport.Size = UDim2.fromOffset(128, 128)
	viewport.AnchorPoint = Vector2.new(0.5, 0)
	viewport.Position = UDim2.new(0.5, 0, 0, 36)
	viewport.Parent = card
	spinning[camera] = true
	if data.isNew and levelDone then
		-- (the heading is about the level: a toy that is new to the Toy Book wears a badge)
		new("TextLabel", { Name = "NewBadge", Font = TITLE_FONT, TextSize = 19, TextColor3 = SNOW, BackgroundColor3 = RED, BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 0), Position = UDim2.new(0.5, 50, 0, 44), Size = UDim2.fromOffset(62, 26), Rotation = 8, Text = "NEW!" }, { corner(Kit.RADIUS.chip) }).Parent = card
	end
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
				kind = TOUCH and "TAP ITS BUTTON" or ("PRESS " .. (bar:keyName(gain.power) or bar:nextKey()))
			elseif not power.instant then
				kind, kindColor = "AUTO", Kit.MINT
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
		kind, kindColor = "AUTO", Kit.MINT
	end
	if data.heart then
		if headline == "" then
			headline, detail = "❤  +1 HEART", "You got a heart back!"
		else
			detail = detail .. "   ❤ +1 heart"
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
	-- where the race goes from here, and how to put the card away
	local carryOn = TOUCH and "tap to carry on" or "click to carry on"
	local nextLevel = levelDone and not data.finished and LEVELS[levelDone + 1] or nil
	local closing = data.finished and "" or (nextLevel and string.format("Next: %s  ·  %s", string.upper(nextLevel.name), carryOn) or ((string.gsub(carryOn, "^%l", string.upper))))
	local close = text({ Name = "Close", TextSize = 19, TextColor3 = nextLevel and SNOW or DIM, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd, Size = UDim2.new(1, -24, 0, 24), Position = UDim2.fromOffset(12, 408), Text = closing })
	close:SetAttribute("CanTruncate", true)
	close.Parent = card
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
		-- a message that waited for the card is shown now, if it is still news
		local waiting = toastWaiting
		toastWaiting = nil
		if waiting and os.clock() - waiting.at < 8 then
			showToast(waiting.message, waiting.color, waiting.seconds)
		end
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
local function closeModal()
	local wasResults = modalKind == "results"
	modal.Visible = false
	modal:ClearAllChildren()
	modalKind = nil
	if wasResults then
		-- a message held back while the results had the screen is shown now, if it is still news
		local waiting = toastWaiting
		toastWaiting = nil
		if waiting and os.clock() - waiting.at < 8 then
			showToast(waiting.message, waiting.color, waiting.seconds)
		end
	end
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
	local close = Kit.button({ Name = "Close", Text = "X", TextSize = 28, BackgroundColor3 = RED, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -6, 0, 6), Size = UDim2.fromOffset(66, 56) })
	close.Activated:Connect(closeModal)
	close.Parent = card
	card.Parent = modal
	modal.Visible = true
	return card
end

local openControls -- defined just below

local HOW_TO = {
	{ "🎁", "Follow the arrow and the sparkles. Sneak up to the sleeping reindeer and GRAB a present!" },
	{ "🦌", "That wakes it. RUN back over the green line - you are safe there!" },
	{ "✨", string.format("%s OPEN PRESENT. Every toy inside has a magic power!", TOUCH and "Tap" or "Press E for") },
	{ "⚡", string.format("Magic buttons: %s one that says READY when the reindeer chases you!", TOUCH and "tap" or "press") },
	{ "🏆", string.format("Beat all %d reindeer before the other racers do!", LEVEL_COUNT) },
}

local LIVES_NOTE = "♥♥♥  Caught? You lose the present and a heart. Green presents are easier, red are luckier, gold are the riskiest - and never hold a Common toy!"

local function fillHowTo(card, top, rowHeight)
	for i, row in ipairs(HOW_TO) do
		local y = top + (i - 1) * rowHeight
		new("TextLabel", { Text = row[1], Font = TITLE_FONT, TextSize = 28, TextColor3 = NIGHT, BackgroundColor3 = GOLD, Position = UDim2.fromOffset(24, y + 4), Size = UDim2.fromOffset(48, 48) }, { corner(24) }).Parent = card
		text({ TextSize = 21, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(88, y), Size = UDim2.new(1, -108, 0, rowHeight - 2), Text = row[2] }).Parent = card
	end
	text({ Name = "LivesNote", TextSize = 19, TextColor3 = Color3.fromRGB(255, 170, 178), Position = UDim2.fromOffset(20, top + #HOW_TO * rowHeight), Size = UDim2.new(1, -40, 0, 68), Text = LIVES_NOTE }).Parent = card
end

local function openHelp()
	local card = openModal("help", "How to play", GOLD)
	fillHowTo(card, 58, 56)
	local back = Kit.button({ Name = "ControlsButton", Text = "Controls", TextSize = 24, BackgroundColor3 = BLUE, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 16, 1, -6), Size = UDim2.fromOffset(130, 50) })
	back.Activated:Connect(function()
		closeModal()
		openControls()
	end)
	back.Parent = card
	text({ Name = "Sleigh", TextSize = 19, TextColor3 = Kit.MINT, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -16, 1, -6), Size = UDim2.new(1, -176, 0, 50), Text = string.format("Playing with friends? You are all in the same game if you all see the same sleigh name: %s", tostring(remotes:GetAttribute("ServerName") or "?")) }).Parent = card
end

-- How the buttons work on this device.
do
local CONTROLS_TOUCH = {
	{ "🕹", "MOVE: slide the thumbstick on the left." },
	{ "⬆", "JUMP: the round button on the right." },
	{ "🎁", "GRAB and OPEN: tap the big button that pops up." },
	{ "⚡", "MAGIC: tap the picture buttons beside your right thumb. READY means it will work!" },
	{ "👀", "LOOK AROUND: drag a finger across the screen." },
}
local CONTROLS_KEYS = {
	{ "🕹", "MOVE: the W A S D keys, or the arrow keys." },
	{ "⬆", "JUMP: the space bar." },
	{ "🎁", "GRAB and OPEN: press E.  READY TO RACE and RACE AGAIN: press ENTER." },
	{ "⚡", "MAGIC: press Q, R, F, C or V - each button shows its key - or click it." },
	{ "👀", "LOOK AROUND: hold the right mouse button and move." },
}
function openControls()
	local card = openModal("controls", "Controls", BLUE)
	for i, row in ipairs(TOUCH and CONTROLS_TOUCH or CONTROLS_KEYS) do
		local y = 62 + (i - 1) * 62
		new("TextLabel", { Text = row[1], Font = TITLE_FONT, TextSize = 28, TextColor3 = NIGHT, BackgroundColor3 = GOLD, Position = UDim2.fromOffset(24, y + 5), Size = UDim2.fromOffset(50, 50) }, { corner(25) }).Parent = card
		text({ TextSize = 22, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(90, y), Size = UDim2.new(1, -110, 0, 60), Text = row[2] }).Parent = card
	end
	text({ Name = "Other", TextSize = 19, TextColor3 = SUB_COLOR, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -8), Size = UDim2.new(1, -40, 0, 90), Text = string.format("With a gamepad: left stick to move, A to jump, X to grab and open, Y for READY, the bumpers for magic. You have %d magic sparks for every present you carry: they show beside your hearts.", Config.MAGIC_PER_PRESENT) }).Parent = card
end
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
	fillHowTo(card, 58, 56)
	local go = Kit.button({ Name = "GotIt", Text = "Got it!", TextSize = 26, BackgroundColor3 = GREEN, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -6), Size = UDim2.fromOffset(240, 54) })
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

-- Results (ResultsCard) ------------------------------------------------------------------------
local results = ResultsCard.new({ Kit = Kit, Config = Config, root = root, gui = gui, player = player, remotes = remotes, Settings = Settings, Sfx = Sfx, touch = TOUCH })
function openResults()
	-- the results have the screen to themselves: a message that is still up goes at once
	toastToken = toastToken + 1
	if toastFade then
		toastFade:Cancel()
		toastFade = nil
	end
	toast.TextTransparency, toast.TextStrokeTransparency, toastBack.BackgroundTransparency = 1, 1, 1
	toastNow = nil
	results:open(openModal, pressReady)
end

-- Refresh -------------------------------------------------------------------------------------------
local OBJECTIVES = {
	GetReady = { "On your marks... the race is about to start!", BLUE },
	PressReady = { PRESS .. " READY TO RACE to join in!", GREEN },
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
		if entry.ai then
			-- an AI racer's dot is the colour of its outfit (and of its name tag's edge)
			for _, rival in ipairs(Config.RIVAL_ROSTER or {}) do
				if rival.look and rival.look.sign and string.find(entry.key, rival.name, 1, true) then
					colorTriple = rival.look.sign
				end
			end
		end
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
	readyButton.BackgroundColor3 = ready and Kit.GREEN_DONE or GREEN
	readyButton.AutoButtonColor = not ready
	readyButton:SetAttribute("Ready", ready)
	local key = readyButton:FindFirstChild("Key")
	if key then
		key.Visible = not ready
	end
	-- once I am ready and the race is counting down only the button stays, so that
	-- the start line and the sign over it can be seen
	local waitingToStart = ready and phase == "Countdown"
	dockLogo.Visible = (phase == "Lobby" or phase == "Countdown") and not waitingToStart
	friendsButton.Visible = not waitingToStart
	controlsButton.Visible = not waitingToStart
	settingsButton.Visible = not waitingToStart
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
		note = string.format("A race starts in %d. " .. PRESS .. " the button to be in it!", left)
	elseif phase == "Racing" then
		note = "A race is on. " .. PRESS .. " the button to jump in at level 1!"
	elseif phase == "Results" then
		note = "" .. PRESS .. " the button for another race!"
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
			note = string.format("%d players are here. " .. PRESS .. " the button when you want to race!", here)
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

-- From one level to the next: when a present is opened the banner celebrates the
-- level that is done, then names the next reindeer, its level number and what it
-- is known for. It stays where the banner always is (never over the toy card,
-- the buttons or the middle of the view), nothing has to be pressed, and the
-- arrow and the sparkle trail already lead on while it shows.
local transition = nil -- { level, finished, at, cardGoneAt, shown }
local function transitionNow(racing, phase)
	local t = transition
	if not t then
		return nil
	end
	if not racing or phase ~= "Racing" then
		transition = nil
		return nil
	end
	local age = os.clock() - t.at
	if revealHolder.Visible then
		t.cardGoneAt = nil
	elseif not t.cardGoneAt then
		t.cardGoneAt = os.clock()
	end
	if t.finished or age < CEREMONY.levelComplete then
		return "complete"
	end
	-- the next reindeer stays up for a few seconds after the toy card has gone
	-- (on a phone the card covers the banner), but never for long
	local seen = t.cardGoneAt and (os.clock() - math.max(t.cardGoneAt, t.at + CEREMONY.levelComplete)) or 0
	if age < CEREMONY.longest and seen < CEREMONY.nextLevel and LEVELS[t.level + 1] then
		return "next"
	end
	transition = nil
	return nil
end
local function popBanner()
	if not Settings.get("Calm") then
		bannerPop.Scale = 1.1
		TweenService:Create(bannerPop, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end
end

local lastPhase = nil
local lastCountdownTick = nil
local refreshNow = false -- something on the screen changed on the server: look again at once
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
			toastWaiting = nil
			gui:SetAttribute("ResultsReady", false)
			local winner = remotes:GetAttribute("WinnerName") or ""
			if lobbyOn and winner ~= "" and remotes:GetAttribute("EndReason") ~= "TimeUp" then
				-- the ceremony first: the winner's name, large, and a look at the podium; then the card
				local mine = remotes:GetAttribute("WinnerId") == player.UserId
				-- (a race is won by beating the last reindeer, the boss: say so, by name)
				local last = Config.LEVELS[LEVEL_COUNT]
				local beaten = (last and last.boss) and (string.upper(last.name) .. " IS BEATEN!\n") or ""
				showToast(beaten .. (mine and string.format("🏆 YOU WIN! You beat all %d reindeer! 🏆", LEVEL_COUNT) or ("🏆 " .. winner .. " wins!")), GOLD, CEREMONY.winner - 0.2)
				task.delay(CEREMONY.winner, function()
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
	local showing = transitionNow(racing, phase)
	local compact = false
	if phase == "Lobby" then
		-- (one line: what to press is on the button and under it)
		bannerTitle.Text = "Santa's Race Headquarters"
		bannerSub.TextColor3 = SUB_COLOR
		compact = lobbyOn
		if not compact then
			bannerSub.Text = PRESS .. " READY TO RACE when you want to start!"
		end
	elseif phase == "Countdown" then
		local left = secondsLeft()
		bannerTitle.Text = string.format("Race starts in %d", left)
		bannerSub.TextColor3 = SUB_COLOR
		compact = lobbyOn
		if lobbyOn then
			bannerSub.Text = ""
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
		if showing == "complete" then
			local done = transition.level
			if transition.finished then
				bannerTitle.Text = string.format("ALL %d LEVELS COMPLETE!", LEVEL_COUNT)
				bannerSub.Text = "You beat every reindeer!"
			else
				bannerTitle.Text = string.format("LEVEL %d COMPLETE!", done)
				bannerSub.Text = string.format("You got your present past %s! ⭐", LEVELS[done].name)
			end
		elseif showing == "next" then
			local nextLevel = LEVELS[transition.level + 1]
			-- (a level marked `boss` in Config is announced as the final boss)
			bannerTitle.Text = string.format(nextLevel.boss and "FINAL BOSS: LEVEL %d - %s" or "NEXT: LEVEL %d - %s", transition.level + 1, string.upper(nextLevel.name))
			bannerSub.Text = nextLevel.place .. " - " .. signatureOf(nextLevel)
		elseif racing then
			bannerTitle.Text = string.format("Level %d of %d:  %s", level, LEVEL_COUNT, string.upper(LEVELS[level].name))
			bannerSub.Text = LEVELS[level].place .. " - " .. signatureOf(LEVELS[level])
		else
			bannerTitle.Text = "A race is on"
			bannerSub.Text = lobbyOn and (ready and "Every place is taken. You are next!" or (PRESS .. " JOIN THE RACE to jump in!")) or "You are in the next race!"
		end
		-- the last two minutes of a race that is running out of time
		local endsAt = remotes:GetAttribute("RaceEndsAt") or 0
		local left = endsAt > 0 and math.max(0, math.ceil(endsAt - now())) or nil
		if left and left <= 120 and not showing then
			bannerSub.Text = string.format("Time left  %d:%02d", math.floor(left / 60), left % 60)
			bannerSub.TextColor3 = left <= 30 and RED or GOLD
		else
			bannerSub.TextColor3 = showing and GOLD or SUB_COLOR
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
		if modalKind == "results" and card then
			results:tick(card, ready, string.format(lobbyOn and "Back to headquarters in %d ..." or "Next race in %d ...", secondsLeft()))
		end
	else
		bannerTitle.Text = "Reindeer Run"
		bannerSub.Text = "Waiting for players..."
		bannerSub.TextColor3 = SUB_COLOR
	end
	-- (for the level-to-level transition: the banner's rim turns gold, and each of its two lines is noted as it is shown)
	local shown = showing or ""
	if gui:GetAttribute("Transition") ~= shown then
		gui:SetAttribute("Transition", shown)
		if showing then
			popBanner()
			gui:SetAttribute(showing == "complete" and "TransitionDone" or "TransitionNext", bannerTitle.Text .. " | " .. bannerSub.Text)
		end
	end
	bannerTitle.TextColor3 = showing and GOLD or SNOW
	if bannerStroke then
		bannerStroke.Color = showing and GOLD or SNOW
		bannerStroke.Transparency = showing and 0 or 0.55
		bannerStroke.Thickness = showing and 3 or 2
	end
	bannerSub.Visible = not compact
	banner.Size = UDim2.fromOffset(BANNER_WIDTH, compact and 46 or 88)

	-- level track
	for i, pip in ipairs(pips) do
		local done = racing and i <= completed
		local current = racing and phase == "Racing" and i == level and not done
		pip.label.Text = done and "✓" or ((LEVELS[i] and LEVELS[i].boss) and "★" or tostring(i))
		pip.label.BackgroundColor3 = done and GOLD or (current and RED or PANEL)
		pip.label.TextColor3 = done and NIGHT or (current and SNOW or DIM)
		pip.ring.Color = done and GOLD or (current and SNOW or DIM)
		pip.ring.Thickness = current and 3 or 2
	end
	track.Visible = phase == "Racing"

	-- OPEN PRESENT: there as soon as my present is safe
	local secured = racing and phase == "Racing" and player:GetAttribute("RRCarry") == "Secured"
	openButton.Visible = secured and modalKind == nil
	if secured then
		local safe = player:GetAttribute("RRSafe") == true
		openParts.label.Text = safe and "🎁 OPEN PRESENT" or "↩ BACK OVER THE GREEN LINE"
		openParts.label.TextSize = safe and 38 or 26
		openButton.BackgroundColor3 = safe and GOLD or DIM
		openButton:SetAttribute("Safe", safe)
		if openParts.key then
			openParts.key.Visible = safe
		end
		local opensAt = player:GetAttribute("RROpensAt") or 0
		local how = TOUCH and "Tap here!" or "Press E or click here!"
		if not safe then
			openParts.hint.Text = "Presents open in the safe zone only"
		elseif opensAt > 0 then
			openParts.hint.Text = string.format("%s  (opens by itself in %d)", how, math.max(0, math.ceil(opensAt - now())))
		else
			openParts.hint.Text = how
		end
	end

	-- hearts, magic sparks and the power buttons; above them, the powers that work by themselves
	-- (out of the way while a new toy is being shown, and while the results are up)
	local carry = player:GetAttribute("RRCarry")
	local danger = racing and phase == "Racing" and (player:GetAttribute("RRDanger") or "") or ""
	local deer = racing and deerOfLevel(level) or nil
	local s = barState
	s.racing = racing and phase == "Racing"
	s.visible = s.racing and not secured and not revealHolder.Visible and modalKind ~= "results"
	s.lives, s.livesMax = lives, Config.LIVES
	s.signature = player:GetAttribute("RRPowers") or ""
	if s.signature ~= s.parsed then
		s.parsed = s.signature
		s.owned = parsePairs(s.signature)
	end
	local restingText = player:GetAttribute("RRResting") or ""
	if restingText ~= s.restingText then
		s.restingText = restingText
		s.resting = parsePairs(restingText)
	end
	s.carrying = carry == "Carrying"
	s.sparks = player:GetAttribute("RRSparks") or Config.MAGIC_PER_PRESENT
	s.sparkMax = player:GetAttribute("RRSparkMax") or Config.MAGIC_PER_PRESENT
	s.shield = player:GetAttribute("RRShield") or 0
	s.chased = danger ~= ""
	s.awake = danger ~= "" or (deer ~= nil and deer:GetAttribute("Doing") ~= nil and deer:GetAttribute("Doing") ~= "sleep")
	s.now = now()
	s.cardUp = revealHolder.Visible
	local toyCount = 0
	for _ in string.gmatch(player:GetAttribute("RRToys") or "", "[^,]+") do
		toyCount = toyCount + 1
	end
	s.toyCount = toyCount
	bar:refresh(s)
	gui:SetAttribute("Coach", bar.coach and bar.coach.power or "")
	local headStart = s.owned.HeadStart or 0
	wakeLabel.Text = headStart > 0 and string.format("%s HEAD START!  %s", POWERS.HeadStart.icon, bar:autoValue("HeadStart", headStart, 0)) or "Shh... it is waking up!"
	wakeFill.BackgroundColor3 = headStart > 0 and Kit.MINT or Color3.fromRGB(150, 120, 235)
	wakeLabel.TextColor3 = SNOW

	-- objective
	local info = OBJECTIVES[objectiveKey] or OBJECTIVES.None
	local guided = firstRun and racing and phase == "Racing" and completed == 0
	local step = guided and FIRST_STEP[objectiveKey] or nil
	local coaching = bar.coach ~= nil and racing and phase == "Racing" and objectiveKey == "GoToRegion"
	if coaching then
		step = FIRST_STEPS
	end
	objectiveStep.Visible = step ~= nil
	if step then
		objectiveStep.Text = string.format("%d/%d", step, FIRST_STEPS)
	end
	if coaching then
		-- the last step of the first present: try the new magic button (the arrow already points the way on)
		objectiveLabel.Text = string.format("Try your new magic: %s!", (string.gsub(bar:howToPress(bar.coach.power), "^%u", string.lower)))
	elseif objectiveKey == "GoToRegion" then
		objectiveLabel.Text = string.format(info[1], string.upper(LEVELS[level].name))
	else
		objectiveLabel.Text = guided and FIRST_TEXT[objectiveKey] or info[1]
	end
	-- (not under the OPEN PRESENT button's own words, and not during the results)
	objective.Visible = not dock.Visible and phase ~= "Results" and modalKind ~= "results"
	objectiveLabel.TextColor3 = info[2]
	objectiveArrow.TextColor3 = info[2]
	if objectiveStroke then
		objectiveStroke.Color = info[2]
		objectiveStroke.Transparency = 0.1
	end

	-- the reindeer is after ME: say so, in words that cannot be hidden by anything in the world
	local warning = danger ~= "" and ALERTS[danger] or nil
	alert.Visible = warning ~= nil
	local chasing = danger == "chase"
	chasePointer.Visible = chasing and myDeer.root ~= nil
	chaseFar.Visible = chasePointer.Visible
	if warning then
		local named = string.find(warning[1], "%s", 1, true) ~= nil
		alert.Text = named and string.format(warning[1], chasing and string.upper(LEVELS[level].name) or LEVELS[level].name) or warning[1]
		alert.BackgroundColor3 = warning[2]
		-- (a long warning takes two lines of smaller words)
		alert.TextWrapped = warning[3] == true
		alert.TextSize = warning[3] and 20 or 26
	end
	-- marked by the last reindeer: how long the mark still lasts, beside what to do next
	local markLeft = racing and phase == "Racing" and ((player:GetAttribute("RRMarkUntil") or 0) - now()) or 0
	markBadge.Visible = markLeft > 0
	if markLeft > 0 then
		markBadge.Text = string.format("★%d", math.ceil(markLeft))
	end

	-- time-out overlay
	local timeoutUntil = player:GetAttribute("RRTimeoutUntil") or 0
	local inTimeout = racing and phase == "Racing" and timeoutUntil > 0
	timeoutOverlay.Visible = inTimeout
	dimGui.Enabled = inTimeout
	if inTimeout then
		timeoutCount.Text = tostring(math.max(0, math.ceil(timeoutUntil - now())))
	end

	refreshBoard(phase)
end

-- Notifications -----------------------------------------------------------------------------------
do
local DENIED = {
	AlreadyTaken = "Someone already grabbed that one!",
	AlreadyCarrying = "You can only carry one present!",
	TooFar = "Get a little closer!",
	TimedOut = "Wait for your time-out to finish.",
	NotSafeYet = "Run over the green line first!",
	NotInSafeZone = "Step back over the green line to open it!",
	PowerResting = "That magic is resting. Watch its bar fill up!",
	NotARacer = PRESS .. " READY TO RACE to join in!",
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
	results:note(kind, data)
	refreshNow = true
	if kind == "RaceStart" then
		transition = nil
		if data.racing == false then
			if remotes:GetAttribute("Lobby") == true then
				showToast("A race has started. " .. PRESS .. " JOIN THE RACE to jump in!", SNOW, 3)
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
		if #bar.list > 0 then
			tipOnce("magic", 1.8, string.format("%s for magic when it chases you! %d sparks per present.", bar:howToPress(bar.list[1]), Config.MAGIC_PER_PRESENT))
		end
	elseif kind == "Escaped" then
		Sfx.escaped()
		showToast(TOUCH and "SAFE! Tap OPEN PRESENT!" or "SAFE! Press E to open it!", GREEN, 2.2)
	elseif kind == "Caught" then
		Sfx.caught()
		showToast(string.format("Caught! %d %s left", data.lives or 0, (data.lives == 1) and "heart" or "hearts"), RED, 2.4)
		tipOnce("caught", 2.6, "Tip: green presents are the easiest. Jump out of red lanes and rings!")
	elseif kind == "Timeout" then
		Sfx.caught()
		showToast("Caught! Time out...", RED, 2.4)
	elseif kind == "TimeoutOver" then
		Sfx.go()
		showToast("You are back in the race!", GREEN, 2)
	elseif kind == "PowerUsed" then
		Sfx.power(data.power)
		-- (a toy card that is still up is put away: the player has moved on, and the words belong in the middle)
		hideReveal()
		-- the button lights up at once (PowerBar); the words say what the power is doing
		if bar:onPowerUsed(data) then
			-- the first press of the first magic button: that is the lesson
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
	elseif kind == "Marked" then
		-- the last reindeer's mark: hiding will not shake it off while it lasts
		Sfx.stomp()
		showToast("STAR MARK! Hiding won't work - step out of the lane!", GOLD, 3)
	elseif kind == "ToyFound" then
		Sfx.toy(data.rarity)
		showReveal(data)
		-- the level is done: the banner says so, then names the next reindeer
		if tonumber(data.level) then
			transition = { level = tonumber(data.level), finished = data.finished == true, at = os.clock() }
			gui:SetAttribute("TransitionDone", "")
			gui:SetAttribute("TransitionNext", "")
		end
		-- the first toy of a race has a button: have them press it once, there and then
		-- (with nothing in hand it costs no magic spark)
		local gain = type(data.gains) == "table" and data.gains[1] or nil
		if data.first and not data.finished and gain and POWERS[gain.power] and POWERS[gain.power].button and not tipped["coach"] then
			tipped["coach"] = true
			bar:startCoach(gain.power)
		end
	elseif kind == "Challenger" then
		showToast("A challenger arrived! New race starting...", GOLD, 3)
	elseif kind == "TimeWarning" then
		Sfx.tick()
		showToast("One minute left!", GOLD, 3)
	elseif kind == "IdleWarning" then
		Sfx.tick()
		showToast("Still playing? Walk a few steps to keep this race going!", GOLD, 5)
	elseif kind == "IdleRestart" then
		showToast("Nobody was playing - starting a fresh race!", SNOW, 3)
	elseif kind == "NowPractice" then
		showToast("Everyone else left - keep practising!", SNOW, 3)
	elseif kind == "Denied" then
		local message = DENIED[data.reason]
		if data.action == "Power" then
			bar:onDenied(data.reason) -- the reason goes on the button too
		end
		if message then
			Sfx.denied()
			showToast(message, SNOW, 1.8)
		end
	elseif kind == "Petted" then
		Sfx.pet()
		showToast((data.name or "The reindeer") .. " loves you!", Color3.fromRGB(255, 150, 190), 1.8)
	end
end)
end

-- Go --------------------------------------------------------------------------------------------------
gui.Parent = player:WaitForChild("PlayerGui")
dimGui.Parent = player.PlayerGui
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
-- What the server says about me changes: the screen follows at once, not at its next look.
for _, name in ipairs({ "RRLevel", "RRObjective", "RRCarry", "RRPowers", "RRResting", "RRSparks", "RRDanger", "RRSafe", "RRRacing", "RRMarkUntil" }) do
	player:GetAttributeChangedSignal(name):Connect(function()
		refreshNow = true
	end)
end
remotes:GetAttributeChangedSignal("Phase"):Connect(function()
	refreshNow = true
end)

-- The walkable way to where the arrow points, as the server worked it out
-- ("x,z;x,z;...", from where I was to the goal): the arrow on the screen turns
-- towards the next corner of it, not through a wall at the place itself.
local guide = { text = nil, points = {} }
local function guidePoint(position, fallback)
	local textNow = player:GetAttribute("RRPath") or ""
	if textNow ~= guide.text then
		guide.text = textNow
		table.clear(guide.points)
		for x, z in string.gmatch(textNow, "(-?[%d%.]+),(-?[%d%.]+)") do
			table.insert(guide.points, Vector3.new(tonumber(x), 0, tonumber(z)))
		end
	end
	local count = #guide.points
	for i = 1, count do
		local point = guide.points[i]
		if i == count or math.abs(point.X - position.X) + math.abs(point.Z - position.Z) > 8 then
			return point
		end
	end
	return fallback
end

-- A device that cannot keep up gets "Fewer effects" by itself, once (the player
-- can switch it back in Settings). Two slow ten-second stretches in a row.
local fps = { frames = 0, time = 0, slow = 0, decided = remotes:GetAttribute("TestMode") == true }

local clock = 0
local spin = 0
RunService.RenderStepped:Connect(function(dt)
	if not fps.decided then
		fps.frames, fps.time = fps.frames + 1, fps.time + dt
		if fps.time >= 10 then
			fps.slow = (fps.frames / fps.time < 22) and fps.slow + 1 or 0
			fps.frames, fps.time = 0, 0
			if fps.slow >= 2 then
				fps.decided = true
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
	local look = camera and Vector3.new(camera.CFrame.LookVector.X, 0, camera.CFrame.LookVector.Z) or Vector3.zero
	if look.Magnitude > 0.01 then
		look = look.Unit
	end
	if ARROW_FOR[objectiveKey] and rootPart then
		if objectiveKey == "Run" then
			-- (if the server has sent no way home: straight towards the big tree)
			target = Vector3.new(0, rootPart.Position.Y, 0)
		end
		target = guidePoint(rootPart.Position, target)
	end
	if ARROW_FOR[objectiveKey] and typeof(target) == "Vector3" and camera and rootPart then
		local to = Vector3.new(target.X - rootPart.Position.X, 0, target.Z - rootPart.Position.Z)
		if to.Magnitude > 4 and look.Magnitude > 0.01 then
			to = to.Unit
			local angle = math.atan2(look.X * to.Z - look.Z * to.X, look.X * to.X + look.Z * to.Z)
			objectiveArrow.Rotation = math.deg(angle)
			objectiveArrow.Visible = true
		else
			objectiveArrow.Visible = false
		end
	else
		objectiveArrow.Visible = false
	end
	-- the arrow in the chase warning turns to point at the reindeer (up = ahead of me, down = behind me)
	if chasePointer.Visible and rootPart and myDeer.root and myDeer.root.Parent then
		local to = Vector3.new(myDeer.root.Position.X - rootPart.Position.X, 0, myDeer.root.Position.Z - rootPart.Position.Z)
		local far = to.Magnitude
		if far > 0.5 and look.Magnitude > 0.01 then
			to = to.Unit
			chasePointer.Rotation = math.deg(math.atan2(look.X * to.Z - look.Z * to.X, look.X * to.X + look.Z * to.Z))
		end
		local steps = math.floor(far + 0.5)
		if chaseFar:GetAttribute("Steps") ~= steps then
			chaseFar:SetAttribute("Steps", steps)
			chaseFar.Text = string.format("%d steps", steps)
		end
	end
	-- the plate behind a message is as big as its words
	if toastBack.BackgroundTransparency < 0.99 then
		local bounds = toast.TextBounds
		toastBack.Position = toast.Position
		toastBack.Size = UDim2.fromOffset(bounds.X + 28, bounds.Y + 12)
	end
	-- the big buttons breathe, so that they are found
	if not calm then
		local breathe = 1 + math.sin(spin * 5) * 0.03
		if openButton.Visible and os.clock() - openPressedAt > 0.4 then
			openParts.squeeze.Scale = breathe
		end
		if dock.Visible and player:GetAttribute("RRReady") ~= true and os.clock() - readyPressedAt > 0.4 then
			readyParts.squeeze.Scale = breathe
		end
		bar:breathe(1 + math.sin(spin * 5) * 0.05)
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
	if clock >= 0.2 or refreshNow then
		clock = 0
		refreshNow = false
		local ok, err = pcall(refresh)
		if not ok then
			warn("[ReindeerRun] HUD refresh failed: " .. tostring(err))
			gui:SetAttribute("RefreshError", tostring(err)) -- (the automated checks count this as a script error)
		end
	end
end)
pcall(refresh)
gui:SetAttribute("Ready", true)
