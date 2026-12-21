-- Run by `python tools/studio_test.py hud` inside Roblox Studio. Starts a REAL test
-- session with four clients (and two AI racers); src/server/Tests/HudSession.luau checks the screen
-- layout of one of them at many screen sizes.
local HttpService = game:GetService("HttpService")
local StudioTestService = game:GetService("StudioTestService")
local args = {
	reindeerRunTest = true,
	players = 4,
	scenario = "hud",
	maxSeconds = 300,
	realOnly = false, -- tools/studio_test.py --device sets this: the simulated device is the screen under test
	-- AI racers on, as the game is played: four people and two AI racers, so every screen has six rows of standings
	config = { COUNTDOWN_SECONDS = 6, CHALLENGER_COUNTDOWN_SECONDS = 4, RESULTS_SECONDS = 6, STUDIO_SELF_TEST = false },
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
