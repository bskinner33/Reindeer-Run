--[[
	Reindeer Run - configuration.

	APPROVED RULES (from GAME-DESIGN.md, do not change without the designers):
	  * nine levels in this order: Comet, Cupid, Prancer, Donner, Vixen, Dasher,
	    Blitzen, Dancer and, last and hardest, Beacon (owner decision for candidate 4:
	    all nine reindeer race; the seven approved territories keep their reindeer,
	    except that Dasher takes Glimmer Hollow)
	    (level five was "Rudolph" up to v0.6; that character is not free to use in
	    a public game - see PUBLISHING.md, "Names and characters")
	  * taking a present wakes the reindeer; escape and open it to go up one level
	  * getting caught loses the carried present and one of three lives;
	    third catch = ten second time-out, then three lives again
	  * first to finish the last level wins; equal start for everyone, every race
	  * no stealing, no combat, no paid or persistent power

	Everything else in this file is a PROVISIONAL developer balance value that is
	expected to be tuned after family playtests. This module is pure data: it must
	not touch any Roblox API so that the rules can be tested anywhere.
]]

local Config = {}

Config.VERSION = "1.0.0-rc4"

-- Race rules ---------------------------------------------------------------
Config.MAX_RACERS = 6 -- one workshop each; more players than this wait for a turn
Config.LIVES = 3
Config.TIMEOUT_SECONDS = 10

Config.COUNTDOWN_SECONDS = 15 -- countdown before a race when LOBBY_READY is false (see below)
Config.CHALLENGER_COUNTDOWN_SECONDS = 10 -- when a 2nd player interrupts solo practice
Config.RESULTS_SECONDS = 18 -- the results ceremony; then everybody is back at headquarters

-- Santa's Race Headquarters (developer decisions) ----------------------------------
-- true: a race starts only for people who pressed READY TO RACE. Nobody is put
-- into a race while they are still reading a menu.
--   * the first press starts a countdown of LOBBY_WAIT_SECONDS, so that others can
--     get ready too; once everybody here is ready it is cut to READY_COUNTDOWN_SECONDS
--     (alone, that is the whole wait)
--   * for the last READY_COUNTDOWN_SECONDS the racers are held on the start line
--   * somebody who presses it while a race is running joins that race at level one
--   * after the results nobody is ready: one press on RACE AGAIN and they are
-- false: everybody is ready the moment they arrive and COUNTDOWN_SECONDS is used
-- (the rule tests written before the headquarters check the rules that way).
Config.LOBBY_READY = true
Config.LOBBY_WAIT_SECONDS = 20
Config.READY_COUNTDOWN_SECONDS = 5

-- Opening a present (owner decision for rc3: where you stand, once you are safe) -----
-- A present that has been carried over the safe line is opened with the OPEN
-- PRESENT button, anywhere inside the safe zone. Somebody who does not press it
-- (a small child who has not seen the button) has it opened for them after this
-- long in the safe zone. 0 = never by itself.
Config.AUTO_OPEN_SECONDS = 20
-- The first present of every race holds a toy with one of these button powers,
-- whatever its rarity: everybody learns a button on their first toy, and
-- everybody gets the same kind of start. nil = any toy.
Config.FIRST_TOY_POWERS = { "Zoom", "Dash" }

-- Playing together (developer decisions) ------------------------------------------
-- Somebody who arrives while a race is running joins it straight away (at
-- level one) instead of waiting alone for the next race. A racer whose
-- connection dropped and who comes back during the same race carries on where
-- they were. false = newcomers wait for the next race, as in v0.5.
Config.LATE_JOIN = true
-- Which server somebody lands in is decided by Roblox alone (its normal
-- matchmaking, "Join friend", invitations and private servers). The game never
-- moves anybody between servers.

-- AI racers (developer decisions, provisional numbers) ---------------------------
-- Nobody has to race alone: workshops that no person is using are given to
-- computer-controlled racers, so that a race always has RIVAL_TARGET_RACERS in it.
-- They are ordinary racers to the rule engine: the same presents, reindeer,
-- hearts, time-outs, toys, powers, speeds and movement checks as people, and no
-- others. They are marked "(AI)" wherever their names are shown. A person always
-- comes first: somebody who arrives when every workshop is taken gets the
-- workshop of the AI racer who is furthest behind (its present goes back, its
-- progress is not passed on). They are not Roblox accounts and nothing about
-- them is ever saved. false = no AI racers (somebody alone gets a practice run).
Config.RIVALS_ENABLED = true
Config.RIVAL_TARGET_RACERS = 6 -- people plus AI racers in one race (never more than MAX_RACERS)
-- One of the names in RIVAL_DIFFICULTIES. Gentle is a close race for somebody who
-- takes eight to thirteen minutes over the nine levels; Normal for about five minutes;
-- Tough for about three (measured against pretend players: TESTING.md).
Config.RIVAL_DIFFICULTY = "Gentle"
Config.RIVAL_REFILL_SECONDS = 20 -- a workshop that came free during a race gets an AI racer after this long
-- true: a race against AI racers counts as a race in the Toy Book ("Races", "Wins"
-- and their trophies). false: only races against other people do.
Config.RIVAL_RACES_COUNT = true
Config.RIVAL_REST_MAX_SECONDS = 150 -- the longest an AI racer ever stands admiring a toy (its rest and its patience together)
Config.RIVAL_THINK_SECONDS = 0.2 -- how often an AI racer looks around and changes its mind
Config.RIVAL_REPATH_SECONDS = 1.2 -- how often one may work out a new way round the walls
-- Who they are. Every number is a habit, never an advantage:
--   pace       0..1, how much of the speed the rules allow them they really run at
--   reaction   seconds before they react to a warning (a stomp, a pounce ring)
--   notice     0..1, how often they notice such a warning at all
--   hesitation seconds they stand there after grabbing ("I've got it! ...which way?")
--   fumble     seconds they take to pick a present up or open the chest once they are there
--   rest       seconds they admire a new toy before setting off again
--   ponder     seconds they stand at the way into a region, choosing a present
--   dawdle     0..1, how often (every few seconds of walking) they stop to look about
--   shortcuts  0..1, how often they remember the crawl-through gaps
--   hides      0..1, how often they duck into a hiding place that is on their way
--   magic      0..1, how often they remember a toy power when it would help
--   reach      studs further than the nearest present that they like to go for one (0 =
--              always the easy one). Being caught on a level makes them more careful there.
--   whim       studs of pure fancy when choosing a present (0 = always the sensible one)
--   wants      studs added to the length of an outing when it weighs up a red / gold
--              present against a green one (positive: would rather not; negative: goes
--              out of its way for one), and `deer`: the same for a present that is
--              close to a reindeer that is already awake
--   patience   seconds of extra rest for every level they are ahead of the best person,
--              beyond the difficulty's `lead` (kind to beginners; a handicap on the AI
--              racer only: no person is made faster or given anything)
--   look       how their figure is dressed (server/World/RivalModel): `outfit` is one of
--              skater / elf / racer / candy / puffer, `sign` is the one colour that is
--              theirs (the edge of their name tag and of their race bib), the rest are
--              the colours of the clothes. Looks only: nothing here changes how they play.
Config.RIVAL_ROSTER = {
	{
		key = "Frost",
		name = "Frost",
		about = "balanced competitor",
		pace = 0.94, reaction = 0.5, notice = 0.8, hesitation = 0.7, fumble = 0.6, rest = 8, ponder = 3, dawdle = 0.25, shortcuts = 0.55, hides = 0.2, magic = 0.7, reach = 90, whim = 40,
		wants = { red = 40, gold = 70, deer = 40 },
		patience = 5,
		look = { outfit = "skater", sign = { 88, 166, 236 }, coat = { 88, 166, 236 }, trim = { 240, 248, 255 }, legs = { 58, 78, 120 }, boots = { 226, 234, 244 }, hair = { 104, 72, 48 }, hat = "bobble", skin = { 236, 200, 170 } },
	},
	{
		key = "Jingle",
		name = "Jingle",
		about = "cautious beginner",
		pace = 0.86, reaction = 0.8, notice = 0.6, hesitation = 1.3, fumble = 1.0, rest = 12, ponder = 5, dawdle = 0.4, shortcuts = 0.2, hides = 0.8, magic = 0.4, reach = 15, whim = 25,
		wants = { red = 400, gold = 600, deer = 150 },
		patience = 6,
		look = { outfit = "elf", sign = { 58, 178, 96 }, coat = { 58, 168, 92 }, trim = { 250, 214, 80 }, legs = { 190, 44, 54 }, boots = { 40, 104, 62 }, mitts = { 190, 44, 54 }, hair = { 150, 84, 40 }, hat = "elf", skin = { 244, 214, 190 } },
	},
	{
		key = "Blizzard",
		name = "Blizzard",
		about = "aggressive risk-taker",
		pace = 0.98, reaction = 0.45, notice = 0.75, hesitation = 0.35, fumble = 0.35, rest = 5, ponder = 1.5, dawdle = 0.1, shortcuts = 0.5, hides = 0, magic = 0.8, reach = 140, whim = 50,
		wants = { red = -40, gold = -90, deer = -10 },
		patience = 3,
		look = { outfit = "racer", sign = { 226, 66, 66 }, coat = { 206, 54, 60 }, trim = { 40, 44, 60 }, legs = { 36, 38, 50 }, boots = { 58, 60, 72 }, hair = { 40, 44, 60 }, hat = "flaps", skin = { 214, 170, 140 } },
	},
	{
		key = "Peppermint",
		name = "Peppermint",
		about = "unpredictable explorer",
		pace = 0.92, reaction = 0.6, notice = 0.7, hesitation = 0.8, fumble = 0.6, rest = 8, ponder = 4, dawdle = 0.45, shortcuts = 0.8, hides = 0.5, magic = 0.6, reach = 70, whim = 200,
		wants = { red = 10, gold = 30, deer = 20 },
		patience = 5,
		look = { outfit = "candy", sign = { 244, 108, 160 }, coat = { 250, 250, 250 }, trim = { 246, 84, 140 }, legs = { 250, 250, 250 }, boots = { 246, 84, 140 }, hair = { 60, 40, 34 }, hat = "stripe", skin = { 170, 120, 90 } },
	},
	{
		key = "Snowball",
		name = "Snowball",
		about = "skilled strategic racer",
		pace = 0.98, reaction = 0.32, notice = 0.93, hesitation = 0.3, fumble = 0.3, rest = 6, ponder = 2, dawdle = 0.08, shortcuts = 0.95, hides = 0.4, magic = 0.95, reach = 50, whim = 20,
		wants = { red = 80, gold = 140, deer = 80, plan = true },
		patience = 4,
		look = { outfit = "puffer", sign = { 160, 116, 226 }, coat = { 150, 110, 210 }, trim = { 255, 255, 255 }, legs = { 88, 70, 140 }, boots = { 244, 246, 252 }, hair = { 240, 244, 250 }, hat = "earmuffs", skin = { 250, 224, 196 } },
	},
}
-- How good they are, for tuning after playing. Each line changes the habits above:
-- `pace` is multiplied in (and can never go above 1); `slow` multiplies reaction,
-- hesitation and fumble; `rest` multiplies the time they take over things (rest,
-- ponder, dawdle); `whim` and `reach` multiply those; `notice`, `shortcuts` and
-- `magic` are multiplied in (never above 0.98); `patience` multiplies the patience,
-- and `lead` is how many levels they may be ahead of the best person before they
-- start to wait (0: as soon as they are ahead at all).
Config.RIVAL_DIFFICULTIES = {
	-- (candidate 4: on Gentle an AI racer that is ahead of every person takes a long look at
	-- each new toy - half a minute to a minute for every level it is ahead, two and a half
	-- minutes at the most - so that a young player who keeps going is not left far behind.
	-- It never waits for somebody who leads.)
	Gentle = { pace = 0.88, slow = 1.6, rest = 1.8, whim = 1.2, reach = 1.0, notice = 0.75, shortcuts = 0.6, magic = 0.6, patience = 10, lead = 0 },
	Normal = { pace = 0.93, slow = 1.15, rest = 1.25, whim = 1.0, reach = 1.0, notice = 1.0, shortcuts = 1.0, magic = 1.0, patience = 1.5, lead = 1 },
	Tough = { pace = 1.0, slow = 0.7, rest = 0.35, whim = 0.5, reach = 0.35, notice = 1.15, shortcuts = 1.3, magic = 1.2, patience = 0 },
}

-- Races that never finish (developer decisions, provisional numbers) -------------
-- A race ends by itself after this long. Nobody wins a race that runs out of
-- time: the results show how far everyone got, then a new race starts.
-- 0 switches the limit off.
Config.RACE_TIME_LIMIT_SECONDS = 50 * 60
Config.RACE_TIME_WARNING_SECONDS = 60 -- "one minute left" message
-- If no racer walks or uses a prompt for this long, the race is treated as
-- abandoned and restarts (so anyone waiting for a turn gets one). Everybody is
-- warned first; one step by any racer keeps the race going. 0 switches it off.
Config.RACE_IDLE_RESTART_SECONDS = 5 * 60
Config.RACE_IDLE_WARNING_SECONDS = 30
Config.IDLE_MOVE_STUDS = 4 -- how far a racer must walk to count as playing

-- Player stats (identical for everybody at the start of every round) --------
Config.BASE_SPEED = 12
Config.MAX_SPEED = 13.0 -- running speed with every "Swift" toy (without a Zoom or Dash)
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
Config.DECOY_CONFUSED_SECONDS = 1.2 -- times the reindeer's `magic`
Config.SHIELD_DIZZY_SECONDS = 1.6 -- times the reindeer's `magic`
Config.NAV_CELL = 3 -- size of one square of the reindeer's map of its region, in studs

-- Ground that changes how fast PLAYERS run (reindeer are not affected)
Config.DRIFT_FACTOR = 0.72 -- deep snow
Config.SLIDE_FACTOR = 1.22 -- smooth ice

-- Server-side interaction validation ------------------------------------------
Config.PROMPT_DISTANCE = 10 -- ProximityPrompt.MaxActivationDistance
Config.INTERACT_RANGE = 15 -- server tolerance (prompt distance + lag allowance)

-- Anti-teleport "movement budget" for every racer. A racer may move at most
-- speed * MOVE_SPEED_TOLERANCE + MOVE_SPEED_SLACK studs per second, with a burst
-- allowance for lag spikes. Going over it while carrying an unsecured present
-- counts as a catch; with nothing in hand the racer is simply put back where
-- they were a moment ago (nobody loses a heart to a bad connection).
Config.MOVE_SPEED_TOLERANCE = 1.35
Config.MOVE_SPEED_SLACK = 2
Config.MOVE_BUDGET_STUDS = 30 -- burst while carrying an unsecured present
Config.MOVE_BUDGET_FREE_STUDS = 60 -- burst with nothing to lose (kinder to slow phones)
Config.MOVE_ANCHOR_SECONDS = 1.5 -- how often "where they were a moment ago" is noted
-- The budget above has to be generous, because a bad connection delivers a
-- player's steps in lumps. On its own it would let a modified client run about
-- half as fast again for ever. So there is a second, patient check: a racer
-- earns ground at the speed of their legs times MOVE_PACE_TOLERANCE and spends
-- it by moving; ground not used is kept (up to the burst above, less the
-- slack), so a connection that delays steps and then delivers them at once is
-- already paid for. A connection can delay steps but cannot add any, so this
-- check can be strict. The count starts at nothing at every grab, so over a
-- whole run home a carrier is never more than 8% plus MOVE_PACE_SLACK studs
-- ahead of their legs (about 16 studs on a six-second run, where the budget
-- alone allowed about 65). Same consequences as above. 0 switches it off.
Config.MOVE_PACE_TOLERANCE = 1.08
Config.MOVE_PACE_SLACK = 10 -- studs a racer may be ahead of their legs
Config.MOVE_PACE_LAG = 0.6 -- seconds after a grab in which a device may still be running at the speed of empty hands
-- A grab or an opening is judged on where the character is at that instant. It
-- must be within this many studs of where the movement checks last saw it.
Config.REQUEST_STEP_STUDS = 8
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

-- Trophies. Cosmetic only (server/Achievements). `stat` is a lifetime number
-- counted by the rule engine; the trophy is earned when it reaches `at`.
-- "ToysFound", "MythicsFound" and "AllToys" are worked out from the Toy Book.
Config.TROPHIES = {
	{ key = "FirstPresent", icon = "🎁", name = "First Present", text = "Open a present.", stat = "PresentsOpened", at = 1 },
	{ key = "Presents50", icon = "🎄", name = "Present Pro", text = "Open 50 presents.", stat = "PresentsOpened", at = 50 },
	{ key = "Gold", icon = "⭐", name = "Gold Rush", text = "Open a gold present.", stat = "GoldOpened", at = 1 },
	{ key = "Escapes25", icon = "🦌", name = "Escape Artist", text = "Escape 25 times.", stat = "Escapes", at = 25 },
	{ key = "AllSeven", icon = "🌟", name = "All Nine Reindeer", text = "Beat all 9 reindeer.", stat = "Finishes", at = 1 },
	{ key = "CleanWin", icon = "💨", name = "Never Caught", text = "Finish without being caught.", stat = "CleanFinishes", at = 1 },
	{ key = "FirstRace", icon = "🏁", name = "Racer", text = "Stay to the end of a race.", stat = "RacesPlayed", at = 1 },
	{ key = "FirstWin", icon = "🏆", name = "Champion", text = "Win a race.", stat = "Wins", at = 1 },
	{ key = "Wins10", icon = "👑", name = "Sleigh Legend", text = "Win 10 races.", stat = "Wins", at = 10 },
	{ key = "Toys10", icon = "🧸", name = "Toy Collector", text = "Find 10 different toys.", stat = "ToysFound", at = 10 },
	{ key = "Mythic", icon = "✨", name = "Mythic!", text = "Find a Mythic toy.", stat = "MythicsFound", at = 1 },
	{ key = "AllToys", icon = "📖", name = "Full Toy Book", text = "Find every toy.", stat = "AllToys", at = 1 },
}

-- Music -----------------------------------------------------------------------
-- Empty: old Christmas tunes that belong to everybody are played like a music
-- box on a sound that ships inside Roblox (see client/Music). To use a finished
-- track instead, for example a free licensed one from Roblox's Creator Store,
-- put its id here: "rbxassetid://1234567890".
Config.MUSIC_SOUND_ID = ""

-- Levels ---------------------------------------------------------------------
-- speed   : chase speed close to you, in studs/second (approved range 10 - 13.5)
-- gallop  : speed while it is still far away and catching up (it slows to `speed`
--           once it is within GALLOP_FROM studs, so it never simply outruns you)
-- depth   : how far the reindeer's region reaches out from the village. From rc3
--           the regions have about 1.8 times the ground they had in rc2
--           (Config.RC2_DEPTHS and RC1_DEPTHS are kept for the tests and the documents).
-- speed   : how fast it runs once it is close behind you. From rc3 no reindeer
--           is faster than a racer carrying a present (Config.BASE_SPEED): with
--           every present beside or beyond the reindeer the run home is long, and
--           a reindeer that simply outran you would make the far presents
--           impossible. The later reindeer are dangerous for what they DO.
-- lead    : 0..1, how much it aims ahead of a running player
-- cutoff  : 0..1, how much it aims at your way home instead of at you
-- notice  : how close an awake reindeer must be to spot a carrier who had hidden
-- hide    : seconds a hiding place fools this reindeer before it sniffs you out
-- yawn    : extra seconds it needs to wake up (on top of your head start)
-- charge  : optional dash. range = distance that triggers it. The reindeer stops
--           and stomps for `windup` seconds while a glowing lane shows where it
--           will dash; then it dashes along that lane at `speed` for at most
--           `duration` (step out of the lane to dodge), rests for `recover`, and
--           cannot use a special move again for `cooldown` (longer from rc3 for
--           the later reindeer: the runs home are longer, and a run should hold
--           about as many special moves as it used to). `again` = it stomps
--           and dashes a second time straight after the first.
-- leap    : optional pounce. A glowing ring shows where it will land `windup` +
--           `air` seconds later; anybody carrying a present inside `radius` of
--           the landing spot is caught. Leave the ring to dodge.
-- sway    : optional zig-zag "dance" while chasing (angle in radians, freq in Hz)
-- sparks  : optional: how many magic sparks a present of this level holds, in place of
--           MAGIC_PER_PRESENT (the Sleigh Bell still adds its one)
-- magic   : 0..1, how long toy magic works on this reindeer (decoys, snow flurries
--           and lullabies last seconds * magic). The later reindeer shake magic
--           off sooner, so toys help there but never do the running for you.
-- (by territory: the two territories that are new in candidate 4 have no older size)
Config.RC1_DEPTHS = { meadow = 122, candy = 134, ridge = 146, woods = 154, hollow = 160, lake = 166, stage = 170 }
Config.RC2_DEPTHS = { meadow = 208, candy = 228, ridge = 248, woods = 262, hollow = 272, lake = 282, stage = 290 } -- (the village was 84 studs then)
Config.LEVELS = {
	{
		name = "Comet",
		place = "Sleepy Meadow",
		blurb = "A slow sleepyhead. Perfect for learning!",
		signature = "No tricks - she just chases",
		theme = "meadow",
		depth = 288,
		speed = 10.0,
		gallop = 16,
		lead = 0,
		notice = 22,
		hide = 60,
		yawn = 0.9,
	},
	{
		name = "Cupid",
		place = "Candy Cane Lane",
		blurb = "Sweet, but she hops! Leave the ring.",
		signature = "Pounce: get out of the ring",
		theme = "candy",
		depth = 314,
		speed = 10.5,
		gallop = 17,
		lead = 0.3,
		notice = 28,
		hide = 30,
		yawn = 0.4,
		leap = { range = 15, windup = 1.3, air = 0.6, radius = 5.5, recover = 2.2, cooldown = 6.5 },
	},
	{
		name = "Prancer",
		place = "Jingle Fairground",
		blurb = "Hop, hop, hop! He never stops prancing.",
		signature = "Quick little pounces, one after another",
		theme = "fair",
		depth = 327,
		speed = 10.8,
		gallop = 17,
		lead = 0.3,
		notice = 30,
		hide = 18,
		yawn = 0.3,
		leap = { range = 13, windup = 1.05, air = 0.5, radius = 4.6, recover = 1.3, cooldown = 3.8 },
	},
	{
		name = "Donner",
		place = "Thunder Ridge",
		blurb = "Stomps, then CHARGES. Step aside!",
		signature = "Charge: step out of the lane",
		theme = "ridge",
		depth = 340,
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
		signature = "Cuts off your way home, then pounces",
		theme = "woods",
		depth = 360,
		speed = 11.3,
		gallop = 17,
		lead = 0.5,
		cutoff = 0.45,
		notice = 36,
		hide = 7,
		magic = 0.9,
		leap = { range = 18, windup = 0.95, air = 0.5, radius = 5.5, recover = 1.7, cooldown = 6.4 },
	},
	{
		name = "Dasher",
		place = "Glimmer Hollow",
		blurb = "A long, fast dash - and he sniffs out hiders.",
		signature = "A long, fast dash - and hiding does not fool him for long",
		theme = "hollow",
		depth = 374,
		speed = 11.6,
		gallop = 16,
		lead = 0.5,
		notice = 70,
		hide = 2.5,
		magic = 0.55,
		sparks = 1, -- one dodge-by-magic per present here: with two, a handful of toys made this level automatic (candidate 4)
		-- (candidate 4: the territory is narrower, so he dashes from a little nearer and rests a little longer)
		charge = { range = 20, windup = 0.9, speed = 36, duration = 1.25, recover = 1.7, cooldown = 8.0 },
	},
	{
		name = "Blitzen",
		place = "Lightning Lake",
		blurb = "Lightning strikes twice: two charges!",
		signature = "Two charges in a row",
		theme = "lake",
		depth = 386,
		speed = 11.8,
		gallop = 17,
		lead = 0.6,
		notice = 40,
		hide = 5,
		magic = 0.45,
		sparks = 1, -- one dodge-by-magic per present here: with two, a handful of toys made this level automatic (candidate 4)
		charge = { range = 18, windup = 1.0, speed = 35, duration = 1.1, recover = 1.7, cooldown = 7.8, again = { pause = 1.3, windup = 0.95 } },
	},
	{
		name = "Dancer",
		place = "Spotlight Stage",
		blurb = "The star of the show. She twirls, leaps AND charges!",
		signature = "Twirls, pounces AND charges",
		theme = "stage",
		depth = 398,
		speed = 12.0,
		gallop = 20,
		lead = 0.6,
		notice = 44,
		hide = 4,
		magic = 0.45,
		charge = { range = 22, windup = 1.0, speed = 38, duration = 1.2, recover = 1.3, cooldown = 6.2 },
		leap = { range = 20, windup = 0.85, air = 0.5, radius = 6, recover = 1.4, cooldown = 6.2 },
		sway = { angle = 0.45, freq = 0.9 },
	},
	{
		-- Beacon, the legendary ninth reindeer: this game's own character (see
		-- PUBLISHING.md, "Names and characters"). He hunts with light.
		--   beam   Starlight Search. Now and then during a chase his antlers brighten
		--          for `windup` seconds, and a beam of light sweeps slowly across `arc`,
		--          taking `seconds`, while he keeps coming. When he has lost everybody
		--          he stands still and sweeps a wider arc. A racer carrying one of his presents who is in the beam
		--          (within `range`, within `half` of its middle), in the open, with
		--          nothing solid between them and him, and not in a hiding place, is
		--          seen. Being seen costs nothing by itself.
		--   mark   Star Mark: whoever the light finds glows for this many seconds.
		--          While it lasts, hiding places do not hide them, and Beacon may
		--          use his charge on them.
		--   charge Northern Lights Charge: only at somebody who carries the Star
		--          Mark; aimed at where they stood when it began (`still`), announced
		--          for `windup` seconds with a lane of light, and carried on `overshoot`
		--          studs past that spot: step out of the lane. With `fly` it crosses
		--          crevasses and open water (rock, landmarks and the borders stop it).
		name = "Beacon",
		place = "Starlight Summit",
		blurb = "The legendary ninth reindeer. Stay out of his light!",
		signature = "A searching light, the Star Mark, and the Northern Lights Charge",
		theme = "summit",
		depth = 412,
		speed = 11.6,
		gallop = 22,
		lead = 0.6,
		cutoff = 0.15, -- (a little of Vixen's habit: he leans towards your way home)
		notice = 50,
		hide = 5,
		yawn = 0.9,
		magic = 0.4,
		boss = true,
		beam = { first = 3, cooldown = 6, near = 9, windup = 0.9, seconds = 1.8, arc = 1.3, half = 0.22, range = 90, searchArc = 2.8, mark = 8 },
		charge = { range = 64, windup = 1.15, speed = 44, duration = 1.7, recover = 1.6, cooldown = 4.5, marked = true, still = true, overshoot = 32, fly = true },
	},
}

-- All nine reindeer ---------------------------------------------------------------
-- From candidate 4 all nine race (owner decision): Dasher and Prancer are levels
-- now, so no reindeer stands hitched to Santa's sleigh in the village any more.
Config.VILLAGE_REINDEER = {}

-- Presents -----------------------------------------------------------------------
-- Every region has 40 places where a present can be (16 green, 14 red, 10 gold).
-- Twenty are out at any one time; when a present is opened, a new one appears
-- somewhere else. From rc3 every one of them is guarded: none is near the safe
-- line, and the reindeer sleeps among them.
--   green : round the edge of the reindeer's clearing, on the side nearer home.
--           It wakes and comes after you; you have a start on it.
--   red   : beyond the reindeer or far out on the flanks: you have to get past
--           it, or outrun it for longer. Luckier.
--   gold  : right beside the sleeping reindeer, or in the treasure spots at the
--           far end of the region. Riskiest, luckiest.
Config.GIFT_TIERS = { "green", "red", "gold" }
Config.GIFTS_OUT = { green = 9, red = 7, gold = 4 } -- how many of each are out at once
-- What the map check (tools/studio_test.py map) insists on for every place a present can be:
Config.GIFT_MIN_HOME_STUDS = 70 -- the walk to the safe line is never shorter than this
Config.GIFT_CHASE_STUDS = 32 -- "a chase": the reindeer gets this close to somebody who simply runs home
Config.GIFT_RETURN_SECONDS = 3 -- a new present appears this long after one is opened

-- Magic toys -----------------------------------------------------------------
-- Rarity decides how often a toy turns up. Red and gold presents hold the same
-- toys with better odds, and a golden present never holds a Common toy: the
-- risk of taking one always buys something. (Epic or better: green 17 in 100,
-- red 26, gold 50.) All chances are provisional.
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
	gold = { Common = 0, Rare = 0.50, Epic = 0.33, Legendary = 0.13, Mythic = 0.04 },
}

-- Powers ---------------------------------------------------------------------------
-- A toy gives points in one or more powers. A power's level is its points,
-- up to the number of levels listed here. Finding the same toy (or another toy
-- with the same power) again makes that power stronger; a toy whose powers
-- are all at full strength gives back a heart instead.
-- "button" powers are used with an on-screen button and then need a rest.
-- Every power lasts for the current race only, and none of them can touch
-- another player: they only ever change your own running or the reindeer.
--
-- Bounds on stacking (so a lucky bag of toys is never an automatic win):
--   * MAGIC_PER_PRESENT: while you carry a present, you may press at most this
--     many power buttons ("sparks"). More toys give more CHOICE, not more presses.
--     The sparks are back for the next present. Buttons pressed with nothing in
--     hand (a Zoom on the way out, say) cost no spark.
--   * the Lucky Shield holds one charge at most, and blocking a catch uses up one
--     of those sparks too (no spark left, no shield)
--   * every power has a top level
--   * later reindeer shake magic off sooner (LEVELS[n].magic)
Config.MAGIC_PER_PRESENT = 2
Config.POWER_ORDER = { "Zoom", "Dash", "Decoy", "Freeze", "Lullaby", "Shield", "Swift", "HeadStart", "Trail", "Spark", "Heart" }
Config.POWERS = {
	Zoom = {
		button = true,
		icon = "⚡",
		title = "ZOOM",
		short = "ZOOM",
		how = "Press it to run super fast for a moment!",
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
		short = "DASH",
		how = "Press it to leap forward. Great for dodging!",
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
		short = "DECOY",
		how = "Press it to drop a decoy. The reindeer chases it instead of you!",
		levels = {
			{ cooldown = 40, seconds = 2.5 },
			{ cooldown = 34, seconds = 3.2 },
			{ cooldown = 28, seconds = 4.0 },
		},
	},
	Freeze = {
		button = true,
		icon = "❄",
		title = "SNOW FLURRY",
		short = "SNOW",
		how = "Press it to slow the reindeer down with a flurry of snow!",
		levels = {
			{ cooldown = 36, seconds = 2.5, factor = 0.5 },
			{ cooldown = 30, seconds = 3.0, factor = 0.45 },
			{ cooldown = 26, seconds = 3.5, factor = 0.4 },
		},
	},
	Lullaby = {
		-- the Mythic toy's own power: nothing else gives it
		button = true,
		icon = "🎵",
		title = "LULLABY",
		short = "SING",
		how = "Press it to sing the reindeer chasing you to sleep for a moment!",
		levels = {
			{ cooldown = 50, seconds = 3.5 },
		},
	},
	Shield = {
		icon = "🛡",
		title = "LUCKY SHIELD",
		short = "SHIELD",
		how = "A magic bubble. It blocks one catch all by itself, then comes back when you open a present.",
		levels = { { charges = 1 } },
	},
	Swift = {
		icon = "👟",
		title = "SWIFT",
		short = "SWIFT",
		how = "You run faster, always. Look for the sparkles at your feet!",
		levels = { { speed = 0.25 }, { speed = 0.5 }, { speed = 0.75 }, { speed = 1.0 } },
	},
	HeadStart = {
		icon = "🤫",
		title = "HEAD START",
		short = "HEAD START",
		how = "The reindeer takes longer to wake up when you grab a present.",
		levels = { { grace = 0.25 }, { grace = 0.5 }, { grace = 0.75 }, { grace = 0.95 } },
	},
	Trail = {
		icon = "🛷",
		title = "TRAIL BOOTS",
		short = "BOOTS",
		how = "You travel faster whenever you are not carrying a present.",
		levels = { { speed = 2 }, { speed = 4 }, { speed = 6 } },
	},
	Spark = {
		icon = "✨",
		title = "EXTRA SPARK",
		short = "SPARK",
		how = "One more magic spark: use one more power on every present you carry.",
		levels = { { sparks = 1 } },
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
	-- each does something no other toy does, and none of them wins by itself
	{ key = "Nutcracker", name = "Golden Nutcracker", rarity = "Legendary", gives = { { "Shield", 1 }, { "Heart", 1 } } },
	{ key = "Bell", name = "Santa's Sleigh Bell", rarity = "Legendary", gives = { { "Spark", 1 } } },
	{ key = "Lantern", name = "Aurora Lantern", rarity = "Legendary", gives = { { "Freeze", 3 } } },
	-- Mythic (1): one power of its own, strong for a moment, with a long rest
	{ key = "Sack", name = "Santa's Magic Sack", rarity = "Mythic", gives = { { "Lullaby", 1 } } },
}

-- World layout ---------------------------------------------------------------
-- One round world: the village in the middle, and one wedge-shaped region per
-- reindeer all the way round it. The village is the safe zone.
Config.VILLAGE_RADIUS = 100
Config.BASE_RING_RADIUS = 50 -- workshops stand on this ring, facing outwards
Config.BASE_SIZE = 20
Config.RING_ROAD_RADIUS = 88 -- clear ground between the workshops and the regions
-- Santa's Race Headquarters: the start line, in front of the way into the first region
Config.START_LINE_DISTANCE = 80 -- from the big tree
Config.START_PAD_SPACING = 6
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

-- The player's screen (rc4) ------------------------------------------------------
-- How the game is SHOWN, never how it is played: none of these is read by the rules.
-- From one level to the next (the banner at the top of the screen):
Config.SCREEN_LEVEL_COMPLETE_SECONDS = 2.4 -- "LEVEL 3 COMPLETE!"
Config.SCREEN_NEXT_LEVEL_SECONDS = 5 -- "NEXT: LEVEL 4 - DONNER" and what it is known for, counted from when the toy card has gone
Config.SCREEN_TRANSITION_MAX_SECONDS = 14 -- the two together never stay longer than this
-- The results:
Config.SCREEN_WINNER_SECONDS = 2.6 -- the winner's name, large, before the results card comes up
Config.SCREEN_FIREWORKS = 12 -- rockets over the village when somebody wins
Config.SCREEN_FIREWORKS_WINNER = 28 -- ... on the screen of the player who beat every reindeer
Config.SCREEN_FIREWORKS_CALM = 3 -- ... with "Fewer effects" (twice as many for the winner), 1.8 seconds apart
Config.SCREEN_FIREWORK_GAP = 0.6 -- seconds between rockets (never under 0.5: nothing blinks faster than twice a second)
-- Finding the way:
Config.SCREEN_TRAIL_CORNERS = 12 -- corners of the walkable way the server sends for the sparkle trail (RRPath)
Config.SCREEN_WAY_LIGHT_HEIGHT = 260 -- studs: the column of light at the way into a racer's next territory

-- rc4 look: headquarters, the AI racers' figures and the name tags --------------------
-- Looks only. Nothing in this block changes a rule, a speed, or who is in a race.
-- The place is "Santa's Race Headquarters"; the club whose crest is on it is ours.
Config.HQ_NAME = "Santa's Race Headquarters"
Config.CLUB_NAME = "North Pole Racing Club"
-- one palette for the arch, the signs, the podium, the start places and the bunting
Config.CLUB_COLORS = {
	red = { 170, 30, 44 }, -- deep red
	green = { 22, 92, 60 }, -- evergreen
	gold = { 248, 198, 76 },
	snow = { 246, 248, 252 },
	ink = { 24, 34, 58 }, -- writing on snow white
}
-- Where racers stand at headquarters (shared/Layout): studs between two places on the
-- start line (it was 6, START_PAD_SPACING above, which is used when this is nil), and
-- between two waiting places and their rows behind the line (they were 7 and 6).
Config.HQ_PAD_SPACING = 7
Config.HQ_LOBBY_SPACING = 8
Config.HQ_LOBBY_ROW_SPACING = 8
-- Name tags (client/NameTags). Sizes are for a screen 1080 pixels high and follow the
-- screen's height down to TAG_SMALLEST_SCREEN of that, so a phone's tags are smaller.
Config.TAG_NAME_PIXELS = 21 -- height of the letters of a name, close by
Config.TAG_KIND_PIXELS = 13 -- height of the letters of "AI racer"
Config.TAG_SMALLEST_SCREEN = 0.62
Config.TAG_FULL_SIZE_STUDS = 40 -- full size up to here ...
Config.TAG_SMALL_STUDS = 105 -- ... shrinking to TAG_SMALLEST by here ...
Config.TAG_SMALLEST = 0.62
Config.TAG_FADE_STUDS = 110 -- ... then fading, and gone at TAG_GONE_STUDS
Config.TAG_GONE_STUDS = 150
Config.TAG_ROWS = 3 -- how many rows a tag may be moved up when another is in its way
-- the top of the screen belongs to the level dots: a tag is kept below this share of
-- the screen's height (never fewer pixels than the second number), pushed down by at
-- most its own height; a tag that would have to go further is not shown
Config.TAG_TOP_BAND = 0.1
Config.TAG_TOP_BAND_MIN_PIXELS = 56
-- AI racers' figures (client/RivalAnimator): posed every frame within the first distance,
-- every other frame up to the second, and beyond that a few times a second
Config.RIVAL_ANIMATION_NEAR_STUDS = 110
Config.RIVAL_ANIMATION_FAR_STUDS = 240

return Config
