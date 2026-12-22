--[[
	Reindeer Run - the screen's building blocks (client side).

	One visual language for everything the player reads or presses:

	  colours   GREEN  safe, go, "yes"          (READY TO RACE, RACE AGAIN, Got it!)
	            GOLD   prizes and magic          (OPEN PRESENT, sparks, toys)
	            RED    danger and "close"        (warnings, hearts, the X)
	            BLUE   information               (Help, Controls)
	            NIGHT / PANEL  what things sit on, SNOW the writing
	  fonts     TITLE_FONT for names, buttons and anything shouted;
	            BODY_FONT for sentences
	  corners   cards 14, buttons 16, the three big buttons 22, chips 10, key caps 7
	  buttons   a filled, rounded shape with a light rim. The three big ones (READY
	            TO RACE, OPEN PRESENT, RACE AGAIN) are the same shape and size, with
	            the key that works them on a key cap in the top right corner
	  keys      always on a key cap, in CAPITAL letters (Q, E, ENTER), and written
	            the same way in sentences ("Press Q"). On a touch screen there are
	            no key caps and the word is "Tap"

	Everything here only builds instances; nothing is read from or sent to the server.
]]

local Kit = {}

Kit.NIGHT = Color3.fromRGB(18, 32, 56)
Kit.PANEL = Color3.fromRGB(24, 46, 76)
Kit.SNOW = Color3.fromRGB(245, 248, 255)
Kit.RED = Color3.fromRGB(224, 60, 70)
Kit.GREEN = Color3.fromRGB(52, 176, 108)
Kit.GREEN_DONE = Color3.fromRGB(40, 104, 74) -- a green button that has been pressed
Kit.GOLD = Color3.fromRGB(255, 210, 80)
Kit.BLUE = Color3.fromRGB(90, 170, 255)
Kit.DIM = Color3.fromRGB(150, 165, 190)
Kit.MINT = Color3.fromRGB(150, 235, 175) -- things that work by themselves
Kit.SUB = Color3.fromRGB(205, 220, 245) -- the second line of a panel
Kit.GREY = Color3.fromRGB(86, 98, 122) -- switched off, or cannot be used now
Kit.AI = Color3.fromRGB(168, 216, 255) -- an AI racer's name
Kit.TITLE_FONT = Enum.Font.FredokaOne
Kit.BODY_FONT = Enum.Font.GothamBold

Kit.RADIUS = { card = 14, button = 16, big = 22, chip = 10, key = 7 }
Kit.BIG_BUTTON_WIDTH = 440

function Kit.new(className, props, children)
	local instance = Instance.new(className)
	for key, value in pairs(props or {}) do
		(instance :: any)[key] = value
	end
	for _, child in ipairs(children or {}) do
		child.Parent = instance
	end
	return instance
end
local new = Kit.new

function Kit.corner(radius)
	return new("UICorner", { CornerRadius = UDim.new(0, radius or Kit.RADIUS.card) })
end

function Kit.stroke(color, thickness, transparency)
	return new("UIStroke", { Color = color or Kit.SNOW, Thickness = thickness or 2, Transparency = transparency or 0.2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
end

function Kit.text(props)
	local base = {
		BackgroundTransparency = 1,
		Font = Kit.BODY_FONT,
		TextColor3 = Kit.SNOW,
		TextSize = 20,
		TextWrapped = true,
		Text = "",
	}
	for key, value in pairs(props) do
		base[key] = value
	end
	return new("TextLabel", base)
end

-- A card: what panels, pop-ups and rows are drawn on.
function Kit.panel(props, children)
	local base = { BackgroundColor3 = Kit.PANEL, BackgroundTransparency = 0.12, BorderSizePixel = 0 }
	for key, value in pairs(props) do
		base[key] = value
	end
	local frame = new("Frame", base, children)
	Kit.corner(Kit.RADIUS.card).Parent = frame
	Kit.stroke(Kit.SNOW, 2, 0.55).Parent = frame
	return frame
end

-- A key on a keyboard: a dark cap with a light rim and the key's name in
-- capitals. Named "Key" so that it is found the same way everywhere.
function Kit.keyCap(key, props)
	local label = string.upper(key)
	local base = {
		Name = "Key",
		Font = Kit.TITLE_FONT,
		TextSize = 19,
		TextColor3 = Kit.SNOW,
		TextWrapped = false,
		BackgroundColor3 = Kit.NIGHT,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(#label > 1 and (14 + #label * 12) or 26, 24),
		Text = label,
	}
	for name, value in pairs(props or {}) do
		base[name] = value
	end
	local cap = new("TextLabel", base, { Kit.corner(Kit.RADIUS.key) })
	Kit.stroke(Kit.SNOW, 1.5, 0.35).Parent = cap
	return cap
end

-- An ordinary button: Help, Toy Book, Controls, Settings, Got it!
function Kit.button(props)
	local base = {
		Font = Kit.TITLE_FONT,
		TextSize = 22,
		TextColor3 = Kit.SNOW,
		TextWrapped = false,
		BackgroundColor3 = Kit.BLUE,
		AutoButtonColor = true,
		BorderSizePixel = 0,
	}
	for name, value in pairs(props) do
		base[name] = value
	end
	local button = new("TextButton", base, { Kit.corner(Kit.RADIUS.button) })
	Kit.stroke(Kit.SNOW, 2, 0.4).Parent = button
	return button
end

-- One of the three big buttons. Returns a table:
--   button, label (the words), hint (a small line under them, or nil), squeeze
--   (a UIScale for the little bounce when it is pressed), rim, key (or nil)
function Kit.bigButton(options)
	local squeeze = new("UIScale", { Scale = 1 })
	local height = options.height or 82
	local button = new("TextButton", {
		Name = options.name,
		Text = "",
		BackgroundColor3 = options.color or Kit.GREEN,
		AutoButtonColor = true,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(options.width or Kit.BIG_BUTTON_WIDTH, height),
		ZIndex = options.zIndex or 13,
	}, { Kit.corner(Kit.RADIUS.big), squeeze })
	local rim = Kit.stroke(Kit.SNOW, 4, 0.05)
	rim.Parent = button
	local hinted = options.hint == true
	local label = Kit.text({
		Name = "Label",
		Font = Kit.TITLE_FONT,
		TextSize = 38,
		TextColor3 = options.textColor or Kit.SNOW,
		TextWrapped = false,
		Position = UDim2.fromOffset(0, hinted and 6 or 0),
		Size = hinted and UDim2.new(1, 0, 1, -34) or UDim2.fromScale(1, 1),
		Text = options.label or "",
		ZIndex = (options.zIndex or 13),
	})
	label.Parent = button
	local hint = nil
	if hinted then
		hint = Kit.text({
			Name = "Hint",
			TextSize = 19,
			TextColor3 = options.textColor or Kit.SNOW,
			TextWrapped = false,
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -5),
			Size = UDim2.new(1, -16, 0, 24),
			ZIndex = (options.zIndex or 13),
		})
		hint.Parent = button
	end
	local key = nil
	if options.key and not options.touch then
		key = Kit.keyCap(options.key, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 8), ZIndex = (options.zIndex or 13) + 1 })
		key.Parent = button
	end
	return { button = button, label = label, hint = hint, squeeze = squeeze, rim = rim, key = key }
end

-- "Press E" on a keyboard, "Tap" on a touch screen.
function Kit.pressWord(touch, key)
	if touch or not key then
		return "Tap"
	end
	return "Press " .. string.upper(key)
end

return Kit
