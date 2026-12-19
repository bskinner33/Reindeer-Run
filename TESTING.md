# Reindeer Run — test results, known limitations, remaining tasks

Last updated 2026-12-19 for version 0.6 ("Multiplayer & Fun") on branch `feature/playable-race`. All runs were on one Windows 11 PC with Roblox Studio 0.751.

This file keeps five kinds of evidence apart, because they are not equally strong:

1. **Real session, automated** — a real Studio server with two, three or four real Roblox clients on this PC; characters really walk, prompts and power buttons are really pressed by each client, the server and the client screens are inspected.
2. **Studio Device Simulator** — the same real sessions with the clients running inside Studio's phone and tablet simulator (real screen size, notch, touch thumbstick and jump button). It is still this PC's processor, graphics card, mouse and network: **it is not a real-device test.**
3. **Rule tests** — the game's rule engine, saving and gathering code run inside Studio's Luau engine with a fake clock, fake positions, a pretend data store and a pretend Roblox. Fast and exact, but no real characters, physics, network, storage or teleports.
4. **Seen in pictures** — pictures of the test windows, looked at by the developer.
5. **Not tested** — nobody and nothing has checked it.

**Version 0.6 has not been played by a person, has not run on a real phone or tablet, and has not run on Roblox's own servers.** The first family playtest was of version 0.5. Passing automated tests show that the rules hold and nothing breaks; they do not show that the game is fun, or that a child finds the way without help. Do not call the game ready until the second family playtest below has been done.

`python tools/studio_test.py all` runs everything in sections 1 to 3 except the device runs and the solo difficulty probe. The table is the last run of each suite on the final code of this version (19 December 2026, run suite by suite).

| Suite | What | Result |
| --- | --- | --- |
| `unit` | Rule tests: race rules 54, saving 16, gathering into one server 8, test switch 4 | 82 passed, 0 failed |
| `release` | The file that would be published | 28 passed, 0 failed |
| `play` | Two clients, whole game | 113 passed, 0 failed |
| `hud` | Screen layout, PC window + eleven modelled screens | 20 passed, 0 failed |
| `crowd4` | Four clients | 40 passed, 0 failed |
| `crowd3` | Three clients | 37 passed, 0 failed |
| `soak` | Four clients, five races in a row, then an idle race | 44 passed, 0 failed |
| `hud --device …` | Screen layout in the Device Simulator, five devices | all passed; the smallest only after a fix (below) |
| `levels` | One client, all seven levels (difficulty probe) | 9 passed, 0 failed |

`unit`, `release`, `play` and `hud` were run again after the very last change. `crowd4`, `crowd3`, `soak`, `levels` and four of the five device runs were made a little earlier the same evening; the only code changed after them is in how the screen lays itself out on phones less than about 285 pixels high (section 2), which none of those runs use.

## What the second family playtest has to show, and how far the automated evidence goes

| The playtest should show | Evidence so far | Still needs people |
| --- | --- | --- |
| 1. Two or more people on separate devices in the same published private server | Rule tests of the gathering logic against a pretend Roblox (8). The sleigh name is on every screen in real Studio sessions. | **Everything real:** Studio has one server and no teleports. Whether Roblox puts the family in one server, and whether the game's own gathering works when it does not, is untested. Steps in QUICKSTART.md, section 3. |
| 2. Seeing one another and competing in the same race | Real sessions with 2, 3 and 4 clients: each client sees the others with name tags, same countdown, same race, same presents, one winner. | Real devices over the internet. A player joining a real session in the middle of a race (rule tests only: Studio starts all its test clients together). |
| 3. Finding the way without Travel Gates | There are none. In real sessions the screen arrow, the floating arrow and the sparkle trail are on and point at the next goal at every step of a level. | Whether a child follows them without an adult. |
| 4. A much bigger, more interesting world | Built and measured: racing ground about two and a half times v0.5; seven different regions; 5,734 parts; 60 frames per second on this PC. | Whether it feels interesting; speed on a real phone or tablet. |
| 5. Plenty of presents | 14 places and 9 presents out in every region, checked on server and client; a new one appears after each opening; different places each race. | Whether it feels like plenty. |
| 6. Toy variety without too many repeats | 30 toys, five rarities, repeat protection (rule tests); in the real two-player races the winner's seven presents gave four different powers in one run and six in another. | Whether the toys are exciting and the powers understood. |
| 7. Reindeer that get harder | Difficulty table below: simulated runners get home less and less often from level 1 to level 7; every level stays achievable with no toy powers. | Whether it is the right amount of hard for the children. Simulated runners are not children. |
| 8. Two complete multiplayer races | Real sessions play a full seven-level race and start the rematch; five short races in a row. | People doing it. |

## 1. Real session, automated

### Two-player game: `python tools/studio_test.py play` — 113 passed, 0 failed

One server and two clients play a whole game in about four and a half minutes. It passed three times in a row on the final rules (the last run on the very final code). What it proves:

| Area | Checked in the real session |
| --- | --- |
| World | Seven regions, six workshops, no Travel Gates anywhere, at least 12 places for presents in every region (98 in all), reaching 254 studs from the tree |
| Together | Both screens show the same sleigh name and "2 here"; each client has the other player's character with a name tag; both screens count down to the same moment; both wait by the tree |
| Start | Both become racers at separate workshops with equal stats and no powers; the screen shows level 1 with the reindeer's name, hearts, an arrow and a sparkle trail toward the first region; no power buttons yet; 9 presents out in every region, and each client shows exactly those |
| Walking there | Walking out of the village puts the player in the region (no gate, no teleport; 3 seconds from the workshop to Comet's region); both players are there together and see each other; the reindeer stays asleep; the hint changes to "grab a present" and the arrow points at one |
| Presents | Two players grabbing the same present at the same moment: exactly one gets it; it vanishes for everyone; the carrier visibly holds it and is slowed to the carrying speed |
| Chase and escape | Taking a present wakes the reindeer; it chases; reaching the village secures the present where the player crossed (nobody is teleported); no catch is possible in the village; the reindeer never sets foot in the village, walks home and sleeps |
| Opening | Only at your own Toy Chest; another player cannot open yours; one level and one toy per present; the toy appears on the workshop shelf; the reveal card is shown; the toy's power reaches the client, with a button if it is a button power; pressing again gives nothing; a new present appears somewhere else in the region |
| Power button | Pressed on the client through the game's one client-to-server message: Zoom speeds the real character up and the button shows it resting; pressing again while it rests does nothing; a power the player has not found, and a made-up power name, are refused; the boost wears off |
| Cheating | Prompt pressed from 108 studs away: rejected. Forged grabs from far away, for a later level, and for a present that is not out: rejected. Teleporting into the village while carrying: rejected, costs the present and a heart, present returns |
| Catch | Standing still with the golden present: caught, present and one heart lost, popped back to the village edge beside that region (not to the workshop), the screen shows it |
| Reset | Dying while carrying counts as a catch; respawn is at the workshop |
| Time-out | Third catch starts it; the player cannot move (even after respawning) and cannot grab; the screen shows it; it lasts the full 10 seconds; then three hearts, with level, toys and powers kept |
| Winning | One player completes all seven levels against the real reindeer; each present unlocks exactly one level; the race ends once; winner announced to both screens exactly once; standings in the right order; winner on the podium; nothing can be done during results |
| Rematch | A new race starts by itself; every race stat and every toy power is reset for both players; shelves empty; nine presents out everywhere, in different places from the race before; reindeer asleep; power buttons gone; level 1 can be completed again |
| Toy Book and help | Toy Book opens and lists this visit's toys out of 30, and lifetime numbers; How to play opens |
| Sounds | Every built-in sound file the game uses loads on a client (loaded, not listened to) |
| Leaving | A player who leaves while carrying a present: removed from the race, present returned (not lost, not duplicated), workshop freed, the remaining player carries on as practice and can still play |
| Health | No script errors on either client and no errors or warnings on the server for the whole session. Server: 59–60 updates per second with 5,734 parts; a handful of slow updates, the longest 1.4 to 1.6 seconds while the world is built in the first second of the session. Both clients about 60 frames per second |

In these races the winner took the green (easier) presents and was not caught once in seven levels; it finished with Zoom 3, Snow Flurry 3, Shield 1 and Swift 2 in one run and with Zoom 2, Dash 3, Snow Flurry 1, Swift 1, Head Start 2 and Trail Boots 1 in another. The test player has a 0.3-second reaction time and never hesitates; it is not a child.

Run history, for honesty: the first two runs of this suite on the new world failed (76 passed, 37 failed; then 77 passed, 36 failed). Both times the cause was in the test player's walking, not in the game: its route-finder stopped on the ring road about 13 to 20 studs short of its own toy chest, so the chest's button never appeared, nothing was opened, and every later check fell over. The route-finder was corrected (a place nearly straight in from the ring road is now walked to directly) and the third run passed in full. The same two runs showed one real weakness, fixed in the game: name tags were fixed to the character's head, which Roblox replaces when an avatar's looks arrive; they are now fixed to the body's root part.

### Three and four players: `crowd4` — 40 passed, 0 failed; `crowd3` — 37 passed, 0 failed

Every client is played at once by the test. Each run is one full seven-level race plus the start of a rematch, about four minutes. Both passed on their first run on the new world.

| Area | Checked in the real session |
| --- | --- |
| Start | All three or four players become racers, each at their own workshop, with equal stats; every screen's standings list them all |
| Walking out together | Everyone walks out of the village at the same moment and all arrive in the first region, together; each player's screen has all the others on it, with names; the reindeer stays asleep |
| Same present, same moment | All four (or three) players press one present together: exactly one gets it, exactly one character carries a present. The others then press a second present together: again exactly one. Two carriers in one region each either escape or lose exactly their present and one heart |
| Opening together | Two players open at their own chests at the same moment: each gets exactly one toy and one level; nobody else gains anything |
| Leaving mid-race | A player leaves while carrying a present: removed, present back in its place (not lost, not duplicated), workshop freed, the race carries on as a real race, standings on screen shrink by one |
| Competing finish | Two players each complete six levels against the real reindeer and hold their seventh present, secured. Both press their own Toy Chest at the same moment: the race ends with **exactly one winner**; the other keeps six levels and six toys; the results list winner, runner-up and others in order without the player who left; every remaining screen shows the results exactly once; pressing the chest again does nothing |
| Leaving between races | Four players: one leaves while the results are showing, and the rematch is a real race for the two who stay. Three players: one leaves during the countdown, and the rematch is a practice run for the one who stays |
| Rematch | Starts by itself; every race stat reset; shelves empty, presents back, reindeer asleep; a level can be completed again |
| Rules watch | About 17 times a second for the whole session the test checked that every owned present is held by exactly its owner, lives and toy powers are within limits, no more than nine presents are out in a region and no two racers share a workshop: never broken (4,081 looks in the four-player run, 3,890 in the three-player run) |
| Health | No script errors on any client, no errors or warnings on the server, 60 updates per second, no update slower than 100 ms (slowest 36 ms), clients about 60 frames per second |

The reindeer did catch these test players: in the four-player run one leader lost a present to Cupid's pounce and one to Dancer's plain chase; in the three-player run one leader was caught twice by Donner (once by the charge, once while he was still stomping). Which player wins the same-moment presses differs from run to run; the checks are about there being exactly one, not about who.

### Five races in a row: `soak` — 44 passed, 0 failed

Four clients play five 75-second races back to back (each ended by the race time limit, set short for the test), then a race that nobody plays. In every race two players play properly, one takes the golden present and stands still (caught again and again), and one takes a present and resets their character. In total: 39 toys won, 39 catches, 18 resets while carrying.

| Measured at the same quiet moment at the start of each later race | Race 2 | 3 | 4 | 5 | 6 |
| --- | --- | --- | --- | --- | --- |
| Objects on the server (without the players' own characters) | 7,235 | 7,235 | 7,235 | 7,235 | 7,235 |
| Objects in the world on a client | 7,206 | 7,206 | 7,206 | 7,206 | 7,206 |
| Screen objects on a client | 97 | 97 | 97 | 97 | 97 |
| Server script memory (KB) | 5,252 | 5,458 | 5,096 | 5,780 | 5,262 |
| Client script memory (KB) | 3,600 | 3,465 | 2,974 | 2,927 | 2,915 |
| Server total memory (MB, includes Studio itself) | 1,683 | 1,705 | 1,704 | 1,697 | 1,713 |
| Client total memory (MB, includes Studio itself) | 1,821 | 1,823 | 1,859 | 1,888 | 1,870 |

Server: 60 updates per second in every race, none slower than 100 ms (slowest 39 ms in eight minutes). Client: 58 to 60 frames per second. Object counts are identical from race to race; script memory goes up and down as Roblox tidies it. Total memory wanders upward by about 30 MB on the server and 50 MB on the client over the five races, inside a Studio process of 1.7 to 1.9 GB; the test's own limits for growth were not reached, but five races are too few to call that flat. An hour-long session has not been run.

Compared with v0.5 the world is bigger (7,235 objects against 4,061) and the server's scripts hold more (about 5 MB against under 2 MB: the reindeer's maps of their regions).

The same run checks on real clients what the rule tests check with a fake clock:

- **Race time limit:** each race ends with no winner, the screen says "Time's up!", and players were warned once beforehand. Every following race starts clean, and every test player stops when a race ends.
- **Idle restart:** with nobody moving, the players are warned, then told, and the race restarts with a countdown (after 14 seconds in the test; 5 minutes in the real settings) and everybody gets a fresh race. One player walking about keeps a race going past that time.
- **Rules watch:** 7,904 looks, never broken.

### The file that would be published: `release` — 28 passed, 0 failed

`python tools/build_place.py` writes the file you play and publish. This suite opens that file in Studio and checks:

- it contains no test code at all: 17 scripts, none from a `Tests` folder, none of the test remote's or test service's names anywhere in any script;
- the server listens to players' machines in **exactly one place**: the power button, in the main server script. (Version 0.5 had none. A button on the screen needs one; it carries only a short name, is rate-limited, and the rules decide whether that player has that power and whether it has rested.) The build itself stops if a second listener appears;
- saving is off, the race is the approved seven levels;
- in a real two-client session of that file the server reports test mode off, the only remotes are the server-to-client message channel and the power button, and a normal race starts with equal stats and speeds;
- a client that fires the message channel at the server, fakes its level and powers, presses every prompt in the game from far away (106 presses) and sends 211 made-up power-button presses (real names it does not own, junk, a 20,000-character name, and 200 presses in a burst) changes nothing on the server.

The test build (a separate file, never published) additionally refuses to enable its test controls unless three things are all true: it is running inside Studio, the place has never been published (place id 0), and it was started by the test tool. Those rules are rule-tested (4 tests).

Limit: this is still inside Studio. Nothing has been checked in a published experience by the developer.

### Solo practice, all seven levels: `python tools/studio_test.py levels` — 9 passed, 0 failed

One real client plays every level against the real reindeer, taking green presents. One run on the final code: all seven levels in 169 seconds, never caught.

| Level | Time | Caught | Powers after opening |
| --- | --- | --- | --- |
| 1 Comet | 7 s | 0 | Dash 1 |
| 2 Cupid | 12 s | 0 | Zoom 2, Dash 3, Decoy 2, Snow Flurry 2, Shield 1 |
| 3 Donner | 15 s | 0 | + Snow Flurry 3 |
| 4 Vixen | 30 s | 0 | + Swift 1 |
| 5 Rudolph | 38 s | 0 | + Head Start 2 |
| 6 Blitzen | 32 s | 0 | + Zoom 3 |
| 7 Dancer | 35 s | 0 | + Head Start 3 |

This run says little about difficulty: on level 2 the runner drew Santa's Magic Sack, the one Mythic toy (a 1-in-100 draw from a green present), and played the rest with nearly every power. It does show the whole solo practice run working from start to results, and how strong the Mythic toy is: a child who finds it early has an easy race. For difficulty without toys, see the difficulty table in section 3 and the catches in the three- and four-player runs.

## 2. Studio Device Simulator and screen layout

The `hud` suite walks one client through twelve screen states (racing with every power button and a shield, a reindeer warning with resting buttons, Roblox chat open, a long pop-up message, toy reveal, toy reveal with many powers, time-out, Help, Toy Book, welcome card, results, results when time ran out) and checks in each: nothing of ours is off the screen, no fixed panels overlap each other, none overlaps Roblox's chat window, thumbstick or jump button (measured on that client), pop-up messages stay clear of the standings, the warning and the hearts-and-powers strip, no text is cut off, and no text is less than 11 pixels tall.

`python tools/studio_test.py hud` — 20 passed, 0 failed:

| Screen | How | Result | Smallest text |
| --- | --- | --- | --- |
| PC window 1096 × 663 | real client | pass | 16.6 px |
| Short phone 705 × 338 (the size the simulated Galaxy A06 reports) | calculated: the display laid out for that size on the PC client, with Roblox's controls placed where they were measured to be | pass | 11.2 px |
| Small phone 640 × 360, Galaxy S22 772 × 360, iPhone 13 (750 × 390 inside its notches, 844 × 390), iPhone 16 Pro Max 956 × 440 | calculated, as above | pass | 11.4 px |
| Galaxy Tab A9+ 960 × 600, iPad 1180 × 820, iPad Pro 13-inch 1376 × 1032, laptop 1366 × 768, desktop 1920 × 1080 | calculated, as above | pass | 15.0 to 25.7 px |

The first run of this suite on the new screen failed on the five phone sizes then in the list: the new reindeer warning ("STOMP! Step out of the red lane!") was cut off. It now has shorter words at a fixed size ("STOMP! Leave the red lane!"), and the suite passes.

Device Simulator (`python tools/studio_test.py hud --device <ids>`), each a real session with touch controls:

| Device | Size (pixels) | Result | Smallest text |
| --- | --- | --- | --- |
| Samsung Galaxy A06 | 705 × 338 | **failed, fixed, then passed** (see below) | 11.4 px |
| iPhone 13 | 749 × 388 | pass | 11.4 px |
| iPhone 16 Pro Max | 830 × 439 | pass | 11.4 px |
| Samsung Galaxy Tab A9 | 1339 × 798 | pass | 21.4 px |
| iPad (10th generation) | 1179 × 819 | pass | 20.5 px |

The Galaxy A06 is the shortest screen tried. With Roblox's top bar on it, 280 pixels are left, and in the first run a pop-up message would have overlapped the new hearts-and-powers strip in eight of the twelve states. Two changes followed: the pop-up message is given less height on very short screens, and on such screens the whole display is drawn about 1% smaller so that the tallest card is not cut off (smallest text 11.2 px). That screen size was also added to the calculated list above, so every later run checks it. The A06 then passed twice in the simulator; in both of those sessions Studio happened to give the test client no top bar (it does that in some sessions), so the squeezed case itself is proven by the calculated run, not by the simulator runs.

The four larger devices were run before those two changes, which only act on screens with less than about 285 pixels of usable height.

What the Device Simulator cannot tell: whether the buttons are comfortable for a child's thumb (the new power buttons most of all), whether 11-pixel text is readable on a real 6-inch screen held at arm's length, how fast a real phone draws the bigger world, how Roblox's chat behaves on a real device, and anything about real touch (the simulator's "touch" is a mouse).

## 3. Rule tests: `python tools/studio_test.py unit` — 82 passed, 0 failed

**Race rules (54).** These cover every approved rule and every new one, including ones a real session cannot reach:

- Two players start at separate workshops with equal stats; solo practice; a second player turns it into a race; practice completion is not a win; more players than workshops: those who sat out go first next time
- **Late joining:** a late joiner joins the running race at once at level one with an equal start; with every workshop taken they are first in line for the next race; a racer who drops out and comes back carries on where they were, and no penalty is dodged that way; coming back after the race ended is a fresh start; with late joining switched off a late joiner waits, as in v0.5
- Pickup wakes the reindeer after the head start; competing pickups cannot duplicate a present
- A catch removes the present and exactly one life and pops you back to the village edge; reaching the village secures the present and stops catches; reindeer never enter the village; only your own workshop opens your own secured present; a carried (unsecured) present cannot be opened
- **Presents:** nine out per region; a new one appears after one is opened; a different mix every race and every server
- Third catch gives the 10-second time-out at the workshop, then three lives, progress kept; reset while carrying is a catch; reset cannot shorten a time-out; a secured present survives a reset; disconnect returns the present and frees the workshop
- Grab distance and region checks; teleporting to the village rejected and penalised; roaming is free without a present, leaving the region with one is a catch; ordinary running, a Zoom and a lag spike do **not** trip the movement check
- **Toys:** thirty toys, every rarity filled, chances add up to 100%, every toy has a picture and can be built; rarity rolls follow the listed chances; red and gold presents are luckier; toys not yet found this visit come first, across races, per player; a toy that cannot make anything stronger gives back a heart instead
- **Powers:** Swift and Head Start are capped; Trail Boots only help when not carrying; Zoom and Dash speed you up briefly, then need a rest; unknown or missing powers are refused; the reindeer goes for a Decoy and is confused; Snow Flurry slows only your own reindeer; Lucky Shield blocks one catch and comes back when a present is opened; deep snow slows players and smooth ice speeds them up
- First to finish the last level wins exactly once; the rematch resets everything
- **Reindeer:** catches a standing carrier, walks home and sleeps; chases the nearest carrier and ignores players without presents; every reindeer finds its way round walls to a player who stands still and never walks through anything; climbing onto a piece of scenery with a present is no escape on any level; Cupid's pounce (staying in the ring is a catch, leaving it is not); Donner's charge along a lane (stepping aside dodges it), Blitzen charges twice; hiding places (the reindeer loses you, looks about and goes home; a keen nose finds you sooner; ducking in right in front of it does not work)
- **World:** seven regions all the way round the village, workshops inside it, nothing overlapping; every present, hiding place and den can be reached, by players and by the reindeer
- Four simulated players race a whole game against the reindeer with every rule checked on every step
- Race time limit and idle restart, as in v0.5 (using a power button counts as playing)

**Saving (16), against a pretend data store.** Unchanged from v0.5 and still off by default: saving never touches the store while off and never switches on in an unpublished place; when on, saves add to what the store holds, a failed save loses nothing, overlapping saves cannot happen, leaving early or before loading loses nothing, a store that never answers cannot hold a closing server open.

**Gathering into one server (8), against a pretend Roblox.** The oldest server with players is home; two people who landed in two servers end up in the older one; whichever order the servers look in, nobody is passed back and forth; a full home is left alone; nobody is moved more than twice in a visit; if the shared list cannot be reached nobody is moved and nothing breaks; a refused teleport is tried twice, then the player is told and left in peace; switched off, it never reads, writes or moves.

**Test switch (4).** The automated-test controls switch on only in Studio, only in a never-published place, only when started by the test tool.

### Difficulty table (from the same run)

Simulated runners take every present in every region several times and try to get home. "Beginner" reacts to a warning after 0.6 seconds and hesitates 0.7 seconds after grabbing; "practised" 0.3 and 0.3. The figures are how often the runner got home, out of the tries.

**With no toy powers at all (the weakest possible toys):**

| Level | Green, beginner | Green, practised | Red, beginner | Gold, beginner | Mostly caught by |
| --- | --- | --- | --- | --- | --- |
| 1 Comet | 21 of 21 | 21 of 21 | 9 of 15 | 6 of 6 | plain chase (red presents only) |
| 2 Cupid | 19 of 21 | 20 of 21 | 9 of 15 | 3 of 6 | pounce |
| 3 Donner | 16 of 21 | 18 of 21 | 8 of 15 | 4 of 6 | charge |
| 4 Vixen | 13 of 21 | 16 of 21 | 5 of 15 | 5 of 6 | pounce |
| 5 Rudolph | 13 of 21 | 15 of 21 | 2 of 15 | 4 of 6 | charge |
| 6 Blitzen | 10 of 21 | 14 of 21 | 3 of 15 | 4 of 6 | double charge |
| 7 Dancer | 11 of 21 | 11 of 21 | 1 of 15 | 2 of 6 | charge and pounce |

**With a typical handful of toys** (Zoom 1, Dash 1, Decoy 1, Swift 2, used sensibly): green presents 19 to 21 of 21 on every level for the beginner; red presents between 4 of 15 (Vixen) and 15 of 15.

What this says: Comet is safe for a beginner who takes a green present; every level can be finished with no toy powers at all (roughly every second green present gets home on the last two levels, and a catch costs a heart, not the level); the deep red presents are a real gamble from level 4; toys make a large difference. What it does not say: how a child plays. The simulated runner knows the way home, never panics and never gets lost. With toys the later levels may be too easy, and without them levels 6 and 7 may be too hard for the youngest. That is a playtest question; every number is in `src/shared/Config.luau`.

## 4. Seen in pictures

Pictures of the client windows from the runs above (`--shots`) were looked at by the developer for: the village and workshops, the archways and name beacons of the regions, the objective line with its arrow in each step of a level, the sparkle trail and floating arrows, a competing grab ("Someone already grabbed that one!"), Vixen chasing through the woods and standing dizzy after a miss, Rudolph's cave, the power buttons with their stars, the toy reveal card for an epic toy, name tags with level and hearts, the results board and the rematch. Found and fixed from the pictures: a player's own name tag sat in the top of their own view and is now hidden on their own screen (the others still see it).

Not looked at closely yet in pictures: every region's scenery up close (the test players take the shortest way), the pounce ring and charge lane at the moment they show, a decoy, a hiding place in use.

The pictures in `docs/` (used by QUICKSTART.md) come from these automated runs with `--plain-avatars`, which dresses the test players as plain coloured figures: Studio otherwise dresses every test player in the avatar of the account that is signed in. No picture of a real account's name or avatar is in the repository.

## 5. Not tested

- **People playing version 0.6.** Whether it is fun, clear to a child, or fairly balanced for human reactions.
- **Playing together on Roblox's servers.** Whether two devices land in one server, whether the game's gathering (teleport to the oldest server) works, how long it takes, what a player sees during it. The first playtest's "separate worlds" could have been separate servers or the old far-apart paddocks; from here it cannot be told which (QUICKSTART.md asks the one question that decides it).
- **Joining a real session in the middle of a race**, and leaving and coming back. Rule tests only.
- **Real phones and tablets.** Real touch, thumb reach for the power buttons, readability, and above all speed: the world has 5,734 parts with streaming off, which ran at 60 frames per second on this PC and has not been drawn by a phone.
- **More than four players in a real session.** Six workshops exist; five and six racers are rule-tested only.
- **Saving against Roblox's real storage.** Pretend store only, and switched off.
- **Real internet lag.** All clients ran on the same PC as the server.
- **Hearing the sounds.** They load; nobody has listened to them.
- **Game controllers.** The power buttons have no controller buttons yet.
- **Rojo.** `default.project.json` is in Rojo's format but Rojo was not installed.
- **Long sessions**, and the 25-minute time limit and 5-minute idle restart at their real lengths on real clients.

## Known limitations

- A prompt only works while it is on the player's screen and within 10 studs (standard Roblox behaviour).
- Anti-cheat is basic: the server checks distance, ownership, power ownership and rests, and movement speed while carrying. Slow speed hacks and cheating while not carrying are not detected. For a private family game this is documented rather than solved.
- A player who is flung far out of the region while carrying a present is treated as caught.
- Streaming is off, so every device loads the whole world. If real phones struggle, the first things to try are fewer scenery pieces per region (one number per region in `src/shared/Regions.luau`) and then streaming.
- Decoy and Snow Flurry act on the reindeer only, by design: no power touches another player.
- Sounds are simple jingles from Roblox's built-in effects. There is no music.
- If more than six players join, the extra players watch until the next race.
- The Toy Book and lifetime numbers last for one visit (saving is switched off by default); repeat protection for toys also lasts one visit.
- A race that reaches the 25-minute limit has no winner.
- The results board is sized for six players and looks empty with two.

## Second family playtest

Set-up is in [QUICKSTART.md](QUICKSTART.md). Play at least two full races with two or more players on different devices and note:

**Together**
1. Did both devices show the same sleigh name straight away? If not: did the game move one of you by itself, how long did it take, and what did the screen say? Did you need Roblox's "Join friend"?
2. Could you see each other by the tree, and each other's names out in the regions?
3. Did someone joining in the middle of a race start racing at once? Did someone who left and came back carry on?
4. About the first playtest: could the children see each other by the tree before that race started?

**Finding the way**
5. Did every player find the first reindeer without help? Their own toy chest? The way back to the village when chased?
6. Was anything on the way confusing (the arrow, the sparkle trail, the archways)?

**The game**
7. Were there enough presents? Did anyone find none to grab?
8. How many different toys did each player find in a race? Did the same toy come up more than felt right?
9. Did the children understand and use the power buttons? Which powers did they like?
10. Which reindeer was too easy or too hard? How many times was each player caught, and by what (chase, charge, pounce)? Was a warning noticed in time?
11. Did anyone use the crawl-throughs or the hiding places?
12. Did anything unfair happen (caught inside the village, a present vanishing, a time-out that felt wrong)?
13. Did each race end with one clear winner, and did the next race start by itself with everyone equal again?

**Devices**
14. Phone or tablet: are the Grab / Open buttons and the power buttons easy to tap? Is any text too small? Does anything of ours sit under a thumb, the thumbstick, the jump button or Roblox's chat?
15. Any stutter or slow-down, where in the world, and on which device?

**The designers**
16. What do the designers want changed about the world, the toys or the reindeer?

## Remaining tasks

1. Owner: review the pull request; publish the new version privately; do the second family playtest (checklist above).
2. Fix whatever real devices and Roblox's servers show; playing together first.
3. Tune `Config.luau` from the playtest answers (reindeer speeds and warnings, how many presents, toy chances, power strengths and rests).
4. Owner: try saving in the published private experience (README, "Saving the Toy Book between visits"); only then consider switching it on by default.
5. Later: music and richer sounds, controller buttons for powers, more toys (the list is built to hold 60 or more), more scenery where regions feel empty.
