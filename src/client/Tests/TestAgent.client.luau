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
	return {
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
