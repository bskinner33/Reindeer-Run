-- Run by tools/studio_test.py inside Roblox Studio. Starts a REAL test session
-- with one client that plays every level against the real reindeer and reports
-- how many tries each level took (a balance probe).
local HttpService = game:GetService("HttpService")
local StudioTestService = game:GetService("StudioTestService")
local args = {
	reindeerRunTest = true,
	players = 1,
	scenario = "levels",
	maxSeconds = 900,
	config = { RIVALS_ENABLED = false,
		COUNTDOWN_SECONDS = 10,
		CHALLENGER_COUNTDOWN_SECONDS = 4,
		RESULTS_SECONDS = 6,
		STUDIO_SELF_TEST = false,
	},
}
local ok, result = pcall(function()
	return StudioTestService:ExecuteMultiplayerTestAsync(args.players, args)
end)
if not ok then
	print("RR_LINE FAIL  could not start the test session: " .. tostring(result))
	print("RR_RESULT " .. HttpService:JSONEncode({ passed = 0, failed = 1 }))
	return
end
if type(result) ~= "table" then
	print("RR_LINE FAIL  the test session ended without a result (" .. tostring(result) .. ")")
	print("RR_RESULT " .. HttpService:JSONEncode({ passed = 0, failed = 1 }))
	return
end
for _, line in ipairs(result.lines or {}) do
	print("RR_LINE " .. tostring(line))
end
print("RR_RESULT " .. HttpService:JSONEncode({ passed = result.passed or 0, failed = result.failed or 0 }))
