-- Run by tools/studio_test.py inside Roblox Studio (edit mode, no play session).
-- A tuning aid, not a test: pretend players try every present on every level
-- with different bags of toys (Tests/BotSim.BAGS). Takes a few minutes.
local HttpService = game:GetService("HttpService")
local tests = game:GetService("ServerScriptService"):WaitForChild("ReindeerRun"):WaitForChild("Tests")
local ok, lines = pcall(function()
	return require(tests:WaitForChild("BotSim")).compare(nil, { "beginner", "practised" })
end)
if not ok then
	print("RR_LINE FAIL  balance table crashed: " .. tostring(lines))
	print("RR_RESULT " .. HttpService:JSONEncode({ passed = 0, failed = 1 }))
	return
end
for _, line in ipairs(lines) do
	print("RR_LINE " .. line)
end
print("RR_RESULT " .. HttpService:JSONEncode({ passed = #lines, failed = 0 }))
