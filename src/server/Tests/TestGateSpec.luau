--[[
	Reindeer Run - tests for the switch that allows automated-test controls.
	The real proof that a published game has none is stronger than this: the
	published file does not contain the test code (python tools/studio_test.py release).
]]

local TestKit = require(script.Parent:WaitForChild("TestKit"))
local TestGate = require(script.Parent:WaitForChild("TestGate"))
local eq = TestKit.eq

local function asked()
	return { reindeerRunTest = true, players = 2 }
end

local cases = {
	{
		"test controls: on only in Studio, in an unpublished file, when the test tool asked",
		function()
			local args = TestGate.decide(true, 0, asked)
			eq(type(args), "table", "all three conditions met")
			eq(args.players, 2, "the tool's settings are passed through")
		end,
	},
	{
		"test controls: never on outside Studio, whatever the arguments say",
		function()
			eq(TestGate.decide(false, 0, asked), nil, "live server, unpublished id")
			eq(TestGate.decide(false, 123456, asked), nil, "live server")
			eq(TestGate.decide(nil, 0, asked), nil, "unknown environment")
		end,
	},
	{
		"test controls: never on in a published place, even inside Studio",
		function()
			eq(TestGate.decide(true, 123456, asked), nil, "published place opened in Studio")
		end,
	},
	{
		"test controls: never on for ordinary Studio play",
		function()
			eq(TestGate.decide(true, 0, function()
				return nil
			end), nil, "no arguments")
			eq(TestGate.decide(true, 0, function()
				return {}
			end), nil, "arguments without the flag")
			eq(TestGate.decide(true, 0, function()
				return { reindeerRunTest = "yes" }
			end), nil, "flag must be exactly true")
			eq(TestGate.decide(true, 0, function()
				error("StudioTestService is not available")
			end), nil, "service missing")
		end,
	},
}

local TestGateSpec = {}

function TestGateSpec.run(only)
	return TestKit.run("Test gate", cases, only)
end

return TestGateSpec
