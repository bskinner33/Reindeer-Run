--[[
	Reindeer Run - automated-test helper (client side).

	Not in the file built for playing and publishing at all. In the test build
	it does nothing in normal play: it exits immediately unless the server was
	started by tools/studio_test.py. In a test session it lets the server-side
	test driver press ProximityPrompts and the screen's own buttons as this player, and ask what this client
	can see (HUD, attributes, errors, frame rate).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local remotes = ReplicatedStorage:WaitForChild("ReindeerRunRemotes")
if not remotes:GetAttribute("TestMode") then
	return
end

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local RunService = game:GetService("RunService")
local ScriptContext = game:GetService("ScriptContext")

local player = Players.LocalPlayer
local remote = remotes:WaitForChild("TestRemote", 30)
if not remote then
	return
end
-- (the game's own client modules: the same copies the game's scripts are using)
local NameTags = require(script.Parent.Parent:WaitForChild("NameTags"))
local PowerFx = require(script.Parent.Parent:WaitForChild("PowerFx"))
local RivalAnimator = require(script.Parent.Parent:WaitForChild("RivalAnimator"))

local errors = {}
ScriptContext.Error:Connect(function(message, trace)
	if #errors < 10 then
		table.insert(errors, string.sub(tostring(message), 1, 200))
	end
end)

local frames, elapsed = 0, 0
RunService.RenderStepped:Connect(function(dt)
	frames = frames + 1
	elapsed = elapsed + dt
end)

-- Where the player's own character was after each step of the last twelve seconds,
-- as this device moved it (what the server sees of it arrives late and in lumps).
local motion = {}
RunService.Heartbeat:Connect(function()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root then
		local now = os.clock()
		-- rc4 screen: [4] the speed the physics engine has the character at, [5] the walk speed set for it
		local velocity = root.AssemblyLinearVelocity
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		table.insert(motion, { now, root.Position.X, root.Position.Z, math.sqrt(velocity.X * velocity.X + velocity.Z * velocity.Z), humanoid and humanoid.WalkSpeed or 0 })
		while motion[1][1] < now - 12 do
			table.remove(motion, 1)
		end
	end
end)

-- Roblox only lets a prompt be pressed while it is actually being shown to the
-- player (near enough AND in view of the camera), so keep track of that.
local shown = {}
ProximityPromptService.PromptShown:Connect(function(prompt)
	shown[prompt] = true
end)
ProximityPromptService.PromptHidden:Connect(function(prompt)
	shown[prompt] = nil
end)

-- Turn the camera towards a prompt, as a player would look at what they use.
local function lookAt(prompt)
	local camera = workspace.CurrentCamera
	local part = prompt.Parent
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not (camera and root and part and part:IsA("BasePart")) then
		return
	end
	local target = part.Position
	local away = Vector3.new(root.Position.X - target.X, 0, root.Position.Z - target.Z)
	if away.Magnitude < 0.5 then
		away = Vector3.new(0, 0, 1)
	end
	local eye = root.Position + away.Unit * 12 + Vector3.new(0, 7, 0)
	camera.CFrame = CFrame.lookAt(eye, target)
end

local function findPrompt(query)
	for _, prompt in ipairs(CollectionService:GetTagged("ReindeerRunPrompt")) do
		if prompt:GetAttribute("Kind") == query.kind then
			if query.kind == "Gift" then
				if prompt:GetAttribute("Level") == query.level and prompt:GetAttribute("Index") == query.index then
					return prompt
				end
			elseif prompt:GetAttribute("OwnerSlot") == query.slot then
				return prompt
			end
		end
	end
	return nil
end

local function labelText(gui, path)
	local node = gui
	for _, name in ipairs(path) do
		node = node and node:FindFirstChild(name)
	end
	return node and node:IsA("TextLabel") and node.Text or nil
end

local decoyModels = {} -- every racer's decoy, wherever it is kept (found once)

local function snapshot()
	local gui = player:FindFirstChild("PlayerGui") and player.PlayerGui:FindFirstChild("ReindeerRunHud")
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local notes = {}
	if gui then
		for name, value in pairs(gui:GetAttributes()) do
			if string.sub(name, 1, 7) == "Notify_" then
				notes[string.sub(name, 8)] = value
			end
		end
	end
	local animated, deerCount, sleepingLow, asleep = 0, 0, 0, 0
	for _, model in ipairs(CollectionService:GetTagged("ReindeerRunDeer")) do
		deerCount = deerCount + 1
		local root = model:FindFirstChild("Root")
		local body = model:FindFirstChild("Body")
		local joint = root and root:FindFirstChild("BodyJoint")
		if joint and joint.Transform ~= CFrame.new() then
			animated = animated + 1
		end
		if model:GetAttribute("Mode") == "sleep" then
			asleep = asleep + 1
		end
		if root and body and model:GetAttribute("Mode") == "sleep" and body.Position.Y - root.Position.Y < 2.4 then
			sleepingLow = sleepingLow + 1
		end
	end
	local root = gui and gui:FindFirstChild("Root")
	local modal = root and root:FindFirstChild("Modal")
	local card = modal and modal:FindFirstChild("Card")
	local stats = root and root:FindFirstChild("Stats")
	local powerRow = stats and stats:FindFirstChild("Powers")
	local buttons = {}
	if powerRow then
		for _, item in ipairs(powerRow:GetChildren()) do
			if item:IsA("TextButton") then
				table.insert(buttons, string.sub(item.Name, 7))
			end
		end
		table.sort(buttons)
	end
	-- the other players: are they really here on this screen, with a name over their head?
	local othersSeen, othersTagged = 0, 0
	for _, other in ipairs(Players:GetPlayers()) do
		if other ~= player and other.Character and other.Character:FindFirstChild("HumanoidRootPart") and other.Character:IsDescendantOf(workspace) then
			othersSeen = othersSeen + 1
			if other.Character:FindFirstChild("ReindeerRunTag", true) then
				othersTagged = othersTagged + 1
			end
		end
	end
	-- the AI racers: are their figures here on this screen, named, marked as AI, and moving their limbs?
	local rivalsSeen, rivalsTagged, rivalsAnimated, rivalsCarrying = 0, 0, 0, 0
	-- (rc4 look) and how they are dressed: an outfit each, a colour each that is also the
	-- edge of the name tag, and the "AI" bib on chest and back
	local rivalOutfits, rivalSigns, rivalOutfitCount, rivalSignCount, rivalBibs, rivalEdges = {}, {}, 0, 0, 0, 0
	for _, model in ipairs(CollectionService:GetTagged("ReindeerRunRival")) do
		local rivalRoot = model:FindFirstChild("Root")
		if rivalRoot and model:IsDescendantOf(workspace) then
			rivalsSeen = rivalsSeen + 1
			local tag = rivalRoot:FindFirstChild("ReindeerRunTag")
			local outfit, sign = model:GetAttribute("Outfit"), model:GetAttribute("Sign")
			if type(outfit) == "string" and not rivalOutfits[outfit] then
				rivalOutfits[outfit] = true
				rivalOutfitCount = rivalOutfitCount + 1
			end
			if typeof(sign) == "Color3" then
				local far = true
				for _, other in ipairs(rivalSigns) do
					-- (two colours that could be mixed up do not count as two)
					far = far and math.abs(other.R - sign.R) + math.abs(other.G - sign.G) + math.abs(other.B - sign.B) > 0.3
				end
				if far then
					table.insert(rivalSigns, sign)
					rivalSignCount = rivalSignCount + 1
				end
				local plate = tag and tag:FindFirstChild("Plate")
				local stroke = plate and plate:FindFirstChildOfClass("UIStroke")
				if stroke and stroke.Color == sign then
					rivalEdges = rivalEdges + 1
				end
			end
			local bib, badge = model:FindFirstChild("Bib"), model:FindFirstChild("Badge")
			local function saysAi(part)
				local label = part and part:FindFirstChild("Text", true)
				return label ~= nil and label:IsA("TextLabel") and label.Text == "AI"
			end
			if saysAi(bib) and saysAi(badge) then
				rivalBibs = rivalBibs + 1
			end
			local label = tag and tag:FindFirstChild("Text")
			if label and string.find(label.Text, "AI racer", 1, true) then
				rivalsTagged = rivalsTagged + 1
			end
			local torso = model:FindFirstChild("Torso")
			local leg = torso and torso:FindFirstChild("LegL")
			local neck = torso and torso:FindFirstChild("NeckJoint")
			if (leg and leg:IsA("Motor6D") and leg.Transform ~= CFrame.new()) or (neck and neck.Transform ~= CFrame.new()) then
				rivalsAnimated = rivalsAnimated + 1
			end
			if model:FindFirstChild("CarriedPresent") then
				rivalsCarrying = rivalsCarrying + 1
			end
		end
	end
	local aiRows = 0
	local list = root and root:FindFirstChild("Standings") and root.Standings:FindFirstChild("List")
	for _, row in ipairs(list and list:GetChildren() or {}) do
		if row:GetAttribute("AI") == true then
			aiRows = aiRows + 1
		end
	end
	local presentsShown = 0
	for _, prompt in ipairs(CollectionService:GetTagged("ReindeerRunPrompt")) do
		if prompt:GetAttribute("Kind") == "Gift" and prompt:GetAttribute("Level") == player:GetAttribute("RRLevel") and prompt.Parent and prompt.Parent.Transparency < 0.5 then
			presentsShown = presentsShown + 1
		end
	end
	-- Santa's Race Headquarters: the big button and its helpers
	local dock = root and root:FindFirstChild("Lobby")
	local dockButtons = {}
	if dock then
		for _, item in ipairs(dock:GetChildren()) do
			if item:IsA("TextButton") then
				table.insert(dockButtons, item.Name)
			end
		end
		table.sort(dockButtons)
	end
	local readyButton = dock and dock:FindFirstChild("ReadyButton")
	local openButton = root and root:FindFirstChild("OpenPresent")
	local bigCount = root and root:FindFirstChild("BigCount")
	local wakeBar = root and root:FindFirstChild("WakeBar")
	-- the magic: every button's state and key, every AUTO chip and what it says
	local powerStates, powerKeys, coachOn = {}, {}, nil
	if powerRow then
		for _, item in ipairs(powerRow:GetChildren()) do
			if item:IsA("TextButton") then
				local name = string.sub(item.Name, 7)
				powerStates[name] = item:GetAttribute("State")
				local key = item:FindFirstChild("Key")
				powerKeys[name] = key and key.Text or ""
				local bubble = item:FindFirstChild("Coach")
				if bubble and bubble.Visible then
					coachOn = name .. ": " .. bubble.Text
				end
			end
		end
	end
	local autoStrip = root and root:FindFirstChild("Auto")
	local autoChips = {}
	if autoStrip and autoStrip.Visible then
		for _, item in ipairs(autoStrip:GetChildren()) do
			if item:IsA("TextButton") then
				autoChips[string.sub(item.Name, 6)] = item.Text
			end
		end
	end
	local reveal = root and root:FindFirstChild("ToyReveal")
	local function revealText(name)
		local item = reveal and reveal:FindFirstChild(name, true)
		return item and item:IsA("TextLabel") and item.Text or nil
	end
	-- name tags: how many this screen shows, how many it has hidden behind a nearer one,
	-- and whether any is drawn through walls
	-- (looked at here independently of the game's own module: a line from the camera to each tag)
	local tagsThroughWalls, tagsFar, tagsCovering = 0, 0, 0
	-- (rc4 look) and: names cut short or squeezed, tags of racers whose head and chest are
	-- both out of sight, tags in the top of the screen (where the level dots are)
	local tagsCut, tagsUnseen, tagsInTop, tagsDrawn, tagsSmallest = 0, 0, 0, 0, nil
	local tagsDoubled = 0 -- tags drawn twice, one drawing on top of the other
	local camera = workspace.CurrentCamera
	local boxes = {}
	for _, tag in ipairs(CollectionService:GetTagged("ReindeerRunNameTag")) do
		tagsFar = math.max(tagsFar, tag.MaxDistance)
		do
			local plates = 0
			for _, child in ipairs(tag:GetChildren()) do
				if child.Name == "Plate" then
					plates = plates + 1
				end
			end
			local source = tag:FindFirstChild("Text")
			if plates > 1 or (plates == 1 and source and source:IsA("TextLabel") and source.Visible) then
				tagsDoubled = tagsDoubled + 1
			end
		end
		local part = tag.Adornee or tag.Parent
		local mine = player.Character and part and part:IsDescendantOf(player.Character)
		if camera and part and part:IsA("BasePart") and tag.Enabled and not mine then
			local spot = part.Position + tag.StudsOffsetWorldSpace
			local point, visible = camera:WorldToViewportPoint(spot)
			if visible and point.Z > 0 and point.Z <= tag.MaxDistance then
				if NameTags.isBlocked(camera.CFrame.Position, spot) then
					tagsThroughWalls = tagsThroughWalls + 1
				end
				local lift = tag.StudsOffset.Y / (2 * math.tan(math.rad(camera.FieldOfView) / 2) / camera.ViewportSize.Y * point.Z)
				-- (the whole plate the game draws, not only the words on it)
				local box = { x = point.X, y = point.Y - lift, w = tag.AbsoluteSize.X, h = tag.AbsoluteSize.Y }
				table.insert(boxes, box)
				tagsDrawn = tagsDrawn + 1
				if not NameTags.fits(tag) then
					tagsCut = tagsCut + 1
				end
				local name = tag:FindFirstChild("Name", true)
				if name and name:IsA("TextLabel") then
					tagsSmallest = math.min(tagsSmallest or 999, name.TextSize)
				end
				if NameTags.isBlocked(camera.CFrame.Position, part.Position) and NameTags.isBlocked(camera.CFrame.Position, part.Position + Vector3.new(0, 1.8, 0)) then
					tagsUnseen = tagsUnseen + 1
				end
				if box.y - box.h / 2 < NameTags.topBand - 2 then
					tagsInTop = tagsInTop + 1
				end
			end
		end
	end
	for i = 1, #boxes do
		for j = i + 1, #boxes do
			local a, b = boxes[i], boxes[j]
			if math.abs(a.x - b.x) < (a.w + b.w) / 2 and math.abs(a.y - b.y) < (a.h + b.h) / 2 - 2 then
				tagsCovering = tagsCovering + 1
			end
		end
	end
	local rivalsSmooth = 0
	for _, rig in pairs(RivalAnimator.rigs) do
		if rig.at then
			rivalsSmooth = rivalsSmooth + 1
		end
	end
	local spot = workspace:FindFirstChild("ReindeerRunMarkerSpot")
	local trail = spot and spot:FindFirstChild("ReindeerRunTrail")
	-- what this device shows of magic worked on a reindeer: the nearest racing
	-- reindeer as it arrived here, and any decoy standing in the world
	local deerSeen, decoySeen = nil, nil
	local me = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if me then
		local nearest = math.huge
		for _, model in ipairs(CollectionService:GetTagged("ReindeerRunDeer")) do
			local body = model.PrimaryPart
			if body and model:GetAttribute("Doing") ~= nil then
				local away = (body.Position - me.Position).Magnitude
				if away < nearest then
					nearest = away
					local flurry = model:FindFirstChild("Flurry", true)
					deerSeen = {
						doing = model:GetAttribute("Doing"),
						slowed = model:GetAttribute("Slowed") == true,
						flurry = flurry ~= nil and flurry.Enabled,
						x = body.Position.X,
						z = body.Position.Z,
						away = away,
					}
				end
			end
		end
		if #decoyModels == 0 then
			for _, item in ipairs(workspace:GetDescendants()) do
				if item:IsA("Model") and item.Name == "Decoy" then
					table.insert(decoyModels, item)
				end
			end
		end
		for _, model in ipairs(decoyModels) do
			local body = model:FindFirstChild("Root")
			if body and body.Position.Y > -5 then
				local label = body:FindFirstChildWhichIsA("BillboardGui", true)
				decoySeen = { x = body.Position.X, z = body.Position.Z, pieces = #model:GetChildren(), label = label ~= nil and label.Enabled }
			end
		end
	end
	-- rc4 screen: a look round the screen that failed (the game catches these and carries on) counts as a script error
	for _, holder in ipairs({ gui, workspace:FindFirstChild("ReindeerRunMarkerSpot") }) do
		local failure = holder:GetAttribute("RefreshError")
		if failure and not table.find(errors, "refresh: " .. string.sub(failure, 1, 180)) and #errors < 10 then
			table.insert(errors, "refresh: " .. string.sub(failure, 1, 180))
		end
	end
	-- rc4 screen: the magic buttons' reasons, the spark tokens, the level-to-level banner,
	-- the trail and the light at the way in, the chase warning, the results card
	local screen = {}
	do
		local why, uses = {}, {}
		if powerRow then
			for _, item in ipairs(powerRow:GetChildren()) do
				if item:IsA("TextButton") then
					why[string.sub(item.Name, 7)] = item:GetAttribute("Why")
					uses[string.sub(item.Name, 7)] = item:GetAttribute("Uses") or 0
				end
			end
		end
		screen.powerWhy, screen.powerUses = why, uses
		local sparks = stats and stats:FindFirstChild("Sparks")
		screen.sparks = sparks and { shown = sparks.Visible and stats.Visible, left = sparks:GetAttribute("Left"), max = sparks:GetAttribute("Max") } or nil
		screen.bannerSub = gui and labelText(gui, { "Root", "Banner", "Sub" })
		screen.transition = gui and gui:GetAttribute("Transition") or ""
		screen.transitionDone = gui and gui:GetAttribute("TransitionDone") or ""
		screen.transitionNext = gui and gui:GetAttribute("TransitionNext") or ""
		local alertLabel = root and root:FindFirstChild("Alert")
		local pointer = alertLabel and alertLabel:FindFirstChild("Pointer")
		local far = alertLabel and alertLabel:FindFirstChild("Far")
		screen.chase = alertLabel and alertLabel.Visible and { text = alertLabel.Text, pointer = pointer ~= nil and pointer.Visible, far = far and far.Visible and far.Text or nil } or nil
		local markerSpot = workspace:FindFirstChild("ReindeerRunMarkerSpot")
		local light = workspace:FindFirstChild("ReindeerRunWayLight")
		local me = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local goal = markerSpot and markerSpot:GetAttribute("Goal")
		local arrowLabel = root and root:FindFirstChild("Objective") and root.Objective:FindFirstChild("Arrow")
		screen.guide = {
			way = markerSpot and markerSpot:GetAttribute("Way") or "",
			path = player:GetAttribute("RRPath") or "",
			goalX = goal and goal.X, goalZ = goal and goal.Z,
			retargetAt = markerSpot and markerSpot:GetAttribute("RetargetAt"),
			lightX = light and light.Position.X, lightZ = light and light.Position.Z,
			lightHeight = light and light.Size.X,
			x = me and me.Position.X, z = me and me.Position.Z,
			arrow = arrowLabel and arrowLabel.Visible and arrowLabel.Rotation or nil,
			serverNow = workspace:GetServerTimeNow(),
		}
		local objectiveBar = root and root:FindFirstChild("Objective")
		screen.objectiveVisible = objectiveBar ~= nil and objectiveBar.Visible
		screen.autoVisible = autoStrip ~= nil and autoStrip.Visible
		screen.trackVisible = root and root:FindFirstChild("Track") and root.Track.Visible or false
		if card and modal.Visible and card:GetAttribute("Rows") ~= nil then
			local again = card:FindFirstChild("RaceAgain")
			local did = {}
			local mine = card:FindFirstChild("Mine")
			for _, item in ipairs(mine and mine:GetChildren() or {}) do
				if item:IsA("TextLabel") and string.sub(item.Name, 1, 3) == "Did" then
					table.insert(did, item.Text)
				end
			end
			screen.results = {
				rows = card:GetAttribute("Rows"), time = card:GetAttribute("Time"), seconds = card:GetAttribute("Seconds"),
				reindeer = card:GetAttribute("Reindeer"), toys = card:GetAttribute("Toys"), hearts = card:GetAttribute("Hearts"),
				iWon = card:GetAttribute("IWon"), said = labelText(card, { "Said" }), did = did,
				timeShown = mine and labelText(mine, { "Time" }), reindeerShown = mine and labelText(mine, { "Reindeer" }),
				toysShown = mine and labelText(mine, { "Toys" }), heartsShown = mine and labelText(mine, { "Hearts" }),
				again = again ~= nil, againLabel = again and labelText(again, { "Label" }), nextText = labelText(card, { "Next" }),
			}
		end
		local confettiLayer = root and root:FindFirstChild("Confetti")
		screen.confettiWaves = confettiLayer and confettiLayer:GetAttribute("Waves") or 0
		screen.fireworks = workspace:GetAttribute("ReindeerRunFireworks") or 0
		screen.dashes = PowerFx.dashes
	end
	return {
		screen = screen, -- rc4 screen
		deerSeen = deerSeen,
		decoySeen = decoySeen,
		powersAttr = player:GetAttribute("RRPowers"),
		restingAttr = player:GetAttribute("RRResting"),
		dangerAttr = player:GetAttribute("RRDanger"),
		hasTarget = typeof(player:GetAttribute("RRTarget")) == "Vector3",
		powerButtons = table.concat(buttons, ","),
		alert = root and root:FindFirstChild("Alert") and root.Alert.Visible and root.Alert.Text or nil,
		arrow = root and root:FindFirstChild("Objective") and root.Objective:FindFirstChild("Arrow") and root.Objective.Arrow.Visible or false,
		session = gui and labelText(gui, { "Root", "Standings", "Session" }),
		serverName = remotes:GetAttribute("ServerName"),
		othersSeen = othersSeen,
		othersTagged = othersTagged,
		rivalsSeen = rivalsSeen,
		rivalsTagged = rivalsTagged,
		rivalsAnimated = rivalsAnimated,
		rivalsCarrying = rivalsCarrying,
		aiRows = aiRows,
		rivalsAttr = remotes:GetAttribute("Rivals"),
		winnerId = remotes:GetAttribute("WinnerId"),
		presentsShown = presentsShown,
		trail = trail ~= nil and trail.Enabled or false,
		roundId = remotes:GetAttribute("RoundId"),
		deadline = remotes:GetAttribute("Deadline"),
		lobbyOpen = dock ~= nil and dock.Visible,
		dockButtons = table.concat(dockButtons, ","),
		readyLabel = readyButton and labelText(readyButton, { "Label" }) or nil,
		readyNote = dock and labelText(dock, { "ReadyNote" }) or nil,
		readyAttr = player:GetAttribute("RRReady") == true,
		padAttr = player:GetAttribute("RRPad"),
		heldAttr = player:GetAttribute("RRHeld") == true,
		peopleHere = remotes:GetAttribute("PeopleHere"),
		peopleReady = remotes:GetAttribute("PeopleReady"),
		lobbyAttr = remotes:GetAttribute("Lobby"),
		bigCount = bigCount and bigCount.Visible and bigCount.Text or nil,
		openVisible = openButton ~= nil and openButton.Visible,
		openLabel = openButton and labelText(openButton, { "Label" }) or nil,
		openHint = openButton and labelText(openButton, { "Hint" }) or nil,
		safeAttr = player:GetAttribute("RRSafe") == true,
		carryAttr = player:GetAttribute("RRCarry"),
		statsVisible = stats ~= nil and stats.Visible,
		powerStates = powerStates,
		powerKeys = powerKeys,
		coach = coachOn,
		coachAttr = gui and gui:GetAttribute("Coach") or "",
		autoChips = autoChips,
		wakeBar = wakeBar and wakeBar.Visible and labelText(wakeBar, { "Text" }) or nil,
		extras = gui and labelText(gui, { "Root", "Stats", "Extras" }),
		revealName = revealText("ToyName"),
		revealRarity = revealText("RarityPill"),
		revealKind = revealText("KindPill"),
		revealPower = revealText("Power"),
		revealHow = revealText("Powers"),
		revealNumbers = revealText("Numbers"),
		tagsShown = NameTags.shown,
		tagsHidden = NameTags.hidden,
		tagsRaised = NameTags.raised,
		tagsBlocked = NameTags.blocked,
		tagsThroughWalls = tagsThroughWalls,
		tagsCovering = tagsCovering,
		tagsFar = tagsFar,
		tagsCut = tagsCut,
		tagsDoubled = tagsDoubled,
		tagsUnseen = tagsUnseen,
		tagsInTop = tagsInTop,
		tagsDrawn = tagsDrawn,
		tagsSmallest = tagsSmallest,
		tagsLowered = NameTags.lowered,
		tagsTopped = NameTags.topped,
		tagsTopBand = NameTags.topBand,
		rivalOutfits = rivalOutfitCount,
		rivalSigns = rivalSignCount,
		rivalBibs = rivalBibs,
		rivalEdges = rivalEdges,
		rivalActs = (function()
			local acts = {}
			for act, frames in pairs(RivalAnimator.acts) do
				acts[act] = frames
			end
			return acts
		end)(),
		fx = player:GetAttribute("RRFx"),
		bubble = player:GetAttribute("RRBubble") == true,
		shieldBreaks = PowerFx.shieldBreaks,
		-- rc4 boss: is the Star Mark's star over this player on this device, how many pieces
		-- of the searchlight's patch are lit here, and what the short message says just now
		boss = (function()
			local character = player.Character
			local rootPart = character and character:FindFirstChild("HumanoidRootPart")
			local star = rootPart and rootPart:FindFirstChild("ReindeerRunStarMark")
			local lit = 0
			for _, part in ipairs(CollectionService:GetTagged("ReindeerRunBeamLight")) do
				if part:IsA("BasePart") and part.Transparency < 1 then
					lit = lit + 1
				end
			end
			local hud = player:FindFirstChild("PlayerGui") and player.PlayerGui:FindFirstChild("ReindeerRunHud")
			local toast = hud and hud:FindFirstChild("Toast", true)
			-- the finale: the northern lights over the village and the champion's star
			local finale = workspace:FindFirstChild("ReindeerRunFinale")
			local crown = rootPart and rootPart:FindFirstChild("ReindeerRunChampion")
			local crownWords = crown and crown:FindFirstChild("Words")
			return {
				star = star ~= nil and star:IsA("BillboardGui") and star.Enabled == true,
				lit = lit,
				words = toast and toast:IsA("TextLabel") and toast.Text or nil,
				lights = finale and #finale:GetChildren() or 0,
				crown = crown ~= nil,
				crownWords = crownWords and crownWords:IsA("TextLabel") and crownWords.Text or nil,
			}
		end)(),
		-- the owner's review panel (Studio only; see src/client/Review), if it is on the screen
		review = (function()
			local reviewGui = player.PlayerGui:FindFirstChild("ReindeerRunReview")
			local reviewPanel = reviewGui and reviewGui:FindFirstChild("Panel")
			if not reviewPanel then
				return nil
			end
			local names = {}
			for _, child in ipairs(reviewPanel:GetChildren()) do
				if child:IsA("TextButton") and child.Visible then
					names[child.Name] = child.Text
				end
			end
			local where = reviewPanel:FindFirstChild("Where")
			return { shown = reviewGui.Enabled and reviewPanel.Visible, buttons = names, where = where and where.Text or nil }
		end)(),
		rivalCasts = RivalAnimator.casts,
		rivalsSmooth = rivalsSmooth,
		speedAttr = player:GetAttribute("RRSpeed"),
		fov = workspace.CurrentCamera and workspace.CurrentCamera.FieldOfView or nil,
		toast = root and root:FindFirstChild("Toast") and root.Toast.TextTransparency < 0.5 and root.Toast.Text or nil,
		step = root and root:FindFirstChild("Objective") and root.Objective:FindFirstChild("Step") and root.Objective.Step.Visible and root.Objective.Step.Text or nil,
		sparksAttr = player:GetAttribute("RRSparks"),
		streaming = workspace.StreamingEnabled,
		hud = gui ~= nil,
		hudReady = gui ~= nil and gui:GetAttribute("Ready") == true,
		banner = gui and labelText(gui, { "Root", "Banner", "Title" }),
		objective = gui and labelText(gui, { "Root", "Objective", "Text" }),
		lives = gui and labelText(gui, { "Root", "Stats", "Lives" }),
		modalTitle = card and modal.Visible and labelText(card, { "Title" }) or nil,
		lifetime = card and modal.Visible and labelText(card, { "Lifetime" }) or nil,
		revealVisible = root and root:FindFirstChild("ToyReveal") and root.ToyReveal.Visible or false,
		timeoutVisible = root and root:FindFirstChild("Timeout") and root.Timeout.Visible or false,
		standingsRows = root and root:FindFirstChild("Standings") and #root.Standings.List:GetChildren() - 1 or 0,
		phase = remotes:GetAttribute("Phase"),
		level = player:GetAttribute("RRLevel"),
		livesAttr = player:GetAttribute("RRLives"),
		objectiveAttr = player:GetAttribute("RRObjective"),
		toys = player:GetAttribute("RRToys"),
		walkSpeed = humanoid and humanoid.WalkSpeed or nil,
		notes = notes,
		errors = errors,
		fps = elapsed > 0 and math.floor(frames / elapsed + 0.5) or 0,
		deer = deerCount,
		deerAnimated = animated,
		deerSleepingLow = sleepingLow,
		deerAsleep = asleep,
		marker = player.PlayerGui:FindFirstChild("ReindeerRunMarker") and player.PlayerGui.ReindeerRunMarker.Enabled or false,
		viewport = workspace.CurrentCamera and tostring(workspace.CurrentCamera.ViewportSize) or "",
		scale = root and root:FindFirstChildOfClass("UIScale") and root:FindFirstChildOfClass("UIScale").Scale or nil,
	}
end

-- Where everything is on this client's screen, for the layout checks.
local GuiService = game:GetService("GuiService")
local TextChatService = game:GetService("TextChatService")
local UserInputService = game:GetService("UserInputService")

local function rect(object)
	return { x = object.AbsolutePosition.X, y = object.AbsolutePosition.Y, w = object.AbsoluteSize.X, h = object.AbsoluteSize.Y }
end

local function onScreen(object, gui)
	local node = object
	while node and node ~= gui do
		if node:IsA("GuiObject") and not node.Visible then
			return false
		end
		node = node.Parent
	end
	return node == gui
end

local HUD_PANELS = { "Banner", "Track", "Alert", "Stats", "Auto", "HelpButton", "BookButton", "Standings", "Objective", "Modal", "ToyReveal", "Timeout", "Toast", "Lobby", "OpenPresent", "WakeBar", "BigCount" }

local function layout()
	local gui = player.PlayerGui:FindFirstChild("ReindeerRunHud")
	local root = gui and gui:FindFirstChild("Root")
	if not root then
		return { hud = false }
	end
	local scale = root:FindFirstChildOfClass("UIScale").Scale
	local camera = workspace.CurrentCamera
	local topLeft, bottomRight = GuiService:GetGuiInset()
	local out = {
		hud = true,
		viewport = { x = camera.ViewportSize.X, y = camera.ViewportSize.Y },
		inset = { left = topLeft.X, top = topLeft.Y, right = bottomRight.X, bottom = bottomRight.Y },
		touch = UserInputService.TouchEnabled,
		chatNarrowed = gui:GetAttribute("ChatNarrowed"),
		scale = scale,
		root = rect(root),
		panels = {},
		textCount = 0,
		smallestText = nil,
		smallestTextPx = math.huge,
		cutOff = {},
	}
	for _, name in ipairs(HUD_PANELS) do
		local object = root:FindFirstChild(name)
		if object then
			local r = rect(object)
			r.visible = object.Visible and not (object:IsA("TextLabel") and object.TextTransparency > 0.9)
			out.panels[name] = r
		end
	end
	local dock = root:FindFirstChild("Lobby")
	if dock then
		for _, item in ipairs(dock:GetChildren()) do
			if item:IsA("GuiObject") then
				local r = rect(item)
				r.visible = dock.Visible and item.Visible
				out.panels["Lobby." .. item.Name] = r
			end
		end
	end
	local powers = root:FindFirstChild("Stats") and root.Stats:FindFirstChild("Powers")
	if powers then
		for _, item in ipairs(powers:GetChildren()) do
			if item:IsA("TextButton") then
				local r = rect(item)
				r.visible = onScreen(item, gui)
				out.panels[item.Name] = r
			end
		end
	end
	-- rc4 screen: the magic buttons part by part, the AUTO strip, the spark tokens, the
	-- time-out dimming, and a few more things that must be on the screen and clear of others
	do
		local function hex(color)
			return string.format("%02X%02X%02X", math.floor(color.R * 255 + 0.5), math.floor(color.G * 255 + 0.5), math.floor(color.B * 255 + 0.5))
		end
		local function part(item)
			if not item then
				return nil
			end
			local r = rect(item)
			r.visible = onScreen(item, gui)
			return r
		end
		out.power = {}
		for _, item in ipairs(powers and powers:GetChildren() or {}) do
			if item:IsA("TextButton") then
				local resting = item:FindFirstChild("Resting")
				local status = item:FindFirstChild("Status")
				local why = item:FindFirstChild("Why")
				local rim = item:FindFirstChildOfClass("UIStroke")
				out.power[string.sub(item.Name, 7)] = {
					state = item:GetAttribute("State"), why = item:GetAttribute("Why"),
					box = part(item), key = part(item:FindFirstChild("Key")), icon = part(item:FindFirstChild("Icon")),
					caption = part(item:FindFirstChild("Caption")), count = part(resting and resting:FindFirstChild("Count")),
					bar = part(resting and resting:FindFirstChild("Bar")), status = part(status), whyBox = part(why),
					word = status and status:FindFirstChild("Word") and status.Word.Text or "", whyText = why and why.Text or "",
					countText = resting and resting:FindFirstChild("Count") and resting.Count.Text or "",
					iconPx = item:FindFirstChild("Icon") and item.Icon.TextSize * scale or 0,
					color = hex(item.BackgroundColor3), rim = rim and rim.Thickness or 0, rimColor = rim and hex(rim.Color) or "",
					shade = item:FindFirstChild("Shade") ~= nil and item.Shade.Visible, coach = part(item:FindFirstChild("Coach")),
				}
			end
		end
		out.auto = {}
		local strip = root:FindFirstChild("Auto")
		for _, item in ipairs(strip and strip:GetChildren() or {}) do
			if item:IsA("GuiObject") and item.Visible and strip.Visible then
				local r = rect(item)
				r.textPx = (item:IsA("TextButton") or item:IsA("TextLabel")) and item.TextSize * scale or 0
				r.fits = (item:IsA("TextButton") or item:IsA("TextLabel")) and item.TextFits
				out.auto[item.Name] = r
			end
		end
		local sparks = root:FindFirstChild("Stats") and root.Stats:FindFirstChild("Sparks")
		if sparks then
			out.sparks = { visible = onScreen(sparks, gui), left = sparks:GetAttribute("Left"), max = sparks:GetAttribute("Max"), tokens = {} }
			for _, item in ipairs(sparks:GetChildren()) do
				if string.sub(item.Name, 1, 5) == "Spark" then
					local r = rect(item)
					r.bright = item.BackgroundTransparency < 0.1
					table.insert(out.sparks.tokens, r)
				end
			end
		end
		local dimGui = player.PlayerGui:FindFirstChild("ReindeerRunDim")
		local shade = dimGui and dimGui:FindFirstChild("Shade")
		if shade then
			out.dim = rect(shade)
			out.dim.enabled = dimGui.Enabled
			out.dim.ignoreInset = dimGui.IgnoreGuiInset
			out.dim.insets = tostring(dimGui.ScreenInsets)
		end
		for _, name in ipairs({ "ToastBack" }) do
			out.panels[name] = part(root:FindFirstChild(name))
		end
		local again = root:FindFirstChild("RaceAgain", true)
		out.panels.RaceAgain = part(again)
		local trackRow = root:FindFirstChild("Track")
		out.pips = 0
		for _, item in ipairs(trackRow and trackRow:GetChildren() or {}) do
			if item:IsA("TextLabel") then
				out.pips = out.pips + 1
				out.pipPx = math.min(out.pipPx or math.huge, item.AbsoluteSize.X)
			end
		end
		out.backing = {}
		for _, name in ipairs({ "Banner", "Track", "Standings" }) do
			local item = root:FindFirstChild(name)
			out.backing[name] = item and item.BackgroundTransparency or 1
		end
	end
	local modal = root:FindFirstChild("Modal")
	local close = modal and modal.Visible and modal:FindFirstChild("Close", true)
	if close then
		out.panels.ModalClose = rect(close)
		out.panels.ModalClose.visible = true
	end
	-- every piece of text that is showing: how tall in real pixels, and does it fit its box?
	for _, item in ipairs(gui:GetDescendants()) do
		if (item:IsA("TextLabel") or item:IsA("TextButton")) and item.Text ~= "" and item.TextTransparency < 0.9 and onScreen(item, gui) then
			out.textCount = out.textCount + 1
			local px = item.TextSize * scale
			local label = item.Parent.Name .. "." .. item.Name .. ' "' .. string.sub(item.ContentText, 1, 24) .. '"'
			if px < out.smallestTextPx then
				out.smallestTextPx, out.smallestText = px, label
			end
			-- (labels that are meant to shorten a long player name with "..." are not a fault)
			if not item.TextFits and not item:GetAttribute("CanTruncate") and #out.cutOff < 8 then
				table.insert(out.cutOff, label)
			end
		end
	end
	-- Roblox's own chat window and touch controls (they are not ours to move)
	pcall(function()
		local window = TextChatService:FindFirstChildOfClass("ChatWindowConfiguration")
		local bar = TextChatService:FindFirstChildOfClass("ChatInputBarConfiguration")
		out.chat = {
			enabled = window.Enabled,
			x = window.AbsolutePosition.X,
			y = window.AbsolutePosition.Y,
			w = window.AbsoluteSize.X,
			h = window.AbsoluteSize.Y,
			barEnabled = bar and bar.Enabled,
			barX = bar and bar.AbsolutePosition.X,
			barY = bar and bar.AbsolutePosition.Y,
			barW = bar and bar.AbsoluteSize.X,
			barH = bar and bar.AbsoluteSize.Y,
		}
	end)
	local touchGui = player.PlayerGui:FindFirstChild("TouchGui")
	if touchGui then
		out.touchControls = { enabled = touchGui.Enabled, ignoreInset = touchGui.IgnoreGuiInset }
		for _, item in ipairs(touchGui:GetDescendants()) do
			if item:IsA("GuiObject") and (item.Parent.Name == "TouchControlFrame" or item.Parent.Parent.Name == "TouchControlFrame") then
				local r = rect(item)
				r.visible = onScreen(item, touchGui)
				out.touchControls[item.Parent.Name == "TouchControlFrame" and item.Name or (item.Parent.Name .. "." .. item.Name)] = r
			end
		end
	end
	return out
end

-- Pictures for the game's page (tools/studio/photo.luau). The test driver
-- places this client's camera, can hide the screen display and name tags, and
-- can lay the game's title over the view. Everything in view is the real game.
local photoState = { cam = "free" }
local function photoLogo(options)
	local old = player.PlayerGui:FindFirstChild("ReindeerRunPhotoLogo")
	if old then
		old:Destroy()
	end
	if not options then
		return
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "ReindeerRunPhotoLogo"
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 500
	gui.ResetOnSpawn = false
	if options.backdrop then
		local back = Instance.new("Frame")
		back.Size = UDim2.fromScale(1, 1)
		back.BorderSizePixel = 0
		back.BackgroundColor3 = Color3.fromRGB(16, 30, 58)
		back.Parent = gui
	end
	local place = options.place or "top"
	local width = options.width or 0.56
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromScale(width, width * 0.42)
	holder.SizeConstraint = Enum.SizeConstraint.RelativeXX
	if place == "center" then
		holder.AnchorPoint = Vector2.new(0.5, 0.5)
		holder.Position = UDim2.fromScale(0.5, 0.5)
	elseif place == "bottomleft" then
		holder.AnchorPoint = Vector2.new(0, 1)
		holder.Position = UDim2.fromScale(0.03, 0.96)
	elseif place == "topleft" then
		holder.Position = UDim2.fromScale(0.03, 0.04)
	else
		holder.AnchorPoint = Vector2.new(0.5, 0)
		holder.Position = UDim2.fromScale(0.5, 0.03)
	end
	holder.Parent = gui
	local function line(text, y, h, colour, strokeColour, thickness)
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.FredokaOne
		label.Text = text
		label.TextScaled = true
		label.TextColor3 = colour
		label.Position = UDim2.fromScale(0, y)
		label.Size = UDim2.fromScale(1, h)
		local stroke = Instance.new("UIStroke")
		stroke.Color = strokeColour
		stroke.Thickness = thickness
		stroke.Parent = label
		label.Parent = holder
		return label
	end
	local scale = workspace.CurrentCamera.ViewportSize.X / 1920
	if options.stacked then
		line("REINDEER", 0, 0.5, Color3.fromRGB(255, 210, 80), Color3.fromRGB(150, 24, 30), 9 * scale)
		line("RUN", 0.46, 0.54, Color3.fromRGB(255, 255, 255), Color3.fromRGB(150, 24, 30), 9 * scale)
	else
		line("REINDEER RUN", 0, 0.62, Color3.fromRGB(255, 210, 80), Color3.fromRGB(150, 24, 30), 8 * scale)
		if options.tagline ~= false then
			line(options.tagline or "Grab a present. Outrun the reindeer!", 0.64, 0.26, Color3.fromRGB(255, 255, 255), Color3.fromRGB(16, 30, 58), 5 * scale)
		end
	end
	gui.Parent = player.PlayerGui
end

local function photoCamera()
	local camera = workspace.CurrentCamera
	local state = photoState
	if state.cam == "fixed" and state.eye and state.target then
		camera.CameraType = Enum.CameraType.Scriptable
		camera.FieldOfView = state.fov or 55
		camera.CFrame = CFrame.lookAt(state.eye, state.target)
	elseif state.cam == "chase" then
		local root = nil
		if type(state.who) == "string" then
			-- an AI racer: follow its figure
			for _, model in ipairs(CollectionService:GetTagged("ReindeerRunRival")) do
				if model.Name == "Rival_" .. state.who and model:IsDescendantOf(workspace) then
					root = model:FindFirstChild("Root")
				end
			end
		else
			local subject = state.who and Players:GetPlayerByUserId(state.who) or player
			root = subject and subject.Character and subject.Character:FindFirstChild("HumanoidRootPart")
		end
		if not root then
			return
		end
		-- the reindeer nearest to that player
		local deerAt, best = nil, 260
		for _, model in ipairs(CollectionService:GetTagged("ReindeerRunDeer")) do
			local part = model:FindFirstChild("Root")
			if part and model:GetAttribute("Mode") ~= "friendly" then
				local d = (part.Position - root.Position).Magnitude
				if d < best then
					deerAt, best = part.Position, d
				end
			end
		end
		local away = deerAt and Vector3.new(root.Position.X - deerAt.X, 0, root.Position.Z - deerAt.Z) or root.CFrame.LookVector
		if away.Magnitude < 0.5 then
			away = root.CFrame.LookVector
		end
		away = away.Unit
		local right = Vector3.new(-away.Z, 0, away.X)
		local eye = root.Position + away * (state.back or 15) + right * (state.side or 7) + Vector3.new(0, state.up or 4, 0)
		local focus = deerAt and root.Position:Lerp(deerAt, state.lean or 0.35) or root.Position
		local wanted = CFrame.lookAt(eye, focus + Vector3.new(0, 2, 0))
		camera.CameraType = Enum.CameraType.Scriptable
		camera.FieldOfView = state.fov or 55
		camera.CFrame = state.last and state.last:Lerp(wanted, 0.2) or wanted
		state.last = camera.CFrame
	end
end
RunService:BindToRenderStep("ReindeerRunPhoto", Enum.RenderPriority.Camera.Value + 5, photoCamera)

local function photo(data)
	local function vec(t)
		return t and Vector3.new(t.x, t.y, t.z) or nil
	end
	if data.cam then
		photoState = { cam = data.cam, eye = vec(data.eye), target = vec(data.target), fov = data.fov, who = data.who, back = data.back, side = data.side, up = data.up, lean = data.lean }
		if data.cam == "free" then
			local camera = workspace.CurrentCamera
			camera.CameraType = Enum.CameraType.Custom
			camera.FieldOfView = 70
		end
	end
	if data.hud ~= nil then
		local gui = player.PlayerGui:FindFirstChild("ReindeerRunHud")
		if gui then
			gui.Enabled = data.hud
		end
		pcall(function()
			local starterGui = game:GetService("StarterGui")
			starterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, data.hud)
			if data.hud then
				-- The game keeps Roblox's own player list off (its race table is in that
				-- corner); switching everything back on must not bring it back in pictures.
				starterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
			end
		end)
	end
	if data.tags ~= nil then
		for _, other in ipairs(Players:GetPlayers()) do
			local tag = other.Character and other.Character:FindFirstChild("ReindeerRunTag", true)
			if tag then
				tag.Enabled = data.tags
			end
		end
	end
	if data.logo ~= nil then
		photoLogo(data.logo ~= false and data.logo or nil)
	end
end

-- AI racers' figures (rc4 look). Make a figure show one of its acts on THIS screen
-- only: nothing is sent to the server and nothing in the race changes. The figure's
-- attributes are set here as the server would set them (or, for a walk and a run,
-- its Root is led round a small circle); the returned function puts it all back.
local function stageAct(model, act)
	local rig = RivalAnimator.rigs[model]
	local mode = model:GetAttribute("Mode")
	if act == "carry" or act == "sit" then
		model:SetAttribute("Mode", act == "sit" and "frozen" or "carry")
		return function()
			model:SetAttribute("Mode", mode)
		end
	elseif act == "cast" or act == "joy" then
		local name = act == "cast" and "Cast" or "Joy"
		local old = model:GetAttribute(name) or 0
		model:SetAttribute(name, old + 1)
		return function()
			model:SetAttribute(name, old)
		end
	elseif act == "stumble" then
		model:SetAttribute("Caught", (rig and rig.caught or 0) + 1)
		return function()
			model:SetAttribute("Caught", nil)
		end
	elseif act == "win" or act == "cheer" then
		model:SetAttribute("Mode", "cheer")
		model:SetAttribute("Place", act == "win" and 1 or 2)
		return function()
			model:SetAttribute("Mode", mode)
			model:SetAttribute("Place", nil)
		end
	elseif act == "clap" then
		model:SetAttribute("Applaud", true)
		return function()
			model:SetAttribute("Applaud", nil)
		end
	elseif act == "walk" or act == "run" then
		local root = model:FindFirstChild("Root")
		if not root then
			return function() end
		end
		local home = root.CFrame
		local speed = act == "run" and 14 or 5
		local connection = RunService.Heartbeat:Connect(function(dt)
			root.CFrame = root.CFrame * CFrame.new(0, 0, -speed * dt) * CFrame.Angles(0, speed / 7 * dt, 0)
		end)
		return function()
			connection:Disconnect()
			root.CFrame = home
		end
	end
	return function() end
end

-- Watch one figure for a while: which acts it showed, and how far its limbs and body moved.
local function watchFigure(model, seconds)
	local rig = RivalAnimator.rigs[model]
	local torso, root = model:FindFirstChild("Torso"), model:FindFirstChild("Root")
	local seen = {}
	local low, high = {}, {}
	local function note(key, value)
		low[key] = math.min(low[key] or value, value)
		high[key] = math.max(high[key] or value, value)
	end
	local turned, lastYaw = 0, nil
	local started = os.clock()
	while os.clock() - started < seconds and rig and torso and root and model.Parent do
		seen[rig.act] = true
		if rig.castLeft > 0 then
			seen.cast = true
		end
		for _, name in ipairs({ "ArmL", "ArmR", "LegL", "LegR" }) do
			local joint = torso:FindFirstChild(name)
			if joint then
				-- where the limb points: 0 straight down, half a turn straight up
				-- (forwards is positive), and how far it is held out sideways
				local down = joint.Transform:VectorToWorldSpace(Vector3.new(0, -1, 0))
				note(name, math.atan2(-down.Z, -down.Y))
				note(name .. "Out", math.asin(math.clamp(down.X, -1, 1)))
			end
		end
		note("height", torso.Position.Y - root.Position.Y)
		local pitch, yaw = torso.CFrame:ToOrientation()
		note("pitch", pitch)
		if lastYaw then
			turned = turned + math.abs((yaw - lastYaw + math.pi) % (2 * math.pi) - math.pi)
		end
		lastYaw = yaw
		RunService.RenderStepped:Wait()
	end
	local out = { seen = seen, turned = turned, tier = rig and rig.tier }
	for key, value in pairs(low) do
		out[key .. "Low"] = value
		out[key .. "High"] = high[key]
		out[key .. "Span"] = high[key] - value
	end
	return out
end

-- data.acts: a list of acts to stage one after another on the figures here, each
-- watched for data.seconds; or data.hold: { [figure's key] = act } all at once, held
-- for data.seconds (for the pictures).
local function rivalShow(data)
	local figures = {}
	for _, model in ipairs(CollectionService:GetTagged("ReindeerRunRival")) do
		if model:IsDescendantOf(workspace) and RivalAnimator.rigs[model] then
			table.insert(figures, model)
		end
	end
	table.sort(figures, function(a, b)
		return a.Name < b.Name
	end)
	local out = { figures = #figures, acts = {} }
	if #figures == 0 then
		return out
	end
	if type(data.hold) == "table" then
		local undo = {}
		for _, model in ipairs(figures) do
			local act = data.hold[string.sub(model.Name, 7)]
			if act then
				table.insert(undo, stageAct(model, act))
				out.acts[act] = true
			end
		end
		task.delay(data.seconds or 6, function()
			for _, back in ipairs(undo) do
				back()
			end
		end)
		return out
	end
	for index, act in ipairs(data.acts or {}) do
		local model = figures[(index - 1) % #figures + 1]
		local back = stageAct(model, act)
		task.wait(0.25) -- (a moment for the pose to be taken up)
		local ok, seen = pcall(watchFigure, model, data.seconds or 1.2)
		back()
		task.wait(0.35)
		out.acts[act] = ok and seen or { seen = {}, err = tostring(seen) }
		if type(out.acts[act]) == "table" then
			out.acts[act].who = model.Name
		end
	end
	return out
end

remote.OnClientEvent:Connect(function(command, data)
	if command == "rivalShow" then
		task.spawn(function()
			local ok, result = pcall(rivalShow, data)
			remote:FireServer("rivalShow", { id = data.id, ok = ok, data = ok and result or tostring(result) })
		end)
	elseif command == "prompt" then
		local prompt = findPrompt(data)
		local wasShown = false
		if prompt then
			-- like an exploiter would: force the prompt on, then press it
			if not prompt.Enabled then
				prompt.Enabled = true
			end
			local deadline = os.clock() + 1.5
			while not shown[prompt] and os.clock() < deadline do
				lookAt(prompt)
				task.wait(0.1)
			end
			wasShown = shown[prompt] == true
			prompt:InputHoldBegin()
			task.wait(0.05)
			prompt:InputHoldEnd()
		end
		remote:FireServer("prompted", { id = data.id, found = prompt ~= nil, shown = wasShown })
	elseif command == "power" then
		-- press a power button the way the screen does: through the game's own remote
		local gui = player.PlayerGui:FindFirstChild("ReindeerRunHud")
		local button = gui and gui:FindFirstChild("Power_" .. tostring(data.name), true)
		local pressEvent = remotes:FindFirstChild("Press")
		local before = button and button:GetAttribute("State")
		if pressEvent then
			pressEvent:FireServer(data.name)
		end
		task.wait(0.5)
		local cover = button and button:FindFirstChild("Resting")
		local caption = button and button:FindFirstChild("Caption")
		local count = cover and cover:FindFirstChild("Count")
		local hudRoot = gui and gui:FindFirstChild("Root")
		local toastLabel = hudRoot and hudRoot:FindFirstChild("Toast")
		remote:FireServer("power", {
			id = data.id,
			sent = pressEvent ~= nil,
			button = button ~= nil,
			resting = cover ~= nil and cover.Visible,
			before = before,
			state = button and button:GetAttribute("State"),
			caption = caption and caption.Text,
			count = count and count.Text, -- the seconds left, as the resting button shows them
			why = button and button:GetAttribute("Why"), -- rc4 screen: why it cannot be used, and the words on the button
			whyText = button and button:FindFirstChild("Why") and button.Why.Visible and button.Why.Text or nil,
			uses = button and button:GetAttribute("Uses"),
			toast = toastLabel and toastLabel.TextTransparency < 0.5 and toastLabel.Text or nil, -- the short message on the screen just then
		})
	elseif command == "press" then
		-- press one of the screen's two big buttons, the way a tap or the key does
		local gui = player.PlayerGui:FindFirstChild("ReindeerRunHud")
		local root = gui and gui:FindFirstChild("Root")
		local button = nil
		if data.what == "Open" then
			button = root and root:FindFirstChild("OpenPresent")
		elseif data.what == "Ready" then
			button = root and root:FindFirstChild("Lobby") and root.Lobby:FindFirstChild("ReadyButton")
		elseif data.what == "RaceAgain" then
			button = root and root:FindFirstChild("RaceAgain", true)
		end
		local visible = button ~= nil and onScreen(button, gui)
		local label = button and button:FindFirstChild("Label")
		local said = label and label.Text or (button and button:IsA("TextButton") and button.Text) or nil
		local event = gui and gui:FindFirstChild("OpenPanel")
		if data.forge then
			-- like an exploiter would: straight at the remote, whatever the screen shows
			local pressEvent = remotes:FindFirstChild("Press")
			if pressEvent then
				pressEvent:FireServer(data.what)
			end
		elseif event and visible then
			if data.what == "RaceAgain" then
				gui:SetAttribute("ResultsReady", true)
			end
			event:Fire(data.what == "Open" and "open" or "ready")
		end
		task.wait(0.3)
		remote:FireServer("pressed", { id = data.id, visible = visible, label = said })
	elseif command == "motion" then
		-- how the character moved over the last `seconds`: the ground covered, and its
		-- speed over each tenth of a second (fastest, time above `above`, time standing)
		local from = os.clock() - (data.seconds or 2)
		local above = data.above or math.huge
		local covered, fastFor, stalled, peak, steps = 0, 0, 0, 0, 0
		local fastCovered, peakVelocity, walkSpeedMax, peakFrame = 0, 0, 0, 0 -- rc4 screen
		local first, last = nil, nil
		local j = 1
		for i = 2, #motion do
			local a, b = motion[i - 1], motion[i]
			if b[1] >= from then
				first = first or a[1]
				last = b[1]
				steps = steps + 1
				covered = covered + math.sqrt((b[2] - a[2]) ^ 2 + (b[3] - a[3]) ^ 2)
				-- rc4 screen: the fastest the physics engine had the character, the highest walk
				-- speed it was given, and the fastest single step (one frame: a noisy reading)
				peakVelocity = math.max(peakVelocity, b[4] or 0)
				walkSpeedMax = math.max(walkSpeedMax, b[5] or 0)
				if b[1] - a[1] > 0.004 then
					peakFrame = math.max(peakFrame, math.sqrt((b[2] - a[2]) ^ 2 + (b[3] - a[3]) ^ 2) / (b[1] - a[1]))
				end
				while motion[j + 1][1] <= b[1] - 0.1 do
					j = j + 1
				end
				local span = b[1] - motion[j][1]
				if span > 0.03 then
					local v = math.sqrt((b[2] - motion[j][2]) ^ 2 + (b[3] - motion[j][3]) ^ 2) / span
					peak = math.max(peak, v)
					if v > above then
						fastFor = fastFor + (b[1] - a[1])
						fastCovered = fastCovered + math.sqrt((b[2] - a[2]) ^ 2 + (b[3] - a[3]) ^ 2) -- rc4 screen
					end
					if v < 2 then
						stalled = stalled + (b[1] - a[1])
					end
				end
			end
		end
		local span = first and (last - first) or 0
		remote:FireServer("motion", { id = data.id, seconds = span, covered = covered, mean = span > 0 and covered / span or 0, peak = peak, fast = fastFor, stalled = stalled, steps = steps, fastCovered = fastCovered, peakVelocity = peakVelocity, walkSpeedMax = walkSpeedMax, peakFrame = peakFrame })
	elseif command == "snapshot" then
		frames, elapsed = 0, 0
		task.wait(0.5)
		local ok, result = pcall(snapshot)
		remote:FireServer("snapshot", { id = data.id, ok = ok, data = ok and result or tostring(result) })
	elseif command == "sounds" then
		-- do the built-in sound files really load on this client?
		local Sfx = require(script.Parent.Parent:WaitForChild("Sfx"))
		local sounds, total, missing = {}, 0, {}
		for name, id in pairs(Sfx.SOUNDS) do
			local sound = Instance.new("Sound")
			sound.SoundId = id
			sound.Volume = 0
			sound.Parent = game:GetService("SoundService")
			sounds[name] = sound
			total = total + 1
		end
		local deadline = os.clock() + 5
		repeat
			task.wait(0.2)
			missing = {}
			for name, sound in pairs(sounds) do
				if not (sound.IsLoaded and sound.TimeLength > 0) then
					table.insert(missing, name)
				end
			end
		until #missing == 0 or os.clock() > deadline
		for _, sound in pairs(sounds) do
			sound:Destroy()
		end
		remote:FireServer("sounds", { id = data.id, total = total, missing = missing })
	elseif command == "resources" then
		-- what this client is holding on to, for the several-races-in-a-row test
		local world = #workspace:GetDescendants()
		for _, other in ipairs(Players:GetPlayers()) do
			if other.Character then
				world = world - #other.Character:GetDescendants() - 1
			end
		end
		local totalMb = 0
		pcall(function()
			totalMb = game:GetService("Stats"):GetTotalMemoryUsageMb()
		end)
		-- rc4: the same memory by kind, as Roblox counts it, so that what the game's own objects
		-- use (instances, scripts, signals, screens) can be told from what the engine keeps for
		-- drawing and sound (which it fills as a player sees more of the world, and keeps)
		local tags, own = {}, 0
		pcall(function()
			local stats = game:GetService("Stats")
			for _, tag in ipairs(Enum.DeveloperMemoryTag:GetEnumItems()) do
				local mb = stats:GetMemoryUsageMbForTag(tag)
				tags[tag.Name] = math.floor(mb * 10 + 0.5) / 10
				if tag.Name == "Instances" or tag.Name == "LuaHeap" or tag.Name == "Script" or tag.Name == "Signals" or tag.Name == "Gui" then
					own = own + mb
				end
			end
		end)
		local result = {
			world = world,
			gui = #player.PlayerGui:GetDescendants(),
			luaKb = gcinfo(),
			totalMb = totalMb,
			tags = tags,
			ownMb = math.floor(own * 10 + 0.5) / 10,
			fps = elapsed > 0 and math.floor(frames / elapsed + 0.5) or 0,
		}
		frames, elapsed = 0, 0
		remote:FireServer("resources", { id = data.id, data = result })
	elseif command == "layout" then
		local ok, result = pcall(layout)
		remote:FireServer("layout", { id = data.id, ok = ok, data = ok and result or tostring(result) })
	elseif command == "review" then
		-- press a button of the owner's review panel: the same message the panel sends
		local reviewRemote = ReplicatedStorage:FindFirstChild("ReindeerRunReview")
		if reviewRemote then
			reviewRemote:FireServer(data.word, data.number)
		end
		task.wait(0.35)
		remote:FireServer("review", { id = data.id, sent = reviewRemote ~= nil })
	elseif command == "chat" then
		-- open or close Roblox's chat window, as tapping the chat button would
		local ok = pcall(function()
			game:GetService("StarterGui"):SetCore("ChatActive", data.open == true)
		end)
		task.wait(0.6)
		remote:FireServer("chat", { id = data.id, ok = ok })
	elseif command == "screen" then
		-- ask the HUD to lay itself out for another screen size (nil = the real one)
		local gui = player.PlayerGui:FindFirstChild("ReindeerRunHud")
		if gui then
			gui:SetAttribute("PretendScreen", data.w and Vector3.new(data.w, data.h, data.top or 0) or nil)
		end
		remote:FireServer("screen", { id = data.id, found = gui ~= nil })
	elseif command == "levels" then
		-- rc4 screen: ask the HUD to draw its row of level numbers for another number of levels (nil = the real one)
		local gui = player.PlayerGui:FindFirstChild("ReindeerRunHud")
		if gui then
			gui:SetAttribute("PretendLevels", data.n)
		end
		task.wait(0.3)
		remote:FireServer("levels", { id = data.id, found = gui ~= nil })
	elseif command == "photo" then
		local ok, err = pcall(photo, data)
		remote:FireServer("photo", { id = data.id, ok = ok, err = not ok and tostring(err) or nil })
	elseif command == "panel" then
		local gui = player.PlayerGui:FindFirstChild("ReindeerRunHud")
		local event = gui and gui:FindFirstChild("OpenPanel")
		if event then
			event:Fire(data.name)
		end
		remote:FireServer("panel", { id = data.id, found = event ~= nil })
	end
end)
remote:FireServer("ready", {})
