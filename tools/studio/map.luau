-- Run by `python tools/studio_test.py map` inside Roblox Studio (edit mode, no play session).
-- Two things, for every reindeer's territory:
--   1. its plan as a map made of letters (Tests/MapDump), with mistakes in the plan listed:
--      a gap, a crawl-through or a sledge run that something is standing in
--   2. every place a present can be, measured (Tests/BotSim.placement): pretend players with
--      no toys take the present and run for the safe line. How long the run is, how near the
--      reindeer comes, how often they get home.
-- It fails if a plan has a mistake, if any present can be had without a chase, or if a green
-- present on any level cannot be brought home at all without toys.
local HttpService = game:GetService("HttpService")
local tests = game:GetService("ServerScriptService"):WaitForChild("ReindeerRun"):WaitForChild("Tests")
local passed, failed = 0, 0
local function check(name, good, detail)
	if good then
		passed = passed + 1
		print("RR_LINE PASS  " .. name)
	else
		failed = failed + 1
		print("RR_LINE FAIL  " .. name .. (detail and ("  [" .. tostring(detail) .. "]") or ""))
	end
end

local ok, lines = pcall(function()
	return require(tests:WaitForChild("MapDump")).lines()
end)
if not ok then
	print("RR_LINE FAIL  map could not be drawn: " .. tostring(lines))
	print("RR_RESULT " .. HttpService:JSONEncode({ passed = 0, failed = 1 }))
	return
end
local problems = 0
for _, line in ipairs(lines) do
	print("RR_LINE " .. line)
	if string.find(line, "PROBLEM", 1, true) then
		problems = problems + 1
	end
end
check("plans: no gap, crawl-through or sledge run has something standing in it", problems == 0, problems .. " problem(s), listed above")

local okReport, report, trivial, impossible, _, hopeless = pcall(function()
	return require(tests:WaitForChild("BotSim")).placement()
end)
if not okReport then
	check("placement: every place for a present was measured", false, report)
else
	for _, line in ipairs(report) do
		print("RR_LINE " .. line)
	end
	-- (how many places there are follows the number of levels: 40 in each, 24 of them red or gold)
	local levelCount = #require(game:GetService("ReplicatedStorage"):WaitForChild("ReindeerRun"):WaitForChild("Config")).LEVELS
	local places, redGold = levelCount * 40, (levelCount - (boss and 1 or 0)) * 24
	local allowed = math.floor(redGold / 20) -- one in twenty
	check(string.format("placement: there is a chase from every present - at none of the %d places does the reindeer stay away", places), #trivial == 0, #trivial .. " place(s) with no chase")
	-- (the last level is the boss: his red and gold presents are meant for racers with toys,
	-- so they are counted by themselves and not against the one in twenty; his green ones
	-- count like everybody's)
	local config = require(game:GetService("ReplicatedStorage"):WaitForChild("ReindeerRun"):WaitForChild("Config"))
	local boss = config.LEVELS[#config.LEVELS].boss and config.LEVELS[#config.LEVELS].name or nil
	local greens, others, bossOthers = 0, 0, 0
	for _, text in ipairs(impossible) do
		if string.find(text, " green ", 1, true) then
			greens = greens + 1
		elseif boss and string.sub(text, 1, #boss + 1) == boss .. " " then
			bossOthers = bossOthers + 1
		else
			others = others + 1
		end
	end
	check("placement: every green present, on every level, can be brought home with no toys at all", greens == 0, greens .. " green place(s) nobody got home from")
	-- (red and gold presents on the later levels are meant for players with toys; how many
	-- of them a player without any can manage is reported, and kept from growing)
	check("placement: no present is out of reach altogether - every place nobody got home from with no toys comes home for a pretend player who has toys and uses them", #(hopeless or {}) == 0, table.concat(hopeless or {}, ", "))
	if boss then
		check(string.format("placement: %s is the boss - %d of his 24 red and gold places are out of reach without toys, and every one of them comes home with toys", boss, bossOthers), #(hopeless or {}) == 0, bossOthers)
	end
	check(string.format("placement: no more than %d of the %d red and gold places before the boss (one in twenty) are out of reach without toys (%d: nobody got home from them in eighteen goes)", allowed, redGold, others), others <= allowed, others .. " red or gold place(s) nobody got home from without toys")
end
print("RR_RESULT " .. HttpService:JSONEncode({ passed = passed, failed = failed }))
