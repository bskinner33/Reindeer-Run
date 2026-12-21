# Reindeer Run 1.0 — release checklist

For the owner. Work down the page. Each line says what kind of evidence it is, because they are not equally strong:

- **Automated** — tests run by the developer in Roblox Studio on one Windows PC: a real Studio server with two to six real Roblox clients, or the rule engine with a fake clock.
- **Simulator** — the same, with the clients inside Studio's phone and tablet simulator. Real screen shapes and touch controls, but this PC's speed and network.
- **Live** — the published game on Roblox's own servers and real devices. Only you can do these.
- **People** — somebody playing. Only people can say whether it is fun or clear.

**Where things stand (20 December 2026, release candidate 2):** everything marked Automated and Simulator below has been done and passed. **Nothing marked Live has been done.** You played candidate 1 in Studio and asked for bigger reindeer homes and for AI racers; candidate 2 is those two changes, and **nobody has played candidate 2.** The game has never run on Roblox's servers, never on a real phone. It is a release candidate, not a finished release, until section 3 is ticked.

## 1. Done by the developer

All on one Windows 11 PC, Roblox Studio 0.751, 20 December 2026, on the code of this candidate.

| Done | Kind | Result |
| --- | --- | --- |
| [x] Rule tests: 73 race rules, 19 AI racers, 24 saving and trophies, 4 test switch | Automated | 120 passed, 0 failed |
| [x] The publish file: no test code, one reader of players' messages, none of the unwanted services, saving off, then attacked by two clients | Automated | 33 passed, 0 failed |
| [x] **One person and five AI racers**: a whole race that an AI racer wins by itself, then a rematch | Automated | 40 passed, 0 failed |
| [x] **Three people and three AI racers**: a person arriving in a running race and taking an AI racer's place (its present goes back, nothing is passed on, the race is not restarted), dropping out, coming back, a person winning | Automated | 54 passed, 0 failed |
| [x] **Six people, no AI racers**; one leaves and an AI racer fills in | Automated | 28 passed, 0 failed |
| [x] Two people and four AI racers, five races in a row, nothing leaked | Automated | 43 passed, 0 failed |
| [x] Two clients, a whole people-only game with menu, streaming, cheating attempts, rematch | Automated | 120 passed, 0 failed |
| [x] Screen layout with six racers in the table, 18 states on the PC window and eleven modelled screens | Automated | 21 passed, 0 failed |
| [x] Three clients; four clients; six clients, a full server (people only) | Automated | 38, 41 and 43 passed, 0 failed |
| [x] Four clients, five races in a row; six clients, twelve races in a row (people only; nothing leaked) | Automated | 45 and 75 passed, 0 failed |
| [x] The two- and four-client games and the one- and three-person games with AI racers, with only 110 studs of the world on each device | Automated | 120, 41, 40 and 54 passed, 0 failed |
| [x] One client alone, all seven levels in the bigger homes | Automated | 9 passed, 0 failed (154 seconds, not caught) |
| [x] Every region's plan: no gap, crawl-through or sledge run blocked | Automated | passed: nothing blocked in any of the seven |
| [x] Screen layout on five simulated phones and tablets, six racers in the table | Simulator | all passed |
| [x] How long races against AI racers last on each difficulty, and how three kinds of pretend player fare | Automated (simulation) | TESTING.md, "How fast the AI racers are" |
| [x] Adversarial clients: teleporting, speed, forged and flooded messages, far-away prompts, jump-and-press, positions that are not numbers, refusing to be moved | Automated | in the rule tests, `play` and `release` above |
| [x] Test code kept out of the publish file | Automated | checked by the build and by `release` |
| [x] Built from a clean checkout | Automated | a fresh clone builds the same publish file, byte for byte |
| [x] Security review of what candidate 2 adds, and an independent read of the new code with every finding fixed | Review | SECURITY.md |
| [x] Roblox's current publishing rules researched (candidate 1; not repeated) | Research | PUBLISHING.md |
| [ ] Two independent servers of the published game | Live | **not possible before publishing** (section 5) |
| [ ] Anything on Roblox's servers or a real device | Live | **not done** (section 3) |
| [ ] Anybody playing candidate 2 | People | **not done** (section 4) |

What these runs do and do not show is set out in [TESTING.md](TESTING.md). The security review is [SECURITY.md](SECURITY.md).

## 2. Before you publish

- [ ] Read the pull request and this page.
- [ ] **Account** (PUBLISHING.md, step 1): age check and creator verification done; 2-step verification on.
- [ ] **Play it in Studio.** Open `build/ReindeerRun.rbxlx`, press Play. You race five AI racers (section 4 has what to look for). Then **Server & Clients** with 2 players: two people and four AI racers.
- [ ] **Listen to the game.** While you are there, listen for two minutes: the music box, the grab jingle, the warning sound, a toy opening. Nobody has heard them. Every player can switch music and sounds off in Settings. If the music is not pleasant enough to ship, set `VOLUME = 0` near the top of `src/client/Music.luau` and rebuild, or put the id of a Creator Store track in `Config.MUSIC_SOUND_ID`.
- [ ] **Title.** Search Roblox for the exact title (PUBLISHING.md, "Names and characters").
- [ ] **Decide** about the Kids and Select fee only after step 3.13 below.

## 3. Publish privately, then check it live

Build and publish exactly as in PUBLISHING.md, step 2. Leave the audience on **Playtest**. You need two devices and two accounts for most of these; a phone or tablet should be one of them.

| # | Check (Live) | How | What you should see |
| --- | --- | --- | --- |
| 3.1 | The server starts | On a PC, in the game, press **F9**, choose **Server** | A line `[ReindeerRun] v1.0.0-rc2 ready: 7 reindeer levels, 6 workshops, … AI racers on (Gentle, up to 6 racers), lifetime stats this visit only - saving switched off in Config` and no red lines |
| 3.2 | Server size is six | Main menu, bottom line | `… of 6 players`. If it says another number, set it (PUBLISHING.md, step 3) |
| 3.3 | Menu and loading | Join on each device | A loading card, then the main menu with Play Now, Play With Friends, How to play, Controls, Settings. Nothing cut off on the phone |
| 3.3a | AI racers when you are alone | Join alone and press Play | Five figures at the other workshops, each with "AI racer" under its name and "AI" on its back; the standings list six racers, five of them "AI …" in pale blue; the countdown says you race the AI racers; they walk out, take presents and come back |
| 3.4 | Two players, one race | The second player joins while the first is racing | The same sleigh name under the standings on both screens. **The race is not restarted**: one AI racer disappears, the newcomer is at its workshop at level 1, and the standings show two people and four AI racers. If the sleigh names differ, the second player uses the Roblox menu → Friends → Join |
| 3.5 | Play With Friends | Press it on one device | Roblox's invite window opens; the friend gets the invitation, accepts, and arrives in the same sleigh. On an account that Roblox does not let send invitations, a note under the button says so and suggests joining from the Friends list: that is Roblox's setting doing its job |
| 3.6 | Joining late | A third person joins mid-race | They race at once, from level 1, at a workshop of their own; another AI racer has made way |
| 3.7 | Leaving and returning | One player closes the game mid-race and rejoins within a minute | They carry on at the level, toys and hearts they had, at their own workshop (an AI racer that moved in after 20 seconds gives it back) |
| 3.8 | The world arrives in time | On the phone, walk from the village to the far end of each of the seven regions (they are much bigger than in candidate 1) | No "gameplay paused" overlay for more than a moment; the reindeer and presents are there when you arrive; the arrow always points somewhere sensible; AI racers do not pop in and out in front of you |
| 3.9 | Speed on a real phone | Roblox menu → Settings → turn on **Performance Stats** | Frame rate while running through a region with AI racers about. Below about 25: tell me the device and the number. Note whether "Fewer effects" switched itself on (Settings in the game menu) |
| 3.10 | Touch controls | Play a level on the phone | Grab and Open buttons easy to hit; power buttons under the right thumb; nothing under the thumbstick, the jump button or the chat |
| 3.11 | Movement checks are quiet | After two races, F9 → Server → the newest `[ReindeerRun] sleigh …` line | It ends `Too fast: 0/0`. Any other numbers mean the game thought an honest player ran too fast: tell me the numbers and what the connection was like |
| 3.12 | Chat | Type in Roblox's chat on an account allowed to chat | Messages appear as in any Roblox game; a restricted account cannot chat |
| 3.13 | A child's own account | PUBLISHING.md, step 6 (needs the game public, so do it after section 5) | Whether the child can open the game, with or without the parent's Allow |

- [ ] All of 3.1 to 3.12 (and 3.3a) done. Anything that failed is written down with the device and the exact message.

## 4. People

Play at least two whole races with two or more people, one of them a child who has not seen the game. Watch without helping.

- [ ] Did every player find the first reindeer, and their own toy chest, without being told?
- [ ] Did the first-present steps (1/4 to 4/4 in the bar at the bottom) help or get in the way?
- [ ] Did the children understand the power buttons and the sparks (two uses per present)?
- [ ] Which reindeer was too easy or too hard? Was a warning ever too late to dodge?
- [ ] Did anyone lose a heart in a way that felt unfair?
- [ ] Did the winner feel they had earned it, or had a lucky toy decided it?
- [ ] Was anything frightening, confusing or boring?
- [ ] What do the designers think of Nova?
- [ ] **The bigger homes.** Did getting a present feel like an adventure, or like a long walk? Did anybody find a crawl-through, a hiding place or a sledge run without being told? Was any region confusing to find the way out of?
- [ ] **The AI racers.** Did the children understand that they are computer players? Were they fun to race? Who won, and how far had the children got when the race ended? Did any AI racer do something silly (stand still for ages, walk into a wall, ignore a reindeer)?
- [ ] **Difficulty.** The game ships on Gentle. Too easy for the children: set `Config.RIVAL_DIFFICULTY = "Normal"`. For yourself try Normal or Tough. Each of the five also has its own line of habits in `Config.RIVAL_ROSTER`.

Levels, powers and chances are all numbers in `src/shared/Config.luau`; tell me what was wrong and by how much.

### Six questions before release: the developer's log (20 December 2026)

Each question was put to what a developer can do: measurements, the automated runs of the final code, and one more race run for this log (one real client against five AI racers, not staged, with pictures of the player's screen: 40 passed, 0 failed). Four of the six ask how the game feels. No test answers that, so those are logged as far as the evidence goes and left open for you. The last column is yours.

| Question | Developer's result | What it rests on | Your verdict |
| --- | --- | --- | --- |
| Reindeer territories are finally large enough | **Good**, on the measurements | Each of the seven has 2.23 to 2.33 times the ground it had (you asked for two to three times), 208 to 290 studs deep. From the way in, the nearest present is 2 to 6 seconds' walk and the farthest 20 to 27. Every gap, crawl-through and sledge run is clear, and one client alone finished all seven levels. Not judged: whether it feels roomy or just far. | ☐ Good ☐ Needs work |
| There are enough presents | **Good**, on the measurements | 28 places in every territory (asked: 24 to 32) and 14 out at a time (asked: 12 to 18): 7 green, 5 red, 2 gold. A new one appears 3 seconds after one is opened. In the race run for this log the five AI racers took 46 presents and once lost one to a quicker racer; in the final run, none of 38. Not judged: whether six children at once find enough of the easy green ones. | ☐ Good ☐ Needs work |
| NPCs look and behave naturally | **Needs work**, two small things | Behaviour passed: in the race for this log the five were never inside a wall and never stuck; they were caught 16 times, four sat out a time-out, three used a hiding place, they used magic 12 times, and every figure stayed where the rules say its racer is. Looks: seen in still pictures only; nobody has watched them walk. Two faults seen in the pictures: **"AI Peppermint" is cut short to "AI Pepper…" in the race table** (on a 1096 x 663 window; she is in every one-person race), and **the AI racers' name tags show through walls and pile on top of each other** when several are in the same direction, so they cannot be read (people's tags are drawn the same way, but there are now five more). One thing only a live server can show: a figure's position comes from the server with no smoothing on the device, as the reindeer's does, so on a slow connection it may move in small steps. | ☐ Good ☐ Needs work |
| Racing against NPCs is enjoyable | **Untested** | Cannot be measured. What the runs show is that the race is a contest: in the race for this log Snowball won after 7 minutes 28 seconds with Frost one level behind and the other three two behind, and the order in the table kept changing. AI racers win when the person stops, and people win when they keep going (`rivals3`, and the pretend players in TESTING.md). | ☐ Good ☐ Needs work |
| Difficulty feels right | **Untested** | Simulated only. On Gentle, a test person who finishes three levels and then stops loses in 6.5 to 7.7 minutes (four real sessions). A slow pretend player who needs nearly ten minutes alone wins two races in three against Gentle and none against Normal; a steady one wins every race on Gentle and Normal and one in three on Tough. A real child gets lost and hesitates in ways the pretend one does not. | ☐ Good ☐ Needs work |
| The game feels ready to release | **Needs work** | Not ready by this page's own bar: nothing has run on Roblox's servers or a real phone (section 3), nobody has played candidate 2 (this section), the music and sounds are unheard (section 2), and the two faults above and the results board's "1 toys" are still in the game. None of these was found by a failing test: every automated and simulator check passed. | ☐ Good ☐ Needs work |

The two faults in the third row and "1 toys" are changes to the game's own screen code. They are not in `v1.0.0-rc2`; fixing them means a new candidate and the screen and full runs again.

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
4. Join and read the version at the bottom of the main menu.

Never publish `build/ReindeerRun-test.rbxlx`. The build prints which file is which, and the `release` test checks the right one.

## 7. Rolling back

From quickest to slowest:

1. **Take it private.** Creator Hub → Audience → **Playtest**, then **Shut down all servers**. Nobody outside your testers can join. Use this first if something is wrong for children.
2. **Previous version.** Creator Hub → the experience → Places → the place → **Version history** → choose the version before the bad one → restore it, then restart servers.
3. **From the repository.** `git checkout <tag>`, build, publish over the top, restart servers. Tags: `v1.0.0-rc2` (this candidate), `v1.0.0-rc1` (the one before: smaller reindeer homes, no AI racers), `v0.6` and `v0.5-alpha` (the family test versions). **Do not make v0.6 or v0.5 public:** they contain the server-gathering system, which moves players between servers, and the Rudolph name. They are safe as private playtest versions only.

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
- The music and sounds are simple and have not been heard by a person.
- Power buttons have no game-controller bindings; keyboard and touch only.
- **AI racers:** how good they are is one setting for the whole game, built into the file (Gentle); players cannot choose it. They are simple figures, not Roblox avatars; they walk and run but do not jump; people walk through them. They have been tuned against pretend players only: nobody has raced them.
- **Bigger homes:** the deepest red presents on the last three levels are very rarely brought home without toy powers (as in candidate 1); green presents remain possible on every level with no powers at all.
- A seventh player in a server (only possible if server size is not six) waits for the next race.
- A race that reaches its 25-minute limit has no winner.
