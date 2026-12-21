--[[
	Reindeer Run - what is in each reindeer's region (pure data).

	Every region is a wedge that starts at the edge of the village and widens
	as it goes out. Things are placed with two numbers so that the same plan
	fits any size of wedge:
	    u : -1 (left edge) .. 1 (right edge), looking out from the village
	    v :  0 (village edge) .. 1 (far end)

	den      where the reindeer sleeps
	walls    { u1, v1, u2, v2, kind, gaps }  solid for everybody. gaps = places
	         along the wall (0..1) that are left out:
	             { t, "open" }   wide gap, for players and reindeer
	             { t, "crawl" }  narrow gap, a player fits, a reindeer does not
	         A wall whose two ends have the same u runs straight out from the
	         village. No part of a region may be shut off from the reindeer
	         completely: there is always a wide way in somewhere.
	blocks   { u, v, length, depth, turn, kind }  solid buildings
	hides    hiding places
	drifts   deep snow (players run slower)      { u, v, radius }
	slides   smooth ice (players run faster)     { u, v, radius }
	lanes    sledge runs: long strips of smooth ice, a quick way along or out of
	         a region for players (reindeer get nothing from them)
	         { u1, v1, u2, v2, half the width in studs }
	gifts    { u, v, tier } - 28 places where a present can be (13 green, 10 red,
	         5 gold). Half of them are out at any one time (Config.GIFTS_OUT).
	scatter  loose scenery that is solid: how many, and which kinds
	marks    big landmarks: { u, v, kind, radius } (solid, radius in studs)

	From v1.0 rc2 the regions are about 1.7 times as deep as before (well over
	twice the ground), with more walls to slip through, more ways round and
	presents spread over the whole of it. The further out a present is, the more
	walls lie between it and the village - and every wall has a gap that a
	player fits through and a reindeer does not.

	All of it is provisional and meant to be tuned after playtests.
]]

local Regions = {}

Regions.OPEN_GAP = 18 -- studs
Regions.CRAWL_GAP = 7

-- half the thickness of each kind of wall, in studs
Regions.WALL_HALF = {
	fence = 1.0,
	hedge = 2.2,
	rock = 3.5,
	thicket = 2.6,
	cave = 4.0,
	water = 5.0,
	curtain = 1.2,
}

Regions.THEMES = {
	-- 1. Comet: a wide open meadow. A paddock fence with plenty of gates, a sheep
	-- pen, an orchard hedge and a far fence. Easy to read: the presents nearest the
	-- village are a safe first try, and Comet sleeps a long way back.
	meadow = {
		den = { 0.05, 0.6 },
		walls = {
			{ -1, 0.27, 1, 0.27, "fence", { { 0.14, "open" }, { 0.32, "crawl" }, { 0.5, "open" }, { 0.68, "crawl" }, { 0.86, "open" } } },
			-- the sheep pen, on the left
			{ -1, 0.5, -0.3, 0.5, "fence", { { 0.25, "crawl" }, { 0.6, "open" } } },
			{ -0.3, 0.5, -0.3, 0.72, "fence", { { 0.5, "crawl" } } },
			-- the orchard hedge, on the right
			{ 0.35, 0.44, 0.95, 0.52, "hedge", { { 0.3, "crawl" }, { 0.75, "open" } } },
			-- the far fence
			{ -0.7, 0.78, 0.75, 0.78, "fence", { { 0.2, "open" }, { 0.5, "crawl" }, { 0.8, "open" } } },
		},
		blocks = {},
		hides = { { -0.8, 0.16 }, { 0.8, 0.18 }, { -0.62, 0.4 }, { 0.7, 0.36 }, { 0.92, 0.66 }, { -0.72, 0.9 }, { 0.3, 0.93 } },
		drifts = { { 0.42, 0.14, 10 }, { -0.22, 0.49, 11 }, { 0.55, 0.68, 12 } },
		slides = {},
		lanes = { { -0.9, 0.46, -0.86, 0.3, 4.5 }, { 0.9, 0.76, 0.88, 0.56, 4.5 } },
		gifts = {
			{ -0.7, 0.1, "green" },
			{ -0.25, 0.14, "green" },
			{ 0.2, 0.11, "green" },
			{ 0.65, 0.13, "green" },
			{ -0.9, 0.21, "green" },
			{ -0.45, 0.2, "green" },
			{ 0, 0.21, "green" },
			{ 0.45, 0.2, "green" },
			{ 0.9, 0.21, "green" },
			{ -0.85, 0.36, "green" },
			{ -0.35, 0.36, "green" },
			{ 0.3, 0.35, "green" },
			{ 0.85, 0.4, "green" },
			{ -0.6, 0.6, "red" },
			{ -0.9, 0.7, "red" },
			{ 0.62, 0.61, "red" },
			{ 0.38, 0.71, "red" },
			{ -0.12, 0.73, "red" },
			{ -0.5, 0.86, "red" },
			{ 0.08, 0.9, "red" },
			{ 0.52, 0.88, "red" },
			{ -0.9, 0.95, "red" },
			{ 0.92, 0.84, "red" },
			{ -0.1, 0.55, "gold" },
			{ 0.2, 0.55, "gold" },
			{ -0.1, 0.66, "gold" },
			{ 0.2, 0.66, "gold" },
			{ 0.05, 0.5, "gold" },
		},
		scatter = { count = 38, kinds = { "pine", "snowman", "haybale", "pine" } },
		marks = { { 0.74, 0.9, "barn", 9 }, { -0.6, 0.33, "windmill", 6 }, { 0.15, 0.41, "haystack", 5 } },
	},

	-- 2. Cupid: a gingerbread town. Streets and alleys between the houses, garden
	-- hedges at the front, fenced yards behind, and a hedge maze at the back. She
	-- naps in the town square with presents all round her.
	candy = {
		den = { 0, 0.44 },
		walls = {
			{ -1, 0.23, -0.22, 0.23, "hedge", { { 0.35, "open" }, { 0.8, "crawl" } } },
			{ 0.22, 0.23, 1, 0.23, "hedge", { { 0.2, "crawl" }, { 0.65, "open" } } },
			{ -1, 0.6, -0.18, 0.6, "fence", { { 0.25, "crawl" }, { 0.6, "open" } } },
			{ 0.18, 0.6, 1, 0.6, "fence", { { 0.4, "open" }, { 0.75, "crawl" } } },
			-- the hedge maze behind the sweet shops
			{ -0.75, 0.8, 0.75, 0.8, "hedge", { { 0.18, "crawl" }, { 0.5, "open" }, { 0.82, "crawl" } } },
			{ -0.38, 0.6, -0.38, 0.8, "hedge", { { 0.5, "crawl" } } },
			{ 0.38, 0.6, 0.38, 0.8, "hedge", { { 0.5, "crawl" } } },
		},
		blocks = {
			{ -0.6, 0.11, 16, 11, 0, "house" },
			{ 0.6, 0.11, 16, 11, 0, "house" },
			{ -0.78, 0.36, 15, 11, 90, "house" },
			{ -0.38, 0.34, 16, 11, 0, "house" },
			{ 0.38, 0.34, 16, 11, 0, "house" },
			{ 0.78, 0.36, 15, 11, 90, "house" },
			{ -0.6, 0.5, 16, 10, 0, "house" },
			{ 0.6, 0.5, 16, 10, 0, "house" },
			{ -0.62, 0.7, 16, 11, 0, "house" },
			{ 0, 0.7, 16, 10, 0, "house" },
			{ 0.62, 0.7, 16, 11, 0, "house" },
			{ -0.5, 0.92, 16, 10, 0, "house" },
			{ 0.5, 0.92, 16, 10, 0, "house" },
		},
		hides = { { -0.92, 0.15 }, { 0.92, 0.16 }, { -0.92, 0.52 }, { 0.92, 0.53 }, { 0, 0.63 }, { -0.2, 0.86 }, { 0.92, 0.72 } },
		drifts = { { 0.3, 0.07, 8 }, { -0.22, 0.54, 9 } },
		slides = { { 0, 0.27, 8 } },
		lanes = { { -0.93, 0.44, -0.9, 0.27, 4 }, { 0.62, 0.975, 0.95, 0.86, 4 } },
		gifts = {
			{ -0.3, 0.14, "green" },
			{ 0.3, 0.15, "green" },
			{ -0.88, 0.18, "green" },
			{ 0.88, 0.19, "green" },
			{ 0, 0.18, "green" },
			{ -0.58, 0.3, "green" },
			{ 0.58, 0.3, "green" },
			{ -0.15, 0.33, "green" },
			{ 0.16, 0.31, "green" },
			{ -0.95, 0.47, "green" },
			{ 0.95, 0.46, "green" },
			{ -0.36, 0.5, "green" },
			{ 0.36, 0.52, "green" },
			{ -0.8, 0.66, "red" },
			{ 0.8, 0.66, "red" },
			{ -0.2, 0.7, "red" },
			{ 0.22, 0.72, "red" },
			{ -0.9, 0.86, "red" },
			{ 0.9, 0.88, "red" },
			{ -0.25, 0.92, "red" },
			{ 0.25, 0.88, "red" },
			{ -0.72, 0.96, "red" },
			{ 0.72, 0.96, "red" },
			{ -0.14, 0.45, "gold" },
			{ 0.14, 0.43, "gold" },
			{ 0, 0.52, "gold" },
			{ -0.1, 0.37, "gold" },
			{ 0.1, 0.38, "gold" },
		},
		scatter = { count = 30, kinds = { "candy", "gumdrop", "lollipop", "candy" } },
		marks = { { 0, 0.1, "fountain", 5 }, { -0.88, 0.74, "candytower", 5 }, { 0, 0.94, "candytower", 6 } },
	},

	-- 3. Donner: a mountain path that zig-zags between rock walls. A reindeer has
	-- to go all the way round each wall; a player can squeeze through the cracks.
	-- He sleeps on the middle ledge.
	ridge = {
		den = { 0.15, 0.47 },
		walls = {
			{ -1, 0.2, 0.5, 0.2, "rock", { { 0.25, "crawl" }, { 0.65, "crawl" } } },
			{ -0.5, 0.38, 1, 0.38, "rock", { { 0.3, "crawl" }, { 0.72, "crawl" } } },
			{ -1, 0.56, 0.45, 0.56, "rock", { { 0.3, "crawl" }, { 0.7, "crawl" } } },
			{ -0.45, 0.74, 1, 0.74, "rock", { { 0.35, "crawl" }, { 0.8, "crawl" } } },
			{ -1, 0.9, 0.25, 0.9, "rock", { { 0.55, "crawl" } } },
		},
		blocks = {},
		hides = { { 0.85, 0.08 }, { -0.92, 0.33 }, { -0.9, 0.47 }, { 0.88, 0.65 }, { -0.88, 0.82 }, { 0.5, 0.96 }, { -0.85, 0.1 } },
		drifts = { { -0.35, 0.1, 9 }, { 0.7, 0.47, 9 }, { -0.3, 0.82, 10 } },
		slides = {},
		lanes = { { -0.35, 0.65, 0.82, 0.65, 4.5 }, { 0.92, 0.3, -0.28, 0.3, 4 } },
		gifts = {
			{ -0.6, 0.1, "green" },
			{ 0.1, 0.12, "green" },
			{ 0.62, 0.13, "green" },
			{ -0.65, 0.27, "green" },
			{ -0.2, 0.33, "green" },
			{ 0.3, 0.26, "green" },
			{ 0.78, 0.34, "green" },
			{ -0.75, 0.47, "green" },
			{ -0.35, 0.48, "green" },
			{ 0.55, 0.43, "green" },
			{ 0.85, 0.52, "green" },
			{ -0.14, 0.43, "green" },
			{ 0.52, 0.52, "green" },
			{ -0.85, 0.68, "red" },
			{ -0.25, 0.7, "red" },
			{ 0.2, 0.6, "red" },
			{ 0.7, 0.7, "red" },
			{ -0.6, 0.82, "red" },
			{ -0.05, 0.81, "red" },
			{ 0.45, 0.83, "red" },
			{ 0.85, 0.8, "red" },
			{ -0.5, 0.96, "red" },
			{ 0.15, 0.96, "red" },
			{ 0.03, 0.51, "gold" },
			{ 0.28, 0.44, "gold" },
			{ 0.16, 0.42, "gold" },
			{ 0.3, 0.52, "gold" },
			{ 0, 0.45, "gold" },
		},
		scatter = { count = 30, kinds = { "rock", "rock", "pine", "boulder" } },
		marks = { { -0.55, 0.62, "peak", 8 }, { 0.55, 0.25, "watchtower", 5 }, { 0.8, 0.92, "peak", 6 } },
	},

	-- 4. Vixen: thick woods. Thickets with hollow logs to crawl through, lots of
	-- hiding places, and a secret glade in the far corner. She dozes in the big
	-- clearing.
	woods = {
		den = { 0, 0.5 },
		walls = {
			{ -1, 0.2, -0.2, 0.23, "thicket", { { 0.3, "crawl" }, { 0.72, "open" } } },
			{ 0.2, 0.23, 1, 0.2, "thicket", { { 0.28, "open" }, { 0.7, "crawl" } } },
			{ -0.72, 0.4, 0.72, 0.4, "thicket", { { 0.15, "crawl" }, { 0.5, "crawl" }, { 0.85, "crawl" } } },
			{ -1, 0.62, -0.15, 0.62, "thicket", { { 0.35, "open" }, { 0.8, "crawl" } } },
			{ 0.15, 0.62, 1, 0.62, "thicket", { { 0.2, "crawl" }, { 0.65, "open" } } },
			-- the secret glade: hollow logs in, and one long way round for a reindeer
			{ -1, 0.79, -0.42, 0.79, "thicket", { { 0.5, "crawl" } } },
			{ -0.42, 0.79, -0.42, 0.99, "thicket", { { 0.3, "crawl" }, { 0.8, "open" } } },
			-- the bramble row
			{ 0.3, 0.82, 1, 0.82, "thicket", { { 0.3, "crawl" }, { 0.7, "open" } } },
		},
		blocks = {},
		hides = { { -0.6, 0.1 }, { 0.6, 0.11 }, { -0.9, 0.31 }, { 0.9, 0.31 }, { 0, 0.3 }, { -0.88, 0.52 }, { 0.88, 0.52 }, { 0, 0.72 }, { -0.9, 0.93 }, { 0.62, 0.93 } },
		drifts = { { 0, 0.12, 8 }, { 0.5, 0.72, 10 } },
		slides = {},
		lanes = { { 0.92, 0.58, 0.9, 0.27, 4 }, { -0.92, 0.58, -0.9, 0.27, 4 } },
		gifts = {
			{ -0.5, 0.27, "green" },
			{ 0.35, 0.12, "green" },
			{ 0, 0.21, "green" },
			{ -0.7, 0.31, "green" },
			{ -0.3, 0.32, "green" },
			{ 0.28, 0.31, "green" },
			{ 0.72, 0.3, "green" },
			{ -0.7, 0.5, "green" },
			{ -0.36, 0.53, "green" },
			{ 0.36, 0.5, "green" },
			{ 0.7, 0.52, "green" },
			{ -0.25, 0.45, "green" },
			{ 0.26, 0.56, "green" },
			{ -0.75, 0.7, "red" },
			{ -0.3, 0.7, "red" },
			{ 0.4, 0.7, "red" },
			{ 0.8, 0.72, "red" },
			{ -0.75, 0.88, "red" },
			{ -0.6, 0.96, "red" },
			{ 0.5, 0.9, "red" },
			{ 0.85, 0.92, "red" },
			{ -0.12, 0.86, "red" },
			{ 0.15, 0.95, "red" },
			{ -0.13, 0.52, "gold" },
			{ 0.13, 0.48, "gold" },
			{ 0, 0.58, "gold" },
			{ 0, 0.43, "gold" },
			{ 0.12, 0.56, "gold" },
		},
		scatter = { count = 60, kinds = { "pine", "pine", "stump", "pine", "mushroom" } },
		marks = { { 0.5, 0.3, "greattree", 6 }, { 0.1, 0.77, "treehouse", 5 }, { -0.18, 0.94, "greattree", 5 } },
	},

	-- 5. Nova: a cave. Three mouths at the front, a first cavern, and behind it
	-- three chambers with narrow cracks between them. She sleeps in the middle
	-- chamber, whose only wide door is at the back: a reindeer has a long way
	-- round, but her glowing antlers find anybody who hides for long.
	hollow = {
		den = { 0, 0.55 },
		walls = {
			{ -1, 0.18, 1, 0.18, "cave", { { 0.18, "open" }, { 0.36, "crawl" }, { 0.5, "open" }, { 0.64, "crawl" }, { 0.82, "open" } } },
			{ -0.62, 0.38, 0.62, 0.38, "cave", { { 0.34, "crawl" }, { 0.66, "crawl" } } },
			{ -0.34, 0.38, -0.34, 0.66, "cave", { { 0.55, "crawl" } } },
			{ 0.34, 0.38, 0.34, 0.66, "cave", { { 0.45, "crawl" } } },
			{ -1, 0.74, -0.12, 0.74, "cave", { { 0.3, "open" }, { 0.75, "crawl" } } },
			{ 0.12, 0.74, 1, 0.74, "cave", { { 0.25, "crawl" }, { 0.7, "open" } } },
			{ -0.5, 0.88, 0.5, 0.88, "cave", { { 0.5, "crawl" } } },
		},
		blocks = {},
		hides = { { -0.85, 0.09 }, { 0.85, 0.09 }, { -0.88, 0.5 }, { 0.88, 0.52 }, { 0.25, 0.81 }, { -0.92, 0.9 } },
		drifts = {},
		slides = { { 0, 0.28, 8 } },
		lanes = { { 0.9, 0.7, 0.88, 0.22, 4 }, { -0.9, 0.7, -0.88, 0.22, 4 } },
		gifts = {
			{ -0.52, 0.23, "green" },
			{ 0.14, 0.225, "green" },
			{ 0.52, 0.235, "green" },
			{ -0.72, 0.28, "green" },
			{ -0.35, 0.27, "green" },
			{ 0, 0.31, "green" },
			{ 0.35, 0.28, "green" },
			{ 0.72, 0.29, "green" },
			{ -0.6, 0.48, "green" },
			{ -0.75, 0.55, "green" },
			{ 0.6, 0.5, "green" },
			{ 0.78, 0.55, "green" },
			{ 0.5, 0.57, "green" },
			{ -0.6, 0.8, "red" },
			{ -0.88, 0.8, "red" },
			{ 0.6, 0.8, "red" },
			{ 0.88, 0.82, "red" },
			{ -0.05, 0.8, "red" },
			{ -0.3, 0.94, "red" },
			{ 0.3, 0.94, "red" },
			{ -0.7, 0.95, "red" },
			{ 0.75, 0.95, "red" },
			{ -0.5, 0.69, "red" },
			{ -0.14, 0.52, "gold" },
			{ 0.14, 0.5, "gold" },
			{ 0, 0.63, "gold" },
			{ -0.2, 0.44, "gold" },
			{ 0.2, 0.6, "gold" },
		},
		scatter = { count = 40, kinds = { "stalagmite", "crystal", "rock", "lantern" } },
		marks = { { 0, 0.96, "geode", 6 }, { 0.8, 0.44, "crystalspire", 5 }, { -0.6, 0.57, "crystalspire", 5 } },
		roof = { from = 0.18 },
	},

	-- 6. Blitzen: a frozen lake. Channels of open water with bridges (for
	-- everybody) and stepping stones (for players), smooth ice to slide on, and a
	-- far island behind a moat. He sleeps on the ice between the first two
	-- channels, with the golden presents round him.
	lake = {
		den = { 0, 0.33 },
		walls = {
			{ -1, 0.2, 1, 0.2, "water", { { 0.14, "open" }, { 0.32, "crawl" }, { 0.5, "open" }, { 0.68, "crawl" }, { 0.86, "open" } } },
			{ -1, 0.44, -0.22, 0.44, "water", { { 0.3, "crawl" }, { 0.7, "open" } } },
			{ 0.22, 0.44, 1, 0.44, "water", { { 0.3, "open" }, { 0.7, "crawl" } } },
			{ -1, 0.7, 1, 0.7, "water", { { 0.08, "crawl" }, { 0.27, "open" }, { 0.5, "crawl" }, { 0.73, "open" }, { 0.92, "crawl" } } },
			-- the moat round the far island
			{ -0.45, 0.86, 0.45, 0.86, "water", { { 0.5, "crawl" } } },
		},
		blocks = {},
		hides = { { 0.92, 0.32 }, { -0.92, 0.32 }, { -0.92, 0.57 }, { 0.92, 0.57 }, { 0.62, 0.8 }, { 0.3, 0.95 } },
		drifts = {},
		slides = { { -0.45, 0.1, 10 }, { 0.45, 0.11, 10 }, { 0, 0.32, 10 }, { -0.5, 0.8, 10 }, { 0.5, 0.92, 9 } },
		lanes = { { -0.8, 0.62, -0.3, 0.51, 4.5 }, { 0.8, 0.62, 0.3, 0.51, 4.5 } },
		gifts = {
			{ -0.62, 0.12, "green" },
			{ 0, 0.11, "green" },
			{ 0.62, 0.12, "green" },
			{ -0.7, 0.3, "green" },
			{ -0.4, 0.36, "green" },
			{ -0.4, 0.25, "green" },
			{ 0.4, 0.36, "green" },
			{ 0.7, 0.3, "green" },
			{ 0.45, 0.25, "green" },
			{ -0.75, 0.54, "green" },
			{ -0.45, 0.62, "green" },
			{ 0.45, 0.62, "green" },
			{ 0.75, 0.54, "green" },
			{ -0.8, 0.78, "red" },
			{ -0.5, 0.8, "red" },
			{ 0, 0.78, "red" },
			{ 0.42, 0.78, "red" },
			{ 0.82, 0.8, "red" },
			{ -0.2, 0.93, "red" },
			{ 0.1, 0.92, "red" },
			{ -0.8, 0.93, "red" },
			{ 0.8, 0.94, "red" },
			{ 0.55, 0.92, "red" },
			{ -0.15, 0.28, "gold" },
			{ 0.16, 0.3, "gold" },
			{ 0, 0.4, "gold" },
			{ -0.17, 0.38, "gold" },
			{ 0.15, 0.39, "gold" },
		},
		scatter = { count = 34, kinds = { "crystal", "icerock", "crystal", "pine" } },
		marks = { { 0.3, 0.1, "lighthouse", 5 }, { -0.52, 0.27, "igloo", 5 }, { 0.62, 0.64, "igloo", 5 }, { -0.5, 0.95, "lighthouse", 5 } },
	},

	-- 7. Dancer: the Starlight Stage. The front curtain, the main stage with its
	-- two wings, the back curtain, and behind it the dressing rooms and prop
	-- stores. Giant presents, bright lights. She rests centre stage.
	stage = {
		den = { 0, 0.38 },
		walls = {
			{ -1, 0.17, 1, 0.17, "curtain", { { 0.1, "crawl" }, { 0.3, "open" }, { 0.5, "crawl" }, { 0.7, "open" }, { 0.9, "crawl" } } },
			-- the wings
			{ -0.55, 0.17, -0.55, 0.47, "curtain", { { 0.55, "crawl" } } },
			{ 0.55, 0.17, 0.55, 0.47, "curtain", { { 0.55, "crawl" } } },
			{ -1, 0.55, 1, 0.55, "curtain", { { 0.12, "open" }, { 0.33, "crawl" }, { 0.5, "open" }, { 0.67, "crawl" }, { 0.88, "open" } } },
			-- backstage: dressing rooms and prop stores
			{ -0.85, 0.72, -0.12, 0.72, "curtain", { { 0.5, "crawl" } } },
			{ 0.12, 0.72, 0.85, 0.72, "curtain", { { 0.5, "crawl" } } },
			{ 0, 0.61, 0, 0.84, "curtain", { { 0.5, "crawl" } } },
			{ -1, 0.88, -0.3, 0.88, "curtain", { { 0.45, "open" } } },
			{ 0.3, 0.88, 1, 0.88, "curtain", { { 0.55, "open" } } },
		},
		blocks = {},
		hides = { { -0.85, 0.08 }, { 0.85, 0.08 }, { -0.8, 0.36 }, { 0.8, 0.36 }, { -0.92, 0.64 }, { 0.92, 0.64 }, { -0.33, 0.8 }, { 0.35, 0.95 } },
		drifts = {},
		slides = { { 0, 0.08, 8 } },
		lanes = { { -0.9, 0.5, -0.88, 0.22, 4 }, { 0.9, 0.5, 0.88, 0.22, 4 } },
		gifts = {
			{ -0.2, 0.205, "green" },
			{ 0.2, 0.21, "green" },
			{ 0.45, 0.33, "green" },
			{ -0.35, 0.25, "green" },
			{ 0.35, 0.25, "green" },
			{ -0.42, 0.42, "green" },
			{ 0.42, 0.44, "green" },
			{ 0, 0.24, "green" },
			{ 0, 0.5, "green" },
			{ -0.72, 0.27, "green" },
			{ 0.72, 0.26, "green" },
			{ -0.72, 0.45, "green" },
			{ 0.72, 0.46, "green" },
			{ -0.6, 0.63, "red" },
			{ -0.25, 0.64, "red" },
			{ 0.25, 0.64, "red" },
			{ 0.6, 0.63, "red" },
			{ -0.55, 0.8, "red" },
			{ -0.14, 0.8, "red" },
			{ 0.2, 0.8, "red" },
			{ 0.6, 0.8, "red" },
			{ -0.6, 0.95, "red" },
			{ 0.68, 0.95, "red" },
			{ -0.13, 0.38, "gold" },
			{ 0.13, 0.36, "gold" },
			{ 0, 0.45, "gold" },
			{ 0, 0.31, "gold" },
			{ 0.14, 0.44, "gold" },
		},
		scatter = { count = 36, kinds = { "giftbox", "candy", "crystal", "starpost" } },
		marks = { { 0, 0.95, "bandstand", 7 }, { -0.3, 0.34, "giantgift", 5 }, { 0.3, 0.5, "giantgift", 5 }, { -0.8, 0.8, "giantgift", 5 } },
	},
}

return Regions
