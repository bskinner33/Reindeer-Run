-- Run by `python tools/studio_test.py rivals1` inside Roblox Studio. Starts a REAL test
-- session with one client: one person and five AI racers, a whole race and the rematch.
-- src/server/Tests/RivalSession.luau plays the person; the AI racers play themselves.
local HttpService = game:GetService("HttpService")
local StudioTestService = game:GetService("StudioTestService")
local args = {
	reindeerRunTest = true,
	players = 1,
	scenario = "rivals",
	maxSeconds = 2300,
	raceSeconds = 1500,
	holdAt = 3,
	-- (RIVAL_REST_MAX_SECONDS: in this session the person stops after three levels and lets the
	-- AI racers decide the race. On Gentle an AI racer that leads everybody lingers over each new
	-- toy for up to two and a half minutes, which is what the game should do but would make this
	-- test half an hour long: here the longest look is 40 seconds. How long Gentle races really
	-- take is measured by the rule tests' tables.)
	config = { CHALLENGER_COUNTDOWN_SECONDS = 4, RESULTS_SECONDS = 14, RIVAL_REST_MAX_SECONDS = 40, STUDIO_SELF_TEST = false },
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
