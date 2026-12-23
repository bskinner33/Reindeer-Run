--[[
	Reindeer Run - the one place that decides whether automated-test controls
	may be switched on.

	All three must be true:
	  1. the game is running inside Roblox Studio (never true on Roblox's servers),
	  2. the place is an unpublished local file (PlaceId 0), and
	  3. the session was started by tools/studio_test.py, which passes
	     { reindeerRunTest = true } through StudioTestService.

	On top of this, the file built for playing and publishing
	(tools/build_place.py without --with-tests) does not contain this module or
	any other test code at all.
]]

local RunService = game:GetService("RunService")

local TestGate = {}

-- Pure decision, so it can be tested with made-up answers.
function TestGate.decide(isStudio, placeId, getArgs)
	if isStudio ~= true then
		return nil, "not running in Studio"
	end
	if placeId ~= 0 then
		return nil, "published place"
	end
	local ok, args = pcall(getArgs)
	if not ok or type(args) ~= "table" or args.reindeerRunTest ~= true then
		return nil, "not started by the test tool"
	end
	return args, nil
end

function TestGate.args()
	return TestGate.decide(RunService:IsStudio(), game.PlaceId, function()
		return game:GetService("StudioTestService"):GetTestArgs()
	end)
end

return TestGate
