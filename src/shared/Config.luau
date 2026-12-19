--[[
	Reindeer Run - configuration.

	APPROVED RULES (from GAME-DESIGN.md, do not change without the designers):
	  * seven levels in this order: Comet, Cupid, Donner, Vixen, Rudolph, Blitzen, Dancer
	  * taking a present wakes the reindeer; escape and open it to go up one level
	  * getting caught loses the carried present and one of three lives;
	    third catch = ten second time-out, then three lives again
	  * first to finish level seven wins; equal start for everyone, every race
	  * no stealing, no combat, no paid or persistent power

	Everything else in this file is a PROVISIONAL developer balance value that is
	expected to be tuned after family playtests. This module is pure data: it must
	not touch any Roblox API so that the rules can be tested anywhere.
]]

local Config = {}

Config.VERSION = "0.6.0-alpha"

-- Race rules ---------------------------------------------------------------
Config.MAX_RACERS = 6 -- one workshop each; more players than this wait for a turn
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
Config.RACE_TIME_LIMIT_SECONDS = 25 * 60
Config.RACE_TIME_WARNING_SECONDS = 60 -- "one minute left" message
-- If no racer walks or uses a prompt for this long, the race is treated as
-- abandoned and restarts (so anyone waiting for a turn gets one). Everybody is
-- warned first; one step by any racer keeps the race going. 0 switches it off.
Config.RACE_IDLE_RESTART_SECONDS = 5 * 60
Config.RACE_IDLE_WARNING_SECONDS = 30
Config.IDLE_MOVE_STUDS = 4 -- how far a racer must walk to count as playing

-- Player stats (identical for everybody at the start of every round) --------
Config.BASE_SPEED = 12
Config.MAX_SPEED = 13.5 -- running speed with every "Swift" toy (without a Zoom or Dash)
Config.LOBBY_SPEED = 18 -- walking around outside a race
Config.TRAVEL_SPEED = 16 -- racers walk faster while they carry nothing they could lose
Config.BASE_GRACE = 0.65 -- seconds of head start before the reindeer may chase
Config.MAX_GRACE = 1.6

-- Reindeer -------------------------------------------------------------------
Config.CATCH_RADIUS = 3.6 -- horizontal studs; jumping does not avoid a catch
Config.DEER_RADIUS = 1.8 -- how much room a reindeer needs
Config.DEER_RETURN_FACTOR = 0.8 -- walks home a little slower than it chases
Config.CHARGE_OVERSHOOT = 6 -- a charge stops this far past the spot it aimed at
Config.DEER_SAFE_MARGIN = 3 -- a reindeer never gets closer than this to the village
Config.GALLOP_FROM = 20 -- further away than this, a chasing reindeer gallops to catch up
Config.HIDE_RADIUS = 4.5 -- size of a hiding place
Config.HIDE_MIN_DISTANCE = 11 -- hiding only works if the reindeer is further away than this when you duck in
Config.SEARCH_SECONDS = 3.5 -- how long a reindeer looks around after losing you, before it walks home
Config.DECOY_POP_RADIUS = 4 -- a reindeer this close to a decoy pops it
Config.DECOY_CONFUSED_SECONDS = 1.6
Config.SHIELD_DIZZY_SECONDS = 2.6
Config.NAV_CELL = 3 -- size of one square of the reindeer's map of its region, in studs

-- Ground that changes how fast PLAYERS run (reindeer are not affected)
Config.DRIFT_FACTOR = 0.72 -- deep snow
Config.SLIDE_FACTOR = 1.22 -- smooth ice

-- Server-side interaction validation ------------------------------------------
Config.PROMPT_DISTANCE = 10 -- ProximityPrompt.MaxActivationDistance
Config.INTERACT_RANGE = 15 -- server tolerance (prompt distance + lag allowance)

-- Anti-teleport "movement budget" while carrying an unsecured present. A
-- carrier may move at most speed * MOVE_SPEED_TOLERANCE + MOVE_SPEED_SLACK studs
-- per second, with MOVE_BUDGET_STUDS of burst allowance for lag spikes.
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
-- speed   : chase speed close to you, in studs/second (approved range 10 - 13.5)
-- gallop  : speed while it is still far away and catching up (it slows to `speed`
--           once it is within GALLOP_FROM studs, so it never simply outruns you)
-- depth   : how far the reindeer's region reaches out from the village
-- lead    : 0..1, how much it aims ahead of a running player
-- cutoff  : 0..1, how much it aims at your way home instead of at you
-- notice  : how close an awake reindeer must be to spot a carrier who had hidden
-- hide    : seconds a hiding place fools this reindeer before it sniffs you out
-- yawn    : extra seconds it needs to wake up (on top of your head start)
-- charge  : optional dash. range = distance that triggers it. The reindeer stops
--           and stomps for `windup` seconds while a glowing lane shows where it
--           will dash; then it dashes along that lane at `speed` for at most
--           `duration` (step out of the lane to dodge), rests for `recover`, and
--           cannot use a special move again for `cooldown`. `again` = it stomps
--           and dashes a second time straight after the first.
-- leap    : optional pounce. A glowing ring shows where it will land `windup` +
--           `air` seconds later; anybody carrying a present inside `radius` of
--           the landing spot is caught. Leave the ring to dodge.
-- sway    : optional zig-zag "dance" while chasing (angle in radians, freq in Hz)
Config.LEVELS = {
	{
		name = "Comet",
		place = "Sleepy Meadow",
		blurb = "A slow sleepyhead. Perfect for learning!",
		theme = "meadow",
		depth = 122,
		speed = 10.0,
		gallop = 13,
		lead = 0,
		notice = 22,
		hide = 60,
		yawn = 0.9,
	},
	{
		name = "Cupid",
		place = "Candy Cane Lane",
		blurb = "Sweet, but she hops! Leave the ring.",
		theme = "candy",
		depth = 134,
		speed = 10.5,
		gallop = 15,
		lead = 0.3,
		notice = 28,
		hide = 30,
		yawn = 0.4,
		leap = { range = 15, windup = 1.3, air = 0.6, radius = 5.5, recover = 2.2, cooldown = 6.5 },
	},
	{
		name = "Donner",
		place = "Thunder Ridge",
		blurb = "Stomps, then CHARGES. Step aside!",
		theme = "ridge",
		depth = 146,
		speed = 11.0,
		gallop = 16,
		lead = 0.3,
		notice = 32,
		hide = 12,
		charge = { range = 16, windup = 1.0, speed = 34, duration = 1.1, recover = 1.9, cooldown = 5.0 },
	},
	{
		name = "Vixen",
		place = "Mischief Woods",
		blurb = "Sneaky! She cuts you off and pounces.",
		theme = "woods",
		depth = 154,
		speed = 11.5,
		gallop = 17,
		lead = 0.5,
		cutoff = 0.45,
		notice = 36,
		hide = 7,
		leap = { range = 18, windup = 0.95, air = 0.5, radius = 5.5, recover = 1.7, cooldown = 4.6 },
	},
	{
		name = "Rudolph",
		place = "Red-Nose Hollow",
		blurb = "His glowing nose finds you, even hiding.",
		theme = "hollow",
		depth = 160,
		speed = 12.0,
		gallop = 18,
		lead = 0.5,
		notice = 70,
		hide = 2.5,
		charge = { range = 26, windup = 0.9, speed = 38, duration = 1.25, recover = 1.7, cooldown = 4.2 },
	},
	{
		name = "Blitzen",
		place = "Lightning Lake",
		blurb = "Lightning strikes twice: two charges!",
		theme = "lake",
		depth = 166,
		speed = 12.8,
		gallop = 19,
		lead = 0.6,
		notice = 40,
		hide = 5,
		charge = { range = 21, windup = 0.95, speed = 36, duration = 1.2, recover = 1.6, cooldown = 4.6, again = { pause = 0.5, windup = 0.8 } },
	},
	{
		name = "Dancer",
		place = "Starlight Stage",
		blurb = "The grand finale. She twirls, leaps AND charges!",
		theme = "stage",
		depth = 170,
		speed = 13.5,
		gallop = 20,
		lead = 0.6,
		notice = 44,
		hide = 4,
		charge = { range = 22, windup = 0.8, speed = 40, duration = 1.2, recover = 1.3, cooldown = 3.8 },
		leap = { range = 20, windup = 0.85, air = 0.5, radius = 6, recover = 1.4, cooldown = 3.8 },
		sway = { angle = 0.45, freq = 0.9 },
	},
}

-- All nine reindeer ---------------------------------------------------------------
-- The approved race has SEVEN levels. Dasher and Prancer complete the famous
-- team of nine as friendly reindeer hitched to Santa's sleigh in the village
-- (owner decision, confirmed again for v0.6).
Config.VILLAGE_REINDEER = { "Dasher", "Prancer" }

-- Presents -----------------------------------------------------------------------
-- Every region has at least 14 places where a present can be. Nine are out at
-- any one time; when a present is opened, a new one appears somewhere else.
--   green : the shorter runs home. On the first level they are well away from
--           the reindeer; from the second level on, the reindeer naps in the
--           middle of its presents, so every present starts a real chase.
--   red   : deep in the region, beyond the reindeer. A long run home, but luckier.
--   gold  : right beside the sleeping reindeer. Riskiest, luckiest.
Config.GIFT_TIERS = { "green", "red", "gold" }
Config.GIFTS_OUT = { green = 5, red = 3, gold = 1 } -- how many of each are out at once
Config.GIFT_RETURN_SECONDS = 3 -- a new present appears this long after one is opened

-- Magic toys -----------------------------------------------------------------
-- Rarity decides how often a toy turns up. Red and gold presents hold the same
-- toys with better odds. All chances are provisional.
Config.RARITY_ORDER = { "Common", "Rare", "Epic", "Legendary", "Mythic" }
Config.RARITIES = {
	Common = { chance = 0.55, color = { 120, 200, 140 } },
	Rare = { chance = 0.28, color = { 90, 170, 255 } },
	Epic = { chance = 0.12, color = { 200, 130, 255 } },
	Legendary = { chance = 0.04, color = { 255, 205, 80 } },
	Mythic = { chance = 0.01, color = { 255, 110, 150 } },
}
Config.TIER_CHANCES = {
	green = { Common = 0.55, Rare = 0.28, Epic = 0.12, Legendary = 0.04, Mythic = 0.01 },
	red = { Common = 0.40, Rare = 0.34, Epic = 0.18, Legendary = 0.06, Mythic = 0.02 },
	gold = { Common = 0.22, Rare = 0.38, Epic = 0.26, Legendary = 0.10, Mythic = 0.04 },
}

-- Powers ---------------------------------------------------------------------------
-- A toy gives points in one or more powers. A power's level is its points,
-- up to the number of levels listed here. Finding the same toy (or another toy
-- with the same power) again makes that power stronger; a toy whose powers
-- are all at full strength gives back a heart instead.
-- "button" powers are used with an on-screen button and then need a rest.
-- Every power lasts for the current race only, and none of them can touch
-- another player: they only ever change your own running or the reindeer.
Config.POWER_ORDER = { "Zoom", "Dash", "Decoy", "Freeze", "Shield", "Swift", "HeadStart", "Trail", "Heart" }
Config.POWERS = {
	Zoom = {
		button = true,
		icon = "⚡",
		title = "ZOOM",
		how = "Tap to run super fast for a moment!",
		levels = {
			{ cooldown = 18, seconds = 2.0, speed = 5 },
			{ cooldown = 16, seconds = 2.4, speed = 6 },
			{ cooldown = 14, seconds = 2.8, speed = 7 },
		},
	},
	Dash = {
		button = true,
		icon = "💨",
		title = "DASH",
		how = "Tap to leap forward. Great for dodging!",
		levels = {
			{ cooldown = 14, seconds = 0.35, speed = 26 },
			{ cooldown = 12, seconds = 0.35, speed = 30 },
			{ cooldown = 10, seconds = 0.4, speed = 32 },
		},
	},
	Decoy = {
		button = true,
		icon = "🎭",
		title = "DECOY",
		how = "Tap to drop a decoy. The reindeer chases it instead of you!",
		levels = {
			{ cooldown = 40, seconds = 3.0 },
			{ cooldown = 34, seconds = 4.0 },
			{ cooldown = 28, seconds = 5.0 },
		},
	},
	Freeze = {
		button = true,
		icon = "❄",
		title = "SNOW FLURRY",
		how = "Tap to slow the reindeer down with a flurry of snow!",
		levels = {
			{ cooldown = 36, seconds = 2.5, factor = 0.5 },
			{ cooldown = 30, seconds = 3.0, factor = 0.45 },
			{ cooldown = 26, seconds = 3.5, factor = 0.4 },
		},
	},
	Shield = {
		icon = "🛡",
		title = "LUCKY SHIELD",
		how = "Blocks one catch all by itself! It comes back when you open a present.",
		levels = { { charges = 1 }, { charges = 2 } },
	},
	Swift = {
		icon = "👟",
		title = "SWIFT",
		how = "You run a little faster, always.",
		levels = { { speed = 0.3 }, { speed = 0.6 }, { speed = 0.9 }, { speed = 1.2 }, { speed = 1.5 } },
	},
	HeadStart = {
		icon = "🤫",
		title = "HEAD START",
		how = "The reindeer takes longer to wake up.",
		levels = { { grace = 0.25 }, { grace = 0.5 }, { grace = 0.75 }, { grace = 0.95 } },
	},
	Trail = {
		icon = "🛷",
		title = "TRAIL BOOTS",
		how = "You travel faster whenever you are not carrying a present.",
		levels = { { speed = 2 }, { speed = 4 }, { speed = 6 } },
	},
	Heart = {
		icon = "❤",
		title = "WARM HEART",
		how = "Gives back a heart you lost.",
		instant = true,
		levels = { {} },
	},
}

-- key, name, rarity, and the powers the toy gives ({ power, points } pairs).
-- 30 toys now; nothing else needs to change to add more (give a new toy a
-- picture in shared/ToyModels, or it borrows the Train's).
Config.TOYS = {
	-- Common (12)
	{ key = "Train", name = "Wind-up Train", rarity = "Common", gives = { { "Zoom", 1 } } },
	{ key = "Teddy", name = "Cuddly Teddy Bear", rarity = "Common", gives = { { "HeadStart", 1 } } },
	{ key = "Drum", name = "Little Toy Drum", rarity = "Common", gives = { { "Swift", 1 } } },
	{ key = "Top", name = "Spinning Top", rarity = "Common", gives = { { "Dash", 1 } } },
	{ key = "Yoyo", name = "Yo-Yo", rarity = "Common", gives = { { "Dash", 1 } } },
	{ key = "Ball", name = "Bouncy Ball", rarity = "Common", gives = { { "Zoom", 1 } } },
	{ key = "Blocks", name = "Alphabet Blocks", rarity = "Common", gives = { { "Swift", 1 } } },
	{ key = "Duck", name = "Rubber Duck", rarity = "Common", gives = { { "Trail", 1 } } },
	{ key = "Boat", name = "Little Sailboat", rarity = "Common", gives = { { "Trail", 1 } } },
	{ key = "Kite", name = "Paper Kite", rarity = "Common", gives = { { "Zoom", 1 } } },
	{ key = "Whistle", name = "Tin Whistle", rarity = "Common", gives = { { "HeadStart", 1 } } },
	{ key = "Car", name = "Racing Car", rarity = "Common", gives = { { "Swift", 1 } } },
	-- Rare (9)
	{ key = "SnowGlobe", name = "Magic Snow Globe", rarity = "Rare", gives = { { "Freeze", 1 } } },
	{ key = "JackBox", name = "Jolly Jack-in-the-Box", rarity = "Rare", gives = { { "Decoy", 1 } } },
	{ key = "Robot", name = "Clockwork Robot", rarity = "Rare", gives = { { "Decoy", 1 } } },
	{ key = "Rocket", name = "Toy Rocket", rarity = "Rare", gives = { { "Zoom", 2 } } },
	{ key = "Skates", name = "Ice Skates", rarity = "Rare", gives = { { "Dash", 2 } } },
	{ key = "Horse", name = "Rocking Horse", rarity = "Rare", gives = { { "Trail", 2 }, { "Swift", 1 } } },
	{ key = "MusicBox", name = "Music Box", rarity = "Rare", gives = { { "Freeze", 1 } } },
	{ key = "Cocoa", name = "Mug of Hot Cocoa", rarity = "Rare", gives = { { "Heart", 1 }, { "HeadStart", 1 } } },
	{ key = "Penguin", name = "Waddling Penguin", rarity = "Rare", gives = { { "HeadStart", 2 } } },
	-- Epic (5)
	{ key = "Sleigh", name = "Comet's Toy Sleigh", rarity = "Epic", gives = { { "Zoom", 3 } } },
	{ key = "Star", name = "North Star Wand", rarity = "Epic", gives = { { "Freeze", 2 } } },
	{ key = "Snowman", name = "Magic Snowman", rarity = "Epic", gives = { { "Decoy", 2 } } },
	{ key = "Mittens", name = "Lucky Mittens", rarity = "Epic", gives = { { "Shield", 1 } } },
	{ key = "Dragon", name = "Ice Dragon", rarity = "Epic", gives = { { "Dash", 3 } } },
	-- Legendary (3)
	{ key = "Nutcracker", name = "Golden Nutcracker", rarity = "Legendary", gives = { { "Shield", 2 }, { "Heart", 1 } } },
	{ key = "Bell", name = "Santa's Sleigh Bell", rarity = "Legendary", gives = { { "Zoom", 1 }, { "Dash", 1 }, { "Decoy", 1 }, { "Freeze", 1 } } },
	{ key = "Lantern", name = "Aurora Lantern", rarity = "Legendary", gives = { { "Freeze", 2 }, { "Shield", 1 } } },
	-- Mythic (1)
	{ key = "Sack", name = "Santa's Magic Sack", rarity = "Mythic", gives = { { "Zoom", 2 }, { "Dash", 2 }, { "Decoy", 2 }, { "Freeze", 2 }, { "Shield", 1 }, { "Heart", 1 } } },
}

-- World layout ---------------------------------------------------------------
-- One round world: the village in the middle, and one wedge-shaped region per
-- reindeer all the way round it. The village is the safe zone.
Config.VILLAGE_RADIUS = 84
Config.BASE_RING_RADIUS = 50 -- workshops stand on this ring, facing outwards
Config.BASE_SIZE = 20
Config.RING_ROAD_RADIUS = 74 -- clear ground between the workshops and the regions
Config.REGION_BORDER = 3 -- half the thickness of the borders between regions
Config.REGION_BOUNDS_MARGIN = 8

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
