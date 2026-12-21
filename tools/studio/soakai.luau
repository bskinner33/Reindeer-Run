-- Run by `python tools/studio_test.py soakai` inside Roblox Studio. Starts a REAL test
-- session with two clients and four AI racers: several races in a row with catches,
-- time-outs and the race time limit, measuring what is left behind after each.
-- src/server/Tests/CrowdSession.luau (soak) plays the two people.
local HttpService = game:GetService("HttpService")
local StudioTestService = game:GetService("StudioTestService")
local args = {
	reindeerRunTest = true,
	players = 2,
	scenario = "soak",
	maxSeconds = 860,
	rounds = 5,
	roundSeconds = 75,
	laterCountdown = 6,
	config = { COUNTDOWN_SECONDS = 30, CHALLENGER_COUNTDOWN_SECONDS = 4, RESULTS_SECONDS = 14, STUDIO_SELF_TEST = false },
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
