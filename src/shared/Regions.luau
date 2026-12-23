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
	crevasse = 5.0, -- a crack in the mountain: flat, like water (light passes over it)
	curtain = 1.2,
}

-- Walls that light passes over or through (Beacon's searchlight): everything
-- else that is solid, and every landmark and big piece of scenery, casts a shadow
-- somebody can stand in.
Regions.SEE_THROUGH = { fence = true, water = true, crevasse = true }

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
		avoid = { { 0.306, 0.722 }, { 0.141, 0.924 } },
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
			{ -0.630, 0.490, "red" },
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
			{ 0.221, 0.688, "gold" },
			{ -0.774, 0.896, "gold" },
			{ 0.783, 0.903, "gold" },
			{ 0, 0.835, "gold" },
			{ 0.414, 0.951, "gold" },
		},
		scatter = { count = 47, kinds = { "pine", "snowman", "haybale", "pine" } },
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
			{ -0.72, 0.36, 15, 11, 90, "house" },
			{ -0.38, 0.34, 16, 11, 0, "house" },
			{ 0.38, 0.34, 16, 11, 0, "house" },
			{ 0.72, 0.36, 15, 11, 90, "house" },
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
			-- (laid out by tools/place_presents.py from the walls, buildings and landmarks above)
			-- green: a ring round the sleeping reindeer
			{ 0.450, 0.420, "green" },
			{ 0.570, 0.373, "green" },
			{ 0.293, 0.306, "green" },
			{ 0.098, 0.306, "green" },
			{ -0.093, 0.334, "green" },
			{ -0.293, 0.306, "green" },
			{ -0.426, 0.392, "green" },
			{ -0.589, 0.401, "green" },
			{ -0.427, 0.459, "green" },
			{ -0.388, 0.535, "green" },
			{ -0.250, 0.525, "green" },
			{ -0.135, 0.573, "green" },
			{ 0.105, 0.545, "green" },
			{ 0.276, 0.554, "green" },
			{ 0.329, 0.506, "green" },
			{ 0.537, 0.468, "green" },
			-- red: beyond the bed, out to the far end
			{ 1.022, 0.621, "red" },
			{ 0.028, 0.764, "red" },
			{ -1.011, 0.573, "red" },
			{ 1.048, 0.793, "red" },
			{ 0.673, 0.965, "red" },
			{ 0.302, 0.965, "red" },
			{ -0.309, 0.841, "red" },
			{ -1.047, 0.822, "red" },
			{ -0.354, 0.697, "red" },
			{ 0.552, 0.659, "red" },
			{ 0.998, 0.497, "red" },
			{ -1.042, 0.688, "red" },
			{ -1.010, 0.459, "red" },
			{ 0.795, 0.736, "red" },
			-- gold: right beside the bed, and the treasure at the far end
			{ 0, 0.411, "gold" },
			{ -0.159, 0.439, "gold" },
			{ 0, 0.478, "gold" },
			{ 0.159, 0.439, "gold" },
			{ -0.070, 0.965, "gold" },
			{ 1.052, 0.955, "gold" },
			{ -1.052, 0.955, "gold" },
			{ 0.545, 0.831, "gold" },
			{ -0.711, 0.774, "gold" },
			{ -0.557, 0.965, "gold" },
		},
		scatter = { count = 23, kinds = { "candy", "gumdrop", "lollipop", "candy" } },
		marks = { { 0, 0.1, "fountain", 5 }, { -0.88, 0.74, "candytower", 5 }, { 0, 0.94, "candytower", 6 } },
	},

	-- 3. Prancer: the Jingle Fairground (new in candidate 4). A fence with
	-- turnstiles along the front, the midway between two hedges, and the carousel
	-- square in the middle, fenced all round, where he naps with his presents in a
	-- ring round him. Market stalls to dodge behind, and the big top's yard at the
	-- far end. He never stops hopping, so the square's side gates matter.
	fair = {
		den = { 0, 0.47 },
		walls = {
			-- the fairground fence along the front: three turnstiles and two loose boards
			{ -1, 0.17, 1, 0.17, "fence", { { 0.15, "open" }, { 0.33, "crawl" }, { 0.5, "open" }, { 0.67, "crawl" }, { 0.85, "open" } } },
			-- the midway: a hedge on each side of the way to the square
			{ -0.42, 0.23, -0.42, 0.36, "hedge", { { 0.5, "crawl" } } },
			{ 0.42, 0.23, 0.42, 0.36, "hedge", { { 0.5, "crawl" } } },
			-- the carousel square: gates front and back, boards to squeeze through at the sides
			{ -0.64, 0.37, 0.64, 0.37, "fence", { { 0.2, "crawl" }, { 0.5, "open" }, { 0.8, "crawl" } } },
			{ -0.64, 0.37, -0.64, 0.58, "fence", { { 0.5, "open" } } },
			{ 0.64, 0.37, 0.64, 0.58, "fence", { { 0.5, "crawl" } } },
			{ -0.64, 0.58, 0.64, 0.58, "fence", { { 0.22, "open" }, { 0.55, "crawl" }, { 0.85, "crawl" } } },
			-- the hedge in front of the big top's yard
			{ -1, 0.74, -0.15, 0.74, "hedge", { { 0.35, "open" }, { 0.75, "crawl" } } },
			{ 0.15, 0.74, 1, 0.74, "hedge", { { 0.3, "crawl" }, { 0.65, "open" } } },
		},
		blocks = {
			-- market stalls
			{ -0.68, 0.27, 12, 7, 0, "stall" },
			{ 0.68, 0.27, 12, 7, 0, "stall" },
			{ 0.3, 0.8, 12, 7, 0, "stall" },
			{ 0.66, 0.66, 12, 7, 0, "stall" },
			{ -0.5, 0.86, 12, 7, 0, "stall" },
		},
		hides = { { -0.86, 0.09 }, { 0.86, 0.09 }, { 0, 0.3 }, { -0.86, 0.66 }, { 0.86, 0.47 }, { 0.3, 0.66 }, { 0.8, 0.9 } },
		drifts = { { 0.62, 0.3, 7 } },
		slides = { { -0.3, 0.3, 6 } },
		lanes = { { 0.92, 0.72, 0.9, 0.22, 4 }, { -0.92, 0.72, -0.9, 0.22, 4 } },
		avoid = { { 1.032, 0.615 } },
		gifts = {
			-- (laid out by tools/place_presents.py from the walls, buildings and landmarks above)
			-- green: a ring round the sleeping reindeer
			{ 0.422, 0.450, "green" },
			{ 0.498, 0.394, "green" },
			{ 0.332, 0.394, "green" },
			{ -0.332, 0.394, "green" },
			{ -0.399, 0.422, "green" },
			{ -0.551, 0.431, "green" },
			{ -0.397, 0.495, "green" },
			{ -0.404, 0.550, "green" },
			{ -0.200, 0.560, "green" },
			{ 0.133, 0.560, "green" },
			{ 0.300, 0.560, "green" },
			{ 0.349, 0.523, "green" },
			{ 0.499, 0.505, "green" },
			{ -0.591, 0.477, "green" },
			{ 0.622, 0.440, "green" },
			{ -0.033, 0.560, "green" },
			-- red: beyond the bed, out to the far end
			{ 0.539, 0.550, "red" },
			{ -0.081, 0.761, "red" },
			{ -1.022, 0.596, "red" },
			{ 0.581, 0.972, "red" },
			{ 1.038, 0.798, "red" },
			{ -1.047, 0.817, "red" },
			{ 0.259, 0.908, "red" },
			{ -0.319, 0.862, "red" },
			{ 0.286, 0.697, "red" },
			{ -0.438, 0.679, "red" },
			{ 1.011, 0.495, "red" },
			{ 0.619, 0.624, "red" },
			{ -1.022, 0.706, "red" },
			{ -1.023, 0.486, "red" },
			-- gold: right beside the bed, and the treasure at the far end
			{ 0, 0.440, "gold" },
			{ -0.150, 0.468, "gold" },
			{ 0, 0.505, "gold" },
			{ 0.150, 0.468, "gold" },
			{ -0.089, 0.972, "gold" },
			{ 1.058, 0.963, "gold" },
			{ -1.058, 0.963, "gold" },
			{ 0.550, 0.789, "gold" },
			{ -0.660, 0.780, "gold" },
			{ -0.581, 0.972, "gold" },
		},
		scatter = { count = 26, kinds = { "giftbox", "lantern", "snowman", "candy" } },
		marks = { { 0, 0.95, "bigtop", 8 }, { -0.25, 0.66, "carousel", 5 }, { 0.5, 0.86, "giantgift", 5 } },
	},

	-- 4. Donner: a mountain path that zig-zags between rock walls. A reindeer has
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
		avoid = { { 0.678, 0.406 }, { 1.042, 0.635 }, { -1.029, 0.803 }, { 1.011, 0.529 } },
		gifts = {
			-- (laid out by tools/place_presents.py from the walls, buildings and landmarks above)
			-- green: a ring round the sleeping reindeer
			{ 0.561, 0.450, "green" },
			{ -0.187, 0.450, "green" },
			{ 0.438, 0.406, "green" },
			{ -0.120, 0.406, "green" },
			{ -0.233, 0.424, "green" },
			{ -0.379, 0.441, "green" },
			{ -0.250, 0.485, "green" },
			{ -0.303, 0.529, "green" },
			{ 0.477, 0.521, "green" },
			{ 0.620, 0.512, "green" },
			{ -0.101, 0.529, "green" },
			{ 0.730, 0.468, "green" },
			{ -0.428, 0.485, "green" },
			{ 0.499, 0.485, "green" },
			{ -0.399, 0.406, "green" },
			{ 0.215, 0.609, "green" },
			-- red: beyond the bed, out to the far end
			{ -1.032, 0.591, "red" },
			{ 0.565, 0.971, "red" },
			{ -0.051, 0.776, "red" },
			{ -0.614, 0.476, "red" },
			{ 0.613, 0.565, "red" },
			{ 1.029, 0.803, "red" },
			{ -0.372, 0.671, "red" },
			{ 0.237, 0.865, "red" },
			{ -1.023, 0.468, "red" },
			{ -0.283, 0.874, "red" },
			{ 0.578, 0.662, "red" },
			{ -0.939, 0.706, "red" },
			{ 0.282, 0.971, "red" },
			{ -0.511, 0.521, "red" },
			-- gold: right beside the bed, and the treasure at the far end
			{ 0.152, 0.441, "gold" },
			{ 0.037, 0.468, "gold" },
			{ 0.139, 0.503, "gold" },
			{ 0.292, 0.468, "gold" },
			{ 0, 0.971, "gold" },
			{ -1.057, 0.953, "gold" },
			{ 1.057, 0.953, "gold" },
			{ -0.587, 0.785, "gold" },
			{ 0.587, 0.785, "gold" },
			{ -0.565, 0.971, "gold" },
		},
		scatter = { count = 23, kinds = { "rock", "rock", "pine", "boulder" } },
		marks = { { -0.55, 0.62, "peak", 8 }, { 0.55, 0.25, "watchtower", 5 }, { 0.8, 0.92, "peak", 6 } },
	},

	-- 5. Vixen: thick woods. Thickets with hollow logs to crawl through, lots of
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
		avoid = { { 0.000, 0.525 } },
		gifts = {
			-- (laid out by tools/place_presents.py from the walls, buildings and landmarks above)
			-- green: a ring round the sleeping reindeer
			{ 0.379, 0.483, "green" },
			{ 0.444, 0.433, "green" },
			{ 0.262, 0.425, "green" },
			{ -0.299, 0.425, "green" },
			{ -0.361, 0.450, "green" },
			{ -0.494, 0.467, "green" },
			{ -0.363, 0.517, "green" },
			{ -0.372, 0.567, "green" },
			{ -0.215, 0.575, "green" },
			{ -0.117, 0.617, "green" },
			{ 0.060, 0.592, "green" },
			{ 0.301, 0.592, "green" },
			{ 0.282, 0.558, "green" },
			{ 0.452, 0.533, "green" },
			{ -0.522, 0.525, "green" },
			{ 0.029, 0.633, "green" },
			-- red: beyond the bed, out to the far end
			{ -1.022, 0.642, "red" },
			{ 1.022, 0.592, "red" },
			{ -0.096, 0.800, "red" },
			{ -0.641, 0.975, "red" },
			{ -1.045, 0.817, "red" },
			{ 1.045, 0.792, "red" },
			{ 0.250, 0.867, "red" },
			{ -0.511, 0.692, "red" },
			{ -0.323, 0.925, "red" },
			{ 0.283, 0.733, "red" },
			{ -1.033, 0.508, "red" },
			{ 0.965, 0.483, "red" },
			{ 0.613, 0.658, "red" },
			{ 0.837, 0.900, "red" },
			-- gold: right beside the bed, and the treasure at the far end
			{ 0, 0.467, "gold" },
			{ -0.135, 0.500, "gold" },
			{ 0, 0.525, "gold" },
			{ 0.101, 0.500, "gold" },
			{ 0, 0.975, "gold" },
			{ -1.062, 0.967, "gold" },
			{ 1.062, 0.967, "gold" },
			{ 0.613, 0.783, "gold" },
			{ -0.594, 0.817, "gold" },
			{ 0.558, 0.975, "gold" },
		},
		scatter = { count = 47, kinds = { "pine", "pine", "stump", "pine", "mushroom" } },
		marks = { { 0.5, 0.3, "greattree", 6 }, { 0.1, 0.77, "treehouse", 5 }, { -0.18, 0.94, "greattree", 5 } },
	},

	-- 6. Dasher (from candidate 4; this was Nova's cave): a cave. Three mouths at
	-- the front, a first cavern, and behind it three chambers with narrow cracks
	-- between them. He sleeps in the middle chamber, whose only wide door is at the
	-- back: a reindeer has a long way round, but he sniffs out anybody who hides
	-- for long, and his dash is a long one.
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
		avoid = { { 0.072, 0.433 }, { -0.282, 0.449 }, { 0.219, 0.650 }, { -0.291, 0.850 }, { 0.712, 0.545 }, { -0.110, 0.425 }, { 0.564, 0.971 }, { 1.053, 0.778 }, { -1.044, 0.810 }, { 0.552, 0.553 }, { 0.546, 0.786 }, { -0.564, 0.971 }, { -1.031, 0.586 }, { 0.618, 0.666 }, { 0.841, 0.890 }, { 1.041, 0.602 }, { 0.501, 0.634 }, { -0.646, 0.778 }, { 0.647, 0.626 }, { 0.400, 0.674 }, { -0.286, 0.698 }, { -0.081, 0.666 }, { -0.217, 0.658 }, { 0.250, 0.930 }, { -0.081, 0.971 }, { 0.209, 0.690 }, { 0.253, 0.433 }, { -0.056, 0.626 } },
		gifts = {
			-- (laid out by tools/place_presents.py from the walls, buildings and landmarks above)
			-- green: a ring round the sleeping reindeer
			{ 0.267, 0.489, "green" },
			{ 0.172, 0.465, "green" },
			{ 0.172, 0.610, "green" },
			{ -0.070, 0.457, "green" },
			{ 0.221, 0.642, "green" },
			{ -0.267, 0.489, "green" },
			{ -0.298, 0.578, "green" },
			{ -0.281, 0.626, "green" },
			{ -0.169, 0.626, "green" },
			{ -0.135, 0.481, "green" },
			{ 0.055, 0.642, "green" },
			{ 0.027, 0.674, "green" },
			{ 0.292, 0.594, "green" },
			{ 0.284, 0.529, "green" },
			{ -0.284, 0.529, "green" },
			{ 0.034, 0.473, "green" },
			-- red: beyond the bed, out to the far end
			{ -0.647, 0.626, "red" },
			{ -0.501, 0.634, "red" },
			{ 0.525, 0.594, "red" },
			{ -0.678, 0.586, "red" },
			{ 0.069, 0.818, "red" },
			{ 0.678, 0.586, "red" },
			{ 0.498, 0.690, "red" },
			{ 0, 0.714, "red" },
			{ 0.335, 0.706, "red" },
			{ -1.038, 0.698, "red" },
			{ -0.156, 0.698, "red" },
			{ -0.645, 0.666, "red" },
			{ -0.525, 0.594, "red" },
			{ -0.744, 0.874, "red" },
			-- gold: right beside the bed, and the treasure at the far end
			{ 0, 0.521, "gold" },
			{ -0.123, 0.553, "gold" },
			{ 0, 0.578, "gold" },
			{ 0.123, 0.553, "gold" },
			{ -0.169, 0.770, "gold" },
			{ 1.061, 0.955, "gold" },
			{ -1.061, 0.955, "gold" },
			{ 0.169, 0.770, "gold" },
			{ 0, 0.770, "gold" },
			{ -0.400, 0.674, "gold" },
		},
		scatter = { count = 31, kinds = { "stalagmite", "crystal", "rock", "lantern" } },
		marks = { { 0, 0.96, "geode", 6 }, { 0.8, 0.44, "crystalspire", 5 }, { -0.6, 0.57, "crystalspire", 5 } },
		roof = { from = 0.18 },
	},

	-- 7. Blitzen: a frozen lake. Channels of open water with bridges (for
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
		avoid = { { -0.070, 0.443 }, { 0.072, 0.420 }, { 0.345, 0.381 }, { -1.042, 0.560 }, { 1.022, 0.552 }, { -1.058, 0.816 }, { -1.060, 0.972 }, { 1.060, 0.972 }, { -0.626, 0.785 }, { 0.678, 0.777 }, { -0.222, 0.404 }, { 1.043, 0.832 }, { 1.047, 0.668 }, { 0.510, 0.972 }, { -1.023, 0.412 }, { 0.000, 0.972 }, { 0.079, 0.668 }, { -0.569, 0.972 }, { 0.169, 0.466 }, { -0.636, 0.583 }, { -0.202, 0.466 }, { -0.107, 0.653 }, { 0.636, 0.583 }, { -0.135, 0.816 } },
		gifts = {
			-- (laid out by tools/place_presents.py from the walls, buildings and landmarks above)
			-- green: a ring round the sleeping reindeer
			{ 0.476, 0.311, "green" },
			{ 0.567, 0.264, "green" },
			{ 0.288, 0.256, "green" },
			{ 0.202, 0.233, "green" },
			{ -0.099, 0.241, "green" },
			{ -0.403, 0.233, "green" },
			{ -0.445, 0.295, "green" },
			{ -0.623, 0.295, "green" },
			{ -0.444, 0.350, "green" },
			{ -0.449, 0.396, "green" },
			{ 0.678, 0.288, "green" },
			{ 0.453, 0.233, "green" },
			{ -0.236, 0.264, "green" },
			{ 0.365, 0.412, "green" },
			{ 0.361, 0.288, "green" },
			{ 0.558, 0.358, "green" },
			-- red: beyond the bed, out to the far end
			{ -0.699, 0.373, "red" },
			{ 0.690, 0.381, "red" },
			{ -0.371, 0.466, "red" },
			{ 0.337, 0.466, "red" },
			{ -0.160, 0.505, "red" },
			{ -0.409, 0.575, "red" },
			{ 0, 0.474, "red" },
			{ 0.548, 0.412, "red" },
			{ 0.451, 0.552, "red" },
			{ 0.266, 0.832, "red" },
			{ 0, 0.513, "red" },
			{ -0.621, 0.412, "red" },
			{ 0.550, 0.668, "red" },
			{ -0.687, 0.661, "red" },
			-- gold: right beside the bed, and the treasure at the far end
			{ 0, 0.303, "gold" },
			{ -0.168, 0.326, "gold" },
			{ 0, 0.358, "gold" },
			{ 0.168, 0.326, "gold" },
			{ 0.186, 0.653, "gold" },
			{ 0, 0.606, "gold" },
			{ -0.199, 0.598, "gold" },
			{ 0.199, 0.598, "gold" },
			{ 0.394, 0.606, "gold" },
			{ -0.356, 0.630, "gold" },
		},
		scatter = { count = 27, kinds = { "crystal", "icerock", "crystal", "pine" } },
		marks = { { 0.3, 0.1, "lighthouse", 5 }, { -0.52, 0.27, "igloo", 5 }, { 0.62, 0.64, "igloo", 5 }, { -0.5, 0.95, "lighthouse", 5 } },
	},

	-- 8. Dancer: the Spotlight Stage. The front curtain, the main stage with its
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
		avoid = { { -0.409, 0.445 }, { 0.430, 0.626 }, { 0.129, 0.837 }, { 0.555, 0.972 }, { 1.050, 0.799 }, { -1.057, 0.814 }, { -0.551, 0.354 }, { -0.574, 0.972 }, { -0.387, 0.482 }, { -0.474, 0.595 }, { -0.255, 0.852 }, { 0.914, 0.701 }, { -0.506, 0.497 }, { 0.368, 0.520 }, { -0.368, 0.520 }, { -0.645, 0.482 } },
		gifts = {
			-- (laid out by tools/place_presents.py from the walls, buildings and landmarks above)
			-- green: a ring round the sleeping reindeer
			{ 0.427, 0.362, "green" },
			{ 0.505, 0.317, "green" },
			{ 0.256, 0.309, "green" },
			{ 0.138, 0.271, "green" },
			{ -0.088, 0.294, "green" },
			{ -0.356, 0.286, "green" },
			{ -0.444, 0.339, "green" },
			{ -0.233, 0.264, "green" },
			{ -0.402, 0.399, "green" },
			{ -0.047, 0.264, "green" },
			{ -0.202, 0.452, "green" },
			{ -0.064, 0.490, "green" },
			{ 0.133, 0.460, "green" },
			{ 0.297, 0.467, "green" },
			{ 0.314, 0.430, "green" },
			{ 0.505, 0.407, "green" },
			-- red: beyond the bed, out to the far end
			{ 1.031, 0.573, "red" },
			{ -1.031, 0.573, "red" },
			{ -0.074, 0.701, "red" },
			{ -0.219, 0.505, "red" },
			{ -0.533, 0.460, "red" },
			{ 0.545, 0.445, "red" },
			{ 0.186, 0.513, "red" },
			{ 0.031, 0.520, "red" },
			{ 0.452, 0.482, "red" },
			{ 0, 0.573, "red" },
			{ -1.022, 0.445, "red" },
			{ 1.011, 0.452, "red" },
			{ -1.046, 0.693, "red" },
			{ 0.645, 0.482, "red" },
			-- gold: right beside the bed, and the treasure at the far end
			{ 0, 0.354, "gold" },
			{ -0.152, 0.377, "gold" },
			{ 0, 0.407, "gold" },
			{ 0.152, 0.377, "gold" },
			{ -0.057, 0.972, "gold" },
			{ 1.065, 0.957, "gold" },
			{ -1.065, 0.957, "gold" },
			{ 0.567, 0.784, "gold" },
			{ -0.635, 0.784, "gold" },
			{ -0.083, 0.603, "gold" },
		},
		scatter = { count = 28, kinds = { "giftbox", "candy", "crystal", "starpost" } },
		marks = { { 0, 0.95, "bandstand", 7 }, { -0.3, 0.34, "giantgift", 5 }, { 0.3, 0.5, "giantgift", 5 }, { -0.8, 0.8, "giantgift", 5 } },
	},

	-- 9. Beacon: Starlight Summit (new in candidate 4), the last and hardest. A
	-- foothill ridge, then a crevasse crossed by two ice bridges (and a row of ice
	-- pillars, for players only), the lower slope with its standing stones, and
	-- Beacon's plateau between two crags. Behind him a second crevasse and, at the
	-- very top under the northern lights, the star field. His light cannot see
	-- through rock, crystal spires or boulders, nor into the ice caves: the way
	-- home is from shadow to shadow, and the bridges are where there is none.
	summit = {
		den = { 0, 0.55 },
		walls = {
			-- the foothill ridge: three passes and two cracks
			{ -1, 0.16, 1, 0.16, "rock", { { 0.16, "open" }, { 0.34, "crawl" }, { 0.5, "open" }, { 0.66, "crawl" }, { 0.84, "open" } } },
			-- the first crevasse: two ice bridges, and ice pillars to hop across in the middle
			{ -1, 0.31, 1, 0.31, "crevasse", { { 0.22, "open" }, { 0.5, "crawl" }, { 0.78, "open" } } },
			-- standing stones on the lower slope: shadow from the light
			{ -0.72, 0.4, -0.4, 0.4, "rock", {} },
			{ 0.4, 0.42, 0.72, 0.42, "rock", {} },
			-- the crags either side of the plateau, and two short ones behind it: the
			-- plateau is open to the front, so his light and his charge reach down the slope
			{ -0.52, 0.49, -0.52, 0.62, "rock", { { 0.5, "crawl" } } },
			{ 0.52, 0.49, 0.52, 0.62, "rock", { { 0.5, "crawl" } } },
			{ -0.52, 0.62, -0.3, 0.62, "rock", {} },
			{ 0.3, 0.62, 0.52, 0.62, "rock", {} },
			-- the second crevasse, behind the plateau: one bridge, two rows of pillars
			{ -1, 0.7, 1, 0.7, "crevasse", { { 0.2, "crawl" }, { 0.5, "open" }, { 0.8, "crawl" } } },
			-- the last ridge, below the star field
			{ -1, 0.85, -0.2, 0.85, "rock", { { 0.4, "open" }, { 0.8, "crawl" } } },
			{ 0.2, 0.85, 1, 0.85, "rock", { { 0.2, "crawl" }, { 0.6, "open" } } },
		},
		blocks = {},
		hides = { { -0.86, 0.08 }, { 0.86, 0.08 }, { 0, 0.24 }, { -0.86, 0.37 }, { 0.86, 0.37 }, { -0.8, 0.6 }, { 0.8, 0.62 }, { 0, 0.78 } },
		drifts = { { -0.3, 0.24, 7 }, { 0.5, 0.78, 8 } },
		slides = { { 0.3, 0.24, 7 } },
		lanes = { { 0.92, 0.66, 0.9, 0.36, 4 }, { -0.92, 0.66, -0.9, 0.36, 4 } },
		avoid = { { -0.417, 0.524 }, { -0.106, 0.619 }, { -0.076, 0.655 }, { 0.052, 0.633 }, { 0.153, 0.648 }, { 0.086, 0.816 }, { -0.297, 0.750 }, { 0.000, 0.575 }, { -0.065, 0.466 }, { -0.196, 0.459 }, { 0.271, 0.925 }, { 0.000, 0.524 }, { 1.064, 0.968 }, { -1.064, 0.968 }, { 0.595, 0.786 }, { 0.067, 0.444 }, { 0.169, 0.437 }, { 0.032, 0.466 }, { 1.047, 0.626 }, { 0.025, 0.670 }, { 0.386, 0.583 }, { 0.694, 0.546 }, { -0.982, 0.728 }, { -0.201, 0.663 }, { 0.251, 0.663 }, { 0.274, 0.590 }, { 0.556, 0.976 }, { 1.049, 0.816 }, { -1.042, 0.823 }, { 0.000, 0.728 }, { 0.161, 0.466 }, { -0.289, 0.546 }, { 0.451, 0.517 }, { -0.186, 0.495 }, { -0.511, 0.561 }, { 0.623, 0.670 }, { 0.943, 0.532 }, { -0.380, 0.655 }, { 0.430, 0.655 }, { -0.117, 0.728 }, { 0.690, 0.583 }, { -1.048, 0.604 }, { -0.488, 0.597 }, { 0.687, 0.619 }, { -0.687, 0.619 }, { 0.488, 0.597 }, { 0.566, 0.641 }, { 0.117, 0.728 }, { 0.281, 0.728 }, { -0.089, 0.779 }, { 0.089, 0.779 }, { -0.556, 0.976 }, { -0.301, 0.517 }, { -0.309, 0.568 } },
		gifts = {
			-- (laid out by tools/place_presents.py from the walls, buildings and landmarks above)
			-- green: a ring round the sleeping reindeer
			{ 0.324, 0.532, "green" },
			{ -0.344, 0.488, "green" },
			{ -0.355, 0.466, "green" },
			{ 0, 0.473, "green" },
			{ -0.196, 0.459, "green" },
			{ 0.130, 0.459, "green" },
			{ -0.067, 0.437, "green" },
			{ 0.067, 0.437, "green" },
			{ -0.352, 0.597, "green" },
			{ 0.451, 0.517, "green" },
			{ -0.169, 0.437, "green" },
			{ -0.186, 0.495, "green" },
			{ 0.186, 0.495, "green" },
			{ 0.307, 0.502, "green" },
			{ 0.383, 0.473, "green" },
			{ 0.463, 0.546, "green" },
			-- red: beyond the bed, out to the far end
			{ -0.181, 0.757, "red" },
			{ 0.181, 0.757, "red" },
			{ -0.397, 0.728, "red" },
			{ 0.397, 0.728, "red" },
			{ -0.515, 0.641, "red" },
			{ -0.022, 0.808, "red" },
			{ -0.304, 0.874, "red" },
			{ 0.293, 0.765, "red" },
			{ -0.694, 0.546, "red" },
			{ -0.514, 0.728, "red" },
			{ -0.623, 0.670, "red" },
			{ 0.514, 0.728, "red" },
			{ 0.838, 0.917, "red" },
			{ -0.690, 0.583, "red" },
			-- gold: right beside the bed, and the treasure at the far end
			{ 0, 0.524, "gold" },
			{ -0.115, 0.553, "gold" },
			{ 0, 0.575, "gold" },
			{ 0.115, 0.553, "gold" },
			{ -0.037, 0.976, "gold" },
			{ -0.333, 0.779, "gold" },
			{ -0.172, 0.808, "gold" },
			{ 0.194, 0.808, "gold" },
			{ -0.643, 0.779, "gold" },
			{ -0.678, 0.728, "gold" },
		},
		scatter = { count = 30, kinds = { "crystal", "icerock", "boulder", "crystal" } },
		marks = { { 0, 0.95, "northstar", 7 }, { -0.28, 0.44, "crystalspire", 5 }, { 0.28, 0.46, "crystalspire", 5 }, { -0.55, 0.77, "crystalspire", 5 }, { 0.6, 0.24, "crystalspire", 5 }, { -0.6, 0.23, "crystalspire", 5 } },
		sky = "aurora",
	},
}

return Regions
