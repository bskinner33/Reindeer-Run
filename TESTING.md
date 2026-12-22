# Reindeer Run — test results (v1.0 release candidate 3)

Last updated 2026-12-22 on branch `feature/playable-race`. Every run was on one Windows 11 PC, in Roblox Studio.

This file keeps four kinds of evidence apart, because they are not equally strong:

1. **Automated**: run by the developer in Studio. Two sorts: *real sessions* (a real Studio server with one to six real Roblox clients on this PC; characters really walk, prompts and screen buttons are really pressed by each client, the server and the client screens are inspected), and *rule tests* (the game's rule engine, the AI racers, the map and the saving code with a fake clock, fake positions, pretend players and a pretend data store: exact, but no real characters, network or storage).
2. **Simulator**: real sessions with the clients inside Studio's phone and tablet simulator. Real screen sizes, notches and touch controls, but this PC's processor, graphics card and network. **Not a real-device test.**
3. **Live on Roblox**: the published game on Roblox's servers and real devices. **None has been done.** Only the owner can; the steps are in [RELEASE-CHECKLIST.md](RELEASE-CHECKLIST.md).
4. **People**: somebody playing. The owner played candidate 2 in Studio and asked for the redesign that is candidate 3. **Nobody has played candidate 3.**

Passing automated tests show that the rules hold and nothing breaks. They do not show that live matchmaking works, that a real phone keeps up, that a guarded present is exciting to take, that a child notices what a toy does, that headquarters is clear, or that the default difficulty suits a child. Automated tests do not show that the game is fun.

## Results

Every result in the table, and every number in sections 1 to 4, is from the final run, in the night of 21 to 22 December, on the final game code. It had three parts:

1. `python tools/studio_test.py rc`: sixteen suites in one go, building once, from 23:46 to 01:42. Fifteen passed. One check of `rivals6` failed, through a fault in the test (below).
2. On the same code, from 01:42 to 02:20: `review`, `levels`, the five simulator runs and four tight-streaming sessions. All passed.
3. After one change to test code only (the correction for that fault), the four AI-racer sessions that share the changed test file were run again: `rivals6` twice, then `rivals3`, `rivals1` and `soakai`, from 02:21 to 02:48. All five runs passed: 31 and 31, 59, 44 and 43 checks, 0 failed. The file that is played and published contains no test code and is not changed by this.

An earlier run of the sixteen suites, in the evening of 21 December (19:46 to 21:48), found a fault in the game. Its results are not in the table. They are under "What failed on the way".

| Suite | What | Kind | Result |
| --- | --- | --- | --- |
| `unit` | Rule tests: race rules 80, AI racers 21, saving and trophies 24, test controls 4 | Automated, rule tests | 129 passed, 0 failed |
| `map` | Every territory's plan, then every one of the 280 places for a present taken and run home by pretend players | Automated, rule tests | 5 passed, 0 failed |
| `release` | The file that would be published, attacked by two clients | Automated, real session | 38 passed, 0 failed |
| `slice` | **One new player's first minutes**, from headquarters to the second reindeer, with five AI racers | Automated, real session | 67 passed, 0 failed |
| `powers` | Every toy power used on one real client and measured (AI racers off) | Automated, real session | 57 passed, 0 failed |
| `play` | Two clients, a whole game (AI racers off) | Automated, real session | 131 passed, 0 failed |
| `hud` | Screen layout with six racers in the table: PC window and eleven modelled screens, 6 screen states at headquarters and 20 in a race | Automated, real session | 38 passed, 0 failed |
| `rivals1` | **One person and five AI racers**, a whole race that an AI racer wins, then a rematch | Automated, real session | 44 passed, 0 failed |
| `rivals3` | **Three people and AI racers**: arriving, dropping out, coming back, a person winning | Automated, real session | 59 passed, 0 failed |
| `crowd4` | Four clients (AI racers off) | Automated, real session | 48 passed, 0 failed |
| `crowd3` | Three clients (AI racers off) | Automated, real session | 45 passed, 0 failed |
| `soak` | Four clients, five races in a row, then an idle race (AI racers off) | Automated, real session | 46 passed, 0 failed |
| `soakai` | Two people and four AI racers, five races in a row, then an idle race | Automated, real session | 43 passed, 0 failed |
| `rivals6` | **Six people, no AI racers**; one leaves and an AI racer fills in | Automated, real session | 30 passed, 1 failed in the run (a fault in the test); 31 passed, 0 failed when run again, twice |
| `crowd6` | Six clients: a full server of people | Automated, real session | 50 passed, 0 failed |
| `soak6` | Six clients, twelve races in a row, then an idle race | Automated, real session | 76 passed, 0 failed |
| `levels` | One client alone (AI racers off), all seven levels | Automated, real session | 9 passed, 0 failed |
| `review` | The Studio-only review tools: every level button, every toy, and where they may be on | Automated, real session | 34 passed, 0 failed |
| `play`, `crowd4`, `rivals1`, `rivals3` with `--tight-streaming` | The same games with each device holding only its own neighbourhood | Automated, real session | all four passed (130, 48, 44 and 59 checks, 0 failed) |
| `hud --device …` | Screen layout in the Device Simulator, five devices, six racers in the table | Simulator | all five passed (16, 16, 17, 17 and 17 checks, 0 failed) |
| - | Anything on Roblox's servers; any real phone or tablet | Live | **not done** |
| - | People playing candidate 3 | People | **not done** |

`play`, `crowd3`, `crowd4`, `crowd6`, `soak`, `soak6`, `levels`, `powers` and `review` run with `RIVALS_ENABLED = false`: they are the people-only game. The sessions with AI racers are `slice`, `rivals1`, `rivals3`, `rivals6`, `soakai`, `hud` and the two-client session of `release`.

**What failed on the way, and what was done.** One check failed in the final run, through a fault in the test. The evening run before it ended with five of its sixteen suites failing (`unit`, `slice`, `crowd4`, `crowd3`, `crowd6`), and one of the five simulator runs after it did not start. One cause was a fault in the game, which was fixed before the final run. The others were faults in the tests.

In the final run, a fault in the test (the game was not changed for it):

- `rivals6`, 30 passed and 1 failed: "lobby: a player sees all 5 figures on their own screen, each with a name tag that says "AI racer"". The FAIL line carries no counts. That is what the check prints when the first player's device has returned no picture of its screen at all. The test asked 1.5 seconds into the lobby, with six clients starting on one PC. Every later check of the session passed. It is the same kind of fault as the `slice` one below: a fixed wait. The test code (`src/server/Tests/RivalSession.luau`, shared by `rivals1`, `rivals3`, `rivals6` and `soakai`) now waits for the screen to show the figures and their tags, up to 15 seconds, and reports how long it took. All four suites were run again with it. `rivals6` passed twice, 31 passed and 0 failed each time: the first player's screen showed the AI racers and their name tags 1.2 seconds after the test began to look in one run and 6.8 seconds in the other. `rivals3` passed again (59 passed, 0 failed; 3.3 seconds), `rivals1` passed again (44 passed, 0 failed; 3.0 seconds) and `soakai` passed again (43 passed, 0 failed; it does not make this check, so it reports no time). Three of those four times are longer than the 1.5 seconds the test used to wait. The file that is played and published contains no test code and is not changed by this. **It is not known whether a real six-player server shows the AI racers' name tags promptly.** That is a Live check.

In the evening run, a fault in the game, found by the tests and fixed in the game:

- **The winners' podium stood in the way.** `crowd4` (32 passed, 1 failed), `crowd3` (30 passed, 1 failed) and `crowd6` (48 passed, 2 failed) failed in the evening run. Test players walking from Comet's territory to Cupid's were stopped again and again. The line "walk: stuck" is in that run's output 115 times: 43 in `crowd4`, 40 in `crowd3`, 7 in `crowd6`, and 25 in the three soak sessions (4, 7 and 14), which passed because their checks do not need anybody to get far. `crowd3` was run again with extra reporting (30 passed, 1 failed). It showed both walkers pinned at world position (38, 59), 70 or 71 studs from the tree, inside the village: against the solid back board of the winners' podium. The straight village route from one territory's way in to the next clipped the end of the board when a present had been opened a few studs inside the village. AI racers use the same route and their figures are moved by the server, so they would have walked through the board. **Fixed in the game** (`src/shared/Layout.luau`: `layout.route` now goes round the podium by its outer end), with a new rule test, "headquarters: no way through the village crosses the winners' podium - racers and AI racers go round its board". It checks the routes from every place on the start line, ten lobby spots and 20 points round each territory's way in to every territory's door. In the final run, on the fixed code, `crowd4`, `crowd3` and `crowd6` passed (48, 45 and 50 checks, 0 failed), and the line "walk: stuck" is not in its output at all. The fault did not show in every run: a tight-streaming `crowd4` on the same code as the evening run had passed with 48 passed and 0 failed. That is why it took a full run to find.
- **What failed in each.** In `crowd4` the check that failed was "race: two players each completed 6 levels and hold their last present, secured": the leaders did not get past the podium. In `crowd6` the leaders did finish, and the two checks that failed were at the moment a player was to leave while carrying. The log has, in this order: that player losing a present to the reindeer on level 1, 3.8 seconds after the grab; the failed check "leave: the player who is about to leave is carrying a present"; the same player's "walk: stuck" on the way to level 2; the failed check "leave: their present is back in its place, not lost and not duplicated". So the first failure of `crowd6` may not have been the podium. Both checks passed in the final run.

In the evening run and after it, faults in the tests (the game was not changed for them):

- `unit`, 127 passed and 1 failed. The test "AI racers: a present opens only once it is safe and only in the safe zone, one level per present, and a toy with its powers" failed on a new line that expects an AI racer's first toy to have Zoom or Dash. That line was written in a test whose kit switches the first-toy rule off unless asked. The test now asks for it. It passed when run by itself (1 passed, 0 failed) and with all the others in the final run. The rule itself is covered by the race-rule test "the first toy of a race has a button to press (Zoom or Dash) whatever the luck, for everybody alike", which passed in both runs.
- `slice`, 65 passed and 2 failed. The test looked for the READY TO RACE button 1.5 seconds after its device connected. It ran straight after `unit`, `map` and `release` on the same PC (1,315, 477 and 60 seconds of Studio), and the screen was not yet up. Seconds later, in the same session, the button was there and was pressed. The test now waits for the button, up to 15 seconds, and reports how long it took: 3.4 seconds in the final run, which passed with 67 passed and 0 failed. How long the first screen takes on a real phone is not known. That is a Live check.
- `hud --device samsung_galaxy_tab_a9`, 0 passed and 1 failed: only three of the four Studio clients started ("session: 4 client(s) joined [3]"). A Studio launch fault, not a result about the game. In the final run it started and passed (17 passed, 0 failed).
- One line of the new podium rule test asserted the wrong thing on its first run (6 passed, 1 failed: "a winner steps straight down: expected 1, got 4"). The walk it used goes by the ring road, in four points, with or without a podium. The line was corrected, and the seven headquarters tests then passed (7 passed, 0 failed).
- In that same partial run of the rule tests, Studio finished the tests in 2 seconds and then did not close. The test tool stopped the Studio process it had started when its one-hour limit ran out ("[unit] TIMED OUT after 3600s; Studio process stopped."). The results were intact. No other saved run shows it.
- The thumbnails in `release/art` had four rows of Studio's window border along the top edge. Found by looking at them; they were cropped again.

Every suite of the evening run that is not named here passed in it. Faults that the tests found earlier in the making of candidate 3 (screen overlaps on phones, the dash) are in [RELEASE-NOTES.md](RELEASE-NOTES.md) and are not repeated here.

## 1. Automated: real sessions

### A new player's first minutes: `slice` - 67 passed, 0 failed

One real client and a server, with the five AI racers, as the game is played by one person. The test walks that person through their first minutes: headquarters, READY TO RACE, a present, OPEN PRESENT, the first magic toy, the next reindeer.

| Area | Checked in the real session |
| --- | --- |
| Headquarters | Nobody has pressed anything, so no race and no countdown is running; there is a start line, six start places, a race clock and a podium; a new arrival stands on the avenue behind the start line, not at a workshop; five AI racers already wait on the line, each on a place of its own, with the first place kept free for a person; the screen shows one big READY TO RACE button with Play with friends, Controls and Settings beside it and nothing covering the view; the hint says what to press; the clock over the line says READY?; a player who has not pressed is not put into a race |
| Name tags | The player sees all five AI racers, each labelled "AI racer"; with five racers side by side no tag covers another, none shows through a wall, none shows from further than 150 studs (5 shown, 2 of them moved up a row, none hidden) |
| Ready | The button was on the screen and was pressed there; one press starts the countdown; the player is put on the first place on the line; the button says READY with a tick; a big 3-2-1 is on the screen for the last seconds; the clock over the line counts; racers are held on the line for the last seconds; alone, the race started 5.1 seconds after the press |
| Start | Six racers, one person and five AI racers; everybody starts with the same and with nothing; the player starts from the start line and nobody is moved to a workshop; the READY button has gone and the race screen is up (hearts, level 1, what to do); a first-time player is led step by step (1/5) with an arrow and a sparkling trail to Comet; the clock says GO!; every AI racer is in the standings, marked AI |
| Into the territory | Walking over the green line takes the player into Comet's territory (2 seconds of walking from the start line); 20 presents are out and not one is nearer than 70 studs to the safe line (nearest: 75); the hint changes to "grab a present" (2/5) and the arrow points at one |
| Taking and escaping | A present is taken from beside the sleeping reindeer (75 studs from the safe line, 45 from the reindeer); the screen shows the reindeer waking, with the bar that runs out, and step 3/5, RUN; the player got the present over the green line at the first try, after 8.0 seconds on the run (the check wants at least 5, so that it is no trivial pickup); the reindeer woke and came after the player |
| Safe | A big OPEN PRESENT button appears where the player stands; the hint says to open it (4/5) and nothing sends the player to a workshop; the present is still in the player's hands; the hint on the button says how (a key or a tap) and that it opens by itself after a while; a safe present cannot be opened back out in the territory, and the screen says to step back; the reindeer cannot take a present that is already safe |
| Opening | Pressing OPEN PRESENT opens it there and then; one present, one toy, one level |
| First toy | It has a button to press (Zoom or Dash); a card shows the toy, how rare it is and its power, and says exactly how to use it and what it does; the button is on the screen with its key, ready; the screen invites the player to try it now (5/5) |
| Magic | Pressing Dash works at once and the server agreed; the real character really moves faster (17.1 to 58.6 studs a second as measured; walk speed 16 to 46); every screen is told how fast the racer may go; the try-it bubble goes away; afterwards the button rests with the seconds counting down; pressing it while it rests does nothing and the screen says why; then back to the ordinary speed |
| Next | The hint, the arrow and the trail lead on to the next reindeer; walking there takes the player into the second territory (8 seconds of walking after the present was opened) |
| AI racers meanwhile | They play by the same rule: 2 of them had opened a present by then, each inside the safe zone; their figures are animated and moved smoothly on the player's screen |
| Abuse | `Open` sent to the server at headquarters does nothing; sent while the present is still in the territory it is refused; sent again and again after opening it gives nothing more |
| Rules and health | Nothing was duplicated, skipped or out of range at any of 939 looks; no script errors on the client; no errors or warnings on the server |

In this run the first toy was Ice Skates (Rare), with Dash: "A leap of about 11 steps. Rests 12 seconds." The READY TO RACE button was on the screen 3.4 seconds after the test began to wait for it. Server 57 updates per second over 65 seconds, 4 of them slower than 100 ms; the log does not say when.

One thing this session did not see: it looks for the gold streak on the player's own screen one second after the Dash. There was none by then, and the view was 70 degrees before and after. The streaks are checked in `powers`, below.

One reading to treat with care: the Dash measured 58.6 studs a second at its fastest, where the server had set a walk speed of 46. The device's code never pushes the character past the speed the server set, `powers` measured the same burst at 44 where 50 was set, and the server's movement checks judged nobody too fast, so the likeliest cause is the test's very short measuring window. That was not run down.

The test player is a script that knows where to go. It is not a child. This says that the first minutes work from end to end in Studio, not that a new player understands them.

### Every toy power, measured: `powers` - 57 passed, 0 failed

One real client, AI racers off. The test hands the player each toy power in turn, uses it, and measures what the character and the reindeer really do, on the player's own device and as the server saw it. All speeds are studs a second.

| Power | Measured | The rules say |
| --- | --- | --- |
| No toys, empty hands | 16.2 | 16.0 allowed |
| No toys, carrying a present | 10.2 on the device over a stretch where the test's walker steers round the reindeer's bed (22.5 studs in 2.20 seconds; 13.0 at its fastest; 9.1 as the server saw it). A straight carry is measured with the Swift toys | 12.0 allowed |
| The reindeer waking | Up and coming 1.55 seconds after the grab | - |
| Head Start | Up and coming after 2.05 seconds, from 1.55 without it; a bar on the screen counts it down | +0.50 seconds |
| Trail Boots | 17.8 with empty hands, from 16.2; a streak at the player's heels | +2 |
| Swift, all four toys | 13.5 carrying, on a straight run; a streak at the heels. One toy adds 0.25 to a carrier's 12 (2%), too little to see in the running itself | 12 + 1.00 |
| Extra Spark | Three sparks for the present instead of two, in the rules and on the screen | one more |
| Warm Heart | A lost heart is back at once, in the rules and on the screen | - |
| Lucky Shield | A bubble round the player while it is ready; the reindeer reached the player, and the present and every heart were still there; the bubble bursts and it cost one spark; the reindeer stands dizzy (0.0) | blocks one catch |
| Snow Flurry | The reindeer drops from 13.6 to 8.0; snow swirls round it on the player's device; it lasted 2.9 seconds there and used a spark | to 50%, for 2.5 seconds |
| Decoy | A decoy stands where the player was; the reindeer goes for it (from 31 studs to 4 from it) while the player gets 33 studs clear; it used the last spark and is gone from the world afterwards | - |
| Zoom | From 18.0 to 24.0; faster for 1.85 seconds on the device, 1.5 as the server saw it; the button lights up, the view widens and a gold streak shows; with empty hands it costs no spark; the resting button counts the seconds down and is ready again 18.4 seconds after the press | +5 for 2.0 seconds; rests 18 |
| Dash | A burst of 44 for 0.45 seconds (walking: 18); 31 studs covered where walking covers 22; the button rests afterwards | +32 for 0.40 seconds |
| Lullaby | The reindeer chasing the player (16.9) stops (0.0); the device shows it asleep again; it slept for 3.6 seconds, then woke and came on | 3.5 seconds |

Also checked:

- **No toys.** No power buttons and no AUTO strip are on the screen until there is a toy. Standing still with a present, the reindeer takes it and a heart.
- **The AUTO strip.** Each automatic power has its own chip. As the screen words them, each with its picture: Shield "READY", Swift "+8%", Head Start "+0.5s", Trail Boots "+13%", Extra Spark "+1".
- **Buttons.** Snow Flurry and Decoy have a button and a key each. Every button power says what it is doing the moment it is pressed: Zoom "ZOOM!", Dash "That is your magic! Use it when the reindeer chases you.", Snow Flurry "Brrr! The reindeer is slow!", Decoy "Decoy out! Keep running!", Lullaby "Hush-a-bye... it nods off! RUN!".
- **Reasons.** Decoy with no reindeer after the player is refused, and the screen says to save it for the chase. Snow Flurry on a sleeping reindeer is refused, and the screen says it is asleep. With no sparks left for the present a button is refused, and the screen says so. A resting button pressed again is refused, and the screen says it is resting.
- **The whole way.** The player took the furthest present, 277 studs from the safe line, brought a present home, opened it where they stood (level two), and did the same on level two with the Lullaby (level three).
- **The movement checks and the toys.** "movement: with Zoom, Dash, Swift and Trail Boots all used, the server's two movement checks never judged the honest player too fast".
- Nothing was duplicated, skipped or over its cap at any of 2,452 looks. No script errors on the client, no errors or warnings on the server. Server 59 updates per second over 157 seconds, 5 of them slower than 100 ms; the log does not say when.

Several measurements miss the rules' figure they are printed beside. Each check allows a tolerance and passed; the numbers are given here as the log has them.

- **Under the figure:** carrying with no toys, 10.2 where 12.0 is allowed (9.1 as the server saw it); Trail Boots, 17.8 from 16.2, which is 1.6 more where the rules say 2; Zoom's length, 1.85 seconds on the device and 1.5 as the server saw it, where the rules say 2.0; Dash's burst, 44 where walking at 18 plus 32 is 50; Snow Flurry, a drop from 13.6 to 8.0, which is to 59% where the rules say 50%.
- **Over the figure:** empty hands, 16.2 where 16.0 is allowed; the fastest moment of the carry, 13.0 where 12.0 is allowed; Swift, 13.5 where the rules give 13.0; Zoom's speed, 24.0 where 18.0 plus 5 is 23.0; Dash's length, 0.45 seconds where the rules say 0.40; Snow Flurry's length, 2.9 seconds where the rules say 2.5; Lullaby, 3.6 seconds where the rules say 3.5; Zoom's rest, 18.4 seconds where the rules say 18.

Two reindeer speeds in the table are above a carrier's 12: Comet at 13.6 before the Snow Flurry, and Cupid at 16.9 before the Lullaby. That is the gallop. A reindeer chases at 10 (Comet) to 12 (Dancer) and gallops faster than that to catch up when it is more than 20 studs behind (GAME-DESIGN.md, "The reindeer"). In `Config.luau` Comet's gallop is 16 and Cupid's is 17.

Whether a child notices any of this is not something this session can say.

### One person and five AI racers: `rivals1` - 44 passed, 0 failed

One real client and a server. The person's character is played by the test: it finishes three levels and then waits, so that the AI racers decide the race. Difficulty Gentle, the default.

| Area | Checked in the real session |
| --- | --- |
| Headquarters | Nobody has pressed READY TO RACE, so no race and no countdown is running; one person is here, so five AI racers fill the other places on the start line (six racers in all); each has its own name ending in "(AI)", a figure standing in the world, and a place of its own on the line; the person's own screen shows all five figures, each with a name tag that says "AI racer"; the game tells the screen that AI racers are on |
| Start | One person and five AI racers, six in all, as a real race and not practice; person and AI alike start at level one with three lives, no toys, the same speed, from a place of their own on the start line; the standings on the person's screen list everybody, five marked AI; the race counts as a race with opponents |
| The AI racers race | At least four of the five went out, took a present, escaped and opened it once safe; every present opened gave exactly one toy and one level; they open presents by the same rule as people (the first 6 were all opened inside the safe zone); a reindeer was after an AI racer's present; more than one was caught, and a reindeer had two racers to chase at once; they used their magic toys |
| On the person's screen | An AI racer is seen carrying its present; the AI racers' arms and legs move |
| Finish | An AI racer completes all seven levels and wins with nobody helping; the person's screen shows the results once, naming the AI racer as the winner, as an AI racer and not as a player; the results list six racers, the AI winner first, five marked AI |
| Nothing counted for AI | The person's record shows one more race and no win; the AI racers have no record at all |
| Back at headquarters | After the ceremony everybody is back at headquarters, the AI racers on the start line again |
| Rematch | RACE AGAIN on the results card is all it takes: the next race counts down and starts, six racers, everybody level again, shelves empty, every present back, every reindeer asleep, and the person completes a level in it |
| Rules, all session | Presents, lives, powers and workshops consistent for people and AI alike at every one of 7,695 looks; no AI racer ever inside a wall or holding a present in a time-out; every catch cost exactly one life; every figure stayed where the rules say its racer is; nobody, person or AI, judged to be moving too fast by either movement check |
| Health | No script errors on the client, no errors or warnings on the server, the AI racers' code never failed |

In that race: 7 minutes 11 seconds on Gentle, and the person had finished three levels. At the end Snowball had seven toys and had not been caught. Blizzard was on level five, Peppermint and Frost on level four and Jingle on level two. Four of the five were caught at least once, 22 times between them (Jingle 9, Peppermint 5, Blizzard 4, Frost 4). Four sat out a time-out and all five used a hiding place. One reindeer had five racers to chase at once. By the end of the race they had taken 41 presents (3 of them fumbled or lost to somebody quicker), opened 18, used a magic power 8 times and dodged 26 times. None was ever stuck. The rules and the AI racers together took 0.23 ms of each server update on average (an update has 16 ms), 25.7 ms at the longest, during the race; 382 route searches in the whole session. Server 60 updates per second over 468 seconds, none slower than 100 ms (slowest 56 ms). The client reported about 60 frames per second at the end of the session (section 4).

Run again after the change to the test: 44 passed, 0 failed. The person's screen showed the five AI racers and their name tags 3.0 seconds after the test began to look. That Gentle race took 9 minutes 36 seconds and Snowball won it with seven toys; all five AI racers were caught at least once (Jingle 11 times) and all five sat out a time-out. Rules consistent at 10,024 looks; rules and AI racers 0.23 ms per update, 15.6 ms at the longest; 531 route searches; server 60 updates per second over 611 seconds, slowest 55 ms.

### Three people and AI racers: `rivals3` - 59 passed, 0 failed

Three real clients. This is the session for people arriving and leaving.

- **Before the race.** Three people are at headquarters and nobody is ready: five AI racers wait on the start line, and one place is always kept for a person. Two people press READY TO RACE: people come before AI racers, so two places on the line are theirs and four AI racers are left. A person who was ready leaves before the race: an AI racer takes the place back at once. The race starts with two people and four AI racers, six in all.
- **Reindeer and several racers.** Two people take presents in one territory: the reindeer is awake and after both; each either escapes or loses their present.
- **A person arrives during the race.** They stand at headquarters and are not put into the race unasked; the AI racers race on. Their screen offers one button, JOIN THE RACE. Every place was taken, so the AI racer furthest behind made way at once. It was carrying a present, which is back in its place, not lost and not handed on. The person starts at level one with three lives and no toys, from the start line, on the place that is now theirs; nothing of the AI racer's is passed on. The race is not restarted; everybody else carries on where they were, is told somebody joined, and sees six racers with three marked AI. The newcomer completes a level.
- **A person drops out and comes back.** They are out of the race. The place stays free for a moment, then an AI racer joins there at level one (after 8 seconds in this test; the game's setting is 20). The person comes back to the same race at once, with no button to press, and gets their own place back with the level, toys and lives they had. The AI racer that moved in makes way.
- **A person wins.** To save time the test moves one player from level four to the last level, with six levels marked as done. The last level is then played for real, against the last reindeer and the AI racers. The results show once on every screen with the person as the winner, and list three people and three AI racers. The winner's record shows one more race and one more win.
- **Afterwards** everybody is back at headquarters and no race starts until somebody presses READY TO RACE. Five AI racers wait on the line meanwhile.
- **Rematch, then a person really leaves the server.** All three press and a new race starts with three people and three AI racers. One person leaves: an AI racer joins in the free place at level one, two people and four AI racers race on, the standings list six racers with four marked AI, and a person completes a level.
- Rules consistent at every one of 2,532 looks; no script errors; no server errors or warnings; rules and AI racers 0.15 ms per update, 12.2 ms at the longest; 76 route searches; server 60 updates per second over 154 seconds, slowest 38 ms.
- Run again after the change to the test: 59 passed, 0 failed. The first player's screen showed the five AI racers and their name tags 3.3 seconds after the test began to look. Rules consistent at 2,609 looks; rules and AI racers 0.14 ms per update, 8.4 ms at the longest; server 60 updates per second over 158 seconds, slowest 62 ms.

A Studio session cannot add a client once it has started. "A person arrives" here means the game's own join handler being called for a connected client who had been away since before the race. A real late join through Roblox is a Live check (RELEASE-CHECKLIST.md, 3.4 and 3.6).

### Six people: `rivals6` - 30 passed, 1 failed in the run; 31 passed, 0 failed when run again, twice

Six real clients with the AI racers switched on. At headquarters, with nobody ready, five AI racers wait on the start line and one place is kept for a person. Five people press READY TO RACE: each takes a place from an AI racer and one AI racer is left. The sixth presses and the race begins: six people race, there is no AI racer anywhere, and the standings list six racers with none marked AI. All six walk out to the first territory together. One person leaves: five race on, and an AI racer (Blizzard in all three runs) joins in the free place at level one without the race restarting. The players are told and see six racers with one marked AI; people complete levels with it in the race, and it goes out for presents of its own.

The check that failed in the run is the one that looks at the first player's own screen in the lobby: "lobby: a player sees all 5 figures on their own screen, each with a name tag that says "AI racer"". It is a fault in the test, described under "What failed on the way": the test looked after a fixed 1.5 seconds. With the corrected test the screen showed the five figures and their tags 1.2 seconds after the test began to look in one run and 6.8 seconds in the other, and the check passed both times. Six clients were starting on one PC, so these times say nothing about a real server. Whether a real six-player server shows the tags promptly is a Live check.

| | The run | Again, first | Again, second |
| --- | --- | --- | --- |
| Result | 30 passed, 1 failed | 31 passed, 0 failed | 31 passed, 0 failed |
| Looks at the rules, all consistent | 1,277 | 823 | 823 |
| Rules and AI racers per update: average; longest | 0.12 ms; 10.7 ms | 0.10 ms; 7.8 ms | 0.10 ms; 3.2 ms |
| Server updates per second; slowest update | 60 over 77 seconds; 61 ms | 60 over 50 seconds; 40 ms | 60 over 50 seconds; 37 ms |

### Races in a row with AI racers: `soakai` - 43 passed, 0 failed

Two real clients and four AI racers, five races back to back (each ended by the time limit, set to 75 seconds for the test), then a race nobody plays.

| | `soakai` |
| --- | --- |
| Length of the session | 8 minutes (480 seconds) |
| What happened | 45 toys won, 6 catches |
| Looks at the rules, all consistent | 7,940 |
| Objects on the server at the start of each race | 15,397 every time |
| Server memory at the start of each race | 1,821 to 1,844 MB (1,825, 1,826, 1,821, 1,825, 1,844) |
| Server updates per second, each race | 60; none slower than 100 ms (slowest 53 ms) |
| Screen objects on a client | 145 every time |
| World objects on a client | 12,494 to 12,854, never more than the server's 15,374 (the world is streamed, so a device holds what its player has been near) |
| Frames per second on a client | not measured: in all 5 races both windows were behind another program (section 4) |

Every race starts clean, and the time limit ends it with "Time's up!" and no winner. When nobody plays, the race is called off after the set time (14 seconds in this test) and everybody is back at headquarters; no new race starts until somebody presses READY TO RACE. The AI racers do not keep an abandoned race going (also a rule test).

Run again after the change to the test: 43 passed, 0 failed, in 478 seconds. 44 toys won, 9 catches; rules consistent at 7,937 looks; 15,397 objects on the server at the start of every race; server memory 1,784 to 1,812 MB; 60 updates per second in every race, none slower than 100 ms (slowest 54 ms); a client held 12,494 to 12,854 world objects. This session does not make the lobby check that was changed, so its log has no time for the name tags.

### Two players: `play` - 131 passed, 0 failed

One server and two clients play a whole people-only game in about five minutes (301 seconds).

| Area | Checked in the real session |
| --- | --- |
| World | One territory per reindeer, and one trophy room and one place on the start line per racer; every reindeer rigged with 6 joints; no travel gates, every territory is walked to; no toy chest has a button any more; 280 places for presents with 20 out in every territory, and the world shows exactly those; the world reaches 498 studs from the tree; instance streaming is on |
| Headquarters | With nobody ready there is no race and no countdown; a new arrival sees one big READY TO RACE button with Play with friends, Controls and Settings beside it, and nothing over the view; both screens show the same sleigh name and that two players are here; each player sees the other with a name over their head; they wait on the avenue behind the start line, not at a workshop; nobody is put into a race they did not ask for |
| Ready | One player pressing READY TO RACE starts the countdown; the other gets time to press too (19 seconds left); whoever is ready is put on the start line and whoever is not stays where they are; both screens count down to the same moment; the one who is ready sees a tick, the other is invited to press and told how long is left; `Ready` sent to the server again changes nothing; once everybody here is ready the wait is cut short (4.7 seconds left) |
| Start | The race begins when the countdown ends; both are racers in a real race, not practice; the READY button has gone and a first-time player is guided step by step (1/5); separate places on the start line, equal stats, no powers, the travelling speed; nobody is sent to a workshop; the screen shows speed, lives, level 1, what to do, an arrow and a trail to the first reindeer, and both racers in the standings; no power buttons yet; every reindeer on the client is animated and the sleeping ones lie down (at the start line 5 of the 7 sleeping reindeer are on the device) |
| Into the territory | Walking out of the village takes you into the first territory, with no gate and no teleport (2 seconds from the start line); both players are there and see each other; the reindeer is asleep until a present is taken; the hint changes to "grab a present" |
| Presents | Two grabs of one present at the same moment give it to exactly one player; the taken present disappears for everyone; the carrier visibly holds it and is slowed to the running speed; taking it wakes the reindeer |
| Escape and opening | Reaching the village secures the present, where the player crossed (nobody is teleported); the reindeer chased the carrier; the present stays in the player's hands, there is no chest to carry it to; a big OPEN PRESENT button is on the screen and the hint says to press it; no catch is possible in the village; pressing OPEN PRESENT opens it where the player stands in the safe zone; exactly one level and one toy; the toy is on the workshop shelf; the toy card shows; the toy's power reaches the client, with a button if it is a button power; asking again gives nothing; the first toy of the race has Zoom or Dash; the reindeer walked home, went back to sleep and never set foot in the village; a new present appears somewhere else after one is opened |
| Opening by itself | A safe present that nobody presses OPEN for opens by itself after 20 seconds, and the button says so |
| A power button | A power the player has not found is refused; the screen shows a Zoom button; pressing it on the client speeds the real character up and the button shows it (lit, then resting); pressing it again while it rests does nothing; a made-up power name is refused; the boost wears off |
| Movement, honest | Neither test player was judged too fast by either movement check; the most a walker was ever "ahead of their legs" was 0.0 studs, of the 10 the pace check allows |
| Cheating | A prompt pressed from 228 studs away is rejected; `Open` sent while the present is still out in the territory is refused; `Open` from a player with empty hands is refused, so nobody can open somebody else's present; forged grabs (a present 230 studs away, a later level's present, a present that is not out) are refused; a client teleports across the map with nothing in hand: put back, no heart lost; a carrier teleports into the village: rejected, present and one life lost, put down at the edge of the village, the present back where it was |
| Catch, reset, time-out | The reindeer catches a player who stands still with the golden present from beside it: present and one life lost, the player pops back to the edge of the village close by, not to a workshop; dying while carrying counts as a catch; the third catch starts the time-out; the player cannot move, even after respawning, and nothing can be grabbed; the time-out screen shows; it lasts the full 10 seconds; then three lives, with level, toys and powers kept |
| Finish | The leading player completed every level, one level per present; first to finish the last level ends the race; the winner is announced to everyone and stands on the podium; the standings list the winner first; each screen shows the results exactly once; nothing can be done during the results |
| Back at headquarters | Afterwards everybody is back at headquarters and the next race waits for READY TO RACE; the button is back, the power buttons are gone, the player stands behind the start line; nothing of the last race is kept; no race starts by itself |
| Rematch | Both press READY TO RACE and a new race starts; every round stat and toy power is reset; shelves empty, presents back, reindeer asleep; the presents are in different places; level one is completed in round two |
| Also | The Toy Book opens and lists this visit's toys (of 30); How to play opens; every built-in sound file the game uses loads on the client; a player leaving while carrying is removed, the present is returned, the trophy room is unclaimed, and the remaining player keeps playing, as practice |

Health: no script errors on either client and no errors or warnings on the server. Server 59 updates per second over 301 seconds; three updates slower than 100 ms, the longest 1.8 seconds, one second into the session, when the server starts and builds the world. In this run the winner was not caught at all and needed no second try at any level. The first toy was the Train, with Zoom. One client reported about 60 frames per second and the other about 15 (section 4). The test player is a script that knows the way; it is not a child.

### Three, four and six people: `crowd3`, `crowd4`, `crowd6`

Every client is played at once by the test, AI racers off. Each run is one full seven-level race plus the start of a rematch.

| | `crowd3` | `crowd4` | `crowd6` |
| --- | --- | --- | --- |
| Result | 45 passed, 0 failed | 48 passed, 0 failed | 50 passed, 0 failed |
| Length of the session | 283 seconds | 301 seconds | 321 seconds |
| Looks at the rules during the session, all consistent | 4,671 | 4,973 | 5,288 |
| Server updates per second; slowest update | 60; 61 ms | 60; 53 ms | 60; 38 ms |
| The race started for those who were ready after | 25 seconds | 23 seconds | 20 seconds |
| The two leaders were caught | 2 and 0 times | 0 and 2 times | 0 and 3 times |
| Honest walkers judged too fast | none | none | none |

What these runs check, with every client really walking and pressing:

- **Headquarters.** Everybody is here and nobody has pressed READY TO RACE: no race, no countdown. All but one press it: the countdown runs for them, and the one who has not pressed is left where they are. The race does not wait for everybody: it starts with those who are ready. The player who was not ready is still at headquarters and their screen offers JOIN THE RACE. One press and they are in the same race, at level one, on a place of their own on the start line.
- **Start.** Everybody races, each from their own place on the start line, with equal stats; every screen lists every racer; all walk out together and arrive in the first territory; the reindeer stays asleep while nobody has a present; each client sees all the others with their names.
- **One present, many hands.** All players press the same present at the same moment: exactly one gets it. The rest press a second one together: again exactly one.
- **Two carriers in one territory** each either escape or lose their present and one life.
- **Opening together.** Two players with a safe present each have the OPEN PRESENT button on their own screen. They press it at the same moment: one toy and one level each, nothing for anyone else.
- **Leaving.** A player leaves while carrying: removed from the race and the standings, the present back in its place, the trophy room unclaimed, the race carries on as a real race.
- **A photo finish.** Two players stand in the safe zone with their seventh present, safe and unopened, and press OPEN PRESENT at the same moment: exactly one winner; the other keeps six levels and six toys. The results list the winner first, then the runner-up, and not the player who left. Each screen shows them exactly once. `Open` sent to the server during the results changes nothing.
- **Between races and rematch.** After the results everybody still here is back at headquarters. Whoever the test keeps for the rematch presses READY TO RACE and a new race starts with everything reset, and a level can be completed in it.
- No script errors on any client; no errors or warnings on the server.

In `crowd4` and `crowd6` the log also has "race: the fourth player made progress of their own meanwhile". The line "walk: stuck", which marked the podium fault of the evening run, is in none of the three.

### Races in a row, people only: `soak` (four clients, five races) and `soak6` (six clients, twelve races)

Short races back to back (75 seconds each for the test), then a race that nobody plays. In every race some players play properly, some are caught again and again, and some reset their character while carrying.

| | `soak` (4 clients, 5 races) | `soak6` (6 clients, 12 races) |
| --- | --- | --- |
| Result | 46 passed, 0 failed | 76 passed, 0 failed |
| Length of the session | 8 minutes (485 seconds) | about 19 minutes (1,112 seconds) |
| What happened | 26 toys won, 53 catches, 31 resets while carrying | 53 toys won, 271 catches, 216 resets while carrying |
| Looks at the rules, all consistent | 8,011 | 18,322 |
| Objects on the server at the start of each race | 15,129 every time | 15,141 every time |
| Server memory at the start of each race | 1,842 to 1,862 MB (1,842, 1,847, 1,843, 1,843, 1,862) | 1,854 to 1,897 MB, up and down from the second race on (1,868 to 1,897) |
| Server updates per second, each race | 60; none slower than 100 ms (slowest 51 ms) | 60; two updates slower than 100 ms in the session, one of them in the seventh race (slowest 140 ms) |
| Screen objects on a client | 133 every time | 145 every time |
| World objects on a client | 12,212 to 12,572 of the server's 15,094 | 12,214 to 13,234 of the server's 15,094 |
| Honest walkers judged too fast | none | none |
| Frames per second on a client | one window of four at 58 to 60, the others at 14 or 15 (section 4) | one window of six at 58 to 60, the others at 14 or 15 (section 4) |

Checked in every race: it starts clean (stats reset, shelves empty, every present back, every reindeer asleep); the time limit ends it with "Time's up!" and no winner, after a warning; every player is stopped. Afterwards: when nobody plays, the race is called off after the set time, players are warned first and then told, everybody is back at headquarters, and no new race starts until somebody presses READY TO RACE; one player walking about keeps a race going past that time.

Nothing leaked that the checks look for: the number of objects on the server is the same at the start of every race, the number on a client does not grow race after race and is never more than the server holds, and script memory on the server and on a client goes up and down without a trend. One figure has no check and did rise: total memory of a client in `soak6` went from 1,855 MB at the first reading to 1,924 MB at the twelfth (1,929 at its highest, at the ninth), most of the rise in the first six. In `soak` it rose at every reading, from 1,853 to 1,877 MB over five. Total memory figures are Studio's, which holds the server and up to six clients on one PC; they are useful only for "not growing", and this one should be looked at again on a real device.

### The file that would be published: `release` - 38 passed, 0 failed

`python tools/build_place.py` writes the file you play and publish. This suite opens that file in Studio and checks:

- it contains the game (25 scripts) and no test code: nothing named like test code (no `Tests` folder, test agent, watchdog, hooks or specs), and no script mentions a test remote, Studio's test service, a remote function handler or scripted prompt presses;
- the server reads what players' machines send in **exactly one place**: the screen's buttons, in the main server script. The other channel discards everything unread. No remotes are stored in the file;
- **no script mentions** a shop, adverts, typed text, web requests, or moving players between servers;
- saving is off; the race is the approved seven levels; the version starts with 1.0; no level or toy is named after the protected red-nosed reindeer; instance streaming is on with the intended settings (minimum 96, target 288, pause outside the loaded area, drop things only when memory is low); the loading screen is in place;
- in a real two-client session of that file: test mode is off and saving is off; the game's only remotes are the one-way message event (`Notify`) and the button press (`Press`), and there is no test remote; **nobody is put into a race before pressing READY TO RACE** (after 8 seconds at headquarters there is no countdown and no race); the screens are told who is here, two people and none of them ready; the READY TO RACE button was on each screen and was pressed there; a normal race starts 5 seconds after both pressed; the four places the two people leave are taken by AI racers; both players race from separate places on the start line with equal stats and the same speed;
- each client then fires the message channel at the server, fakes its level and powers, pretends the race is over and that test mode is on, presses every prompt in the game from far away (142 and 161 presses) and sends 315 made-up button presses (powers it does not have, `Open`, `Ready`, junk, a 20,000-character word, 100 `Open` and 200 `Zoom` in a burst). Nothing changes on the server, no error or warning is logged, and the server answers 9 of one client's presses and 10 of the other's with a refusal notice.

**The review tools and this file.** The build of this run reports "play/publish build, no test code and no review tools" and "left out: src/server/Review, src/server/Tests, src/client/Review, src/client/Tests", with 25 scripts. The suite's list of names that must not be in the file includes the review tools' names (below), under the same two checks: "file: nothing named like test code (no Tests folder, test agent, watchdog, hooks or specs)" and "file: no script mentions a test remote, Studio's test service, a remote function handler or scripted prompt presses". Both passed in this run.

Limit: this is still inside Studio. Nothing has been checked in a published experience.

### The Studio-only review tools: `review` - 34 passed, 0 failed

`python tools/build_place.py --review` builds a separate file, `build/ReindeerRun-review.rbxlx`, with a small panel for the owner's look round: a button for each of the seven levels, ALL MAGIC TOYS and REFILL MAGIC + HEARTS. The panel and its server code live in folders named `Review`, which the publish build leaves out. This suite runs one real client, AI racers off, with the tools switched on, and checks:

- **Where they may be on.** "gate: never outside Studio"; "gate: never in a published place, even inside Studio"; "gate: off in an automated test that did not ask for them"; "gate: on in Studio, in a local file, for a person's own session".
- **The panel** is on the player's screen with a button for each of the seven levels, ALL MAGIC TOYS and REFILL, and says that it is for Studio only.
- **Level buttons.** At headquarters there is no race yet; pressing a panel button before a race starts one, as READY TO RACE would. For each of the seven levels: the player is put at the way in, at that level; walking in works, the territory is there, its reindeer asleep, 20 presents out. Jumping about cost no heart and tripped neither movement check.
- **Rubbish.** A level that does not exist, a word it does not know, a huge word and a number for a word change nothing.
- **Toys and refill.** ALL MAGIC TOYS gives every power at full strength; the screen shows all five buttons and all five automatic powers; a button works straight away (Zoom); after REFILL a resting button is ready again at once.
- **Finish.** From the last level, one present brought home is the winner's celebration.
- No script errors on the client; no errors or warnings on the server. Server 57 updates per second over 69 seconds, 3 of them slower than 100 ms; the log does not say when.

Only this automated session has pressed the panel. Nobody has used it by hand.

### With very little of the world loaded: `--tight-streaming`

Streaming is set so that a device holds what is within 288 studs of its player, never less than 96. The world reaches 498 studs from the tree, so on this PC a device still ends up holding most of it (the soak tables above), and the ordinary sessions say little about what happens when far-away things are missing. For these runs the test file is built with a target of 110 studs and a minimum of 64 (`tools/build_place.py --tight-streaming`), so each device holds only its own neighbourhood: at the start of the race none of the seven sleeping reindeer is on the device, where the ordinary `play` has five of the seven.

| | `play` | `crowd4` | `rivals1` | `rivals3` |
| --- | --- | --- | --- | --- |
| Result | 130 passed, 0 failed | 48 passed, 0 failed | 44 passed, 0 failed | 59 passed, 0 failed |
| Length of the session | 300 seconds | 377 seconds | 581 seconds | 157 seconds |
| Server updates per second; slowest update | 60; 2.0 seconds, one second into the session (two updates over 100 ms in all) | 60; 52 ms | 60; 51 ms | 60; 38 ms |
| Rules and AI racers per update | - | - | 0.26 ms on average, 24.4 ms at the longest | 0.15 ms on average, 9.4 ms at the longest |

They are the same sessions with the same checks as above, on the same code as the sixteen suites. `play` has one check fewer than the ordinary run: "power: a power you have not found is refused" is not in its log (the first toy there was the Dragon, with Dash, where the ordinary run had the Train, with Zoom). In `crowd4` the two leaders were caught 0 and 7 times and finished. The Gentle race of `rivals1` took 9 minutes 4 seconds; Snowball finished with seven toys, Frost was on level seven with six, Blizzard was on level six, Peppermint on four and Jingle on three; 515 route searches in the session.

This is the evidence that nothing on the device, including the AI racers' figures and their animation, depends on far-away parts of the world. One thing it did not exercise: from where the test player walked into the first territory, the reindeer was still too far away to be on the device, so a sleeping race reindeer arriving on a device was not seen at 110 studs. It is still a PC on a local connection: how quickly a real phone on real Wi-Fi receives a territory as the player runs into it is a Live check (RELEASE-CHECKLIST.md, 3.8).

### Alone, all seven levels: `levels` - 9 passed, 0 failed

One real client with the AI racers off plays all seven levels alone: 182 seconds for the seven, not caught once. Level by level: Comet 16 seconds, Cupid 24, Donner 33, Vixen 33, Nova 33, Blitzen 22, Dancer 21. The player held toys from level two on (Zoom from the first present, then Swift, Trail Boots and Head Start toys); the log does not say whether it used the Zoom. The test player is a script that knows the way; it is not a child, and this says only that every level can be walked and finished in the real world, not how hard it is.

### The map and every place for a present: `map` - 5 passed, 0 failed

A rule test with no characters, in two parts.

**The plans.** It prints each territory's plan as the route-finder sees it, and fails if a gap, a crawl-through or a sledge run has something standing in it. Nothing was blocked in any of the seven.

| Territory | Ground, square studs | Against candidate 1 | Depth, studs | Hiding places | Walls | Gaps | Landmarks |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1 Comet | 65,954 | 3.63 times | 288 | 8 | 35 | 18 | 4 |
| 2 Cupid | 75,840 | 3.66 times | 314 | 7 | 41 | 13 | 3 |
| 3 Donner | 86,377 | 3.68 times | 340 | 7 | 23 | 9 | 3 |
| 4 Vixen | 94,925 | 3.75 times | 360 | 10 | 34 | 16 | 3 |
| 5 Nova | 101,138 | 3.78 times | 374 | 6 | 30 | 14 | 3 |
| 6 Blitzen | 106,614 | 3.77 times | 386 | 6 | 28 | 15 | 4 |
| 7 Dancer | 112,228 | 3.83 times | 398 | 8 | 36 | 17 | 4 |

Every territory has 40 places for presents (16 green, 14 red, 10 gold) and two sledge runs. The same printout gives the walking distance to every place from the way in and from the reindeer's bed. The nearest place to the way in is 84 studs' walk away in Comet's territory, 106 in Cupid's, 151 in Donner's, 171 in Vixen's, 188 in Nova's, 97 in Blitzen's and 109 in Dancer's. The furthest is 315 studs in Comet's and 503 in Dancer's. In every territory four of the gold places are 9 to 13 studs' walk from the reindeer's bed.

**The places.** Pretend players with no toys take every one of the 280 places six times each (three goes for a beginner and three for a practised player) and run for the safe line. The check fails if any present can be taken with no chase, or if a green present cannot be brought home at all. A place nobody gets home from is tried twelve more times, and then by pretend players with toys.

| Territory | Green: home, of 96 goes | Red: of 84 | Gold: of 60 | Seconds on the run, average: green / red / gold | Studs run: green / red / gold | What caught the others, mostly |
| --- | --- | --- | --- | --- | --- | --- |
| 1 Comet | 96 | 82 | 56 | 10.6 / 19.1 / 19.9 | 118 / 209 / 214 | the plain chase |
| 2 Cupid | 93 | 76 | 54 | 12.9 / 25.8 / 24.4 | 144 / 255 / 244 | leaps |
| 3 Donner | 85 | 68 | 56 | 15.1 / 23.6 / 22.2 | 176 / 260 / 258 | charges |
| 4 Vixen | 63 | 48 | 33 | 25.3 / 33.6 / 34.6 | 215 / 323 / 294 | leaps |
| 5 Nova | 54 | 65 | 35 | 18.8 / 25.1 / 24.4 | 218 / 285 / 283 | charges |
| 6 Blitzen | 65 | 59 | 21 | 11.0 / 16.8 / 19.5 | 128 / 196 / 228 | charges |
| 7 Dancer | 48 | 32 | 18 | 14.0 / 26.6 / 28.6 | 163 / 312 / 334 | charges and leaps |

The seconds and studs are averages over the goes that got home. The shortest run home was 6.8 seconds (a green present of Comet's) and the longest 49.5 (a gold one of Vixen's).

The pursuit on the goes that got home:

| Territory | Reindeer after the runner, share of the run: green / red / gold | Charges or leaps begun per run | Longest stretch of plain running, average seconds |
| --- | --- | --- | --- |
| 1 Comet | 85% / 83% / 77% | 0.0 / 0.0 / 0.0 | 2.3 / 5.0 / 6.2 |
| 2 Cupid | 92% / 64% / 63% | 0.5 / 0.7 / 0.8 | 1.5 / 10.6 / 10.1 |
| 3 Donner | 96% / 85% / 97% | 0.7 / 0.5 / 0.7 | 9.3 / 12.8 / 10.9 |
| 4 Vixen | 70% / 79% / 68% | 1.3 / 1.8 / 1.8 | 9.3 / 7.5 / 11.0 |
| 5 Nova | 96% / 95% / 97% | 0.8 / 1.3 / 1.4 | 11.5 / 13.6 / 11.9 |
| 6 Blitzen | 94% / 96% / 96% | 2.0 / 2.9 / 3.1 | 1.7 / 3.8 / 3.0 |
| 7 Dancer | 95% / 96% / 98% | 1.9 / 2.2 / 2.8 | 1.2 / 5.5 / 7.0 |

On the 174 runs home of thirty seconds and more, the reindeer was after the runner for 75% of the run and began 1.7 charges or leaps; the longest stretch of plain running was 13.1 seconds on average; the runner passed 1.3 hiding places, used 4.3 crawl-throughs and spent 2.0 seconds on a sledge run.

What the check found:

- **No trivial place.** "placement: there is a chase from every present - at none of the 280 places does the reindeer stay away".
- **Every green present can be brought home with no toys**, on every level.
- **Two gold places need toys.** Nobody brought Blitzen's gold present 39 or Dancer's gold present 33 home with no toys in 18 goes. With toys they come home: Blitzen's in 4 of 6 goes with a typical bag (Zoom 1, Dash 1, Decoy 1, Swift 2), 4 of 6 with three Epic toys, 4 of 6 with the Mythic toy alone; Dancer's in 4 of 6, 3 of 6 and 3 of 6. The check allows this: "no more than 8 of the 168 red and gold places are out of reach without toys (2: nobody got home from them in eighteen goes)", and no place is out of reach altogether.
- **It is a noisy measure.** Six goes a place is few, which is why a place that nobody gets home from is tried twelve more times before it is counted.

What it does not say: whether a run home of half a minute with a reindeer behind is exciting or only long. The pretend runner knows the way and does not tire.

## 2. Automated: rule tests - 129 passed, 0 failed

The whole set, in the final run. The tests themselves took 72 seconds, the difficulty tables 890 seconds and the AI racer tables 376 seconds.

**Race rules (80).**

- **Starting:** two players start side by side on the start line, with a workshop each and equal stats; a late joiner joins the running race at once at level one; a racer who drops out and comes back carries on where they were, and no penalty is dodged; with more players than places, whoever sat out goes first next time.
- **Headquarters (5):** nobody races until somebody is ready, and one person alone starts within seconds; a public server does not wait for everybody, and whoever is not ready stays behind and can join later; somebody ready who leaves stops the countdown; the first three stand on the podium, then everybody is back in the lobby and nothing carries over; no way through the village crosses the winners' podium, and racers and AI racers go round its board.
- **Presents:** taking one wakes the reindeer after the head start; competing grabs cannot duplicate one; twenty are out per territory, a new one appears after one is opened, and the mix differs every race and server; grab distance and territory are checked.
- **Opening:** a safe present opens where its owner stands in the safe zone, only theirs, only there, only once; a carried present that is not yet safe cannot be opened; a safe present opens by itself after a while, in the safe zone only, for somebody who has not found the button.
- **Catches, lives and time-out:** a catch removes the present and exactly one life and pops the racer back to the village edge; reaching the village secures the present and stops catches, and reindeer never enter the village; the third catch gives a ten-second time-out, then three lives, progress kept; resetting while carrying counts as a catch, cannot shorten a time-out, and a secured present survives it; disconnecting returns the present.
- **Movement:** teleporting to the village is rejected and penalised; teleporting with nothing in hand costs no heart, but the racer is put back; leaving the territory with a present is a catch; normal running, a Zoom and a lag spike do not trip the check; running faster than your legs allow is noticed within seconds; a connection that delivers steps in lumps, freezes for a couple of seconds, or follows a boost that has just ended is not punished; one long step of the server is not held against the players; jumping to a present and pressing in the same instant gains nothing; a position that is not a number is never accepted; a client that will not go where the game puts it gets a new character.
- **Toys and powers:** thirty or more toys, every rarity filled, chances adding up, a picture and a model for each; red and gold presents are luckier; toys not yet found come first, per player; a toy that cannot make anything stronger gives back a heart; Swift and Head Start are capped and Trail Boots only help when not carrying; Zoom and Dash, Decoy, Snow Flurry, the Lucky Shield and Lullaby do what they say and no more; two sparks per present whatever toys you hold; later reindeer shake magic off sooner; the Lucky Shield never holds more than one charge and no toy is a bundle of everything; **the first toy of a race has a button to press (Zoom or Dash) whatever the luck, for everybody alike**.
- **The reindeer:** it catches a carrier who stands still, then walks home and sleeps; it chases the nearest carrier and ignores players without presents; every reindeer finds its way round walls and never walks through anything; climbing onto scenery with a present is no escape; Cupid's pounce, Donner's charge and Blitzen's two charges are announced and can be dodged; hiding places work, a keen nose finds you sooner, and ducking in right in front of the reindeer does not work.
- **The world:** seven territories all the way round the village, workshops inside it, nothing overlapping; every present, hiding place and den can be reached, by players and by the reindeer; bigger territories, 40 places for presents with 20 out, every one of them in the reindeer's part; deep snow slows players and smooth ice speeds them up.
- **Whole races and endings:** four pretend players race a full game against the real reindeer with every rule checked on every step; the first to finish the last level wins exactly once and the rematch resets everything; a race is still a race for the winner when the last opponent leaves; solo practice is not a win; the time limit ends a race with no winner; an abandoned race restarts after a warning, and a power button counts as playing where shuffling on the spot does not.

**AI racers (21).**

- **Filling the race:** one person races five, each in a workshop of its own, all marked AI; three people get three, six people get none, and with the switch off nobody gets any; a smaller target gives a smaller race.
- **At headquarters:** they wait on the start line, the first place is kept for a person, and one person races five of them within seconds; somebody who is not ready keeps no place, and pressing Ready during the race takes an AI racer's.
- **The same rules:** the rules treat an AI racer exactly like a person (grab, wake, catch, hearts, time-out); its present opens only once it is safe and only in the safe zone, one level per present, and a toy with its powers; the reindeer chases whoever is nearer, person or AI.
- **People first:** a person who arrives during a race takes the place of the AI racer furthest behind, and the race goes on; of two that are level, the one with empty hands makes way; a racer who dropped out comes back to their own place and their own progress; with six people racing, one leaves, an AI racer fills in, and a seventh person would take its place.
- **No life of their own:** when the last person leaves they go too, and the next visitor gets a fresh game; they do not keep an abandoned race going.
- **Counting:** a person can win, it counts as a race and a win, and nothing is counted for the AI racers; with `RIVAL_RACES_COUNT` off, a race against them alone is not counted.
- **Rematch:** everybody starts level again, with the same number of racers.
- **Fairness:** five different characters, three difficulties, and never an advantage.
- **Whole races:** a race among them with the real reindeer ends with one of them winning; in it they were caught, lost hearts, used toys and never broke the movement rules; three pretend people and three AI racers race to the end with every rule checked on every step.

**Saving and trophies (24), against a pretend data store.** Off by default and never on in an unpublished place; saves add to what the store holds; failed, overlapping and late saves lose nothing and count nothing twice; a store that never answers cannot hold a closing server open; accounts without a real id are never stored; layout versions and migrations run in order, each once, and a record from a newer version is never written; trophies are earned from the server's own counts, each once, and give nothing.

**Test controls (4).** The automated-test controls switch on only in Studio, only in an unpublished file, only when the test tool asked.

### Difficulty tables (same run)

Pretend runners take every place for a present in every territory once and try to get home. "Beginner" reacts to a warning after 0.6 seconds and hesitates 0.7 seconds after grabbing; "practised" 0.3 and 0.3. The figures are how many came home, of 16 green, 14 red and 10 gold places, one go per place. One go per place is a noisy measure: a difference of a few presents means nothing.

**Beginner**

| Level | No toys: green | red | gold | Typical bag: green | red | gold | Luckiest bag: green | red | gold | Mythic only: green | red | gold |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 Comet | 16 | 14 | 9 | 16 | 14 | 10 | 16 | 14 | 10 | 16 | 14 | 10 |
| 2 Cupid | 16 | 13 | 8 | 16 | 14 | 10 | 16 | 14 | 10 | 16 | 14 | 10 |
| 3 Donner | 12 | 12 | 10 | 16 | 13 | 10 | 16 | 13 | 10 | 16 | 14 | 10 |
| 4 Vixen | 6 | 4 | 5 | 9 | 9 | 5 | 11 | 9 | 6 | 10 | 8 | 6 |
| 5 Nova | 5 | 7 | 7 | 16 | 13 | 10 | 16 | 14 | 10 | 16 | 11 | 10 |
| 6 Blitzen | 9 | 11 | 7 | 16 | 13 | 9 | 16 | 12 | 7 | 16 | 11 | 7 |
| 7 Dancer | 5 | 4 | 1 | 10 | 5 | 1 | 13 | 7 | 8 | 12 | 6 | 0 |

**Practised**

| Level | No toys: green | red | gold | Typical bag: green | red | gold | Luckiest bag: green | red | gold | Mythic only: green | red | gold |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 Comet | 16 | 14 | 9 | 16 | 14 | 10 | 16 | 14 | 10 | 16 | 14 | 10 |
| 2 Cupid | 15 | 13 | 9 | 16 | 14 | 10 | 16 | 14 | 10 | 16 | 14 | 10 |
| 3 Donner | 14 | 10 | 8 | 16 | 13 | 10 | 16 | 13 | 10 | 16 | 14 | 10 |
| 4 Vixen | 6 | 6 | 3 | 15 | 9 | 7 | 13 | 10 | 5 | 8 | 8 | 6 |
| 5 Nova | 11 | 13 | 5 | 16 | 13 | 9 | 16 | 13 | 10 | 16 | 11 | 10 |
| 6 Blitzen | 13 | 8 | 3 | 16 | 12 | 6 | 16 | 12 | 9 | 16 | 11 | 5 |
| 7 Dancer | 7 | 3 | 0 | 9 | 3 | 5 | 11 | 5 | 5 | 11 | 3 | 2 |

Typical bag: Zoom 1, Dash 1, Decoy 1, Swift 2. Luckiest bag: Zoom 3, Dash 3, Decoy 3, Snow Flurry 3, Lucky Shield, Swift 4 and the Sleigh Bell's extra spark. Mythic only: Santa's Magic Sack (Lullaby) and nothing else. A fifth table, no toys but using hiding places, differs from the no-toys table by at most two presents in any cell.

What this says:

- **Every level can be finished with no toy powers.** With no toys, green presents come home on every level for both pretend players: all 16 on Comet, and at the fewest 5 of 16 (the beginner on Nova and on Dancer). The place-by-place check in section 1 is the stronger evidence: with six goes a place, every green present on every level came home at least once. A catch costs a heart, not the level.
- **Comet is the gentle start**: 39 of the 40 places come home for either player with no toys.
- **With no toys the hard levels bring home well under half.** Vixen: 15 of 40 for either player. Dancer: 10 of 40 for either player, and one gold present in twenty goes. Nova and Blitzen are kinder in this table: 19 of 40 (beginner) and 29 (practised) on Nova, 27 and 24 on Blitzen.
- **Toys make Comet, Cupid and Donner easy.** With the typical bag either player brings home 39 or 40 of 40 on each.
- **Vixen and Dancer stay a gamble whatever the bag.** With the luckiest bag the beginner brings home 26 of 40 on Vixen and 28 of 40 on Dancer; the practised player 28 and 21. With the typical bag: 23 and 16 for the beginner, 31 and 17 for the practised player. With the Mythic toy alone, Dancer gives 18 and 16 of 40.
- **On Nova and Blitzen toys bring nearly everything home, which is nearer to automatic than was meant. This is an open question for the playtest.** With the typical bag the beginner brings home 39 of 40 on Nova and 38 of 40 on Blitzen; the practised player 38 and 34. With the luckiest bag the beginner brings home all 40 on Nova and 35 on Blitzen; the practised player 39 and 37. So "no bag of toys makes the late levels automatic" holds in these tables for Vixen and Dancer, and does not clearly hold for Nova and Blitzen. A pretend runner uses its buttons perfectly and a child will not, so no number was changed for it; it is listed for the owner in RELEASE-CHECKLIST.md, section 9, with the levers.
- **Still to watch with people:** once a runner has any button power, the gold present comes home nearly every time on Comet, Cupid, Donner and Nova with the typical bag (10 of 10 for the beginner on each), although it is meant to be the riskiest. On Vixen it is 5 of 10 and on Dancer 1 of 10.
- **The two no-toys measures do not agree everywhere, and the place-by-place table of section 1 is the better one.** Both use the same code. This table takes one go at each place for each of the two pretend players: for the green presents of a level, 32 goes between them. The table in section 1 takes three goes for each, one of them a little quicker and one a little slower: 96 goes. So this table is the noisier of the two. They differ most on Vixen, whose cut-offs and pounces make single goes swing: 30 of 80 goes came home here and 144 of 240 there. On Dancer it is 20 of 80 here and 98 of 240 there. Where the two disagree, the table in section 1 is the better measure.

What it does not say: how a child plays. The pretend runner knows the way home, never panics and never gets lost.

### How fast the AI racers are (same run)

Whole races played by the rule engine with the real reindeer rules and a fake clock. These are simulations, not sessions: no real characters and no person.

**The five AI racers with one person who never moves** (two races per difficulty; levels done / times caught):

| Difficulty | Race lasted | Winner | The five at the end |
| --- | --- | --- | --- |
| Gentle | 13:17 | Frost | Frost 7/3, Snowball 6/9, Peppermint 4/7, Blizzard 3/13, Jingle 2/14 |
| Gentle | 12:11 | Snowball | Snowball 7/3, Peppermint 6/1, Blizzard 4/10, Frost 4/7, Jingle 1/16 |
| Normal | 6:01 | Snowball | Snowball 7/0, Blizzard 6/2, Peppermint 5/1, Frost 4/2, Jingle 3/3 |
| Normal | 6:21 | Snowball | Snowball 7/1, Blizzard 6/1, Peppermint 5/0, Frost 4/2, Jingle 3/3 |
| Tough | 3:13 | Snowball | Snowball 7/0, Peppermint 4/1, Blizzard 4/1, Frost 3/4, Jingle 3/1 |
| Tough | 3:20 | Snowball | Snowball 7/0, Peppermint 5/1, Blizzard 4/2, Frost 4/0, Jingle 3/1 |

The log counts one "stuck" in the six races, in the second Tough race.

**One pretend person against the five** (three races per difficulty). The pretend people differ in walking pace, reaction time, how long they hesitate and how often they stop to look about. The slow one walks at 72% of the pace the rules allow and uses no powers; the steady one at 85% and the quick one at 97%, and both use their powers. None of them ever gets lost, so a real child may be slower than any of them.

| Pretend person | Alone, all seven levels | Against Gentle | Against Normal | Against Tough |
| --- | --- | --- | --- | --- |
| Slow | 24:55, caught 39 times | won 0 of 3 (place 3 each time, with 3, 4 and 3 levels done when an AI racer finished) | won 0 of 3 (places 5, 4 and 5; 3 levels each time) | won 0 of 3 (place 6 each time, 1 level) |
| Steady | 7:10, caught 5 times | won 3 of 3 (the best AI racer had done 5, 3 and 3 levels) | won 2 of 3 (second once, with 6 levels done when an AI racer finished; in the two it won the best AI racer had done 4 and 6) | won 0 of 3 (places 4, 6 and 4; 3, 3 and 4 levels) |
| Quick | 3:45, caught once | won 3 of 3 (the best AI racer had done 3, 3 and 5) | won 3 of 3 (the best AI racer had done 5, 3 and 6) | won 2 of 3 (third once, with 5 levels done; in the two it won the best AI racer had done 6 and 5) |

What this says:

- **Gentle may still be too quick for a slow player.** The slow pretend person won no race. Against Gentle it came third in all three races, with three or four levels done when an AI racer finished all seven (races of 9:12, 9:37 and 8:32). Alone it needs 24 minutes 55 seconds for the seven levels and is caught 39 times. In candidate 2's table the same pretend person could beat Gentle (this file at tag `v1.0.0-rc2`). The territories are deeper now and every present is guarded, so a slow walker loses more time than the AI racers do.
- **The steady pretend person beat Gentle every time and Normal twice in three; Tough beat it every time. The quick one beat Gentle and Normal every time and Tough twice in three.**
- **Snowball won five of the six races among the AI racers, and Frost one** (the first Gentle race). Jingle was caught 14 and 16 times in the two Gentle races and finished two levels and one.
- **A Gentle race that no person decides took 12 to 13 minutes** here (13:17 and 12:11). In the real `rivals1` sessions, where the person finishes three levels and then waits, it took 7:11, 9:04 with tight streaming and 9:36 when run again. Normal took 6:01 and 6:21 here, Tough 3:13 and 3:20.
- Three races a cell is few. One race more or less (the steady person against Normal, the quick one against Tough) is within the noise.

Why Gentle is still the default: on Gentle and Normal an AI racer that is ahead of the best person takes longer over each new toy, and never on Tough (GAME-DESIGN.md, "Patience"), so a person who keeps going can catch up. These tables say that this is enough for a steady player and not for a slow, careful one. Whether a real six-year-old is like the slow pretend person or the steady one is not known: **the difficulty needs a person to judge it**. It is one word in `Config.luau`, and the finer levers are the `RIVAL_...` settings there (RELEASE-CHECKLIST.md, section 9).

## 3. Simulator: screen layout

The `hud` suite walks one client through the screen states and checks in each that nothing of ours overlaps or is off the screen and that text is readable. There are 6 states at headquarters (headquarters, the same with Roblox's chat open, How to play, Toy Book, Controls, Settings) and 20 in a race (racing, chat open, the long message, a warning with a message and resting buttons, carrying a present while the reindeer wakes, a safe present with the OPEN PRESENT button, a safe present back outside the green line, the toy card, the card of the first toy of a race, the Mythic toy's card, a card with two gifts, the card with the longest explanation, time-out, Help, Toy Book, the welcome card, Controls, Settings, results, results when time ran out). It also checks the READY TO RACE button with its three helpers, the tick and the countdown after it is pressed, and the big 3-2-1. It runs with four people and two AI racers, so the race table has its full six rows, and the screen shows a button for each of the five button powers and the AUTO strip.

**Automated (`hud`):** 38 passed, 0 failed. Four real clients and two AI racers; six rows in the table, two marked AI. On the real PC window (1096 × 663) and on eleven modelled screens from 640 × 360 to 1920 × 1080, in all 6 headquarters states and all 20 race states nothing of ours overlaps or is off the screen. The countdown after READY was checked on all 12 screen sizes. The smallest text is 11.2 pixels tall, on the 705 × 338 phone, and 11.4 on the other modelled phones; on the PC window it is 16.6. No script errors on the client, no errors or warnings on the server.

**Simulator (`hud --device …`):**

| Simulated device | Screen | Our scale | Rows in the table | Smallest text | Result |
| --- | --- | --- | --- | --- | --- |
| Samsung Galaxy A06 | 705 × 338 | 0.59 | 6, two of them AI racers | 11.2 px | 16 passed, 0 failed |
| iPhone 13 | 749 × 388 | 0.60 | 6, two of them AI racers | 11.4 px | 16 passed, 0 failed |
| iPhone 16 Pro Max | 830 × 439 | 0.65 | 6, two of them AI racers | 12.4 px | 17 passed, 0 failed |
| Samsung Galaxy Tab A9 | 1339 × 798 | 1.05 | 6, two of them AI racers | 19.9 px | 17 passed, 0 failed |
| iPad (10th generation) | 1179 × 819 | 1.08 | 6, two of them AI racers | 20.5 px | 17 passed, 0 failed |

Each run is a real four-client session with the clients inside Studio's Device Simulator, confirmed to be touch devices, with Roblox's real thumbstick and jump button in place (on the Galaxy A06: jump button at x 610 to 680, y 190 to 260, and nothing of ours under it in any of the 26 states). The three runs with 17 checks also measured Roblox's chat window against the calculation used for the modelled screens; the two phones with 16 did not report one. Roblox gave the simulated iPhone 16 Pro Max no top bar in this session, so that display was checked as it appears without one. No script errors on the client, none on the server.

What the simulator cannot tell: whether the buttons are comfortable for a child's thumb, whether 11-pixel text and the small AUTO strip are readable on a real 6-inch screen, how fast a real phone draws the world, and anything about real touch (the simulator's "touch" is a mouse).

## 4. Performance and mobile readiness

**Measured (Automated, this PC, Studio):**

| | Candidate 3 |
| --- | --- |
| Racing ground | 643,076 square studs, the seven territories of the map table added up |
| The world reaches | 498 studs from the tree |
| Parts in the world | 12,297 |
| Of which cast a shadow | 6,662 |
| Lights | 425 |
| Particle emitters | 176, none running all the time |
| Signs and floating labels | 113 |
| Objects in the server's world | 15,094 with people only, 15,374 with four AI racers |
| Starting the server | one update of 1.8 seconds, one second into the session, in `play`, and one of 2.0 seconds at the same moment in the tight-streaming `play`; this is when the world is built |
| Server, people only, two to six clients | 59 to 60 updates per second; in the crowd sessions and `soak` no update slower than 100 ms (slowest 61 ms); in `soak6` two (slowest 140 ms); in `play` three, the longest at the start |
| Server, one client (`slice`, `powers`, `review`) | 57 to 59 updates per second; 3 to 5 updates slower than 100 ms in each session; the log does not say when |
| Server, with AI racers | 60 updates per second; rules and AI racers together 0.10 to 0.26 ms of each 16 ms update on average, 25.7 ms at the longest |
| AI racers' route searches | 382 in a whole one-person session with a race of 7 minutes 11 seconds; 515 in the tight-streaming one, with a race of 9 minutes 4 seconds |
| Twelve races in a row, six clients | 60 updates per second in every race, slowest single update 140 ms |

The longest single update of the rules and the AI racers (25.7 and 24.4 ms in the two `rivals1` sessions of the run) is longer than one 16 ms update. It did not show as a slow server update: none was slower than 100 ms in those sessions (slowest 56 and 51 ms).

**Frame rates: measured for one window in front, on this PC only.** Studio draws a client window that is behind another program at 15 frames per second, whatever the game is doing. In some sessions of this run one client window was in front. In every race of `soak` and of `soak6` one window was drawn at 58 to 60 frames per second and the others at 14 or 15, and the check passed: "performance: in each of the 5 races that had a window in front, that window was drawn at 30 frames per second or more (this PC, several windows at once)" (12 races in `soak6`). `play`, `rivals1` and `rivals3` each report about 60 for one client at the end. `soakai` reports "NOT MEASURED" for 5 of 5 races, and the crowd sessions, `rivals6` and the tight-streaming sessions report about 15 for every client they list. A reading of 15 says nothing about the game. A reading of 60 is one window on this PC: it says little about a phone.

**What is done for phones:**

- **Less of the world on a device at a time.** The streaming target is 288 studs round the player, never less than 96. The world reaches 498 studs from the tree. In the soak runs a client held 12,212 to 13,234 objects of the server's 15,094 after walking round, on a PC with plenty of memory. Roblox drops far-away parts when a device is short of memory, and the tight-streaming runs show the game works when a device holds far less.
- **AI racers are simple to show.** Each figure is built from plain shapes. The server moves it; every device makes the movement smooth and animates it.
- **AI racers are cheap to run.** The measured cost is in the table.
- **"Fewer effects"** in Settings, which switches itself on when the frame rate stays low, and the loading card. Neither was measured in this run.

**Not measured (Live):** frame rate, memory, loading time, the time until the first screen is up, and heat on any real phone or tablet. The world has 12,297 parts in territories 288 to 398 studs deep. That is the largest open risk of this candidate, and RELEASE-CHECKLIST.md steps 3.8 and 3.9 are for exactly that. If a real phone struggles, the levers, in order: lower `StreamingTargetRadius` in `default.project.json` (the tight-streaming runs show the game works at 110), fewer scenery pieces per territory (in `src/shared/Regions.luau`), switching shadows off for small scenery, and a smaller race (`RIVAL_TARGET_RACERS`).

## 5. Seen in pictures

Pictures of the test windows were looked at by the developer. They are evidence that a thing appears on the screen in Studio on this PC, nothing more.

The picture sessions were not run again in the final run. The pictures are from the evening of 21 December, before the podium fix, which changes nothing that can be seen.

**From the staged picture session** (`photo --shots --plain-avatars`, four clients and two AI racers, 393 raw pictures, never committed). Its scenes, in order: headquarters with the READY TO RACE button and the village; racers gathering on the start line; the countdown on the start line; the homes of the seven reindeer, each asleep; wide views and close-ups; sneaking up on Comet; three chases; safe with the present and the OPEN PRESENT button; opening the present; AI racers setting off, one running home with a present, one safe with its present; the Toy Book; the winner; the title cards. The seven thumbnails in [release/art/](release/art/) (`thumbnail-1-title` to `thumbnail-7-start-line`) are made from these, cropped to the game view.

**From the simulated phone** (`hud --device iphone_13 --shots --plain-avatars`, 209 raw pictures): [docs/demo-phone.jpg](docs/demo-phone.jpg) is the racing screen of a simulated iPhone 13, enlarged twice. The measuring is done by the checks in section 3.

**What is staged in those pictures.** The pictures in [release/art/](release/art/) and [docs/](docs/) are real frames of the game, cropped to the game view, with nothing drawn on them afterwards except the captions and footer of the storyboard. The scenes are arranged by test code so the camera catches them. The players are plain test figures named Player1 to Player4. The AI racers are kept waiting on the start line until the scenes with Comet have been taken, so that she is still asleep when a player creeps up on her. For the chase pictures Comet is made almost as fast as a carrier and wakes at once, so that she stays in the picture, and the same run is made three times. For the winner's picture the test moves a player to the last level and slows Dancer, so that the last present can be opened. From the AI racers' scenes on, nothing about the AI racers is staged. No picture shows a real account, avatar or person.

**Seen in the pictures and not fixed.** Found by eye, and listed for the owner:

- After a win, the RACE AGAIN button and its hint sit over the toy strip.
- On the phone, the TIME OUT dimming stops short of the screen edges.
- A stray "+1" on one toy card.
- The hint says "press q" in small letters where the button says Q.
- On a phone, name tags can run through the level dots and through each other in a crowded lobby.
- The "is chasing!" label is often hidden behind the carried present.
- Rest-time numbers are drawn over the key letters.
- The AUTO strip is very small on a phone.
- From the start places, the "SANTA'S RACE HQ" sign is half behind the countdown panel.

**Not looked at closely in pictures:** every territory's scenery and landmarks up close, the sledge runs in use, the crawl-throughs, an AI racer in a hiding place or sitting out a time-out, the pounce ring and charge lane at the moment they show, the shield bubble bursting, the decoy, Lullaby, and the "Fewer effects" setting side by side with the full effects. The rules behind all of these are tested; how they look to a person is for the owner's playtest.

**There is no video.** A video on the game's page must be real play by a person; PUBLISHING.md says how to record one. [docs/demo-storyboard.jpg](docs/demo-storyboard.jpg) is the nearest thing here: eight frames with a caption under each and the footer "Frames from automated test sessions in Roblox Studio. The scenes are staged by test code and the racers are plain test figures - nobody is playing."

## 6. Not tested

- **Anything live.** Roblox's matchmaking, invitations, private servers, a second server starting when one is full, real internet lag, reconnecting through Roblox, streaming on a real connection.
- **Real phones and tablets.** Touch, thumb reach, readability, speed, memory, the time until the first screen is up.
- **People, with candidate 3.** Whether headquarters and READY TO RACE are understood. Whether a guarded present is exciting to take or only hard. Whether opening where you stand is clear. Whether the toys' powers are noticed. Whether the bigger territories are more fun or just further to run. Whether Gentle suits a child.
- **A person really joining a running race from outside.** Studio starts all its test clients together; the game's join handling is exercised in `rivals3` and in the rule tests, the Roblox side is not.
- **Sounds and music heard by a person.** They load; nobody has listened.
- **Saving against Roblox's real storage.** Pretend store only, and switched off.
- **Game controllers.** The power buttons have no controller buttons on the screen, and nothing was tried with a controller.
- **Long sessions** at real lengths: the race time limit and the idle restart are tested shortened (75 and 14 seconds).
- **Rojo.** `default.project.json` is in Rojo's format but Rojo was not installed.
- **The review tools used by a person.** Only the automated `review` suite has pressed them.

## Known limitations

Listed for the owner in [RELEASE-CHECKLIST.md](RELEASE-CHECKLIST.md), section 9. Security limits are in [SECURITY.md](SECURITY.md).
