-- Run by `python tools/studio_test.py photo --shots --plain-avatars` inside Roblox Studio.
-- Not a test: four clients (and two AI racers) stage moments of the real game for the pictures on the
-- game's page (src/server/Tests/PhotoSession.luau).
local HttpService = game:GetService("HttpService")
local StudioTestService = game:GetService("StudioTestService")
local args = {
	reindeerRunTest = true,
	players = 4,
	scenario = "photo",
	maxSeconds = 640,
	hold = 7,
	config = { COUNTDOWN_SECONDS = 24, CHALLENGER_COUNTDOWN_SECONDS = 4, RESULTS_SECONDS = 30, STUDIO_SELF_TEST = false },
}
local ok, result = pcall(function()
	return StudioTestService:ExecuteMultiplayerTestAsync(args.players, args)
end)
if not ok or type(result) ~= "table" then
	print("RR_LINE FAIL  the photo session did not produce a result: " .. tostring(result))
	print("RR_RESULT " .. HttpService:JSONEncode({ passed = 0, failed = 1 }))
	return
end
for _, line in ipairs(result.lines or {}) do
	print("RR_LINE " .. tostring(line))
end
print("RR_RESULT " .. HttpService:JSONEncode({ passed = result.passed or 0, failed = result.failed or 0 }))
