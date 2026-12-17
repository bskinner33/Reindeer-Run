--[[
	Reindeer Run - automated-test safety net (Studio test sessions only).

	Does nothing in normal play, and is not in the file built for publishing
	at all. When the game is started by
	tools/studio_test.py it records server warnings/errors and makes sure the
	test session always ends with a result, even if the main script crashed.
]]

local args = require(script.Parent:WaitForChild("TestGate")).args()
if not args then
	return
end
local StudioTestService = game:GetService("StudioTestService")

local LogService = game:GetService("LogService")
local Hooks = require(script.Parent:WaitForChild("Hooks"))

Hooks.problems = {}
Hooks.noise = {} -- warnings from Studio itself, not from the game

-- Studio's own plugins, and Roblox's servers timing out while several test
-- clients download avatars at once, write warnings that say nothing about
-- the game. They are counted and reported separately, never hidden.
local function isStudioNoise(message)
	if string.sub(message, 1, 9) == "[Roblox][" then
		return true
	end
	if string.find(message, "^ContentId: rbxassetid://%d+ failed due to: HTTP 408") then
		return true -- the game itself uses no rbxassetid content at all
	end
	return false
end

local function record(message, messageType)
	if messageType == Enum.MessageType.MessageError or messageType == Enum.MessageType.MessageWarning then
		if messageType == Enum.MessageType.MessageWarning and isStudioNoise(message) then
			table.insert(Hooks.noise, string.sub(message, 1, 160))
			return
		end
		if #Hooks.problems < 40 then
			table.insert(Hooks.problems, (messageType == Enum.MessageType.MessageError and "ERROR " or "WARN  ") .. string.sub(message, 1, 300))
		end
	end
end
for _, entry in ipairs(LogService:GetLogHistory()) do
	record(entry.message, entry.messageType)
end
LogService.MessageOut:Connect(record)

local function fail(reason)
	if Hooks.finished then
		return
	end
	Hooks.finished = true
	local lines = { "FAIL  " .. reason }
	for _, line in ipairs(Hooks.lines or {}) do
		table.insert(lines, line)
	end
	for _, problem in ipairs(Hooks.problems) do
		table.insert(lines, "LOG   " .. problem)
	end
	StudioTestService:EndTest({ passed = Hooks.passed or 0, failed = (Hooks.failed or 0) + 1, lines = lines })
end

Hooks.fail = fail
if Hooks.crashed then
	fail(Hooks.crashed)
end
task.delay(args.bootSeconds or 30, function()
	if Hooks.crashed then
		fail(Hooks.crashed)
	elseif not Hooks.core then
		fail("the server script did not finish starting up")
	end
end)
task.delay(args.maxSeconds or 420, function()
	fail("the play-session test ran out of time")
end)
