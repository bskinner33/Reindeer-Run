--[[
	Reindeer Run - screen layout check (real session).

	One client's HUD is walked through every state it can be in (racing with
	four power buttons, a warning, a long message, toy reveals, time-out, Help,
	Toy Book, welcome card, results) and
	the client reports where everything is. For each state this checks:
	  * nothing of ours is off the screen
	  * our fixed panels do not overlap each other
	  * our fixed panels do not overlap Roblox's chat window, jump button or thumbstick
	  * no text is smaller than 11 pixels, and no text is cut off

	It does this for the real screen of the test window, and then again with
	the HUD asked to lay itself out for a list of phone, tablet and PC screen
	sizes ("pretend screens"). For pretend screens Roblox's own chat window and
	jump button are placed by calculation, from sizes measured in Studio's
	Device Simulator. Run inside the Device Simulator, the real-screen part
	uses the simulated device's real touch controls instead.

	This checks positions and sizes. It cannot judge whether the screen is
	pleasant to use on a real device held in real hands.
]]

local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local Driver = require(script.Parent:WaitForChild("Driver"))
local check, info, waitFor, ask = Driver.check, Driver.info, Driver.waitFor, Driver.ask

local HudSession = {}

local MIN_TEXT_PIXELS = 11
local TOP_BAR = 58 -- measured: Roblox's top bar on PC and in the Device Simulator

-- landscape sizes as Roblox reports them (the game cannot be played in portrait)
local SCREENS = {
	{ "short phone 705x338 (the size the simulated Galaxy A06 reports)", 705, 338 },
	{ "small phone 640x360", 640, 360 },
	{ "Samsung Galaxy S22 772x360", 772, 360 },
	{ "iPhone 13 inside its notches 750x390", 750, 390 },
	{ "iPhone 13 844x390", 844, 390 },
	{ "iPhone 16 Pro Max 956x440", 956, 440 },
	{ "Samsung Galaxy Tab A9+ 960x600", 960, 600 },
	{ "iPad 1180x820", 1180, 820 },
	{ "iPad Pro 13in 1376x1032", 1376, 1032 },
	{ "laptop 1366x768", 1366, 768 },
	{ "desktop 1920x1080", 1920, 1080 },
}

local FIXED = { "Banner", "Track", "Alert", "Stats", "HelpButton", "BookButton", "Standings", "Objective" }
local ALWAYS_ON_SCREEN = { "Banner", "Track", "Alert", "Stats", "HelpButton", "BookButton", "Standings", "Objective", "Modal", "ModalClose", "ToyReveal", "Toast", "MenuCard" }

local function overlap(a, b)
	return a.x < b.x + b.w - 0.5 and b.x < a.x + a.w - 0.5 and a.y < b.y + b.h - 0.5 and b.y < a.y + a.h - 0.5
end

-- Where Roblox puts its own things on a screen of this size (measured, then calculated).
local function robloxModel(width, height, chatScale)
	local usable = height - TOP_BAR
	local small = math.min(width, height) <= 500
	local jumpSize = small and 70 or 120
	local jumpX = small and (width - 95) or (width - 170)
	local jumpY = small and (height - 90) or (height - 210)
	return {
		Chat = { x = 8, y = 12, w = 0.4 * chatScale * width, h = 0.25 * usable + 45 },
		JumpButton = { x = jumpX, y = jumpY - TOP_BAR, w = jumpSize, h = jumpSize },
	}
end

-- Roblox's own things as the client really reports them (real screen only).
local function robloxMeasured(layout)
	local found = {}
	local chat = layout.chat
	if chat and chat.enabled and chat.w and chat.w > 0 then
		found.Chat = { x = chat.x, y = chat.y, w = chat.w, h = chat.h + ((chat.barEnabled and chat.barH) or 0) }
	end
	local touch = layout.touchControls
	if touch and touch.enabled then
		for name, r in pairs(touch) do
			-- the pictures the player sees, not the large invisible area that listens for a thumb
			if type(r) == "table" and r.visible and r.w > 0 and r.w < layout.root.w * 0.3 and (string.find(name, "Jump") or string.find(name, "Thumbstick")) then
				found[name] = r
			end
		end
	end
	return found
end

local function analyse(layout, others)
	local problems = {}
	local root = layout.root
	local panels = layout.panels
	for _, name in ipairs(ALWAYS_ON_SCREEN) do
		local r = panels[name]
		if r and r.visible and (r.x < root.x - 1 or r.y < root.y - 1 or r.x + r.w > root.x + root.w + 1 or r.y + r.h > root.y + root.h + 1) then
			table.insert(problems, name .. " is partly off the screen")
		end
	end
	for i, a in ipairs(FIXED) do
		local ra = panels[a]
		if ra and ra.visible then
			for j = i + 1, #FIXED do
				local rb = panels[FIXED[j]]
				if rb and rb.visible and overlap(ra, rb) then
					table.insert(problems, a .. " overlaps " .. FIXED[j])
				end
			end
			for otherName, r in pairs(others) do
				if overlap(ra, r) then
					table.insert(problems, a .. " overlaps Roblox's " .. otherName)
				end
			end
		end
	end
	-- pop-up messages stay in the middle, clear of the standings, the two
	-- buttons, the warning and the power buttons
	local toast = panels.Toast
	if toast then
		for _, name in ipairs({ "Standings", "HelpButton", "BookButton", "Alert", "Stats" }) do
			local r = panels[name]
			if r and r.visible and overlap(toast, r) then
				table.insert(problems, "a pop-up message would overlap " .. name)
			end
		end
	end
	if layout.smallestTextPx < MIN_TEXT_PIXELS - 0.01 then
		table.insert(problems, string.format("text only %.1f px tall: %s", layout.smallestTextPx, tostring(layout.smallestText)))
	end
	for _, label in ipairs(layout.cutOff or {}) do
		table.insert(problems, "text cut off: " .. label)
	end
	return problems
end

function HudSession.main(args)
	local core, _, _, config = Driver.init()
	local remotes = Driver.remotes
	local wanted = args.players or 1
	waitFor(function()
		return #Players:GetPlayers() >= wanted
	end, 90)
	local players = Players:GetPlayers()
	if not check(string.format("session: %d client(s) joined", wanted), #players >= wanted, #players) then
		return
	end
	local player = players[1]
	waitFor(function()
		return Driver.ready[player]
	end, 30)
	waitFor(function()
		return core.phase == "Racing"
	end, 60)
	Driver.settled(player)
	-- the fullest the bottom of the screen can be: every button power, a shield
	-- and every power that works by itself
	local p = Driver.record(player)
	p.powers = { Zoom = 3, Dash = 3, Decoy = 3, Freeze = 3, Lullaby = 1, Shield = 1, Swift = 4, HeadStart = 4, Trail = 3, Spark = 1 }
	p.shield = 1
	task.wait(2)
	do
		-- (a simulated phone that is also being photographed can take a few seconds longer to draw them)
		local snap = Driver.snapshot(player)
		local deadline = os.clock() + 12
		while not (snap ~= nil and snap.powerButtons == "Dash,Decoy,Freeze,Lullaby,Zoom") and os.clock() < deadline do
			task.wait(1)
			snap = Driver.snapshot(player)
		end
		check("the screen shows a button for each of the five button powers", snap ~= nil and snap.powerButtons == "Dash,Decoy,Freeze,Lullaby,Zoom", snap and snap.powerButtons)
	end

	local function layoutNow()
		local reply = ask(player, "layout", {}, 10)
		if reply and reply.ok and type(reply.data) == "table" and reply.data.hud then
			return reply.data
		end
		return nil
	end

	local fakeStandings = {}
	for i = 1, 4 do
		fakeStandings[i] = { place = i, name = (players[i] or player).DisplayName, completed = 7 - i, toys = 7 - i, catches = i }
	end
	local realStandings = remotes:GetAttribute("Standings")
	local function showResults(reason)
		remotes:SetAttribute("Standings", HttpService:JSONEncode(fakeStandings))
		remotes:SetAttribute("WinnerName", player.DisplayName)
		remotes:SetAttribute("EndReason", reason)
		ask(player, "panel", { name = "results" })
	end

	-- every state the screen can be in: name, how to show it, how to put it away
	local states = {
		{ "racing", function() end },
		{ "chat open", function()
			ask(player, "chat", { open = true })
		end, function()
			ask(player, "chat", { open = false })
		end },
		{ "long message", function()
			Driver.notifyEvent:FireClient(player, "IdleWarning", { seconds = 30 })
		end },
		{ "warning with a message and resting buttons", function()
			local t = workspace:GetServerTimeNow()
			p.cooldowns = { Zoom = t + 30, Dash = t + 30, Decoy = t + 30, Freeze = t + 30, Lullaby = t + 30 }
			player:SetAttribute("RRDanger", "windup")
			Driver.notifyEvent:FireClient(player, "IdleWarning", { seconds = 30 })
		end, function()
			player:SetAttribute("RRDanger", "")
			p.cooldowns = {}
		end },
		{ "toy reveal", function()
			Driver.notifyEvent:FireClient(player, "ToyFound", { toy = "JackBox", name = "Jolly Jack-in-the-Box", rarity = "Rare", tier = "green", isNew = true, gains = { { power = "Decoy", level = 1, was = 0 } }, heart = false, lives = 3, level = 1, finished = false })
		end },
		{ "toy reveal of the Mythic toy", function()
			Driver.notifyEvent:FireClient(player, "ToyFound", { toy = "Sack", name = "Santa's Magic Sack", rarity = "Mythic", tier = "gold", isNew = true, gains = { { power = "Lullaby", level = 1, was = 0 } }, heart = false, lives = 3, level = 1, finished = false })
		end },
		{ "toy reveal with two gifts", function()
			Driver.notifyEvent:FireClient(player, "ToyFound", { toy = "Nutcracker", name = "Golden Nutcracker", rarity = "Legendary", tier = "gold", isNew = true, gains = { { power = "Shield", level = 1, was = 0 } }, heart = true, lives = 3, level = 1, finished = false })
		end },
		{ "toy reveal with the longest explanation", function()
			Driver.notifyEvent:FireClient(player, "ToyFound", { toy = "Mittens", name = "Lucky Mittens", rarity = "Epic", tier = "red", isNew = false, gains = { { power = "Shield", level = 1, was = 0 } }, heart = false, lives = 3, level = 1, finished = false })
		end },
		{ "time-out", function()
			player:SetAttribute("RRTimeoutUntil", workspace:GetServerTimeNow() + 30)
		end, function()
			player:SetAttribute("RRTimeoutUntil", 0)
		end },
		{ "Help", function()
			ask(player, "panel", { name = "help" })
		end },
		{ "Toy Book", function()
			ask(player, "panel", { name = "book" })
		end },
		{ "welcome card", function()
			ask(player, "panel", { name = "welcome" })
		end },
		{ "Controls", function()
			ask(player, "panel", { name = "controls" })
		end },
		{ "Settings", function()
			ask(player, "panel", { name = "settings" })
		end, function()
			ask(player, "panel", { name = "close" })
		end },
		{ "main menu", function()
			ask(player, "panel", { name = "menu" })
		end },
		{ "main menu with How to play over it", function()
			ask(player, "panel", { name = "menu" })
			ask(player, "panel", { name = "help" })
		end, function()
			ask(player, "panel", { name = "close" })
		end },
		{ "results", function()
			showResults("Won")
		end },
		{ "results when time ran out", function()
			showResults("TimeUp")
		end, function()
			ask(player, "panel", { name = "close" })
			remotes:SetAttribute("Standings", realStandings)
			remotes:SetAttribute("WinnerName", "")
			remotes:SetAttribute("EndReason", "")
		end },
	}

	local function walk(label, others, holdSeconds)
		local problems, seen, smallest, facts = {}, 0, math.huge, nil
		for _, state in ipairs(states) do
			state[2]()
			task.wait(0.45)
			local layout = layoutNow()
			if holdSeconds then
				task.wait(holdSeconds) -- long enough for --shots to photograph this state
			end
			if layout then
				seen = seen + 1
				facts = facts or layout
				smallest = math.min(smallest, layout.smallestTextPx)
				for _, problem in ipairs(analyse(layout, others or robloxMeasured(layout))) do
					local line = state[1] .. ": " .. problem
					if not table.find(problems, line) and #problems < 8 then
						table.insert(problems, line)
					end
				end
			else
				table.insert(problems, state[1] .. ": the client did not report its layout")
			end
			if state[3] then
				state[3]()
			end
		end
		ask(player, "panel", { name = "close" })
		check(string.format("%s: in all %d screen states nothing of ours overlaps or is off screen, and text is readable (smallest %.1f px)", label, seen, smallest), #problems == 0 and seen == #states, table.concat(problems, "; "))
		return facts
	end

	-- 1. the real screen of this client ------------------------------------------------------
	-- Roblox reports its top bar, and the Device Simulator its screen, a moment
	-- after the client starts: wait until two looks a second apart agree. (In
	-- some Studio sessions a test client never gets a top bar at all; after a
	-- few seconds that is accepted, reported, and checked as it then appears.)
	local first = layoutNow()
	local stable = false
	for look = 1, 20 do
		task.wait(1)
		local again = layoutNow()
		stable = first ~= nil and again ~= nil and first.viewport.x > 100
			and first.viewport.x == again.viewport.x and first.viewport.y == again.viewport.y
			and first.scale == again.scale and first.inset.top == again.inset.top
		first = again
		if stable and (first.inset.top > 0 or look >= 8) then
			break
		end
	end
	if not check("the client reports its screen layout", first ~= nil) then
		return
	end
	local rows, aiRows = 0, 0
	do
		local snap = Driver.snapshot(player)
		rows, aiRows = snap and snap.standingsRows or 0, snap and snap.aiRows or 0
	end
	info(string.format("real screen %dx%d, top bar %d px, touch controls %s, HUD scale %.2f, %d standings row(s), %d of them AI racers", first.viewport.x, first.viewport.y, first.inset.top, tostring(first.touch), first.scale, rows, aiRows))
	if core:rivalsOn() then
		-- a full table is the hard case for a small screen: the two buttons under it must stay above Roblox's jump button
		check("the standings are as long as they get: six racers, with the AI racers among them", rows == 6 and aiRows >= 1, string.format("%d rows, %d AI", rows, aiRows))
	end
	check("Roblox's chat window was made narrower so it stays clear of the level banner", first.chatNarrowed == true, tostring(first.chatNarrowed))
	local measured = robloxMeasured(first)
	for name, r in pairs(measured) do
		info(string.format("Roblox's %s is at x %.0f-%.0f, y %.0f-%.0f", name, r.x, r.x + r.w, r.y, r.y + r.h))
	end
	if first.chat and (first.chat.w or 0) > 0 then
		check("measured chat window matches the calculation used for the pretend screens", first.chat.w and math.abs(first.chat.w - 0.4 * 0.7 * first.root.w) < 0.03 * first.root.w and math.abs(first.chat.h - 0.25 * first.root.h) < 0.05 * first.root.h, string.format("%.0fx%.0f on a %.0fx%.0f screen", first.chat.w or -1, first.chat.h or -1, first.root.w, first.root.h))
	end
	check("the screen had finished setting itself up before it was measured", stable and first.viewport.x > 100, string.format("%dx%d, top bar %d", first.viewport.x, first.viewport.y, first.inset.top))
	if first.inset.top == 0 then
		info("Roblox gave this test client no top bar in this session; the display was checked as it appears without one")
	end
	if args.realOnly then
		check("this client really is a touch device in the Device Simulator", first.touch == true, tostring(first.touch))
	end
	local label = first.touch and "real screen (touch device in the Device Simulator)" or "real screen (PC window)"
	walk(string.format("%s %dx%d", label, first.viewport.x, first.viewport.y), nil, args.stateSeconds)

	-- 2. pretend screens ---------------------------------------------------------------------------
	if not args.realOnly then
		for _, screen in ipairs(SCREENS) do
			ask(player, "screen", { w = screen[2], h = screen[3], top = TOP_BAR })
			task.wait(0.3)
			walk("pretend " .. screen[1], robloxModel(screen[2], screen[3], 0.7))
		end
		ask(player, "screen", {})
	end

	local snap = Driver.snapshot(player)
	check("no script errors on the client", snap ~= nil and #snap.errors == 0, snap and table.concat(snap.errors, " | "))
	check("no errors or warnings on the server", #(Driver.Hooks.problems or {}) == 0, #(Driver.Hooks.problems or {}))
	Driver.reportNoise()
	if args.linger then
		task.wait(args.linger)
	end
end

return HudSession
