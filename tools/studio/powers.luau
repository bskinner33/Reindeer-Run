-- Run by `python tools/studio_test.py powers` inside Roblox Studio. Starts a REAL test
-- session with one client and no AI racers. src/server/Tests/PowerSession.luau hands that
-- player each toy power in turn and measures what really happens when it is used: how fast
-- the character and the reindeer really move, how long things last, what the screen shows.
local HttpService = game:GetService("HttpService")
local StudioTestService = game:GetService("StudioTestService")
local args = {
	reindeerRunTest = true,
	players = 1,
	scenario = "powers",
	maxSeconds = 800,
	config = { STUDIO_SELF_TEST = false, RIVALS_ENABLED = false },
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
