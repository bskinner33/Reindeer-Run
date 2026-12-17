-- Run by tools/studio_test.py inside Roblox Studio (edit mode, no play session).
-- Executes the pure rule tests in the real Luau VM and prints a result line.
local HttpService = game:GetService("HttpService")
local tests = game:GetService("ServerScriptService"):WaitForChild("ReindeerRun"):WaitForChild("Tests")
local ok, summary = pcall(function()
	return require(tests:WaitForChild("TestRunner")).runUnit()
end)
if not ok then
	print("RR_LINE FAIL  test runner crashed: " .. tostring(summary))
	print("RR_RESULT " .. HttpService:JSONEncode({ passed = 0, failed = 1 }))
	return
end
for _, line in ipairs(summary.lines) do
	print("RR_LINE " .. line)
end
local okBalance, balance = pcall(function()
	return require(tests:WaitForChild("BalanceReport")).run()
end)
if okBalance then
	for _, line in ipairs(balance) do
		print("RR_LINE " .. line)
	end
else
	print("RR_LINE BALANCE report failed: " .. tostring(balance))
end
print("RR_RESULT " .. HttpService:JSONEncode({ passed = summary.passed, failed = summary.failed }))
