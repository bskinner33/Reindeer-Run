# Reindeer Run

A competitive Christmas loot-and-escape Roblox game for 1–4 players. Sneak up to a sleeping reindeer, grab a present, outrun the reindeer to the green Safe Line, then open the present at your own workshop to discover a magic toy. The first player to beat all seven reindeer wins.

## Status

**Playable alpha, verified in Roblox Studio on one PC. Not published anywhere.** The whole race (solo practice and a two-player race, rematch, a player leaving, cheating attempts) has been played end to end by an automated test in a real Studio server with real clients. It has **not** yet been played by people, on phones or tablets, or over the internet. See [TESTING.md](TESTING.md) for exactly what was and was not tested, and [GAME-DESIGN.md](GAME-DESIGN.md) for the rules and the decisions made while building.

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
   It writes the game to `build/ReindeerRun.rbxlx`.
2. In Roblox Studio choose **File → Open from File…** and pick `build/ReindeerRun.rbxlx`.
3. Press **Play** (F5) to try it alone as a practice run.
4. To try it with two players on this one PC: in the test-mode list beside the Play button choose **Server & Clients** (older Studio: **Test** tab → **Clients and Servers** → **Local Server**), set **2 players**, and press **Start**. Studio opens one window per player. Press **Stop** (or **Cleanup**) when finished.

After changing any file in `src/`, run step 1 again and reopen the file. Do not edit the game inside Studio: the place file is rebuilt from `src/` every time.

## First private family playtest

Playing together on different devices needs the game to be on Roblox as a **private** experience. Only the owner can do this; nothing has been published so far. These are owner steps in Studio (menu names can differ slightly between Studio versions):

1. Open `build/ReindeerRun.rbxlx` as above.
2. **File → Publish to Roblox As…**, create a new experience, give it a name, and save. New experiences are **private** by default. Leave it private.
3. **File → Game Settings → Permissions.** Keep playability set to **Private**. Under **Collaborators**, add each family member's Roblox username and give them **Play** permission. (Alternative: set playability to **Friends** if everyone is on your Roblox friends list.)
4. Each player opens Roblox on their PC, tablet or phone, finds the experience (share its link from the Creator Dashboard, or have them join you from the friends list once you are in), and presses **Play**.
5. Play at least two full races. The checklist of things to watch for is in [TESTING.md](TESTING.md#family-playtest-checklist).

To update the game later: rebuild, open the new file, then **File → Publish to Roblox As…** and choose the existing experience to overwrite it.

In a published game the Toy Book and lifetime numbers are saved between visits (this has not been tested yet). They never give race power: every race starts everyone at the same speed with no toys.

## Changing how it plays

Every number lives in [src/shared/Config.luau](src/shared/Config.luau): lives, time-out length, speeds, each reindeer's behaviour, toy chances and powers, countdown lengths. Two switches worth knowing:

- `Config.NINE_REINDEER_RACE` — `false` (default): the approved seven-level race, with Dasher and Prancer living in the village as friendly reindeer you can pet. `true`: all nine reindeer are race levels (Dasher becomes level 3 and Prancer level 6).
- `Config.STUDIO_SELF_TEST` — runs the rule tests every time the game starts in Studio and prints the result to the Output window.

## Running the tests

```
python tools/studio_test.py unit      # 29 rule tests + a balance table
python tools/studio_test.py play      # real session: 1 server + 2 clients play a whole game
python tools/studio_test.py levels    # one real client plays all seven levels
python tools/studio_test.py all       # unit + play
python tools/studio_test.py levels --shots   # also save pictures of the test windows to build/shots/
```

Each command rebuilds the place, starts its own Studio in the background, and closes it when done. A Studio window you already have open is left alone. `play` takes about three minutes; do not click inside the test windows while it runs.

## What is where

| Path | What it is |
| --- | --- |
| `src/shared/Config.luau` | Every rule and balance number |
| `src/shared/Layout.luau` | Where the village, workshops, paddocks, presents and props go |
| `src/server/RaceCore.luau` | The rules of the game. No Roblox calls, so it can be tested with a fake clock |
| `src/server/Main.server.luau` | Connects the rules to Roblox: players, prompts, movement, saving |
| `src/server/World/` | Builds the village, workshops, paddocks and reindeer from code |
| `src/server/PlayerData.luau` | Toy Book and lifetime numbers (cosmetic only) |
| `src/client/` | Screen display, reindeer animation, snow, sounds |
| `src/server/Tests/`, `tools/studio/` | Automated tests |
| `tools/build_place.py` | Builds the Studio place file from `src/` |
| `default.project.json` | The place layout, in Rojo's format |

### Rojo

`default.project.json` uses Rojo's format, so `rojo build` or `rojo serve` should work, but **Rojo has not been installed or tried on this project**. The Python builder above is the verified route.

## Rules for contributors

This repository is public. Never commit personal names, photos, credentials, private notes or any real child's information. No third-party scripts, paid assets, monetization or public publishing without the owner's approval.
