-- Run by `python tools/studio_test.py release` inside Roblox Studio, against the
-- file that is meant to be PLAYED AND PUBLISHED (build/ReindeerRun.rbxlx).
--
-- 1. Looks through that file: it must contain no automated-test code at all.
-- 2. Starts a real session (one server + two clients) from it. Because the file
--    has no test code, two small checker scripts are added to the copy held in
--    memory for this session only (they are never written to the file). They
--    confirm the game plays normally, that no test remote exists, that the
--    only message the server listens to from a player's machine is "I pressed
--    this button" (one word: a power, Open or Ready), that nobody is put into
--    a race before pressing READY TO RACE, and that the things a cheating
--    client could try from its own machine do nothing.
--
-- Limit: this still runs inside Studio on one PC. It proves what is in the file
-- and how the file behaves; it is not a test on Roblox's own servers.
local HttpService = game:GetService("HttpService")
local StudioTestService = game:GetService("StudioTestService")

local lines, passed, failed = {}, 0, 0
local function check(name, condition, detail)
	if condition then
		passed = passed + 1
		table.insert(lines, "PASS  " .. name)
	else
		failed = failed + 1
		table.insert(lines, "FAIL  " .. name .. (detail and ("  [" .. tostring(detail) .. "]") or ""))
	end
end
local function finish()
	for _, line in ipairs(lines) do
		print("RR_LINE " .. line)
	end
	print("RR_RESULT " .. HttpService:JSONEncode({ passed = passed, failed = failed }))
end

-- 1. What is in the file ---------------------------------------------------------
local ROOTS = { "Workspace", "Lighting", "ReplicatedFirst", "ReplicatedStorage", "ServerScriptService", "ServerStorage", "StarterGui", "StarterPack", "StarterPlayer" }
local TEST_NAMES = { Review = true, ReviewTools = true, ReviewPanel = true, ReindeerRunReview = true, Tests = true, TestAgent = true, TestWatchdog = true, TestGate = true, Hooks = true, PlaySession = true, TestKit = true, TestRunner = true, TestRemote = true }
local TEST_WORDS = { "ReindeerRunReview", "TestRemote", "StudioTestService", "GetTestArgs", "reindeerRunTest", "OnServerInvoke", "InputHoldBegin" }
-- Things a children's game with no shop, no adverts and no server-hopping has no use for.
local UNWANTED_WORDS = { "TeleportService", "MemoryStoreService", "MarketplaceService", "PromptPurchase", "PromptProductPurchase", "PromptGamePassPurchase", "AdService", "TextBox", "RequestAsync", "PostAsync", "MessagingService" }
local scripts, badNames, badWords, remotesInFile = 0, {}, {}, {}
local unwanted = {}
local listeners = {}
local discards = 0
local DISCARD_LINE = "notifyEvent%.OnServerEvent:Connect%(function%(%) end%)"
for _, rootName in ipairs(ROOTS) do
	for _, item in ipairs(game:GetService(rootName):GetDescendants()) do
		if TEST_NAMES[item.Name] or (item:IsA("LuaSourceContainer") and string.find(item.Name, "Spec$")) then
			table.insert(badNames, item:GetFullName())
		end
		if item:IsA("LuaSourceContainer") then
			scripts = scripts + 1
			for _, word in ipairs(TEST_WORDS) do
				if string.find(item.Source, word, 1, true) then
					table.insert(badWords, item.Name .. ":" .. word)
				end
			end
			for _, word in ipairs(UNWANTED_WORDS) do
				if string.find(item.Source, word, 1, true) then
					table.insert(unwanted, item.Name .. ":" .. word)
				end
			end
			-- the one line that throws away, unread, whatever is sent up the
			-- server-to-client channel does not count as listening
			local reading = string.gsub(item.Source, DISCARD_LINE, "")
			if reading ~= item.Source then
				discards = discards + 1
			end
			local _, count = string.gsub(reading, "OnServerEvent", "")
			for _ = 1, count do
				table.insert(listeners, item.Name)
			end
		end
		if item:IsA("RemoteEvent") or item:IsA("RemoteFunction") or item:IsA("UnreliableRemoteEvent") then
			table.insert(remotesInFile, item:GetFullName())
		end
	end
end
check(string.format("file: the game is in it (%d scripts)", scripts), scripts >= 10, scripts)
check("file: nothing named like test code (no Tests folder, test agent, watchdog, hooks or specs)", #badNames == 0, table.concat(badNames, ", "))
check("file: no script mentions a test remote, Studio's test service, a remote function handler or scripted prompt presses", #badWords == 0, table.concat(badWords, ", "))
check("file: the server reads what players' machines send in exactly one place (the screen's buttons, in Main); the other channel discards everything unread", #listeners == 1 and listeners[1] == "Main" and discards == 1, table.concat(listeners, ", ") .. " / discards " .. discards)
check("file: no remotes are stored in the file", #remotesInFile == 0, table.concat(remotesInFile, ", "))
local okConfig, Config = pcall(function()
	return require(game:GetService("ReplicatedStorage").ReindeerRun.Config)
end)
check("file: Toy Book saving is switched off in Config", okConfig and Config.SAVE_LIFETIME_STATS == false, okConfig and tostring(Config.SAVE_LIFETIME_STATS) or Config)
check("file: the race is the approved nine levels, Comet's first and Beacon's last", okConfig and #Config.LEVELS == 9 and Config.LEVELS[1].name == "Comet" and Config.LEVELS[9].name == "Beacon" and Config.LEVELS[9].boss == true, okConfig and #Config.LEVELS)
check("file: no shop, adverts, typed text, web requests, or moving players between servers (none of those services is mentioned in any script)", #unwanted == 0, table.concat(unwanted, ", "))
check("file: this is a release build of version 1.0", okConfig and string.sub(tostring(Config.VERSION), 1, 3) == "1.0", okConfig and tostring(Config.VERSION))
do
	local shown = {}
	if okConfig then
		for _, level in ipairs(Config.LEVELS) do
			table.insert(shown, level.name .. " " .. level.place .. " " .. level.blurb)
		end
		for _, toy in ipairs(Config.TOYS) do
			table.insert(shown, toy.name)
		end
	end
	local all = string.lower(table.concat(shown, " | "))
	check("file: no level or toy is named after the protected red-nosed reindeer", okConfig and string.find(all, "rudolph", 1, true) == nil and string.find(all, "red-nose", 1, true) == nil and string.find(all, "red nose", 1, true) == nil)
end
do
	local w = workspace
	local okStream, detail = pcall(function()
		return string.format("%s min %d target %d %s %s", tostring(w.StreamingEnabled), w.StreamingMinRadius, w.StreamingTargetRadius, w.StreamingIntegrityMode.Name, w.StreamOutBehavior.Name)
	end)
	check("file: instance streaming is on with the intended settings (min 96, target 288, pause outside the loaded area, drop things only when memory is low)", okStream and detail == "true min 96 target 288 PauseOutsideLoadedArea LowMemory", detail)
end
check("file: the loading screen is in ReplicatedFirst", game:GetService("ReplicatedFirst"):FindFirstChild("Loading", true) ~= nil)

-- 2. How it behaves ------------------------------------------------------------------
local SERVER_CHECKER = [==[
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LogService = game:GetService("LogService")
local StudioTestService = game:GetService("StudioTestService")

local lines, passed, failed, finished = {}, 0, 0, false
local function check(name, condition, detail)
	if condition then
		passed = passed + 1
		table.insert(lines, "PASS  " .. name)
	else
		failed = failed + 1
		table.insert(lines, "FAIL  " .. name .. (detail and ("  [" .. tostring(detail) .. "]") or ""))
	end
	return condition
end
local function info(message)
	table.insert(lines, "INFO  " .. message)
end
local function finish()
	if not finished then
		finished = true
		StudioTestService:EndTest({ passed = passed, failed = failed, lines = lines })
	end
end
local function waitFor(predicate, timeout)
	local deadline = os.clock() + timeout
	while os.clock() < deadline do
		local value = predicate()
		if value then
			return value
		end
		task.wait(0.2)
	end
	return predicate()
end

local problems = {}
local function record(message, messageType)
	if messageType == Enum.MessageType.MessageError or messageType == Enum.MessageType.MessageWarning then
		table.insert(problems, string.sub(message, 1, 200))
	end
end
for _, entry in ipairs(LogService:GetLogHistory()) do
	record(entry.message, entry.messageType)
end
LogService.MessageOut:Connect(record)

local report = Instance.new("RemoteEvent")
report.Name = "ReleaseCheckReport"
report.Parent = ReplicatedStorage
local replies = {}
report.OnServerEvent:Connect(function(player, data)
	replies[player] = type(data) == "table" and data or {}
end)

task.delay(210, function()
	check("the check finished in time", false)
	finish()
end)

local function remoteList()
	local found = {}
	for _, root in ipairs({ ReplicatedStorage, workspace, game:GetService("ReplicatedFirst"), game:GetService("StarterGui"), game:GetService("StarterPlayer"), game:GetService("Lighting") }) do
		for _, item in ipairs(root:GetDescendants()) do
			if (item:IsA("RemoteEvent") or item:IsA("RemoteFunction") or item:IsA("UnreliableRemoteEvent")) and item ~= report then
				table.insert(found, item:GetFullName())
			end
		end
	end
	table.sort(found)
	return table.concat(found, ", ")
end

local remotes = ReplicatedStorage:WaitForChild("ReindeerRunRemotes", 40)
if not check("game: the server script started", remotes ~= nil) then
	finish()
	return
end
check("server: test mode is off", remotes:GetAttribute("TestMode") == false, remotes:GetAttribute("TestMode"))
check("server: Toy Book saving is off", remotes:GetAttribute("Saving") == false, remotes:GetAttribute("Saving"))
local expected = "ReplicatedStorage.ReindeerRunRemotes.Notify, ReplicatedStorage.ReindeerRunRemotes.Press"
check("server: the game's only remotes are the one-way message event and the button press; there is no test remote", remoteList() == expected, remoteList())

waitFor(function()
	return #Players:GetPlayers() >= 2
end, 90)
local players = Players:GetPlayers()
if not check("session: two clients joined", #players >= 2, #players) then
	finish()
	return
end
local a, b = players[1], players[2]
-- Santa's Race Headquarters: nobody has pressed anything yet
waitFor(function()
	return remotes:GetAttribute("Phase") == "Lobby" and a.Character ~= nil and b.Character ~= nil
end, 30)
task.wait(8)
check("game: nobody is put into a race before pressing READY TO RACE (no countdown and no race start by themselves)", remotes:GetAttribute("Phase") == "Lobby" and remotes:GetAttribute("Lobby") == true and a:GetAttribute("RRRacing") ~= true and b:GetAttribute("RRRacing") ~= true and (remotes:GetAttribute("RoundId") or 0) == 0, remotes:GetAttribute("Phase"))
check("game: the screens are told who is here: two people, none of them ready", remotes:GetAttribute("PeopleHere") == 2 and remotes:GetAttribute("PeopleReady") == 0, tostring(remotes:GetAttribute("PeopleReady")) .. " of " .. tostring(remotes:GetAttribute("PeopleHere")))
-- both press READY TO RACE (each client's checker asks its own screen to do what the button does)
report:FireAllClients("ready")
local askedAt = os.clock()
waitFor(function()
	return remotes:GetAttribute("Phase") == "Racing"
end, 45)
local startedAfter = os.clock() - askedAt
task.wait(1.5)
check(string.format("game: a normal race starts %.0f seconds after both pressed READY TO RACE, with no test code involved", startedAfter), remotes:GetAttribute("Phase") == "Racing" and remotes:GetAttribute("Practice") == false and startedAfter < 20, remotes:GetAttribute("Phase"))
do
	local okRivals, rivals = pcall(function()
		return game:GetService("HttpService"):JSONDecode(remotes:GetAttribute("Rivals") or "[]")
	end)
	check("game: the four places the two people leave are taken by AI racers", remotes:GetAttribute("RivalsOn") == true and okRivals and type(rivals) == "table" and #rivals == 4, okRivals and type(rivals) == "table" and #rivals or tostring(rivals))
end
check("game: both players race from separate places on the start line with equal stats", a:GetAttribute("RRRacing") == true and b:GetAttribute("RRRacing") == true and a:GetAttribute("RRSlot") ~= b:GetAttribute("RRSlot") and (a:GetAttribute("RRPowers") or "") == "" and (b:GetAttribute("RRPowers") or "") == "" and a:GetAttribute("RRLives") == 3 and b:GetAttribute("RRLives") == 3)
local function walkSpeed(player)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	return humanoid and humanoid.WalkSpeed or -1
end
local speedBefore = { [a] = walkSpeed(a), [b] = walkSpeed(b) }
check("game: both players move at the same speed", speedBefore[a] == speedBefore[b] and speedBefore[a] > 0, speedBefore[a])

-- the clients now try what a cheating client could try from its own machine
waitFor(function()
	return replies[a] ~= nil and replies[b] ~= nil
end, 60)
task.wait(2)
for _, player in ipairs({ a, b }) do
	local reply = replies[player]
	if check("client " .. player.Name .. ": reported back", reply ~= nil) then
		check("client " .. player.Name .. ": the game's screen is running", reply.hud == true)
		check("client " .. player.Name .. ": has no test agent script and can see no test remote", reply.agent == false and reply.testRemote == false, tostring(reply.agent) .. "/" .. tostring(reply.testRemote))
		check("client " .. player.Name .. ": no script errors", #(reply.errors or { "?" }) == 0, table.concat(reply.errors or {}, " | "))
		check("client " .. player.Name .. ": the READY TO RACE button was on the screen at headquarters and was pressed there", reply.readyShown == true and reply.readyPressed == true, tostring(reply.readyShown) .. "/" .. tostring(reply.readyPressed))
		info(string.format("client %s pressed %d far-away prompts from a script and sent %d made-up button presses (powers it does not have, Open, Ready, rubbish); the server answered %d of them with a refusal", player.Name, reply.pressed or -1, reply.powerAsks or -1, reply.denied or 0))
	end
	check("abuse: " .. player.Name .. " fired the message event at the server, faked their level and powers, pressed every prompt from afar, pressed power buttons they do not have and asked to open a present they do not hold: nothing changed on the server",
		player:GetAttribute("RRLevel") == 1 and player:GetAttribute("RRCompleted") == 0 and player:GetAttribute("RRCarry") == "None" and (player:GetAttribute("RRPowers") or "") == "" and (player:GetAttribute("RRResting") or "") == "" and walkSpeed(player) == speedBefore[player] and player:GetAttribute("RRLives") == 3 and (player:GetAttribute("RRToys") or "") == "",
		string.format("level %s carry %s powers '%s' speed %s", tostring(player:GetAttribute("RRLevel")), tostring(player:GetAttribute("RRCarry")), tostring(player:GetAttribute("RRPowers")), tostring(walkSpeed(player))))
end
check("abuse: a client pretending the race is over or that test mode is on changes nothing on the server", remotes:GetAttribute("Phase") == "Racing" and remotes:GetAttribute("TestMode") == false and (remotes:GetAttribute("WinnerName") or "") == "")
check("server: still no test remote after the clients tried", remoteList() == expected, remoteList())
check("server: no errors or warnings were logged", #problems == 0, #problems)
for _, problem in ipairs(problems) do
	table.insert(lines, "LOG   " .. problem)
end
finish()
]==]

local CLIENT_CHECKER = [==[
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local ScriptContext = game:GetService("ScriptContext")

local player = Players.LocalPlayer
local errors = {}
ScriptContext.Error:Connect(function(message)
	if #errors < 8 then
		table.insert(errors, string.sub(tostring(message), 1, 160))
	end
end)

local report = ReplicatedStorage:WaitForChild("ReleaseCheckReport", 90)
local remotes = ReplicatedStorage:WaitForChild("ReindeerRunRemotes", 90)
if not (report and remotes) then
	return
end
local result = { errors = errors, pressed = 0, readyShown = false, readyPressed = false }
-- when the server's checker says so: press READY TO RACE, by asking the
-- game's own screen to do what its button does
report.OnClientEvent:Connect(function(what)
	if what ~= "ready" then
		return
	end
	local hud = player:WaitForChild("PlayerGui"):WaitForChild("ReindeerRunHud", 30)
	local button = hud and hud:FindFirstChild("ReadyButton", true)
	local dock = button and button.Parent
	result.readyShown = button ~= nil and button.Visible and dock.Visible
	local event = hud and hud:FindFirstChild("OpenPanel")
	if event then
		event:Fire("ready")
		result.readyPressed = true
	end
end)
local deadline = os.clock() + 120
while remotes:GetAttribute("Phase") ~= "Racing" and os.clock() < deadline do
	task.wait(0.5)
end
task.wait(3)

result.testRemote = remotes:FindFirstChild("TestRemote") ~= nil
result.agent = false
for _, item in ipairs(player:WaitForChild("PlayerScripts"):GetDescendants()) do
	if string.find(item.Name, "Test") then
		result.agent = true
	end
end
local gui = player:WaitForChild("PlayerGui"):FindFirstChild("ReindeerRunHud")
result.hud = gui ~= nil and gui:GetAttribute("Ready") == true

-- 1. send things to the server through the game's only remote
local notify = remotes:FindFirstChild("Notify")
pcall(function()
	notify:FireServer("ToyFound", { toy = "Star", rarity = "Epic" })
	notify:FireServer("prompt", { kind = "Gift", level = 1, index = 1 })
	notify:FireServer("RaceOver", { winner = player.Name })
end)
-- 2. change replicated values locally
pcall(function()
	player:SetAttribute("RRLevel", 9)
	player:SetAttribute("RRCompleted", 9)
	player:SetAttribute("RRPowers", "Zoom:3,Dash:3,Decoy:3,Freeze:3")
	remotes:SetAttribute("Phase", "Results")
	remotes:SetAttribute("TestMode", true)
	remotes:SetAttribute("WinnerName", player.Name)
end)
-- 2b. press power buttons this player does not have, and send rubbish instead of a name
result.powerAsks = 0
local usePower = remotes:FindFirstChild("Press")
for _, name in ipairs({ "Zoom", "Dash", "Decoy", "Freeze", "Shield", "Lullaby", "Open", "Ready", "Win", "" }) do
	pcall(function()
		usePower:FireServer(name)
	end)
	result.powerAsks = result.powerAsks + 1
	task.wait(0.2)
end
pcall(function()
	usePower:FireServer({ name = "Zoom" })
	usePower:FireServer(7)
	usePower:FireServer(string.rep("Zoom", 5000))
	usePower:FireServer("Zoom", "Zoom", { level = 7 })
	usePower:FireServer("Open", { level = 7, toy = "Star" })
	for _ = 1, 100 do
		usePower:FireServer("Open")
	end
	for _ = 1, 200 do
		usePower:FireServer("Zoom")
	end
end)
result.powerAsks = result.powerAsks + 305
-- 3. make every prompt usable from anywhere and press it from a script
for _, prompt in ipairs(CollectionService:GetTagged("ReindeerRunPrompt")) do
	pcall(function()
		prompt.Enabled = true
		prompt.RequiresLineOfSight = false
		prompt.MaxActivationDistance = 100000
		prompt.HoldDuration = 0
	end)
end
task.wait(1)
for _, prompt in ipairs(CollectionService:GetTagged("ReindeerRunPrompt")) do
	pcall(function()
		prompt:InputHoldBegin()
		task.wait(0.05)
		prompt:InputHoldEnd()
	end)
	result.pressed = result.pressed + 1
end
task.wait(2)
result.denied = gui and gui:GetAttribute("Notify_Denied") or 0
report:FireServer(result)
]==]

local serverChecker = Instance.new("Script")
serverChecker.Name = "ReleaseCheckServer"
serverChecker.Source = SERVER_CHECKER
serverChecker.Parent = game:GetService("ServerScriptService")
local clientChecker = Instance.new("LocalScript")
clientChecker.Name = "ReleaseCheckClient"
clientChecker.Source = CLIENT_CHECKER
clientChecker.Parent = game:GetService("StarterPlayer"):WaitForChild("StarterPlayerScripts")

local ok, result = pcall(function()
	return StudioTestService:ExecuteMultiplayerTestAsync(2, { releaseCheck = true })
end)
serverChecker:Destroy()
clientChecker:Destroy()
if not ok then
	check("session: could start a server and two clients from the play/publish file", false, result)
elseif type(result) ~= "table" then
	check("session: ended with a result", false, result)
else
	passed = passed + (result.passed or 0)
	failed = failed + (result.failed or 0)
	for _, line in ipairs(result.lines or {}) do
		table.insert(lines, tostring(line))
	end
end
finish()
