--[[
	Reindeer Run - screen layout check (real session).

	One client's screen is walked through every state it can be in (Santa's
	Race Headquarters with its READY TO RACE button, the countdown, racing with
	five power buttons and the strip of automatic powers, a warning, a long
	message, the reindeer waking, the OPEN PRESENT button, toy reveals,
	time-out, Help, Toy Book, welcome card, Controls, Settings, results) and
	the client reports where everything is. For each state this checks:
	  * nothing of ours is off the screen
	  * our fixed panels do not overlap each other
	  * our fixed panels do not overlap Roblox's chat window, jump button or thumbstick
	  * no text is smaller than 11 pixels, and no text is cut off
	  * the magic buttons: big enough for a thumb on a phone, the seconds of a
	    resting button never on its key cap, and the four states (ready, working,
	    resting, cannot be used now) each with a look of its own
	  * the AUTO strip: every chip tall enough to read
	  * the spark tokens: there exactly while a present is carried
	  * the time-out dimming: over the whole screen, edge to edge
	  * the results: nothing else of ours is on the screen with the card, and RACE
	    AGAIN is on it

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
local MIN_BUTTON_PIXELS = 48 -- a magic button on a touch screen: about 9 mm on a phone (see TESTING.md for the sum)
local MIN_CHIP_PIXELS = 16 -- an AUTO chip: the smallest text (11) with room round it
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

local FIXED = { "Banner", "Track", "Alert", "Stats", "Auto", "HelpButton", "BookButton", "Standings", "Objective", "OpenPresent", "WakeBar" }
local ALWAYS_ON_SCREEN = { "Banner", "Track", "Alert", "Stats", "Auto", "HelpButton", "BookButton", "Standings", "Objective", "Modal", "ModalClose", "ToyReveal", "Toast", "OpenPresent", "WakeBar", "BigCount", "RaceAgain" }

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
	-- the headquarters buttons and the power buttons are named as they are built
	local fixed, mustShow = table.clone(FIXED), table.clone(ALWAYS_ON_SCREEN)
	local extra = {}
	for name in pairs(panels) do
		table.insert(extra, name)
	end
	table.sort(extra)
	for _, name in ipairs(extra) do
		if string.sub(name, 1, 6) == "Lobby." then
			table.insert(fixed, name)
			table.insert(mustShow, name)
		elseif string.sub(name, 1, 6) == "Power_" then
			table.insert(mustShow, name)
		end
	end
	for _, name in ipairs(mustShow) do
		local r = panels[name]
		if r and r.visible and (r.x < root.x - 1 or r.y < root.y - 1 or r.x + r.w > root.x + root.w + 1 or r.y + r.h > root.y + root.h + 1) then
			table.insert(problems, name .. " is partly off the screen")
		end
	end
	for i, a in ipairs(fixed) do
		local ra = panels[a]
		if ra and ra.visible then
			for j = i + 1, #fixed do
				local rb = panels[fixed[j]]
				-- (the READY button breathes: at its largest it grows a pixel towards the note two pixels under it)
				local breathing = a == "Lobby.ReadyButton" and fixed[j] == "Lobby.ReadyNote"
				if rb and rb.visible and overlap(ra, rb) and not breathing then
					table.insert(problems, a .. " overlaps " .. fixed[j])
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
	-- buttons, the warning, the power buttons and the two big buttons
	local toast = panels.Toast
	if toast then
		for _, name in ipairs({ "Standings", "HelpButton", "BookButton", "Alert", "Stats", "Auto", "Objective", "OpenPresent", "Lobby.ReadyButton" }) do
			local r = panels[name]
			if r and r.visible and overlap(toast, r) then
				table.insert(problems, "a pop-up message would overlap " .. name)
			end
		end
	end
	-- the magic buttons, part by part
	for name, b in pairs(layout.power or {}) do
		if b.box and b.box.visible then
			if math.min(b.box.w, b.box.h) < MIN_BUTTON_PIXELS - 0.01 then
				table.insert(problems, string.format("the %s button is only %.0f x %.0f px", name, b.box.w, b.box.h))
			end
			-- the seconds of a resting button are never drawn where its key cap is
			if b.key and b.key.visible and b.count and b.count.visible and overlap(b.key, b.count) then
				table.insert(problems, string.format("the %s button's seconds are on its key cap", name))
			end
			if b.key and b.key.visible and b.whyBox and b.whyBox.visible and overlap(b.key, b.whyBox) then
				table.insert(problems, string.format("the %s button's reason is on its key cap", name))
			end
			if b.state == "resting" and not (b.count and b.count.visible and b.bar and b.bar.visible and string.match(b.countText or "", "^%d+s$")) then
				table.insert(problems, string.format("the resting %s button shows no bar with its seconds ('%s')", name, tostring(b.countText)))
			end
			if b.state == "unavailable" and not (b.whyBox and b.whyBox.visible and #(b.whyText or "") > 0) then
				table.insert(problems, string.format("the %s button cannot be used and does not say why", name))
			end
			-- the "try it" bubble stays on the screen and clear of Roblox's own buttons
			if b.coach and b.coach.visible then
				local c = b.coach
				if c.x < root.x - 1 or c.y < root.y - 1 or c.x + c.w > root.x + root.w + 1 or c.y + c.h > root.y + root.h + 1 then
					table.insert(problems, "the try-it bubble is partly off the screen")
				end
				for otherName, r in pairs(others) do
					if overlap(c, r) then
						table.insert(problems, "the try-it bubble overlaps Roblox's " .. otherName)
					end
				end
				if panels.Objective and panels.Objective.visible and overlap(c, panels.Objective) then
					table.insert(problems, "the try-it bubble overlaps Objective")
				end
			end
		end
	end
	-- the AUTO strip: every chip tall enough to read, its words whole
	for name, chip in pairs(layout.auto or {}) do
		if chip.h < MIN_CHIP_PIXELS - 0.01 or chip.textPx < MIN_TEXT_PIXELS - 0.01 or chip.fits == false then
			table.insert(problems, string.format("AUTO strip: %s is %.1f px tall with %.1f px text%s", name, chip.h, chip.textPx, chip.fits == false and ", cut off" or ""))
		end
	end
	-- the spark tokens are there exactly while a present is carried (and there is magic to spend them on)
	if layout.sparks and layout.carrying ~= nil and panels.Stats and panels.Stats.visible then
		if layout.sparks.visible ~= (layout.carrying == true) then
			table.insert(problems, string.format("spark tokens %s while %s", layout.sparks.visible and "shown" or "hidden", layout.carrying and "carrying a present" or "not carrying"))
		elseif layout.sparks.visible and #layout.sparks.tokens ~= layout.sparks.max then
			table.insert(problems, string.format("%d spark tokens for %s sparks", #layout.sparks.tokens, tostring(layout.sparks.max)))
		end
	end
	-- name tags in the world must not show through the panels at the top
	for name, transparency in pairs(layout.backing or {}) do
		if transparency > 0.01 then
			table.insert(problems, name .. " has no solid backing")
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
	local now = Driver.Hooks.now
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
		for _, other in ipairs(players) do
			if not Driver.ready[other] then
				return false
			end
		end
		return true
	end, 40)
	waitFor(function()
		return core.phase == "Lobby" and Driver.record(player) ~= nil and Driver.rootOf(player) ~= nil
	end, 30)
	Driver.settled(player)
	local p = Driver.record(player)

	local function layoutNow()
		local reply = ask(player, "layout", {}, 10)
		if reply and reply.ok and type(reply.data) == "table" and reply.data.hud then
			return reply.data
		end
		return nil
	end

	-- the fullest the results get: six racers, two of them AI racers with the longest names, this player the winner
	local levelCount = #config.LEVELS
	local fakeStandings = {}
	for i = 1, 4 do
		local who = players[i] or player
		fakeStandings[i] = { place = i, id = i == 1 and player.UserId or (who ~= player and who.UserId or -i), name = (i == 1 and player or who).DisplayName, completed = math.max(0, levelCount + 1 - i), toys = math.max(0, levelCount + 1 - i), catches = i - 1 }
	end
	fakeStandings[5] = { place = 5, id = "AI:Peppermint", name = "Peppermint (AI)", bot = true, completed = 1, toys = 1, catches = 4 }
	fakeStandings[6] = { place = 6, id = "AI:Snowball", name = "Snowball (AI)", bot = true, completed = 0, toys = 0, catches = 6 }
	local realStandings = remotes:GetAttribute("Standings")
	local function showResults(reason)
		remotes:SetAttribute("Standings", HttpService:JSONEncode(fakeStandings))
		remotes:SetAttribute("WinnerName", player.DisplayName)
		remotes:SetAttribute("WinnerId", reason == "Won" and player.UserId or 0)
		remotes:SetAttribute("EndReason", reason)
		Driver.notifyEvent:FireClient(player, "RaceOver", { reason = reason, seconds = 431, standings = fakeStandings })
		task.wait(0.1)
		ask(player, "panel", { name = "results" })
	end
	-- with the results card up, nothing else of ours may be on the screen with it
	local function resultsAlone(layout, problems)
		for _, name in ipairs({ "Stats", "Auto", "Objective", "OpenPresent", "Toast", "ToyReveal" }) do
			local r = layout.panels[name]
			if r and r.visible then
				table.insert(problems, name .. " is on the screen with the results card")
			end
		end
		local again, card = layout.panels.RaceAgain, layout.panels.Modal
		if not (again and again.visible and card and again.x >= card.x and again.y >= card.y and again.x + again.w <= card.x + card.w and again.y + again.h <= card.y + card.h) then
			table.insert(problems, "RACE AGAIN is not on the results card")
		elseif again.w < card.w * 0.5 then
			table.insert(problems, "RACE AGAIN is not the big button of the card")
		end
	end
	-- (the server sends these values only when they change, so a value set here stays until it is put back)
	local wasSafe = nil
	local function pretendPresent(carry, safe)
		if wasSafe == nil then
			wasSafe = player:GetAttribute("RRSafe") == true
		end
		player:SetAttribute("RRCarry", carry)
		player:SetAttribute("RRSafe", safe)
		player:SetAttribute("RROpensAt", carry == "Secured" and safe and now() + 15 or 0)
	end
	local function noPresent()
		player:SetAttribute("RRCarry", "None")
		player:SetAttribute("RROpensAt", 0)
		player:SetAttribute("RRSafe", wasSafe == true)
		player:SetAttribute("RRCarryAt", 0)
		player:SetAttribute("RRWake", 0)
	end

	-- every state the screen can be in: name, how to show it, how to put it
	-- away, and the panel that must be on the screen for the state to count

	-- ... at Santa's Race Headquarters, before a race
	local lobbyStates = {
		{ "headquarters", function() end, nil, "Lobby.ReadyButton" },
		{ "headquarters with the chat open", function()
			ask(player, "chat", { open = true })
		end, function()
			ask(player, "chat", { open = false })
		end, "Lobby.ReadyButton" },
		{ "headquarters: How to play", function()
			ask(player, "panel", { name = "help" })
		end, nil, "Modal" },
		{ "headquarters: Toy Book", function()
			ask(player, "panel", { name = "book" })
		end, nil, "Modal" },
		{ "headquarters: Controls", function()
			ask(player, "panel", { name = "controls" })
		end, nil, "Modal" },
		{ "headquarters: Settings", function()
			ask(player, "panel", { name = "settings" })
		end, function()
			ask(player, "panel", { name = "close" })
		end, "Modal" },
	}
	-- ... and in a race
	local putCardAway = function()
		-- put the card away, as walking back among the reindeer does (it stays up for seven seconds otherwise)
		local was = player:GetAttribute("RRInArena")
		player:SetAttribute("RRInArena", false)
		task.wait(0.05)
		player:SetAttribute("RRInArena", true)
		task.wait(0.05)
		player:SetAttribute("RRInArena", was)
	end
	local dimSeen = nil -- the time-out dimming as last measured
	local nineSeen = nil -- the row of nine level numbers as last measured
	local raceStates = {
		{ "racing", function() end, nil, "Stats" },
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
		end, "Alert", function(layout, problems)
			for name, b in pairs(layout.power or {}) do
				if b.state ~= "resting" then
					table.insert(problems, name .. " is " .. tostring(b.state) .. ", not resting")
				end
			end
		end },
		{ "chased: the warning names the reindeer", function()
			pretendPresent("Carrying", false)
			player:SetAttribute("RRDanger", "chase")
		end, function()
			player:SetAttribute("RRDanger", "")
			noPresent()
		end, "Alert" },
		-- the last reindeer's own warnings (two lines of words) and the mark it puts on a racer
		{ "the last reindeer's searchlight warning, and its mark", function()
			pretendPresent("Carrying", false)
			player:SetAttribute("RRDanger", "beamwind")
			player:SetAttribute("RRMarkUntil", workspace:GetServerTimeNow() + 30)
			Driver.notifyEvent:FireClient(player, "Marked", { seconds = 30, level = levelCount })
		end, function()
			player:SetAttribute("RRDanger", "beam")
			task.wait(0.3)
		end, "Alert" },
		{ "the searchlight is sweeping", function() end, function()
			player:SetAttribute("RRDanger", "")
			player:SetAttribute("RRMarkUntil", 0)
			noPresent()
		end, "Alert" },
		-- one button in each of the four states at the same moment: Zoom working, Dash
		-- resting, Decoy ready (a present is in hand), Lullaby not usable (nothing is chasing)
		{ "the four looks of a magic button, with the spark tokens", function()
			pretendPresent("Carrying", false)
			p.cooldowns = { Dash = workspace:GetServerTimeNow() + 30 }
			Driver.notifyEvent:FireClient(player, "PowerUsed", { power = "Zoom", seconds = 3, cooldown = 18 })
		end, function()
			p.cooldowns = {}
			noPresent()
			task.wait(3) -- (until the pretended Zoom is over)
		end, "Stats", function(layout, problems)
			local seen, looks = {}, {}
			for name, b in pairs(layout.power or {}) do
				seen[b.state or "?"] = name
				-- what tells one state from another at a glance: the fill, the rim, the dimming, and which words are on it
				looks[b.state or "?"] = string.format("%s/%s/%s/%s/%s", tostring(b.color), tostring(b.rim), tostring(b.shade), tostring(b.status and b.status.visible and b.word or ""), b.state == "resting" and "bar" or (b.whyBox and b.whyBox.visible and "why" or ""))
			end
			local wanted = { "ready", "active", "resting", "unavailable" }
			for _, state in ipairs(wanted) do
				if not seen[state] then
					table.insert(problems, "no button was " .. state)
				end
			end
			for i = 1, #wanted do
				for j = i + 1, #wanted do
					if looks[wanted[i]] ~= nil and looks[wanted[i]] == looks[wanted[j]] then
						table.insert(problems, wanted[i] .. " and " .. wanted[j] .. " look the same")
					end
				end
			end
			local ready, active = layout.power[seen.ready or ""], layout.power[seen.active or ""]
			if ready and ready.word ~= "READY" then
				table.insert(problems, "the ready button does not say READY")
			end
			if active and active.word ~= "ON!" then
				table.insert(problems, "the working button does not say ON!")
			end
			if not (layout.sparks and layout.sparks.visible and #layout.sparks.tokens >= 2) then
				table.insert(problems, "no spark tokens while carrying")
			end
		end },
		{ "carrying a present while the reindeer wakes", function()
			pretendPresent("Carrying", false)
			player:SetAttribute("RRCarryAt", now())
			player:SetAttribute("RRWake", now() + 30)
		end, noPresent, "WakeBar" },
		{ "present safe: the OPEN PRESENT button", function()
			pretendPresent("Secured", true)
		end, noPresent, "OpenPresent" },
		{ "present safe, and a long message", function()
			pretendPresent("Secured", true)
			Driver.notifyEvent:FireClient(player, "IdleWarning", { seconds = 30 })
		end, noPresent, "OpenPresent" },
		{ "present safe, but back outside the green line", function()
			pretendPresent("Secured", false)
		end, noPresent, "OpenPresent" },
		{ "toy reveal", function()
			Driver.notifyEvent:FireClient(player, "ToyFound", { toy = "JackBox", name = "Jolly Jack-in-the-Box", rarity = "Rare", tier = "green", isNew = true, gains = { { power = "Decoy", level = 1, was = 0 } }, heart = false, lives = 3, level = 1, finished = false })
		end, putCardAway, "ToyReveal" },
		{ "toy reveal of the first toy of a race (try the button)", function()
			Driver.notifyEvent:FireClient(player, "ToyFound", { toy = "Train", name = "Wind-up Train", rarity = "Common", tier = "green", isNew = true, gains = { { power = "Zoom", level = 1, was = 0 } }, heart = false, lives = 3, level = 1, finished = false, first = true })
		end, putCardAway, "ToyReveal" },
		{ "toy reveal of the Mythic toy", function()
			Driver.notifyEvent:FireClient(player, "ToyFound", { toy = "Sack", name = "Santa's Magic Sack", rarity = "Mythic", tier = "gold", isNew = true, gains = { { power = "Lullaby", level = 1, was = 0 } }, heart = false, lives = 3, level = 1, finished = false })
		end, putCardAway, "ToyReveal" },
		{ "toy reveal with two gifts", function()
			Driver.notifyEvent:FireClient(player, "ToyFound", { toy = "Nutcracker", name = "Golden Nutcracker", rarity = "Legendary", tier = "gold", isNew = true, gains = { { power = "Shield", level = 1, was = 0 } }, heart = true, lives = 3, level = 1, finished = false })
		end, putCardAway, "ToyReveal" },
		{ "toy reveal with the longest explanation", function()
			Driver.notifyEvent:FireClient(player, "ToyFound", { toy = "Mittens", name = "Lucky Mittens", rarity = "Epic", tier = "red", isNew = false, gains = { { power = "Shield", level = 1, was = 0 } }, heart = false, lives = 3, level = 1, finished = false })
		end, putCardAway, "ToyReveal" },
		-- a message that arrives while a toy card is up waits for the card to go
		{ "toy reveal, and a long message", function()
			Driver.notifyEvent:FireClient(player, "ToyFound", { toy = "Train", name = "Wind-up Train", rarity = "Common", tier = "green", isNew = false, gains = { { power = "Zoom", level = 3, was = 2 } }, heart = false, lives = 3, level = math.max(1, levelCount - 1), finished = false })
			task.wait(0.2)
			Driver.notifyEvent:FireClient(player, "IdleWarning", { seconds = 30 })
		end, putCardAway, "ToyReveal", function(layout, problems)
			if layout.panels.Toast and layout.panels.Toast.visible then
				table.insert(problems, "a message is drawn over the toy card")
			end
		end },
		{ "after the toy card: the next reindeer is announced, and the message that waited", function() end, nil, "Banner" },
		{ "time-out", function()
			player:SetAttribute("RRTimeoutUntil", workspace:GetServerTimeNow() + 30)
		end, function()
			player:SetAttribute("RRTimeoutUntil", 0)
		end, "Timeout", function(layout, problems)
			-- the dimming covers the whole screen, edge to edge (also under Roblox's top bar and in a phone's notches)
			local dim, screen = layout.dim, layout.viewport
			if not (dim and dim.enabled) then
				table.insert(problems, "the time-out does not dim the screen")
			elseif dim.x > 0.5 or dim.y > 0.5 or dim.w < screen.x - 0.5 or dim.h < screen.y - 0.5 then
				-- (measured from the corner of the part of the screen a game may normally draw on:
				-- it must start at or before that corner and be at least as big as the whole screen)
				table.insert(problems, string.format("the time-out dimming is %.0f x %.0f from %.0f,%.0f on a %.0f x %.0f screen", dim.w, dim.h, dim.x, dim.y, screen.x, screen.y))
			end
			dimSeen = string.format("%.0f x %.0f from %.0f,%.0f on a %.0f x %.0f screen (%s)", dim and dim.w or 0, dim and dim.h or 0, dim and dim.x or 0, dim and dim.y or 0, screen.x, screen.y, tostring(dim and dim.insets))
		end },
		{ "Help", function()
			ask(player, "panel", { name = "help" })
		end, nil, "Modal" },
		{ "Toy Book", function()
			ask(player, "panel", { name = "book" })
		end, nil, "Modal" },
		{ "welcome card", function()
			ask(player, "panel", { name = "welcome" })
		end, nil, "Modal" },
		{ "Controls", function()
			ask(player, "panel", { name = "controls" })
		end, nil, "Modal" },
		{ "Settings", function()
			ask(player, "panel", { name = "settings" })
		end, function()
			ask(player, "panel", { name = "close" })
		end, "Modal" },
		{ "results", function()
			showResults("Won")
		end, nil, "Modal", resultsAlone },
		{ "results when time ran out", function()
			showResults("TimeUp")
		end, function()
			ask(player, "panel", { name = "close" })
			remotes:SetAttribute("Standings", realStandings)
			remotes:SetAttribute("WinnerName", "")
			remotes:SetAttribute("WinnerId", 0)
			remotes:SetAttribute("EndReason", "")
		end, "Modal", resultsAlone },
	}

	-- One look at the screen as it is: adds what is wrong to `problems`.
	local function look(stateName, expect, others, problems, also)
		local layout = layoutNow()
		if not layout then
			table.insert(problems, stateName .. ": the client did not report its layout")
			return nil
		end
		layout.carrying = player:GetAttribute("RRCarry") == "Carrying"
		local found = analyse(layout, others or robloxMeasured(layout))
		if expect and not (layout.panels[expect] and layout.panels[expect].visible) then
			table.insert(found, expect .. " was not on the screen")
		end
		if also then
			also(layout, found) -- what this state in particular must show
		end
		for _, problem in ipairs(found) do
			local line = stateName .. ": " .. problem
			if not table.find(problems, line) and #problems < 8 then
				table.insert(problems, line)
			end
		end
		return layout
	end

	local function walk(label, states, others, holdSeconds)
		local problems, seen, smallest, facts = {}, 0, math.huge, nil
		local sizes = { button = math.huge, icon = math.huge, chip = math.huge }
		for _, state in ipairs(states) do
			state[2]()
			task.wait(0.45)
			local layout = look(state[1], state[4], others, problems, state[5])
			if holdSeconds then
				task.wait(holdSeconds) -- long enough for --shots to photograph this state
			end
			if layout then
				seen = seen + 1
				facts = facts or layout
				smallest = math.min(smallest, layout.smallestTextPx)
				for name, b in pairs(layout.power or {}) do
					if b.box and b.box.visible then
						sizes.button = math.min(sizes.button, b.box.w, b.box.h)
						sizes.icon = math.min(sizes.icon, b.iconPx or math.huge)
					end
				end
				for _, chip in pairs(layout.auto or {}) do
					sizes.chip = math.min(sizes.chip, chip.h)
				end
			end
			if state[3] then
				state[3]()
			end
		end
		ask(player, "panel", { name = "close" })
		check(string.format("%s: in all %d screen states nothing of ours overlaps or is off screen, and text is readable (smallest %.1f px)", label, seen, smallest), #problems == 0 and seen == #states, table.concat(problems, "; "))
		if sizes.button < math.huge then
			info(string.format("%s: the smallest magic button is %.0f px across (its picture %.0f px), the lowest AUTO chip %.0f px", label, sizes.button, sizes.icon, sizes.chip))
		end
		return facts
	end

	-- 1. the real screen of this client ------------------------------------------------------
	-- Roblox reports its top bar, and the Device Simulator its screen, a moment
	-- after the client starts: wait until two looks a second apart agree. (In
	-- some Studio sessions a test client never gets a top bar at all; after a
	-- few seconds that is accepted, reported, and checked as it then appears.)
	local first = layoutNow()
	local stable = false
	for attempt = 1, 20 do
		task.wait(1)
		local again = layoutNow()
		stable = first ~= nil and again ~= nil and first.viewport.x > 100
			and first.viewport.x == again.viewport.x and first.viewport.y == again.viewport.y
			and first.scale == again.scale and first.inset.top == again.inset.top
		first = again
		if stable and (first.inset.top > 0 or attempt >= 8) then
			break
		end
	end
	if not check("the client reports its screen layout", first ~= nil) then
		return
	end
	info(string.format("real screen %dx%d, top bar %d px, touch controls %s, HUD scale %.2f", first.viewport.x, first.viewport.y, first.inset.top, tostring(first.touch), first.scale))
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
	local realLabel = string.format("%s %dx%d", first.touch and "real screen (touch device in the Device Simulator)" or "real screen (PC window)", first.viewport.x, first.viewport.y)

	-- 2. Santa's Race Headquarters -----------------------------------------------------------------
	do
		local snap = Driver.snapshot(player) or {}
		check("headquarters: the screen shows the READY TO RACE button and its three helpers", snap.lobbyOpen == true and snap.readyLabel == "READY TO RACE" and snap.dockButtons == "Controls,PlayWithFriends,ReadyButton,Settings", tostring(snap.readyLabel) .. " / " .. tostring(snap.dockButtons))
	end
	walk(realLabel .. " at headquarters", lobbyStates, nil, args.stateSeconds)
	if not args.realOnly then
		for _, screen in ipairs(SCREENS) do
			ask(player, "screen", { w = screen[2], h = screen[3], top = TOP_BAR })
			task.wait(0.3)
			walk("pretend " .. screen[1] .. " at headquarters", lobbyStates, robloxModel(screen[2], screen[3], 0.7))
		end
		ask(player, "screen", {})
	end

	-- ready, with the countdown running (the others have not pressed yet, so it is the long one)
	do
		local reply = Driver.pressButton(player, "Ready")
		waitFor(function()
			return core.phase == "Countdown"
		end, 4)
		Driver.settled(player)
		task.wait(0.6)
		local problems, seen = {}, 0
		if look("ready, counting down (real screen)", "Lobby.ReadyButton", nil, problems) then
			seen = seen + 1
		end
		if args.stateSeconds then
			task.wait(math.min(args.stateSeconds, 6))
		end
		if not args.realOnly then
			for _, screen in ipairs(SCREENS) do
				if core.deadline - now() > 4 then
					ask(player, "screen", { w = screen[2], h = screen[3], top = TOP_BAR })
					task.wait(0.3)
					if look("ready, counting down (pretend " .. screen[1] .. ")", "Lobby.ReadyButton", robloxModel(screen[2], screen[3], 0.7), problems) then
						seen = seen + 1
					end
				end
			end
			ask(player, "screen", {})
		end
		local snap = Driver.snapshot(player) or {}
		check(string.format("ready: the button was pressed on the screen, shows a tick, and on %d screen size(s) nothing overlaps while the countdown runs", seen), reply.visible == true and core.phase == "Countdown" and type(snap.readyLabel) == "string" and string.find(snap.readyLabel, "READY!", 1, true) ~= nil and #problems == 0 and seen >= (args.realOnly and 1 or 6), tostring(snap.readyLabel) .. " " .. table.concat(problems, "; "))
		-- everybody else presses too; the last three seconds are counted in big figures
		for _, other in ipairs(players) do
			if other ~= player then
				task.spawn(Driver.getReady, other)
			end
		end
		waitFor(function()
			return core.phase == "Racing" or (core.phase == "Countdown" and core.deadline - now() < 2.4)
		end, config.LOBBY_WAIT_SECONDS + 5)
		problems = {}
		local counted = core.phase == "Countdown" and look("3-2-1 on the start line", "BigCount", nil, problems) ~= nil
		check("ready: the big 3-2-1 is on the screen for the last seconds, and covers nothing it should not", counted and #problems == 0, table.concat(problems, "; "))
	end

	-- 3. the race ---------------------------------------------------------------------------------------
	waitFor(function()
		return core.phase == "Racing"
	end, config.READY_COUNTDOWN_SECONDS + 15)
	check("the race started for everybody who pressed READY TO RACE", core.phase == "Racing" and p.racing == true, core.phase)
	Driver.settled(player)
	-- the fullest the bottom of the screen can be: every button power, a shield
	-- and every power that works by itself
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
		local chips = 0
		for _ in pairs(snap and type(snap.autoChips) == "table" and snap.autoChips or {}) do
			chips = chips + 1
		end
		check("and a strip marked AUTO for the powers that work by themselves", chips >= 3, snap and HttpService:JSONEncode(snap.autoChips or {}))
		local rows, aiRows = snap and snap.standingsRows or 0, snap and snap.aiRows or 0
		info(string.format("%d standings row(s), %d of them AI racers", rows, aiRows))
		if core:rivalsOn() then
			-- a full table is the hard case for a small screen: the two buttons under it must stay above Roblox's jump button
			check("the standings are as long as they get: six racers, with the AI racers among them", rows == 6 and aiRows >= 1, string.format("%d rows, %d AI", rows, aiRows))
		end
	end
	walk(realLabel, raceStates, nil, args.stateSeconds)
	info("time-out dimming on the real screen: " .. tostring(dimSeen))
	if not args.realOnly then
		for _, screen in ipairs(SCREENS) do
			ask(player, "screen", { w = screen[2], h = screen[3], top = TOP_BAR })
			task.wait(0.3)
			core:_touch(now(), p) -- (the test player stands still all this time: the race must not be called abandoned)
			walk("pretend " .. screen[1], raceStates, robloxModel(screen[2], screen[3], 0.7))
		end
		ask(player, "screen", {})
	end

	-- 4. nine levels ----------------------------------------------------------------------------------
	-- However many levels Config has in this build, the row of level numbers is
	-- laid out for nine here and measured on every screen: it must stay as wide as
	-- the banner at most, clear of everything, its numbers readable.
	do
		local nine = {
			{ "racing, with nine level numbers", function()
				ask(player, "levels", { n = 9 })
			end, nil, "Track", function(layout, problems)
				local row, top = layout.panels.Track, layout.panels.Banner
				if layout.pips ~= 9 then
					table.insert(problems, tostring(layout.pips) .. " level numbers, not nine")
				elseif row.w > top.w + 0.5 then
					table.insert(problems, string.format("the row of nine is %.0f px wide, the banner %.0f", row.w, top.w))
				elseif (layout.pipPx or 0) < 16 then
					table.insert(problems, string.format("a level number is only %.0f px across", layout.pipPx or 0))
				end
				nineSeen = string.format("%.0f px wide under a banner of %.0f, each number %.0f px across", row.w, top.w, layout.pipPx or 0)
			end },
			{ "a warning and a message, with nine level numbers", function()
				player:SetAttribute("RRDanger", "windup")
				Driver.notifyEvent:FireClient(player, "IdleWarning", { seconds = 30 })
			end, function()
				player:SetAttribute("RRDanger", "")
				ask(player, "levels", {})
			end, "Alert" },
		}
		core:_touch(now(), p)
		check("the race is still on for the look at nine levels", core.phase == "Racing" and p.racing == true, core.phase)
		walk(realLabel .. ", nine levels", nine, nil)
		info("nine level numbers on the real screen: " .. tostring(nineSeen))
		if not args.realOnly then
			for _, screen in ipairs(SCREENS) do
				ask(player, "screen", { w = screen[2], h = screen[3], top = TOP_BAR })
				task.wait(0.3)
				core:_touch(now(), p)
				walk("pretend " .. screen[1] .. ", nine levels", nine, robloxModel(screen[2], screen[3], 0.7))
				if screen[3] <= 360 then
					info(string.format("nine level numbers on the pretend %s: %s", screen[1], tostring(nineSeen)))
				end
			end
			ask(player, "screen", {})
		end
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
