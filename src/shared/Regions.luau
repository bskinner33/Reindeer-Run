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
	blocks   { u, v, length, depth, turn, kind }  solid buildings
	hides    hiding places
	drifts   deep snow (players run slower)      { u, v, radius }
	slides   smooth ice (players run faster)     { u, v, radius }
	gifts    { u, v, tier } - at least 14 places where a present can be
	scatter  loose scenery that is solid: how many, and which kinds
	marks    big landmarks: { u, v, kind, radius } (solid, radius in studs)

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
	-- 1. Comet: an open meadow with a couple of fences. Easy to read; the presents
	-- nearest the village are a safe first try.
	meadow = {
		den = { 0.08, 0.6 },
		walls = {
			{ -1, 0.4, 1, 0.4, "fence", { { 0.2, "open" }, { 0.55, "crawl" }, { 0.82, "open" } } },
			{ -0.55, 0.79, 0.6, 0.79, "fence", { { 0.5, "open" } } },
		},
		blocks = {},
		hides = { { -0.72, 0.25 }, { 0.78, 0.55 }, { -0.42, 0.9 } },
		drifts = { { 0.5, 0.24, 9 } },
		slides = {},
		gifts = {
			{ -0.6, 0.13, "green" },
			{ 0, 0.2, "green" },
			{ 0.66, 0.15, "green" },
			{ -0.25, 0.31, "green" },
			{ 0.22, 0.32, "green" },
			{ -0.88, 0.33, "green" },
			{ 0.9, 0.31, "green" },
			{ -0.82, 0.62, "red" },
			{ 0.84, 0.7, "red" },
			{ -0.2, 0.93, "red" },
			{ 0.45, 0.9, "red" },
			{ -0.6, 0.7, "red" },
			{ -0.1, 0.6, "gold" },
			{ 0.27, 0.64, "gold" },
		},
		scatter = { count = 20, kinds = { "pine", "snowman", "haybale", "pine" } },
		marks = { { 0.72, 0.88, "barn", 9 }, { -0.8, 0.48, "windmill", 6 } },
	},

	-- 2. Cupid: a gingerbread village. She naps in the village square, with the
	-- presents all round her; streets and alleys between the houses.
	candy = {
		den = { 0, 0.46 },
		walls = {
			{ -0.3, 0.3, 0.3, 0.3, "hedge", { { 0.5, "crawl" } } },
			{ -1, 0.72, -0.3, 0.72, "fence", { { 0.5, "open" } } },
			{ 0.3, 0.72, 1, 0.72, "fence", { { 0.5, "open" } } },
		},
		blocks = {
			{ -0.62, 0.18, 16, 11, 0, "house" },
			{ 0.62, 0.2, 16, 11, 0, "house" },
			{ -0.8, 0.42, 15, 11, 90, "house" },
			{ 0.8, 0.44, 15, 11, 90, "house" },
			{ -0.42, 0.62, 16, 10, 0, "house" },
			{ 0.42, 0.62, 16, 10, 0, "house" },
			{ 0, 0.9, 16, 10, 0, "house" },
		},
		hides = { { -0.92, 0.28 }, { 0.92, 0.3 }, { 0, 0.66 }, { -0.3, 0.84 } },
		drifts = { { 0.3, 0.1, 7 } },
		slides = {},
		gifts = {
			{ -0.3, 0.2, "green" },
			{ 0.3, 0.22, "green" },
			{ -0.42, 0.36, "green" },
			{ 0.44, 0.38, "green" },
			{ -0.5, 0.5, "green" },
			{ 0.5, 0.52, "green" },
			{ -0.05, 0.36, "green" },
			{ -0.88, 0.8, "red" },
			{ 0.88, 0.8, "red" },
			{ -0.5, 0.93, "red" },
			{ 0.5, 0.93, "red" },
			{ 0, 0.76, "red" },
			{ -0.17, 0.47, "gold" },
			{ 0.17, 0.45, "gold" },
		},
		scatter = { count = 16, kinds = { "candy", "gumdrop", "lollipop", "candy" } },
		marks = { { 0, 0.14, "fountain", 5 } },
	},

	-- 3. Donner: a mountain path that zig-zags between rock walls. He sleeps on the
	-- middle ledge.
	ridge = {
		den = { 0.1, 0.45 },
		walls = {
			{ -1, 0.27, 0.45, 0.27, "rock", { { 0.35, "crawl" }, { 0.75, "crawl" } } },
			{ -0.45, 0.62, 1, 0.62, "rock", { { 0.6, "crawl" } } },
			{ -1, 0.82, 0.15, 0.82, "rock", {} },
		},
		blocks = {},
		hides = { { 0.84, 0.16 }, { -0.9, 0.52 }, { 0.8, 0.92 } },
		drifts = { { -0.6, 0.14, 8 }, { 0.7, 0.5, 8 } },
		slides = {},
		gifts = {
			{ -0.35, 0.36, "green" },
			{ 0.45, 0.36, "green" },
			{ -0.25, 0.54, "green" },
			{ 0.4, 0.54, "green" },
			{ -0.6, 0.44, "green" },
			{ 0.78, 0.4, "green" },
			{ 0.45, 0.16, "green" },
			{ 0.82, 0.72, "red" },
			{ -0.55, 0.72, "red" },
			{ -0.6, 0.92, "red" },
			{ 0.45, 0.93, "red" },
			{ -0.1, 0.72, "red" },
			{ -0.08, 0.46, "gold" },
			{ 0.27, 0.47, "gold" },
		},
		scatter = { count = 16, kinds = { "rock", "rock", "pine", "boulder" } },
		marks = { { -0.82, 0.7, "peak", 8 } },
	},

	-- 4. Vixen: thick woods. Lots of trees, lots of hiding places, hollow logs. She
	-- dozes in the big clearing.
	woods = {
		den = { 0, 0.47 },
		walls = {
			{ -1, 0.24, -0.2, 0.28, "thicket", { { 0.55, "crawl" } } },
			{ 0.2, 0.28, 1, 0.24, "thicket", { { 0.45, "crawl" } } },
			{ -0.62, 0.68, 0.62, 0.68, "thicket", { { 0.5, "crawl" } } },
		},
		blocks = {},
		hides = { { -0.6, 0.13 }, { 0.6, 0.14 }, { -0.9, 0.58 }, { 0.9, 0.58 }, { 0, 0.8 }, { -0.4, 0.92 } },
		drifts = { { 0, 0.17, 7 } },
		slides = {},
		gifts = {
			{ -0.4, 0.37, "green" },
			{ 0.42, 0.38, "green" },
			{ -0.3, 0.58, "green" },
			{ 0.32, 0.58, "green" },
			{ -0.62, 0.48, "green" },
			{ 0.64, 0.46, "green" },
			{ 0, 0.33, "green" },
			{ -0.8, 0.76, "red" },
			{ 0.8, 0.76, "red" },
			{ -0.55, 0.93, "red" },
			{ 0.55, 0.93, "red" },
			{ 0.15, 0.9, "red" },
			{ -0.16, 0.49, "gold" },
			{ 0.17, 0.45, "gold" },
		},
		scatter = { count = 34, kinds = { "pine", "pine", "stump", "pine", "mushroom" } },
		marks = { { 0.82, 0.4, "greattree", 6 } },
	},

	-- 5. Rudolph: a cave. Two cave mouths, pillars, glowing crystals. He sleeps in
	-- the first cavern, and his nose finds anybody who hides for long.
	hollow = {
		den = { 0, 0.48 },
		walls = {
			{ -1, 0.27, 1, 0.27, "cave", { { 0.24, "open" }, { 0.5, "crawl" }, { 0.76, "open" } } },
			{ -0.5, 0.66, 0.5, 0.66, "cave", { { 0.5, "crawl" } } },
		},
		blocks = {},
		hides = { { -0.88, 0.6 }, { 0.88, 0.6 }, { 0, 0.14 } },
		drifts = {},
		slides = {},
		gifts = {
			{ -0.4, 0.38, "green" },
			{ 0.4, 0.38, "green" },
			{ -0.35, 0.58, "green" },
			{ 0.35, 0.58, "green" },
			{ -0.65, 0.47, "green" },
			{ 0.65, 0.49, "green" },
			{ 0, 0.35, "green" },
			{ -0.82, 0.78, "red" },
			{ 0.82, 0.8, "red" },
			{ -0.5, 0.94, "red" },
			{ 0.5, 0.94, "red" },
			{ 0, 0.76, "red" },
			{ -0.17, 0.5, "gold" },
			{ 0.17, 0.46, "gold" },
		},
		scatter = { count = 22, kinds = { "stalagmite", "crystal", "rock", "lantern" } },
		marks = { { 0, 0.93, "geode", 6 } },
		roof = { from = 0.27 },
	},

	-- 6. Blitzen: a frozen lake. Open water to go round, bridges to cross, ice to
	-- slide on. He sleeps on the island in the middle.
	lake = {
		den = { 0, 0.47 },
		walls = {
			{ -1, 0.26, 1, 0.26, "water", { { 0.2, "open" }, { 0.5, "crawl" }, { 0.8, "open" } } },
			{ -1, 0.67, 1, 0.67, "water", { { 0.08, "crawl" }, { 0.36, "open" }, { 0.66, "open" }, { 0.92, "crawl" } } },
		},
		blocks = {},
		hides = { { 0.92, 0.5 }, { -0.92, 0.5 }, { 0, 0.95 } },
		drifts = {},
		slides = { { -0.45, 0.14, 10 }, { 0.5, 0.82, 9 }, { -0.5, 0.84, 9 } },
		gifts = {
			{ -0.4, 0.37, "green" },
			{ 0.4, 0.37, "green" },
			{ -0.35, 0.58, "green" },
			{ 0.38, 0.58, "green" },
			{ -0.66, 0.46, "green" },
			{ 0.66, 0.48, "green" },
			{ 0, 0.34, "green" },
			{ -0.85, 0.78, "red" },
			{ 0.85, 0.78, "red" },
			{ -0.45, 0.94, "red" },
			{ 0.45, 0.94, "red" },
			{ 0, 0.78, "red" },
			{ -0.17, 0.49, "gold" },
			{ 0.17, 0.45, "gold" },
		},
		scatter = { count = 16, kinds = { "crystal", "icerock", "crystal", "pine" } },
		marks = { { 0.4, 0.14, "lighthouse", 5 } },
	},

	-- 7. Dancer: the Starlight Stage. Curtains, giant presents, bright lights. She
	-- rests centre stage.
	stage = {
		den = { 0, 0.47 },
		walls = {
			{ -1, 0.25, 1, 0.25, "curtain", { { 0.12, "crawl" }, { 0.5, "open" }, { 0.88, "crawl" } } },
			{ -1, 0.68, 1, 0.68, "curtain", { { 0.25, "open" }, { 0.5, "crawl" }, { 0.75, "open" } } },
		},
		blocks = {},
		hides = { { -0.85, 0.13 }, { 0.85, 0.13 }, { -0.9, 0.57 }, { 0.9, 0.57 }, { 0.28, 0.95 } },
		drifts = {},
		slides = { { 0, 0.13, 8 } },
		gifts = {
			{ -0.42, 0.36, "green" },
			{ 0.42, 0.36, "green" },
			{ -0.36, 0.58, "green" },
			{ 0.36, 0.6, "green" },
			{ -0.68, 0.45, "green" },
			{ 0.68, 0.47, "green" },
			{ 0, 0.33, "green" },
			{ -0.85, 0.78, "red" },
			{ 0.85, 0.78, "red" },
			{ -0.55, 0.93, "red" },
			{ 0.55, 0.93, "red" },
			{ 0, 0.8, "red" },
			{ -0.17, 0.49, "gold" },
			{ 0.17, 0.45, "gold" },
		},
		scatter = { count = 18, kinds = { "giftbox", "candy", "crystal", "starpost" } },
		marks = { { 0, 0.93, "bandstand", 7 } },
	},
}

return Regions
