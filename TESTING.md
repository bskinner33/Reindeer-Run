# Reindeer Run — test results (v1.0 release candidate 4)

Last updated 2026-12-23 on branch `feature/playable-race`. Every run was on one Windows 11 PC, in Roblox Studio.

This file keeps four kinds of evidence apart, because they are not equally strong:

1. **Automated**: run by the developer in Studio. Two sorts: *real sessions* (a real Studio server with one to six real Roblox clients on this PC; characters really walk, prompts and screen buttons are really pressed by each client, the server and the client screens are inspected), and *rule tests* (the game's rule engine, the AI racers, the map and the saving code with a fake clock, fake positions, pretend players and a pretend data store: exact, but no real characters, network or storage). The difficulty tables and the AI racer tables are rule tests of a particular sort, called **Automated (simulation)** here: whole runs and whole races played by pretend players. They measure the rules, not a child.
2. **Simulator**: real sessions with the clients inside Studio's phone and tablet simulator. Real screen sizes, notches and touch controls, but this PC's processor, graphics card and network. **Not a real-device test.**
3. **Live on Roblox**: the published game on Roblox's servers and real devices. **None has been done.** Only the owner can; the steps are in [RELEASE-CHECKLIST.md](RELEASE-CHECKLIST.md).
4. **People**: somebody playing. The owner played candidate 3 in Studio and approved the core game. **The owner played candidate 4 in Studio on 23 December 2026, after everything else in this file was written, and approved it for the 1.0 release:** all 12 categories of the owner's acceptance form passed, a whole nine-level race took about nine minutes, and one AI racer reached level 7 while most of the others were on levels 2 and 3 (RELEASE-CHECKLIST.md, section 4, has the owner's words). One adult, in Studio. **No child has played candidate 4**, and where this file says below that nobody has played it, read: nobody but the owner.

Passing automated tests show that the rules hold and nothing breaks. They do not show that live matchmaking works, that a real phone keeps up, that Beacon is exciting and not only hard, that a child understands his light and his mark, that the rebuilt screen is clear, or that the default difficulty suits a child. Automated tests do not show that the game is fun.

## Results

Candidate 4 was run through the whole regression twice, in the night of 22 to 23 December 2026. Between the two runs four things were fixed. **The result is the second run, run B, on the final game code.** The first, run A, is history: it is in the last column of the table and under "What failed on the way".

1. **Run A, 22 December, 20:03 to 22:56**, on commit `d699947` with one correction to the map check's own script, made before `map` began and committed afterwards as `7a0e518`. `python tools/studio_test.py rc`, seventeen suites in one go, took 2 hours 11 minutes. Fourteen passed; `map`, `powers` and `hud` failed, with four failed checks between them. Then, in 42 minutes, `review`, `levels`, the five simulator runs and four tight-streaming sessions: all eleven passed.
2. **The fixes**, commit `9d93c11`: one fault in the game's screen, five green presents moved, one test corrected and one test reworded. They are listed below.
3. **Two picture sessions on the fixed code**, 23:08 to 23:19: `photo --shots --plain-avatars` (2 passed, 0 failed) and `hud --device iphone_13 --shots --plain-avatars` (19 passed, 0 failed).
4. **Run B, from 22 December, 23:19**, on commit `9d93c11`, the final game code: `rc` again (2 hours 14 minutes, to 01:33), then `review`, `levels` and the five simulator runs, finished at 01:46.
5. **The four tight-streaming sessions again**, 23 December, 01:46 to 02:18, on the same commit `9d93c11`. In the table below they are under run B.

| Suite | What | Kind | Run B: the result | Run A: before the fixes |
| --- | --- | --- | --- | --- |
| `unit` | Rule tests: race rules 84 (Beacon's four among them), AI racers 22, saving and trophies 24, test controls 4 | Automated, rule tests | 134 passed, 0 failed | 134 passed, 0 failed |
| `unit`, the tables | Difficulty with no toys and with bags of toys, every present on every level; whole races of nine levels among the AI racers and against four pretend people | Automated (simulation) | printed by the same run; section 2 | printed by the same run |
| `map` | Every territory's plan, then every one of the 360 places for a present taken and run home by pretend players | Automated, rule tests | 6 passed, 0 failed | 4 passed, **2 failed** |
| `release` | The file that would be published, attacked by two clients | Automated, real session | 38 passed, 0 failed | 38 passed, 0 failed |
| `slice` | **One new player's first minutes**, from headquarters to the second reindeer, with five AI racers | Automated, real session | 86 passed, 0 failed | 86 passed, 0 failed |
| `powers` | Every toy power used on one real client and measured (AI racers off) | Automated, real session | 62 passed, 0 failed | 61 passed, **1 failed** |
| `boss` | **Beacon, the final boss**: one client in his light, marked and charged, then a present of his brought home and the finale (AI racers off) | Automated, real session | 18 passed, 0 failed | 18 passed, 0 failed |
| `play` | Two clients, a whole game of nine levels (AI racers off) | Automated, real session | 139 passed, 0 failed | 139 passed, 0 failed |
| `hud` | Screen layout with six racers in the table: PC window and eleven modelled screens, 6 screen states at headquarters, 27 in a race and 2 with nine level numbers | Automated, real session | 51 passed, 0 failed | 50 passed, **1 failed** |
| `rivals1` | **One person and five AI racers**, a whole race of nine levels that an AI racer wins, then a rematch | Automated, real session | 51 passed, 0 failed | 51 passed, 0 failed |
| `rivals3` | **Three people and AI racers**: arriving, dropping out, coming back, a person winning | Automated, real session | 61 passed, 0 failed | 61 passed, 0 failed |
| `crowd4` | Four clients (AI racers off) | Automated, real session | 48 passed, 0 failed | 48 passed, 0 failed |
| `crowd3` | Three clients (AI racers off) | Automated, real session | 45 passed, 0 failed | 45 passed, 0 failed |
| `soak` | Four clients, five races in a row, then an idle race (AI racers off) | Automated, real session | 46 passed, 0 failed | 47 passed, 0 failed |
| `soakai` | Two people and four AI racers, five races in a row, then an idle race | Automated, real session | 44 passed, 0 failed | 45 passed, 0 failed |
| `rivals6` | **Six people, no AI racers**; one leaves and an AI racer fills in | Automated, real session | 33 passed, 0 failed | 33 passed, 0 failed |
| `crowd6` | Six clients: a full server of people | Automated, real session | 50 passed, 0 failed | 50 passed, 0 failed |
| `soak6` | Six clients, twelve races in a row, then an idle race | Automated, real session | 76 passed, 0 failed | 77 passed, 0 failed |
| `levels` | One client alone (AI racers off), all nine levels | Automated, real session | 11 passed, 0 failed | 11 passed, 0 failed |
| `review` | The Studio-only review tools: every level button, every toy, and where they may be on | Automated, real session | 38 passed, 0 failed | 38 passed, 0 failed |
| `play`, `crowd4`, `rivals1`, `rivals3` with `--tight-streaming` | The same games with each device holding only its own neighbourhood | Automated, real session | all four passed (139, 48, 51 and 61 checks, 0 failed), in a run of their own after run B | all four passed (138, 48, 51 and 61 checks, 0 failed) |
| `hud --device …` | Screen layout in the Device Simulator, five devices, six racers in the table | Simulator | all five passed (18, 18, 18, 19 and 19 checks, 0 failed) | all five passed (18, 18, 18, 19 and 18 checks, 0 failed) |
| - | Anything on Roblox's servers; any real phone or tablet | Live | **not done** | **not done** |
| - | People playing candidate 4 | People | **not done** | **not done** |

`play`, `crowd3`, `crowd4`, `crowd6`, `soak`, `soak6`, `levels`, `powers`, `boss` and `review` run with `RIVALS_ENABLED = false`: they are the people-only game. The sessions with AI racers are `slice`, `rivals1`, `rivals3`, `rivals6`, `soakai`, `hud` and the two-client session of `release`.

**What failed on the way, and what was done.** Four checks failed in run A, in three suites. One was a fault in the game's screen, two were places for presents that measured badly, and one was a fault in a test. All four were dealt with in commit `9d93c11`, and the three suites passed in run B.

A fault in the game, found by the tests and fixed in the game:

- **A message was drawn over the results card.** `hud`, 50 passed and 1 failed, on one of the twelve screen sizes: "pretend iPhone 13 inside its notches 750x390: in all 27 screen states nothing of ours overlaps or is off screen, and text is readable (smallest 11.4 px)", with the reason "results: Toast is on the screen with the results card". A message that arrived while the results card was up was drawn over it. The log does not name the message. **Fixed in the game** (`src/client/Hud.client.luau`): the results card has the screen to itself. A message that arrives while the card is up waits until the card closes, and one still showing goes when the card opens. In run B the same check passed on all twelve screen sizes.

Places for presents that measured badly, found by the map check and moved:

- **One present drew no chase.** `map`, 4 passed and 2 failed. "placement: there is a chase from every present - at none of the 360 places does the reindeer stay away" failed with "1 place(s) with no chase": at Dasher's green present 10 "the reindeer never came nearer than 45 studs".
- **Two green presents could not be brought home without toys.** "placement: every green present, on every level, can be brought home with no toys at all" failed with "2 green place(s) nobody got home from": Dasher's green present 5 and Beacon's green present 6, home in none of 18 goes. Two more of Beacon's green presents, 4 and 8, came home in only 2 of 18 goes; the check passes those, and they were moved all the same.
- **Five green presents were moved**, two on Dasher's level and three on Beacon's (`src/shared/Regions.luau`). Levels 6 and 9 were measured again by themselves. The first new place for Dasher's present 5 drew no chase ("the reindeer never came nearer than 33 studs"), and Beacon's present 8 still came home in none of 18 goes, so one present on each level was moved a second time. The measure after that had no place without a chase and no green place out of reach. In run B, with all nine levels measured together, `map` passed with 6 passed and 0 failed.

A fault in a test (the game was not changed for it):

- `powers`, 61 passed and 1 failed: "Trail Boots: with empty hands 17.4 studs a second, from 16.7 without them (the rules: +2)". The rule was right. The check compared two position measurements of 1.5 seconds each, of a character that steers round things. The test now checks the walk speed the server sets and that the character covers about that. In run B: "Trail Boots: with empty hands the server sets a walk speed of 18.0, from 16.0 without them (the rules: +2), and the character covers 18.5 studs a second".

Test wording only: one check of `boss` read "Starlight Search: he stops and his antlers brighten before the light moves, and the player's screen is warned" in run A. The words "he stops and" were taken out of its name. It passed in both runs.

Every suite of run A that is not named here passed in it. The line "walk: stuck", which marked the podium fault of candidate 3, is not in run A's output.

## 1. Automated: real sessions

Every result in this section is run B's unless a line says "run A".

### A new player's first minutes: `slice` - 86 passed, 0 failed

One real client and a server, with the five AI racers, as the game is played by one person. The test walks that person through their first minutes: headquarters, READY TO RACE, a present, OPEN PRESENT, the first magic toy, the next reindeer. Candidate 4 adds the checks of the AI racers' looks, the chase warning, the banner from one level to the next and the trail.

| Area | Checked in the real session |
| --- | --- |
| Headquarters | Nobody has pressed anything, so no race and no countdown is running; "it is a real place: a start line, six start places, a race clock and a podium"; a new arrival stands on the avenue behind the start line, not at a workshop; five AI racers already wait on the line, each on a place of its own, with the first place kept free for a person; the screen shows one big READY TO RACE button with Play with friends, Controls and Settings beside it and nothing covering the view; the hint says what to press; the clock over the line says READY?; a player who has not pressed is not put into a race |
| Name tags | The player sees all five AI racers, each labelled "AI racer"; with five racers side by side no tag covers another, none shows through a wall, none shows from further than 150 studs (5 shown, none moved up a row, none hidden); every name is drawn whole on one line, none lies in the top of the screen where the level dots are, none belongs to a racer who is out of sight; the smallest letters of a name are 13 pixels high on this screen |
| The AI racers' looks | "five different outfits, each in a colour of its own that is also the edge of its name tag, and "AI" on every chest and back"; a figure shows each of its 11 acts on the player's screen (standing, walking, running, carrying, casting, a leap for joy, caught, sitting out, the winner, the podium, clapping); a run takes longer strides than a walk, and both move the legs and the arms; carrying, both arms are held up; sitting out and caught, the body is down; the winner jumps and spins; casting throws an arm forward; on the podium and watching, the mittens clap |
| Ready | The button was on the screen and was pressed there; one press starts the countdown; the player is put on the first place on the line; the button says READY with a tick; a big 3-2-1 is on the screen for the last seconds; the clock over the line counts; racers are held on the line for the last seconds; alone, the race started 5.1 seconds after the press |
| Start | Six racers, one person and five AI racers; everybody starts with the same and with nothing; the player starts from the start line and nobody is moved to a workshop; the READY button has gone and the race screen is up (hearts, level 1, what to do); a first-time player is led step by step (1/5) with an arrow and a sparkling trail to Comet; the trail runs from the player's feet to Comet's way in, and a column of light stands there; the clock says GO!; every AI racer is in the standings, marked AI |
| Into the territory | Walking over the green line takes the player into Comet's territory (2 seconds of walking from the start line); 20 presents are out and not one is nearer than 70 studs to the safe line (nearest: 74); the hint changes to "grab a present" (2/5) and the arrow points at one |
| Taking and escaping | A present is taken from beside the sleeping reindeer (74 studs from the safe line, 43 from the reindeer); the screen shows the reindeer waking, with the bar that runs out, and step 3/5, RUN; the player got the present over the green line at the first try, and the run home took 7.7 seconds (the check wants at least 5, so that it is no trivial pickup); the reindeer woke and came after the player |
| The chase warning | "while it chases, the screen says so in words of its own ("COMET is chasing!"), with an arrow that turns towards the reindeer and how far away it is ("45 steps")"; on the run home the trail leads to the green line by a way that can be walked (2 corners) |
| Safe | A big OPEN PRESENT button appears where the player stands; the hint says to open it (4/5) and nothing sends the player to a workshop; the present is still in the player's hands; the hint on the button says how (a key or a tap) and that it opens by itself after a while; a safe present cannot be opened back out in the territory, and the screen says to step back; the reindeer cannot take a present that is already safe |
| Opening | Pressing OPEN PRESENT opens it there and then; one present, one toy, one level |
| From one level to the next | The banner celebrates the level that is done ("LEVEL 1 COMPLETE!"), and so does the toy card; the arrow and the trail turned to the next reindeer's way in 0.14 seconds after the present was opened; the trail leads there and no stretch of it crosses the podium's ground or goes through a wall; a column of light marks the next territory's way in; then the banner names the next reindeer, its level and what it is known for ("NEXT: LEVEL 2 - CUPID \| Candy Cane Lane - Pounce: get out of the ring"); nothing has to be pressed for any of it, and no card is over the game but the toy's |
| First toy | It has a button to press (Zoom or Dash); a card shows the toy, how rare it is and its power, and says exactly how to use it and what it does; the button is on the screen with its key, ready; the screen invites the player to try it now (5/5) |
| Magic | Pressing Zoom works at once and the server agreed; the real character really moves faster (16.0 to 24.2 studs a second at its fastest tenth of a second, on its own device; walk speed 16 to 23); every screen is told how fast the racer may go; the try-it bubble goes away; afterwards the button rests with the seconds counting down; pressing it while it rests does nothing and the screen says why; then back to the ordinary speed |
| Next | The hint, the arrow and the trail lead on to the next reindeer; walking there takes the player into the second territory (9 seconds of walking after the present was opened); in the territory the light at the way in has gone, and the arrow and the trail point at a present; at 3 places in the second territory no stretch of the trail goes through a wall |
| AI racers meanwhile | They play by the same rule: 3 of them had opened a present by then, each inside the safe zone; their figures are animated and moved smoothly on the player's screen |
| Abuse | `Open` sent to the server at headquarters does nothing; sent while the present is still in the territory it is refused; sent again and again after opening it gives nothing more |
| Rules and health | Nothing was duplicated, skipped or out of range at any of 1,577 looks; the server's two movement checks never judged the honest player too fast; no script errors on the client; no errors or warnings on the server |

In this run the first toy was Comet's Toy Sleigh (Epic), with Zoom at three stars: "Press it to run super fast for a moment!" and "+58% speed for 2.8 seconds. Rests 14 seconds." The READY TO RACE button was on the screen 2.7 seconds after the test began to wait for it. A second after the Zoom the player's own screen showed the gold streak, and the view had widened from 70 to 79 degrees. The server worked out 24 ways round walls for the trail in the session (the longest search took 0.6 ms) and found 38 straight lines free. Server 59 updates per second over 105 seconds, 4 of them slower than 100 ms; the log does not say when.

One reading to treat with care. The server had set a walk speed of 23 for the Zoom. On the device the character covered 23.0 studs a second over the whole burst (20.6 studs in 0.90 seconds) and 24.2 in its fastest tenth of a second, and the check "magic: the character never goes faster than the speed the server set" passed on those. The same line of the log also has 32.5 studs a second in the fastest single frame, and 32.8 in the fastest of the server's own tenths of a second. The log gives no cause for those two figures, and they were not run down. The server's movement checks judged nobody too fast.

The test player is a script that knows where to go. It is not a child. This says that the first minutes work from end to end in Studio, not that a new player understands them.

### Every toy power, measured: `powers` - 62 passed, 0 failed

One real client, AI racers off. The test hands the player each toy power in turn, uses it, and measures what the character and the reindeer really do, on the player's own device and as the server saw it. All speeds are studs a second.

| Power | Measured | The rules say |
| --- | --- | --- |
| No toys, empty hands | 15.9 | 16.0 allowed |
| No toys, carrying a present | 12.0 on the device, over a stretch where the test's walker steers round the reindeer's bed (26.2 studs in 2.18 seconds; 13.0 at its fastest); 11.6 as the server saw it | 12.0 allowed |
| The reindeer waking | Up and coming 1.55 seconds after the grab | - |
| Head Start | Up and coming after 2.07 seconds, from 1.55 without it; a bar on the screen counts it down | +0.50 seconds |
| Trail Boots | The server sets a walk speed of 18.0 with empty hands, from 16.0 without them, and the character covers 18.5; a streak at the player's heels | +2 |
| Swift, all four toys | 13.0 carrying, on a straight run; a streak at the heels. One toy adds 0.25 to a carrier's 12 (2%), too little to see in the running itself | 12 + 1.00 |
| Extra Spark | Three sparks for the present instead of two, in the rules and on the screen | one more |
| Warm Heart | A lost heart is back at once, in the rules and on the screen | - |
| Lucky Shield | A bubble round the player while it is ready; the reindeer reached the player, and the present and every heart were still there; the bubble bursts and it cost one spark; the reindeer stands dizzy (0.0) | blocks one catch |
| Snow Flurry | The reindeer drops from 13.4 to 8.0; snow swirls round it on the player's device; it lasted 2.9 seconds there and used a spark | to 50%, for 2.5 seconds |
| Decoy | A decoy stands where the player was; the reindeer goes for it (from 31 studs to 4 from it) while the player gets 34 studs clear; it used the last spark and is gone from the world afterwards | - |
| Zoom | From 18.0 to 23.7; faster for 1.73 seconds on the device, 1.6 as the server saw it; the button lights up at once ("ON!"), the view widens and a gold streak shows; with empty hands it costs no spark; the resting button counts the seconds down beside a bar that fills, and is ready again 18.4 seconds after the press | +5 for 2.0 seconds; rests 18 |
| Dash | A burst of 42 for 0.33 seconds (walking: 18); 34 studs covered in 1.5 seconds where walking covers 29; the button rests afterwards | +32 for 0.40 seconds |
| Lullaby | The reindeer chasing the player (17.0) stops (0.0); the device shows it asleep again; it slept for 3.5 seconds, then woke and came on | 3.5 seconds |

Also checked:

- **No toys.** No power buttons and no AUTO strip are on the screen until there is a toy. Standing still with a present, the reindeer takes it and a heart.
- **The AUTO strip.** Each automatic power has its own chip. As the screen words them, each with its picture: Shield "READY", Swift "+8%", Head Start "+0.5s", Trail Boots "+13%", Extra Spark "+1 spark".
- **Spark tokens.** With empty hands no spark tokens are on the screen, because a button costs nothing then. Carrying a present, the screen shows them as tokens: "three, all bright" with the Extra Spark. They empty one by one as buttons are used, and then "a button that is not resting says NO SPARKS".
- **Buttons.** Snow Flurry and Decoy have a button and a key each. Every button power says what it is doing the moment it is pressed: Zoom "ZOOM!", Dash "That is your magic! Use it when the reindeer chases you.", Snow Flurry "Brrr! The reindeer is slow!", Decoy "Decoy out! Keep running!", Lullaby "Hush-a-bye... it nods off! RUN!".
- **Reasons, in words on the button.** Before anything is pressed the buttons already say why they cannot be used: Decoy "chase only", Snow Flurry "it is asleep". Decoy with no reindeer after the player is refused, and the screen says to save it for the chase. Snow Flurry on a sleeping reindeer is refused, and the screen says it is asleep. With no sparks left for the present a button is refused, and the screen says so, on the button and in words. A resting button pressed again is refused, and the screen says it is resting.
- **The whole way.** The player took the furthest present, 269 studs from the safe line, brought a present home, opened it where they stood (level two), and did the same on level two with the Lullaby (level three).
- **The movement checks and the toys.** "movement: with Zoom, Dash, Swift and Trail Boots all used, the server's two movement checks never judged the honest player too fast".
- Nothing was duplicated, skipped or over its cap at any of 2,452 looks. No script errors on the client, no errors or warnings on the server. Server 59 updates per second over 156 seconds, 3 of them slower than 100 ms; the log does not say when.

Several measurements miss the rules' figure they are printed beside. Each check allows a tolerance and passed; the numbers are given here as the log has them.

- **Under the figure:** empty hands, 15.9 where 16.0 is allowed; carrying as the server saw it, 11.6 where 12.0 is allowed; Zoom's length, 1.73 seconds on the device and 1.6 as the server saw it, where the rules say 2.0; Dash's burst, 42 where walking at 18 plus 32 is 50, and its length, 0.33 seconds where the rules say 0.40; Snow Flurry, a drop from 13.4 to 8.0, which is to 60% where the rules say 50%.
- **Over the figure:** the fastest moment of the carry, 13.0 where 12.0 is allowed; Trail Boots, 18.5 covered where the server set 18.0; Zoom's speed, 23.7 where 18.0 plus 5 is 23.0; Head Start, 0.52 seconds more where the rules say 0.50; Snow Flurry's length, 2.9 seconds where the rules say 2.5; Zoom's rest, 18.4 seconds where the rules say 18.
- **The Dash, in the log's own words:** "on the player's own device the burst was 11.4 studs in 0.33 seconds (34.2 studs a second over the whole burst), 42.0 at its fastest tenth of a second, 50.0 as the physics engine had it at its fastest, 51.5 in its fastest single frame; the server had set a walk speed of 50. As the server saw it: 36 at the fastest for 0.30 seconds, 27 studs". The check "Dash: the character never goes faster than the speed the server set" passed.

Two reindeer speeds in the table are above a carrier's 12: Comet at 13.4 before the Snow Flurry, and Cupid at 17.0 before the Lullaby. That is the gallop. A reindeer chases at 10 to 12 and gallops faster than that to catch up when it is more than 20 studs behind (GAME-DESIGN.md, "The reindeer"). In `Config.luau` Comet's gallop is 16 and Cupid's is 17.

Whether a child notices any of this is not something this session can say.

### Beacon, the final boss: `boss` - 18 passed, 0 failed

New in candidate 4. One real client, AI racers off. The session uses the owner's review tools to put the player at the way in to level nine, so the eight levels before it are not played. The rules of Beacon's light, mark and charge are rule tests (section 2). This session checks what a rule test cannot: that the server's decisions reach the world and the player's own device.

It has three parts. **For the first part only, Beacon is slowed** (the test sets his speed and his gallop to 4 studs a second), so that his light finds a player who stands still before he reaches them. The warning, the sweep, the mark and the charge are as in the game. The second and third parts are at his real speed.

| Area | Checked in the real session |
| --- | --- |
| The level | "levels: there are nine, and the last is Beacon, the boss"; the review tools put the player at the way in to the last level |
| Asleep | His light has a patch on the ground and a lamp on his brow, both dark while he sleeps; he is asleep; the player takes one of his green presents |
| Starlight Search | "his antlers brighten before the light moves, and the player's screen is warned"; then the light sweeps: the patch on the ground and the lamp on his brow are lit, and the screen says so. The warning lasted 0.9 seconds (the rules: 0.9); the light found the player 0.5 seconds into its sweep (a whole sweep takes 1.8) |
| Star Mark | Standing in the open, the player was found, "and it cost no heart and no present"; the player's device is told until when, and shows a star over the marked racer. The screen said "STAR MARK! Hiding won't work - step out of the lane!" |
| Northern Lights Charge | "announced with a lane of light after the mark, then the charge": announced 0.9 seconds after the mark (the warning itself is 1.15 seconds); "standing in the lane is what costs the heart"; afterwards the light is out and the mark is gone |
| A present of his, at his real speed | "a present of his brought home with no toys, by a test player that dodges lanes but does not use cover: yes after 1 tries" |
| The end of the race | "finishing his level ends the race: the player has beaten all nine" |
| The finale | "finale: every screen is told that Beacon is beaten, the northern lights come out over the village, and a champion's star stands over the winner". The screen said "BEACON IS BEATEN!" and, under it, "YOU WIN! You beat all 9 reindeer!" between two trophies; the star said "CHAMPION - beat all 9 reindeer" |
| Health | The server's two movement checks never judged the honest player too fast; no script errors on the client; no errors or warnings on the server |

Server 58 updates per second over 85 seconds, 3 of them slower than 100 ms; the log does not say when.

What this session does not say:

- **How hard he is.** One green present came home at the first try, for a script that knows the way and steps out of lanes. The measure of his level is the map check and the tables of section 2.
- **What the finale looks like with several people.** There is one client here, so "every screen" is one screen. In `play`, with two clients, both screens show the results card, the confetti and the fireworks after a win on Beacon's level (below); that log has no line about the words "BEACON IS BEATEN!", the northern lights or the star on the second screen.
- **Whether a child understands the light, the star and the lane.** Nobody has played against Beacon.

### One person and five AI racers: `rivals1` - 51 passed, 0 failed

One real client and a server. The person's character is played by the test: it finishes three levels and then waits, so that the AI racers decide the race. Difficulty Gentle, the default. **One setting is the test's and not the game's:** the longest time a Gentle AI racer may spend looking at a new toy is capped at 40 seconds here, where the game's setting is 150, so that the session does not take half an hour. The length of this race is therefore not the length of a Gentle race in the game.

| Area | Checked in the real session |
| --- | --- |
| Headquarters | Nobody has pressed READY TO RACE, so no race and no countdown is running; one person is here, so five AI racers fill the other places on the start line (six racers in all); each has its own name ending in "(AI)", a figure standing in the world, and a place of its own on the line; the person's own screen shows all five figures, each with a name tag that says "AI racer"; "the 5 figures wear 5 different outfits in 5 different colours, each colour is the edge of its name tag, and every one has "AI" on chest and back"; no name tag covers another, none is cut short, none lies in the top of the screen, none shows through a wall; the game tells the screen that AI racers are on |
| Start | One person and five AI racers, six in all, as a real race and not practice; person and AI alike start at level one with three lives, no toys, the same speed, from a place of their own on the start line; the standings on the person's screen list everybody, five marked AI; the race counts as a race with opponents |
| The AI racers race | At least four of the five went out, took a present, escaped and opened it once safe; every present opened gave exactly one toy and one level; they open presents by the same rule as people (the first 6 were all opened inside the safe zone); a reindeer was after an AI racer's present; more than one was caught, and a reindeer had two racers to chase at once; they used their magic toys |
| On the person's screen | An AI racer is seen carrying its present; the AI racers' arms and legs move; during the race the figures were shown running, carrying a present and leaping for joy at a new toy; in the look at the screen during the race no name tag was cut short, covered another, lay in the top of the screen or was drawn twice |
| Finish | "finish: an AI racer completes every level, Beacon's too, and wins the race - nobody helped it"; the person's screen shows the results once, naming the AI racer as the winner, as an AI racer and not as a player; the results list six racers, the AI winner first, five marked AI |
| The results card | Six rows; it says an AI racer won ("An AI racer got there first. Race again and catch it!"), shows the player's own race (3 of 9 reindeer, 3 toys, all three new, 0 hearts lost, time 15:25) and RACE AGAIN; the hearts and magic buttons are off the screen; on the player's screen the AI winner celebrates on the podium and the other AI racers cheer or clap; after a whole race no name tag is drawn twice or cut short |
| Nothing counted for AI | The person's record shows one more race and no win; the AI racers have no record at all |
| Back at headquarters | After the ceremony everybody is back at headquarters, the AI racers on the start line again |
| Rematch | RACE AGAIN on the results card is all it takes: the next race counts down and starts, six racers, everybody level again, shelves empty, every present back, every reindeer asleep, and the person completes a level in it |
| Rules, all session | Presents, lives, powers and workshops consistent for people and AI alike at every one of 15,740 looks; no AI racer ever inside a wall or holding a present in a time-out; every catch cost exactly one life; every figure stayed where the rules say its racer is; nobody, person or AI, judged to be moving too fast by either movement check |
| Health | No script errors on the client, no errors or warnings on the server, the AI racers' code never failed |

In that race: 15 minutes 25 seconds on Gentle with the 40-second cap, and the person had finished three levels. Snowball won with nine toys and was caught 9 times on the way. Blizzard was on level eight, Frost on level six, Jingle and Peppermint on level five. All five were caught, 62 times between them (Peppermint 15, Blizzard 14, Frost 14, Jingle 10, Snowball 9). All five sat out a time-out and all five used a hiding place. One reindeer had five racers to chase at once. By the end of the race they had taken 92 presents (8 of them fumbled or lost to somebody quicker), opened 29, used a magic power 36 times and dodged 81 times. None was ever stuck. The rules and the AI racers together took 0.18 ms of each server update on average (an update has 16 ms), 22.4 ms at the longest, during the race; 832 route searches in the whole session. Server 60 updates per second over 958 seconds, none slower than 100 ms (slowest 50 ms). The person's screen showed the five AI racers and their name tags 4.1 seconds after the test began to look. The client window was behind another program and reported about 15 frames per second (section 4).

The same session in run A, before the fixes: 51 passed, 0 failed; the Gentle race took 13 minutes 1 second and Snowball won it with nine toys, caught 6 times.

### Three people and AI racers: `rivals3` - 61 passed, 0 failed

Three real clients. This is the session for people arriving and leaving.

- **Before the race.** Three people are at headquarters and nobody is ready: five AI racers wait on the start line, and one place is always kept for a person. The first player's screen shows the five figures, each with a name tag that says "AI racer", in five different outfits and colours with "AI" on chest and back, and no name tag covers another, is cut short, lies in the top of the screen or shows through a wall. Two people press READY TO RACE: people come before AI racers, so two places on the line are theirs and four AI racers are left. A person who was ready leaves before the race: an AI racer takes the place back at once. The race starts with two people and four AI racers, six in all.
- **Reindeer and several racers.** Two people take presents in one territory: the reindeer is awake and after both; each either escapes or loses their present.
- **A person arrives during the race.** They stand at headquarters and are not put into the race unasked; the AI racers race on. Their screen offers one button, JOIN THE RACE. Every place was taken, so the AI racer furthest behind made way at once. It was carrying a present, which is back in its place, not lost and not handed on. The person starts at level one with three lives and no toys, from the start line, on the place that is now theirs; nothing of the AI racer's is passed on. The race is not restarted; everybody else carries on where they were, is told somebody joined, and sees six racers with three marked AI. The newcomer completes a level.
- **A person drops out and comes back.** They are out of the race. The place stays free for a moment, then an AI racer joins there at level one (after 8 seconds in this test; the game's setting is 20). The person comes back to the same race at once, with no button to press, and gets their own place back with the level, toys and lives they had. The AI racer that moved in makes way.
- **A person wins, on Beacon's level.** To save time the test moves one player from level four to the last level, with every level before it marked as done. "The last level is then played for real, against the last reindeer and the AI racers." The results show once on each of the three screens with the person as the winner, and list three people and three AI racers. The winner's record shows one more race and one more win.
- **Afterwards** everybody is back at headquarters and no race starts until somebody presses READY TO RACE. Five AI racers wait on the line meanwhile.
- **Rematch, then a person really leaves the server.** All three press and a new race starts with three people and three AI racers. One person leaves: an AI racer joins in the free place at level one, two people and four AI racers race on, the standings list six racers with four marked AI, and a person completes a level.
- Rules consistent at every one of 2,458 looks; nobody, person or AI racer, judged to be moving too fast; no script errors; no server errors or warnings; rules and AI racers 0.12 ms per update on average, 23.6 ms at the longest; 85 route searches; server 60 updates per second over 150 seconds, slowest 43 ms. The first player's screen showed the AI racers and their name tags 2.7 seconds after the test began to look.
- Run A, before the fixes: 61 passed, 0 failed.

A Studio session cannot add a client once it has started. "A person arrives" here means the game's own join handler being called for a connected client who had been away since before the race. A real late join through Roblox is a Live check (RELEASE-CHECKLIST.md, section 3).

### Six people: `rivals6`

Six real clients with the AI racers switched on: six people race and there is no AI racer anywhere; one person leaves and an AI racer joins in the free place at level one without the race restarting.

Run B: 33 passed, 0 failed (run A: the same). The server made 60 updates per second over the 62 seconds of the session, none slower than 100 ms, the slowest 33 ms; the rules and the AI racers together took 0.10 ms of each update on average and 3.9 ms at the longest.

### Races in a row with AI racers: `soakai`

Two real clients and four AI racers, five races back to back (each ended by the time limit, shortened for the test), then a race nobody plays.

Run B: 44 passed, 0 failed (run A: 45 passed, 0 failed). One check fewer than in run A: the check on drawing speed is made only for races in which a client window was in front of the other programs, and in run B none was (every window was drawn at 15 frames per second, which says nothing about the game). The server held 18,003 objects at the start of every race and the device 15,229 world objects at every reading. The game's own share of the device's memory read 792.6, 770.1, 757.8, 760.9 and 775.8 MB at the start of the five later races; the device's total 1,824 to 1,833 MB. The server made 60 updates per second over 477 seconds, none slower than 100 ms, the slowest 39 ms.

### Two players: `play` - 139 passed, 0 failed

One server and two clients play a whole people-only game of nine levels in about five and a half minutes (331 seconds; the race itself took 4 minutes 8 seconds).

| Area | Checked in the real session |
| --- | --- |
| World | One territory per reindeer, and one trophy room and one place on the start line per racer; every reindeer rigged with 6 joints (54 in all); no travel gates, every territory is walked to; no toy chest has a button any more; 360 places for presents with 20 out in every territory, and the world shows exactly those; the world reaches 512 studs from the tree; instance streaming is on |
| Headquarters | With nobody ready there is no race and no countdown; a new arrival sees one big READY TO RACE button with Play with friends, Controls and Settings beside it, and nothing over the view; both screens show the same sleigh name and that two players are here; each player sees the other with a name over their head; they wait on the avenue behind the start line, not at a workshop; nobody is put into a race they did not ask for |
| Ready | One player pressing READY TO RACE starts the countdown; the other gets time to press too (19 seconds left); whoever is ready is put on the start line and whoever is not stays where they are; both screens count down to the same moment; the one who is ready sees a tick, the other is invited to press and told how long is left; `Ready` sent to the server again changes nothing; once everybody here is ready the wait is cut short (4.6 seconds left) |
| Start | The race begins when the countdown ends; both are racers in a real race, not practice; the READY button has gone and a first-time player is guided step by step (1/5); separate places on the start line, equal stats, no powers, the travelling speed; nobody is sent to a workshop; the screen shows speed, lives, level 1, what to do, an arrow and a trail to the first reindeer, and both racers in the standings; no power buttons yet; every reindeer on the client is animated and the sleeping ones lie down (at the start line 7 of the 9 sleeping reindeer are on the device) |
| Into the territory | Walking out of the village takes you into the first territory, with no gate and no teleport (2 seconds from the start line); both players are there and see each other; the reindeer is asleep until a present is taken; the hint changes to "grab a present" |
| Presents | Two grabs of one present at the same moment give it to exactly one player; the taken present disappears for everyone; the carrier visibly holds it and is slowed to the running speed; taking it wakes the reindeer |
| Escape and opening | Reaching the village secures the present, where the player crossed (nobody is teleported); the reindeer chased the carrier; the present stays in the player's hands, there is no chest to carry it to; a big OPEN PRESENT button is on the screen and the hint says to press it; no catch is possible in the village; pressing OPEN PRESENT opens it where the player stands in the safe zone; exactly one level and one toy; the toy is on the workshop shelf; the toy card shows; the toy's power reaches the client, with a button if it is a button power; asking again gives nothing; the first toy of the race has Zoom or Dash; the reindeer walked home, went back to sleep and never set foot in the village; a new present appears somewhere else after one is opened |
| Opening by itself | A safe present that nobody presses OPEN for opens by itself after 20 seconds, and the button says so |
| A power button | A power the player has not found is refused; the screen shows a Zoom button; pressing it on the client speeds the real character up and the button shows it (lit, then resting); pressing it again while it rests does nothing; a made-up power name is refused; the boost wears off |
| Movement, honest | Neither test player was judged too fast by either movement check; the most a walker was ever "ahead of their legs" was 0.0 studs, of the 10 the pace check allows |
| Cheating | A prompt pressed from 210 studs away is rejected; `Open` sent while the present is still out in the territory is refused; `Open` from a player with empty hands is refused, so nobody can open somebody else's present; forged grabs (a present 213 studs away, a later level's present, a present that is not out) are refused; a client teleports across the map with nothing in hand: put back, no heart lost; a carrier teleports into the village: rejected, present and one life lost, put down at the edge of the village, the present back where it was |
| Catch, reset, time-out | The reindeer catches a player who stands still with the golden present from beside it: present and one life lost, the player pops back to the edge of the village close by, not to a workshop; dying while carrying counts as a catch; the third catch starts the time-out; the player cannot move, even after respawning, and nothing can be grabbed; the time-out screen shows; it lasts the full 10 seconds; then three lives, with level, toys and powers kept |
| Finish | The leading player completed every level, all nine, one level per present; first to finish the last level ends the race; the winner is announced to everyone and stands on the podium; the standings list the winner first; each screen shows the results exactly once; nothing can be done during the results |
| The results card | The winner's card lists both racers, the race's time (4:08) and their own race: 9 of 9 reindeer, 9 toys, all nine new, 0 hearts lost; it names what they did well ("Beat all 9 reindeer!" and "Never caught!"); RACE AGAIN is the card's one big button, and the hearts, the magic buttons, the AUTO strip, the hint and OPEN PRESENT are off the screen; "the winner's celebration is the big one" on the winner's screen. The other player's card: 1 of 9 reindeer, 1 new toy, 3 hearts lost, with "Brought home a golden present!" and "1 new toy for the Toy Book!", and "a little confetti and the fireworks" |
| Back at headquarters | Afterwards everybody is back at headquarters and the next race waits for READY TO RACE; the button is back, the power buttons are gone, the player stands behind the start line; nothing of the last race is kept; no race starts by itself |
| Rematch | Both press READY TO RACE and a new race starts; every round stat and toy power is reset; shelves empty, presents back, reindeer asleep; the presents are in different places; the power buttons are gone from the screen; level one is completed in round two |
| Also | The Toy Book opens and lists this visit's toys (of 30); How to play opens; every built-in sound file the game uses loads on the client; a player leaving while carrying is removed, the present is returned, the trophy room is unclaimed, and the remaining player keeps playing, as practice |

Health: no script errors on either client and no errors or warnings on the server. Server 59 updates per second over 331 seconds; three updates slower than 100 ms, the longest 2.3 seconds (2,296 ms), one second into the session, when the server starts and builds the world. In this run the winner was not caught at all and needed no second try at any level, Beacon's included; it finished with Zoom 1, Dash 3, Decoy 2, Snow Flurry 3, Swift 1 and Head Start 1. The log does not say which of them it used. The first toy was the one the log calls 'Skates', with Dash. Both client windows were behind another program and reported about 15 frames per second (section 4). The test player is a script that knows the way; it is not a child.

### Three, four and six people: `crowd3`, `crowd4`, `crowd6`

Every client is played at once by the test, AI racers off. Each run is one full nine-level race plus the start of a rematch: headquarters with one player not ready, one present and many hands, two carriers in one territory, opening together, a player leaving while carrying, a photo finish on the last present, the rematch.

**`crowd3`, run B: 45 passed, 0 failed.** Three clients joined. Two of three pressed READY TO RACE and the race started after 22 seconds with those two; the third was offered JOIN THE RACE and one press put them in the same race, at level one, on a place of their own on the start line. Three players pressed one present at the same moment and exactly one got it. Two pressed OPEN PRESENT at the same moment and each got exactly one toy and one level. A player left while carrying: the present went back to its place and the trophy room was unclaimed again. Two players each completed 8 levels, pressed OPEN PRESENT on their last present at the same moment, and the race ended with exactly one winner; the results listed the winner first, then the runner-up, and not the player who left; each of the two screens showed the results exactly once. The two leaders were caught 0 and 2 times on the way. The rematch had one player left and a level was completed in it. The rules stayed consistent at every one of 5,194 looks; no script errors on the listed client and no errors or warnings on the server; the server made 60 updates per second on average over 313 seconds, none slower than 100 ms, the slowest 43 ms. (Run A: 45 passed, 0 failed.)

**`crowd4`, run B: 48 passed, 0 failed.** Four clients joined. Three of four pressed READY TO RACE and the race started after 22 seconds with those three; the fourth was offered JOIN THE RACE and one press put them in the same race, at level one, on a place of their own on the start line. Four players pressed one present at the same moment and exactly one got it; the other three pressed a second present together and again exactly one got it. Two pressed OPEN PRESENT at the same moment and each got exactly one toy and one level. A player left while carrying: the present went back to its place, the trophy room was unclaimed again, and the standings on screen listed three racers. Two players each completed 8 levels, pressed OPEN PRESENT on their last present at the same moment, and the race ended with exactly one winner; each of the three screens showed the results exactly once. The two leaders were caught 0 and 4 times on the way; the fourth player lost a present to the reindeer three times on level 1 in the log's list and, as the check words it, "made progress of their own meanwhile". The rematch had two players. The rules stayed consistent at every one of 5,892 looks; no script errors on the two listed clients and no errors or warnings on the server; the server made 60 updates per second on average over 356 seconds, none slower than 100 ms, the slowest 48 ms. (Run A: 48 passed, 0 failed.)

In both sessions the listed client windows were behind another program and reported about 15 frames per second (section 4). The players are scripts that know the way; they are not children.

Run B: 50 passed, 0 failed (run A: the same). The server made 60 updates per second over 358 seconds, none slower than 100 ms, the slowest 58 ms.

### Races in a row, people only: `soak` (four clients, five races) and `soak6` (six clients, twelve races)

Short races back to back, then a race that nobody plays. In every race some players play properly, some are caught again and again, and some reset their character while carrying. Since candidate 4 these sessions also report a device's memory by kind, and check that the game's own share (instances, scripts, signals, screens) does not keep growing.

`soak`, run B: 46 passed, 0 failed (run A: 47 passed, 0 failed). One check fewer than in run A: the check on drawing speed is made only for races in which a client window was in front of the other programs, and in run B none was (every window was drawn at 15 frames per second, which says nothing about the game). The server held 17,693 objects at the start of every race and the device 13,498 world objects at every reading. The game's own share of the device's memory read 754.9, 752.0, 777.9, 764.1 and 757.8 MB; the device's total 1,792 to 1,817 MB. The server made 60 updates per second over 483 seconds, none slower than 100 ms, the slowest 45 ms.

`soak6`, run B: 76 passed, 0 failed (run A: 77 passed, 0 failed; the one check fewer is the same check on drawing speed). In the twelve races: 64 toys won, 277 catches, 216 resets while carrying, nobody in time-out when a race ended; the rules stayed consistent at every one of 18,284 looks. The server made 60 updates per second in every race over 1,108 seconds, none slower than 100 ms, the slowest 56 ms. The memory figures of both runs are in section 4.

### The file that would be published: `release` - 38 passed, 0 failed

`python tools/build_place.py` writes the file you play and publish. This suite opens that file in Studio and checks:

- it contains the game (29 scripts) and no test code: nothing named like test code (no `Tests` folder, test agent, watchdog, hooks or specs), and no script mentions a test remote, Studio's test service, a remote function handler or scripted prompt presses;
- the server reads what players' machines send in **exactly one place**: the screen's buttons, in the main server script. The other channel discards everything unread. No remotes are stored in the file;
- **no script mentions** a shop, adverts, typed text, web requests, or moving players between servers;
- saving is off; "the race is the approved nine levels, Comet's first and Beacon's last"; the version starts with 1.0; no level or toy is named after the protected red-nosed reindeer; instance streaming is on with the intended settings (minimum 96, target 288, pause outside the loaded area, drop things only when memory is low); the loading screen is in place;
- in a real two-client session of that file: test mode is off and saving is off; the game's only remotes are the one-way message event (`Notify`) and the button press (`Press`), and there is no test remote; **nobody is put into a race before pressing READY TO RACE** (no countdown and no race start by themselves); the screens are told who is here, two people and none of them ready; the READY TO RACE button was on each screen and was pressed there; a normal race starts 5 seconds after both pressed; the four places the two people leave are taken by AI racers; both players race from separate places on the start line with equal stats and the same speed;
- each client then fires the message channel at the server, fakes its level and powers, pretends the race is over and that test mode is on, presses every prompt in the game from far away (205 and 219 presses) and sends 315 made-up button presses (powers it does not have, `Open`, `Ready`, rubbish). Nothing changes on the server, no error or warning is logged, and the server answers 9 of each client's presses with a refusal notice.

**The review tools and this file.** The build of this run reports "play/publish build, no test code and no review tools" and "left out: src/server/Review, src/server/Tests, src/client/Review, src/client/Tests", with 29 scripts. The suite's list of names that must not be in the file includes the review tools' names, under the same two checks: "file: nothing named like test code (no Tests folder, test agent, watchdog, hooks or specs)" and "file: no script mentions a test remote, Studio's test service, a remote function handler or scripted prompt presses". Both passed in this run.

Limit: this is still inside Studio. Nothing has been checked in a published experience.

### The Studio-only review tools: `review`

`python tools/build_place.py --review` builds a separate file, `build/ReindeerRun-review.rbxlx`, with a small panel for the owner's look round: a button for each of the nine levels (the last one marked as the final boss), ALL MAGIC TOYS and REFILL MAGIC + HEARTS. The panel and its server code live in folders named `Review`, which the publish build leaves out. This suite runs one real client, AI racers off, with the tools switched on.

Run B, on the final code: 38 passed, 0 failed (run A: the same). The checks were:

- **Where they may be on.** "gate: never outside Studio"; "gate: never in a published place, even inside Studio"; "gate: off in an automated test that did not ask for them"; "gate: on in Studio, in a local file, for a person's own session".
- **The panel** is "on the player's screen, with a button for every level (the last one marked as the final boss), ALL MAGIC TOYS and REFILL", and says that it is for Studio only.
- **Level buttons.** At headquarters there is no race yet; pressing a panel button before a race starts one, as READY TO RACE would. For each of the nine levels, Comet to Beacon: the player is put at the way in, at that level; walking in works, the territory is there, its reindeer asleep, 20 presents out. Jumping about cost no heart and tripped neither movement check.
- **Rubbish.** A level that does not exist, a word it does not know, a huge word and a number for a word change nothing.
- **Toys and refill.** ALL MAGIC TOYS gives every power at full strength; the screen shows all five buttons and all five automatic powers; a button works straight away (Zoom); after REFILL a resting button is ready again at once.
- **Finish.** "finish: from the last level, one present brought home is the winner's celebration".
- No script errors on the client; no errors or warnings on the server.

The `boss` session uses the same tools to reach level nine, on the fixed code (above). Only automated sessions have pressed the panel. Nobody has used it by hand.

### With very little of the world loaded: `--tight-streaming`

**These four sessions ran twice: in run A, before the fixes, and again on the final code** (commit `9d93c11`, 23 December, 01:46 to 02:18, after run B). All four passed both times.

Streaming is set so that a device holds what is within 288 studs of its player, never less than 96. The world reaches 512 studs from the tree, so on this PC a device still ends up holding most of it, and the ordinary sessions say little about what happens when far-away things are missing. For these runs the test file is built with a target of 110 studs and a minimum of 64 (`tools/build_place.py --tight-streaming`), so each device holds only its own neighbourhood: at the start none of the nine sleeping reindeer is on the device, where the ordinary `play` has seven of the nine at the start line.

| On the final code | `play` | `crowd4` | `rivals1` | `rivals3` |
| --- | --- | --- | --- | --- |
| Result | 139 passed, 0 failed | 48 passed, 0 failed | 51 passed, 0 failed | 61 passed, 0 failed |
| Length of the session | 336 seconds | 310 seconds | 881 seconds | 185 seconds |
| Server updates per second; slowest update | 60; 2.0 seconds, one second into the session (two updates over 100 ms in all) | 60; 41 ms | 60; 39 ms | 60; 39 ms |
| Rules and AI racers per update | - | - | 0.18 ms on average, 27.3 ms at the longest | 0.14 ms on average, 6.9 ms at the longest |

On the final code `play` had all 139 checks of the ordinary run, and at the start none of the nine sleeping reindeer was on the device. This time the log has the line "from where the player came into the first region its reindeer is still too far away to be on the device": the reindeer came onto the device as the player walked in, and the checks that follow (taking a present, the chase, the catch) passed. No check is named for the arrival itself. In `crowd4` the two leaders were caught 0 and 3 times and finished. The Gentle race of `rivals1`, with the 40-second cap, lasted 14 minutes 7 seconds, and the person had finished three levels when an AI racer won; 714 route searches in the session.

| Run A, before the fixes | `play` | `crowd4` | `rivals1` | `rivals3` |
| --- | --- | --- | --- | --- |
| Result | 138 passed, 0 failed | 48 passed, 0 failed | 51 passed, 0 failed | 61 passed, 0 failed |
| Length of the session | 322 seconds | 344 seconds | 742 seconds | 218 seconds |
| Server updates per second; slowest update | 60; 1.9 seconds, one second into the session (two updates over 100 ms in all) | 60; 51 ms | 60; 46 ms | 60; 37 ms |
| Rules and AI racers per update | - | - | 0.20 ms on average, 27.3 ms at the longest | 0.18 ms on average, 16.9 ms at the longest |

They are the same sessions with the same checks as the ordinary ones. In run A `play` had one check fewer than the ordinary run: "power: a power you have not found is refused" is not in its log (the first toy there was the one the log calls 'Rocket', with Zoom, where run B's ordinary `play` had 'Skates', with Dash). In `crowd4` the two leaders were caught 1 and 4 times and finished. The Gentle race of `rivals1`, with the 40-second cap, took 11 minutes 48 seconds; Snowball finished with nine toys, Blizzard was on level eight, Frost on six, Jingle and Peppermint on five; 614 route searches in the session.

This is the evidence that nothing on the device, including the AI racers' figures and their animation, depends on far-away parts of the world. Run A did not exercise "from where the player came into the first region its reindeer is still too far away to be on the device"; the run on the final code did (above). It is still a PC on a local connection: how quickly a real phone on real Wi-Fi receives a territory as the player runs into it is a Live check (RELEASE-CHECKLIST.md, section 3).

### Alone, all nine levels: `levels`

One real client with the AI racers off plays all nine levels alone.

Run B, on the final code: 11 passed, 0 failed (run A: the same). 235 seconds for the nine, not caught once. Level by level: Comet 16 seconds, Cupid 21, Prancer 26, Donner 30, Vixen 34, Dasher 33, Blitzen 21, Dancer 24, Beacon 31. The server made 58 updates per second, 3 of them slower than 100 ms.

In run A, before the fixes: 224 seconds for the nine, not caught once. Level by level: Comet 13 seconds, Cupid 19, Prancer 26, Donner 30, Vixen 34, Dasher 33, Blitzen 18, Dancer 24, Beacon 28. The player held toys from level two on (Dash from the first present, then a Lucky Shield, Zoom, Swift, Head Start and Decoy toys; Beacon's present gave it the Lullaby); the log does not say which of them it used. The test player is a script that knows the way; it is not a child, and this says only that every level can be walked and finished in the real world, not how hard it is.

### The map and every place for a present: `map` - 6 passed, 0 failed

A rule test with no characters, in two parts. Kind: Automated (simulation). Run A's result, 4 passed and 2 failed, and the five presents that were moved for it are under "What failed on the way".

**The plans.** It prints each territory's plan as the route-finder sees it, and fails if a gap, a crawl-through or a sledge run has something standing in it. Nothing was blocked in any of the nine: "plans: no gap, crawl-through or sledge run has something standing in it".

| Territory | Ground, square studs | Against candidate 1 | Depth, studs | Hiding places | Walls | Gaps | Landmarks |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1 Comet | 49,425 | 2.72 times | 288 | 8 | 35 | 18 | 4 |
| 2 Cupid | 56,859 | 2.74 times | 314 | 7 | 41 | 13 | 3 |
| 3 Prancer | 60,760 | new | 327 | 7 | 44 | 19 | 3 |
| 4 Donner | 64,784 | 2.76 times | 340 | 7 | 23 | 9 | 3 |
| 5 Vixen | 71,216 | 2.81 times | 360 | 10 | 34 | 16 | 3 |
| 6 Dasher | 75,891 | 2.83 times | 374 | 6 | 30 | 14 | 3 |
| 7 Blitzen | 80,012 | 2.83 times | 386 | 6 | 28 | 15 | 4 |
| 8 Dancer | 84,238 | 2.88 times | 398 | 8 | 36 | 17 | 4 |
| 9 Beacon | 89,300 | new | 412 | 8 | 37 | 17 | 6 |

The nine add up to 632,485 square studs; candidate 3's seven added up to 643,076. Each of the seven territories that candidate 3 had now has three quarters of the ground it had then (Comet's 49,425 where it was 65,954; Dancer's 84,238 where it was 112,228), with the same depth: that is the narrower wedge. The owner approved the size before it was narrowed.

Every territory has 40 places for presents (16 green, 14 red, 10 gold) and two sledge runs. The same printout gives the walking distance to every place from the way in and from the reindeer's bed. The nearest place to the way in is 82 studs' walk away in Comet's territory, 103 in Cupid's, 148 in Prancer's, 144 in Donner's, 175 in Vixen's, 183 in Dasher's, 97 in Blitzen's, 111 in Dancer's and 185 in Beacon's. The furthest is 301 studs in Comet's, 464 in Dancer's and 431 in Beacon's; the longest walk of all is 450 studs, in Donner's. In every territory four of the gold places are 7 to 13 studs' walk from the reindeer's bed.

**The places.** Pretend players with no toys take every one of the 360 places six times each (three goes for a beginner and three for a practised player) and run for the safe line. A place nobody gets home from is tried twelve more times, and then by pretend players with toys. The check fails if any present can be taken with no chase, if a green present on any level (Beacon's included) cannot be brought home with no toys, if any place stays out of reach even with toys, or if more than one in twenty of the red and gold places on the eight levels before the boss is out of reach without toys. Beacon's red and gold places are counted by themselves.

| Territory | Green: home, of 96 goes | Red: of 84 | Gold: of 60 | Seconds on the run, average: green / red / gold | Studs run: green / red / gold | What caught the others, mostly |
| --- | --- | --- | --- | --- | --- | --- |
| 1 Comet | 95 | 83 | 59 | 10.4 / 20.1 / 18.8 | 116 / 202 / 202 | the plain chase (three catches in all) |
| 2 Cupid | 90 | 75 | 52 | 12.8 / 27.5 / 25.4 | 142 / 255 / 253 | leaps |
| 3 Prancer | 75 | 65 | 55 | 14.5 / 24.2 / 24.9 | 166 / 253 / 252 | leaps |
| 4 Donner | 81 | 65 | 47 | 15.1 / 28.2 / 28.4 | 171 / 256 / 275 | charges |
| 5 Vixen | 57 | 48 | 25 | 24.4 / 33.2 / 34.1 | 211 / 305 / 316 | leaps |
| 6 Dasher | 63 | 33 | 29 | 18.4 / 23.9 / 24.5 | 213 / 267 / 287 | charges |
| 7 Blitzen | 74 | 24 | 25 | 10.7 / 21.1 / 17.1 | 123 / 242 / 201 | charges |
| 8 Dancer | 48 | 29 | 20 | 13.7 / 20.5 / 24.6 | 159 / 238 / 281 | charges and leaps |
| 9 Beacon | 70 | 24 | 13 | 19.3 / 30.1 / 29.5 | 211 / 319 / 311 | green: charges; red: the plain chase; gold: the plain chase and charges |

The seconds and studs are averages over the goes that got home. The shortest run home was 6.8 seconds (a green present of Comet's) and the longest 47.0 (a gold one of Donner's).

On Beacon's level the log counts what caught the runners who did not get home. Green: 23 by the charge, 3 by the plain chase. Red: 41 by the plain chase, 15 by the charge, 4 while his light was warning. Gold: 24 by the plain chase, 22 by the charge, 1 while his light was sweeping. So from his far presents it is mostly the long run with him behind that catches a runner with no toys, and from his near ones it is the charge.

The pursuit on the goes that got home:

| Territory | Reindeer after the runner, share of the run: green / red / gold | Charges or leaps begun per run | Longest stretch of plain running, average seconds |
| --- | --- | --- | --- |
| 1 Comet | 85% / 68% / 77% | 0.0 / 0.0 / 0.0 | 2.2 / 7.2 / 5.5 |
| 2 Cupid | 92% / 54% / 57% | 0.4 / 0.7 / 0.7 | 1.6 / 12.7 / 11.4 |
| 3 Prancer | 93% / 71% / 65% | 0.7 / 0.8 / 0.8 | 1.1 / 8.7 / 10.1 |
| 4 Donner | 93% / 59% / 69% | 0.5 / 0.5 / 0.8 | 8.2 / 16.5 / 15.5 |
| 5 Vixen | 70% / 74% / 75% | 1.2 / 1.7 / 2.2 | 7.5 / 7.6 / 8.1 |
| 6 Dasher | 96% / 90% / 96% | 0.7 / 1.3 / 1.4 | 12.0 / 12.5 / 11.6 |
| 7 Blitzen | 94% / 96% / 96% | 2.1 / 4.0 / 3.4 | 2.2 / 3.5 / 2.9 |
| 8 Dancer | 95% / 88% / 92% | 1.6 / 1.2 / 2.5 | 1.2 / 6.0 / 5.8 |
| 9 Beacon | 87% / 90% / 89% | 1.7 / 1.9 / 2.0 | 3.3 / 6.1 / 3.9 |

On the 235 runs home of thirty seconds and more, the reindeer was after the runner for 61% of the run and began 1.3 charges or leaps; the longest stretch of plain running was 14.8 seconds on average; the runner passed 2.0 hiding places, used 3.8 crawl-throughs and spent 3.4 seconds on a sledge run.

What the check found:

- **No trivial place.** "placement: there is a chase from every present - at none of the 360 places does the reindeer stay away".
- **Every green present can be brought home with no toys, on every level, Beacon's included.** "placement: every green present, on every level, can be brought home with no toys at all". No green place is among the places that nobody got home from in the first six goes. The fewest green goes home are Dancer's, 48 of 96; Beacon's are 70 of 96.
- **Six red and gold places on the eight levels before the boss need toys.** Nobody brought them home with no toys in 18 goes: Vixen's gold present 33, Dasher's red 30 and gold 38, Blitzen's red 18 and 24 and gold 35. That is one on Vixen's level, two on Dasher's, three on Blitzen's and none on the other five. The check allows it: "placement: no more than 9 of the 192 red and gold places before the boss (one in twenty) are out of reach without toys (6: nobody got home from them in eighteen goes)". Two more, both Dancer's (red 26 and gold 35), came home in 2 of 18 goes.
- **Those six come home with toys, some of them only just.** Goes home out of 6 with a typical bag (Zoom 1, Dash 1, Decoy 1, Swift 2), with three Epic toys (Zoom 3, Decoy 2, Lucky Shield, with Swift 1 and Dash 1) and with the Mythic toy alone (Lullaby): Vixen's gold 33: 1, 2 and 1. Dasher's red 30: 4, 3 and 2. Dasher's gold 38: 2, 0 and 1. Blitzen's red 18: 4, 1 and 5. Blitzen's red 24: 6, 6 and 5. Blitzen's gold 35: 4, 5 and 5.
- **Beacon is counted by himself.** "placement: Beacon is the boss - 11 of his 24 red and gold places are out of reach without toys, and every one of them comes home with toys". The eleven are five of his fourteen red places and six of his ten gold ones. Two more red places came home in 2 and in 6 of 18 goes. "Comes home with toys" means with at least one of the three bags, not with each:

| Beacon's place | No toys: home, of 18 | Typical bag, of 6 | Three Epic toys, of 6 | Mythic toy alone, of 6 |
| --- | --- | --- | --- | --- |
| red 17 | 0 | 2 | 1 | 2 |
| red 18 | 0 | 4 | 4 | 4 |
| red 20 | 2 | 1 | 0 | 1 |
| red 21 | 6 | 5 | 3 | 0 |
| red 22 | 0 | 0 | 0 | 6 |
| red 23 | 0 | 6 | 5 | 2 |
| red 24 | 0 | 4 | 6 | 3 |
| gold 32 | 0 | 2 | 1 | 6 |
| gold 34 | 0 | 2 | 2 | 6 |
| gold 36 | 0 | 6 | 6 | 2 |
| gold 37 | 0 | 6 | 5 | 1 |
| gold 38 | 0 | 3 | 3 | 0 |
| gold 40 | 0 | 6 | 5 | 2 |

  His red present 22 came home in none of twelve goes with the typical bag or the three Epic toys, and in all six with the Lullaby.

- **No place is out of reach altogether.** "placement: no present is out of reach altogether - every place nobody got home from with no toys comes home for a pretend player who has toys and uses them".

**Beacon's green presents against his red ones.** The owner asked why his red presents had measured easier than his green ones. In this run they do not: with no toys his green presents come home in 70 of 96 goes (73%), his red in 24 of 84 (29%) and his gold in 13 of 60 (22%). Two things were changed to get there. The first search of a chase was moved from three seconds to four and a half (GAME-DESIGN.md, "Beacon, the final boss"). Then, after run A, three of his green places were moved: in run A, with the first search already at four and a half seconds, his green presents came home in 52 of 96 goes, one place not at all and two in 2 of 18 goes, with red at 24 of 84 and gold at 13 of 60 as now. The logs of the measurements made before the first search was moved are not among the final logs, so the earlier figures are not given here.

**Against candidate 3**, whose table is in this file at tag `v1.0.0-rc3`. Home with no toys, of 96 green, 84 red and 60 gold goes:

| Territory | Candidate 3: green / red / gold | Candidate 4: green / red / gold |
| --- | --- | --- |
| Comet | 96 / 82 / 56 | 95 / 83 / 59 |
| Cupid | 93 / 76 / 54 | 90 / 75 / 52 |
| Prancer | new | 75 / 65 / 55 |
| Donner | 85 / 68 / 56 | 81 / 65 / 47 |
| Vixen | 63 / 48 / 33 | 57 / 48 / 25 |
| The cave (Nova's level 5 then, Dasher's level 6 now) | 54 / 65 / 35 | 63 / 33 / 29 |
| Blitzen (level 6 then, level 7 now) | 65 / 59 / 21 | 74 / 24 / 25 |
| Dancer | 48 / 32 / 18 | 48 / 29 / 20 |
| Beacon | new | 70 / 24 / 13 |

- **On Dasher's and Blitzen's levels the red presents come home about half as often as in candidate 3**: 33 of 84 where it was 65 in the cave, and 24 of 84 where it was 59 on Blitzen's level. Those are the two reindeer that now charge more often. **Gold is about the same** (29 of 60 from 35, and 25 from 21). **Green is a little easier** (63 of 96 from 54, and 74 from 65).
- Donner's gold (47 from 56) and Vixen's gold (25 from 33) and green (57 from 63) are lower than in candidate 3. Neither reindeer was changed; their territories are narrower and their presents were laid out again.
- **Beacon is the hardest level for gold presents** (13 of 60; Dancer's 20 is next). **On red he is level with Blitzen** (24 of 84 each; Dancer 29). **On green he is not the hardest**: Dancer (48), Vixen (57) and Dasher (63) bring fewer green presents home than Beacon (70).

How far to trust it:

- **The same layout gives the same figures.** Comet's, Cupid's, Prancer's, Donner's, Vixen's and Blitzen's figures are identical in run A and run B, to the last digit. Dasher's red and gold and Beacon's red and gold are too; their green changed because green presents were moved.
- **Dancer's figures are not identical in the two runs, although nothing on Dancer's level was changed between them**: green 55 of 96 in run A and 48 in run B, red 30 and 29, gold 20 both times. The same pretend player takes the levels one after another in one go, so what happens on Dasher's level, where presents were moved, comes before Dancer's. That is the likely reason; it was not run down. Read Dancer's green as "about half", not as 48.
- **What varies most is which goes get home, not how many.** A place that comes home one time in five shows nothing in six goes a quarter of the time. That is why a place nobody gets home from is tried twelve more times before it is counted as out of reach, and the twelve can come out differently: Blitzen's gold present 35 came home in 2 of 18 goes in run A and in none of 18 in run B.

What it does not say: whether a run home of half a minute with a reindeer behind is exciting or only long, or whether a child sees Beacon's light coming. The pretend runner knows the way and does not tire.

## 2. Automated: rule tests - 134 passed, 0 failed

The whole set, in run B. The tests themselves took 77 seconds, the difficulty tables 843 seconds and the AI racer tables 487 seconds. Run A: 134 passed, 0 failed.

**Race rules (84).**

- **Starting:** two players start side by side on the start line, with a workshop each and equal stats; a late joiner joins the running race at once at level one; a racer who drops out and comes back carries on where they were, and no penalty is dodged; with more players than places, whoever sat out goes first next time.
- **Headquarters (5):** nobody races until somebody is ready, and one person alone starts within seconds; a public server does not wait for everybody, and whoever is not ready stays behind and can join later; somebody ready who leaves stops the countdown; the first three stand on the podium, then everybody is back in the lobby and nothing carries over; no way through the village crosses the winners' podium, and racers and AI racers go round its board.
- **Presents:** taking one wakes the reindeer after the head start; competing grabs cannot duplicate one; twenty are out per territory, a new one appears after one is opened, and the mix differs every race and server; grab distance and territory are checked.
- **Opening:** a safe present opens where its owner stands in the safe zone, only theirs, only there, only once; a carried present that is not yet safe cannot be opened; a safe present opens by itself after a while, in the safe zone only, for somebody who has not found the button.
- **Catches, lives and time-out:** a catch removes the present and exactly one life and pops the racer back to the village edge; reaching the village secures the present and stops catches, and reindeer never enter the village; the third catch gives a ten-second time-out, then three lives, progress kept; resetting while carrying counts as a catch, cannot shorten a time-out, and a secured present survives it; disconnecting returns the present.
- **Movement:** teleporting to the village is rejected and penalised; teleporting with nothing in hand costs no heart, but the racer is put back; leaving the territory with a present is a catch; normal running, a Zoom and a lag spike do not trip the check; running faster than your legs allow is noticed within seconds; a connection that delivers steps in lumps, freezes for a couple of seconds, or follows a boost that has just ended is not punished; one long step of the server is not held against the players; jumping to a present and pressing in the same instant gains nothing; a position that is not a number is never accepted; a client that will not go where the game puts it gets a new character.
- **Toys and powers:** thirty or more toys, every rarity filled, chances adding up, a picture and a model for each; red and gold presents are luckier; toys not yet found come first, per player; a toy that cannot make anything stronger gives back a heart; Swift and Head Start are capped and Trail Boots only help when not carrying; Zoom and Dash, Decoy, Snow Flurry, the Lucky Shield and Lullaby do what they say and no more; two sparks per present whatever toys you hold; later reindeer shake magic off sooner; the Lucky Shield never holds more than one charge and no toy is a bundle of everything; the first toy of a race has a button to press (Zoom or Dash) whatever the luck, for everybody alike.
- **The reindeer:** it catches a carrier who stands still, then walks home and sleeps; it chases the nearest carrier and ignores players without presents; every reindeer finds its way round walls and never walks through anything; climbing onto scenery with a present is no escape, on any level; Cupid's pounce, Donner's charge and Blitzen's two charges are announced and can be dodged; hiding places work, a keen nose finds you sooner, and ducking in right in front of the reindeer does not work.
- **Beacon (4), new in candidate 4.** As the log names them:
  - "Beacon: Starlight Search is announced, sweeps slowly, and finds a carrier in the open - the Star Mark costs nothing by itself"
  - "Beacon: stepping out of the lane dodges the Northern Lights Charge; the mark stops hiding places working and fades by itself"
  - "Beacon: the light does not see through rock or into a hiding place; a decoy draws it; a Lullaby puts it out; crevasses cast no shadow"
  - "Beacon: he searches with his light when he has lost everybody, and it is the last level - finishing it wins"
- **The world:** one territory per level all the way round the village, workshops inside it, nothing overlapping; every present, hiding place and den can be reached, by players and by the reindeer; 40 places for presents with 20 out, every one of them in the reindeer's part; deep snow slows players and smooth ice speeds them up. (The first of these is still named "world: seven regions all the way round the village, workshops inside it, nothing overlapping" in the log. It counts one territory for each level in `Config.LEVELS`, which is nine.)
- **Whole races and endings:** four pretend players race a full game against the real reindeer with every rule checked on every step; the first to finish the last level wins exactly once and the rematch resets everything; a race is still a race for the winner when the last opponent leaves; solo practice is not a win; the time limit ends a race with no winner; an abandoned race restarts after a warning, and a power button counts as playing where shuffling on the spot does not.

**AI racers (22).**

- **Filling the race:** one person races five, each in a workshop of its own, all marked AI; three people get three, six people get none, and with the switch off nobody gets any; a smaller target gives a smaller race.
- **At headquarters:** they wait on the start line, the first place is kept for a person, and one person races five of them within seconds; somebody who is not ready keeps no place, and pressing Ready during the race takes an AI racer's.
- **The same rules:** the rules treat an AI racer exactly like a person (grab, wake, catch, hearts, time-out); its present opens only once it is safe and only in the safe zone, one level per present, and a toy with its powers; the reindeer chases whoever is nearer, person or AI.
- **People first:** a person who arrives during a race takes the place of the AI racer furthest behind, and the race goes on; of two that are level, the one with empty hands makes way; a racer who dropped out comes back to their own place and their own progress; with six people racing, one leaves, an AI racer fills in, and a seventh person would take its place.
- **No life of their own:** when the last person leaves they go too, and the next visitor gets a fresh game; they do not keep an abandoned race going.
- **Counting:** a person can win, it counts as a race and a win, and nothing is counted for the AI racers; with `RIVAL_RACES_COUNT` off, a race against them alone is not counted.
- **Rematch:** everybody starts level again, with the same number of racers.
- **Fairness:** five different characters, three difficulties, and never an advantage.
- **Looks, new in candidate 4:** "AI racers: five outfits and five colours of their own, far enough apart to tell at a glance".
- **Whole races:** a race among them with the real reindeer ends with one of them winning; in it they were caught, lost hearts, used toys and never broke the movement rules; three pretend people and three AI racers race to the end with every rule checked on every step.

**Saving and trophies (24), against a pretend data store.** Off by default and never on in an unpublished place; saves add to what the store holds; failed, overlapping and late saves lose nothing and count nothing twice; a store that never answers cannot hold a closing server open; accounts without a real id are never stored; layout versions and migrations run in order, each once, and a record from a newer version is never written; trophies are earned from the server's own counts, each once, and give nothing.

**Test controls (4).** The automated-test controls switch on only in Studio, only in an unpublished file, only when the test tool asked.

### Difficulty tables (same run)

Kind: Automated (simulation). Pretend runners take every place for a present in every territory once and try to get home. "Beginner" reacts to a warning after 0.6 seconds and hesitates 0.7 seconds after grabbing; "practised" 0.3 and 0.3. The figures are how many came home, of 16 green, 14 red and 10 gold places, one go per place. One go per place is a noisy measure: a difference of a few presents means nothing.

**Beginner**

| Level | No toys: green | red | gold | Typical bag: green | red | gold | Luckiest bag: green | red | gold | Mythic only: green | red | gold |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 Comet | 16 | 13 | 10 | 16 | 14 | 10 | 16 | 14 | 10 | 16 | 14 | 10 |
| 2 Cupid | 15 | 14 | 8 | 16 | 14 | 10 | 16 | 14 | 10 | 16 | 14 | 10 |
| 3 Prancer | 11 | 9 | 8 | 16 | 14 | 10 | 16 | 14 | 10 | 16 | 14 | 10 |
| 4 Donner | 14 | 10 | 7 | 16 | 13 | 10 | 16 | 13 | 10 | 16 | 14 | 10 |
| 5 Vixen | 4 | 2 | 3 | 10 | 6 | 5 | 11 | 9 | 7 | 10 | 5 | 3 |
| 6 Dasher | 9 | 9 | 7 | 16 | 8 | 7 | 16 | 13 | 9 | 13 | 12 | 8 |
| 7 Blitzen | 13 | 6 | 6 | 15 | 14 | 10 | 16 | 11 | 8 | 15 | 10 | 7 |
| 8 Dancer | 7 | 3 | 2 | 10 | 7 | 3 | 10 | 8 | 3 | 10 | 5 | 0 |
| 9 Beacon | 13 | 6 | 2 | 14 | 11 | 7 | 15 | 11 | 9 | 12 | 9 | 6 |

**Practised**

| Level | No toys: green | red | gold | Typical bag: green | red | gold | Luckiest bag: green | red | gold | Mythic only: green | red | gold |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 Comet | 16 | 14 | 10 | 16 | 14 | 10 | 16 | 14 | 10 | 16 | 14 | 10 |
| 2 Cupid | 14 | 10 | 7 | 16 | 14 | 10 | 16 | 14 | 10 | 16 | 14 | 10 |
| 3 Prancer | 10 | 10 | 10 | 16 | 14 | 10 | 16 | 14 | 10 | 16 | 14 | 10 |
| 4 Donner | 13 | 10 | 7 | 16 | 12 | 10 | 16 | 13 | 10 | 16 | 14 | 10 |
| 5 Vixen | 6 | 5 | 1 | 12 | 8 | 8 | 9 | 12 | 8 | 9 | 8 | 3 |
| 6 Dasher | 11 | 6 | 3 | 16 | 11 | 7 | 16 | 13 | 10 | 15 | 11 | 5 |
| 7 Blitzen | 11 | 6 | 4 | 13 | 10 | 8 | 14 | 11 | 9 | 16 | 10 | 4 |
| 8 Dancer | 4 | 3 | 1 | 9 | 5 | 1 | 12 | 6 | 6 | 7 | 4 | 1 |
| 9 Beacon | 12 | 5 | 5 | 15 | 8 | 9 | 15 | 9 | 10 | 15 | 4 | 7 |

Typical bag: Zoom 1, Dash 1, Decoy 1, Swift 2. Luckiest bag: Zoom 3, Dash 3, Decoy 3, Snow Flurry 3, Lucky Shield, Swift 4 and the Sleigh Bell's extra spark. Mythic only: Santa's Magic Sack (Lullaby) and nothing else. A fifth table, no toys but using hiding places, differs from the no-toys table by at most two presents in any cell.

What this says:

- **Every level can be finished with no toy powers, and none needs a rare toy.** With no toys, green presents come home on every level for both pretend players: all 16 on Comet, and at the fewest 4 of 16 (the beginner on Vixen, the practised player on Dancer). On Beacon's level it is 13 and 12 of 16. The place-by-place check in section 1 is the stronger evidence: with six goes a place, every green present on every level, Beacon's included, came home at least once, and the `map` check fails if one does not. Any present completes a level. A catch costs a heart, not the level.
- **Comet is the gentle start**: 39 and 40 of the 40 places come home with no toys.
- **With no toys the hard levels bring home well under half.** Vixen: 9 of 40 for the beginner and 12 for the practised player. Dancer: 12 and 8. Beacon: 21 and 22 of 40, most of them green. Dasher and Blitzen: 25 and 25 for the beginner, 20 and 21 for the practised player.
- **Toys make Comet, Cupid, Prancer and Donner easy.** With the typical bag either player brings home 38 to 40 of 40 on each.
- **Vixen and Dancer stay a gamble whatever the bag.** With the luckiest bag the beginner brings home 27 of 40 on Vixen and 21 on Dancer; the practised player 29 and 24. With the typical bag: 21 and 20 for the beginner, 28 and 15 for the practised player. With the Mythic toy alone, Dancer gives 15 and 12 of 40.
- **Beacon with toys is not automatic.** With the typical bag both pretend players bring home 32 of his 40: 14 and 15 of 16 green, 11 and 8 of 14 red, 7 and 9 of 10 gold. With the luckiest bag: 35 and 34. With the Mythic toy alone: 27 and 26. With the typical and the luckiest bag the log names his charge as what catches a runner most often; with the Mythic toy alone, the plain chase and the charge about equally.
- **On Dasher's and Blitzen's levels toys still bring most presents home, and one cell is as high as in candidate 3. This stays an open question for the playtest.** Candidate 3's tables had 39 and 38 of 40 on the cave level and 38 and 34 on Blitzen's with the typical bag, which was nearer to automatic than was meant. Candidate 4 shortened toy magic on those levels and made the two reindeer charge more often. Now, with the typical bag: Dasher 31 of 40 for the beginner and 34 for the practised player; Blitzen 39 for the beginner and 31 for the practised player. With the luckiest bag: Dasher 38 and 39 (candidate 3: 40 and 39), Blitzen 35 and 34 (candidate 3: 35 and 37). So the cave level came down with the typical bag, Blitzen's came down for one pretend player and not for the other, and the luckiest bag brings home about what it did. One go a place is a noisy measure, and a pretend runner uses its buttons perfectly where a child will not, so no further number was changed for it. It is listed for the owner in RELEASE-CHECKLIST.md, section 9.
- **Still to watch with people:** once a runner has any button power, the gold present comes home nearly every time on Comet, Cupid, Prancer and Donner with the typical bag (10 of 10 for either player on each), although it is meant to be the riskiest. On Blitzen's level it is 10 of 10 for the beginner. On Vixen's it is 5 and 8 of 10, on Dancer's 3 and 1.
- **The two no-toys measures do not agree everywhere, and the place-by-place table of section 1 is the better one.** Both use the same code. This table takes one go at each place for each of the two pretend players: for the green presents of a level, 32 goes between them. The table in section 1 takes three goes for each, one of them a little quicker and one a little slower: 96 goes. So this table is the noisier of the two. They differ most on Vixen: 10 of 32 green goes came home here and 57 of 96 there. On Dancer it is 11 of 32 here and 48 of 96 there; on Beacon 25 of 32 here and 70 of 96 there. Where the two disagree, the table in section 1 is the better measure.
- **These tables changed a little between run A and run B on three levels**, Dasher's, Dancer's and Beacon's, by one or two presents in a cell, and by three in one (the practised player's gold on Dancer with the typical bag: 4 in run A and 1 in run B). Presents were moved on Dasher's and Beacon's levels between the runs; nothing was changed on Dancer's (see the note under the map table). The other six levels are identical in the two runs.

What it does not say: how a child plays. The pretend runner knows the way home, never panics and never gets lost.

### How fast the AI racers are, and how long a race of nine levels lasts (same run)

Kind: Automated (simulation). Whole races played by the rule engine with the real reindeer rules and a fake clock. These are simulations, not sessions: no real characters and no person. Every race here runs under the game's own settings: the 50-minute time limit, and Gentle AI racers that wait up to two and a half minutes for a person they lead.

**The five AI racers with one person who never moves** (two races per difficulty; levels done / times caught):

| Difficulty | Race lasted | Winner | The five at the end |
| --- | --- | --- | --- |
| Gentle | 24:33 | Snowball | Snowball 9/5, Peppermint 7/8, Frost 7/5, Blizzard 6/19, Jingle 4/17 |
| Gentle | 26:10 | Frost | Frost 9/3, Blizzard 8/11, Snowball 8/9, Peppermint 4/22, Jingle 3/25 |
| Normal | 9:36 | Blizzard | Blizzard 9/3, Snowball 8/5, Peppermint 7/2, Frost 7/1, Jingle 5/3 |
| Normal | 9:06 | Snowball | Snowball 9/1, Blizzard 7/3, Peppermint 6/1, Jingle 5/4, Frost 5/4 |
| Tough | 3:53 | Snowball | Snowball 9/0, Frost 5/2, Blizzard 5/1, Peppermint 4/3, Jingle 4/2 |
| Tough | 4:38 | Snowball | Snowball 9/1, Blizzard 6/3, Peppermint 5/3, Frost 5/3, Jingle 4/3 |

The log counts two "stuck" in the six races, one in the first Gentle race and one in the second Normal race.

**One pretend person against the five** (three races per difficulty; a race ends when the first racer finishes level nine). The pretend people differ in walking pace, reaction time, how long they hesitate and how often they stop to look about. The slow one walks at 72% of the pace the rules allow and uses no powers. The **young player is new in candidate 4**: 80% of the pace, nearly as slow to react as the slow one (0.8 seconds against 0.9) and nearly as long to hesitate (1.2 seconds against 1.5), and it presses its toys' buttons. The steady one walks at 85% and the quick one at 97%, and both use their powers. None of them ever gets lost, so a real child may be slower than any of them.

| Pretend person | Alone, all nine levels | Against Gentle | Against Normal | Against Tough |
| --- | --- | --- | --- | --- |
| Slow | **not finished**: the run was stopped at 49:55, five seconds short of the 50-minute limit, caught 80 times (below) | won 0 of 3 (places 6, 4 and 6, with 1, 4 and 2 levels done when an AI racer finished; races of 24:49, 19:08 and 20:57; caught 39, 20 and 30 times) | won 0 of 3 (places 5, 6 and 5; 2, 1 and 4 levels; races of 8:15, 11:19 and 7:34) | won 0 of 3 (place 6 each time; 1, 2 and 1 levels) |
| Young | 8:27, caught twice | won 2 of 3 (second once, with 8 levels done when an AI racer finished after 7:29; the two it won took 7:19 and 9:33, and the best AI racer had done 6 and 8 levels) | won 2 of 3 (second once, with 8 levels done; the two it won took 7:35 and 6:42, and the best AI racer had done 8 both times) | won 0 of 3 (places 5, 5 and 6; 4 levels each time) |
| Steady | 6:21, caught twice | won 3 of 3 (6:18, 5:49 and 5:51; the best AI racer had done 5, 6 and 4 levels) | won 3 of 3 (6:23, 5:43 and 5:04; the best AI racer had done 7, 7 and 5) | won 0 of 3 (place 4 each time; 5, 4 and 4 levels) |
| Quick | 3:57, not caught | won 3 of 3 (3:53, 3:51 and 4:03; the best AI racer had done 3, 3 and 4) | won 3 of 3 (3:47, 3:59 and 4:37; the best AI racer had done 5, 6 and 6) | won 3 of 3 (3:55, 4:01 and 3:59; the best AI racer had done 6, 8 and 7) |

**The slow pretend person alone did not finish nine levels inside the time limit.** The log line reads "slow player alone, all nine levels: 49:55, caught 80 times". The simulation stops a run five seconds before the race's time limit (`src/server/Tests/RivalsSpec.luau`), and 49:55 is exactly that moment, so the figure is where the run was stopped and not a finishing time. The line does not say how many levels had been done. Candidate 3's file gave "24 minutes 55 seconds" for the same pretend person over seven levels; the limit was 25 minutes then, so that figure was the same stop and that run was not a finish either.

What this says:

- **Gentle and a younger child: it depends on which pretend player the child is like.** The young pretend person won two of three races against Gentle and was second in the third, with eight of nine levels done. Alone it finishes the nine levels in 8 minutes 27 seconds and is caught twice. The slow pretend person won none: sixth, fourth and sixth, with one, four and two levels done when an AI racer finished, after 19 to 25 minutes and 20 to 39 catches. Alone it did not finish in 50 minutes. So for a child like the young pretend person, who dithers but presses the buttons, Gentle gives a fair chance of winning in these simulations. For a child as slow and careful as the slow pretend person, who uses no toy, Gentle is not gentle enough to win. For that one the hard part is the reindeer and not the AI racers: alone, with no AI racer in the race at all, it is caught 80 times and does not finish.
- **Three races a cell is few.** In run A, before five presents were moved on two levels, the young pretend person won three of three against Gentle and one of three against Normal. In run B it is two and two.
- **The steady pretend person beat Gentle and Normal every time; Tough beat it every time. The quick one beat all three every time.**
- **Snowball won four of the six races among the AI racers**, Frost one (the second Gentle race) and Blizzard one (the first Normal race). Jingle was caught 17 and 25 times in the two Gentle races and finished four levels and three.
- **How long a race of nine levels lasts, against the 50-minute limit:**
  - *A person alone* (simulation): 3:57 for the quick pretend person, 6:21 for the steady one, 8:27 for the young one. The slow one was not finished at 49:55.
  - *A person who wins against AI racers* (simulation): 3:47 to 9:33, on any difficulty.
  - *A Gentle race that an AI racer wins* (simulation): 24:33 and 26:10 with a person who never moves; 19:08, 20:57 and 24:49 with the slow pretend person in it. That is about half of the limit. The one race the young pretend person lost was over in 7:29: a Gentle AI racer waits only while it is ahead of every person.
  - *A Normal race that an AI racer wins* (simulation): 9:06 and 9:36 with a person who never moves; 7:34 to 11:19 with the slow pretend person; 7:00 in the one race the young pretend person lost. *Tough*: 3:53 and 4:38, and 3:57 to 5:11 with a pretend person in it.
  - *Real sessions*: the two-client `play` race took 4:08. The Gentle race of `rivals1` took 15:25 in run B and 13:01 in run A, with the test's cap of 40 seconds on how long an AI racer may look at a toy; the game's setting is 150, so that session does not show how long a Gentle race lasts in the game. The simulations above do.
  - No simulated or real race that somebody won came near 50 minutes; the longest took 26:10. The only run that reached the limit is the slow pretend person alone. Whether 20 to 25 minutes is a good length for a race a child loses to an AI racer is for the owner to judge.
- **Stuck twice in six races** among the AI racers; in the real `rivals1` session none was ever stuck.

Why Gentle is still the default: on Gentle an AI racer that is ahead of the best person takes a much longer look at each new toy, never more than two and a half minutes in all (GAME-DESIGN.md, "Patience"), so a person who keeps going can catch up. These tables say that this is enough for the young and the steady pretend players and not for the slow one, who is held back by being caught. Whether a real six-year-old is like the slow pretend person or the young one is not known: **the difficulty needs a person to judge it**. It is one word in `Config.luau`, and the finer levers are the `RIVAL_...` settings there (RELEASE-CHECKLIST.md, section 9).

## 3. Simulator: screen layout

The `hud` suite walks one client through the screen states and checks in each that nothing of ours overlaps or is off the screen and that text is readable. The screen was rebuilt for candidate 4, so the list is longer. There are 6 states at headquarters (headquarters, the same with Roblox's chat open, How to play, Toy Book, Controls, Settings) and 27 in a race: racing; chat open; the long message; a warning with a message and resting buttons; chased, with the warning that names the reindeer; the last reindeer's searchlight warning and its mark; the searchlight sweeping; the four looks of a magic button, with the spark tokens; carrying a present while the reindeer wakes; a safe present with the OPEN PRESENT button; the same with a long message; a safe present back outside the green line; the toy card; the card of the first toy of a race; the Mythic toy's card; a card with two gifts; the card with the longest explanation; a toy card and a long message; after the toy card, the next reindeer announced and the message that waited; time-out; Help; Toy Book; the welcome card; Controls; Settings; results; results when time ran out. Then 2 more with the row of level numbers laid out for nine. It also checks the READY TO RACE button with its three helpers, the tick and the countdown after it is pressed, and the big 3-2-1.

In each state the test also holds the screen to these (from its own description): the magic buttons are big enough for a thumb on a phone, the seconds of a resting button are never on its key cap, and the four states (ready, working, resting, cannot be used now) each have a look of their own; every chip of the AUTO strip is tall enough to read; the spark tokens are there exactly while a present is carried; the time-out dimming is over the whole screen, edge to edge; with the results card nothing else of ours is on the screen, and RACE AGAIN is on it.

It runs with four people and two AI racers, so the race table has its full six rows, and the screen shows a button for each of the five button powers and the AUTO strip.

**Automated (`hud`):** 51 passed, 0 failed in run B. Four real clients and two AI racers; six rows in the table, two marked AI. On the real PC window (1096 × 663) and on eleven modelled screens from 640 × 360 to 1920 × 1080, in all 6 headquarters states, all 27 race states and both states with nine level numbers nothing of ours overlaps or is off the screen. The countdown after READY was checked on all 12 screen sizes. The smallest text is 11.2 pixels tall, on the 705 × 338 phone, and 11.4 on the other modelled phones; on the PC window it is 16.6. The smallest magic button is 50 pixels across on the 705 × 338 phone, with a picture of 25 pixels, and the lowest AUTO chip is 19 pixels tall; on the PC window they are 73, 37 and 28. Nine level numbers are 237 pixels wide under a banner of 248 on the 705 × 338 phone, each number 21 pixels across; on the PC window 349 under 366, each 31. The log gives the time-out dimming on the real screen as "1100 x 667 from -2,-60 on a 1096 x 663 screen". No script errors on the client, no errors or warnings on the server.

In run A this suite found the one fault in the game of this candidate: on the modelled iPhone 13 inside its notches a message was on the screen with the results card ("What failed on the way"). It was fixed, and run B is on the fixed code.

**Simulator (`hud --device …`):**

Run B, on the final code: all five passed.

| Simulated device (run B) | Screen | Our scale | Rows in the table | Smallest magic button | Nine level numbers | Result |
| --- | --- | --- | --- | --- | --- | --- |
| Samsung Galaxy A06 | 705 × 338 | 0.59 | 6, two of them AI racers | 49 px | 237 px under a banner of 248 | 18 passed, 0 failed |
| iPhone 13 | 749 × 388 | 0.60 | 6, two of them AI racers | 50 px | 240 px under 252 | 18 passed, 0 failed |
| iPhone 16 Pro Max | 830 × 439 | 0.60 | 6, two of them AI racers | 50 px | 240 px under 252 | 18 passed, 0 failed |
| iPad (10th generation) | 1179 × 819 | 1.08 | 6, two of them AI racers | 91 px | 431 px under 453 | 19 passed, 0 failed |
| Samsung Galaxy Tab A9 | 1339 × 798 | 1.05 | 6, two of them AI racers | 88 px | 420 px under 441 | 19 passed, 0 failed |

Every one was a touch device with Roblox's real thumbstick and jump button in place. The lowest AUTO chip was 19 pixels on the three phones and 34 on the two tablets. The two tablets have 19 checks because Roblox showed its chat window on them and the session measured it against the calculation used for the pretend screens; in run A it showed on the iPad only.

One of the five has been run on the fixed code, as the picture session of 22 December (`hud --device iphone_13 --shots --plain-avatars`): 19 passed, 0 failed. The simulated iPhone 13 reported a screen of 749 × 388 and touch controls, with Roblox's real thumbstick and jump button in place (jump button at x 654 to 724, y 298 to 368); our scale was 0.60; six rows in the table, two of them AI racers; in all 6 headquarters states, all 27 race states and both nine-level states nothing of ours overlaps or is off the screen; smallest text 11.4 pixels; smallest magic button 51 pixels across; the time-out dimming was "847 x 392 from -49,-2 on a 749 x 388 screen". Roblox gave the simulated phone no top bar in that session, so the display was checked as it appears without one.

All five in run A, before the fixes:

| Simulated device (run A) | Screen | Our scale | Rows in the table | Smallest text | Smallest magic button | Nine level numbers | Result |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Samsung Galaxy A06 | 705 × 338 | 0.59 | 6, two of them AI racers | 11.2 px | 49 px | 237 px under a banner of 248 | 18 passed, 0 failed |
| iPhone 13 | 749 × 388 | 0.60 | 6, two of them AI racers | 11.4 px | 51 px | 240 px under 252 | 18 passed, 0 failed |
| iPhone 16 Pro Max | 830 × 439 | 0.60 | 6, two of them AI racers | 11.4 px | 50 px | 240 px under 252 | 18 passed, 0 failed |
| iPad (10th generation) | 1179 × 819 | 1.08 | 6, two of them AI racers | 20.5 px | 90 px | 431 px under 453 | 19 passed, 0 failed |
| Samsung Galaxy Tab A9 | 1339 × 798 | 1.05 | 6, two of them AI racers | 19.9 px | 88 px | 420 px under 441 | 18 passed, 0 failed |

Each run is a real four-client session with the clients inside Studio's Device Simulator, confirmed to be touch devices, with Roblox's real thumbstick and jump button in place (on the Galaxy A06: jump button at x 610 to 680, y 190 to 260). The log gives the time-out dimming on each simulated screen (on the Galaxy A06: "803 x 363 from -49,-60 on a 705 x 338 screen"), and the check that it covers the whole screen passed on each. The run with 19 checks also measured Roblox's chat window against the calculation used for the modelled screens; the others did not report one. The fault that `hud` found in run A on a modelled screen did not show in these five runs; they ran before it was fixed.

What the simulator cannot tell: whether the buttons are comfortable for a child's thumb, whether 11-pixel text, a 50-pixel button and a 19-pixel AUTO chip are readable and pressable on a real 6-inch screen, how fast a real phone draws the world, and anything about real touch (the simulator's "touch" is a mouse).

## 4. Performance and mobile readiness

**Measured (Automated, this PC, Studio).** Run B unless the line says run A.

| | Candidate 4 | Candidate 3 |
| --- | --- | --- |
| Racing ground | 632,485 square studs, the nine territories of the map table added up | 643,076 in seven |
| The world reaches | 512 studs from the tree | 498 |
| Parts in the world | 14,194 | 12,297 |
| Of which cast a shadow | 7,338 | 6,662 |
| Lights | 529 | 425 |
| Particle emitters | 222, none running all the time | 176 |
| Signs and floating labels | 146 | 113 |
| Objects in the server's world | run A: 17,658 with people only, 17,980 with four AI racers | 15,094 and 15,374 |
| Starting the server | one update of 2.3 seconds, one second into the session, in `play`; run A: 1.9 seconds at the same moment in the tight-streaming `play`. This is when the world is built | 1.8 and 2.0 seconds |
| Server, one client (`slice`, `powers`, `boss`) | 58 to 59 updates per second; 3 or 4 updates slower than 100 ms in each session; the log does not say when | 57 to 59; 3 to 5 |
| Server, two clients (`play`) | 59 updates per second; three updates slower than 100 ms, the longest at the start | 59; three, the longest at the start |
| Server, with AI racers (`rivals1`, `rivals3`) | 60 updates per second, none slower than 100 ms (slowest 50 and 43 ms); rules and AI racers together 0.18 and 0.12 ms of each 16 ms update on average, 22.4 and 23.6 ms at the longest | 0.10 to 0.26 ms; 25.7 ms at the longest |
| AI racers' route searches | 832 in a whole one-person session with a Gentle race of 15 minutes 25 seconds | 382 with a race of 7 minutes 11 seconds |
| Three to six clients, and races in a row | `crowd3` and `crowd4`: 60 updates per second, none slower than 100 ms, slowest 43 and 48 ms. `crowd6`, `soak`, `soakai`, `rivals6` and `soak6`: 60 updates per second in each, none slower than 100 ms, slowest 58, 45, 39, 33 and 56 ms (run A: the same rate, none slower than 100 ms, slowest 64 ms, in `soak6`) | 59 to 60; slowest 140 ms |

The world is bigger than candidate 3's in what a device has to hold: 15% more parts, 24% more lights, 26% more particle emitters and 17% more objects on the server (run A), in nine territories that cover a little less ground than the seven did. Loose scenery was cut by about a fifth in each territory, but there are two more territories and a rebuilt headquarters.

The longest single update of the rules and the AI racers (22.4 and 23.6 ms in `rivals1` and `rivals3`) is longer than one 16 ms update. It did not show as a slow server update: none was slower than 100 ms in those sessions.

**Memory over twelve races in a row (`soak6`, six clients), run B, on the final code.**

- A device's total memory rose from 1,829 MB at the first reading to 1,904 MB at the twelfth (1,829, 1,842, 1,864, 1,871, 1,874, 1,883, 1,898, 1,899, 1,896, 1,898, 1,895, 1,904): about 75 MB, most of it in the first seven races.
- **The game's own share** (instances, scripts, signals, screens) read 778.0, 774.7, 778.0, 798.6, 791.8, 789.5, 789.9, 803.0, 793.6, 791.3, 774.6 and 804.9 MB: between 775 and 805, up and down, the last reading the highest and the one before it the lowest. The check "leaks: the memory that is the game's own on a client does not keep growing from race to race" passed.
- The kinds that changed by 2 MB or more from the first of those races to the last: LuaHeap 482 to 502, Animation 8 to 15, Instances 101 to 106, BaseParts 22 to 27. (LuaHeap is all the Luau memory in the client process, Roblox's own scripts included; the game's scripts on the device measured 4,643 to 4,654 KB at eleven of the twelve readings and 5,440 KB at one.)
- World objects held by the device rose in steps, 14,887, then 15,011, then 15,149, and stayed under the server's 17,658. Screen objects: 197 at every reading.
- On the server: 17,705 objects at the start of every race; total memory 1,825 to 1,861 MB, up and down; script memory 14,587 to 20,190 KB, up and down without a trend.

**The same session in run A, before the fixes.**

- A device's total memory rose from 1,827 MB at the first reading to 1,905 MB at the twelfth.
- **The game's own share** (instances, scripts, signals, screens) went from 773.6 MB to 783.8 MB with no steady growth: it moved between 766 and 800. The check "leaks: the memory that is the game's own on a client does not keep growing from race to race" passed.
- The kinds that changed by 2 MB or more from the first of those races to the last: Animation 9 to 18, Instances 100 to 108, BaseParts 22 to 29, Internal 676 to 673.
- World objects held by the device rose in steps, 14,894, then 15,018, then 15,149, and stayed under the server's 17,658. Screen objects: 197 at every reading. Script memory on the device was flat (4,641 to 5,054 KB).
- On the server: 17,705 objects at the start of every race; total memory 1,822 to 1,858 MB, up and down; script memory up and down without a trend.

Read it as: no leak was found in the game's own share, in either run. In run B that share ended at its highest reading, 27 MB above its first, one race after its lowest; the kind that rose was LuaHeap, of which the game's scripts are about 5 MB of some 500 and did not grow. Twelve readings that move by 30 MB between one race and the next cannot rule out a slow rise of a megabyte or two a race. The device keeps more of the world as its player visits more of it. The rest of the rise in total memory is outside the kinds the game controls, and was not broken down. Total memory figures are Studio's, which holds the server and six clients on one PC. This should be looked at again on a real device.

In `soak` in run A (four clients, five races) a device's total memory rose at every reading, from 1,753 to 1,787 MB; the game's own share moved between 730 and 763 MB (735.9 at the first reading, 751.2 at the last), and that session's check on it passed too.

**Frame rates: nothing can be read from run B or from the tight-streaming sessions that followed it.** Studio draws a client window that is behind another program at 15 frames per second, whatever the game is doing. Every session of run B reports about 15 for every client it lists, and the three repeated-race sessions say "NOT MEASURED" for every race: every window was behind another program. A reading of 15 says nothing about the game. In run A's `soak6` one window of six was in front for nine of the twelve races and was drawn at 34 to 60 frames per second, and the check passed: "performance: in each of the 9 races that had a window in front, that window was drawn at 30 frames per second or more (this PC, several windows at once)"; for the other three the log says "NOT MEASURED". A reading of 60 is one window on this PC: it says little about a phone.

**What is done for phones:**

- **Less of the world on a device at a time.** The streaming target is 288 studs round the player, never less than 96. The world reaches 512 studs from the tree. In run A's soak sessions a client held 14,892 to 15,236 objects of the server's 17,658 to 17,980 after walking round, on a PC with plenty of memory. Roblox drops far-away parts when a device is short of memory, and the tight-streaming runs (run A) show the game works when a device holds far less.
- **AI racers are simple to show.** Each figure is built from plain shapes. The server moves it; every device makes the movement smooth and animates it.
- **AI racers are cheap to run.** The measured cost is in the table.
- **"Fewer effects"** in Settings, which switches itself on when the frame rate stays low, and which draws Beacon's light flat; and the loading card. Neither was measured in these runs.

**Not measured (Live):** frame rate, memory, loading time, the time until the first screen is up, and heat on any real phone or tablet. The world has 14,194 parts in nine territories 288 to 412 studs deep, more than candidate 3's. That is the largest open risk of this candidate, and RELEASE-CHECKLIST.md, section 3, has the steps for exactly that. If a real phone struggles, the levers, in order: lower `StreamingTargetRadius` in `default.project.json` (the tight-streaming runs show the game works at 110), fewer scenery pieces per territory (in `src/shared/Regions.luau`), switching shadows off for small scenery, and a smaller race (`RIVAL_TARGET_RACERS`).

## 5. Seen in pictures

Pictures of the test windows were looked at by the developer. They are evidence that a thing appears on the screen in Studio on this PC, nothing more.

The pictures are candidate 4's. Both picture sessions ran on 22 December, 23:08 to 23:19, on the fixed code (commit `9d93c11`), between run A and run B.

**From the staged picture session** (`photo --shots --plain-avatars`, four clients and AI racers, 2 passed and 0 failed, 573 raw pictures, never committed). Its scenes, in order: headquarters with the READY TO RACE button and the village; the gateway from the tree, the start grid from above and the AI racers' outfits; the AI racers' acts; racers gathering on the start line; the countdown on the start line; the homes of the nine reindeer, each asleep; wide views and close-ups; sneaking up on Comet; three chases; safe with the present and the OPEN PRESENT button; opening the present; AI racers setting off, one running home with a present, one safe with its present; the Toy Book; Beacon's light (the sweep, the Star Mark and the Northern Lights Charge); the winner; the title cards. The eight thumbnails in [release/art/](release/art/) are made from these, cropped to the game view, 1920 × 1080: `thumbnail-1-title`, `thumbnail-2-sleeping-comet`, `thumbnail-3-the-chase`, `thumbnail-4-beacon`, `thumbnail-5-starlight-summit`, `thumbnail-6-ai-racers`, `thumbnail-7-headquarters` and `thumbnail-8-fireworks`.

**From the simulated phone** (`hud --device iphone_13 --shots --plain-avatars`, 19 passed and 0 failed, 282 raw pictures): [docs/demo-phone.jpg](docs/demo-phone.jpg) is the racing screen of a simulated iPhone 13 in a staged screen state: the chase warning, the sparks, five magic buttons and the AUTO strip. The measuring is done by the checks in section 3.

**What the pictures confirmed:**

- The nine level dots fit the banner.
- The results card is alone on the screen, with RACE AGAIN as its big button.
- The time-out dimming covers the whole screen.
- "BEACON IS BEATEN!" shows with the win line under it.
- The CHAMPION star stands over the winner on the podium.
- The northern lights are over the village after the win.
- The AI racers wear their five outfits, with AI bibs and "AI racer" tags.

**What is staged in those pictures.** The pictures in [release/art/](release/art/) and [docs/](docs/) are real frames of the game, cropped to the game view, with nothing drawn on them afterwards except the captions and footer of the storyboard. The scenes are arranged by test code so the camera catches them. The players are plain test figures. The AI racers' acts are staged on two of the screens, each figure showing one of its acts; nothing in the race changes for it. The AI racers are kept waiting on the start line until the scenes with Comet have been taken, so that she is still asleep when a player creeps up on her. For the chase pictures Comet is made almost as fast as a carrier and wakes at once, so that she stays in the picture, and the same run is made three times. For Beacon's light and for the winner's picture the test moves a player to the last level and slows Beacon, so that the cameras catch the sweep, the mark and the lane, and so that the last present can be opened; the scene of his light cost that player a heart. From the scenes of the AI racers setting off on, nothing about how the AI racers play is staged. No picture shows a real account, avatar or person. Raw frames show Studio's window and are never committed.

**Seen in candidate 4's pictures and not changed** (small; none hides a control):

- On Beacon's bright snow the lane his charge will take looks gold, while the warning on the screen says "STOMP! Leave the red lane!" as it does for the other chargers, whose lanes do look red. The lane is the same colour on every level.
- The line at the bottom of the screen, "RUN back over the green line!", is red on a dark see-through bar and is harder to read over Beacon's bright snow than anywhere else.
- The gold "CHAMPION" words over the winner on the podium are small, and name tags of racers standing behind can sit across them.
- On the level-complete card the words "LEVEL 1 COMPLETE!" appear twice, once on the banner above and once on the card.
- The picture session could not show Vixen's woods and Dasher's cave from its staged cameras: those views were empty ground, because a camera placed far from its player looks at a part of the world that device has not been sent. Players' own views are not affected (the `--tight-streaming` sessions check that); the pictures simply have no frame of those two territories.

**Not looked at closely in pictures:** every territory's scenery and landmarks up close (Vixen's woods and Dasher's cave not at all), the sledge runs in use, the crawl-throughs, an AI racer in a hiding place or sitting out a time-out during a real race, the pounce ring at the moment it shows, the shield bubble bursting, the decoy, Lullaby, and the "Fewer effects" setting side by side with the full effects. The rules behind all of these are tested; how they look to a person is for the owner's playtest.

**There is no video.** A video on the game's page must be real play by a person; PUBLISHING.md says how to record one. [docs/demo-storyboard.jpg](docs/demo-storyboard.jpg) is the nearest thing here: twelve frames with a caption under each and the footer "Staged scenes with plain test figures on one PC. Not a recording of people playing, and not a real phone or Roblox's servers."

## 6. Not tested

- **Anything live.** Roblox's matchmaking, invitations, private servers, a second server starting when one is full, real internet lag, reconnecting through Roblox, streaming on a real connection.
- **Real phones and tablets.** Touch, thumb reach, readability, speed, memory, the time until the first screen is up.
- **People, with candidate 4.** Nobody has played it. Whether Beacon feels like a final boss or only like a harder level. Whether a child understands his light, his mark and the lane. Whether the finale feels different from finishing an ordinary level. Whether the rebuilt screen, the four states of a magic button and the spark tokens are clear. Whether nine levels are too many for one sitting. Whether the narrower territories feel cramped. Whether Gentle suits a child.
- **A person really joining a running race from outside.** Studio starts all its test clients together; the game's join handling is exercised in `rivals3` and in the rule tests, the Roblox side is not.
- **The finale on several screens at once.** `boss` checks it on one client's screen. The sessions with two and more clients check the results card and the celebration, not the words about Beacon, the northern lights or the star.
- **Sounds and music heard by a person.** They load; nobody has listened.
- **Saving against Roblox's real storage.** Pretend store only, and switched off.
- **Game controllers.** The power buttons have no controller buttons on the screen, and nothing was tried with a controller.
- **Long sessions** at real lengths: the race time limit and the idle restart are tested shortened, and no real session ran a race to the 50-minute limit.
- **Rojo.** `default.project.json` is in Rojo's format but Rojo was not installed.
- **The review tools used by a person.** Only the automated `review` and `boss` suites have pressed them.

**Built from a clean checkout.** A fresh clone of the committed code, in another folder, builds the same publish file and the same review file as this working copy, byte for byte (23 December, at commit `9d93c11`, the tested game code, and again at the tagged commit; the commits after `9d93c11` change documents and pictures only). The publish build reports 29 scripts and "no test code and no review tools"; the review build 31.

## Known limitations

Listed for the owner in [RELEASE-CHECKLIST.md](RELEASE-CHECKLIST.md), section 9. Security limits are in [SECURITY.md](SECURITY.md).
