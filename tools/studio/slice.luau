-- Run by `python tools/studio_test.py slice` inside Roblox Studio. Starts a REAL test
-- session with one client: one person and five AI racers, as the game is played.
-- src/server/Tests/SliceSession.luau walks that person through their first few minutes:
-- headquarters, READY TO RACE, a present, OPEN PRESENT, the first magic toy, the next reindeer.
local HttpService = game:GetService("HttpService")
local StudioTestService = game:GetService("StudioTestService")
local args = {
	reindeerRunTest = true,
	players = 1,
	scenario = "slice",
	maxSeconds = 800,
	config = { STUDIO_SELF_TEST = false },
}
local ok, result = pcall(function()
	return StudioTestService:ExecuteMultiplayerTestAsync(args.players, args)
end)
if not ok or type(result) ~= "table" then
	print("RR_LINE FAIL  the test session did not produce a result: " .. tostring(result))
	print("RR_RESULT " .. HttpService:JSONEncode({ passed = 0, failed = 1 }))
	return
end
for _, line in ipairs(result.lines or {}) do
	print("RR_LINE " .. tostring(line))
end
print("RR_RESULT " .. HttpService:JSONEncode({ passed = result.passed or 0, failed = result.failed or 0 }))
