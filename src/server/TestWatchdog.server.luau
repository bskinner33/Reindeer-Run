--[[
	Reindeer Run - automated-test safety net (Studio test sessions only).

	Does nothing in normal play. When the game is started by
	tools/studio_test.py it records server warnings/errors and makes sure the
	test session always ends with a result, even if the main script crashed.
]]

local RunService = game:GetService("RunService")
if not RunService:IsStudio() then
	return
end
local StudioTestService = game:GetService("StudioTestService")
local ok, args = pcall(function()
	return StudioTestService:GetTestArgs()
end)
if not ok or type(args) ~= "table" or not args.reindeerRunTest then
	return
end

local LogService = game:GetService("LogService")
local Hooks = require(script.Parent:WaitForChild("Hooks"))

Hooks.problems = {}
local function record(message, messageType)
	if messageType == Enum.MessageType.MessageError or messageType == Enum.MessageType.MessageWarning then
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

task.delay(args.bootSeconds or 30, function()
	if not Hooks.core then
		fail("the server script did not finish starting up")
	end
end)
task.delay(args.maxSeconds or 420, function()
	fail("the play-session test ran out of time")
end)
