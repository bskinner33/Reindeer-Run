# Reindeer Run 1.0 — release checklist

For the owner. Work down the page. Each line says what kind of evidence it is, because they are not equally strong:

- **Automated** — tests run by the developer in Roblox Studio on one Windows PC: a real Studio server with two to six real Roblox clients, or the rule engine with a fake clock.
- **Simulator** — the same, with the clients inside Studio's phone and tablet simulator. Real screen shapes and touch controls, but this PC's speed and network.
- **Live** — the published game on Roblox's own servers and real devices. Only you can do these.
- **People** — somebody playing. Only people can say whether it is fun or clear.

**Where things stand (23 December 2026, after your acceptance test):** you played candidate 4 in Studio and approved it for the 1.0 release. All 12 categories on your form passed; you finished a nine-level race in about nine minutes; you approved Beacon, headquarters, the AI racers' looks, the magic toys, finding the way, the territory sizes, the victory celebration and the rematch, and you are comfortable with the difficulty for a first release. A feature freeze is in effect: nothing in the game changes now unless live testing finds a genuine release blocker. **The build you approved is the build to publish** (section 10 says which file). What is left is yours: publish privately, the live checks (section 3), the listing, then going public. **Nothing marked Live has been done yet.**

**How candidate 4 came about (written before your test):** you played candidate 3 in Studio and approved the core game: territory sizes, the presents and where they are, meeting the reindeer, the escapes, opening in the safe zone, automatic toy effects, toy rewards, racing the AI racers, how a race starts, and playing again. You asked for more, and candidate 4 is that: all nine reindeer as levels, Beacon as the final boss with a finale of his own, magic buttons rebuilt, a banner and a trail from one level to the next, a better-looking headquarters and AI racers, a longer wait from Gentle AI racers, and the listed screen defects fixed. The results of the automated runs are in the table below. The game has never run on Roblox's servers, never on a real phone. It is not a finished release until section 3 is ticked. Section 10 is the shortest responsible path from here to a public game.

Three things in candidate 4 differ from what you saw or proposed in candidate 3 (section 9 has each). You have now played them. You approved the territory sizes and the difficulty by name; you did not mention the level order separately, and you approved the candidate as a whole after racing the nine levels in this order:

- **The order of the levels** is Comet, Cupid, Prancer, Donner, Vixen, Dasher, Blitzen, Dancer, Beacon. It is not the order you proposed.
- **The territories are about a quarter narrower** from side to side than the ones you approved, because nine now share the circle that seven shared.
- **Red presents on Dasher's and Blitzen's levels are harder** than they were in candidate 3: a pretend player with no toys brings one home about half as often. Gold presents there are about the same, and green ones a little easier.

## 1. Done by the developer

All on one Windows 11 PC in Roblox Studio, on the game code of this candidate.

The whole regression was run twice, in the night of 22 to 23 December 2026. The first run (run A, 22 December, 20:03 to 22:56) found one fault in the game's screen and three places for presents that failed the map check; a fourth failed check was a fault in a test. All were dealt with in one commit, and the regression was run again on that final code (run B, from 23:19). The results below are run B's unless a row says run A. What failed, and what was done, is in TESTING.md, "What failed on the way".

| Done | Kind | Result |
| --- | --- | --- |
| [x] Rule tests: race rules (Beacon's light, mark and charge among them), AI racers, saving and trophies, the test switch | Automated | 134 passed, 0 failed |
| [x] **Every territory's plan and every present**, nine territories: no gap, crawl-through or sledge run blocked; pretend players take each of the 360 presents and run home; none can be taken without a chase; every green one comes home without toys, Beacon's included; none is out of reach with toys; on the eight levels before the boss no more than one in twenty red and gold places is out of reach without toys; Beacon's red and gold places counted by themselves | Automated (simulation) | 6 passed, 0 failed. No place without a chase; every green present home without toys; 6 of the 192 red and gold places before the boss out of reach without toys (9 allowed), all six home with toys; 11 of Beacon's 24, each home with toys |
| [x] The publish file: no test code, no review tools, one reader of players' messages, none of the unwanted services, saving off, nine levels with Comet first and Beacon last, then attacked by two clients | Automated | 38 passed, 0 failed |
| [x] **A new player's first minutes**: headquarters, READY TO RACE, the start, a guarded present, the escape, OPEN PRESENT, the first toy and its button, on to the second reindeer, with five AI racers | Automated | 86 passed, 0 failed |
| [x] **Every toy power** used on a real client and measured, with what the screen shows | Automated | 62 passed, 0 failed |
| [x] **Beacon, the final boss** (`boss`): one client goes to level nine with the review tools, stands in his light, is marked and charged, then tries to bring one of his presents home; finishing his level ends the race, and the finale is checked (every screen told that Beacon is beaten, the northern lights out, the champion's star over the winner) | Automated | 18 passed, 0 failed (one client, so the finale is checked on one screen) |
| [x] **One person and five AI racers**: a whole race of nine levels, then a rematch | Automated | 51 passed, 0 failed; an AI racer won the Gentle race in 15 minutes 25 seconds, with the test's shorter waits |
| [x] **Three people and three AI racers**: arriving in a running race, dropping out, coming back, a person winning | Automated | 61 passed, 0 failed |
| [x] **Six people, no AI racers**; one leaves and an AI racer fills in | Automated | 33 passed, 0 failed |
| [x] Two people and four AI racers, five races in a row, nothing leaked | Automated | 44 passed, 0 failed |
| [x] Two clients, a whole people-only game of nine levels with headquarters, streaming, cheating attempts, rematch | Automated | 139 passed, 0 failed; the race took 4 minutes 8 seconds |
| [x] Screen layout with six racers in the table, on the PC window and the modelled screen sizes, with the rebuilt screen | Automated | 51 passed, 0 failed: the PC window and eleven modelled screen sizes |
| [x] Three clients; four clients; six clients, a full server (people only) | Automated | `crowd3`: 45 passed, 0 failed. `crowd4`: 48 passed, 0 failed. `crowd6`: 50 passed, 0 failed |
| [x] Four clients, five races in a row; six clients, twelve races in a row (people only; nothing leaked) | Automated | `soak`: 46 passed, 0 failed. `soak6`: 76 passed, 0 failed. Over the twelve races a device's total memory rose from 1,829 to 1,904 MB; the game's own share moved between 775 and 805 MB and its check passed (TESTING.md, section 4) |
| [x] The sessions repeated with only a small part of the world on each device (`--tight-streaming`) | Automated | On the final code, in a run of their own after the second regression: all four passed (139, 48, 51 and 61 checks, 0 failed). Before the fixes they had passed too |
| [x] One client alone, all nine levels | Automated | 11 passed, 0 failed; 235 seconds, not caught |
| [ ] The Studio-only review tools: the panel, all nine level buttons, every toy, refill, and the switch that keeps them off anywhere else | Automated | 38 passed, 0 failed |
| [x] Screen layout on simulated phones and tablets, six racers in the table | Simulator | Five devices, 18 or 19 passed each, 0 failed. Not real devices |
| [x] How long races of nine levels last against AI racers on each difficulty, and how four kinds of pretend player fare (the young player is new) | Automated (simulation) | Among the AI racers: Gentle 24:33 and 26:10, Normal 9:36 and 9:06, Tough 3:53 and 4:38. Against Gentle the young pretend player won 2 of 3 races, the steady and the quick one 3 of 3, the slow one none; alone, the slow one did not finish in 50 minutes (TESTING.md, section 2) |
| [x] Difficulty with no toys and with bags of toys, every present on every level | Automated (simulation) | Tables in TESTING.md, section 2. Toys on Dasher's and Blitzen's levels stay an open point (section 9) |
| [x] Adversarial clients: teleporting, speed, forged and flooded messages, far-away prompts, OPEN and READY sent at the wrong time, positions that are not numbers | Automated | Passed in `unit`, `play`, `slice` and `release` |
| [x] Test code and review tools kept out of the publish file | Automated | `release`: 38 passed, 0 failed; the build reports 29 scripts, "no test code and no review tools" |
| [x] Built from a clean checkout | Automated | A fresh clone builds the same publish file and the same review file, byte for byte |
| [x] Headquarters and AI racers' looks built in before the final regression | Automated | Yes: both full runs were on code that has them. Their checks passed in run B in `slice` (the start line, six start places, the race clock and the podium; five outfits, "AI" on chest and back, eleven acts), in `rivals1` and `rivals3`, and in the rule test of the outfits |
| [x] Security review of what candidate 4 adds | Review | SECURITY.md, "Release candidate 4" |
| [x] Roblox's current publishing rules researched (candidate 1; not repeated) | Research | PUBLISHING.md |
| [ ] Two independent servers of the published game | Live | **not possible before publishing** (section 5) |
| [ ] Anything on Roblox's servers or a real device | Live | **not done** (section 3) |
| [ ] Anybody playing candidate 4 | People | **not done** (section 4) |

The boxes in the "Done" column of the Automated and Simulator rows are left empty until the final results are written in: a row is done when its result is there.

What these runs do and do not show is set out in [TESTING.md](TESTING.md). The security review is [SECURITY.md](SECURITY.md).

## 2. Before you publish

- [ ] Read the pull request and this page.
- [ ] **Account** (PUBLISHING.md, step 1): age check and creator verification done; 2-step verification on.
- [x] **Play it in Studio.** Done on 23 December 2026: accepted (section 4). What this line asked: open `build/ReindeerRun.rbxlx`, press Play, then READY TO RACE in the game. You race five AI racers. Section 4 has the acceptance walkthrough for candidate 4 and how to jump to any level with the review file. Then **Server & Clients** with 2 players: two people and four AI racers.
- [ ] **Listen to the game.** While you are there, listen for two minutes: the music box, the grab jingle, the warning sound, a toy opening, a power, the shield bursting. Listen on Beacon's level and at the finale too. Every player can switch music and sounds off in Settings. If the music is not pleasant enough to ship, set `VOLUME = 0` near the top of `src/client/Music.luau` and rebuild, or put the id of a Creator Store track in `Config.MUSIC_SOUND_ID`.
- [ ] **Title.** Search Roblox for the exact title (PUBLISHING.md, "Names and characters").
- [ ] **Decide** about the Kids and Select fee only after step 3.13 below.

## 3. Publish privately, then check it live

Build and publish exactly as in PUBLISHING.md, step 2. Leave the audience on **Playtest**. You need two devices and two accounts for most of these; a phone or tablet should be one of them.

| # | Check (Live) | How | What you should see |
| --- | --- | --- | --- |
| 3.1 | The server starts | On a PC, in the game, press **F9**, choose **Server** | A line `[ReindeerRun] v1.0.0-rc4 ready: 9 reindeer levels, room for 6 players, … AI racers on (Gentle, up to 6 racers), lifetime stats this visit only - saving switched off in Config` and no red lines |
| 3.2 | Server size is six | The same line | `room for 6 players`. If it says another number, set it (PUBLISHING.md, step 3) |
| 3.3 | Headquarters and loading | Join on each device | A loading card, then Santa's Race Headquarters: the gateway, the start grid with the AI racers standing on its numbered places, the sign and the two race clocks over the line, a big READY TO RACE button, and Play With Friends, Toy Book, Controls and Settings. Nothing cut off on the phone. **No race starts until you press the button** |
| 3.3a | A race alone | Press READY TO RACE | You are on the start line with five figures in five different outfits, each with "AI racer" under its name and an "AI" bib on its chest and back; a 3-2-1 counts down; the standings list six racers, five of them "AI …" in pale blue; they walk into Comet's meadow, take presents and come back |
| 3.3b | A present, start to finish | Play level one on each device | Every present is near Comet or beyond her (none by the gate). Grabbing wakes her and she chases you. Over the green line an OPEN PRESENT button appears; it opens there. The first toy has a button with a TRY IT bubble. After opening, a banner says LEVEL 1 COMPLETE! and then NEXT: LEVEL 2 - CUPID, and the sparkle trail leads to her way in |
| 3.4 | Two players, one race | The second player joins while the first is racing, and presses READY TO RACE | The same sleigh name under the standings on both screens. **The race is not restarted**: one AI racer disappears, the newcomer starts on the start line at level 1, and the standings show two people and four AI racers. If the sleigh names differ, the second player uses the Roblox menu → Friends → Join |
| 3.4a | Starting together | Two players at headquarters; one presses READY TO RACE | The race clocks beside the start line count down from 20; when the second presses too it drops to 5. If the second never presses, the race starts without them, and they can join it later with the same button |
| 3.5 | Play With Friends | Press it on one device | Roblox's invite window opens; the friend gets the invitation, accepts, and arrives in the same sleigh. On an account that Roblox does not let send invitations, a note says so and suggests joining from the Friends list: that is Roblox's setting doing its job |
| 3.6 | Joining late | A third person joins mid-race and presses READY TO RACE | They race at once, from level 1; another AI racer has made way |
| 3.7 | Leaving and returning | One player closes the game mid-race and rejoins within a minute | They carry on at the level, toys and hearts they had (an AI racer that moved in after 20 seconds gives the place back) |
| 3.8 | The world arrives in time | On the phone, walk from the village to the far end of each of the nine territories (Starlight Summit is the deepest) | No "gameplay paused" overlay for more than a moment; the reindeer and presents are there when you arrive; the arrow always points somewhere sensible; AI racers do not pop in and out in front of you |
| 3.9 | Speed on a real phone | Roblox menu → Settings → turn on **Performance Stats** | Frame rate while running through a territory with AI racers about, and on Starlight Summit while Beacon's light sweeps. Below about 25: tell me the device and the number. Note whether "Fewer effects" switched itself on (Settings at headquarters) |
| 3.10 | Touch controls | Play a level on the phone | READY TO RACE, the grab button and OPEN PRESENT easy to hit; power buttons beside the right thumb, each with its state in words and no key caps; nothing under the thumbstick, the jump button or the chat |
| 3.10a | Name tags | Stand at headquarters with the AI racers on the line, then follow one into a territory | Every name can be read; none covers another; none shows through a wall or a building; none runs through the row of level numbers at the top; far-away tags fade out |
| 3.11 | Movement checks are quiet | After two races, F9 → Server → the newest `[ReindeerRun] sleigh …` line | It ends `Too fast: 0/0`. Any other numbers mean the game thought an honest player ran too fast: tell me the numbers and what the connection was like |
| 3.12 | Chat | Type in Roblox's chat on an account allowed to chat | Messages appear as in any Roblox game; a restricted account cannot chat |
| 3.13 | A child's own account | PUBLISHING.md, step 6 (needs the game public, so do it after section 5) | Whether the child can open the game, with or without the parent's Allow |

- [ ] All of 3.1 to 3.12 (with 3.3a, 3.3b, 3.4a and 3.10a) done. Anything that failed is written down with the device and the exact message.

## 4. People

Two things, in this order: your own acceptance walkthrough of candidate 4 in Studio (below), then at least two whole races with two or more people, one of them a child who has not seen the game. Watch without helping.

### Result: accepted on 23 December 2026

The owner played candidate 4 in Roblox Studio on 23 December 2026 and reported: **"RC4 owner acceptance passed - approved for v1.0 release."** All 12 categories on the owner's acceptance form passed. The owner finished a whole nine-level race in about nine minutes. Approved by name: Beacon, headquarters, the AI racers' appearance, the magic toys, finding the way, the territory sizes, the victory celebration and the rematch. On difficulty: one AI racer reached level 7 while most of the others were still on levels 2 and 3, and the owner is comfortable with that for the first release. **A feature freeze is in effect:** no change to difficulty, no new features, the approved build kept as it is, and only genuine release blockers found in live testing are fixed.

This is one adult playing in Studio (kind: People). It is not a child playing, and not the game on Roblox's servers or on a real phone: those are still to come (the live checks, and section 4's races with other people).

The walkthrough below is what was offered for that test; it is kept as the record of what changed since candidate 3. Your form had 12 categories where this table has 15 rows; your own words above are the result.

### Owner acceptance walkthrough for candidate 4

What you approved in candidate 3 is not asked again here. This is what changed since. The left column is what to do; the right is what to look for. Nobody has played any of it: everything the developer can say rests on automated runs in Studio (section 1), and none of those can say whether it is clear, fair or exciting.

Start in the game file (`build/ReindeerRun.rbxlx`, Play, READY TO RACE) for rows 1 to 5. Use the review file for rows 6 to 13, so that you need not win eight levels to meet Beacon (see "Jumping to any level" below). Rows 14 and 15 are a whole race in the game file.

| # | Do | Look for |
| --- | --- | --- |
| 1 | **Headquarters.** Arrive and look round before pressing anything | A gateway, a start grid with a chequered line and places numbered 1 to 6, a sign over the line, two race clocks you can read from the line and from behind it, a podium with three heights marked 1, 2, 3, bunting, a plate at every territory's way in. Does it read as one place, and as a race? Is the sign clear of the countdown panel? |
| 2 | **AI racers.** Look at the five on the grid, then follow one into a territory | Five different outfits (a skater, an elf, a sledge racer, a candy cane, a snowball puffer), each in its own colour, "AI" on chest and back. Name tags on plates with "AI racer" on a second line; none through a wall, none over another, none through the level row at the top, fading with distance. Standing, walking, running, carrying, casting, a jump for joy, a stumble when caught |
| 3 | **The new buttons.** Open your first present and press the button it gives | A TRY IT bubble on the first button. The four states in words: READY; ON! while it works; a bar and the seconds while it rests (not over the key letter); and a reason when it cannot be used: NO SPARKS, IT IS ASLEEP, CHASE ONLY. Sparks as tokens beside the hearts while you carry a present. Something happens on the button the moment you press it. The AUTO strip is big enough to read |
| 4 | **From one level to the next.** Open a present and keep walking | "LEVEL 1 COMPLETE!", then "NEXT: LEVEL 2 - CUPID" with the place and what she is known for. Play does not stop. The sparkle trail leads round walls and round the podium by a way you can walk, and a column of light stands at the next way in. Was it ever unclear where to go? |
| 5 | **The chase warning.** Take a present and run | The warning is on the screen with an arrow towards the reindeer, not hidden behind the present you carry |
| 6 | **Nine levels and their order.** In the review file, visit each in turn | Comet, Cupid, Prancer, Donner, Vixen, Dasher, Blitzen, Dancer, Beacon. This is not the order you proposed (section 9). Does the difficulty rise sensibly? Do the seven territories you approved still feel large enough now that they are a quarter narrower? |
| 7 | **Prancer's fairground** (level 3) | A fence with turnstiles, a midway between hedges, the carousel square where he naps, market stalls, a big top, a carousel. Quick little pounces one after another: is each one announced in time to leave the ring? Is it right for a third level? |
| 8 | **Dasher in the cave** (level 6), **Blitzen** (7), **Dancer** (8). Try each with no toys, then with toys | The same territories and moves as candidate 3's levels 5, 6 and 7, with new numbers. Dasher and Blitzen charge much more often than you saw, each charge with a longer warning. With no toys: are there too many dodges, or is each one fair? With toys: do two button presses still get you home by themselves? Are the red and gold presents on these two levels still worth trying, or hopeless? |
| 9 | **Beacon: the light** (level 9; in the review file do not press ALL MAGIC TOYS for this row) | Starlight Summit: the ridge, the ice bridges, standing stones, crystal spires, ice caves, his plateau, the North Star, northern lights overhead. Take a present. His antlers brighten for about a second, then a beam sweeps slowly, with a patch of light on the ground. Is the warning long enough? Can you tell where the light is? Stand behind rock or a spire: it should not find you. Stand in the open on the far side of a crevasse: it should |
| 10 | **Beacon: the mark and the charge** | Let the light find you. A steady gold star over you for a few seconds; no heart and no present lost. Hide in an ice cave while marked: it should not hide you. A lane of light for about a second, then the charge, aimed at where you stood; it should cross a crevasse. Step out of the lane: it should miss. Is it fair? Is anything frightening, or does anything flash? Try it again with "Fewer effects" on: the patch should be flat with no glow |
| 11 | **Beacon: bringing a present home.** Try a green present with no toys, then with toys; then a red or a gold one with toys | A green present, beside his bed, should be possible with no toys, and not automatic with them. His red and gold presents are meant for racers with toys: they should be the hardest prizes in the game, not hopeless. This is the hardest level and the one nobody has played: say whether it is too hard, too easy or right |
| 12 | **The finale.** Open one of Beacon's presents in the safe zone | "BEACON IS BEATEN!" and your win on the screen; the northern lights over the village; a gold CHAMPION star over you; the podium; more and bigger fireworks on the winner's own screen than the other racers see; confetti. Does it feel different from finishing an ordinary level, and like winning? |
| 13 | **Results and RACE AGAIN** | The results card: winner, standings, race time, your own race (reindeer beaten, toys found, hearts lost, one or two lines on what you did well). RACE AGAIN is the one big button and nothing of ours is over or under it. Press it: back at headquarters, equal again |
| 14 | **Gentle.** Play a whole race in the game file as slowly as a young child might | An AI racer that gets ahead of you should stop for a long look at each new toy (half a minute or more). Do you catch up? Could a younger child finish nine levels, and win sometimes? You have not approved the difficulty: this row is where you do, or say what to change |
| 15 | **How long a race is** | Note the race time on the results card. Is a nine-level race the right length for the children? It ends by itself at 50 minutes |

What the automated runs measured for rows 11, 14 and 15, with pretend players and not people (TESTING.md, sections 1 and 2). **Row 11:** with no toys, Beacon's green presents come home in 70 of 96 goes, his red in 24 of 84 and his gold in 13 of 60; with a typical handful of toys a pretend runner brings home 32 of his 40 presents. **Row 14:** against Gentle the young pretend player won two of three races and was second in the third; the slow one won none (sixth, fourth and sixth), and alone it did not finish nine levels in 50 minutes, caught 80 times. **Row 15:** a race that a pretend person wins takes 4 to 10 minutes; a Gentle race that an AI racer wins against a slow person takes 19 to 26 minutes.

Then tell me, for each row: good, needs work, or a release blocker. Only release blockers are fixed before publishing (section 10).

### Jumping to any level (Studio only)

Build the review file: `python tools/build_place.py --review`, and open `build/ReindeerRun-review.rbxlx` in Studio. Press Play. A small panel on the left has nine buttons, one for each level, named after the reindeer; the last is Beacon's and is marked "(final boss)". A press puts you at the way in to that territory (the first press at headquarters starts the race). **ALL MAGIC TOYS** gives every power at full strength and **REFILL MAGIC + HEARTS** makes the buttons, sparks and hearts ready again. **F2** hides the panel.

The race rules go on working: the reindeer still chases, and a present still has to be brought over the safe line. With every toy at full strength the reindeer are far easier than they are in a race, so judge difficulty without ALL MAGIC TOYS, or in the game file.

**Never publish the review file.** The file you publish, `build/ReindeerRun.rbxlx`, does not contain the panel or its code: the build leaves the `Review` folders out and refuses to finish if a trace is found, and the `release` suite checks the built file again.

### With other people

- [ ] **Headquarters.** Did every player understand where they were and press READY TO RACE without being told? Did anybody feel rushed into a race, or kept waiting?
- [ ] **Toys.** After the first toy, did the children press its button? Could they say what READY, ON! and the resting bar mean? Did anybody press a button that said NO SPARKS and understand why nothing happened?
- [ ] **From level to level.** Did anybody not know where to go next?
- [ ] Which reindeer was too easy or too hard? Was a warning ever too late to dodge? Was Prancer too busy for a third level?
- [ ] **Beacon.** Did the children understand the light without being told? Did they find the shadows and the ice caves? Was being marked exciting or upsetting? Did anybody beat him, and how many tries did it take?
- [ ] Did anyone lose a heart in a way that felt unfair?
- [ ] Did the winner feel they had earned it, or had a lucky toy decided it? Did the finale feel like a reward?
- [ ] Was anything frightening, confusing or boring? Was a nine-level race too long for anybody?
- [ ] **The AI racers.** Still fun to race? Could every name be read? Did any AI racer do something silly (stand still for ages when it was not ahead, walk into a wall, ignore a reindeer)?
- [ ] **Difficulty.** The game ships on Gentle. Too easy for the children: set `Config.RIVAL_DIFFICULTY = "Normal"`. For yourself try Normal or Tough. Each of the five also has its own line of habits in `Config.RIVAL_ROSTER`.

Levels, powers and chances are all numbers in `src/shared/Config.luau`; tell me what was wrong and by how much.

## 5. Go public

Only when sections 3 and 4 are done and you are content.

- [ ] Content-ratings questionnaire filled in truthfully; result is Minimal or Mild (PUBLISHING.md, step 4).
- [ ] Icon, thumbnails, title and description uploaded from `release/` (PUBLISHING.md, "The listing").
- [ ] Private servers allowed and free; server size still six.
- [ ] Audience set to **Public**.
- [ ] **3.13:** try a child's account.
- [ ] **Independent servers (Live).** Create a free private server from the game's page and join it on one device while another device presses Play on the public game. Expected: two different sleigh names (the private one says `Private`), two separate races that do not affect each other, nobody moved from one to the other. This is the first time two servers of this game exist at once; it cannot be tested before the game is public.
- [ ] **Full server (Live), when you have seven people:** the seventh is put in a new server by Roblox, with its own race. Until that has been seen, it is Roblox's documented behaviour, not something this game has shown.

## 6. Updating the live game

1. `git pull`, then `python tools/studio_test.py release` (three minutes) and `python tools/build_place.py`.
2. Open `build/ReindeerRun.rbxlx` in Studio, **File → Publish** to the existing experience.
3. Creator Hub → the experience → **Restart servers for updates** (running races finish on the old version otherwise; a restart ends them).
4. Join, press F9, choose Server, and read the version in the first `[ReindeerRun]` line.

Never publish `build/ReindeerRun-test.rbxlx`. The build prints which file is which, and the `release` test checks the right one.

## 7. Rolling back

From quickest to slowest:

1. **Take it private.** Creator Hub → Audience → **Playtest**, then **Shut down all servers**. Nobody outside your testers can join. Use this first if something is wrong for children.
2. **Previous version.** Creator Hub → the experience → Places → the place → **Version history** → choose the version before the bad one → restore it, then restart servers.
3. **From the repository.** `git checkout <tag>`, build, publish over the top, restart servers. Tags: `v1.0.0-rc4` (this candidate), `v1.0.0-rc3` (the one you played last: seven levels, Nova in the cave, the old screen), `v1.0.0-rc2` (presents all over the territory, opening at your own toy chest, a menu instead of headquarters), `v1.0.0-rc1` (smaller territories, no AI racers), `v0.6` and `v0.5-alpha` (the family test versions). **Do not make v0.6 or v0.5 public:** they contain the server-gathering system, which moves players between servers, and the Rudolph name. They are safe as private playtest versions only.

While saving is off, no rollback can lose player data: there is none. Once saving is on, a rolled-back game will show but never write records made by a newer version (tested against the pretend store).

## 8. Saving the Toy Book (after launch, not before)

Saving stays off for launch. To verify it against Roblox's real storage without risking anyone's data:

1. Publish the build to a **second, private** experience used only for this. In `Config.luau` set `SAVE_LIFETIME_STATS = true` for that build only (do not commit it).
2. Play a race there, open two presents, leave. Server log on joining must say `lifetime stats saved between visits`.
3. Creator Hub → that experience → **Data stores manager** → `ReindeerRunLifetimeV1` → key `u<your user id>`: counters for what you did, and `_v` = 2.
4. Rejoin: the Toy Book shows the toys. Leave and rejoin within five seconds, three times: nothing lost, nothing doubled.
5. While in a race, press **Shut down all servers** in the Creator Hub, rejoin: what you had earned up to that moment is there.
6. Edit your record in the data stores manager: delete `_v`. Rejoin, earn something, leave: `_v` is back and your numbers are intact (an old record brought up to date).
7. Set `_v` to 9. Rejoin: the Toy Book shows your numbers, the server log warns that the record is from a newer version, and after leaving the record is unchanged.
8. Join the same account from two devices (Roblox will drop the first): nothing lost.
9. Watch the server log for any line about the Toy Book not being loaded or saved.

What this cannot show: storage failures and slow responses, which only the pretend store can stage (24 rule tests cover them). If steps 2 to 9 pass, switch saving on in the real game in its own update, and keep the log open for the first day. If any step fails, leave it off.

## 9. Known limitations at release

Still true from candidate 3:

- Not yet run on Roblox's servers or on a real phone in this version, and not yet played by people (sections 3 and 4).
- Young children's accounts may not be able to open a public game until Roblox's Kids and Select evaluation is passed, unless a parent's Allow works (PUBLISHING.md).
- The Toy Book and trophies last for one visit until saving has been verified.
- A modified client can gain a small speed advantage or walk through scenery (SECURITY.md, "What is not solved").
- A connection that freezes for more than about two and a half seconds while a present is being carried costs the present and a heart, as if caught. Shorter freezes are forgiven.
- The music and sounds are simple.
- A game controller has only basic buttons (X opens a present, Y is READY TO RACE, L1 and R1 are the first two powers); the screen does not show them and they have not been tried with a controller. Keyboard and touch are the tested ways to play.
- **AI racers:** how good they are is one setting for the whole game, built into the file (Gentle); players cannot choose it, and a choice for private servers was considered and not added. They are simple figures, not Roblox avatars; they walk and run but do not jump; people walk through them.
- **The first screen.** How long READY TO RACE takes to appear on a real phone is not known (section 3.3).
- **The review panel** (section 4, "Jumping to any level") exists only in the separate review file and only in Studio. It has been pressed by automated tests, not by a person.
- **Swift** adds very little speed by design (2% for one toy, 8% for all four). It is shown by a streak and a chip; nobody will see it in the running itself.
- A seventh player in a server (only possible if server size is not six) waits for the next race.

New in candidate 4, or changed by it. **These were written before the owner's acceptance test.** The owner has since played candidate 4 and approved it for release as it is (section 4), so where a line below says something is for the owner to judge or is not approved, it has been judged and accepted for the first release. They stay here as the record of what differs from candidate 3 and of what the measurements say. Still true of every one: no child has played candidate 4, and nothing has run on Roblox's servers or a real phone.

- **Only the owner has played against Beacon** (and approved him). His light, his mark and his charge have been through rule tests and one automated session. Whether he is exciting, fair, too hard or too easy for the family's ages, and whether a child understands the light without being told, only people can say. His numbers are in his entry in `Config.LEVELS` (`beam`, `charge`, `speed`, `magic`).
- **The level order is not the one you proposed.** You proposed Dasher, Dancer, Prancer, Vixen, Comet, Cupid, Donner, Blitzen and then the boss, as a provisional order. The game has Comet, Cupid, Prancer, Donner, Vixen, Dasher, Blitzen, Dancer, Beacon, so that every territory you approved keeps the reindeer and the difficulty you approved; only the cave needed a new owner, the one new ordinary territory comes early, and Beacon is last. **A decision for you.** To change it, reorder the entries in `Config.LEVELS`: that one change is all the game needs. But each reindeer's numbers were tuned for its place in the order, so every level would have to be measured again (the `map` check and the difficulty tables), and the full regression run again.
- **Territories are about a quarter narrower than the ones you approved.** Nine wedges share the circle that seven shared (GAME-DESIGN.md, "The world"). The seven old territories are as deep as they were and have the same walls, hiding places and landmarks; there is less room from side to side. Loose scenery was cut by about a fifth in each. Whether they still feel large enough is yours to say. Making them wider would need a bigger village circle, which lengthens every walk and means laying out and measuring every territory again.
- **Red presents on Dasher's and Blitzen's levels are harder than in candidate 3.** With no toys a pretend player brings a red present home in 33 of 84 goes on Dasher's level (the cave had 65) and in 24 of 84 on Blitzen's (it was 59): about half as often. Gold is about the same (29 of 60 from 35, and 25 from 21) and green a little easier (63 of 96 from 54, and 74 from 65). Green presents on every level still come home for a pretend player with no toys; the `map` check fails otherwise. On the eight levels before the boss the check allows one in twenty red and gold places to be out of reach without toys. Six of the 192 are: one on Vixen's level, two on Dasher's and three on Blitzen's. All six come home with toys.
- **Beacon's red and gold presents are meant for racers with toys.** The `map` check counts them by themselves: each must come home for a pretend player who has toys and uses them, and they are not held to the one in twenty. His green presents, beside his bed, must come home with no toys, like every level's. The developer measured his level the other way round at first (red easier than green) and moved the first search of a chase, and later three of his green presents, until the green presents were the fairest. The final measure with no toys: green 70 of 96 goes, red 24 of 84, gold 13 of 60. Eleven of his 24 red and gold places come home only with toys.
- **Two new territories nobody has walked.** Prancer's fairground and Beacon's summit were drawn for candidate 4. Six of the seven older ones are still candidate 2's plans (stretched for candidate 3, narrowed now); Comet's meadow was drawn afresh for candidate 3.
- **Dasher and Blitzen charge much more often than the levels you approved**, each charge with a longer warning; Dancer rests a little longer; toy magic wears off sooner on the last four levels (GAME-DESIGN.md, "The reindeer", has the table against candidate 3). This is the answer to candidate 3's open point that a handful of toys made two late levels nearly automatic: two button presses should no longer cover a whole run home, while a racer with no toys gets more dodges, and easier ones. Some numbers are easier than you played and some are harder. Nobody has played the result. (Giving those two levels one spark instead of two was tried first, measured, made no difference, and was dropped: every present holds two sparks.) What the tables measured afterwards is in the figures under this list: the point is only partly answered.
- **Gentle** (approved by the owner for the first release; not yet tried by a young child). Gentle AI racers now wait much longer when they are ahead of every person (half a minute to a minute for every level ahead, two and a half minutes at most). A much longer wait still was tried first (twice the patience, up to four minutes): it stretched a race to over half an hour without helping the slowest pretend player, who is held back by being caught, not by the AI racers, so the moderate setting was kept. Whether Gentle gives a younger child a reasonable chance over nine levels has not been tried with a child. If the children never win, or always win, the levers are in `Config.luau` (`RIVAL_...`); if a child is caught too often to finish, the lever is the reindeer, not the AI racers.
- **A nine-level race is longer.** The time limit is 50 minutes (it was 25). A race that reaches it has no winner and no finale. Whether a whole race is too long for a young child is for the playtest.
- **The new screen has been seen only by automated checks** in Studio and in Studio's Device Simulator. The defects listed in candidate 3 are fixed there; whether a child reads READY, ON! and NO SPARKS as meant, and how the buttons sit under a thumb on a real phone, is not known.

**The difficulty figures for this candidate.** All are simulations with pretend players (TESTING.md, sections 1 and 2), not people.

- **Out of reach without toys:** six of the 192 red and gold places on the eight levels before the boss (one on Vixen's, two on Dasher's, three on Blitzen's), and eleven of Beacon's 24. All of them come home with toys; one of Beacon's red places only with the Mythic toy.
- **Gentle:** the young pretend player won two of three races against Gentle and was second in the third, with eight levels done. The steady and the quick one won all three. The slow one won none, with one, four and two levels done when an AI racer finished after 19 to 25 minutes. Alone, the slow one did not finish nine levels in 50 minutes and was caught 80 times. Three races each is few.
- **A typical handful of toys** (Zoom 1, Dash 1, Decoy 1, Swift 2), presents home of 40, for a beginner and a practised pretend runner: Dasher's level 31 and 34 (the cave level had 39 and 38 in candidate 3), Blitzen's 39 and 31 (38 and 34), Dancer's 20 and 15, Beacon's 32 and 32. So Dancer and Beacon are not automatic with toys, the cave level came down, and Blitzen's came down for one pretend runner and not for the other. That point of candidate 3 stays open.
- **How long a race lasts:** a race that a pretend person wins takes 4 to 10 minutes. A Gentle race that an AI racer wins against a person who is far behind takes 19 to 26 minutes; a Normal one 7 to 11 and a half; a Tough one 4 to 5. The longest race that anybody won was 26 minutes 10 seconds, about half of the 50-minute limit.
- **Beacon's green presents against his red ones:** with no toys, green 70 of 96 goes, red 24 of 84, gold 13 of 60 in the final run. In the first full run, before three of his green presents were moved, green was 52 of 96 with red and gold as now. The measurements made before his first search was moved are not among the final logs.
- **Size:** 14,194 parts in the world (12,297 in candidate 3), 529 lights, and 17,658 objects on the server in the first full run (15,094 in candidate 3). Frame rates could not be read in the final run: every client window was behind another program. Nothing has been measured on a real phone.

- **The longer Gentle wait that was tried and dropped** measured 36 to 38 minutes for a race of the five AI racers among themselves, and the slow pretend player still won none (tuning runs of 22 December; that log is not among the final ones).

- **Seen in candidate 4's pictures and not changed** (small; none hides a control):
  - On Beacon's bright snow the lane his charge will take looks gold, while the warning on the screen says "STOMP! Leave the red lane!" as it does for the other chargers, whose lanes do look red. The lane is the same colour on every level.
  - The line at the bottom of the screen, "RUN back over the green line!", is red on a dark see-through bar and is harder to read over Beacon's bright snow than anywhere else.
  - The gold "CHAMPION" words over the winner on the podium are small, and name tags of racers standing behind can sit across them.
  - On the level-complete card the words "LEVEL 1 COMPLETE!" appear twice, once on the banner above and once on the card.
  - The picture session could not show Vixen's woods and Dasher's cave from its staged cameras: those views were empty ground, because a camera placed far from its player looks at a part of the world that device has not been sent. Players' own views are not affected (the `--tight-streaming` sessions check that); the pictures simply have no frame of those two territories.

- **The pictures are candidate 4's, and are staged.** `docs/demo-storyboard.jpg`, `docs/demo-phone.jpg` and the eight thumbnails in `release/art/` were retaken on 22 December 2026 from an automated session with plain test figures. The icon and the two logos are unchanged (the icon is a close view of Comet). There is still no video.

## 10. The shortest responsible path to public release

In order. Steps marked **owner** can only be done by you: they are play, judgement, account actions or publishing. Nothing on this path needs Robux unless you choose the Kids and Select evaluation (PUBLISHING.md, step 7), and that is decided after step 9, not before.

1. **Owner: play candidate 4 in Studio.** **Done, 23 December 2026: accepted, approved for the 1.0 release** (section 4).
2. **Developer: fix only release blockers.** **None was reported; the feature freeze is in effect.** Nothing else is added or changed. Every fix is followed by the regression (`python tools/studio_test.py all`; `rc` for the candidate that is published).
3. **Owner: merge pull request 1** when content. Nobody else merges.
4. **Owner: account checks** (PUBLISHING.md, step 1): age check and creator verification done, 2-step verification on.
5. **Owner: publish privately**, audience **Playtest** (PUBLISHING.md, step 2), and set the server size to six (step 3).
6. **Owner: the live checks 3.1 to 3.12** in section 3, on two devices, one of them a phone. This is the first time the game runs on Roblox's servers and on a real phone. Anything that fails goes back to step 2.
7. **Owner: the content-ratings questionnaire, the listing, the icon and the thumbnails** (PUBLISHING.md, step 4 and "The listing"; section 5).
8. **Owner: set the audience to Public** (PUBLISHING.md, step 5). From here strangers can join.
9. **Owner: the two checks that only a public game allows:** a child's own account (3.13; PUBLISHING.md, step 6) and two independent servers (section 5).
10. **Owner: watch the server log the first day** (F9, Server; section 3.11 says what to read) and pass on anything unexpected. Rolling back is section 7; the quickest way is to set the audience back to Playtest.

**The file to publish is the build you approved.** It is `build/ReindeerRun-rc4-approved.rbxlx`, a byte-for-byte copy of the tested build of the tag `v1.0.0-rc4` (`python tools/build_place.py` at that tag makes the same file again; its SHA-256 begins `3dee3ed8`). Studio writes a file out again in its own form when you save, so do not save over it and do not publish a copy that Studio has saved: publish straight from the freshly opened file (PUBLISHING.md, step 2). The game's own first log line will say `v1.0.0-rc4`: that is the approved build, and it is what section 3.1 expects. Giving the build the number 1.0.0 would mean building a different file from the one you approved, so it has not been done.

Saving stays off through all of this. It is verified afterwards, in a private copy, by section 8, and switched on in an update of its own.

This path does not wait for races with other people and a child (section 4, "With other people"). They can be played at any step from 1 on, and the private game of step 6 is the first place to play them on real devices. Until a child has played, nobody can say the game is right for children.
