--[[
	Reindeer Run - heads-up display (client).

	Reads everything from replicated attributes:
	  ReplicatedStorage.ReindeerRunRemotes  : Phase, Deadline, Practice, WinnerName, Standings ...
	  each Player                           : RRRacing, RRLevel, RRLives, RRSpeed, RRToys, RRObjective ...
	and from the one server->client RemoteEvent "Notify" for moments such as
	"you found a toy". The HUD never sends anything to the server.

	Where things go (the same on PC, tablet and phone):
	  top centre     level banner and the row of level numbers
	  top right      standings, with the Help and Toy Book buttons underneath
	  bottom centre  hearts and powers, and what to do next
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

local player = Players.LocalPlayer
local shared = ReplicatedStorage:WaitForChild("ReindeerRun")
local Config = require(shared:WaitForChild("Config"))
local ToyModels = require(shared:WaitForChild("ToyModels"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))
local remotes = ReplicatedStorage:WaitForChild("ReindeerRunRemotes")
local notifyEvent = remotes:WaitForChild("Notify")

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
-- Pop-up messages ("Got it! RUN!") use the middle of the screen, between the
-- space kept for chat on the left and the standings on the right.
local TOAST_HEIGHT = 132
local toastWidth = 760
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
	-- narrow screens: the banner must stay clear of the chat window on its left
	-- (40% of the width, narrowed as above) and of the standings on its right
	local roomForBanner = usable.X * (0.5 - 0.4 * CHAT_WIDTH_SCALE) - 14
	scale = math.min(scale, math.max(0.45, roomForBanner / (BANNER_WIDTH / 2)))
	uiScale.Scale = scale
	toastWidth = math.clamp(usable.X / scale - 2 * (BOARD_WIDTH + 26), 360, 760)
	if toast then
		toast.Size = UDim2.fromOffset(toastWidth, TOAST_HEIGHT)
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
local boardList = new("Frame", { Name = "List", BackgroundTransparency = 1, Position = UDim2.fromOffset(8, 34), Size = UDim2.new(1, -16, 1, -40) }, {
	new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
})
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

-- Objective (bottom centre) and, just above it, my hearts and powers ------------------------
local objectiveLabel = text({ Name = "Text", Font = TITLE_FONT, TextSize = 24, Size = UDim2.new(1, -20, 1, 0), Position = UDim2.fromOffset(10, 0) })
local objective = panel({ Name = "Objective", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -12), Size = UDim2.fromOffset(560, 64), BackgroundColor3 = NIGHT }, { objectiveLabel })
local objectiveStroke = objective:FindFirstChildOfClass("UIStroke")
objective.Parent = root

local function statLabel(name, order, size, color)
	return text({ Name = name, LayoutOrder = order, Font = size > 20 and TITLE_FONT or BODY_FONT, TextSize = size, TextColor3 = color or SNOW, RichText = true, TextWrapped = false, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 40) })
end
local livesLabel = statLabel("Lives", 1, 28, RED)
local speedLabel = statLabel("Speed", 2, 19)
local graceLabel = statLabel("Grace", 3, 19)
local toysLabel = statLabel("Toys", 4, 19)
local statsCard = panel({ Name = "Stats", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -82), Size = UDim2.fromOffset(560, 44) }, {
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 18), SortOrder = Enum.SortOrder.LayoutOrder }),
	livesLabel,
	speedLabel,
	graceLabel,
	toysLabel,
})
statsCard.Parent = root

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
	toast.Size = UDim2.fromOffset(toastWidth * 0.8, TOAST_HEIGHT * 0.8)
	TweenService:Create(toast, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = UDim2.fromOffset(toastWidth, TOAST_HEIGHT) }):Play()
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
local revealHolder = new("Frame", { Name = "ToyReveal", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.48), Size = UDim2.fromOffset(440, 340), Visible = false, ZIndex = 30 })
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
	text({ Font = TITLE_FONT, TextSize = 24, TextColor3 = SNOW, Size = UDim2.new(1, 0, 0, 30), Position = UDim2.fromOffset(0, 10), Text = "You found a magic toy!" }).Parent = card
	local viewport, camera = toyViewport(data.toy, true)
	viewport.Size = UDim2.fromOffset(170, 170)
	viewport.AnchorPoint = Vector2.new(0.5, 0)
	viewport.Position = UDim2.new(0.5, 0, 0, 40)
	viewport.Parent = card
	spinning[camera] = true
	text({ Name = "ToyName", Font = TITLE_FONT, TextSize = 30, TextColor3 = color, Size = UDim2.new(1, -20, 0, 36), Position = UDim2.fromOffset(10, 208), Text = data.name or data.toy }).Parent = card
	local pill = new("TextLabel", { Font = TITLE_FONT, TextSize = 19, TextColor3 = NIGHT, BackgroundColor3 = color, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 246), Size = UDim2.fromOffset(130, 28), Text = string.upper(data.rarity or "") }, { corner(14) })
	pill.Parent = card
	local powers = {}
	if (data.speedGain or 0) > 0.001 then
		table.insert(powers, string.format("+%.1f speed", data.speedGain))
	end
	if (data.graceGain or 0) > 0.001 then
		table.insert(powers, string.format("+%.1fs head start", data.graceGain))
	end
	if #powers == 0 then
		table.insert(powers, "You are already at top power!")
	end
	local rarity = Config.RARITIES[data.rarity]
	text({ Name = "Powers", TextSize = 20, TextColor3 = SNOW, Size = UDim2.new(1, -20, 0, 54), Position = UDim2.fromOffset(10, 280), Text = (rarity and rarity.power or "Magic") .. ":  " .. table.concat(powers, "  and  ") }).Parent = card
	card.Parent = revealHolder
	revealHolder.Visible = true
	revealHolder.Size = UDim2.fromOffset(440 * 0.6, 340 * 0.6)
	TweenService:Create(revealHolder, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = UDim2.fromOffset(440, 340) }):Play()
	task.delay(data.finished and 2.6 or 4.2, function()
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
local modal = new("Frame", { Name = "Modal", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(660, 470), Visible = false, ZIndex = 40 })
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

local HOW_TO = {
	{ "1", "Find YOUR workshop and use the glowing Travel Gate." },
	{ "2", "Sneak up and GRAB a present. That wakes the reindeer!" },
	{ "3", "RUN to the green Safe Line. If the reindeer stomps, step out of the glowing lane!" },
	{ "4", "OPEN the present at your Toy Chest to get a magic toy." },
	{ "5", string.format("First to beat all %d reindeer wins!", LEVEL_COUNT) },
}

local LIVES_NOTE = "You have 3 lives. Red presents are close to the reindeer: quick but risky. Green presents are far away: slower but safer."

local function fillHowTo(card, top, rowHeight)
	for i, row in ipairs(HOW_TO) do
		local y = top + (i - 1) * rowHeight
		new("TextLabel", { Text = row[1], Font = TITLE_FONT, TextSize = 26, TextColor3 = NIGHT, BackgroundColor3 = GOLD, Position = UDim2.fromOffset(24, y + 4), Size = UDim2.fromOffset(44, 44) }, { corner(22) }).Parent = card
		text({ TextSize = 21, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(82, y), Size = UDim2.new(1, -100, 0, rowHeight - 2), Text = row[2] }).Parent = card
	end
	text({ Name = "LivesNote", TextSize = 19, TextColor3 = Color3.fromRGB(255, 150, 160), Position = UDim2.fromOffset(20, top + #HOW_TO * rowHeight + 2), Size = UDim2.new(1, -40, 0, 68), Text = LIVES_NOTE }).Parent = card
end

local function openHelp()
	local card = openModal("help", "How to play", GOLD)
	fillHowTo(card, 62, 54)
	text({ Name = "Together", TextSize = 19, TextColor3 = Color3.fromRGB(150, 235, 175), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -6), Size = UDim2.new(1, -40, 0, 48), Text = string.format("Playing together? Everyone should see the same sleigh name: %s. A different name means a different game.", tostring(remotes:GetAttribute("ServerName") or "?")) }).Parent = card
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
	local columns = 4
	for i, toy in ipairs(Config.TOYS) do
		local count = player:GetAttribute("RRLife_Toy_" .. toy.key) or 0
		local known = count > 0
		if known then
			found = found + 1
		end
		local col, rowIndex = (i - 1) % columns, math.floor((i - 1) / columns)
		local cell = panel({ Name = "Toy_" .. toy.key, Position = UDim2.fromOffset(20 + col * 156, 66 + rowIndex * 152), Size = UDim2.fromOffset(152, 148), BackgroundColor3 = PANEL }, {})
		cell:FindFirstChildOfClass("UIStroke").Color = known and rarityColor(toy.rarity) or DIM
		local viewport = toyViewport(toy.key, known)
		viewport.Size = UDim2.fromOffset(66, 66)
		viewport.AnchorPoint = Vector2.new(0.5, 0)
		viewport.Position = UDim2.new(0.5, 0, 0, 2)
		viewport.Parent = cell
		text({ Name = "ToyName", TextSize = 19, TextColor3 = known and SNOW or DIM, Position = UDim2.fromOffset(3, 68), Size = UDim2.new(1, -6, 0, 48), Text = known and toy.name or "???" }).Parent = cell
		text({ Name = "Rarity", TextSize = 19, TextColor3 = known and rarityColor(toy.rarity) or DIM, Position = UDim2.fromOffset(3, 118), Size = UDim2.new(1, -6, 0, 26), Text = known and string.format("%s  x%d", toy.rarity, count) or toy.rarity }).Parent = cell
		cell.Parent = card
	end
	local parts = { string.format("Found %d of %d toys", found, #Config.TOYS) }
	for _, entry in ipairs(LIFETIME) do
		table.insert(parts, string.format("%s %d", entry[2], player:GetAttribute("RRLife_" .. entry[1]) or 0))
	end
	local best = player:GetAttribute("RRLife_BestTime")
	if best then
		table.insert(parts, string.format("Best %d:%02d", math.floor(best / 60), math.floor(best % 60)))
	end
	text({ Name = "Lifetime", TextSize = 19, TextColor3 = SNOW, Position = UDim2.fromOffset(16, 370), Size = UDim2.new(1, -32, 0, 48), Text = table.concat(parts, "  ·  ") }).Parent = card
	text({ Name = "Note", TextSize = 19, TextColor3 = DIM, Position = UDim2.fromOffset(16, 418), Size = UDim2.new(1, -32, 0, 48), Text = "Just for fun: every race starts equal for everyone. " .. (remotes:GetAttribute("Saving") and "Your book is saved between visits." or "Your book is kept for this visit.") }).Parent = card
end

local function openWelcome()
	local card = openModal("welcome", "Welcome to Reindeer Run!", GREEN)
	fillHowTo(card, 62, 54)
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
	else
		closeModal()
	end
end)
openPanel.Parent = gui

-- Results --------------------------------------------------------------------------------------
local confettiFolder = new("Frame", { Name = "Confetti", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 35, ClipsDescendants = true })
confettiFolder.Parent = root
local function confetti(amount)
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
	elseif winner == player.DisplayName and not practice then
		confetti(90)
		Sfx.win()
	else
		confetti(30)
		Sfx.results()
	end
end

-- Refresh -------------------------------------------------------------------------------------------
local OBJECTIVES = {
	GetReady = { "Get ready! The race is about to start.", BLUE },
	UseGate = { "Go to YOUR Travel Gate and step in!", BLUE },
	GrabPresent = { "Sneak up and GRAB a present!", GOLD },
	Run = { "RUN to the green Safe Line!", RED },
	OpenPresent = { "Safe! OPEN your present at your Toy Chest!", GREEN },
	Timeout = { "Time out... back soon!", DIM },
	Spectate = { "You are in the next race. Cheer them on!", DIM },
	Results = { "What a race!", GOLD },
	None = { "Welcome to Reindeer Run!", SNOW },
}

local function now()
	return workspace:GetServerTimeNow()
end

local function secondsLeft()
	return math.max(0, math.ceil((remotes:GetAttribute("Deadline") or 0) - now()))
end

local boardRows = {}
local boardSignature = nil
local function refreshBoard(phase)
	local racers = {}
	for _, other in ipairs(Players:GetPlayers()) do
		if other:GetAttribute("RRRacing") then
			table.insert(racers, other)
		end
	end
	table.sort(racers, function(a, b)
		local ca, cb = a:GetAttribute("RRCompleted") or 0, b:GetAttribute("RRCompleted") or 0
		if ca ~= cb then
			return ca > cb
		end
		return (a:GetAttribute("RRSlot") or 0) < (b:GetAttribute("RRSlot") or 0)
	end)
	boardTitle.Text = phase == "Racing" and (remotes:GetAttribute("Practice") and "PRACTICE RUN" or "RACE STANDINGS") or "PLAYERS"
	local everyone = Players:GetPlayers()
	sessionLabel.Text = string.format("Sleigh %s · %d here", tostring(remotes:GetAttribute("ServerName") or "?"), #everyone)
	-- racers first, in race order; then anyone who is waiting for a turn
	local list = racers
	if phase ~= "Racing" and phase ~= "Results" then
		list = everyone
	else
		for _, other in ipairs(everyone) do
			if not other:GetAttribute("RRRacing") then
				table.insert(list, other)
			end
		end
	end
	-- only rebuild the rows when something they show has changed
	local signature = { phase, tostring(remotes:GetAttribute("Practice")) }
	for i, other in ipairs(list) do
		signature[#signature + 1] = string.format("%s:%s:%s:%s:%s", other.Name, tostring(other:GetAttribute("RRRacing")), tostring(other:GetAttribute("RRSlot")), tostring(other:GetAttribute("RRCompleted")), tostring(other:GetAttribute("RRLives")))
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
	for i, other in ipairs(list) do
		if i > 8 then
			break
		end
		local slot = other:GetAttribute("RRSlot") or 0
		local colorTriple = Config.BASE_COLORS[((math.max(slot, 1) - 1) % #Config.BASE_COLORS) + 1]
		local color = slot > 0 and Color3.fromRGB(colorTriple[1], colorTriple[2], colorTriple[3]) or DIM
		local row = new("Frame", { Name = "Row_" .. other.Name, LayoutOrder = i, BackgroundColor3 = other == player and Color3.fromRGB(50, 80, 120) or NIGHT, BackgroundTransparency = 0.3, Size = UDim2.new(1, 0, 0, 34) }, { corner(8) })
		new("Frame", { BackgroundColor3 = color, Position = UDim2.fromOffset(6, 9), Size = UDim2.fromOffset(16, 16) }, { corner(8) }).Parent = row
		local who = text({ Name = "Who", TextSize = 19, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, TextWrapped = false, Position = UDim2.fromOffset(28, 0), Size = UDim2.new(1, -134, 1, 0), Text = other.DisplayName })
		who:SetAttribute("CanTruncate", true)
		who.Parent = row
		local detail = ""
		if other:GetAttribute("RRRacing") then
			local lives = other:GetAttribute("RRLives") or 0
			detail = string.format('%d/%d <font color="#FF5A6A">%s</font>', other:GetAttribute("RRCompleted") or 0, LEVEL_COUNT, string.rep("♥", lives))
		elseif phase == "Racing" then
			detail = "next race"
		end
		text({ Name = "Detail", TextSize = 19, RichText = true, TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.new(1, -106, 0, 0), Size = UDim2.fromOffset(102, 34), Text = detail }).Parent = row
		row.Parent = boardList
		table.insert(boardRows, row)
	end
	board.Size = UDim2.fromOffset(BOARD_WIDTH, 66 + math.max(1, #boardRows) * 38)
	placeButtons()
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
		if (phase == "Countdown" or phase == "Waiting") and not welcomed then
			welcomed = true
			openWelcome()
		end
		lastPhase = phase
	end

	-- banner
	if phase == "Countdown" then
		local left = secondsLeft()
		bannerTitle.Text = string.format("Race starts in %d", left)
		bannerSub.Text = #Players:GetPlayers() > 1 and "Get ready to run!" or "On your own? You get a practice run."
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

	-- stats
	statsCard.Visible = racing and (phase == "Racing" or phase == "Results")
	livesLabel.Text = string.rep("♥", lives) .. '<font color="#51607A">' .. string.rep("♥", math.max(0, Config.LIVES - lives)) .. "</font>"
	speedLabel.Text = string.format('Speed <font color="#FFD250">%.1f</font>', player:GetAttribute("RRSpeed") or Config.BASE_SPEED)
	graceLabel.Text = string.format('Head start <font color="#FFD250">%.2fs</font>', player:GetAttribute("RRGrace") or Config.BASE_GRACE)
	local counts = { Common = 0, Rare = 0, Epic = 0 }
	for key in string.gmatch(player:GetAttribute("RRToys") or "", "[^,]+") do
		local toy = TOY_BY_KEY[key]
		if toy then
			counts[toy.rarity] = (counts[toy.rarity] or 0) + 1
		end
	end
	toysLabel.Text = string.format('Toys <font color="#78C88C">%d</font> <font color="#5AAAFF">%d</font> <font color="#FFCD50">%d</font>', counts.Common, counts.Rare, counts.Epic)

	-- objective
	local info = OBJECTIVES[objectiveKey] or OBJECTIVES.None
	objectiveLabel.Text = info[1]
	objectiveLabel.TextColor3 = info[2]
	if objectiveStroke then
		objectiveStroke.Color = info[2]
		objectiveStroke.Transparency = 0.1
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
	OpenPresentFirst = "Open your present at your Toy Chest first!",
	NotYourBase = "That is not your workshop!",
	AlreadyTaken = "Someone already grabbed that one!",
	AlreadyCarrying = "You can only carry one present!",
	TooFar = "Get a little closer!",
	TimedOut = "Wait for your time-out to finish.",
	NoSecuredPresent = "Bring a present here first!",
	NotARacer = "You are in the next race!",
	NotRacing = "The race has not started yet.",
	WrongPaddock = "That present is not for your level.",
	AlreadyInPaddock = "You are already in the paddock!",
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
		showToast((data.name or "A friend") .. (data.back and " is back in the race!" or " joined the race!"), GREEN, 2.6)
	elseif kind == "Gathering" then
		showToast("Taking you to your family's sleigh " .. tostring(data.name or "") .. " ...", GOLD, 8)
	elseif kind == "GatherFailed" then
		showToast("Could not reach the others. Ask them for their sleigh name!", SNOW, 5)
	elseif kind == "Entered" then
		local level = LEVELS[data.level or 1]
		if level then
			showToast(level.name .. " is asleep... shhh!", SNOW, 2.2)
		end
	elseif kind == "Grabbed" then
		Sfx.grab()
		showToast("Got it! RUN!", GOLD, 1.6)
	elseif kind == "Escaped" then
		Sfx.escaped()
		showToast("SAFE! Open your present!", GREEN, 2.2)
	elseif kind == "Caught" then
		Sfx.caught()
		showToast(string.format("Caught! %d %s left", data.lives or 0, (data.lives == 1) and "life" or "lives"), RED, 2.4)
	elseif kind == "Timeout" then
		Sfx.caught()
		showToast("Caught! Time out...", RED, 2.4)
	elseif kind == "TimeoutOver" then
		Sfx.go()
		showToast("You are back in the race!", GREEN, 2)
	elseif kind == "Returned" then
		showToast("Back to your workshop!", SNOW, 2)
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

local clock = 0
local spin = 0
RunService.RenderStepped:Connect(function(dt)
	spin = spin + dt
	for cam in pairs(spinning) do
		cam.CFrame = CFrame.Angles(0, spin * 1.6, 0) * CFrame.lookAt(Vector3.new(3.4, 3.4, -6), Vector3.new(0, 1.15, 0))
	end
	-- pulse the objective while being chased
	if player:GetAttribute("RRObjective") == "Run" then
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
