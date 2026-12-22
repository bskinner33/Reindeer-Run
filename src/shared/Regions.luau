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
	gifts    { u, v, tier } - 40 places where a present can be (16 green, 14 red,
	         10 gold). Half of them are out at any one time (Config.GIFTS_OUT).
	         Every one is in the reindeer's danger zone: see Config.GIFT_TIERS.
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
	-- 1. Comet: Sleepy Meadow, a farm. She sleeps in the middle of the Great
	-- Pasture with her presents in a ring round her; the sheep pen and the orchard
	-- are ways home on either side (a stile is a short cut for players only). Beyond
	-- the back fence is the far field, and at the very end the barn yard.
	meadow = {
		den = { 0, 0.4 },
		walls = {
			-- the paddock fence along the front: three gates and two stiles
			{ -1, 0.17, 1, 0.17, "fence", { { 0.15, "open" }, { 0.32, "crawl" }, { 0.5, "open" }, { 0.68, "crawl" }, { 0.85, "open" } } },
			-- the sheep pen, on the left
			{ -1, 0.3, -0.62, 0.3, "fence", { { 0.5, "crawl" } } },
			{ -0.62, 0.3, -0.62, 0.52, "fence", { { 0.3, "open" }, { 0.75, "crawl" } } },
			{ -1, 0.52, -0.62, 0.52, "fence", { { 0.5, "open" } } },
			-- the orchard hedge, on the right
			{ 0.6, 0.28, 0.6, 0.56, "hedge", { { 0.25, "crawl" }, { 0.7, "open" } } },
			-- the back fence, with a wide way through in the middle
			{ -1, 0.66, -0.2, 0.66, "fence", { { 0.3, "open" }, { 0.7, "crawl" } } },
			{ 0.2, 0.66, 1, 0.66, "fence", { { 0.3, "crawl" }, { 0.7, "open" } } },
			-- the barn yard
			{ -0.45, 0.88, 0.45, 0.88, "fence", { { 0.2, "crawl" }, { 0.5, "open" }, { 0.8, "crawl" } } },
		},
		blocks = {},
		hides = { { -0.75, 0.23 }, { 0.75, 0.23 }, { -0.82, 0.42 }, { 0.92, 0.42 }, { -0.5, 0.72 }, { 0.55, 0.71 }, { -0.25, 0.93 }, { 0.85, 0.88 } },
		drifts = { { -0.3, 0.25, 10 }, { 0.36, 0.6, 12 }, { 0.18, 0.78, 11 } },
		slides = { { 0, 0.6, 11 } },
		lanes = { { 0.78, 0.58, 0.78, 0.22, 4.5 }, { -0.3, 0.86, -0.12, 0.7, 4.5 } },
		gifts = {
			-- green: a ring round the sleeping reindeer
			{ -0.373, 0.319, "green" },
			{ 0.373, 0.319, "green" },
			{ -0.471, 0.389, "green" },
			{ 0.466, 0.396, "green" },
			{ -0.358, 0.479, "green" },
			{ 0.355, 0.486, "green" },
			{ 0, 0.292, "green" },
			{ 0, 0.521, "green" },
			{ -0.234, 0.257, "green" },
			{ 0.234, 0.257, "green" },
			{ -0.524, 0.347, "green" },
			{ 0.53, 0.354, "green" },
			{ -0.483, 0.4375, "green" },
			{ 0.479, 0.444, "green" },
			{ -0.185, 0.542, "green" },
			{ 0.202, 0.545, "green" },
			-- red: beyond her, out to the back fence and into the far field
			{ -0.191, 0.597, "red" },
			{ 0.21, 0.59, "red" },
			{ -0.509, 0.618, "red" },
			{ 0.523, 0.625, "red" },
			{ 0, 0.681, "red" },
			{ -0.293, 0.712, "red" },
			{ 0.306, 0.722, "red" },
			{ -0.66, 0.694, "red" },
			{ 0.667, 0.708, "red" },
			{ -0.881, 0.583, "red" },
			{ 0.885, 0.597, "red" },
			{ 0, 0.792, "red" },
			{ -0.33, 0.806, "red" },
			{ 0.473, 0.826, "red" },
			-- gold: right beside her, and the treasure at the far end
			{ -0.101, 0.385, "gold" },
			{ 0.098, 0.413, "gold" },
			{ -0.053, 0.434, "gold" },
			{ 0.07, 0.365, "gold" },
			{ -0.128, 0.931, "gold" },
			{ 0.141, 0.924, "gold" },
			{ -0.774, 0.896, "gold" },
			{ 0.783, 0.903, "gold" },
			{ 0, 0.835, "gold" },
			{ 0.414, 0.951, "gold" },
		},
		scatter = { count = 60, kinds = { "pine", "snowman", "haybale", "pine" } },
		marks = { { 0, 0.955, "barn", 9 }, { -0.55, 0.76, "windmill", 6 }, { -0.265, 0.41, "haystack", 5 }, { 0.5, 0.75, "haystack", 5 } },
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
		avoid = { { -0.320, 0.459 } },
		gifts = {
			-- (laid out by tools/place_presents.py from the walls, buildings and landmarks above)
			-- green: a ring round the sleeping reindeer
			{ 0.337, 0.420, "green" },
			{ 0.421, 0.382, "green" },
			{ 0.172, 0.344, "green" },
			{ 0.146, 0.306, "green" },
			{ -0.070, 0.334, "green" },
			{ -0.215, 0.315, "green" },
			{ -0.319, 0.392, "green" },
			{ -0.441, 0.401, "green" },
			{ -0.426, 0.478, "green" },
			{ -0.325, 0.516, "green" },
			{ -0.187, 0.525, "green" },
			{ -0.101, 0.573, "green" },
			{ 0.078, 0.545, "green" },
			{ 0.207, 0.554, "green" },
			{ 0.246, 0.506, "green" },
			{ 0.398, 0.478, "green" },
			-- red: beyond the bed, out to the far end
			{ 0.366, 0.965, "red" },
			{ -1.043, 0.525, "red" },
			{ 1.043, 0.525, "red" },
			{ -0.732, 0.936, "red" },
			{ 0.732, 0.936, "red" },
			{ -0.326, 0.717, "red" },
			{ 0.323, 0.726, "red" },
			{ -1.050, 0.793, "red" },
			{ 1.050, 0.793, "red" },
			{ 0.901, 0.411, "red" },
			{ -0.647, 0.621, "red" },
			{ 0.647, 0.621, "red" },
			{ -0.976, 0.401, "red" },
			{ -0.105, 0.965, "red" },
			-- gold: right beside the bed, and the treasure at the far end
			{ 0, 0.411, "gold" },
			{ -0.119, 0.439, "gold" },
			{ 0, 0.478, "gold" },
			{ 0.119, 0.439, "gold" },
			{ -1.064, 0.965, "gold" },
			{ 1.064, 0.965, "gold" },
			{ 0, 0.831, "gold" },
			{ -0.711, 0.755, "gold" },
			{ 0.711, 0.755, "gold" },
			{ -0.366, 0.965, "gold" },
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
		avoid = { { 0.538, 0.406 }, { 0.604, 0.432 }, { 0.353, 0.706 }, { -1.048, 0.812 }, { -1.050, 0.635 }, { -0.424, 0.829 }, { -0.728, 0.759 }, { -0.343, 0.971 }, { 0.169, 0.326 }, { 0.327, 0.971 }, { -0.290, 0.847 }, { -1.052, 0.847 }, { -0.821, 0.741 }, { 0.000, 0.335 }, { -0.261, 0.971 }, { -1.063, 0.759 }, { -0.666, 0.794 }, { 0.333, 0.335 }, { 1.066, 0.794 }, { -0.797, 0.874 }, { -1.062, 0.971 }, { -0.987, 0.715 } },
		gifts = {
			-- (laid out by tools/place_presents.py from the walls, buildings and landmarks above)
			-- green: a ring round the sleeping reindeer
			{ 0.477, 0.450, "green" },
			{ 0.388, 0.406, "green" },
			{ -0.118, 0.415, "green" },
			{ -0.252, 0.450, "green" },
			{ -0.160, 0.485, "green" },
			{ -0.205, 0.521, "green" },
			{ 0.383, 0.521, "green" },
			{ 0.529, 0.494, "green" },
			{ -0.025, 0.529, "green" },
			{ -0.269, 0.406, "green" },
			{ 0.428, 0.485, "green" },
			{ 0.480, 0.529, "green" },
			{ -0.140, 0.450, "green" },
			{ -0.267, 0.485, "green" },
			{ 0.184, 0.609, "green" },
			{ 0.303, 0.529, "green" },
			-- red: beyond the bed, out to the far end
			{ -1.041, 0.468, "red" },
			{ 0.408, 0.971, "red" },
			{ -0.477, 0.706, "red" },
			{ 1.053, 0.556, "red" },
			{ -0.147, 0.971, "red" },
			{ -0.433, 0.476, "red" },
			{ 0.746, 0.953, "red" },
			{ 0.657, 0.468, "red" },
			{ 0.345, 0.785, "red" },
			{ 0.134, 0.944, "red" },
			{ -0.151, 0.671, "red" },
			{ -0.805, 0.609, "red" },
			{ 1.006, 0.432, "red" },
			{ 0.670, 0.635, "red" },
			-- gold: right beside the bed, and the treasure at the far end
			{ 0.142, 0.441, "gold" },
			{ 0.055, 0.468, "gold" },
			{ 0.131, 0.503, "gold" },
			{ 0.246, 0.468, "gold" },
			{ -0.132, 0.803, "gold" },
			{ 1.069, 0.962, "gold" },
			{ 0, 0.803, "gold" },
			{ 0.702, 0.768, "gold" },
			{ -0.490, 0.971, "gold" },
			{ 0.132, 0.803, "gold" },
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
		avoid = { { 0.000, 0.525 }, { 0.000, 0.800 } },
		gifts = {
			-- (laid out by tools/place_presents.py from the walls, buildings and landmarks above)
			-- green: a ring round the sleeping reindeer
			{ 0.284, 0.483, "green" },
			{ 0.333, 0.433, "green" },
			{ 0.196, 0.425, "green" },
			{ -0.224, 0.425, "green" },
			{ -0.271, 0.450, "green" },
			{ -0.370, 0.467, "green" },
			{ -0.272, 0.517, "green" },
			{ -0.279, 0.567, "green" },
			{ -0.161, 0.575, "green" },
			{ -0.088, 0.617, "green" },
			{ 0.045, 0.592, "green" },
			{ 0.226, 0.592, "green" },
			{ 0.211, 0.558, "green" },
			{ 0.339, 0.533, "green" },
			{ 0.130, 0.625, "green" },
			{ -0.392, 0.525, "green" },
			-- red: beyond the bed, out to the far end
			{ 0.405, 0.975, "red" },
			{ 1.050, 0.508, "red" },
			{ -1.053, 0.525, "red" },
			{ -0.784, 0.917, "red" },
			{ 0.784, 0.917, "red" },
			{ -0.342, 0.750, "red" },
			{ 0.350, 0.783, "red" },
			{ 1.050, 0.783, "red" },
			{ -1.067, 0.767, "red" },
			{ -0.124, 0.975, "red" },
			{ 0.575, 0.642, "red" },
			{ 0.141, 0.967, "red" },
			{ -0.618, 0.642, "red" },
			{ 1.044, 0.642, "red" },
			-- gold: right beside the bed, and the treasure at the far end
			{ 0, 0.467, "gold" },
			{ -0.101, 0.500, "gold" },
			{ 0.101, 0.500, "gold" },
			{ -0.078, 0.475, "gold" },
			{ -1.074, 0.975, "gold" },
			{ 1.074, 0.975, "gold" },
			{ 0, 0.842, "gold" },
			{ -0.742, 0.750, "gold" },
			{ 0.742, 0.750, "gold" },
			{ -0.405, 0.975, "gold" },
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
		avoid = { { 0.054, 0.433 }, { -0.235, 0.457 }, { 0.333, 0.971 }, { -1.064, 0.810 }, { 1.055, 0.802 }, { -0.062, 0.947 }, { -1.061, 0.971 }, { -0.707, 0.770 }, { 0.707, 0.770 }, { -0.333, 0.971 }, { -0.061, 0.666 }, { 0.189, 0.433 }, { 1.061, 0.971 }, { -1.073, 0.922 }, { 1.073, 0.922 }, { -0.625, 0.786 }, { 1.017, 0.714 }, { 1.056, 0.626 }, { -1.067, 0.842 }, { -0.985, 0.971 }, { 1.070, 0.890 }, { -1.064, 0.706 }, { -0.795, 0.866 }, { 1.033, 0.770 }, { -0.458, 0.963 } },
		gifts = {
			-- (laid out by tools/place_presents.py from the walls, buildings and landmarks above)
			-- green: a ring round the sleeping reindeer
			{ 0.261, 0.529, "green" },
			{ 0.303, 0.481, "green" },
			{ 0.153, 0.473, "green" },
			{ -0.052, 0.457, "green" },
			{ -0.128, 0.473, "green" },
			{ -0.223, 0.497, "green" },
			{ -0.315, 0.513, "green" },
			{ -0.248, 0.570, "green" },
			{ -0.256, 0.618, "green" },
			{ -0.127, 0.626, "green" },
			{ -0.021, 0.634, "green" },
			{ 0.084, 0.634, "green" },
			{ 0.164, 0.650, "green" },
			{ 0.219, 0.594, "green" },
			{ 0.310, 0.586, "green" },
			{ 0.040, 0.674, "green" },
			-- red: beyond the bed, out to the far end
			{ -0.460, 0.553, "red" },
			{ -1.039, 0.497, "red" },
			{ 0.580, 0.770, "red" },
			{ -0.490, 0.770, "red" },
			{ 0.106, 0.971, "red" },
			{ -0.581, 0.545, "red" },
			{ 0.783, 0.529, "red" },
			{ 0.751, 0.882, "red" },
			{ -0.676, 0.626, "red" },
			{ -0.172, 0.930, "red" },
			{ 0.286, 0.850, "red" },
			{ 0.581, 0.545, "red" },
			{ 0.575, 0.650, "red" },
			{ 0.460, 0.553, "red" },
			-- gold: right beside the bed, and the treasure at the far end
			{ 0, 0.521, "gold" },
			{ -0.092, 0.553, "gold" },
			{ 0, 0.578, "gold" },
			{ 0.092, 0.553, "gold" },
			{ 0.105, 0.802, "gold" },
			{ -0.141, 0.802, "gold" },
			{ -0.018, 0.802, "gold" },
			{ 0.455, 0.971, "gold" },
			{ -0.139, 0.682, "gold" },
			{ 0.034, 0.850, "gold" },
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
		avoid = { { -0.166, 0.404 }, { -0.052, 0.443 }, { 0.054, 0.420 }, { 0.259, 0.381 }, { 0.418, 0.358 }, { 1.053, 0.490 }, { 0.354, 0.972 }, { 0.370, 0.630 }, { 0.727, 0.940 }, { 1.058, 0.808 }, { -1.063, 0.972 }, { 1.070, 0.964 }, { 0.000, 0.801 }, { 0.738, 0.754 }, { -0.354, 0.972 }, { 0.187, 0.427 }, { -0.183, 0.443 }, { 0.925, 0.513 }, { -0.428, 0.972 }, { -0.260, 0.653 }, { 0.384, 0.832 }, { -0.747, 0.909 }, { -0.118, 0.972 }, { 0.192, 0.972 }, { -0.317, 0.832 }, { -0.989, 0.972 }, { 1.075, 0.925 }, { 0.502, 0.972 }, { 0.859, 0.738 }, { 1.046, 0.528 }, { 0.428, 0.972 }, { 1.055, 0.777 }, { -1.055, 0.777 }, { 0.989, 0.972 }, { -0.033, 0.832 }, { -0.635, 0.972 }, { -0.561, 0.972 }, { -1.060, 0.738 }, { -0.186, 0.816 }, { 0.322, 0.925 }, { 0.173, 0.793 }, { -1.075, 0.925 }, { 1.073, 0.894 }, { 1.005, 0.738 }, { 0.560, 0.365 }, { -0.086, 0.801 }, { 1.050, 0.560 }, { -0.117, 0.832 }, { 0.086, 0.801 }, { 0.620, 0.972 } },
		gifts = {
			-- (laid out by tools/place_presents.py from the walls, buildings and landmarks above)
			-- green: a ring round the sleeping reindeer
			{ 0.356, 0.311, "green" },
			{ 0.424, 0.264, "green" },
			{ 0.215, 0.256, "green" },
			{ 0.151, 0.233, "green" },
			{ -0.074, 0.241, "green" },
			{ -0.301, 0.233, "green" },
			{ -0.338, 0.288, "green" },
			{ -0.466, 0.295, "green" },
			{ -0.333, 0.350, "green" },
			{ -0.337, 0.396, "green" },
			{ 0.365, 0.396, "green" },
			{ 0.307, 0.342, "green" },
			{ -0.497, 0.334, "green" },
			{ 0.504, 0.326, "green" },
			{ -0.431, 0.256, "green" },
			{ -0.212, 0.264, "green" },
			-- red: beyond the bed, out to the far end
			{ -1.055, 0.505, "red" },
			{ -0.020, 0.661, "red" },
			{ 0.499, 0.404, "red" },
			{ -0.661, 0.326, "red" },
			{ 0.661, 0.326, "red" },
			{ 0.478, 0.583, "red" },
			{ -0.471, 0.404, "red" },
			{ -0.482, 0.575, "red" },
			{ 1.038, 0.396, "red" },
			{ -0.560, 0.365, "red" },
			{ 0.126, 0.466, "red" },
			{ 0, 0.474, "red" },
			{ -1.032, 0.365, "red" },
			{ 0.024, 0.513, "red" },
			-- gold: right beside the bed, and the treasure at the far end
			{ 0, 0.303, "gold" },
			{ -0.126, 0.326, "gold" },
			{ 0, 0.358, "gold" },
			{ 0.126, 0.326, "gold" },
			{ 0, 0.972, "gold" },
			{ 0, 0.606, "gold" },
			{ -0.149, 0.598, "gold" },
			{ -0.585, 0.769, "gold" },
			{ 0.545, 0.777, "gold" },
			{ 0.149, 0.598, "gold" },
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
		avoid = { { -0.307, 0.445 }, { 0.100, 0.460 }, { 0.235, 0.430 }, { 0.403, 0.972 }, { -0.744, 0.957 }, { 1.032, 0.354 }, { -1.032, 0.354 }, { -1.061, 0.633 }, { 0.000, 0.859 }, { -0.721, 0.754 }, { -0.209, 0.430 }, { -0.152, 0.452 }, { -0.048, 0.490 }, { -0.374, 0.972 }, { 0.327, 0.829 }, { -0.698, 0.935 }, { -1.064, 0.663 }, { -0.915, 0.392 }, { -0.677, 0.972 }, { 0.942, 0.392 }, { 0.332, 0.445 }, { -0.308, 0.837 }, { -0.592, 0.528 }, { -1.051, 0.807 } },
		gifts = {
			-- (laid out by tools/place_presents.py from the walls, buildings and landmarks above)
			-- green: a ring round the sleeping reindeer
			{ 0.320, 0.362, "green" },
			{ 0.378, 0.317, "green" },
			{ 0.192, 0.309, "green" },
			{ 0.103, 0.271, "green" },
			{ -0.066, 0.294, "green" },
			{ -0.267, 0.286, "green" },
			{ -0.319, 0.309, "green" },
			{ -0.418, 0.347, "green" },
			{ -0.301, 0.399, "green" },
			{ 0.223, 0.467, "green" },
			{ -0.035, 0.264, "green" },
			{ 0.379, 0.407, "green" },
			{ -0.168, 0.490, "green" },
			{ 0.071, 0.497, "green" },
			{ -0.025, 0.452, "green" },
			{ -0.449, 0.384, "green" },
			-- red: beyond the bed, out to the far end
			{ -1.048, 0.528, "red" },
			{ 1.046, 0.513, "red" },
			{ 0.223, 0.701, "red" },
			{ -0.283, 0.686, "red" },
			{ -0.446, 0.972, "red" },
			{ 0.502, 0.422, "red" },
			{ 1.051, 0.807, "red" },
			{ 0.554, 0.580, "red" },
			{ 0.505, 0.384, "red" },
			{ 0.783, 0.942, "red" },
			{ 1.063, 0.648, "red" },
			{ -0.541, 0.407, "red" },
			{ 0.300, 0.867, "red" },
			{ -0.812, 0.942, "red" },
			-- gold: right beside the bed, and the treasure at the far end
			{ 0, 0.354, "gold" },
			{ -0.114, 0.377, "gold" },
			{ 0, 0.407, "gold" },
			{ 0.114, 0.377, "gold" },
			{ -1.065, 0.972, "gold" },
			{ 1.072, 0.965, "gold" },
			{ 0, 0.897, "gold" },
			{ 0.698, 0.761, "gold" },
			{ -0.665, 0.784, "gold" },
			{ 0.475, 0.972, "gold" },
		},
		scatter = { count = 36, kinds = { "giftbox", "candy", "crystal", "starpost" } },
		marks = { { 0, 0.95, "bandstand", 7 }, { -0.3, 0.34, "giantgift", 5 }, { 0.3, 0.5, "giantgift", 5 }, { -0.8, 0.8, "giantgift", 5 } },
	},
}

return Regions
