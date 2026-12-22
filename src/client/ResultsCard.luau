--[[
	Reindeer Run - the results of a race (client side).

	  * who won, large (a person, or an AI racer marked "(AI)" as everywhere else)
	  * the final standings: place, name, levels done of the total, toys
	  * the race's time
	  * for the player themselves: reindeer completed, toys found (and how many
	    were new to their Toy Book), hearts lost, and one or two things they did
	    well in this race
	  * RACE AGAIN: the one big button, the same shape and the same key as READY
	    TO RACE (it is the same press)
	  * confetti: a little for everybody, wave after wave for the winner; none
	    with "Fewer effects"

	Where the numbers come from: the standings, the winner and the race's time
	are the server's (the "RaceOver" message and the Standings it publishes).
	"What I did well" is counted on this device from the messages the server sent
	it during the race (grabbed, escaped, caught, toy found, power used). It is
	for the player's own eyes: nothing is sent back, and nothing is saved.
]]

local HttpService = game:GetService("HttpService")
local TweenService = game:GetService("TweenService")

local ResultsCard = {}
ResultsCard.__index = ResultsCard

local PLACES = { "1st", "2nd", "3rd", "4th", "5th", "6th" }
local CONFETTI_POOL = 120

local function freshTally()
	return { grabs = 0, gold = 0, red = 0, escapes = 0, caught = 0, powers = 0, shield = 0, toys = 0, newToys = 0, best = 0, hides = 0 }
end

function ResultsCard.new(ctx)
	local self = setmetatable({}, ResultsCard)
	self.ctx = ctx
	self.tally = freshTally()
	self.over = nil -- the server's last "RaceOver"
	self.rarityRank = {}
	for index, name in ipairs(ctx.Config.RARITY_ORDER) do
		self.rarityRank[name] = index
	end
	self.confetti = ctx.Kit.new("Frame", { Name = "Confetti", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 35, ClipsDescendants = true })
	self.confetti.Parent = ctx.root
	self.pieces = {}
	self.nextPiece = 0
	self.celebration = 0
	return self
end

-- Every message from the server passes through here: the things worth a line
-- on the results card are counted.
function ResultsCard:note(kind, data)
	local tally = self.tally
	if kind == "RaceStart" then
		if data.racing ~= false and not data.back then
			self.tally = freshTally()
		end
	elseif kind == "Grabbed" then
		tally.grabs = tally.grabs + 1
		if data.tier == "gold" then
			tally.gold = tally.gold + 1
		elseif data.tier == "red" then
			tally.red = tally.red + 1
		end
	elseif kind == "Escaped" then
		tally.escapes = tally.escapes + 1
	elseif kind == "Caught" or kind == "Timeout" then
		tally.caught = tally.caught + 1
	elseif kind == "PowerUsed" then
		tally.powers = tally.powers + 1
	elseif kind == "ShieldSaved" then
		tally.shield = tally.shield + 1
	elseif kind == "Hidden" then
		tally.hides = tally.hides + 1
	elseif kind == "ToyFound" then
		tally.toys = tally.toys + 1
		if data.isNew then
			tally.newToys = tally.newToys + 1
		end
		tally.best = math.max(tally.best, self.rarityRank[data.rarity] or 0)
	elseif kind == "RaceOver" then
		self.over = { seconds = tonumber(data.seconds), at = os.clock(), reason = data.reason }
	end
end

-- One or two things this player did well, the best first. `row` is their line
-- of the server's standings.
function ResultsCard:achievements(row, levelCount, won)
	local tally = self.tally
	local Config = self.ctx.Config
	local found = {}
	local function add(line)
		if #found < 2 then
			table.insert(found, line)
		end
	end
	local completed = row.completed or 0
	local caught = row.catches or tally.caught
	if completed >= levelCount then
		add(string.format("🌟 Beat all %d reindeer!", levelCount))
	end
	if caught == 0 and completed > 0 then
		add("💨 Never caught!")
	end
	if tally.best >= 4 then
		add(string.format("✨ Found a %s toy!", Config.RARITY_ORDER[tally.best]))
	end
	if tally.gold > 0 and tally.escapes > 0 then
		add("⭐ Brought home a golden present!")
	end
	if tally.shield > 0 then
		add("🛡 Saved by the Lucky Shield!")
	end
	if tally.newToys > 0 then
		add(string.format("🧸 %d new %s for the Toy Book!", tally.newToys, tally.newToys == 1 and "toy" or "toys"))
	end
	if tally.powers >= 3 then
		add(string.format("⚡ Used magic %d times!", tally.powers))
	end
	if tally.hides > 0 then
		add("🤫 Hid from the reindeer!")
	end
	if tally.escapes > 0 then
		add(string.format("🦌 %d great %s!", tally.escapes, tally.escapes == 1 and "escape" or "escapes"))
	end
	if completed > 0 then
		add(string.format("🎁 Got past %d reindeer!", completed))
	end
	if won then
		add("🏆 Race winner!")
	end
	add("🏁 Stayed to the end of the race!")
	return found
end

local function clockText(seconds)
	seconds = math.max(0, math.floor(seconds + 0.5))
	return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
end
ResultsCard.clockText = clockText

-- Builds the card. `openModal(kind, title, accent)` is the screen's own way of
-- putting a card up; `pressReady` is what READY TO RACE does.
function ResultsCard:open(openModal, pressReady)
	local ctx = self.ctx
	local Kit, remotes, player = ctx.Kit, ctx.remotes, ctx.player
	local text, panel = Kit.text, Kit.panel
	local levelCount = #ctx.Config.LEVELS
	local practice = remotes:GetAttribute("Practice")
	local winner = remotes:GetAttribute("WinnerName") or ""
	local timeUp = remotes:GetAttribute("EndReason") == "TimeUp"
	local iWon = remotes:GetAttribute("WinnerId") == player.UserId and not timeUp
	local title = timeUp and "Time's up!" or (practice and "Practice complete!" or ("🏆 " .. winner .. " wins!"))
	local card = openModal("results", title, Kit.GOLD)
	local standings = {}
	pcall(function()
		standings = HttpService:JSONDecode(remotes:GetAttribute("Standings") or "[]")
	end)
	if type(standings) ~= "table" then
		standings = {}
	end
	local mine = nil
	for _, row in ipairs(standings) do
		if type(row) == "table" and row.id == player.UserId then
			mine = row
		end
	end

	-- what happened, in one line under the winner's name
	local said
	if timeUp then
		said = string.format("Nobody beat all %d reindeer in time, so there is no winner.", levelCount)
	elseif practice then
		said = "A practice run. Invite a friend for a real race!"
	elseif iWon then
		said = string.format("That is YOU! You beat all %d reindeer first!", levelCount)
	elseif string.find(winner, "(AI)", 1, true) then
		said = "An AI racer got there first. Race again and catch it!"
	else
		said = string.format("First to beat all %d reindeer!", levelCount)
	end
	text({ Name = "Said", Font = Kit.TITLE_FONT, TextSize = 20, TextColor3 = iWon and Kit.GOLD or Kit.SNOW, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(16, 52), Size = UDim2.new(1, -32, 0, 26), Text = said }).Parent = card

	-- the final standings
	for i, row in ipairs(standings) do
		if i > 6 then
			break
		end
		local me = row == mine
		local line = panel({ Name = "Place" .. i, Position = UDim2.fromOffset(16, 82 + (i - 1) * 38), Size = UDim2.fromOffset(372, 34), BackgroundColor3 = i == 1 and Color3.fromRGB(96, 78, 24) or (me and Color3.fromRGB(50, 80, 120) or Kit.PANEL) }, {})
		line:SetAttribute("Me", me)
		text({ Name = "Rank", Font = Kit.TITLE_FONT, TextSize = 22, TextColor3 = i == 1 and Kit.GOLD or Kit.SNOW, TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(10, 0), Size = UDim2.fromOffset(48, 34), Text = PLACES[i] or tostring(i) }).Parent = line
		local who = text({ Name = "Who", Font = Kit.TITLE_FONT, TextSize = 20, TextColor3 = row.bot and Kit.AI or Kit.SNOW, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, TextWrapped = false, Position = UDim2.fromOffset(60, 0), Size = UDim2.new(1, -206, 1, 0), Text = tostring(row.name) })
		who:SetAttribute("CanTruncate", true)
		who.Parent = line
		local toys = row.toys or 0
		text({ Name = "Score", TextSize = 19, TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 0), Size = UDim2.fromOffset(140, 34), Text = string.format("%d/%d  %d %s", row.completed or 0, levelCount, toys, toys == 1 and "toy" or "toys") }).Parent = line
		line.Parent = card
	end

	-- my own race
	local own = panel({ Name = "Mine", Position = UDim2.fromOffset(396, 82), Size = UDim2.fromOffset(248, 224), BackgroundColor3 = Kit.PANEL }, {})
	own:FindFirstChildOfClass("UIStroke").Color = Kit.GOLD
	text({ Name = "Head", Font = Kit.TITLE_FONT, TextSize = 20, TextColor3 = Kit.GOLD, TextWrapped = false, Position = UDim2.fromOffset(0, 4), Size = UDim2.new(1, 0, 0, 24), Text = "YOUR RACE" }).Parent = own
	local seconds = self.over and (os.clock() - self.over.at) < 60 and self.over.seconds or nil
	local facts = {}
	table.insert(facts, { "Time", "⏱ Race time", seconds and clockText(seconds) or "-" })
	if mine then
		local newToys = math.min(self.tally.newToys, mine.toys or 0)
		table.insert(facts, { "Reindeer", "🦌 Reindeer", string.format("%d of %d", mine.completed or 0, levelCount) })
		table.insert(facts, { "Toys", "🧸 Toys found", newToys > 0 and string.format("%d (%d new)", mine.toys or 0, newToys) or tostring(mine.toys or 0) })
		table.insert(facts, { "Hearts", "♥ Hearts lost", tostring(mine.catches or 0) })
	end
	for i, fact in ipairs(facts) do
		local y = 30 + (i - 1) * 25
		text({ Name = fact[1] .. "Name", TextSize = 19, TextColor3 = Kit.SUB, TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(10, y), Size = UDim2.new(1, -20, 0, 24), Text = fact[2] }).Parent = own
		text({ Name = fact[1], Font = Kit.TITLE_FONT, TextSize = 20, TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, y), Size = UDim2.new(1, -20, 0, 24), Text = fact[3] }).Parent = own
	end
	if mine then
		for i, line in ipairs(self:achievements(mine, levelCount, iWon)) do
			local badge = Kit.new("TextLabel", { Name = "Did" .. i, Font = Kit.TITLE_FONT, TextSize = 19, TextColor3 = Kit.NIGHT, TextWrapped = true, BackgroundColor3 = Kit.GOLD, BorderSizePixel = 0, Position = UDim2.fromOffset(8, 132 + (i - 1) * 46), Size = UDim2.new(1, -16, 0, 42), Text = line }, { Kit.corner(Kit.RADIUS.chip) })
			badge.Parent = own
		end
	else
		text({ Name = "Watched", TextSize = 19, TextColor3 = Kit.SNOW, Position = UDim2.fromOffset(10, 60), Size = UDim2.new(1, -20, 0, 150), Text = "You watched this one. RACE AGAIN puts you in the next race, equal with everybody!" }).Parent = own
	end
	own.Parent = card

	-- RACE AGAIN: the same as READY TO RACE, pressed early
	local lobby = remotes:GetAttribute("Lobby") == true
	if lobby then
		local again = Kit.bigButton({ name = "RaceAgain", label = "RACE AGAIN", color = Kit.GREEN, key = "Enter", touch = ctx.touch, height = 76, zIndex = 1 })
		again.button.AnchorPoint = Vector2.new(0.5, 0)
		again.button.Position = UDim2.new(0.5, 0, 0, 314)
		again.button.Activated:Connect(function()
			ctx.gui:SetAttribute("ResultsReady", true)
			pressReady()
			again.squeeze.Scale = 0.92
			TweenService:Create(again.squeeze, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		end)
		again.button.Parent = card
		self.again = again
	else
		self.again = nil
	end
	text({ Name = "Next", Font = Kit.TITLE_FONT, TextSize = 20, TextColor3 = Kit.SNOW, TextWrapped = false, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, lobby and 394 or 330), Size = UDim2.new(1, -40, 0, 26), Text = "" }).Parent = card
	text({ Name = "How", TextSize = 19, TextColor3 = Kit.SUB, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, lobby and 420 or 360), Size = UDim2.new(1, -40, 0, 44), Text = lobby and string.format("%s for another race. Everybody starts equal again, with no toys.", ctx.touch and "Tap RACE AGAIN" or "Press ENTER or click RACE AGAIN") or "Everybody starts the next race equal, with no toys." }).Parent = card

	-- for the automated checks: what this card says, as plain values
	card:SetAttribute("Rows", math.min(#standings, 6))
	card:SetAttribute("Time", seconds and clockText(seconds) or "")
	card:SetAttribute("Seconds", seconds or -1)
	card:SetAttribute("Reindeer", mine and (mine.completed or 0) or -1)
	card:SetAttribute("Toys", mine and (mine.toys or 0) or -1)
	card:SetAttribute("Hearts", mine and (mine.catches or 0) or -1)
	card:SetAttribute("IWon", iWon)

	if timeUp then
		ctx.Sfx.results()
	elseif iWon and not practice then
		ctx.Sfx.win()
		self:celebrate(true)
	else
		ctx.Sfx.results()
		self:celebrate(false)
	end
	return card
end

-- The countdown line and the big button, kept up to date while the card is open.
function ResultsCard:tick(card, ready, nextText)
	local nextLabel = card:FindFirstChild("Next")
	if nextLabel then
		nextLabel.Text = nextText
	end
	local again = self.again
	if again and again.button.Parent == card then
		again.label.Text = ready and "✔ READY!" or "RACE AGAIN"
		again.button.BackgroundColor3 = ready and self.ctx.Kit.GREEN_DONE or self.ctx.Kit.GREEN
		again.button.AutoButtonColor = not ready
		again.button:SetAttribute("Ready", ready)
		if again.key then
			again.key.Visible = not ready
		end
	end
end

-- Confetti. The pieces are made once and used again: a wave takes the next
-- `amount` of them and lets them fall. Falling paper does not flash.
function ResultsCard:wave(amount)
	local Kit = self.ctx.Kit
	local colors = { Kit.RED, Kit.GREEN, Kit.GOLD, Kit.BLUE, Kit.SNOW, Color3.fromRGB(255, 140, 220) }
	for _ = 1, amount do
		self.nextPiece = self.nextPiece % CONFETTI_POOL + 1
		local index = self.nextPiece
		local piece = self.pieces[index]
		if not piece then
			piece = Kit.new("Frame", { BorderSizePixel = 0, ZIndex = 35, BackgroundColor3 = colors[(index % #colors) + 1], Size = UDim2.fromOffset(8 + index % 9, 8 + (index * 7) % 9) })
			piece.Parent = self.confetti
			self.pieces[index] = piece
		end
		local x = math.random()
		piece.Position = UDim2.new(x, 0, -0.05 - math.random() * 0.3, 0)
		piece.Rotation = math.random(0, 360)
		piece.Visible = true
		TweenService:Create(piece, TweenInfo.new(2.4 + math.random() * 1.8, Enum.EasingStyle.Sine, Enum.EasingDirection.In), {
			Position = UDim2.new(x + (math.random() - 0.5) * 0.2, 0, 1.1, 0),
			Rotation = piece.Rotation + math.random(-300, 300),
		}):Play()
	end
	self.confetti:SetAttribute("Waves", (self.confetti:GetAttribute("Waves") or 0) + 1)
end

function ResultsCard:celebrate(big)
	self.celebration = self.celebration + 1
	local token = self.celebration
	local ctx = self.ctx
	if ctx.Settings.get("Calm") then
		return -- "Fewer effects": no confetti (the fireworks are fewer and slower: see Effects)
	end
	if not big then
		self:wave(30)
		return
	end
	-- the winner: wave after wave for as long as the results are up
	local waves = { 0, 2.2, 4.4, 6.6, 9, 11.5 }
	for _, after in ipairs(waves) do
		task.delay(after, function()
			if token == self.celebration and ctx.remotes:GetAttribute("Phase") == "Results" and not ctx.Settings.get("Calm") then
				self:wave(60)
			end
		end)
	end
end

return ResultsCard
