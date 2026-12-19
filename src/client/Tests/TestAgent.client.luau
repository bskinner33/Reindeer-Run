--[[
	Reindeer Run - automated-test helper (client side).

	Not in the file built for playing and publishing at all. In the test build
	it does nothing in normal play: it exits immediately unless the server was
	started by tools/studio_test.py. In a test session it lets the server-side
	test driver press ProximityPrompts as this player and ask what this client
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
	local animated, deerCount, sleepingLow = 0, 0, 0
	for _, model in ipairs(CollectionService:GetTagged("ReindeerRunDeer")) do
		deerCount = deerCount + 1
		local root = model:FindFirstChild("Root")
		local body = model:FindFirstChild("Body")
		local joint = root and root:FindFirstChild("BodyJoint")
		if joint and joint.Transform ~= CFrame.new() then
			animated = animated + 1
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
	local presentsShown = 0
	for _, prompt in ipairs(CollectionService:GetTagged("ReindeerRunPrompt")) do
		if prompt:GetAttribute("Kind") == "Gift" and prompt:GetAttribute("Level") == player:GetAttribute("RRLevel") and prompt.Parent and prompt.Parent.Transparency < 0.5 then
			presentsShown = presentsShown + 1
		end
	end
	local spot = workspace:FindFirstChild("ReindeerRunMarkerSpot")
	local trail = spot and spot:FindFirstChild("ReindeerRunTrail")
	return {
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
		presentsShown = presentsShown,
		trail = trail ~= nil and trail.Enabled or false,
		roundId = remotes:GetAttribute("RoundId"),
		deadline = remotes:GetAttribute("Deadline"),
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

local HUD_PANELS = { "Banner", "Track", "Alert", "Stats", "HelpButton", "BookButton", "Standings", "Objective", "Modal", "ToyReveal", "Timeout", "Toast" }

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

remote.OnClientEvent:Connect(function(command, data)
	if command == "prompt" then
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
		local usePower = remotes:FindFirstChild("UsePower")
		if usePower then
			usePower:FireServer(data.name)
		end
		task.wait(0.5)
		local cover = button and button:FindFirstChild("Resting")
		remote:FireServer("power", { id = data.id, sent = usePower ~= nil, button = button ~= nil, resting = cover ~= nil and cover.Visible })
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
		local result = {
			world = world,
			gui = #player.PlayerGui:GetDescendants(),
			luaKb = gcinfo(),
			totalMb = totalMb,
			fps = elapsed > 0 and math.floor(frames / elapsed + 0.5) or 0,
		}
		frames, elapsed = 0, 0
		remote:FireServer("resources", { id = data.id, data = result })
	elseif command == "layout" then
		local ok, result = pcall(layout)
		remote:FireServer("layout", { id = data.id, ok = ok, data = ok and result or tostring(result) })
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
