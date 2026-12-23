# Reindeer Run

A family-friendly competitive Christmas adventure on Roblox for 1–6 players. Walk into a sleeping reindeer's territory, take one of the presents it guards, outrun it back over the safe line, and open the present there and then to discover a magic toy with a power. There are nine reindeer, each with a territory and a way of chasing of its own, and the ninth is the final boss: Beacon, the legendary ninth reindeer, who hunts with light. The first racer to beat all nine wins. When fewer than six people are playing, AI racers (computer players, always marked "AI") take the empty places, so there is a race at any time of day.

## Status

**Version 1.0: release candidate 4, approved by the owner for release on 23 December 2026. Not yet published, not merged.** The owner played candidate 4 in Studio, passed all 12 categories of the acceptance form, finished a nine-level race in about nine minutes and approved the build as it is; a feature freeze is in effect, and only genuine release blockers found in live testing are fixed. Before that the owner played candidate 3 in Studio and approved the core game: the territories, the guarded presents, the escapes, opening a present where you stand, the toys, the AI racers and how a race starts. The owner then asked for all nine reindeer as levels, a final boss, magic buttons that are easier to use, clearer steps from one level to the next, a better-looking headquarters and AI racers, a bigger winning moment, and fixes to a list of screen defects. Candidate 4 is that work (GAME-DESIGN.md, "What changed in release candidate 4"). What has been checked, and how, is in TESTING.md. **It has not run on Roblox's own servers and has not run on a real phone or tablet; one adult, the owner, has played this version, in Studio.** The live checks need the owner and are listed in [RELEASE-CHECKLIST.md](RELEASE-CHECKLIST.md), which also has the shortest responsible path to public release. Until they are done it is an approved build, not a published game.

| Read this | For |
| --- | --- |
| [RELEASE-CHECKLIST.md](RELEASE-CHECKLIST.md) | What is done, what only the owner can do, how to deploy and roll back |
| [PUBLISHING.md](PUBLISHING.md) | What Roblox requires of a public game for young children, and the settings to choose |
| [SECURITY.md](SECURITY.md) | What the server checks, and what is not solved |
| [TESTING.md](TESTING.md) | Every test result, by kind of evidence |
| [GAME-DESIGN.md](GAME-DESIGN.md) | The rules and every design decision |
| [RELEASE-NOTES.md](RELEASE-NOTES.md), [release/](release/) | What is new; the words and pictures for the game's page |
| [QUICKSTART.md](QUICKSTART.md) | One page for a grown-up trying the game with a family |

Everything in the game is original: shapes built by code, Roblox's built-in sounds and fonts, old Christmas melodies that belong to everybody. No free models, no paid assets, no uploaded images or audio, nothing to buy.

## How to play

1. You arrive at **Santa's Race Headquarters**, with the other racers on the start line. Press the big **READY TO RACE** button. Alone, the race starts five seconds later.
2. **Follow the arrow** (and the trail of sparkles on the ground) through the archway into your next reindeer's territory.
3. The reindeer is asleep, and every present is near it or beyond it. Sneak up and **grab a present** (press **E**, or tap the button on a phone or tablet). Green presents lie in a ring round the reindeer, red ones are beyond it, gold ones are right beside it or at the far end; red and gold hold better toys.
4. Grabbing wakes the reindeer. **Run back over the glowing green line**: inside it you are safe. A warning on the screen, with an arrow towards the reindeer, means it is after you; a bigger one means a special move is coming: step out of the lane, or out of the ring on the ground.
5. Safe? Press the big **OPEN PRESENT** button (or **E**) to get a magic toy and unlock the next reindeer. You do not have to walk anywhere. A banner says "LEVEL 1 COMPLETE!" and then which reindeer is next, where it lives and what it is known for; the sparkles on the ground lead there.
6. Toys give powers. Some are **buttons** at the bottom of the screen (keys **Q, R, F, C, V**, or tap them); the first toy of every race has one. Each button says what state it is in: **READY**, **ON!**, resting (with the seconds), or why it cannot be used (NO SPARKS, IT IS ASLEEP, CHASE ONLY). Others work by themselves and sit on a strip marked **AUTO**. While you carry a present you have two magic sparks, shown as tokens beside your hearts: two button presses.
7. Caught? You lose the present and one of your three hearts and pop back to the village edge. Lose all three and you sit out for 10 seconds, then get three hearts back and keep your progress.
8. The ninth reindeer is **Beacon**, at Starlight Summit. Now and then his antlers brighten, and then a beam of light sweeps slowly across the slope. If it finds you carrying his present, a gold star glows over you for a few seconds and he may charge down a lane of light at where you stood. Keep rock, a crystal spire or a boulder between you and him when the antlers brighten, or duck into an ice cave, and step out of the lane.
9. First to open one of Beacon's presents wins: "BEACON IS BEATEN!", the northern lights, a CHAMPION star, the podium and a results card. Press **RACE AGAIN** and everybody is back at headquarters, equal again.

Playing alone? Five AI racers race you: Frost, Jingle, Blizzard, Peppermint and Snowball. They play by exactly the same rules, they are not all equally good, and each one makes way the moment a person needs its place.

## Get it into Roblox Studio (about two minutes)

You need Roblox Studio (installed and signed in) and Python 3.9 or newer. Nothing else is downloaded or installed.

1. Open a terminal in this folder and run:
   ```
   python tools/build_place.py
   ```
   It writes the game to `build/ReindeerRun.rbxlx`. This file contains the game only: none of the automated-test code is in it, and the build stops with an error if any were to slip in.
2. In Roblox Studio choose **File → Open from File…** and pick `build/ReindeerRun.rbxlx`.
3. Press **Play** (F5), then the **READY TO RACE** button in the game, to race the five AI racers.
4. To try it with several players on this one PC: open the list next to the Play button, choose **Server & Clients**, set the number of players (2 to 6), and press Play. Studio opens one window per player. Press the red **End Session** button when finished.
5. To see it as a phone or tablet: **Test → Device Simulator**, then pick a device from the list above the game view.

After changing any file in `src/`, run step 1 again and reopen the file. Do not edit the game inside Studio: the place file is rebuilt from `src/` every time.

### Looking round quickly (Studio only)

To see all nine territories and try every magic toy without playing a whole race, build a second file:

```
python tools/build_place.py --review
```

and open `build/ReindeerRun-review.rbxlx` in Studio. It is the same game with a small panel at the left of the screen: the nine buttons named after the reindeer (**1 Comet** to **9 Beacon (final boss)**) put you at the way in to that territory (the first press at headquarters starts the race), **ALL MAGIC TOYS** gives every power at full strength, and **REFILL MAGIC + HEARTS** makes the buttons, sparks and hearts ready again. **F2** hides the panel. The race rules go on working as usual: the reindeer still chases, and a present still has to be brought over the safe line.

**Never publish the review file.** The panel and the server code behind it live in folders named `Review`, which `python tools/build_place.py` leaves out of `build/ReindeerRun.rbxlx` (it stops with an error if a trace of them is found, and the `release` suite looks again inside Studio). Should the review file ever be published by mistake, the tools still stay off: they start only inside Studio, in a local file that has never been published.

## Publishing

Only the owner publishes. The steps, Roblox's current requirements and the live checks are in [PUBLISHING.md](PUBLISHING.md) and [RELEASE-CHECKLIST.md](RELEASE-CHECKLIST.md). The most important finding is at the top of PUBLISHING.md: making a game public does not by itself let young children's accounts open it.

## Changing how it plays

Every number lives in [src/shared/Config.luau](src/shared/Config.luau): lives, time-out length, speeds, each reindeer's behaviour, toy chances and powers, countdown lengths. Worth knowing:

- `Config.LOBBY_WAIT_SECONDS`, `Config.READY_COUNTDOWN_SECONDS`, `Config.RESULTS_SECONDS` — how long a race waits for other people once somebody is ready (20), the 3-2-1 on the start line (5), and the results ceremony (18). `Config.AUTO_OPEN_SECONDS` — a safe present opens by itself after this long (20).
- `Config.LEVELS` — the nine reindeer in order, each with its speed, special move, territory and `magic` (how long toy magic lasts on it). The order of the entries is the order of the levels; reordering them means measuring every level again (GAME-DESIGN.md). Beacon's entry, the last, also has `beam` (his searching light and how long the Star Mark lasts) and a `charge` that only a marked racer can draw.
- `Config.TOYS`, `Config.RARITIES`, `Config.TIER_CHANCES`, `Config.POWERS` — the 30 toys, how rare each kind is, what each colour of present can hold, and what the powers do. Adding a toy is one line plus a shape in `src/shared/ToyModels.luau`.
- `Config.MAGIC_PER_PRESENT` — how many power buttons may be pressed while carrying one present (2). `Config.FIRST_TOY_POWERS` — the button powers a racer's first toy of a race may have (Zoom, Dash).
- `Config.TROPHIES` — the trophies in the Toy Book (pictures only).
- `Config.RIVAL_DIFFICULTY` — how good the AI racers are: `"Gentle"` (the default, for children), `"Normal"` or `"Tough"`. `Config.RIVAL_ROSTER` holds each one's habits (how fast it reacts, how often it misses a warning, how far it likes to go for a present) and its `look` (outfit and colours, which change nothing in the race), `Config.RIVAL_DIFFICULTIES` what each difficulty does to those habits (on Gentle an AI racer that is ahead of every person waits, up to `Config.RIVAL_REST_MAX_SECONDS`), `Config.RIVAL_TARGET_RACERS` how many racers a race is filled up to (6), and `Config.RIVALS_ENABLED = false` switches them off (a lone player then gets a practice run). None of these numbers can make an AI racer faster than a person: the rules give it the same speed, hearts and toys.
- `src/shared/Regions.luau` — the nine territories as data: walls and their gaps, hiding places, sledge runs, landmarks and the 40 places a present can be. `Config.GIFT_MIN_HOME_STUDS` (70) is the shortest walk allowed between a present and the safe line, and `Config.GIFT_CHASE_STUDS` (32) how near the reindeer must come for a run to count as a chase. `python tools/studio_test.py map` prints each territory as a map of letters, lists mistakes in a plan (a blocked gap, something standing on a sledge run), then has pretend players take every present and run, and fails if any place has no chase, a green present cannot be brought home, or more than one in twenty red and gold places on the eight levels before the boss is out of reach without toys (Beacon's red and gold presents are meant for racers with toys, and must all come home with toys). `python tools/place_presents.py` measures the layout without Studio, and with `--write` lays a territory's presents out again (GAME-DESIGN.md, "Presents").
- `Config.RACE_TIME_LIMIT_SECONDS`, `Config.RACE_IDLE_RESTART_SECONDS` — a race ends with "Time's up!" after 50 minutes; a race nobody is playing restarts after 5.
- `Config.SCREEN_…`, `Config.HQ_…`, `Config.CLUB_…`, `Config.TAG_…` — how the game is shown: how long the level banners stay, how many fireworks, the headquarters' names and colours, the name tags' sizes and distances. None of them is read by the rules.
- `Config.MOVE_…` — the movement checks (SECURITY.md says what each number trades off).
- `Config.MUSIC_SOUND_ID` — empty plays the built-in music box; an asset id plays that track instead.
- `Config.SAVE_LIFETIME_STATS` — keep the Toy Book and trophies between visits. **Off, and to stay off until verified live** (RELEASE-CHECKLIST.md, section 8).

## Running the tests

```
python tools/studio_test.py unit      # rule tests (race rules, saving, test switch) + a difficulty table
python tools/studio_test.py release   # the file you would publish: no test code, nothing unwanted, attacked by two clients
python tools/studio_test.py slice     # real session: 1 client's first minutes, headquarters to the second reindeer, with five AI racers
python tools/studio_test.py powers    # real session: 1 client uses every toy power; what really happens is measured
python tools/studio_test.py boss      # real session: 1 client meets Beacon: his light, the Star Mark, the charge, a present brought home, the finale
python tools/studio_test.py play      # real session: 1 server + 2 clients play a whole game
python tools/studio_test.py hud       # screen layout on the PC window and eleven other screen sizes
python tools/studio_test.py rivals1   # real session: 1 client and five AI racers, a whole race and the rematch
python tools/studio_test.py rivals3   # 3 clients: AI racers making way for an arrival, filling in for a leaver
python tools/studio_test.py crowd4    # real session with 4 clients: same-moment grabs and finishes, leavers, rematch
python tools/studio_test.py crowd3    # the same with 3 clients
python tools/studio_test.py soak      # 4 clients, five races in a row: leaks, performance, time limit, idle restart
python tools/studio_test.py soakai    # the same with 2 clients and four AI racers
python tools/studio_test.py all       # all of the above

python tools/studio_test.py rivals6   # a full server of 6 clients has no AI racers until somebody leaves
python tools/studio_test.py crowd6    # a full server: 6 clients
python tools/studio_test.py soak6     # 6 clients, twelve races in a row
python tools/studio_test.py rc        # release candidate: `all`, then those three

python tools/studio_test.py review    # the Studio-only review tools: every level, every toy, and that they are off where they should be
python tools/studio_test.py levels    # one real client plays all nine levels (difficulty probe)
python tools/studio_test.py balance   # tuning table: pretend players with different bags of toys
python tools/studio_test.py map       # every territory as a map of letters, mistakes in its plan, and every present measured
python tools/studio_test.py unit --reports placement --levels 6,7   # the present measurements only, for these levels
python tools/studio_test.py unit --reports balance --levels 6,7     # the toy tables only, for these levels
python tools/studio_test.py unit --reports rivals                   # the AI racers' timing tables only
python tools/studio_test.py unit --only "sledge run"   # a quick partial run of the rule tests while working

python tools/studio_test.py hud --device iphone_13,ipad_10th_generation   # screen check inside Studio's Device Simulator
python tools/studio_test.py play --tight-streaming                        # each device holds only what is very close to it
python tools/studio_test.py play --shots --plain-avatars                  # also save pictures of the test windows to build/shots/
```

With nine levels, on this PC, `rc` took 2 hours 11 minutes in the first full run of candidate 4, and the fourteen suites of `all` were 1 hour 42 minutes of that (candidate 3: about two hours, and about an hour and a half).

The older sessions (`play`, `crowd…`, `soak`, `soak6`), `levels`, `powers`, `boss` and `review` run with the AI racers switched off: the first four are the original game with people only, kept as it was. `slice`, `hud`, the `rivals…` suites and `soakai` run with them on. `boss` gets to the last level with the review tools, so it uses the test build, never the publish file; it slows Beacon for its first part only, and uses his real speed for the attempt to bring a present home. `rivals1` caps the Gentle AI racers' longest look at a toy at 40 seconds, so that the session is not half an hour long. The repeated-race sessions (`soak`, `soakai`, `soak6`) report a device's memory by kind and check that the game's own share does not keep growing.

Each command rebuilds both files (the game, and a separate test build that is never published), starts its own Studio in the background, and closes it when done. A Studio window you already have open is left alone. Only one runs at a time on this PC: a second command waits for the first to finish before it builds, even when it is started from another copy of the repository (the lock is a file in the PC's temp folder). Do not click inside the test windows while a test runs.

Pictures saved with `--shots` show Studio's window, which includes the avatar of the account signed in to Studio. Use `--plain-avatars` and crop to the game view before sharing any of them.

`--device` makes the test clients run inside Studio's Device Simulator. Studio remembers the simulator's device in one registry value (`HKCU\Software\Roblox\RobloxStudio\emulationDevices\preferredDeviceId`); the tool sets it for the run and puts it back exactly as it was afterwards.

## What is where

| Path | What it is |
| --- | --- |
| `src/shared/Config.luau` | Every rule and balance number, the toys, powers and trophies |
| `src/shared/Regions.luau` | The nine territories as data: walls, gaps, hiding places, ground, where presents can be |
| `src/shared/Layout.luau`, `src/shared/Nav.luau` | Turns that data into places in the world, and the path-finding grid the reindeer use |
| `src/server/RaceCore.luau` | The rules of the game. No Roblox calls, so it can be tested with a fake clock |
| `src/server/Rivals.luau` | The AI racers' heads and legs: what they decide and where they walk. No Roblox calls either. They ask the rules for the same three things a person can |
| `src/server/Main.server.luau` | Connects the rules to Roblox: players, prompts, the one button message (`Press`), movement |
| `src/server/PlayerData.luau`, `src/server/Achievements.luau` | Toy Book numbers and trophies (cosmetic only; saving off by default) |
| `src/server/World/`, `src/shared/ToyModels.luau` | Builds the village, headquarters, workshops, territories, reindeer, the AI racers' figures and toys from code |
| `src/client/` | The screen (`Hud`, with its building blocks in `HudKit`, the hearts, sparks and magic buttons in `PowerBar` and the results in `ResultsCard`), settings, reindeer and AI-racer animation, name tags (`NameTags`), what powers look like (`PowerFx`), Beacon's light, the Star Mark and the finale (`BeaconFx`), snow and fireworks, sounds, music |
| `src/first/` | The loading card shown while the game arrives |
| `src/server/Tests/`, `src/client/Tests/`, `tools/studio/` | Automated tests. Folders named `Tests` are left out of the file you play and publish |
| `src/server/Review/`, `src/client/Review/` | The owner's Studio-only review tools (jump to a level, every magic toy). Folders named `Review` are left out of the file you play and publish too |
| `tools/build_place.py` | Builds the Studio place file from `src/` (`--review` adds the review tools, `--with-tests` builds the test file) |
| `tools/studio_test.py` | Runs the automated tests in Studio |
| `tools/place_presents.py` | Measures where the presents are, lays them out (`--write`), and moves the ones the pretend players measured as bad (`--avoid <log> --move`) |
| `release/` | Words and pictures for the game's Roblox page |
| `default.project.json` | The place layout, in Rojo's format |

### Rojo

`default.project.json` uses Rojo's format, so `rojo build` or `rojo serve` should work, but **Rojo has not been installed or tried on this project**. The Python builder above is the verified route.

## Rules for contributors

This repository is public. Never commit personal names, photos, credentials, private notes or any real child's information. No third-party scripts, paid assets, monetization or publishing without the owner's approval.
