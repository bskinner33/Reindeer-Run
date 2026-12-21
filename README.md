# Reindeer Run

A family-friendly competitive Christmas adventure on Roblox for 1–6 players. Sneak up to a sleeping reindeer, grab a present, outrun the reindeer back to the village, then open the present at your own workshop to discover a magic toy with a power. The first racer to beat all seven reindeer wins. When fewer than six people are playing, AI racers (computer players, always marked "AI") take the empty workshops, so there is a race at any time of day.

## Status

**Version 1.0 release candidate 2. Not published, not merged.** The owner played candidate 1 and asked for bigger reindeer homes and for AI racers when no friend is online; candidate 2 is those two changes. It has passed every automated check in Roblox Studio on one PC, including races of one, three and six real clients with AI racers in the empty places, full servers of six clients and twelve races in a row. **It has not run on Roblox's own servers, has not run on a real phone or tablet, and nobody has played this version.** Those checks need the owner and are listed in [RELEASE-CHECKLIST.md](RELEASE-CHECKLIST.md). Until they are done this is a candidate, not a release.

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

1. **Follow the arrow** (and the trail of sparkles on the ground) out of the village to your next reindeer's home.
2. The reindeer is asleep. Sneak up and **grab a present** (press **E**, or tap the button on a phone or tablet). Green presents are the easier ones, red are a long run, gold is right beside the reindeer; red and gold hold better toys.
3. Grabbing wakes the reindeer. **Run back to the village**: inside the glowing green ring you are safe. A warning on the screen means a special move is coming: step out of the red lane, or out of the ring on the ground.
4. Carry the present to **your** workshop and **open it at your Toy Chest** to get a magic toy and unlock the next reindeer. Some toys give a power button at the bottom of the screen (keys 1–5). While you carry a present you have two magic sparks: two button presses.
5. Caught? You lose the present and one of your three hearts and pop back to the village edge. Lose all three and you sit out for 10 seconds, then get three hearts back and keep your progress.
6. First to open the seventh present wins. A new race starts by itself, everybody equal again.

Playing alone? Five AI racers race you: Frost, Jingle, Blizzard, Peppermint and Snowball. They play by exactly the same rules, they are not all equally good, and each one makes way the moment a person needs its workshop.

## Get it into Roblox Studio (about two minutes)

You need Roblox Studio (installed and signed in) and Python 3.9 or newer. Nothing else is downloaded or installed.

1. Open a terminal in this folder and run:
   ```
   python tools/build_place.py
   ```
   It writes the game to `build/ReindeerRun.rbxlx`. This file contains the game only: none of the automated-test code is in it, and the build stops with an error if any were to slip in.
2. In Roblox Studio choose **File → Open from File…** and pick `build/ReindeerRun.rbxlx`.
3. Press **Play** (F5) to race the five AI racers.
4. To try it with several players on this one PC: open the list next to the Play button, choose **Server & Clients**, set the number of players (2 to 6), and press Play. Studio opens one window per player. Press the red **End Session** button when finished.
5. To see it as a phone or tablet: **Test → Device Simulator**, then pick a device from the list above the game view.

After changing any file in `src/`, run step 1 again and reopen the file. Do not edit the game inside Studio: the place file is rebuilt from `src/` every time.

## Publishing

Only the owner publishes. The steps, Roblox's current requirements and the live checks are in [PUBLISHING.md](PUBLISHING.md) and [RELEASE-CHECKLIST.md](RELEASE-CHECKLIST.md). The most important finding is at the top of PUBLISHING.md: making a game public does not by itself let young children's accounts open it.

## Changing how it plays

Every number lives in [src/shared/Config.luau](src/shared/Config.luau): lives, time-out length, speeds, each reindeer's behaviour, toy chances and powers, countdown lengths. Worth knowing:

- `Config.LEVELS` — the seven reindeer in order, each with its speed, special move, region and `magic` (how long toy magic lasts on it). Dasher and Prancer live in the village as friendly reindeer you can pet.
- `Config.TOYS`, `Config.RARITIES`, `Config.TIER_CHANCES`, `Config.POWERS` — the 30 toys, how rare each kind is, what each colour of present can hold, and what the powers do. Adding a toy is one line plus a shape in `src/shared/ToyModels.luau`.
- `Config.MAGIC_PER_PRESENT` — how many power buttons may be pressed while carrying one present (2).
- `Config.TROPHIES` — the trophies in the Toy Book (pictures only).
- `Config.RIVAL_DIFFICULTY` — how good the AI racers are: `"Gentle"` (the default, for children), `"Normal"` or `"Tough"`. `Config.RIVAL_ROSTER` holds each one's habits (how fast it reacts, how often it misses a warning, how far it likes to go for a present), `Config.RIVAL_TARGET_RACERS` how many racers a race is filled up to (6), and `Config.RIVALS_ENABLED = false` switches them off (a lone player then gets a practice run, as before). None of these numbers can make an AI racer faster than a person: the rules give it the same speed, hearts and toys.
- `src/shared/Regions.luau` — the seven territories as data: walls and their gaps, hiding places, sledge runs, landmarks and the 28 places a present can be. `python tools/studio_test.py map` prints each one as a map of letters and lists mistakes in a plan (a blocked gap, something standing on a sledge run).
- `Config.RACE_TIME_LIMIT_SECONDS`, `Config.RACE_IDLE_RESTART_SECONDS` — a race ends with "Time's up!" after 25 minutes; a race nobody is playing restarts after 5.
- `Config.MOVE_…` — the movement checks (SECURITY.md says what each number trades off).
- `Config.MUSIC_SOUND_ID` — empty plays the built-in music box; an asset id plays that track instead.
- `Config.SAVE_LIFETIME_STATS` — keep the Toy Book and trophies between visits. **Off, and to stay off until verified live** (RELEASE-CHECKLIST.md, section 8).

## Running the tests

```
python tools/studio_test.py unit      # rule tests (race rules, saving, test switch) + a difficulty table
python tools/studio_test.py release   # the file you would publish: no test code, nothing unwanted, attacked by two clients
python tools/studio_test.py play      # real session: 1 server + 2 clients play a whole game
python tools/studio_test.py hud       # screen layout on the PC window and eleven other screen sizes
python tools/studio_test.py rivals1   # real session: 1 client and five AI racers, a whole race and the rematch
python tools/studio_test.py rivals3   # 3 clients: AI racers making way for an arrival, filling in for a leaver
python tools/studio_test.py crowd4    # real session with 4 clients: same-moment grabs and finishes, leavers, rematch
python tools/studio_test.py crowd3    # the same with 3 clients
python tools/studio_test.py soak      # 4 clients, five races in a row: leaks, performance, time limit, idle restart
python tools/studio_test.py soakai    # the same with 2 clients and four AI racers
python tools/studio_test.py all       # all of the above, about two hours

python tools/studio_test.py rivals6   # a full server of 6 clients has no AI racers until somebody leaves
python tools/studio_test.py crowd6    # a full server: 6 clients
python tools/studio_test.py soak6     # 6 clients, twelve races in a row
python tools/studio_test.py rc        # release candidate: `all`, then those three (about three and a half hours)

python tools/studio_test.py levels    # one real client plays all seven levels (difficulty probe)
python tools/studio_test.py balance   # tuning table: pretend players with different bags of toys
python tools/studio_test.py map       # every territory as a map of letters, and mistakes in its plan
python tools/studio_test.py unit --only "sledge run"   # a quick partial run of the rule tests while working

python tools/studio_test.py hud --device iphone_13,ipad_10th_generation   # screen check inside Studio's Device Simulator
python tools/studio_test.py play --tight-streaming                        # each device holds only what is very close to it
python tools/studio_test.py play --shots --plain-avatars                  # also save pictures of the test windows to build/shots/
```

The older sessions (`play`, `hud`, `crowd…`, `soak`, `soak6`) run with the AI racers switched off: they are the original game with people only, kept as it was. The `rivals…` suites and `soakai` run with them on.

Each command rebuilds both files (the game, and a separate test build that is never published), starts its own Studio in the background, and closes it when done. A Studio window you already have open is left alone. Run one at a time, and do not click inside the test windows while a test runs.

Pictures saved with `--shots` show Studio's window, which includes the avatar of the account signed in to Studio. Use `--plain-avatars` and crop to the game view before sharing any of them.

`--device` makes the test clients run inside Studio's Device Simulator. Studio remembers the simulator's device in one registry value (`HKCU\Software\Roblox\RobloxStudio\emulationDevices\preferredDeviceId`); the tool sets it for the run and puts it back exactly as it was afterwards.

## What is where

| Path | What it is |
| --- | --- |
| `src/shared/Config.luau` | Every rule and balance number, the toys, powers and trophies |
| `src/shared/Regions.luau` | The seven regions as data: walls, gaps, hiding places, ground, where presents can be |
| `src/shared/Layout.luau`, `src/shared/Nav.luau` | Turns that data into places in the world, and the path-finding grid the reindeer use |
| `src/server/RaceCore.luau` | The rules of the game. No Roblox calls, so it can be tested with a fake clock |
| `src/server/Rivals.luau` | The AI racers' heads and legs: what they decide and where they walk. No Roblox calls either. They ask the rules for the same three things a person can |
| `src/server/Main.server.luau` | Connects the rules to Roblox: players, prompts, the power buttons, movement |
| `src/server/PlayerData.luau`, `src/server/Achievements.luau` | Toy Book numbers and trophies (cosmetic only; saving off by default) |
| `src/server/World/`, `src/shared/ToyModels.luau` | Builds the village, workshops, regions, reindeer, the AI racers' figures and toys from code |
| `src/client/` | Menu and screen display, settings, reindeer and AI-racer animation, snow and fireworks, sounds, music |
| `src/first/` | The loading card shown while the game arrives |
| `src/server/Tests/`, `src/client/Tests/`, `tools/studio/` | Automated tests. Folders named `Tests` are left out of the file you play and publish |
| `tools/build_place.py` | Builds the Studio place file from `src/` (`--with-tests` builds the test file) |
| `tools/studio_test.py` | Runs the automated tests in Studio |
| `release/` | Words and pictures for the game's Roblox page |
| `default.project.json` | The place layout, in Rojo's format |

### Rojo

`default.project.json` uses Rojo's format, so `rojo build` or `rojo serve` should work, but **Rojo has not been installed or tried on this project**. The Python builder above is the verified route.

## Rules for contributors

This repository is public. Never commit personal names, photos, credentials, private notes or any real child's information. No third-party scripts, paid assets, monetization or publishing without the owner's approval.
