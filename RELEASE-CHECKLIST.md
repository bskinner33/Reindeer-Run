# Reindeer Run 1.0 — release checklist

For the owner. Work down the page. Each line says what kind of evidence it is, because they are not equally strong:

- **Automated** — tests run by the developer in Roblox Studio on one Windows PC: a real Studio server with two to six real Roblox clients, or the rule engine with a fake clock.
- **Simulator** — the same, with the clients inside Studio's phone and tablet simulator. Real screen shapes and touch controls, but this PC's speed and network.
- **Live** — the published game on Roblox's own servers and real devices. Only you can do these.
- **People** — somebody playing. Only people can say whether it is fun or clear.

**Where things stand (22 December 2026, release candidate 3):** everything marked Automated and Simulator below has been done; what passed and the one check that needed a second run are in the table. **Nothing marked Live has been done.** You played candidate 2 in Studio; racing the AI racers stayed, and the rest was redesigned: candidate 3 has bigger territories in which every present is guarded, presents that open where you stand once you are safe, Santa's Race Headquarters with a READY TO RACE button, and toy powers that can be found and seen. **Nobody has played candidate 3.** The game has never run on Roblox's servers, never on a real phone. It is a release candidate, not a finished release, until section 3 is ticked.

## 1. Done by the developer

All on one Windows 11 PC in Roblox Studio, in one run on the night of 21 to 22 December 2026, on the game code of this candidate. The run before it found a fault in the game (racers could walk into the back of the winners' podium), which was fixed; TESTING.md, "What failed on the way", has that and the test faults.

| Done | Kind | Result |
| --- | --- | --- |
| [x] Rule tests: race rules, AI racers, saving and trophies, the test switch | Automated | 129 passed, 0 failed |
| [x] **Every territory's plan and every present**: no gap, crawl-through or sledge run blocked; pretend players take each of the 280 presents and run home; none can be taken without a chase; every green one comes home without toys | Automated (simulation) | 5 passed, 0 failed. Two gold places came home only with toys (section 9) |
| [x] The publish file: no test code, no review tools, one reader of players' messages, none of the unwanted services, saving off, then attacked by two clients | Automated | 38 passed, 0 failed |
| [x] **A new player's first minutes**: headquarters, READY TO RACE, the start, a guarded present, the escape, OPEN PRESENT, the first toy and its button, on to the second reindeer, with five AI racers | Automated | 67 passed, 0 failed |
| [x] **Every toy power** used on a real client and measured, with what the screen shows | Automated | 57 passed, 0 failed |
| [x] **One person and five AI racers**: a whole race that an AI racer wins by itself, then a rematch | Automated | 44 passed, 0 failed |
| [x] **Three people and three AI racers**: arriving in a running race, dropping out, coming back, a person winning | Automated | 59 passed, 0 failed |
| [x] **Six people, no AI racers**; one leaves and an AI racer fills in | Automated | 30 passed, 1 failed in the run: the first player's device gave no picture of its screen when the test asked, 1.5 seconds into the lobby (a fault of the test's timing; every later check passed). The test now waits for the screen; run again twice: 31 passed, 0 failed both times. The three other sessions that share that test code were run again too: 59, 44 and 43 passed, 0 failed |
| [x] Two people and four AI racers, five races in a row, nothing leaked | Automated | 43 passed, 0 failed |
| [x] Two clients, a whole people-only game with headquarters, streaming, cheating attempts, rematch | Automated | 131 passed, 0 failed |
| [x] Screen layout with six racers in the table, on the PC window and eleven modelled screens | Automated | 38 passed, 0 failed |
| [x] Three clients; four clients; six clients, a full server (people only) | Automated | 45, 48 and 50 passed, 0 failed |
| [x] Four clients, five races in a row; six clients, twelve races in a row (people only; nothing leaked) | Automated | 46 and 76 passed, 0 failed |
| [x] The two- and four-client games and the one- and three-person games with AI racers, with only 110 studs of the world on each device | Automated | 130, 48, 44 and 59 passed, 0 failed |
| [x] One client alone, all seven levels | Automated | 9 passed, 0 failed (182 seconds, not caught) |
| [x] The Studio-only review tools: the panel, all seven level buttons, every toy, refill, and the switch that keeps them off anywhere else | Automated | 34 passed, 0 failed |
| [x] Screen layout on five simulated phones and tablets, six racers in the table | Simulator | all five passed (16 or 17 checks each, 0 failed) |
| [x] How long races against AI racers last on each difficulty, and how three kinds of pretend player fare | Automated (simulation) | TESTING.md, "How fast the AI racers are" |
| [x] Difficulty with no toys and with three bags of toys, every present on every level | Automated (simulation) | TESTING.md, "Difficulty tables"; two open questions in section 9 |
| [x] Adversarial clients: teleporting, speed, forged and flooded messages, far-away prompts, OPEN and READY sent at the wrong time, positions that are not numbers | Automated | in the rule tests, `play`, `slice` and `release` above |
| [x] Test code and review tools kept out of the publish file | Automated | checked by the build and by `release` |
| [x] Built from a clean checkout | Automated | a fresh clone of the committed code builds the same publish file, byte for byte |
| [x] Security review of what candidate 3 adds | Review | SECURITY.md |
| [x] Roblox's current publishing rules researched (candidate 1; not repeated) | Research | PUBLISHING.md |
| [ ] Two independent servers of the published game | Live | **not possible before publishing** (section 5) |
| [ ] Anything on Roblox's servers or a real device | Live | **not done** (section 3) |
| [ ] Anybody playing candidate 3 | People | **not done** (section 4) |

What these runs do and do not show is set out in [TESTING.md](TESTING.md). The security review is [SECURITY.md](SECURITY.md).

## 2. Before you publish

- [ ] Read the pull request and this page.
- [ ] **Account** (PUBLISHING.md, step 1): age check and creator verification done; 2-step verification on.
- [ ] **Play it in Studio.** Open `build/ReindeerRun.rbxlx`, press Play, then READY TO RACE in the game. You race five AI racers (section 4 has what to look for). Then **Server & Clients** with 2 players: two people and four AI racers.
- [ ] **Listen to the game.** While you are there, listen for two minutes: the music box, the grab jingle, the warning sound, a toy opening, a power, the shield bursting. Every player can switch music and sounds off in Settings. If the music is not pleasant enough to ship, set `VOLUME = 0` near the top of `src/client/Music.luau` and rebuild, or put the id of a Creator Store track in `Config.MUSIC_SOUND_ID`.
- [ ] **Title.** Search Roblox for the exact title (PUBLISHING.md, "Names and characters").
- [ ] **Decide** about the Kids and Select fee only after step 3.13 below.

## 3. Publish privately, then check it live

Build and publish exactly as in PUBLISHING.md, step 2. Leave the audience on **Playtest**. You need two devices and two accounts for most of these; a phone or tablet should be one of them.

| # | Check (Live) | How | What you should see |
| --- | --- | --- | --- |
| 3.1 | The server starts | On a PC, in the game, press **F9**, choose **Server** | A line `[ReindeerRun] v1.0.0-rc3 ready: 7 reindeer levels, room for 6 players, … AI racers on (Gentle, up to 6 racers), lifetime stats this visit only - saving switched off in Config` and no red lines |
| 3.2 | Server size is six | The same line | `room for 6 players`. If it says another number, set it (PUBLISHING.md, step 3) |
| 3.3 | Headquarters and loading | Join on each device | A loading card, then Santa's Race Headquarters: the start line with the AI racers standing on it, a big READY TO RACE button, and Play With Friends, Toy Book, Controls and Settings. Nothing cut off on the phone. **No race starts until you press the button** |
| 3.3a | A race alone | Press READY TO RACE | You are on the start line with five figures, each with "AI racer" under its name and "AI" on its back; a 3-2-1 counts down; the standings list six racers, five of them "AI …" in pale blue; they walk into Comet's meadow, take presents and come back |
| 3.3b | A present, start to finish | Play level one on each device | Every present is near Comet or beyond her (none by the gate). Grabbing wakes her and she chases you. Over the green line an OPEN PRESENT button appears; it opens there. The first toy has a button, and the game asks you to press it |
| 3.4 | Two players, one race | The second player joins while the first is racing, and presses READY TO RACE | The same sleigh name under the standings on both screens. **The race is not restarted**: one AI racer disappears, the newcomer starts on the start line at level 1, and the standings show two people and four AI racers. If the sleigh names differ, the second player uses the Roblox menu → Friends → Join |
| 3.4a | Starting together | Two players at headquarters; one presses READY TO RACE | The clock over the start line counts down from 20; when the second presses too it drops to 5. If the second never presses, the race starts without them, and they can join it later with the same button |
| 3.5 | Play With Friends | Press it on one device | Roblox's invite window opens; the friend gets the invitation, accepts, and arrives in the same sleigh. On an account that Roblox does not let send invitations, a note says so and suggests joining from the Friends list: that is Roblox's setting doing its job |
| 3.6 | Joining late | A third person joins mid-race and presses READY TO RACE | They race at once, from level 1; another AI racer has made way |
| 3.7 | Leaving and returning | One player closes the game mid-race and rejoins within a minute | They carry on at the level, toys and hearts they had (an AI racer that moved in after 20 seconds gives the place back) |
| 3.8 | The world arrives in time | On the phone, walk from the village to the far end of each of the seven territories (they are nearly twice the size they were in candidate 2) | No "gameplay paused" overlay for more than a moment; the reindeer and presents are there when you arrive; the arrow always points somewhere sensible; AI racers do not pop in and out in front of you |
| 3.9 | Speed on a real phone | Roblox menu → Settings → turn on **Performance Stats** | Frame rate while running through a territory with AI racers about. Below about 25: tell me the device and the number. Note whether "Fewer effects" switched itself on (Settings at headquarters) |
| 3.10 | Touch controls | Play a level on the phone | READY TO RACE, the grab button and OPEN PRESENT easy to hit; power buttons under the right thumb; nothing under the thumbstick, the jump button or the chat |
| 3.10a | Name tags | Stand at headquarters with the AI racers on the line, then follow one into a territory | Every name can be read; none covers another; none shows through a wall or a building |
| 3.11 | Movement checks are quiet | After two races, F9 → Server → the newest `[ReindeerRun] sleigh …` line | It ends `Too fast: 0/0`. Any other numbers mean the game thought an honest player ran too fast: tell me the numbers and what the connection was like |
| 3.12 | Chat | Type in Roblox's chat on an account allowed to chat | Messages appear as in any Roblox game; a restricted account cannot chat |
| 3.13 | A child's own account | PUBLISHING.md, step 6 (needs the game public, so do it after section 5) | Whether the child can open the game, with or without the parent's Allow |

- [ ] All of 3.1 to 3.12 (with 3.3a, 3.3b, 3.4a and 3.10a) done. Anything that failed is written down with the device and the exact message.

## 4. People

Play at least two whole races with two or more people, one of them a child who has not seen the game. Watch without helping.

- [ ] **Headquarters.** Did every player understand where they were and press READY TO RACE without being told? Did anybody feel rushed into a race, or kept waiting?
- [ ] **The territories.** Did getting a present feel like an adventure: going in, choosing one, waking the reindeer, getting away? Or like a long walk? Was any territory empty, samey or confusing to find the way out of? Did anybody find a crawl-through, a hiding place or a sledge run without being told?
- [ ] **The presents.** Was there always one to go for? Could any be taken without the reindeer mattering? Were the green ones fair for a first try, and the gold ones exciting rather than hopeless?
- [ ] **Opening.** Did everybody find OPEN PRESENT? Did anybody still walk to a workshop?
- [ ] **Toys.** After the first toy, did the children press its button? Later, could they say what each of their toys does? Did they notice the powers that work by themselves (the bubble, the head-start bar, the streaks)? Which power did nobody notice?
- [ ] Did the first-present steps (1/5 to 5/5 in the bar at the bottom) help or get in the way?
- [ ] Which reindeer was too easy or too hard? Was a warning ever too late to dodge?
- [ ] Did anyone lose a heart in a way that felt unfair?
- [ ] Did the winner feel they had earned it, or had a lucky toy decided it?
- [ ] Was anything frightening, confusing or boring?
- [ ] **The AI racers.** Still fun to race? Could every name be read? Did any AI racer do something silly (stand still for ages, walk into a wall, ignore a reindeer)?
- [ ] **Difficulty.** The game ships on Gentle. Too easy for the children: set `Config.RIVAL_DIFFICULTY = "Normal"`. For yourself try Normal or Tough. Each of the five also has its own line of habits in `Config.RIVAL_ROSTER`.

Levels, powers and chances are all numbers in `src/shared/Config.luau`; tell me what was wrong and by how much.

### What the automated runs already show, and what only you can say

For each thing on the list above. "Shown" means an automated run in Studio on the developer's PC (the run is named; TESTING.md has the detail). It does not mean a person has seen it.

| What you will look at | Shown by an automated run | Only a person can say |
| --- | --- | --- |
| Headquarters and the start | `slice`, `rivals1`, `rivals3`: a new arrival stands behind the start line with the AI racers already on it; one READY TO RACE button; nobody who has not pressed it is raced; alone, the race starts about five seconds after the press; a 3-2-1 and a held start | whether a child finds the button without help, and whether the wait feels right |
| Racing the AI racers | `rivals1`, `rivals3`, `rivals6`, `soakai`: they take guarded presents, are chased and caught, open where they stand once safe, use their toys, win by themselves, and make way for people | whether it feels like a race; whether Gentle suits the children |
| The territories | `map`: every one of the 280 present places can be reached and none can be taken without a chase; no gap, crawl-through or sledge run is blocked | whether they feel like places to explore, or like a long walk |
| Stealing and escaping | `slice`, `play`, `levels`: the nearest present is 75 studs from the safe line; the reindeer wakes and comes; the run home is a real one | whether it is exciting, and whether a catch feels fair |
| Opening without the workshop | `slice`, `play`: OPEN PRESENT appears where the player stands once over the line, opens there, once; it cannot be opened out in the territory; it opens by itself after 20 seconds | whether anybody still walks to a workshop |
| Toys with buttons | `powers`: all five used on a real client and measured (speed, time, the reindeer's reaction), each with words on the screen as it is pressed, each with a key and a resting count | whether a child presses them, and at the right moment |
| Toys that work by themselves | `powers`: each has a chip on the AUTO strip; the shield has a bubble that bursts; Head Start has a bar; Swift and Trail Boots have a streak | whether anybody notices them. Swift is too small to see in the running itself, and the AUTO strip is very small on a phone |
| On to the next reindeer | `slice`, `levels`: the hint, arrow and trail lead on; walking there took 8 seconds from the first opening | whether the way is clear without the arrow |
| Winning and the rematch | `play`, `crowd3`, `crowd4`, `crowd6`, `rivals1`: one winner, announced once, the first three on the podium, then everybody back at headquarters with nothing carried over | whether the celebration feels like a reward. Seen in pictures: RACE AGAIN sits over the toy strip (section 9) |

### Owner acceptance test for candidate 3: the developer's log

The nineteen questions of your acceptance form, each with what the developer can say from the automated runs and the pictures. The left mark is the developer's reading of that evidence, not an answer to your question: **Good** means the tests and pictures show it working and nothing was seen against it; **Needs work** means something was seen or measured against it; **Untested** means only a person playing can say. The last column is yours. On the developer's reading: 7 good, 7 need work, 5 untested. Your form stands at 0, 0 and 19 until you have played.

| # | Question | Developer's reading | What it rests on (Automated, in Studio, unless it says pictures) | Yours |
| --- | --- | --- | --- | --- |
| 1 | Headquarters looks professional | Needs work (small) | Pictures: the start line, the arch, the race clock and the podium are there and read as one place. Against it: from the start places the "SANTA'S RACE HQ" sign is half behind the countdown panel, and with six racers the lobby is crowded | |
| 2 | Starting a race is intuitive | Good | `slice`: one big READY TO RACE button, a hint that says what to press, a tick and a 3-2-1 after it, and the race 5.1 seconds after the press; nobody who has not pressed is raced. The button took 3 to 4 seconds to appear on this PC | |
| 3 | NPC appearance and labels look good | Needs work (phone) | `slice`: five AI racers side by side, every tag readable, none through a wall. Pictures: on a phone the tags run into each other and into the level dots in a crowded lobby, and two tags overlapped once on the PC | |
| 4 | Menus and controls are easy to understand | Needs work (small) | `hud`: 26 screen states on 12 screen sizes, nothing overlapping or cut off, smallest text 11.2 pixels. Pictures: rest-time numbers are drawn over the key letters, and one hint says "press q" where the button says Q. No main menu any more: headquarters is the menu | |
| 5 | Territories finally feel large enough | Good, by the numbers | 643,000 square studs of racing ground (357,000 in candidate 2), 288 to 398 studs deep; runs home of 118 to 334 studs on average. Against it: six of the seven are candidate 2's plans stretched, so they may feel samey. How they feel is yours | |
| 6 | There are enough presents | Good | 40 places in each territory and 20 out at a time (28 and 14 before); a new one appears somewhere else when one is opened (rule test, and seen in `play`). Whether six racers in one territory ever find it bare was not measured | |
| 7 | Presents require meaningful reindeer encounters | Good | `map`: pretend players took each of the 280 places six times; at none does the reindeer stay away. The nearest present is 75 studs' walk from the safe line | |
| 8 | Escaping is exciting | Untested | Measured only: on the long runs home the reindeer is after the runner three quarters of the time and begins 1.7 charges or leaps. Against it: Comet has no charge or leap at all, and on the middle levels the longest stretch of plain running averages 9 to 14 seconds. Excitement is yours to judge | |
| 9 | Opening presents is intuitive | Good | `slice`, `play`: OPEN PRESENT appears where the player stands once over the line, with a hint (4/5), and opens there; left alone it opens after 20 seconds. Pictures: the words over the present in the world ("SAFE! Press E to open it!") are faint | |
| 10 | Progressing between levels is clear | Good | `slice`, `levels`: after opening, the hint, the arrow and the sparkling trail lead on; 8 seconds of walking to the next territory. Pictures: on a phone a THIS WAY! sign sits under the level panel | |
| 11 | Active toy powers are easy to use | Good | `powers`: all five pressed on a real client and measured; each has a button with its key, words on the screen as it is pressed, a glow while it works, seconds while it rests and a reason when it cannot be used. The first toy of a race always has one, and the game asks you to try it | |
| 12 | Automatic toy effects are noticeable | Needs work | `powers`: each has a chip on the AUTO strip; the shield has a bubble, Head Start a bar, Swift and Trail Boots a streak. Against it: the AUTO strip is very small on a phone, and one Swift toy adds 2% of speed, which nobody will see in the running | |
| 13 | Toys feel rewarding | Untested | A gold present never holds a Common toy and every second one holds an Epic or better. Against it, from the simulations: toys may reward too much on Nova and Blitzen (38 or 39 presents in 40 come home with a typical handful) | |
| 14 | NPC competition is enjoyable | Untested | You found it fun in candidate 2. They now use the same start line, guarded presents, opening and toys as people (`rivals1`, `rivals3`, `rivals6`, `soakai`), and no longer walk into the podium. Nobody has raced them in candidate 3 | |
| 15 | Difficulty is appropriate | Needs work (open question) | Simulations: every level can be finished with no toys; but the slowest pretend player came third in all three races against Gentle, levels five and six are nearly certain with toys, and two gold presents come home only with toys. No number was changed; section 9 has the levers | |
| 16 | Winning and rematching feel rewarding | Needs work (small) | `play`, `rivals1`, the crowd sessions: one winner, announced once, confetti, fireworks, the first three on the podium, RACE AGAIN, then everybody back at headquarters with nothing carried over. Pictures: RACE AGAIN and its hint sit over the toy strip | |
| 17 | I would enjoy playing this again | Untested | Only you can say | |
| 18 | I think the children will enjoy it | Untested | Only you and the children can say. No child has seen candidate 3 | |
| 19 | The game feels ready for public release | Needs work | Not yet, on the developer's own rule: nobody has played candidate 3, and nothing has run on Roblox's servers or a real phone (sections 3 and 4) | |

The small things marked "Needs work" in rows 1, 3, 4, 12 and 16 are small screen fixes, which would be followed by the screen-layout runs and a full regression. They were left alone so that this candidate could be finished and looked at; say the word and they are the next piece of work, together with whatever your playtest finds.

### A quick look round (Studio only)

To see all seven territories and every toy power without racing through six levels first, build the review file: `python tools/build_place.py --review`, and open `build/ReindeerRun-review.rbxlx` in Studio. A small panel on the left has a button for each level, ALL MAGIC TOYS and REFILL MAGIC + HEARTS (F2 hides it). It is for looking, not for judging the game: with every toy at full strength the reindeer are far easier than they are in a race. **Never publish the review file.** The file you publish, `build/ReindeerRun.rbxlx`, does not contain the panel or its code: the build leaves the `Review` folders out and refuses to finish if a trace is found, and the `release` suite checks the built file again.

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
3. **From the repository.** `git checkout <tag>`, build, publish over the top, restart servers. Tags: `v1.0.0-rc3` (this candidate), `v1.0.0-rc2` (the one you played last: presents all over the territory, opening at your own toy chest, a menu instead of headquarters), `v1.0.0-rc1` (smaller territories, no AI racers), `v0.6` and `v0.5-alpha` (the family test versions). **Do not make v0.6 or v0.5 public:** they contain the server-gathering system, which moves players between servers, and the Rudolph name. They are safe as private playtest versions only.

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

- Not yet run on Roblox's servers or on a real phone in this version, and not yet played by people (sections 3 and 4).
- Young children's accounts may not be able to open a public game until Roblox's Kids and Select evaluation is passed, unless a parent's Allow works (PUBLISHING.md).
- The Toy Book and trophies last for one visit until saving has been verified.
- A modified client can gain a small speed advantage or walk through scenery (SECURITY.md, "What is not solved").
- A connection that freezes for more than about two and a half seconds while a present is being carried costs the present and a heart, as if caught. Shorter freezes are forgiven.
- The music and sounds are simple.
- A game controller has only basic buttons (X opens a present, Y is READY TO RACE, L1 and R1 are the first two powers); the screen does not show them and they have not been tried with a controller. Keyboard and touch are the tested ways to play.
- **AI racers:** how good they are is one setting for the whole game, built into the file (Gentle); players cannot choose it. They are simple figures, not Roblox avatars; they walk and run but do not jump; people walk through them.
- **Territories:** Comet's meadow was laid out afresh for candidate 3. The other six are candidate 2's plans stretched over the bigger ground, with the presents laid out again round the reindeer. They have the same walls, hiding places and landmarks as before, further apart.
- **Hard presents:** with no toy powers, most tries for a red or gold present on the last two levels end in a catch. Two gold places (one in Blitzen's territory, one in Dancer's) were not brought home once in 18 tries by pretend players with no toys; with toys they came home in about half to two thirds of the tries, so they are kept as the hardest prizes. Green presents can be brought home on every level with no powers at all.
- **Gentle may still be too quick for a slow player.** In the simulations the slowest pretend player (who stops often and never uses a power) came third in all three races against Gentle AI racers, with three or four levels done; in candidate 2 that player won two of three. The territories are deeper now, so a slow walker loses more time than the AI racers do. Whether a real child is like that pretend player is not known. If the children never win, the levers are in `Config.luau` (`RIVAL_...`).
- **Toys may make levels five and six too easy.** In the simulations a pretend runner with a typical handful of toys, used well, brought home 38 or 39 of the 40 presents on Nova and on Blitzen. Vixen and Dancer stayed a gamble whatever the bag (about half to two thirds came home with the luckiest one). A pretend runner never panics and always remembers its buttons, so a child will do worse; whether those two levels are too easy once a player has toys is for the playtest. The levers are the reindeer's `magic` numbers and the toy chances in `Config.luau`.
- **The first screen.** On the developer's PC the READY TO RACE button was on the screen three to four seconds after the test began to look for it; in one run on a busy PC it was not there after one and a half seconds. How long it takes on a real phone is not known (section 3.3).
- **Seen in pictures and not changed** (small things, left alone so that this candidate could be finished; TESTING.md, section 5): after a win, RACE AGAIN and its hint sit over the toy strip; on a phone the TIME OUT dimming stops short of the screen's edges, name tags can run into the level dots and into each other in a crowded lobby, and the AUTO strip is very small; rest-time numbers are drawn over the key letters on the buttons; the "is chasing!" label is often hidden behind the carried present; one hint says "press q" where the button says Q.
- **The review panel** (section 4, "A quick look round") exists only in the separate review file and only in Studio. It has been pressed by an automated test, not by a person.
- **Swift** adds very little speed by design (2% for one toy, 8% for all four). It is shown by a streak and a chip; nobody will see it in the running itself.
- A seventh player in a server (only possible if server size is not six) waits for the next race.
- A race that reaches its 25-minute limit has no winner.
