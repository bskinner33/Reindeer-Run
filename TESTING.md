# Reindeer Run — test results (v1.0 release candidate 2)

Last updated 2026-12-20 on branch `feature/playable-race`. Every run was on one Windows 11 PC with Roblox Studio 0.751.

This file keeps four kinds of evidence apart, because they are not equally strong:

1. **Automated** — run by the developer in Studio. Two sorts: *real sessions* (a real Studio server with one to six real Roblox clients on this PC; characters really walk, prompts and power buttons are really pressed by each client, the server and the client screens are inspected), and *rule tests* (the game's rule engine, the AI racers and the saving code with a fake clock, fake positions and a pretend data store: exact, but no real characters, network or storage).
2. **Simulator** — real sessions with the clients inside Studio's phone and tablet simulator. Real screen sizes, notches and touch controls, but this PC's processor, graphics card and network. **Not a real-device test.**
3. **Live on Roblox** — the published game on Roblox's servers and real devices. **None has been done.** Only the owner can; the steps are in [RELEASE-CHECKLIST.md](RELEASE-CHECKLIST.md).
4. **People** — somebody playing. The owner played candidate 1 in Studio and asked for the two changes that make candidate 2. **Nobody has played candidate 2.**

Passing automated tests show that the rules hold and nothing breaks. They do not show that live matchmaking works, that a real phone keeps up, that the AI racers are fun to race, or that the default difficulty suits a child.

## Results

`python tools/studio_test.py rc` runs the first thirteen lines in one go, building once. This is its last run, on the candidate's final game code; `levels`, `map` and the tight-streaming runs followed it on the same code. One line of test-only code was changed afterwards (the picture-staging step, below); the file that is played and published contains no test code and was not changed by it. `release` (33 passed, 0 failed) and `photo` were run again after that change, and a fresh clone of the branch builds the same publish file, byte for byte.

| Suite | What | Kind | Result |
| --- | --- | --- | --- |
| `unit` | Rule tests: race rules 73, AI racers 19, saving and trophies 24, test switch 4 | Automated, rule tests | 120 passed, 0 failed |
| `release` | The file that would be published, attacked by two clients | Automated, real session | 33 passed, 0 failed |
| `play` | Two clients, a whole game (AI racers off) | Automated, real session | 120 passed, 0 failed |
| `hud` | Screen layout with six racers in the table: PC window + eleven modelled screens, 18 screen states each | Automated, real session | 21 passed, 0 failed |
| `rivals1` | **One person and five AI racers**, a whole race that an AI racer wins, then a rematch | Automated, real session | 40 passed, 0 failed |
| `rivals3` | **Three people and three AI racers**: arriving, dropping out, coming back, a person winning | Automated, real session | 54 passed, 0 failed |
| `crowd4` | Four clients (AI racers off) | Automated, real session | 41 passed, 0 failed |
| `crowd3` | Three clients (AI racers off) | Automated, real session | 38 passed, 0 failed |
| `soak` | Four clients, five races in a row, then an idle race (AI racers off) | Automated, real session | 45 passed, 0 failed |
| `soakai` | Two people and four AI racers, five races in a row, then an idle race | Automated, real session | 43 passed, 0 failed |
| `rivals6` | **Six people, no AI racers**; one leaves and an AI racer fills in | Automated, real session | 28 passed, 0 failed |
| `crowd6` | Six clients: a full server of people | Automated, real session | 43 passed, 0 failed |
| `soak6` | Six clients, twelve races in a row, then an idle race | Automated, real session | 75 passed, 0 failed |
| `levels` | One client alone (AI racers off), all seven levels | Automated, real session | 9 passed, 0 failed |
| `map` | Every region's plan: no gap, crawl-through or sledge run blocked | Automated, rule tests | passed: nothing blocked in any of the seven |
| `play`, `crowd4`, `rivals1`, `rivals3` with `--tight-streaming` | The same games with each device holding only what is within about 110 studs | Automated, real session | all four passed (120, 41, 40 and 54 checks, 0 failed) |
| `hud --device …` | Screen layout in the Device Simulator, five devices, six racers in the table | Simulator | all five passed (10 or 11 checks each, 0 failed) |
| — | Anything on Roblox's servers; any real phone or tablet | Live | **not done** |
| — | People playing candidate 2 | People | **not done** |

The older sessions (`play`, `crowd3`, `crowd4`, `crowd6`, `soak`, `soak6`, `levels`) run with `RIVALS_ENABLED = false`: they are the people-only game, kept as it was so that every earlier check of the original rules still means what it meant. The sessions with AI racers are `rivals1`, `rivals3`, `rivals6`, `soakai` and `hud`.

**What failed on the way, and what was done.** Before the run above, every suite was run on the candidate's code as it was being finished. Failures that were the game's:

- `hud` with six racers in the table: on three short phone screens (705 × 338, 640 × 360, 772 × 360) the Help and Toy Book buttons sat on top of Roblox's jump button, because the race table had only ever been checked with four rows. **Fixed in the game**: the rows get shorter when the screen is short. The run above and the five simulator runs are after the fix.

Failures that were the tests' (the game was not changed for them):

- `rivals1` assumed a racer's hearts are always three minus the catches (a toy can give one back) and measured an AI racer's figure against a stale record after it had been moved. The test now checks that every catch costs exactly one heart, and compares figures only while racing.
- `rivals3`, `rivals6` and `soakai` counted table rows, a fill-in AI racer and world objects in ways that did not allow for a pretend-absent client still being connected, for the 20-second wait before a fill-in, or for a streamed world.
- `soak`, `soak6` and `soakai` failed their frame-rate check when every client window was behind another program: Studio draws such a window at exactly 15 frames per second. The check now looks only at races where a window was in front, and says "not measured" otherwise (section 4).
- `play --tight-streaming` expected a sleeping reindeer within 110 studs of a workshop; in the bigger regions none is that close.
- The staged picture session (`photo`) switched Roblox's own player list back on in the frames that show the screen's buttons; the game keeps it off, because its race table is in that corner. Seen in the pictures, corrected in the test step after the run above, and the pictures were taken again. No other suite uses that step.

An independent read of the new code found no blocking fault and six small ones (two racers could be given the same waiting spot in the lobby; a reindeer with no way through repeated its search many times a second; an error in the AI racers' code would have stopped the server's update; an AI racer checked its line of sight on the wrong map layer; a counter carried over between races; arms held up with nothing in them). All six were fixed before the run above.

## 1. Automated: real sessions

### One person and five AI racers: `rivals1` — 40 passed, 0 failed

One real client and a server. The person's character is played by the test: it finishes three levels and then stands in the village so that the AI racers decide the race. Difficulty Gentle, the default.

| Area | Checked in the real session |
| --- | --- |
| Lobby | One person, so five AI racers take the other workshops; each has its own name ending in "(AI)" and a figure standing in the world; the person's own screen shows all five figures, each with a name tag that says "AI racer" |
| Start | Six racers, as a real race and not practice; person and AI alike start at level one with three lives, no toys, the same speed, each at a workshop of their own; the table on the person's screen lists all six, five marked AI |
| The AI racers race | At least four of the five went out, took a present, escaped and opened it at their own workshop; every present opened gave exactly one toy and one level; a reindeer chased them; more than one was caught; a reindeer had two racers to chase at once; they used their magic toys |
| On the person's screen | An AI racer is seen carrying its present; its arms and legs move |
| Finish | An AI racer completes all seven levels and wins with nobody helping; the results show once, name it as an AI racer and not as a player, and list six racers with five marked AI |
| Nothing counted for AI | The person's record shows one more race and no win; the AI racers have no record at all |
| Rematch | A new race starts by itself, six racers, everybody level again, shelves empty, every present back, every reindeer asleep, and the person can complete a level in it |
| Rules, all session | Presents, lives, powers and workshops consistent for people and AI alike at every one of 7,196 looks; no AI racer ever inside a wall or holding a present in a time-out; every catch cost exactly one heart; every figure stayed where the rules say its racer is; nobody, person or AI, judged to be moving too fast by either movement check |
| Health | No script errors on the client, no errors or warnings on the server, the AI racers' code never failed |

In that race: 6 minutes 44 seconds; Snowball won; the other four had finished three to six levels; all five were caught at least once, 12 times between them; two sat out a time-out, four used a hiding place, one reindeer had three racers to chase at once; they took 38 presents, opened 24 and used a magic power 3 times. The rules and the AI racers together took 0.16 ms of each server update on average (an update has 16 ms), 14.5 ms at the longest; 155 route searches in the whole session. Server 60 updates per second, none slower than 100 ms (slowest 94 ms). Client about 60 frames per second.

### Three people and three AI racers: `rivals3` — 54 passed, 0 failed

Three real clients. This is the session for people arriving and leaving.

- **Before the race.** Three people, three AI racers. One person leaves during the countdown: a fourth AI racer takes the place at once, and two people and four AI racers start.
- **Reindeer and several racers.** Two people take presents in one territory: the reindeer is awake and after both; each either escapes or loses their present.
- **A person arrives during the race** when every workshop is taken: the AI racer furthest behind makes way at once. It was carrying a present, which goes back to its place, not lost and not handed on. The person starts at level one with three lives and no toys, at the workshop that is now theirs; nothing of the AI racer's is passed on. The race is not restarted; everybody else carries on where they were, is told somebody joined, and sees six racers with three marked AI. The newcomer completes a level.
- **A person drops out and comes back.** They are out of the race; the workshop stays free for a moment, then an AI racer joins there at level one (20 seconds in the game, 8 in this test); the person returns to the same race, gets their own workshop back with the level, toys and lives they had, and the AI racer that moved in makes way.
- **A person wins.** The last level is played for real against Dancer and the AI racers; the results show once on every screen with the person as the winner and three people and three AI racers listed; the winner's record shows one more race and one more win.
- **Rematch, then a person really leaves the server**: an AI racer joins in the free workshop, two people and four AI racers race on, and a person completes a level.
- Rules consistent at every one of 2,222 looks; no script errors; no server errors or warnings; rules and AI racers 0.13 ms per update, 16.1 ms at the longest; server 60 updates per second, slowest 33 ms.

A Studio session cannot add a client once it has started. "A person arrives" here means the game's own join handler being called for a connected client who had been kept out since before the race. A real late join through Roblox is a Live check (RELEASE-CHECKLIST.md, 3.4).

### Six people: `rivals6` — 28 passed, 0 failed

Six real clients with the AI racers switched on: there is no AI racer anywhere, no figure in the world or on any screen, and the table lists six racers with none marked AI. All six walk out together. One person leaves: five race on, and after the wait an AI racer joins in the free workshop at level one without the race restarting; the players are told and see six racers with one marked AI; people complete levels with it in the race, and it goes out for presents of its own. Rules consistent at 797 looks; rules and AI racers 0.08 ms per update.

### Races in a row with AI racers: `soakai` — 43 passed, 0 failed

Two real clients and four AI racers, five races back to back (each ended by the time limit, set to 75 seconds for the test), then a race nobody plays.

| | `soakai` |
| --- | --- |
| Length of the session | 9 minutes |
| What happened | 55 toys won, 9 catches |
| Looks at the rules, all consistent | 7,878 |
| Objects on the server at the start of each race | 12,927 every time |
| Server memory at the start of each race | 1,753 to 1,772 MB, not rising steadily |
| Server updates per second, each race | 60; none slower than 100 ms (slowest 38 ms) |
| Screen objects on a client | 133 every time |
| World objects on a client | 12,301 or 12,302, never more than the server's 12,904 (the world is streamed, so a device holds what its player has been near) |

Every race starts clean and the time limit ends it with no winner. With no person playing, the race is restarted after the set time; the AI racers do not keep an abandoned race going (also a rule test).

### Two players: `play` — 120 passed, 0 failed

One server and two clients play a whole people-only game in about four and a half minutes. Everything checked in candidate 1 is still checked, now in the bigger world:

| Area | Checked in the real session |
| --- | --- |
| World | Seven regions, six workshops, 196 places for presents with 14 out in every region; the world reaches 374 studs from the tree |
| Main menu | A new arrival sees Play Now, Play With Friends, How to play, Controls and Settings; the menu shows the countdown running behind it; Play Now puts it away; a player still looking at the menu when the race starts is racing all the same |
| First-time guide | The objective bar shows step 1/4 on the way to the first reindeer |
| Streaming | Instance streaming is on; each client still sees the other player with a name tag, the presents that are out, and the reindeer animated |
| Movement, honest | Neither test player was judged too fast by either movement check; the most a walker was ever "ahead of their legs" was under 0.1 studs, of the 10 the pace check allows |
| Movement, cheating | A client teleports across the map with nothing in hand: put back, no heart lost. A carrier teleports into the village: caught, present and one heart lost, present back in its place |

Still checked, unchanged: both screens show the same sleigh name and count down to the same moment; equal start; walking into a region with no gate or teleport (three seconds from the workshop); two grabs of one present at the same moment give it to exactly one player; chase, escape into the village, no catch possible there, reindeer never enters; opening only at your own chest, one level and one toy per present; a power button pressed on the client really speeds the character up, rests, and refuses a second press, an unknown power and a made-up name; a prompt pressed from far away and forged grabs are refused; catch, reset while carrying, third catch and the full ten-second time-out; one winner, announced once on both screens; rematch with everything reset and presents in new places; Toy Book and How to play open; every sound file loads; a player leaving while carrying returns the present.

Health: no script errors on either client and no errors or warnings on the server. Server 59 updates per second; two updates slower than 100 ms, the longest 1.6 seconds while the world is built in the first second. In this run the winner was not caught at all. The test player reacts in 0.3 seconds and never hesitates; it is not a child.

### Three, four and six people: `crowd3`, `crowd4`, `crowd6`

Every client is played at once by the test, AI racers off. Each run is one full seven-level race plus the start of a rematch.

| | `crowd3` | `crowd4` | `crowd6` |
| --- | --- | --- | --- |
| Result | 38 passed, 0 failed | 41 passed, 0 failed | 43 passed, 0 failed |
| Looks at the rules during the session, all consistent | 4,037 | 4,022 | 3,878 |
| Server updates per second; slowest update | 60; 35 ms | 60; 52 ms | 60; 53 ms |
| The two leaders were caught | 0 and 0 times | 0 and 0 times | 1 and 2 times |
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

### Races in a row, people only: `soak` (four clients, five races) and `soak6` (six clients, twelve races)

Short races back to back (75 seconds each for the test), then a race that nobody plays. In every race some players play properly, one takes the golden present and stands still (caught again and again), and one takes a present and resets their character.

| | `soak` (4 clients, 5 races) | `soak6` (6 clients, 12 races) |
| --- | --- | --- |
| Result | 45 passed, 0 failed | 75 passed, 0 failed |
| Length of the session | 9 minutes | 19 minutes |
| What happened | 39 toys won, 31 catches, 15 resets while carrying | 93 toys won, 208 catches, 171 resets while carrying |
| Objects on the server at the start of each race | 12,659 every time | 12,671 every time |
| Server memory at the start of each race | 1,759 to 1,793 MB, not rising steadily | 1,791 to 1,825 MB, not rising steadily |
| Server updates per second, each race | 60; none slower than 100 ms (slowest 37 ms) | 60; none slower than 100 ms (slowest 79 ms) |
| Screen objects on a client | 121 every time | 133 every time |
| World objects on a client | 11,528 to 12,057 of the server's 12,624 | 12,021 to 12,057 of the server's 12,624 |
| Honest walkers judged too fast | none | none |

Checked in every race: it starts clean (stats reset, shelves empty, every present back, every reindeer asleep); the time limit ends it with "Time's up!" and no winner, after a warning; every player is stopped. Afterwards: when nobody plays, the race is restarted after the set time, players are warned first, and one player walking about keeps it going.

Nothing leaked: the number of objects on the server is the same at the start of every race, the number on a client stops rising once the player has been round the world and is never more than the server holds, and script memory goes up and down without a trend. Total memory figures are Studio's, which holds the server and six clients on one PC; they are useful only for "not growing".

### The file that would be published: `release` — 33 passed, 0 failed

`python tools/build_place.py` writes the file you play and publish. This suite opens that file in Studio and checks:

- it contains the game (23 scripts, three more than candidate 1: the AI racers, their figures and their animator) and no test code: nothing from a `Tests` folder, none of the test remote's or test service's names anywhere in any script;
- the server reads what players' machines send in **exactly one place**: the power button, in the main server script (the only other listener is one line that throws away, unread, anything sent up the server-to-client channel). The AI racers added no listener: they are driven on the server and nothing a device sends reaches them;
- **no script mentions** purchases, adverts, text boxes, web requests, messaging between servers, shared memory stores or teleporting between servers;
- saving is off; the race is the approved seven levels; the version starts with 1.0; no level or toy is named after the protected red-nosed reindeer; instance streaming is on with the intended settings; the loading screen is in place;
- in a real two-client session of that file: test mode is off, the only remotes are the server-to-client message channel and the power button, a normal race starts with equal stats and speeds;
- each client then fires the message channel at the server, fakes its level and powers, presses every prompt in the game from far away (177 and 195 presses) and sends 211 made-up power-button presses (real names it does not own, junk, a 20,000-character name, 200 presses in a burst). Nothing changes on the server, no error is logged, and the server answers only 8 of one client's presses and 7 of the other's with a refusal notice (the rest are dropped by the rate limits).

Limit: this is still inside Studio. Nothing has been checked in a published experience.

### With very little of the world loaded: `--tight-streaming`

Streaming is set so that a device holds what is within 288 studs of its player (384 in candidate 1, lowered because the world is bigger). On a PC that is still a large part of the 374-stud world, so the ordinary sessions say little about what happens when far-away things are missing. For these runs the test file is built with a target of 110 studs and a minimum of 64, so each device holds only its own neighbourhood: standing at a workshop, none of the seven sleeping reindeer is on the device.

| | `play` | `crowd4` | `rivals1` | `rivals3` |
| --- | --- | --- | --- | --- |
| Result | 120 passed, 0 failed | 41 passed, 0 failed | 40 passed, 0 failed | 54 passed, 0 failed |
| Server updates per second; slowest update | 59; 1.7 seconds in the first second while the world is built (three updates over 100 ms in all) | 60; 38 ms | 60; 36 ms | 60; 38 ms |
| Rules and AI racers per update | — | — | 0.16 ms on average, 14.8 ms at the longest | 0.14 ms on average, 15.6 ms at the longest |

They are the same sessions with the same checks as above. In `rivals1` the Gentle race took 6 minutes 31 seconds and Snowball won it.

This is the evidence that nothing on the device, including the AI racers' figures and their animation, depends on far-away parts of the world. One thing it did not exercise: from where the test player walked into the first region, the reindeer was still too far away to be on the device, so a sleeping race reindeer arriving on a device and starting to breathe was not seen at 110 studs (it is seen at the normal setting in every session). It is still a PC on a local connection: how quickly a real phone on real Wi-Fi receives a region as the player runs into it is a Live check (RELEASE-CHECKLIST.md, 3.8).

### Alone, all seven levels: `levels`

9 passed, 0 failed. One real client with the AI racers off plays all seven levels alone in the bigger homes: 154 seconds for the seven, not caught once. Level by level: Comet 12 seconds, Cupid 9, Donner 18, Vixen 24, Nova 37, Blitzen 28, Dancer 25. The test player reacts at once and knows the way; it is not a child, and this says only that every level can be walked and finished in the real world, not how hard it is.

### The map: `map`

Passed. A rule test with no characters: it prints each region's plan as the route-finder sees it, and fails if a gap in a wall is not a short way through for the reindeer, if a crawl-through is not a short way through for a player, or if a sledge run has something standing in it. Nothing was blocked in any of the seven.

| Region | Ground, square studs | Against candidate 1 | Depth, studs | Hiding places | Gaps and crawl-throughs | Landmarks |
| --- | --- | --- | --- | --- | --- | --- |
| 1 Comet | 36,414 | 2.23 times | 208 | 7 | 13 | 3 |
| 2 Cupid | 42,112 | 2.25 times | 228 | 7 | 13 | 3 |
| 3 Donner | 48,195 | 2.27 times | 248 | 7 | 9 | 3 |
| 4 Vixen | 52,682 | 2.29 times | 262 | 10 | 16 | 3 |
| 5 Nova | 56,002 | 2.30 times | 272 | 6 | 14 | 3 |
| 6 Blitzen | 59,419 | 2.31 times | 282 | 6 | 15 | 4 |
| 7 Dancer | 62,222 | 2.33 times | 290 | 8 | 17 | 4 |

Every region has 28 places for presents (13 green, 10 red, 5 gold) and two sledge runs. The same printout gives the walking distance to every present place from the way in and from the reindeer's bed; that every one can be reached is a rule test in `unit`.

## 2. Automated: rule tests — 120 passed, 0 failed

**Race rules (73).** Everything listed for candidate 1 (starting equal, late joining and coming back, grabs, catches, the village, presents, lives and time-out, resets, toys and rarity chances, magic sparks, Lullaby, shields, every reindeer's behaviour, hiding places, the movement and pace checks with bad connections and stalls, no jump-and-press shortcuts, a whole four-player game with every rule checked on every step, the time limit and idle restart), with the numbers of the bigger world (fourteen presents out per region, the new depths and distances), and one new test: every territory has over twice the ground it had, 24 to 32 places for presents and 12 to 18 of them out. Every present, hiding place and den can be reached, by players and by the reindeer.

**AI racers (19).**

- **Filling the race:** one person races five, each in a workshop of its own, all marked AI; three people get three, six people get none, and with the switch off nobody gets any; a smaller target gives a smaller race.
- **The same rules:** the rules treat an AI racer exactly like a person (grab, wake, catch, hearts, time-out); only its own chest opens its present, one level per present, and a toy with its powers; the reindeer chases whoever is nearer, person or AI.
- **People first:** a person who arrives during a race takes the workshop of the AI racer furthest behind, and the race goes on; of two that are level, the one with empty hands makes way; a racer who dropped out comes back to their own workshop and their own progress; with six people racing, one leaves, an AI racer fills in, and a seventh person would take its place.
- **No life of their own:** when the last person leaves they go too, and the next visitor gets a fresh game; they do not keep an abandoned race going.
- **Counting:** a person can win, it counts as a race and a win, and nothing is counted for the AI racers; with `RIVAL_RACES_COUNT` off, a race against them alone is not counted.
- **Rematch:** everybody starts level again, with the same number of racers.
- **Fairness:** five different characters, three difficulties, and never an advantage (no AI racer is ever faster than the speed the rules allow a person in the same state, on any difficulty).
- **Whole races:** a race among them with the real reindeer ends with one of them winning; in it they were caught, lost hearts, used toys and never broke the movement rules; three pretend people and three AI racers race to the end with every rule checked on every step.

**Saving and trophies (24), against a pretend data store.** Unchanged from candidate 1: off by default and never on in an unpublished place; saves add to what the store holds; failed, overlapping and late saves lose nothing and double nothing; layout versions and migrations; a record from a newer version is never written; trophies are earned from the server's own counts, each once. AI racers have no stored record, which the real sessions above check.

**Test switch (4).** The automated-test controls switch on only in Studio, only in a never-published place, only when started by the test tool.

### Difficulty tables (same run)

Pretend runners take every present in every region several times and try to get home. "Beginner" reacts to a warning after 0.6 seconds and hesitates 0.7 seconds after grabbing. The figures are how often the beginner got home, out of the tries (39 green, 30 red, 15 gold per level; there are more places than in candidate 1, so more tries).

| Level | No toys: green | red | gold | Typical bag: green | red | gold | Luckiest bag: green | red | gold | Mythic only: green | red | gold |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 Comet | 39 | 24 | 14 | 39 | 30 | 15 | 39 | 30 | 15 | 39 | 30 | 15 |
| 2 Cupid | 36 | 20 | 12 | 39 | 30 | 15 | 39 | 30 | 15 | 39 | 30 | 15 |
| 3 Donner | 34 | 16 | 12 | 39 | 30 | 15 | 39 | 30 | 15 | 39 | 30 | 15 |
| 4 Vixen | 26 | 9 | 15 | 37 | 22 | 15 | 34 | 17 | 15 | 35 | 19 | 13 |
| 5 Nova | 33 | 2 | 11 | 39 | 19 | 15 | 39 | 28 | 15 | 39 | 18 | 13 |
| 6 Blitzen | 26 | 0 | 7 | 36 | 14 | 15 | 39 | 19 | 15 | 35 | 1 | 7 |
| 7 Dancer | 19 | 0 | 4 | 34 | 7 | 15 | 39 | 23 | 15 | 32 | 6 | 11 |

Typical bag: Zoom 1, Dash 1, Decoy 1, Swift 2. Luckiest bag: Zoom 3, Dash 3, Decoy 3, Snow Flurry 3, Lucky Shield, Swift 4 and the Sleigh Bell's extra spark, which is more than six presents can give. Mythic only: Santa's Magic Sack and nothing else.

What this says:

- **Every level can be finished with no toy powers.** Green presents get home on every level: all of them on Comet, about half on Dancer. A catch costs a heart, not the level.
- **Comet is still the gentle start**: every green present, four red in five and nearly every gold one come home for a beginner with no toys.
- **Later levels ask for more.** With no toys the deep red presents on Nova, Blitzen and Dancer almost never come home (2, 0 and 0 of 30): they are for players with toys. This is harsher than candidate 1, because the red presents now lie much deeper.
- **Toys help without deciding.** Even the luckiest bag leaves the red presents a gamble from Vixen on, and the one Mythic toy alone is about as good as a typical handful.
- **Still to watch with people:** once a runner has any button power, the gold present comes home nearly every time with the typical bag, although it is meant to be the riskiest. Two gold presents are out per region and the AI racers go for them too, so they are contested. The levers are in `Config.luau` (`TIER_CHANCES.gold`, or how many sparks a gold present leaves).

What it does not say: how a child plays. The pretend runner knows the way home, never panics and never gets lost.

### How fast the AI racers are (same run)

Whole races played by the rule engine with the real reindeer rules and a fake clock. These are simulations, not sessions: no real characters and no person.

**The five AI racers with one person who never moves** (two races per difficulty; levels done / times caught):

| Difficulty | Race lasted | Winner | The five at the end |
| --- | --- | --- | --- |
| Gentle | 9:47 | Snowball | Snowball 7/1, Frost 6/1, Peppermint 5/3, Jingle 5/1, Blizzard 5/6 |
| Gentle | 10:03 | Snowball | Snowball 7/1, Blizzard 6/1, Frost 6/0, Jingle 5/3, Peppermint 5/3 |
| Normal | 6:07 | Snowball | Snowball 7/0, Peppermint 5/2, Frost 5/3, Jingle 5/1, Blizzard 5/3 |
| Normal | 6:44 | Blizzard | Blizzard 7/1, Snowball 6/3, Jingle 5/2, Peppermint 5/2, Frost 5/2 |
| Tough | 3:06 | Snowball | Snowball 7/0, Peppermint 6/0, Frost 5/1, Jingle 3/1, Blizzard 3/2 |
| Tough | 2:56 | Snowball | Snowball 7/0, Frost 5/0, Jingle 5/1, Blizzard 3/4, Peppermint 3/0 |

**One pretend person against the five** (three races per difficulty). The pretend people differ in walking pace, reaction time, how long they hesitate and how often they stop to look about; none of them ever gets lost, so a real child is slower than any of them.

| Pretend person | Alone, all seven levels | Against Gentle | Against Normal | Against Tough |
| --- | --- | --- | --- | --- |
| Slow (72% pace, stops often, no powers used) | 9:53, caught 7 times | won 2 of 3 (the lost race: second, with 5 levels) | won 0 of 3 (second, second, third; 5 or 6 levels) | won 0 of 3 (third to fifth; 3 or 4 levels) |
| Steady (85% pace) | 3:28, not caught | won 3 of 3 (best AI racer reached level 3 or 4) | won 3 of 3 | won 1 of 3 |
| Quick (97% pace) | 2:30, not caught | won 3 of 3 | won 3 of 3 | won 3 of 3 (best AI racer reached level 4 or 5) |

What this says, and why Gentle is the default: an AI racer that is ahead of the best person rests longer between presents (on Gentle and Normal; never on Tough), so a person who keeps going catches up, while a race with a person who has stopped still ends in about ten minutes instead of dragging on. A slow, careful player can beat Gentle and will usually come second or third to Normal. Whether that matches a real six-year-old or a real ten-year-old is not known: **the difficulty needs a person to judge it**, and it is one word in `Config.luau`.

## 3. Simulator: screen layout

The `hud` suite walks one client through eighteen screen states (racing with all five power buttons and a shield, a reindeer warning with resting buttons, Roblox chat open, the longest pop-up message, toy reveal, Mythic toy reveal, a reveal with two gifts, the longest explanation, time-out, Help, Toy Book with trophies, welcome card, Controls, Settings, the main menu, the main menu with How to play, results, results when time ran out) and checks in each: nothing of ours is off the screen, no fixed panels overlap each other, none overlaps Roblox's chat window, thumbstick or jump button, pop-up messages stay clear of the standings, the warning and the hearts-and-powers strip, no text is cut off, and no text is less than 11 pixels tall. In candidate 2 it runs with four people and two AI racers, so the race table has its full six rows.

**Automated (`hud`):** 21 passed, 0 failed. Four real clients and two AI racers, so the table has six rows, two marked AI. On the real PC window (1096 × 663) and on eleven modelled screens from 640 × 360 to 1920 × 1080, in all eighteen states nothing of ours overlaps or is off the screen. The smallest text is 11.2 pixels tall, on the 705 × 338 phone. No script errors on the client, no errors or warnings on the server.

**Simulator (`hud --device …`):**

| Simulated device | Screen | Our scale | Rows in the table | Result |
| --- | --- | --- | --- | --- |
| Samsung Galaxy A06 | 705 × 338 | 0.59 | 6, two of them AI racers | 10 passed, 0 failed |
| iPhone 13 | 749 × 388 | 0.60 | 6, two of them AI racers | 10 passed, 0 failed |
| iPhone 16 Pro Max | 830 × 439 | 0.60 | 6, two of them AI racers | 10 passed, 0 failed |
| Samsung Galaxy Tab A9 | 1339 × 798 | 1.05 | 6, two of them AI racers | 11 passed, 0 failed |
| iPad (10th generation) | 1179 × 819 | 1.08 | 6, two of them AI racers | 11 passed, 0 failed |

Each is a real four-client session with the clients inside Studio's Device Simulator, confirmed to be touch devices, with Roblox's real thumbstick and jump button in place (on the Galaxy A06: jump button at x 610 to 680, y 190 to 260, and nothing of ours under it in any of the eighteen states). No script errors on the client, none on the server.

What the simulator cannot tell: whether the buttons are comfortable for a child's thumb, whether 11-pixel text and the shorter table rows are readable on a real 6-inch screen, how fast a real phone draws the world, and anything about real touch (the simulator's "touch" is a mouse).

## 4. Performance and mobile readiness

**Measured (Automated, this PC, Studio):**

| | Candidate 2 | Candidate 1 |
| --- | --- | --- |
| Racing ground | about 357,000 square studs | 159,000 |
| Parts in the world | 10,351 | 5,734 |
| Of which cast a shadow | 5,686 | 3,486 |
| Lights | 316 | 178 |
| Particle emitters | 113, none running all the time | 57 |
| Signs and floating labels | 82 | 82 |
| Objects in the server's world | about 12,600 to 12,900 | about 7,200 |
| Building the world when the server starts | about 1.6 to 1.7 seconds, once | about 1.4 seconds |
| Server, people only, two to six clients | 59 to 60 updates per second; apart from the start of `play` (the world being built), no update slower than 100 ms | the same |
| Server, with AI racers | 60 updates per second; rules and AI racers together 0.08 to 0.16 ms of each 16 ms update on average, 22 ms at the longest | — |
| AI racers' route searches | at most one per server update; 155 in a whole one-person session with a race of nearly seven minutes | — |
| Twelve races in a row, six clients | 60 updates per second in every race, slowest single update 79 ms | 59 to 60, slowest 88 ms |

**Frame rates, and why most of them are not reported.** Studio draws a client window that is behind another program at exactly 15 frames per second, whatever the game is doing. During these runs most client windows were behind other programs. The frame rates that mean something are the ones from a window that was in front: 58 to 60 frames per second in every race of `soak`, `soak6` and `soakai`, and about 60 at the end of `rivals1`, with up to six client windows and the server on one PC. A reading of 15 says nothing about the game, and a reading of 60 on this PC says little about a phone.

**What was done for phones in candidate 2:**

- **Less of the world on a device at a time.** The streaming target is 288 studs round the player (384 before), never less than 96. The world reaches 374 studs from the tree, so a device no longer ends up holding nearly all of it; in the soak runs a client held 11,500 to 12,300 objects of the server's 12,600 to 12,900 after walking round, on a PC with plenty of memory. Roblox drops far-away parts when a device is short of memory.
- **AI racers are cheap to show.** Each figure is built from plain parts with no humanoid, no physics (no part of it is solid) and no script of its own. The server moves one part of each figure; every device animates the arms and legs itself, and only for figures that are on it.
- **AI racers are cheap to run.** Each one looks around about five times a second, not every update; a route is searched on a grid that already exists for the reindeer, at most one search per update for all of them together, and each racer waits at least 1.2 seconds between searches.
- Still there from candidate 1: characters are sent everywhere at once so friends never vanish; each reindeer arrives whole or not at all; the arrow and trail point at a position the server sends; **"Fewer effects"** in Settings (a quarter of the snow, no trails, no confetti, no shadows, no bloom), which switches itself on after two ten-second stretches under 22 frames per second; the loading card.

**Not measured (Live):** frame rate, memory, loading time and heat on any real phone or tablet. The world has nearly twice the parts it had. That is the largest open risk of this candidate, and RELEASE-CHECKLIST.md steps 3.8 and 3.9 are for exactly that. If a real phone struggles, the levers, in order: lower `StreamingTargetRadius` in `default.project.json` (the tight-streaming runs show the game works at 110), fewer scenery pieces per region (one number per region in `src/shared/Regions.luau`), switching shadows off for small scenery, and a smaller race (`RIVAL_TARGET_RACERS`).

## 5. Seen in pictures

Pictures of the test windows were looked at by the developer. They are evidence that a thing appears on the screen in Studio on this PC, nothing more.

**From the staged picture session** (`photo --shots --plain-avatars`, four clients): the main menu showing version 1.0.0-rc2; the village with six workshops and six racers in the table, two marked AI; Comet, Cupid, Nova and Blitzen asleep in their bigger homes with presents of all three colours around them; a player running with a present and Comet close behind; AI racers Jingle and Blizzard in the village with "AI racer" under their names and "AI" on their backs; Blizzard carrying a golden present with Comet awake behind it, and opening a present at its own chest; a toy card; the results board with six racers, the two AI racers marked "(AI)"; the fireworks over the village; the title cards.

**From the simulated phone** (`hud --device iphone_13 --shots --plain-avatars`): the racing screen with six rows in the race table, two of them AI racers, the Help and Toy Book buttons above Roblox's jump button, the toy card, the Toy Book and the Controls card. The racing screen was looked at full size; the cards as small pictures only (the measuring is done by the checks in section 3).

**What is staged in those pictures.** The pictures in [release/art/](release/art/) and [docs/](docs/) are real frames of the game, cropped to the game view, with nothing drawn on them afterwards except the captions of the storyboard. The scenes are arranged by test code so the camera catches them: the players are plain test figures named Player1 to Player4; the AI racers are kept waiting at their workshops until the scenes with Comet have been taken; for the chase pictures Comet is woken without his yawn and runs a little faster than in a real race so that he stays in the frame; in the pictures without the screen's buttons, the buttons are hidden by the test. The icon and the logos are the game's own title lettering over a game scene or a plain card. The thumbnails come from one run of the staged session and the storyboard from a later run, after the test step described under "What failed on the way" was corrected; the staging is the same. In the storyboard's last frame the winner shows seven levels and two toys, because the test moves that player to the last level to save time. No picture shows a real account, avatar or person.

**Not looked at closely in pictures:** every region's new scenery and landmarks up close, the sledge runs in use, the crawl-throughs, an AI racer in a hiding place or sitting out a time-out, the pounce ring and charge lane at the moment they show, Lullaby's notes, and the "Fewer effects" setting side by side with the full effects. The rules behind all of these are tested; how they look to a person is for the owner's playtest.

**There is no video.** A video on the game's page must be real play by a person; PUBLISHING.md says how to record one. [docs/demo-storyboard.jpg](docs/demo-storyboard.jpg) is the nearest thing here: eight frames from the first player's window in the staged session, in order, with a caption under each.

## 6. Not tested

- **Anything live.** Roblox's matchmaking, invitations, private servers, a second server starting when one is full, real internet lag, reconnecting through Roblox, streaming on a real connection.
- **Real phones and tablets.** Touch, thumb reach, readability, speed, memory, with a world that is nearly twice as heavy as the one in candidate 1.
- **People, with candidate 2.** Whether the bigger homes are more fun or just further to run. Whether racing AI racers feels like a race. Whether Gentle is right for the children who will play. Whether "AI" on a name is understood.
- **A person really joining a running race from outside.** Studio starts all its test clients together; the game's join handling is exercised in `rivals3` and in the rule tests, the Roblox side is not.
- **Sounds and music heard by a person.** They load; nobody has listened.
- **Saving against Roblox's real storage.** Pretend store only, and switched off.
- **Game controllers.** Moving, jumping and the prompt use Roblox's defaults; power buttons have no controller buttons.
- **Long sessions** at real lengths: the 25-minute limit and 5-minute idle restart are tested shortened.
- **Rojo.** `default.project.json` is in Rojo's format but Rojo was not installed.

## Known limitations

Listed for the owner in [RELEASE-CHECKLIST.md](RELEASE-CHECKLIST.md), section 9. Security limits are in [SECURITY.md](SECURITY.md).
