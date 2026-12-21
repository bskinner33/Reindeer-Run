--[[
	Reindeer Run - runs the pure rule tests and returns a summary.
	Used by Main.server.luau (Studio self-test) and by tools/studio/unit.luau.
]]

local TestRunner = {}

local SPECS = { "RaceCoreSpec", "RivalsSpec", "PlayerDataSpec", "TestGateSpec" }

function TestRunner.runUnit(only)
	local total = { passed = 0, failed = 0, failures = {}, lines = {} }
	for _, name in ipairs(SPECS) do
		local ok, result = pcall(function()
			return require(script.Parent:WaitForChild(name)).run(only)
		end)
		if not ok then
			total.failed = total.failed + 1
			table.insert(total.failures, name .. " could not run: " .. tostring(result))
			table.insert(total.lines, "FAIL  " .. name .. " could not run: " .. tostring(result))
		else
			total.passed = total.passed + result.passed
			total.failed = total.failed + result.failed
			total.skipped = (total.skipped or 0) + (result.skipped or 0)
			for _, line in ipairs(result.lines) do
				table.insert(total.lines, line)
			end
			for _, failure in ipairs(result.failures) do
				table.insert(total.failures, failure)
			end
		end
	end
	return total
end

return TestRunner
