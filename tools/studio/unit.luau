-- Run by tools/studio_test.py inside Roblox Studio (edit mode, no play session).
-- Executes the pure rule tests in the real Luau VM and prints a result line.
local HttpService = game:GetService("HttpService")
-- (tools/studio_test.py --only and --reports change the next two lines for a quick partial run)
local ONLY = nil
local REPORTS = "all"
local LEVELS = nil -- (--levels: the placement report for these levels only)
local tests = game:GetService("ServerScriptService"):WaitForChild("ReindeerRun"):WaitForChild("Tests")
local clockStart = os.clock()
local ok, summary = pcall(function()
	return require(tests:WaitForChild("TestRunner")).runUnit(ONLY)
end)
if not ok then
	print("RR_LINE FAIL  test runner crashed: " .. tostring(summary))
	print("RR_RESULT " .. HttpService:JSONEncode({ passed = 0, failed = 1 }))
	return
end
for _, line in ipairs(summary.lines) do
	print("RR_LINE " .. line)
end
if ONLY then
	print(string.format("RR_LINE INFO  a partial run: only tests with \"%s\" in their name (%d others were not run)", ONLY, summary.skipped or 0))
end
local clockTests = os.clock()
local okBalance, balance = pcall(function()
	if REPORTS == "placement" then
		-- every place for a present, measured (seconds on the run, how near the reindeer came)
		return (require(tests:WaitForChild("BotSim")).placement(LEVELS))
	end
	if REPORTS ~= "all" and REPORTS ~= "balance" then
		return {}
	end
	return require(tests:WaitForChild("BotSim")).report(false, LEVELS)
end)
if okBalance then
	for _, line in ipairs(balance) do
		print("RR_LINE " .. line)
	end
else
	print("RR_LINE DIFFICULTY report failed: " .. tostring(balance))
end
local clockBalance = os.clock()
-- how long whole races take the AI racers at every difficulty (a tuning aid)
local okRivals, rivals = pcall(function()
	if REPORTS ~= "all" and REPORTS ~= "rivals" then
		return {}
	end
	return require(tests:WaitForChild("RivalsSpec")).report()
end)
for _, line in ipairs(okRivals and rivals or { "RIVALS report failed: " .. tostring(rivals) }) do
	print("RR_LINE " .. line)
end
print(string.format("RR_LINE INFO  this run took: the tests %.0fs, the difficulty tables %.0fs, the AI racer tables %.0fs", clockTests - clockStart, clockBalance - clockTests, os.clock() - clockBalance))
print("RR_RESULT " .. HttpService:JSONEncode({ passed = summary.passed, failed = summary.failed }))
