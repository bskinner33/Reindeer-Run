# Reindeer Run

A competitive Christmas loot-and-escape Roblox game for 1–4 players. Sneak up to a sleeping reindeer, grab a present, outrun the reindeer to the green Safe Line, then open the present at your own workshop to discover a magic toy. The first player to beat all seven reindeer wins.

## Status

**Playable alpha, verified in Roblox Studio on one PC. Not published anywhere.** Automated players have played whole races in real Studio sessions with two, three and four clients (including rematches, players leaving, cheating attempts and several races in a row), and the screen has been checked in Studio's Device Simulator for phones and tablets. It has **not** yet been played by people, on a real phone or tablet, or over the internet. See [TESTING.md](TESTING.md) for exactly what was and was not tested, and [GAME-DESIGN.md](GAME-DESIGN.md) for the rules and the decisions made while building.

Setting up a family game? Start with the one-page [QUICKSTART.md](QUICKSTART.md).

Everything in the game is original: shapes built by code, no free models, no paid assets, no uploaded sounds or images, no monetization.

## How to play

1. Find **your** workshop (your name is on the sign) and step up to the glowing **Travel Gate**. Press **E** (or tap the button on a phone/tablet).
2. In the paddock the reindeer is asleep. Sneak up and **grab a present**. Red presents are right beside the reindeer (quick but risky). Green presents are far behind it (slower but safer).
3. Grabbing wakes the reindeer. **Run to the green Safe Line.** From level 3 on, a reindeer may stop and stomp: a glowing lane shows where it will dash, so step out of it.
4. You pop back to your workshop with the present. **Open it at your Toy Chest** to get a magic toy and unlock the next reindeer.
5. Caught? You lose the present and one of your three hearts. Lose all three and you sit out for 10 seconds, then get three hearts back and keep your progress.
6. First to open the seventh present wins. A new race starts by itself.

Playing alone is a practice run. As soon as a second player arrives, a real race starts.

## Get it into Roblox Studio (about two minutes)

You need Roblox Studio (installed and signed in) and Python 3.9 or newer. Nothing else is downloaded or installed.

1. Open a terminal in this folder and run:
   ```
   python tools/build_place.py
   ```
   It writes the game to `build/ReindeerRun.rbxlx`. This file contains the game only: none of the automated-test code is in it, and the build stops with an error if any were to slip in.
2. In Roblox Studio choose **File → Open from File…** and pick `build/ReindeerRun.rbxlx`.
3. Press **Play** (F5) to try it alone as a practice run.
4. To try it with several players on this one PC: open the list next to the Play button, choose **Server & Clients**, set the number of players (2 to 4), and press Play. Studio opens one window per player. Press the red **End Session** button when finished.
5. To see it as a phone or tablet: **Test → Device Simulator**, then pick a device from the list above the game view.

After changing any file in `src/`, run step 1 again and reopen the file. Do not edit the game inside Studio: the place file is rebuilt from `src/` every time.

## First private family playtest

Playing together on different devices needs the game to be on Roblox. Only the owner can do this; **nothing has been published so far**. The steps below were checked on 17 December 2026 against Roblox's current documentation, and the menu names up to the moment of publishing were checked in the installed Studio (0.751). Roblox changed publishing and private testing in October and November 2026, so older guides that mention "Publish to Roblox As…", "Game Settings → Permissions" or a "Private / Friends" playability switch no longer match.

1. Build and open `build/ReindeerRun.rbxlx` as above.
2. **File → Publish.** Create a new experience, give it a name, and save. A newly published experience can be opened only by you (and anyone you give edit access); it stays that way until you decide otherwise. Do not make it public.
3. **Invite early testers.** Choose up to 10 people from your Roblox friends. Roblox's documentation puts this at **File → Invite early testers**. In the Studio installed here that part of the File menu reads **Manage Audience** (greyed out until the game is published), and the **Collaborate** button at the top right opens **Manage Collaborators**, which according to the documentation has an **Early testers** tab once the game is on Roblox; the Creator Hub has the same list under the experience's **Configure → Permissions**. Use whichever your Studio shows. Each invited player gets a notification in the Roblox app, or you can copy a link and send it yourself.
4. Each player opens the experience on their PC, tablet or phone and presses **Play**.
5. Play at least two full races. The checklist of things to watch for is in [TESTING.md](TESTING.md#family-playtest-checklist).

Roblox's own conditions for early testers (they are Roblox's safety rules, not ours, and they are the usual reason an invited player cannot get in):

- The owner must have completed Roblox's age check and be at least 9. Each tester must be on the owner's **Friends** list and must also have completed an age check.
- Roblox only lets you invite friends of a similar age directly. An adult inviting a child (or the other way round) must also be **Trusted Friends** with them; for a child under 13 a parent approves that in Parental Controls.
- Accounts of children under 9 have testing of unreleased games switched off until a parent switches it on in Parental Controls. A parent can also have blocked the game or restricted its content rating.
- Chat inside the game is Roblox's own and follows each account's settings.

What was and was not checked: **File → Open from File**, **File → Publish**, **File → Manage Audience**, **File → Experience Settings**, **Collaborate**, **Test → Device Simulator**, **Server & Clients** and **End Session** were all seen in the installed Studio. Everything after pressing Publish (the publish window itself, the invitation list, what a tester sees) comes from Roblox's documentation only, because trying it means publishing, which needs the owner's decision and real accounts. If a step looks different on your screen, follow Roblox's wording.

To update the game later: rebuild, open the new file, then **File → Publish** again and choose the existing experience.

### Saving the Toy Book between visits (switched off)

Out of the box nothing is saved: the Toy Book and the lifetime numbers last for one visit. The saving code exists and is tested against a pretend data store, but it has never run against Roblox's real storage, so it is off until you have seen it work. To try it in your private experience:

1. Set `Config.SAVE_LIFETIME_STATS = true` in [src/shared/Config.luau](src/shared/Config.luau), rebuild and publish.
2. Play a race, win a toy, leave, wait a minute, join again: the Toy Book should still show the toy. The server's first log line says `lifetime stats saved between visits` when saving is on, and gives the reason when it is not.
3. Saving never switches on in a file that has not been published, so the local test sessions above are unaffected. To test saving from inside Studio you would open the published place (**File → Open from Roblox**) and switch on **File → Experience Settings → Security → Enable Studio Access to API Services**. Leave that off unless you are testing saving; Roblox warns against it for live games.

The saved numbers never give race power: every race starts everyone at the same speed with no toys.

## Changing how it plays

Every number lives in [src/shared/Config.luau](src/shared/Config.luau): lives, time-out length, speeds, each reindeer's behaviour, toy chances and powers, countdown lengths. Switches worth knowing:

- `Config.NINE_REINDEER_RACE` — `false` (default, confirmed by the owner): the approved seven-level race, with Dasher and Prancer living in the village as friendly reindeer you can pet. `true`: all nine reindeer are race levels.
- `Config.RACE_TIME_LIMIT_SECONDS` — a race ends with "Time's up!" after this long (default 20 minutes; 0 = never). Nobody wins a race that runs out of time.
- `Config.RACE_IDLE_RESTART_SECONDS` — a race that nobody is playing restarts after this long (default 5 minutes, with a 30-second warning; 0 = never).
- `Config.SAVE_LIFETIME_STATS` — keep the Toy Book between visits (default off, see above).
- `Config.STUDIO_SELF_TEST` — runs the rule tests when the *test* build starts in Studio and prints the result to the Output window.

## Running the tests

```
python tools/studio_test.py unit      # rule tests (race rules, saving, test switch) + a balance table
python tools/studio_test.py release   # the file you would publish: no test code in it, test controls do nothing
python tools/studio_test.py play      # real session: 1 server + 2 clients play a whole game
python tools/studio_test.py hud       # screen layout on the PC window and ten other screen sizes
python tools/studio_test.py crowd4    # real session with 4 clients: same-moment grabs and finishes, leavers, rematch
python tools/studio_test.py crowd3    # the same with 3 clients
python tools/studio_test.py soak      # 4 clients, five races in a row: leaks, performance, time limit, idle restart
python tools/studio_test.py levels    # one real client plays all seven levels (balance probe)
python tools/studio_test.py all       # everything except levels, about half an hour

python tools/studio_test.py hud --device iphone_13,ipad_10th_generation   # screen check inside Studio's Device Simulator
python tools/studio_test.py play --shots                                  # also save pictures of the test windows to build/shots/
```

Each command rebuilds both files (the game, and a separate test build that is never published), starts its own Studio in the background, and closes it when done. A Studio window you already have open is left alone. Do not click inside the test windows while a test runs.

`--device` makes the test clients run inside Studio's Device Simulator. Studio remembers the simulator's device in one registry value (`HKCU\Software\Roblox\RobloxStudio\emulationDevices\preferredDeviceId`); the tool sets it for the run and puts it back exactly as it was afterwards.

## What is where

| Path | What it is |
| --- | --- |
| `src/shared/Config.luau` | Every rule and balance number |
| `src/shared/Layout.luau` | Where the village, workshops, paddocks, presents and props go |
| `src/server/RaceCore.luau` | The rules of the game. No Roblox calls, so it can be tested with a fake clock |
| `src/server/Main.server.luau` | Connects the rules to Roblox: players, prompts, movement, saving |
| `src/server/World/` | Builds the village, workshops, paddocks and reindeer from code |
| `src/server/PlayerData.luau` | Toy Book and lifetime numbers (cosmetic only; saving off by default) |
| `src/client/` | Screen display, reindeer animation, snow, sounds |
| `src/server/Tests/`, `src/client/Tests/`, `tools/studio/` | Automated tests. Folders named `Tests` are left out of the file you play and publish |
| `tools/build_place.py` | Builds the Studio place file from `src/` (`--with-tests` builds the test file) |
| `tools/studio_test.py` | Runs the automated tests in Studio |
| `QUICKSTART.md`, `docs/` | The parent's one-page guide and its pictures |
| `default.project.json` | The place layout, in Rojo's format |

### Rojo

`default.project.json` uses Rojo's format, so `rojo build` or `rojo serve` should work, but **Rojo has not been installed or tried on this project**. The Python builder above is the verified route.

## Rules for contributors

This repository is public. Never commit personal names, photos, credentials, private notes or any real child's information. No third-party scripts, paid assets, monetization or public publishing without the owner's approval.
