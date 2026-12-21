-- Run by tools/studio_test.py inside Roblox Studio (edit mode, no play session).
-- Not a test: prints every region as a map made of letters (Tests/MapDump) and
-- the first table of the difficulty report, for tuning the regions.
local HttpService = game:GetService("HttpService")
local tests = game:GetService("ServerScriptService"):WaitForChild("ReindeerRun"):WaitForChild("Tests")
local ok, lines = pcall(function()
	return require(tests:WaitForChild("MapDump")).lines()
end)
if not ok then
	print("RR_LINE FAIL  map could not be drawn: " .. tostring(lines))
	print("RR_RESULT " .. HttpService:JSONEncode({ passed = 0, failed = 1 }))
	return
end
for _, line in ipairs(lines) do
	print("RR_LINE " .. line)
end
local okReport, report = pcall(function()
	return require(tests:WaitForChild("BotSim")).report(true)
end)
for _, line in ipairs(okReport and report or { "DIFFICULTY report failed: " .. tostring(report) }) do
	print("RR_LINE " .. line)
end
print("RR_RESULT " .. HttpService:JSONEncode({ passed = 1, failed = okReport and 0 or 1 }))
