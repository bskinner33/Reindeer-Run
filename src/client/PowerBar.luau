--[[
	Reindeer Run - my hearts, my magic sparks and my magic buttons (client side).

	The card at the bottom of the screen during a race, and the AUTO strip above it.

	  hearts    three, the lost ones greyed
	  sparks    counted things: one token for every button I may still press while
	            I carry this present. They are on the screen exactly while a present
	            is being carried, and empty one by one as they are used
	  buttons   one for every button power I own, in the order they were found.
	            Each is a big picture of the power with its name, the key that works
	            it on a separate key cap (no key caps on a touch screen), and a
	            strip along the bottom that says what state it is in:
	              READY        bright, a green READY
	              ON!          a thick gold rim while the power lasts
	              resting      dimmed, a bar that fills up and the seconds beside it
	              cannot now   grey, and why in two short lines: NO SPARKS,
	                           IT IS ASLEEP, CHASE ONLY
	            The seconds are never drawn where the key cap is.
	  AUTO      the powers that work by themselves, one chip each, worded as what
	            the power is doing right now. Tap a chip to be told what it is.

	Pressing a button only ever tells the server "I pressed this" (one word on the
	Press remote). The server decides whether anything happens; what is shown here
	as "cannot now" is this screen's reading of what the server has told it, so
	that a player can see why before pressing.
]]

local TweenService = game:GetService("TweenService")

local PowerBar = {}
PowerBar.__index = PowerBar

local BASE_WIDTH = 172 -- hearts and sparks, to the left of the buttons
local CARD_HEIGHT = 96
local BUTTON_MAX, BUTTON_MIN = 88, 56
local NAMED_FROM = 84 -- a button at least this big has room for its name under the picture
local GAP = 6
local STRIP_HEIGHT = 32
PowerBar.BOTTOM = 12 -- the card's lower edge above the bottom of the screen
PowerBar.TOP = PowerBar.BOTTOM + CARD_HEIGHT + 3 + STRIP_HEIGHT + 3 -- where the next thing up may begin

local KEYS = { "Q", "R", "F", "C", "V" }
PowerBar.KEYCODES = { Enum.KeyCode.Q, Enum.KeyCode.R, Enum.KeyCode.F, Enum.KeyCode.C, Enum.KeyCode.V }
PowerBar.NUMBER_KEYCODES = { Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Four, Enum.KeyCode.Five }
local AUTO_ORDER = { "Shield", "Swift", "HeadStart", "Trail", "Spark" }
local POWER_COLORS = {
	Zoom = Color3.fromRGB(245, 180, 50),
	Dash = Color3.fromRGB(80, 170, 240),
	Decoy = Color3.fromRGB(190, 110, 230),
	Freeze = Color3.fromRGB(90, 200, 215),
	Lullaby = Color3.fromRGB(240, 120, 170),
}
PowerBar.COLORS = POWER_COLORS
-- why a button cannot be used right now, in two short lines on the button
local WHY = {
	nosparks = "NO\nSPARKS",
	asleep = "IT IS\nASLEEP",
	nochase = "CHASE\nONLY",
}
PowerBar.WHY = WHY
-- the server's own reasons for saying no, as the same words
local DENIED_WHY = { NoSparks = "nosparks", ReindeerAsleep = "asleep", NothingChasing = "nochase" }

function PowerBar.new(ctx)
	local Kit = ctx.Kit
	local new, text, corner, stroke = Kit.new, Kit.text, Kit.corner, Kit.stroke
	local self = setmetatable({}, PowerBar)
	self.ctx = ctx
	self.powers = ctx.Config.POWERS
	self.buttons = {} -- [name] = entry
	self.list = {} -- names in button order
	self.chips = {} -- [name] = TextButton
	self.active = {} -- [name] = when its effect ends (from the server's "PowerUsed")
	self.shown = {} -- [name] = a reason the server gave, kept on the button for a moment
	self.coach = nil -- { power, since, untilAt }: "try your new magic button!"
	self.signature = nil
	self.size = BUTTON_MAX
	self.sparkCount = 0
	self.lastPressed, self.lastPressedAt = nil, 0

	self.lives = text({ Name = "Lives", Font = Kit.TITLE_FONT, TextSize = 28, TextColor3 = Kit.RED, RichText = true, TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(12, 10), Size = UDim2.fromOffset(BASE_WIDTH - 20, 34) })
	-- with empty hands: how many toys I have found this race
	self.extras = text({ Name = "Extras", TextSize = 19, RichText = true, TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, TextColor3 = Kit.DIM, Position = UDim2.fromOffset(12, 52), Size = UDim2.fromOffset(BASE_WIDTH - 20, 28) })
	self.extras:SetAttribute("CanTruncate", true)
	-- carrying a present: the magic sparks, as tokens
	self.sparkWord = text({ Name = "Word", Font = Kit.TITLE_FONT, TextSize = 19, TextColor3 = Kit.GOLD, TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.fromOffset(64, 28) })
	self.sparks = new("Frame", { Name = "Sparks", BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 52), Size = UDim2.fromOffset(BASE_WIDTH - 20, 28), Visible = false }, { self.sparkWord })
	self.sparkTokens = {}
	self.row = new("Frame", { Name = "Powers", BackgroundTransparency = 1, Position = UDim2.fromOffset(BASE_WIDTH - 2, 4), Size = UDim2.new(1, -BASE_WIDTH, 1, -8) })
	self.card = Kit.panel({ Name = "Stats", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -PowerBar.BOTTOM), Size = UDim2.fromOffset(BASE_WIDTH, CARD_HEIGHT), BackgroundColor3 = Kit.NIGHT, BackgroundTransparency = 0.08, ZIndex = 3, Visible = false }, { self.lives, self.extras, self.sparks, self.row })
	self.card.Parent = ctx.root

	self.auto = new("Frame", { Name = "Auto", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(0, 0, 1, -(PowerBar.BOTTOM + CARD_HEIGHT + 3)), Size = UDim2.fromOffset(0, STRIP_HEIGHT), AutomaticSize = Enum.AutomaticSize.X, Visible = false, ZIndex = 2 }, {
		new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Left, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	self.auto.Parent = ctx.root
	self.autoTag = new("TextLabel", { Name = "AutoTag", LayoutOrder = 0, Text = "AUTO", Font = Kit.TITLE_FONT, TextSize = 19, TextColor3 = Kit.NIGHT, BackgroundColor3 = Kit.MINT, BorderSizePixel = 0, Size = UDim2.fromOffset(64, STRIP_HEIGHT), Visible = false }, { corner(Kit.RADIUS.chip) })
	self.autoTag.Parent = self.auto
	for order, name in ipairs(AUTO_ORDER) do
		local power = self.powers[name]
		local chip = new("TextButton", { Name = "Auto_" .. name, LayoutOrder = order, Text = "", Font = Kit.TITLE_FONT, TextSize = 19, TextColor3 = Kit.SNOW, TextWrapped = false, BackgroundColor3 = Kit.NIGHT, BackgroundTransparency = 0.05, AutoButtonColor = true, BorderSizePixel = 0, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, STRIP_HEIGHT), Visible = false }, { corner(Kit.RADIUS.chip), new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }) })
		stroke(Kit.MINT, 2, 0.3).Parent = chip
		chip.Activated:Connect(function()
			ctx.Sfx.tick()
			ctx.showToast(string.format("%s %s works by itself: %s", power.icon, power.title, power.how), Kit.MINT, 4.5)
		end)
		chip.Parent = self.auto
		self.chips[name] = chip
	end
	return self
end

-- Which key works this power's button (nil if I do not have it).
function PowerBar:keyName(name)
	for index, other in ipairs(self.list) do
		if other == name then
			return KEYS[index]
		end
	end
	return nil
end

-- The key a button would get if it were found next.
function PowerBar:nextKey()
	return KEYS[math.min(#self.list + 1, #KEYS)]
end

-- "Press Q" on a keyboard, "Tap ⚡" on a touch screen.
function PowerBar:howToPress(name)
	local key = self:keyName(name)
	if self.ctx.touch or not key then
		return "Tap " .. self.powers[name].icon
	end
	return "Press " .. key
end

function PowerBar:use(name)
	local entry = self.buttons[name]
	if not entry then
		return
	end
	self.ctx.pressEvent:FireServer(name)
	self.lastPressed, self.lastPressedAt = name, os.clock()
	-- a little squeeze so that the press is felt at once, whatever the server says
	entry.squeeze.Scale = 0.86
	TweenService:Create(entry.squeeze, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

function PowerBar:useIndex(index)
	if self.list[index] then
		self:use(self.list[index])
	end
end

-- The server says the power worked: light the button up there and then.
function PowerBar:onPowerUsed(data)
	local name = data.power
	self.active[name] = self.ctx.now() + (tonumber(data.seconds) or 0)
	self.shown[name] = nil
	local entry = self.buttons[name]
	local coached = self.coach ~= nil and self.coach.power == name
	if coached then
		self.coach = nil
	end
	if entry then
		entry.button:SetAttribute("Uses", (entry.button:GetAttribute("Uses") or 0) + 1)
		-- a gold ring that jumps out of the button and fades (not with "Fewer effects")
		if not self.ctx.Settings.get("Calm") then
			entry.flashScale.Scale = 1
			entry.flashRim.Transparency = 0
			entry.flash.Visible = true
			TweenService:Create(entry.flashScale, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1.5 }):Play()
			local fade = TweenService:Create(entry.flashRim, TweenInfo.new(0.45), { Transparency = 1 })
			fade.Completed:Connect(function()
				entry.flash.Visible = false
			end)
			fade:Play()
		end
	end
	return coached
end

-- The server said no to a button that was just pressed: the reason goes on that
-- button for a moment (as well as in the message on the screen).
function PowerBar:onDenied(reason)
	local name = self.lastPressed
	local entry = name and self.buttons[name]
	if not entry or os.clock() - self.lastPressedAt > 1.5 then
		return
	end
	if DENIED_WHY[reason] then
		self.shown[name] = { why = DENIED_WHY[reason], untilAt = os.clock() + 2.5 }
	end
	if not self.ctx.Settings.get("Calm") then
		entry.button.Rotation = 7
		TweenService:Create(entry.button, TweenInfo.new(0.45, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out), { Rotation = 0 }):Play()
	end
end

function PowerBar:startCoach(power)
	local now = self.ctx.now()
	self.coach = { power = power, since = now, untilAt = now + 40 }
end

function PowerBar:build(owned)
	local Kit = self.ctx.Kit
	local new, text, corner, stroke = Kit.new, Kit.text, Kit.corner, Kit.stroke
	local touch = self.ctx.touch
	self.row:ClearAllChildren()
	self.buttons, self.list = {}, {}
	local wanted = {}
	for _, name in ipairs(self.ctx.Config.POWER_ORDER) do
		if self.powers[name].button and (owned[name] or 0) > 0 then
			table.insert(wanted, name)
		end
	end
	local size = self.size
	local named = size >= NAMED_FROM -- (a smaller button has room for the picture and its state only)
	for _, name in ipairs(wanted) do
		local power = self.powers[name]
		table.insert(self.list, name)
		local index = #self.list
		local color = POWER_COLORS[name] or Kit.BLUE
		local squeeze = new("UIScale", { Scale = 1 })
		local button = new("TextButton", {
			Name = "Power_" .. name,
			Text = "",
			BackgroundColor3 = color,
			AutoButtonColor = false,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset((index - 1) * (size + GAP), (CARD_HEIGHT - 8 - size) / 2),
			Size = UDim2.fromOffset(size, size),
		}, { corner(18), squeeze })
		local rim = stroke(Kit.SNOW, 3, 0.25)
		rim.Parent = button
		local icon = text({ Name = "Icon", Font = Kit.TITLE_FONT, TextSize = 42, TextWrapped = false, Position = UDim2.fromOffset(0, named and 2 or 7), Size = UDim2.new(1, 0, 0, 44), Text = power.icon })
		icon.Parent = button
		-- how strong it is
		-- (a star and a number in the corner, from its second level on)
		text({ Name = "Level", Font = Kit.TITLE_FONT, TextSize = 19, TextColor3 = Kit.NIGHT, TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -4, 0, 2), Size = UDim2.fromOffset(34, 20), Text = owned[name] > 1 and ("★" .. owned[name]) or "" }).Parent = button
		local caption = text({ Name = "Caption", Font = Kit.TITLE_FONT, TextSize = 19, TextColor3 = Kit.NIGHT, TextWrapped = false, Position = UDim2.fromOffset(0, size - 44), Size = UDim2.new(1, 0, 0, 20), Text = power.short or power.title, Visible = named })
		caption.Parent = button
		-- dims the picture while the button rests or cannot be used
		local shade = new("Frame", { Name = "Shade", BackgroundColor3 = Kit.NIGHT, BackgroundTransparency = 0.45, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 2 }, { corner(18) })
		shade.Parent = button
		-- the key that works it, on its own key cap on the top left corner
		if not touch then
			Kit.keyCap(KEYS[index], { Position = UDim2.fromOffset(-3, -3), ZIndex = 4 }).Parent = button
		end
		-- the strip along the bottom: READY, or ON!
		local word = text({ Name = "Word", Font = Kit.TITLE_FONT, TextSize = 19, TextColor3 = Kit.MINT, TextWrapped = false, Size = UDim2.fromScale(1, 1), Text = "READY" })
		local status = new("Frame", { Name = "Status", BackgroundColor3 = Kit.NIGHT, BackgroundTransparency = 0.1, BorderSizePixel = 0, Position = UDim2.fromOffset(5, size - 24), Size = UDim2.fromOffset(size - 10, 21), ZIndex = 3 }, { corner(8), word })
		status.Parent = button
		-- ... or resting: a bar that fills up as the rest goes by, and the seconds beside it
		local fill = new("Frame", { Name = "Fill", BackgroundColor3 = Kit.SNOW, BorderSizePixel = 0, Size = UDim2.fromScale(0, 1) }, { corner(3) })
		local barWidth = size - 10 - 12 - 38
		local bar = new("Frame", { Name = "Bar", BackgroundColor3 = Kit.GREY, BorderSizePixel = 0, Position = UDim2.fromOffset(6, 7), Size = UDim2.fromOffset(barWidth, 7) }, { corner(3), fill })
		local count = text({ Name = "Count", Font = Kit.TITLE_FONT, TextSize = 19, TextColor3 = Kit.SNOW, TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -5, 0, 0), Size = UDim2.new(0, 36, 1, 0) })
		local resting = new("Frame", { Name = "Resting", BackgroundColor3 = Kit.NIGHT, BackgroundTransparency = 0.05, BorderSizePixel = 0, Position = UDim2.fromOffset(5, size - 24), Size = UDim2.fromOffset(size - 10, 21), Visible = false, ZIndex = 3 }, { corner(8), bar, count })
		resting.Parent = button
		-- ... or why it cannot be used just now
		local why = new("TextLabel", { Name = "Why", Font = Kit.TITLE_FONT, TextSize = 19, TextColor3 = Kit.SNOW, TextWrapped = false, LineHeight = 0.95, BackgroundColor3 = Kit.NIGHT, BackgroundTransparency = 0.05, BorderSizePixel = 0, Position = UDim2.fromOffset(3, size - 47), Size = UDim2.fromOffset(size - 6, 44), Visible = false, ZIndex = 3 }, { corner(8) })
		why.Parent = button
		-- the gold ring that jumps out when the power starts
		local flashScale = new("UIScale", { Scale = 1 })
		local flash = new("Frame", { Name = "Flash", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 5 }, { corner(18), flashScale })
		local flashRim = stroke(Kit.GOLD, 5, 1)
		flashRim.Parent = flash
		flash.Parent = button
		-- "TRY IT!" for the very first one: a bubble that points down at the button
		local last = index == #wanted
		local bubble = new("TextLabel", { Name = "Coach", Font = Kit.TITLE_FONT, TextSize = 22, TextColor3 = Kit.NIGHT, BackgroundColor3 = Kit.GOLD, BorderSizePixel = 0, TextWrapped = false, AnchorPoint = Vector2.new(last and 1 or 0.5, 1), Position = UDim2.new(last and 1 or 0.5, 0, 0, 0), Size = UDim2.fromOffset(196, 40), Visible = false, ZIndex = 40 }, { corner(Kit.RADIUS.card) })
		stroke(Kit.SNOW, 3, 0).Parent = bubble
		text({ Name = "Pointer", Font = Kit.TITLE_FONT, TextSize = 22, TextColor3 = Kit.GOLD, TextStrokeColor3 = Kit.SNOW, TextStrokeTransparency = 0, TextWrapped = false, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(last and 1 or 0.5, last and -size / 2 or 0, 1, -7), Size = UDim2.fromOffset(30, 22), Text = "▼", ZIndex = 40 }).Parent = bubble
		bubble.Parent = button
		button.Activated:Connect(function()
			self:use(name)
		end)
		button.Parent = self.row
		self.buttons[name] = { button = button, color = color, squeeze = squeeze, rim = rim, icon = icon, caption = caption, shade = shade, status = status, word = word, resting = resting, fill = fill, count = count, whyLabel = why, flash = flash, flashScale = flashScale, flashRim = flashRim, coach = bubble, short = power.short or power.title, state = nil }
	end
	self.card.Size = UDim2.fromOffset(BASE_WIDTH + #self.list * (size + GAP) + (#self.list > 0 and 2 or 0), CARD_HEIGHT)
end

-- What a power that works by itself is doing right now, in a few characters.
function PowerBar:autoValue(name, level, shieldLeft)
	local Config = self.ctx.Config
	local levels = self.powers[name].levels
	local stats = levels[math.clamp(level, 1, #levels)]
	if name == "Shield" then
		return shieldLeft > 0 and "READY" or "used"
	elseif name == "Swift" then
		return string.format("+%d%%", math.floor(stats.speed / Config.BASE_SPEED * 100 + 0.5))
	elseif name == "HeadStart" then
		return string.format("+%.1fs", stats.grace)
	elseif name == "Trail" then
		return string.format("+%d%%", math.floor(stats.speed / Config.TRAVEL_SPEED * 100 + 0.5))
	elseif name == "Spark" then
		local more = stats.sparks or 1
		return string.format("+%d %s", more, more == 1 and "spark" or "sparks")
	end
	return ""
end

-- The spark tokens: `max` of them, the first `left` bright.
function PowerBar:paintSparks(left, max)
	local Kit = self.ctx.Kit
	max = math.clamp(max, 0, 5)
	if max ~= self.sparkCount then
		self.sparkCount = max
		for _, token in ipairs(self.sparkTokens) do
			token:Destroy()
		end
		self.sparkTokens = {}
		for i = 1, max do
			local token = Kit.new("TextLabel", { Name = "Spark" .. i, Font = Kit.TITLE_FONT, TextSize = 19, Text = self.powers.Spark.icon, TextColor3 = Kit.NIGHT, BackgroundColor3 = Kit.GOLD, BorderSizePixel = 0, Position = UDim2.fromOffset((i - 1) * 29, 1), Size = UDim2.fromOffset(26, 26) }, { Kit.corner(13) })
			Kit.stroke(Kit.SNOW, 1.5, 0.3).Parent = token
			token.Parent = self.sparks
			self.sparkTokens[i] = token
		end
		self.sparkWord.Position = UDim2.fromOffset(max * 29 + 3, 0)
		self.sparkWord.Size = UDim2.fromOffset(math.max(10, BASE_WIDTH - 20 - max * 29 - 3), 28)
	end
	for i, token in ipairs(self.sparkTokens) do
		local bright = i <= left
		token.BackgroundColor3 = bright and Kit.GOLD or Kit.NIGHT
		token.BackgroundTransparency = bright and 0 or 0.3
		token.TextTransparency = bright and 0 or 0.75
	end
	self.sparkWord.Text = left > 0 and "sparks" or "0 left"
	self.sparkWord.TextColor3 = left > 0 and Kit.GOLD or Kit.RED
	self.sparks:SetAttribute("Left", left)
	self.sparks:SetAttribute("Max", max)
end

-- Where the card goes on this screen, and how big its buttons can be.
--   room.width          the screen, in our own pixels
--   room.left, .right   what the card must stay between (Roblox's thumbstick on
--                       the left, its jump button on the right)
--   room.phone          a small screen: the card sits by the right thumb
function PowerBar:place(room, count)
	local size = BUTTON_MAX
	if count > 0 then
		size = math.clamp(math.floor((room.right - room.left - BASE_WIDTH - 2) / count - GAP), BUTTON_MIN, BUTTON_MAX)
	end
	local width = BASE_WIDTH + count * (size + GAP) + (count > 0 and 2 or 0)
	local x = (room.width - width) / 2
	if room.phone or x + width > room.right then
		x = room.right - width
	end
	x = math.max(x, math.min(room.left, room.right - width))
	self.cardX, self.cardWidth = x, width
	self.card.Position = UDim2.new(0, x, 1, -PowerBar.BOTTOM)
	-- the AUTO strip: over the middle of the card where there is room, never past its right-hand limit
	local stripWidth = self.auto.AbsoluteSize.X / math.max(room.scale or 1, 0.01)
	local right = math.min(room.right, math.max(x + width / 2 + stripWidth / 2, room.left + stripWidth))
	if room.phone then
		right = x + width
	end
	self.auto.Position = UDim2.new(0, right, 1, -(PowerBar.BOTTOM + CARD_HEIGHT + 3))
	return size
end

--[[
	Five times a second (and at once when something changes). `s`:
	  visible   is the card on the screen at all
	  racing    am I in a race that is running
	  lives, livesMax, toyCount
	  owned     { Zoom = 2, Shield = 1, ... }   signature: the same as text
	  carrying  a present is in my hands and not yet safe
	  sparks, sparkMax, shield
	  resting   { Zoom = <server time when it is ready again> }
	  chased    the reindeer of my level is awake and after me
	  awake     the reindeer of my level is awake (as far as this device can tell)
	  now       the server's clock
	  cardUp    a toy card is in the middle of the screen (no bubble over it)
	  room      see place()
]]
function PowerBar:refresh(s)
	local Kit = self.ctx.Kit
	local powers = self.powers
	local wanted = 0
	for _, name in ipairs(self.ctx.Config.POWER_ORDER) do
		if powers[name].button and (s.owned[name] or 0) > 0 then
			wanted = wanted + 1
		end
	end
	local size = self:place(s.room, wanted)
	if s.signature ~= self.signature or size ~= self.size then
		self.signature, self.size = s.signature, size
		self:build(s.owned)
	end
	self.card.Visible = s.visible
	self.lives.Text = string.rep("♥", s.lives) .. '<font color="#51607A">' .. string.rep("♥", math.max(0, s.livesMax - s.lives)) .. "</font>"

	local hasMagic = (s.owned.Shield or 0) > 0 or #self.list > 0
	local showSparks = s.carrying and hasMagic
	self.sparks.Visible = showSparks
	self.extras.Visible = not showSparks
	if showSparks then
		self:paintSparks(math.max(0, s.sparks), s.sparkMax)
	else
		self.extras.Text = string.format("%d %s", s.toyCount, s.toyCount == 1 and "toy" or "toys")
	end

	-- the AUTO strip
	local any = false
	for _, name in ipairs(AUTO_ORDER) do
		local chip = self.chips[name]
		local level = s.owned[name] or 0
		chip.Visible = level > 0
		if level > 0 then
			any = true
			local value = self:autoValue(name, level, s.shield)
			chip.Text = powers[name].icon .. " " .. value
			chip.TextColor3 = (name == "Shield" and s.shield <= 0) and Kit.DIM or Kit.SNOW
			chip:SetAttribute("Value", value)
		end
	end
	self.autoTag.Visible = any
	self.auto.Visible = s.visible and any

	-- the buttons
	-- (a new toy's button is built a moment after the toy is found: give it that moment)
	if self.coach and (s.now > self.coach.untilAt or (not self.buttons[self.coach.power] and s.now > self.coach.since + 3) or not s.racing) then
		self.coach = nil
	end
	local spent = s.carrying and s.sparks <= 0
	local clock = os.clock()
	for name, entry in pairs(self.buttons) do
		local left = (s.resting[name] or 0) - s.now
		local activeLeft = (self.active[name] or 0) - s.now
		local state, why = "ready", ""
		if activeLeft > 0 then
			state = "active"
		elseif left > 0 then
			state = "resting"
		elseif spent then
			state, why = "unavailable", "nosparks"
		elseif (name == "Decoy" and not s.carrying) or (name == "Lullaby" and not (s.carrying and s.chased)) then
			state, why = "unavailable", "nochase"
		elseif name == "Freeze" and not s.awake then
			state, why = "unavailable", "asleep"
		end
		-- (what the server itself answered a moment ago counts for more than this screen's reading)
		local told = self.shown[name]
		if told and clock < told.untilAt and state == "ready" then
			state, why = "unavailable", told.why
		elseif told and clock >= told.untilAt then
			self.shown[name] = nil
		end
		if state ~= entry.state or why ~= entry.why then
			entry.state, entry.why = state, why
			local dimmed = state == "resting" or state == "unavailable"
			entry.button.BackgroundColor3 = state == "unavailable" and Kit.GREY or entry.color
			entry.shade.Visible = dimmed
			entry.shade.BackgroundTransparency = state == "resting" and 0.4 or 0.6
			entry.rim.Color = state == "active" and Kit.GOLD or (dimmed and Kit.DIM or Kit.SNOW)
			entry.rim.Thickness = state == "active" and 6 or 3
			entry.rim.Transparency = state == "active" and 0 or 0.25
			entry.status.Visible = state == "ready" or state == "active"
			entry.status.BackgroundColor3 = state == "active" and Kit.GOLD or Kit.NIGHT
			entry.word.Text = state == "active" and "ON!" or "READY"
			entry.word.TextColor3 = state == "active" and Kit.NIGHT or Kit.MINT
			entry.resting.Visible = state == "resting"
			entry.whyLabel.Visible = state == "unavailable"
			entry.whyLabel.Text = WHY[why] or ""
			entry.caption.Visible = self.size >= NAMED_FROM and state ~= "unavailable"
			entry.icon.TextTransparency = dimmed and 0.35 or 0
			entry.button:SetAttribute("State", state)
			entry.button:SetAttribute("Why", why)
		end
		if state == "resting" then
			local levels = powers[name].levels
			local whole = levels[math.clamp(s.owned[name] or 1, 1, #levels)].cooldown or 1
			entry.count.Text = string.format("%ds", math.ceil(left))
			entry.fill.Size = UDim2.fromScale(math.clamp(1 - left / whole, 0, 1), 1)
		end
		local coaching = self.coach ~= nil and self.coach.power == name and not s.cardUp
		entry.coach.Visible = coaching
		if coaching then
			entry.coach.Text = "TRY IT!  " .. self:howToPress(name)
		end
	end
end

-- The first magic button gently grows and shrinks while it waits to be tried.
function PowerBar:breathe(scale)
	local entry = self.coach and self.buttons[self.coach.power]
	if entry and os.clock() - self.lastPressedAt > 0.4 then
		entry.squeeze.Scale = scale
	end
end

return PowerBar
