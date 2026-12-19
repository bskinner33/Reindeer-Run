--[[
	Reindeer Run - configuration.

	APPROVED RULES (from GAME-DESIGN.md, do not change without the designers):
	  * seven levels in this order: Comet, Cupid, Donner, Vixen, Rudolph, Blitzen, Dancer
	  * three lives; third catch = ten second time-out, then three lives again
	  * one present escape + open per level; first to finish level seven wins
	  * no stealing, no combat, no paid or persistent power

	Everything else in this file is a PROVISIONAL developer balance value that is
	expected to be tuned after family playtests. This module is pure data: it must
	not touch any Roblox API so that the rules can be tested anywhere.
]]

local Config = {}

Config.VERSION = "0.6.0-alpha"

-- Race rules ---------------------------------------------------------------
Config.MAX_RACERS = 4
Config.LIVES = 3
Config.TIMEOUT_SECONDS = 10

Config.COUNTDOWN_SECONDS = 15 -- lobby countdown before a race
Config.CHALLENGER_COUNTDOWN_SECONDS = 10 -- when a 2nd player interrupts solo practice
Config.RESULTS_SECONDS = 15

-- Playing together (developer decisions) ------------------------------------------
-- Somebody who arrives while a race is running joins it straight away (at
-- level one) instead of waiting alone for the next race. A racer whose
-- connection dropped and who comes back during the same race carries on where
-- they were. false = newcomers wait for the next race, as in v0.5.
Config.LATE_JOIN = true
-- Roblox normally puts a family in one server, but does not promise it. With
-- this on, a newer server sends its players to the oldest server that has
-- players (see server/PlayTogether). Only on Roblox's own servers, never in
-- Studio or in private servers.
Config.PLAY_TOGETHER = true
Config.PLAY_TOGETHER_FIRST_LOOK_SECONDS = 4 -- after a player joins
Config.PLAY_TOGETHER_LOOK_SECONDS = 15 -- afterwards
Config.PLAY_TOGETHER_MEMORY_NAME = "ReindeerRunServersV1"

-- Races that never finish (developer decisions, provisional numbers) -------------
-- A race ends by itself after this long. Nobody wins a race that runs out of
-- time: the results show how far everyone got, then a new race starts.
-- 0 switches the limit off.
Config.RACE_TIME_LIMIT_SECONDS = 20 * 60
Config.RACE_TIME_WARNING_SECONDS = 60 -- "one minute left" message
-- If no racer walks or uses a prompt for this long, the race is treated as
-- abandoned and restarts (so anyone waiting for a turn gets one). Everybody is
-- warned first; one step by any racer keeps the race going. 0 switches it off.
Config.RACE_IDLE_RESTART_SECONDS = 5 * 60
Config.RACE_IDLE_WARNING_SECONDS = 30
Config.IDLE_MOVE_STUDS = 4 -- how far a racer must walk to count as playing

-- Player stats (identical for everybody at the start of every round) --------
Config.BASE_SPEED = 12
Config.MAX_SPEED = 17
Config.LOBBY_SPEED = 16 -- walking around the village outside a race
Config.BASE_GRACE = 0.65 -- seconds of head start before the reindeer may chase
Config.MAX_GRACE = 1.6

-- Reindeer -------------------------------------------------------------------
Config.CATCH_RADIUS = 3.6 -- horizontal studs; jumping does not avoid a catch
Config.DEER_RADIUS = 1.8 -- used for obstacle avoidance
Config.DEER_RETURN_FACTOR = 0.8 -- walks home a little slower than it chases
Config.CHARGE_OVERSHOOT = 6 -- a charge stops this far past the spot it aimed at
Config.DEER_SAFE_MARGIN = 2 -- reindeer never gets closer than this to the safe line

-- Server-side interaction validation ------------------------------------------
Config.PROMPT_DISTANCE = 9 -- ProximityPrompt.MaxActivationDistance
Config.INTERACT_RANGE = 14 -- server tolerance (prompt distance + lag allowance)

-- Anti-teleport "movement budget" while inside a paddock. A racer may move at
-- most speed * MOVE_SPEED_TOLERANCE + MOVE_SPEED_SLACK studs per second, with
-- MOVE_BUDGET_STUDS of burst allowance for lag spikes.
Config.MOVE_SPEED_TOLERANCE = 1.35
Config.MOVE_SPEED_SLACK = 2
Config.MOVE_BUDGET_STUDS = 30
Config.TELEPORT_ARRIVE_RADIUS = 16
Config.TELEPORT_SETTLE_SECONDS = 0.35
Config.TELEPORT_RETRY_SECONDS = 1
Config.TELEPORT_MAX_TRIES = 5

-- Run the pure rule tests every time a Studio play session starts. Only in the
-- test build (tools/build_place.py --with-tests); never on live servers.
-- Results are printed to the Output window.
Config.STUDIO_SELF_TEST = true

-- Lifetime statistics / toy collection book. Cosmetic only: nothing stored
-- here is ever read by the race rules.
-- Saving between visits is OFF until it has been checked in the published
-- private experience (see TESTING.md, "Turning saving on"). While it is off
-- the Toy Book simply lasts for the visit.
Config.SAVE_LIFETIME_STATS = false
Config.DATASTORE_NAME = "ReindeerRunLifetimeV1"
Config.SAVE_INTERVAL_SECONDS = 120 -- regular save while playing
Config.SAVE_RETRIES = 3 -- tries for loading, and for the last save when leaving
Config.SAVE_RETRY_SECONDS = 2 -- pause before the 2nd try; doubled before the 3rd
Config.SHUTDOWN_SAVE_SECONDS = 20 -- how long a closing server waits for saves (Roblox allows 30)

-- Levels ---------------------------------------------------------------------
-- speed      : chase speed in studs/second (approved range 10 - 13.5)
-- deerZ      : how deep in the paddock the reindeer sleeps (more negative = longer run)
-- lead       : 0..1, how much the reindeer aims ahead of a running player
-- charge     : optional dash. range = distance that triggers it. The reindeer stops
--              and stomps for `windup` seconds while a glowing lane shows where it
--              will dash; then it dashes along that lane at `speed` for `duration`
--              (step out of the lane to dodge), rests for `recover`, and cannot
--              charge again for `cooldown`.
-- sway       : optional zig-zag "dance" while chasing (angle in radians, freq in Hz)
-- obstacles  : number of scenery obstacles; kinds = which props the paddock uses
Config.LEVELS = {
	{
		name = "Comet",
		place = "Sleepy Meadow",
		blurb = "A slow sleepyhead. Perfect for learning!",
		speed = 10.0,
		deerZ = -2,
		lead = 0,
		obstacles = 4,
		kinds = { "pine", "snowman" },
		theme = "meadow",
	},
	{
		name = "Cupid",
		place = "Candy Cane Lane",
		blurb = "Sweet, but a little quicker.",
		speed = 10.5,
		deerZ = -7,
		lead = 0.2,
		obstacles = 6,
		kinds = { "candy", "gumdrop" },
		theme = "candy",
	},
	{
		name = "Donner",
		place = "Thunder Ridge",
		blurb = "Stomps, then CHARGES. Step aside!",
		speed = 11.0,
		deerZ = -12,
		lead = 0.3,
		charge = { range = 14, windup = 1.0, speed = 34, duration = 1.1, recover = 1.9, cooldown = 5.0 },
		obstacles = 7,
		kinds = { "rock", "pine" },
		theme = "ridge",
	},
	{
		name = "Vixen",
		place = "Mischief Woods",
		blurb = "Sneaky! She guesses where you will run.",
		speed = 11.5,
		deerZ = -16,
		lead = 0.6,
		charge = { range = 15, windup = 0.9, speed = 36, duration = 1.15, recover = 1.8, cooldown = 4.5 },
		obstacles = 10,
		kinds = { "pine", "pine", "stump" },
		theme = "woods",
	},
	{
		name = "Rudolph",
		place = "Red-Nose Hollow",
		blurb = "His glowing nose spots you from far away.",
		speed = 12.0,
		deerZ = -20,
		lead = 0.5,
		charge = { range = 19, windup = 0.85, speed = 36, duration = 1.1, recover = 1.7, cooldown = 4.0 },
		obstacles = 8,
		kinds = { "lantern", "pine", "snowman" },
		theme = "hollow",
	},
	{
		name = "Blitzen",
		place = "Lightning Lake",
		blurb = "Fast as lightning with quick charges.",
		speed = 12.8,
		deerZ = -24,
		lead = 0.6,
		charge = { range = 21, windup = 0.85, speed = 38, duration = 1.25, recover = 1.5, cooldown = 3.6 },
		obstacles = 9,
		kinds = { "crystal", "rock" },
		theme = "lake",
	},
	{
		name = "Dancer",
		place = "Starlight Stage",
		blurb = "The grand finale. She zig-zags and twirls!",
		speed = 13.5,
		deerZ = -28,
		lead = 0.6,
		charge = { range = 23, windup = 0.8, speed = 40, duration = 1.25, recover = 1.4, cooldown = 3.4 },
		sway = { angle = 0.45, freq = 0.9 },
		obstacles = 10,
		kinds = { "giftbox", "candy", "crystal" },
		theme = "stage",
	},
}

-- All nine reindeer ---------------------------------------------------------------
-- The approved race has SEVEN levels. Dasher and Prancer complete the famous
-- team of nine: by default they are friendly reindeer hitched to Santa's
-- sleigh in the village. Set NINE_REINDEER_RACE = true to make them two extra
-- race levels instead (a designer decision - it makes every race longer).
Config.NINE_REINDEER_RACE = false
Config.VILLAGE_REINDEER = { "Dasher", "Prancer" }

if Config.NINE_REINDEER_RACE then
	Config.VILLAGE_REINDEER = {}
	table.insert(Config.LEVELS, 3, {
		name = "Dasher",
		place = "Racetrack Run",
		blurb = "Loves a race. Watch for the first dash!",
		speed = 10.8,
		lead = 0.2,
		charge = { range = 13, windup = 1.1, speed = 32, duration = 1.0, recover = 2.0, cooldown = 5.5 },
		obstacles = 6,
		kinds = { "candy", "stump" },
		theme = "track",
	})
	table.insert(Config.LEVELS, 6, {
		name = "Prancer",
		place = "Prancing Peaks",
		blurb = "Prances side to side. Hard to predict!",
		speed = 11.8,
		lead = 0.5,
		charge = { range = 18, windup = 0.9, speed = 35, duration = 1.1, recover = 1.7, cooldown = 4.2 },
		sway = { angle = 0.35, freq = 0.7 },
		obstacles = 8,
		kinds = { "crystal", "pine", "snowman" },
		theme = "peaks",
	})
	-- spread the sleeping spots evenly again so the runs keep getting longer
	for i, level in ipairs(Config.LEVELS) do
		level.deerZ = -2 - math.floor((i - 1) * 26 / (#Config.LEVELS - 1) + 0.5)
	end
end

-- Magic toys -----------------------------------------------------------------
-- Rarity decides the power (approved provisional numbers); the toy itself is
-- a collectible look. Every toy of the same rarity is equally strong, so the
-- collection is for fun and never changes race balance.
Config.RARITY_ORDER = { "Common", "Rare", "Epic" }
Config.RARITIES = {
	Common = { chance = 0.70, speed = 0.4, grace = 0.0, power = "Zoom", color = { 120, 200, 140 } },
	Rare = { chance = 0.25, speed = 0.8, grace = 0.2, power = "Zoom + Snow Flurry", color = { 90, 170, 255 } },
	Epic = { chance = 0.05, speed = 1.2, grace = 0.5, power = "Zoom + Starlight Head Start", color = { 255, 205, 80 } },
}

Config.TOYS = {
	{ key = "Train", name = "Wind-up Train", rarity = "Common" },
	{ key = "Teddy", name = "Cuddly Teddy Bear", rarity = "Common" },
	{ key = "Drum", name = "Little Toy Drum", rarity = "Common" },
	{ key = "SnowGlobe", name = "Magic Snow Globe", rarity = "Rare" },
	{ key = "JackBox", name = "Jolly Jack-in-the-Box", rarity = "Rare" },
	{ key = "Sleigh", name = "Comet's Toy Sleigh", rarity = "Epic" },
	{ key = "Star", name = "North Star Wand", rarity = "Epic" },
}

-- World layout ---------------------------------------------------------------
Config.VILLAGE_RADIUS = 78
Config.BASE_RING_RADIUS = 50
Config.BASE_SIZE = 26

Config.ARENA_SPACING = 170
Config.ARENA_ROW_Z = -320
Config.ARENA_HALF_WIDTH = 40
Config.ARENA_HALF_DEPTH = 56
Config.ARENA_SAFE_Z = 36 -- local z of the green safe line (south end)
Config.ARENA_ENTRY_Z = 47 -- where the travel gate drops you (inside the safe strip)
Config.ARENA_BOUNDS_MARGIN = 6

Config.BASE_COLORS = {
	{ 214, 64, 69 }, -- holly red
	{ 46, 160, 98 }, -- pine green
	{ 66, 135, 245 }, -- ice blue
	{ 245, 190, 60 }, -- star gold
	{ 170, 100, 220 }, -- sugar-plum purple
	{ 240, 130, 60 }, -- gingerbread orange
}
Config.BASE_COLOR_NAMES = { "Red", "Green", "Blue", "Gold", "Purple", "Orange" }

return Config
