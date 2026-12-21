-- Run by `python tools/studio_test.py rivals6` inside Roblox Studio. Starts a REAL test
-- session with six clients: a full server has no AI racers until somebody leaves.
-- src/server/Tests/RivalSession.luau plays the people.
local HttpService = game:GetService("HttpService")
local StudioTestService = game:GetService("StudioTestService")
local args = {
	reindeerRunTest = true,
	players = 6,
	scenario = "rivals",
	maxSeconds = 1100,
	config = { COUNTDOWN_SECONDS = 45, CHALLENGER_COUNTDOWN_SECONDS = 4, RESULTS_SECONDS = 14, RIVAL_REFILL_SECONDS = 8, STUDIO_SELF_TEST = false },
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
