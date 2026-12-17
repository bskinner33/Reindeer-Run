--[[
	Reindeer Run - heads-up display (client).

	Reads everything from replicated attributes:
	  ReplicatedStorage.ReindeerRunRemotes  : Phase, Deadline, Practice, WinnerName, Standings ...
	  each Player                           : RRRacing, RRLevel, RRLives, RRSpeed, RRToys, RRObjective ...
	and from the one server->client RemoteEvent "Notify" for moments such as
	"you found a toy". The HUD never sends anything to the server.

	Sized with one UIScale from the screen height, so the same layout works
	on PC, tablet and phone; nothing sits under the mobile thumbstick or jump
	button (bottom corners).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")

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

local function updateScale()
	local camera = workspace.CurrentCamera
	local size = camera and camera.ViewportSize or Vector2.new(1280, 720)
	-- Designed on a 760-tall canvas. Phones (about 330-390 tall in landscape) get
	-- 0.6 so text stays readable; the tallest panel (470) still fits.
	local scale = math.clamp(size.Y / 760, 0.6, 1.35)
	-- narrower screens: keep the top banner and the standings board apart
	scale = math.min(scale, math.max(0.45, size.X / 1060))
	uiScale.Scale = scale
	-- a scaled frame needs to be larger so that it still covers the screen
	root.Size = UDim2.fromScale(1 / scale, 1 / scale)
end

-- Top banner + level track -----------------------------------------------------------
local bannerTitle = text({ Name = "Title", Font = TITLE_FONT, TextSize = 30, Size = UDim2.new(1, -20, 0, 36), Position = UDim2.fromOffset(10, 6), TextScaled = false })
local SUB_COLOR = Color3.fromRGB(205, 220, 245)
local bannerSub = text({ Name = "Sub", TextSize = 17, TextColor3 = SUB_COLOR, Size = UDim2.new(1, -20, 0, 22), Position = UDim2.fromOffset(10, 42) })
local banner = panel({ Name = "Banner", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 6), Size = UDim2.fromOffset(520, 72) }, { bannerTitle, bannerSub })
banner.Parent = root

local track = new("Frame", { Name = "Track", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 84), Size = UDim2.fromOffset(LEVEL_COUNT * 46, 40) }, {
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

-- My stats card (left) ---------------------------------------------------------------
local livesLabel = text({ Name = "Lives", Font = TITLE_FONT, TextSize = 30, TextColor3 = RED, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, -24, 0, 34), Position = UDim2.fromOffset(12, 6), RichText = true })
local speedLabel = text({ Name = "Speed", TextSize = 18, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, -24, 0, 22), Position = UDim2.fromOffset(12, 44), RichText = true })
local graceLabel = text({ Name = "Grace", TextSize = 18, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, -24, 0, 22), Position = UDim2.fromOffset(12, 68), RichText = true })
local toysLabel = text({ Name = "Toys", TextSize = 18, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, -24, 0, 22), Position = UDim2.fromOffset(12, 92), RichText = true })
local statsCard = panel({ Name = "Stats", Position = UDim2.new(0, 10, 0, 100), Size = UDim2.fromOffset(212, 124) }, { livesLabel, speedLabel, graceLabel, toysLabel })
statsCard.Parent = root

-- Buttons under the stats card ---------------------------------------------------------
local function button(label, color, position)
	local b = new("TextButton", {
		Text = label,
		Font = TITLE_FONT,
		TextSize = 19,
		TextColor3 = SNOW,
		BackgroundColor3 = color,
		AutoButtonColor = true,
		Position = position,
		Size = UDim2.fromOffset(102, 50),
	}, { corner(12) })
	stroke(SNOW, 2, 0.4).Parent = b
	return b
end
local helpButton = button("? Help", BLUE, UDim2.new(0, 10, 0, 232))
helpButton.Name = "HelpButton"
helpButton.Parent = root
local bookButton = button("Toy Book", Color3.fromRGB(170, 100, 220), UDim2.new(0, 120, 0, 232))
bookButton.Name = "BookButton"
bookButton.Parent = root

-- Standings (right) -------------------------------------------------------------------
local boardTitle = text({ Name = "Title", Font = TITLE_FONT, TextSize = 20, TextColor3 = GOLD, Size = UDim2.new(1, 0, 0, 26), Position = UDim2.fromOffset(0, 4) })
local boardList = new("Frame", { Name = "List", BackgroundTransparency = 1, Position = UDim2.fromOffset(8, 32), Size = UDim2.new(1, -16, 1, -38) }, {
	new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
})
local board = panel({ Name = "Standings", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 6), Size = UDim2.fromOffset(250, 70) }, { boardTitle, boardList })
board.Parent = root

-- Objective (bottom centre) -------------------------------------------------------------
local objectiveLabel = text({ Name = "Text", Font = TITLE_FONT, TextSize = 26, Size = UDim2.new(1, -20, 1, 0), Position = UDim2.fromOffset(10, 0) })
local objective = panel({ Name = "Objective", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), Size = UDim2.fromOffset(500, 56), BackgroundColor3 = NIGHT }, { objectiveLabel })
local objectiveStroke = objective:FindFirstChildOfClass("UIStroke")
objective.Parent = root

-- Toast (transient messages) -------------------------------------------------------------
local toast = text({ Name = "Toast", Font = TITLE_FONT, TextSize = 40, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.3), Size = UDim2.fromOffset(760, 110), TextTransparency = 1, TextStrokeTransparency = 1, TextStrokeColor3 = NIGHT, ZIndex = 20 })
toast.Parent = root
local toastToken = 0
local function showToast(message, color, seconds)
	toastToken = toastToken + 1
	local token = toastToken
	toast.Text = message
	toast.TextColor3 = color or SNOW
	toast.TextTransparency = 0
	toast.TextStrokeTransparency = 0.1
	toast.Size = UDim2.fromOffset(760 * 0.8, 110 * 0.8)
	TweenService:Create(toast, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = UDim2.fromOffset(760, 110) }):Play()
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
local revealHolder = new("Frame", { Name = "ToyReveal", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.48), Size = UDim2.fromOffset(440, 330), Visible = false, ZIndex = 30 })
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
	local pill = new("TextLabel", { Font = TITLE_FONT, TextSize = 18, TextColor3 = NIGHT, BackgroundColor3 = color, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 246), Size = UDim2.fromOffset(120, 26), Text = string.upper(data.rarity or "") }, { corner(13) })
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
	text({ Name = "Powers", TextSize = 20, TextColor3 = SNOW, Size = UDim2.new(1, -20, 0, 48), Position = UDim2.fromOffset(10, 276), Text = (rarity and rarity.power or "Magic") .. ":  " .. table.concat(powers, "  and  ") }).Parent = card
	card.Parent = revealHolder
	revealHolder.Visible = true
	revealHolder.Size = UDim2.fromOffset(440 * 0.6, 330 * 0.6)
	TweenService:Create(revealHolder, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = UDim2.fromOffset(440, 330) }):Play()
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
	text({ Name = "Title", Font = TITLE_FONT, TextSize = 32, TextColor3 = accent or GOLD, Size = UDim2.new(1, -120, 0, 44), Position = UDim2.fromOffset(60, 10), Text = title }).Parent = card
	local close = new("TextButton", { Name = "Close", Text = "X", Font = TITLE_FONT, TextSize = 24, TextColor3 = SNOW, BackgroundColor3 = RED, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 10), Size = UDim2.fromOffset(46, 46) }, { corner(23) })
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

local function fillHowTo(card, top)
	for i, row in ipairs(HOW_TO) do
		local y = top + (i - 1) * 58
		new("TextLabel", { Text = row[1], Font = TITLE_FONT, TextSize = 26, TextColor3 = NIGHT, BackgroundColor3 = GOLD, Position = UDim2.fromOffset(28, y), Size = UDim2.fromOffset(44, 44) }, { corner(22) }).Parent = card
		text({ TextSize = 22, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(86, y - 4), Size = UDim2.new(1, -110, 0, 52), Text = row[2] }).Parent = card
	end
	text({ TextSize = 19, TextColor3 = Color3.fromRGB(255, 150, 160), Position = UDim2.fromOffset(28, top + #HOW_TO * 58), Size = UDim2.new(1, -56, 0, 50), Text = "You have 3 lives. Red presents are close to the reindeer (quick but risky). Green presents are far away (slower but safer)." }).Parent = card
end

local function openHelp()
	local card = openModal("help", "How to play", GOLD)
	fillHowTo(card, 66)
end

local LIFETIME = {
	{ "RacesPlayed", "Races" },
	{ "Wins", "Wins" },
	{ "PresentsOpened", "Presents opened" },
	{ "Escapes", "Great escapes" },
	{ "TimesCaught", "Times caught" },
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
		local cell = panel({ Name = "Toy_" .. toy.key, Position = UDim2.fromOffset(22 + col * 156, 62 + rowIndex * 152), Size = UDim2.fromOffset(148, 144), BackgroundColor3 = PANEL }, {})
		cell:FindFirstChildOfClass("UIStroke").Color = known and rarityColor(toy.rarity) or DIM
		local viewport = toyViewport(toy.key, known)
		viewport.Size = UDim2.fromOffset(86, 86)
		viewport.AnchorPoint = Vector2.new(0.5, 0)
		viewport.Position = UDim2.new(0.5, 0, 0, 2)
		viewport.Parent = cell
		text({ TextSize = 15, TextColor3 = known and SNOW or DIM, Position = UDim2.fromOffset(4, 88), Size = UDim2.new(1, -8, 0, 34), Text = known and toy.name or "???" }).Parent = cell
		text({ TextSize = 14, TextColor3 = known and rarityColor(toy.rarity) or DIM, Position = UDim2.fromOffset(4, 122), Size = UDim2.new(1, -8, 0, 18), Text = known and string.format("%s  x%d", toy.rarity, count) or toy.rarity }).Parent = cell
		cell.Parent = card
	end
	local parts = { string.format("Found %d of %d toys", found, #Config.TOYS) }
	for _, entry in ipairs(LIFETIME) do
		table.insert(parts, string.format("%s: %d", entry[2], player:GetAttribute("RRLife_" .. entry[1]) or 0))
	end
	local best = player:GetAttribute("RRLife_BestTime")
	if best then
		table.insert(parts, string.format("Best finish: %d:%02d", math.floor(best / 60), math.floor(best % 60)))
	end
	text({ Name = "Lifetime", TextSize = 17, TextColor3 = SNOW, Position = UDim2.fromOffset(20, 372), Size = UDim2.new(1, -40, 0, 50), Text = table.concat(parts, "   |   ") }).Parent = card
	text({ TextSize = 14, TextColor3 = DIM, Position = UDim2.fromOffset(20, 424), Size = UDim2.new(1, -40, 0, 36), Text = (remotes:GetAttribute("Saving") and "Your book is saved between visits." or "Your book lasts for this visit (saving turns on once the game is published).") .. " Toys in the book are for fun: every race starts with equal power for everyone." }).Parent = card
end

local function openWelcome()
	local card = openModal("welcome", "Welcome to Reindeer Run!", GREEN)
	fillHowTo(card, 62)
	local go = new("TextButton", { Name = "GotIt", Text = "Got it!", Font = TITLE_FONT, TextSize = 26, TextColor3 = SNOW, BackgroundColor3 = GREEN, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -8), Size = UDim2.fromOffset(200, 46) }, { corner(14) })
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
local openPanel = Instance.new("BindableEvent")
openPanel.Name = "OpenPanel"
openPanel.Event:Connect(function(kind)
	if kind == "help" then
		openHelp()
	elseif kind == "book" then
		openBook()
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

local function openResults()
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
		text({ Font = TITLE_FONT, TextSize = 22, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, TextWrapped = false, Position = UDim2.fromOffset(86, 0), Size = UDim2.new(1, -330, 1, 0), Text = tostring(row.name) }).Parent = line
		text({ TextSize = 18, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.new(1, -244, 0, 0), Size = UDim2.fromOffset(230, 46), Text = string.format("%d/%d levels   %d toys", row.completed or 0, LEVEL_COUNT, row.toys or 0) }).Parent = line
		line.Parent = card
	end
	if timeUp then
		text({ Name = "Why", TextSize = 19, TextColor3 = SNOW, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -46), Size = UDim2.new(1, -40, 0, 50), Text = string.format("Nobody beat all %d reindeer in time, so there is no winner. This is how far everyone got.", LEVEL_COUNT) }).Parent = card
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
	local list = racers
	if phase ~= "Racing" and phase ~= "Results" then
		list = Players:GetPlayers()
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
		local row = new("Frame", { Name = "Row_" .. other.Name, LayoutOrder = i, BackgroundColor3 = other == player and Color3.fromRGB(50, 80, 120) or NIGHT, BackgroundTransparency = 0.3, Size = UDim2.new(1, 0, 0, 30) }, { corner(8) })
		new("Frame", { BackgroundColor3 = color, Position = UDim2.fromOffset(6, 7), Size = UDim2.fromOffset(16, 16) }, { corner(8) }).Parent = row
		text({ TextSize = 16, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, TextWrapped = false, Position = UDim2.fromOffset(28, 0), Size = UDim2.new(1, -118, 1, 0), Text = other.DisplayName }).Parent = row
		local detail = ""
		if other:GetAttribute("RRRacing") then
			local lives = other:GetAttribute("RRLives") or 0
			detail = string.format('%d/%d  <font color="#FF5A6A">%s</font>', other:GetAttribute("RRCompleted") or 0, LEVEL_COUNT, string.rep("♥", lives))
		elseif phase == "Racing" then
			detail = "next race"
		end
		text({ TextSize = 16, RichText = true, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.new(1, -92, 0, 0), Size = UDim2.fromOffset(86, 30), Text = detail }).Parent = row
		row.Parent = boardList
		table.insert(boardRows, row)
	end
	board.Size = UDim2.fromOffset(250, 40 + math.max(1, #boardRows) * 34)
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
			bannerTitle.Text = string.format("%sLevel %d of %d:  %s", practice and "Practice  " or "", level, LEVEL_COUNT, string.upper(LEVELS[level].name))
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
	speedLabel.Text = string.format('Speed  <font color="#FFD250">%.1f</font>', player:GetAttribute("RRSpeed") or Config.BASE_SPEED)
	graceLabel.Text = string.format('Head start  <font color="#FFD250">%.2fs</font>', player:GetAttribute("RRGrace") or Config.BASE_GRACE)
	local counts = { Common = 0, Rare = 0, Epic = 0 }
	for key in string.gmatch(player:GetAttribute("RRToys") or "", "[^,]+") do
		local toy = TOY_BY_KEY[key]
		if toy then
			counts[toy.rarity] = (counts[toy.rarity] or 0) + 1
		end
	end
	toysLabel.Text = string.format('Toys  <font color="#78C88C">%d</font> <font color="#5AAAFF">%d</font> <font color="#FFCD50">%d</font>', counts.Common, counts.Rare, counts.Epic)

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
		end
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
local camera = workspace.CurrentCamera
if camera then
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
end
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
