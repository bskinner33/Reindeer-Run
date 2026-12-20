# Reindeer Run — test results (v1.0 release candidate 1)

Last updated 2026-12-19 on branch `feature/playable-race`. Every run was on one Windows 11 PC with Roblox Studio 0.751.

This file keeps four kinds of evidence apart, because they are not equally strong:

1. **Automated** — run by the developer in Studio. Two sorts: *real sessions* (a real Studio server with two to six real Roblox clients on this PC; characters really walk, prompts and power buttons are really pressed by each client, the server and the client screens are inspected), and *rule tests* (the game's rule engine and saving code with a fake clock, fake positions and a pretend data store: exact, but no real characters, network or storage).
2. **Simulator** — real sessions with the clients inside Studio's phone and tablet simulator. Real screen sizes, notches and touch controls, but this PC's processor, graphics card and network. **Not a real-device test.**
3. **Live on Roblox** — the published game on Roblox's servers and real devices. **None has been done.** Only the owner can; the steps are in [RELEASE-CHECKLIST.md](RELEASE-CHECKLIST.md).
4. **People** — somebody playing. **Nobody has played version 1.0.** The first family playtest was of version 0.5.

Passing automated tests show that the rules hold and nothing breaks. They do not show that live matchmaking works, that a real phone keeps up, or that the game is fun.

## Results

`python tools/studio_test.py rc` runs the first nine lines in one go, building once. This is its last run, on the release candidate's game code (commit `05d9ca3`, after the fixes from the second read of the code; the same nine suites had also passed on the code before those fixes).

| Suite | What | Kind | Result |
| --- | --- | --- | --- |
| `unit` | Rule tests: race rules 72, saving and trophies 24, test switch 4 | Automated, rule tests | 100 passed, 0 failed |
| `release` | The file that would be published, attacked by two clients | Automated, real session | 33 passed, 0 failed |
| `play` | Two clients, a whole game | Automated, real session | 120 passed, 0 failed |
| `hud` | Screen layout: PC window + eleven modelled screens, 18 screen states each | Automated, real session | 20 passed, 0 failed |
| `crowd4` | Four clients | Automated, real session | 41 passed, 0 failed |
| `crowd3` | Three clients | Automated, real session | 38 passed, 0 failed |
| `soak` | Four clients, five races in a row, then an idle race | Automated, real session | 45 passed, 0 failed |
| `crowd6` | **Six clients: a full server** | Automated, real session | 43 passed, 0 failed |
| `soak6` | **Six clients, twelve races in a row**, then an idle race | Automated, real session | 75 passed, 0 failed |
| `play --tight-streaming`, `crowd4 --tight-streaming` | The same games with each device holding only what is within about 110 studs | Automated, real session | 120 passed, 0 failed; 41 passed, 0 failed |
| `hud --device …` | Screen layout in the Device Simulator, five devices | Simulator | all five passed (9 or 10 checks each, 0 failed) |
| `levels` | One client, all seven levels | Automated, real session | 9 passed, 0 failed |
| — | Anything on Roblox's servers; any real phone or tablet | Live | **not done** |
| — | People playing | People | **not done** |

The last three lines were run separately after the nine-suite run, on the same game code. The first tight-streaming run of `play` failed two checks; both were the test assuming that the whole world is on the device (it expected to count all nine presents of a region and all seven sleeping reindeer from one spot). The test was corrected to count what is loaded, and the result above is the run after that. Nothing in the game was changed for it. After that, only tests, tools, documents and pictures changed (one more test correction: the simulated-phone screen check now waits for the power buttons to be drawn instead of looking after a fixed two seconds); `unit`, `release` and `hud` were run once more on the final tree and passed with the same counts (100, 33 and 20).

## 1. Automated: real sessions

### Two players: `play` — 120 passed, 0 failed

One server and two clients play a whole game in about four and a half minutes. New in 1.0, on top of everything checked in 0.6:

| Area | Checked in the real session |
| --- | --- |
| Main menu | A new arrival sees Play Now, Play With Friends, How to play, Controls and Settings; the menu shows the countdown running behind it; Play Now puts it away; a player who is still looking at the menu when the race starts is racing all the same, and the menu says so |
| First-time guide | The objective bar shows step 1/4 on the way to the first reindeer |
| Streaming | Instance streaming is on; each client still sees the other player with a name tag, the nine presents that are out in every region, and every reindeer animated |
| Movement, honest | Up to the cheating checks, neither test player was judged too fast by either movement check. The most a walker was ever "ahead of their legs" was under 0.1 studs, of the 10 the pace check allows |
| Movement, cheating | A client teleports across the map with nothing in hand: put back where they were, no heart lost. A carrier teleports into the village: caught, present and one heart lost, present back in its place |

Unchanged from 0.6 and still checked: world (seven regions, six workshops, 98 places for presents); both screens show the same sleigh name and count down to the same moment; equal start; walking into a region with no gate or teleport; two grabs of one present at the same moment give it to exactly one player; chase, escape into the village, no catch possible there, reindeer never enters; opening only at your own chest, one level and one toy per present; power button pressed on the client really speeds the character up, rests, and refuses a second press, an unknown power and a made-up name; a prompt pressed from 108 studs away and forged grabs are refused; catch, reset while carrying, third catch and the full ten-second time-out; one winner, announced once on both screens; rematch with everything reset and presents in new places; Toy Book and How to play open; every sound file loads; a player leaving while carrying returns the present.

Health: no script errors on either client and no errors or warnings on the server. Server 59 updates per second; five updates slower than 100 ms, the longest 1.4 seconds while the world is built in the first second. Both clients about 60 frames per second.

In this run the winner was not caught at all and finished with Zoom 1, Dash 3, Decoy 2, Snow Flurry 2 and Swift 1 (in the run before the fixes the winner was caught once, by Vixen's pounce). The test player reacts in 0.3 seconds and never hesitates; it is not a child.

### Three, four and six players: `crowd3`, `crowd4`, `crowd6`

Every client is played at once by the test. Each run is one full seven-level race plus the start of a rematch.

| | `crowd3` | `crowd4` | `crowd6` |
| --- | --- | --- | --- |
| Result | 38 passed, 0 failed | 41 passed, 0 failed | 43 passed, 0 failed |
| Looks at the rules during the session (presents, lives, powers, workshops all consistent) | 5,269 | 5,542 | 4,819 |
| Server updates per second; slowest update | 60; 37 ms | 60; 36 ms | 60; 35 ms |
| Clients at the end | about 60 frames per second | about 60 | about 60 |
| The two leaders were caught | 7 and 0 times | 6 and 0 times | 1 and 3 times |
| Honest walkers judged too fast | none | none | none |

What each run checks, with every client really walking and pressing:

- **Start.** Everybody races, each at their own workshop, with equal stats; every screen lists every racer; all walk out together and arrive in the first region; each client sees all the others with their names.
- **One present, many hands.** All players press the same present at the same moment: exactly one gets it. The rest press a second one together: again exactly one.
- **Two carriers in one region** each either escape or lose their present and one heart.
- **Opening together.** Two players open at their own chests at the same moment: one toy and one level each, nothing for anyone else.
- **Leaving.** A player leaves while carrying: removed from the race and the standings, the present back in its place, the workshop free again, the race carries on.
- **A photo finish.** Two players hold their seventh present and open at the same moment: exactly one winner; the other keeps six levels and six toys. The results show once on every screen, winner first, without the player who left.
- **Rematch.** A new race starts by itself with everything reset, and a level can be completed in it.
- No script errors on any client; no errors or warnings on the server.

`crowd6` is new in 1.0 and is the first time a full server has been run. Six clients on one PC still held about 60 frames per second each, which says more about this PC than about phones.

### Races in a row: `soak` (four clients, five races) and `soak6` (six clients, twelve races)

Short races back to back (each ended by the race time limit, set to 75 seconds for the test), then a race that nobody plays. In every race some players play properly, one takes the golden present and stands still (caught again and again), and one takes a present and resets their character.

| | `soak` (4 clients, 5 races) | `soak6` (6 clients, 12 races) |
| --- | --- | --- |
| Result | 45 passed, 0 failed | 75 passed, 0 failed |
| Length of the session | 8 minutes | 18 minutes |
| What happened | 39 toys won, 39 catches, 18 resets while carrying | 90 toys won, 246 catches, 190 resets while carrying |
| Looks at the rules, all consistent | 7,912 | 18,026 |
| Objects on the server at the start of each race | 7,235 every time | 7,247 every time |
| Server memory at the start of each race | 1,681 to 1,703 MB, not rising | 1,729 to 1,784 MB, not rising steadily |
| Server updates per second, each race | 60 | 59 or 60; none slower than 100 ms (slowest 88 ms) |
| Objects on a client: world, screen | 7,206 and 121 every time | 7,206 and 133 every time |
| Client frames per second, each race | 58 to 60 | 54 to 59 |
| Honest walkers judged too fast | none | none |

Checked in every race: it starts clean (stats reset, shelves empty, every present back, every reindeer asleep); the time limit ends it with "Time's up!" and no winner, after a warning; every player is stopped. Afterwards: when nobody plays, the race is restarted after the set time (14 seconds in the test), players are warned first, and one player walking about keeps it going.

Nothing leaked: the number of objects on the server and on a client is the same at the start of every race, and script memory goes up and down without a trend. Total memory figures are Studio's, which holds the server and six clients on one PC; they are useful only for "not growing".

### The file that would be published: `release` — 33 passed, 0 failed

`python tools/build_place.py` writes the file you play and publish. This suite opens that file in Studio and checks:

- it contains the game (20 scripts) and no test code: nothing from a `Tests` folder, none of the test remote's or test service's names anywhere in any script;
- the server reads what players' machines send in **exactly one place**: the power button, in the main server script (the only other listener is one line that throws away, unread, anything sent up the server-to-client channel);
- **no script mentions** purchases, adverts, text boxes, web requests, messaging between servers, shared memory stores or teleporting between servers. This is how "no monetization, no typed text, nothing leaves Roblox, nobody is moved between servers" is enforced rather than promised;
- saving is off; the race is the approved seven levels; the version starts with 1.0; no level or toy is named after the protected red-nosed reindeer; instance streaming is on with the intended settings; the loading screen is in place;
- in a real two-client session of that file: test mode is off, the only remotes are the server-to-client message channel and the power button, a normal race starts with equal stats and speeds;
- each client then fires the message channel at the server, fakes its level and powers, presses every prompt in the game from far away (106 presses) and sends 211 made-up power-button presses (real names it does not own, junk, a 20,000-character name, 200 presses in a burst). Nothing changes on the server, no error is logged, and the server answers only 7 or 8 of each client's 317 with a refusal notice (the rest are dropped by the rate limits).

Limit: this is still inside Studio. Nothing has been checked in a published experience.

### With very little of the world loaded: `--tight-streaming`

Streaming is set so that a device holds what is within 384 studs of its player, which on a PC is most of the 254-stud world, so the ordinary sessions say little about what happens when far-away things are missing. For this run the test file is built with a target of 110 studs and a minimum of 64, so each device holds only its own neighbourhood: standing at a workshop, one of the seven sleeping reindeer is on the device, and in a region one of the nine presents can be too far away to be there.

- `play --tight-streaming`: **120 passed, 0 failed.** The whole two-player game: the arrow and trail lead to places that are not loaded yet, reindeer and presents are there on arrival, catches, time-out, results and rematch all work, no script errors on either client.
- `crowd4 --tight-streaming`: **41 passed, 0 failed.** Four players, including seeing each other with name tags at any distance and the photo finish.

This is the evidence that nothing on the device depends on far-away parts of the world. It is still a PC on a local connection: how quickly a real phone on real Wi-Fi receives a region as the player runs into it is a Live check (RELEASE-CHECKLIST.md, 3.8).

### Solo, all seven levels: `levels`

One client plays all seven levels against the real reindeer, taking green presents: **9 passed, 0 failed.** The whole run took 163 seconds and the player was not caught once (Comet 7 s, Cupid 13 s, Donner 15 s, Vixen 31 s, Nova 38 s, Blitzen 33 s, Dancer 26 s), finishing with Zoom 3, Dash 1, two Head Start toys and the Sleigh Bell. The test player knows the way and reacts in a third of a second; this shows the levels can be finished, not how hard they are for a child.

## 2. Automated: rule tests — 100 passed, 0 failed

**Race rules (72).** Everything listed for 0.6 (starting equal, late joining and coming back, grabs, catches, the village, presents, lives and time-out, resets, toys and rarity chances, every reindeer's behaviour, hiding places, the world's geometry, a whole four-player game with every rule checked on every step, the time limit and idle restart), and new in 1.0:

- **Magic sparks:** two button presses per present carried, free with nothing in hand, back for the next present, one more with the Sleigh Bell; a press with no spark left is refused and costs no cooldown.
- **Lullaby:** only with a present in hand and a reindeer awake and after you; it dozes, then wakes and carries on; cannot be repeated without resting.
- **Later reindeer shake magic off sooner:** Decoy, Snow Flurry, Lullaby and shield dizziness shortened by each level's factor.
- **Shield:** one charge at most however many shield toys are found; blocking uses a spark; no spark, no block.
- **Movement, every racer:** teleporting with nothing in hand puts you back and costs nothing; a lag spike is forgiven; a speed hack cannot outrun the budget.
- **Pace:** an honest walker and an honest carrier are never judged too fast in 40 and 30 seconds of running; 40% too fast (which the lag allowance alone would let pass for ever) is put back with nothing in hand and caught while carrying, within seconds (how many depends on how much honest running had been saved up: at most 9 seconds for a carrier, 4 straight after a grab); standing still for 20 seconds before a grab buys nothing; a connection that delivers 1.2 seconds of running in one lump, 36 times in a row, is not punished; **a connection that freezes for 1.5, 1.8, 2 or 2.2 seconds while running is not punished, then or in the twelve seconds after**; **a server that stalls for 1.2 seconds does not get anybody caught or put back**; a device half a second behind that finishes its Zoom late is not punished.
- **No shortcuts:** jumping to a present and pressing in the same instant is refused, and so is jumping to the chest and opening; the last few honest steps before a press are charged, not forgiven; a position that is not a number is refused for grabbing, is a put-back with nothing in hand and a catch while carrying, and leaves no bad number behind; a client that will not go where the game puts it stays unable to act and gets a new character; resetting with a safe present brings the player back where they were, and with empty hands back to the workshop.
- **Sparks at the grab:** a Zoom and a Dash still running at the grab use that present's two sparks; one that has run out costs nothing.
- **A race stays a race:** when the last opponent leaves before the end, finishing counts as a win and a race, and the results say so.
- **Nova** finds a hiding player sooner than the others.
- **Finishes for the Toy Book:** finishing all seven levels, and finishing without being caught, are counted for the winner only, in practice too.

**Saving and trophies (24), against a pretend data store.** The 16 from earlier versions (off by default and never on in an unpublished place; saves add to what the store holds so another server's save is not overwritten; a failed save loses nothing and doubles nothing; overlapping saves; leaving before loading; load failures; the last save retried, then given up without an error; rejoining while the earlier visit is still saving; server closing with slow and with dead storage; test accounts never stored), and new in 1.0:

- **Layout versions:** a first save is stamped; an old record is brought up to date in the same write that adds this visit's numbers, and reading alone never writes; several steps run in order, each once per record, and a second save does not repeat them; a record saved by a **newer** version is shown but never written, including when that is only discovered at the moment of writing; a step that breaks writes nothing at all.
- **Trophies:** stay at 1 whatever other servers write; are earned from the server's own counts, each once (the same toy twenty times is one toy found); every trophy looks at a number the server really counts and has no field other than a picture, a name, a sentence and a target.

**Test switch (4).** The automated-test controls switch on only in Studio, only in a never-published place, only when started by the test tool.

### Difficulty tables (same run)

Pretend runners take every present in every region several times and try to get home. "Beginner" reacts to a warning after 0.6 seconds and hesitates 0.7 seconds after grabbing; "practised" 0.3 and 0.3. The figures are how often the beginner got home, out of the tries (21 green, 15 red, 6 gold per level).

| Level | No toys: green | red | gold | Typical bag: green | red | gold | Luckiest bag: green | red | gold | Mythic only: green | red | gold |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 Comet | 21 | 9 | 6 | 21 | 15 | 6 | 21 | 15 | 6 | 21 | 15 | 6 |
| 2 Cupid | 19 | 9 | 3 | 21 | 12 | 6 | 21 | 12 | 6 | 21 | 15 | 6 |
| 3 Donner | 16 | 8 | 4 | 21 | 15 | 6 | 21 | 15 | 6 | 21 | 15 | 6 |
| 4 Vixen | 13 | 5 | 5 | 19 | 6 | 6 | 20 | 10 | 6 | 17 | 9 | 6 |
| 5 Nova | 13 | 2 | 4 | 21 | 13 | 6 | 21 | 15 | 6 | 21 | 8 | 6 |
| 6 Blitzen | 10 | 3 | 4 | 16 | 5 | 6 | 21 | 7 | 6 | 20 | 4 | 6 |
| 7 Dancer | 11 | 1 | 2 | 17 | 6 | 6 | 20 | 13 | 6 | 17 | 0 | 4 |

Typical bag: Zoom 1, Dash 1, Decoy 1, Swift 2. Luckiest bag: Zoom 3, Dash 3, Decoy 3, Snow Flurry 3, Lucky Shield, Swift 4 and the Sleigh Bell's extra spark, which is more than six presents can give. Mythic only: Santa's Magic Sack and nothing else.

What this says:

- **Every level can be finished with no toy powers** (about every second green present gets home on the last two levels; a catch costs a heart, not the level). Comet is safe for a beginner who takes a green present.
- **Toys help without deciding.** Before the 1.0 changes, three Epic toys gave 21 of 21 green and 15 of 15 red on every level. Now even the luckiest bag leaves the red presents a gamble on Vixen and Blitzen, and the one Mythic toy alone is about as good as a typical handful.
- **Something to watch with people:** once a runner has any button power, the gold present comes home nearly every time (6 of 6 on every level with the typical bag), although it is meant to be the riskiest. Two sparks used at the grab are enough to get clear, and the run from beside the reindeer is short. Only one gold present is out per region at a time, so in a full race it is contested, but a child playing alone may learn to take gold every time. If the playtest shows that, the levers are in `Config.luau`: gold's chances (`TIER_CHANCES.gold`), or how many sparks a gold present leaves.

What it does not say: how a child plays. The pretend runner knows the way home, never panics and never gets lost.

## 3. Simulator: screen layout

The `hud` suite walks one client through eighteen screen states (racing with all five power buttons and a shield, a reindeer warning with resting buttons, Roblox chat open, the longest pop-up message, toy reveal, Mythic toy reveal, a reveal with two gifts, the longest explanation, time-out, Help, Toy Book with trophies, welcome card, Controls, Settings, the main menu, the main menu with How to play, results, results when time ran out) and checks in each: nothing of ours is off the screen, no fixed panels overlap each other, none overlaps Roblox's chat window, thumbstick or jump button, pop-up messages stay clear of the standings, the warning and the hearts-and-powers strip, no text is cut off, and no text is less than 11 pixels tall.

**Automated (`hud`, 20 passed):** the real PC window 1096 × 663 (smallest text 16.6 px), and eleven screens calculated on that client with Roblox's controls placed where they were measured to be: short phone 705 × 338 (11.2 px), small phone 640 × 360, Galaxy S22, iPhone 13 with and without its notches, iPhone 16 Pro Max (all 11.4 px), Galaxy Tab A9+, iPad, iPad Pro 13-inch, laptop, desktop (15.0 to 25.7 px).

**Simulator (`hud --device …`):**

| Simulated device | Screen | Our scale | Smallest text | Result |
| --- | --- | --- | --- | --- |
| iPhone 13 | 749 × 388 | 0.60 | 11.4 px | passed |
| iPhone 16 Pro Max | 830 × 439 | 0.65 | 12.4 px | passed |
| Samsung Galaxy A06 | 705 × 338 | 0.60 | 11.4 px | passed |
| Samsung Galaxy Tab A9 | 1339 × 798 | 1.05 | 19.9 px | passed |
| iPad (10th generation) | 1179 × 819 | 1.08 | 20.5 px | passed |

Each is a real four-client session with the clients inside Studio's Device Simulator, confirmed to be touch devices, with Roblox's real thumbstick, jump button and chat window in place (on the iPhone 13: thumbstick at the bottom left, jump button at the bottom right, and nothing of ours under either in any of the eighteen states). No script errors on the client, none on the server.

What the simulator cannot tell: whether the buttons are comfortable for a child's thumb, whether 11-pixel text is readable on a real 6-inch screen, how fast a real phone draws the world, and anything about real touch (the simulator's "touch" is a mouse).

## 4. Performance and mobile readiness

**Measured (Automated, this PC, Studio):**

| | |
| --- | --- |
| Parts in the world | 5,734 (unchanged from 0.6) |
| Of which cast a shadow | 3,486 |
| Lights | 178 |
| Particle emitters | 57, none running all the time (snow, sparkles and fireworks are made on each device) |
| Signs and floating labels | 82 |
| Server | 59 to 60 updates per second with two to six players; the only slow updates are in the first second, while the world is built (about 1.4 s) |
| Clients | about 60 frames per second in every session, several client windows at once on one PC |
| With six clients, twelve races | server 59 to 60 updates per second, slowest single update 88 ms; clients 54 to 59 frames per second |
| With little of the world loaded (110 studs) | the same game, 120 of 120 and 41 of 41 checks |

**What was done for phones:**

- **Instance streaming is on** (it was off in 0.6, so every device held all 5,734 parts). A device now holds what is within about 384 studs of its player and never less than 96, and Roblox may drop far-away parts when the device is short of memory. If a player would walk into a part of the world that has not arrived, Roblox pauses them for a moment instead of letting them fall through. Characters are sent everywhere at once so friends never vanish; each reindeer arrives whole or not at all; after the game moves a player (a catch, a time-out) the server asks Roblox to send that place first. The game was reviewed for code that assumes far-away things exist: the screen arrow and sparkle trail point at a position the server sends rather than looking for a part, and the reindeer animator, prompts and beacons attach themselves as things arrive and let go as they leave.
- **"Fewer effects"** in Settings: a quarter of the snow, no sparkle trails on presents, no confetti or screen flashes, no shadows, no bloom. It switches itself on after two ten-second stretches under 22 frames per second.
- The loading card covers the first seconds instead of showing a half-arrived world.

**Not measured (Live):** frame rate, memory, loading time and heat on any real phone or tablet. With the world's whole radius at 254 studs and the streaming target at 384, a device with enough memory still ends up holding most of the world; how a low-memory phone copes is exactly what RELEASE-CHECKLIST.md steps 3.8 and 3.9 are for. If a real phone struggles, the next levers, in order: lower `StreamingTargetRadius` in `default.project.json` (the tight-streaming run above shows the game works at 110), fewer scenery pieces per region (one number per region in `src/shared/Regions.luau`), and switching shadows off for small scenery.

## 5. Seen in pictures

Pictures of the test windows were looked at by the developer. They are evidence that a thing appears on the screen in Studio on this PC, nothing more.

**From the staged picture session** (`photo --shots --plain-avatars`, four clients, 336 pictures): the village with its six workshops, tree and the two friendly reindeer; the archways, region signs and name beacons; Comet, Nova and Blitzen asleep on their beds with presents of all three colours around them; a player beside a sleeping reindeer; Comet awake and close behind a player who is running over the green safe line; the fireworks over the village after a win; the title cards.

**From the simulated phone** (`hud --device iphone_13 --shots --plain-avatars`): the main menu with Play Now and Play With Friends, the level line, the race standings, the hearts and sparks with the five power buttons, the arrow line, the help card, the Toy Book, the settings card with its three switches, the time-out countdown and the results board. The racing screen was looked at full size and sits inside the phone's screen, clear of its notch and of Roblox's own buttons; the cards were looked at as small pictures only (the measuring is done by the checks in section 2).

**What is staged in those pictures.** The pictures in [release/art/](release/art/) and [docs/](docs/) are real frames of the game, cropped to the game view, with nothing drawn on them afterwards except the captions of the storyboard. The scenes are arranged by test code so the camera catches them: the players are plain test figures named Player1 to Player4; for the chase picture Comet is woken without his yawn and runs a little faster than in a real race so that he stays in the frame; the winner picture is taken from above the village with the screen's own buttons hidden. The icon and the logos are the game's own title lettering over a game scene or a plain card. No picture shows a real account, avatar or person.

**Not looked at closely in pictures:** every region's scenery up close, the pounce ring and charge lane at the moment they show, a decoy, a hiding place in use, a present being opened frame by frame, Lullaby's notes, and the "Fewer effects" setting side by side with the full effects. The rules behind all of these are tested; how they look to a person is for the owner's live checks.

**There is no video.** A video on the game's page must be real play by a person; PUBLISHING.md says how to record one. [docs/demo-storyboard.jpg](docs/demo-storyboard.jpg) is the nearest thing here: six frames from the staged session, in order.

## 6. Not tested

- **Anything live.** Roblox's matchmaking, invitations, private servers, a second server starting when one is full, real internet lag, reconnecting through Roblox, streaming on a real connection.
- **Real phones and tablets.** Touch, thumb reach, readability, speed, memory.
- **People.** Whether it is fun, clear to a child, fair, or the right difficulty. Whether the first-present guide helps. Whether sparks are understood.
- **Sounds and music heard by a person.** They load; nobody has listened.
- **Saving against Roblox's real storage.** Pretend store only, and switched off.
- **A player joining a real session in the middle of a race.** Studio starts all its test clients together, so this is rule-tested only.
- **Game controllers.** Moving, jumping and the prompt use Roblox's defaults; power buttons have no controller buttons.
- **Long sessions** at real lengths: the 25-minute limit and 5-minute idle restart are tested shortened.
- **Rojo.** `default.project.json` is in Rojo's format but Rojo was not installed.

## Known limitations

Listed for the owner in [RELEASE-CHECKLIST.md](RELEASE-CHECKLIST.md), section 9. Security limits are in [SECURITY.md](SECURITY.md).
