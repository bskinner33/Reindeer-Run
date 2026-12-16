# Reindeer Run — test results, known limitations, remaining tasks

Last updated 2026-12-16 for branch `feature/playable-race`. All runs were on one Windows 11 PC with Roblox Studio 0.751.

This file keeps four kinds of evidence apart, because they are not equally strong:

1. **Real session, automated** — a real Studio server with real Roblox clients; characters really walk, prompts are really pressed by the client, the server and client screens are inspected.
2. **Rule tests** — the game's rule engine run inside Studio's Luau engine with a fake clock and fake positions. Fast and exact, but no real characters, physics or network.
3. **Seen in pictures** — pictures of the test windows, looked at by the developer.
4. **Not tested** — nobody and nothing has checked it.

Nothing here has been played by a person yet. **Do not call the game ready until the family playtest below has been done.**

## 1. Real session, automated

### Two-player game: `python tools/studio_test.py play` — 94 passed, 0 failed

One server and two clients play a whole game in about three minutes. What it proves:

| Area | Checked in the real session |
| --- | --- |
| Start | Countdown in the village; welcome card on first visit; both players become racers at separate workshops with equal speed (12) and three hearts; the screen shows level 1, hearts, speed and a guide arrow |
| Travel | Pressing your own Travel Gate takes you to the paddock; the reindeer stays asleep until a present is taken |
| Presents | Two players grabbing the same present at the same moment: exactly one gets it; the present vanishes for everyone; the carrier visibly holds it |
| Chase | Taking a present wakes the reindeer; it chases; crossing the Safe Line secures the present and no catch is possible afterwards; the reindeer walks home and sleeps |
| Opening | Only at your own Toy Chest; another player cannot open yours; one level and one toy per present; toy appears on the workshop shelf; the speed boost reaches the real character; reveal card shown; pressing again gives nothing |
| Cheating | Prompt pressed from across the paddock: rejected. Forged grab from 50 studs away or in the wrong paddock: rejected. Teleporting to the Safe Line while carrying: rejected, costs the present and a heart, present returns to the paddock |
| Catch | Standing still with a present: caught, present and one heart lost, sent back to the workshop, the screen shows it |
| Reset | Dying while carrying counts as a catch; respawn is at the workshop, not the paddock |
| Time-out | Third catch starts it; the player cannot move (even after respawning) and the gate refuses them; the screen shows it; it lasts the full 10 seconds; then three hearts, with level, toys and powers kept |
| Winning | One player completes all seven levels against the real reindeer; each present unlocks exactly one level; the race ends once; winner announced to both screens exactly once; standings in the right order; winner on the podium; nothing can be done during results |
| Rematch | A new race starts by itself; every race stat is reset for both players; shelves empty, all presents back, all reindeer asleep; level 1 can be completed again |
| Toy Book and help | Toy Book opens and lists this visit's toys and lifetime numbers; the collection gives no race power; How to play opens |
| Sounds | All six built-in sound files the game uses load on a client (loaded, not listened to) |
| Leaving | A player who leaves while carrying a present: removed from the race, present returned (not lost, not duplicated), workshop freed, the remaining player carries on as practice and can still play |
| Health | No script errors on either client and no errors or warnings on the server for the whole session. Server ran at 59–60 updates per second with 3,196 parts, with one pause of about a second while the world is built at start-up. Clients ran at about 60 frames per second (the window in front) and about 15 (the window Windows had put in the background) |

### Solo practice, all seven levels: `python tools/studio_test.py levels` — 9 passed, 0 failed

One real client plays every level against the real reindeer using the "careful" green presents. The last four runs all finished all seven levels:

| Run | Time | Caught | Where |
| --- | --- | --- | --- |
| 1 | 135 s | 2 | Dancer ×2 |
| 2 | 106 s | 0 | — |
| 3 | 174 s | 4 | Blitzen ×3 (all by charges, with the worst possible toy luck), Dancer ×1 |
| 4 | 118 s | 1 | Blitzen ×1 |

After run 3, Blitzen's and Dancer's charge warnings were made 0.1 s longer; run 4 is with that change. One run is not proof that the change is enough: levels 6 and 7 are where a real player is most likely to be caught, and how hard they should be is a playtest question.

With `NINE_REINDEER_RACE = true` the same probe finished all nine levels (11 passed, 0 failed; caught twice, both on Dancer).

## 2. Rule tests: `python tools/studio_test.py unit` — 29 passed, 0 failed

Also 29 of 29 with `NINE_REINDEER_RACE = true`. These cover every acceptance rule, including ones the real session cannot reach with two players:

- Two players start at separate bases with equal stats; a late joiner waits, then races; rejoining mid-race waits
- Solo practice; a second player turns it into a race; practice completion is not a win
- More than four players: those who sat out go first next time
- Pickup wakes the reindeer after the head start; competing pickups cannot duplicate a present
- A catch removes the present and exactly one life; the safe line stops catches; only your own base opens your own secured present; a carried (unsecured) present cannot be opened
- Third catch gives the 10-second time-out, then three lives, progress kept
- Reset while carrying is a catch; reset cannot shorten a time-out; a secured present survives a reset
- Disconnect returns the present and frees the base
- Gate, grab and open distance checks; teleport to the safe line rejected and penalised; leaving the paddock sideways while carrying is a catch
- Ordinary running, a bumpy frame rate and a 1.5-second freeze with catch-up do **not** trip the anti-teleport check
- Common, rare and epic toys have distinct, capped effects; toy chances add up to 100%
- First to finish the last level wins exactly once; the rematch resets everything
- Reindeer: catches a standing carrier, walks home and sleeps; chases the nearest carrier and ignores players without presents; later reindeer charge and stay out of the safe zone; never ends up inside a prop
- Two simulated players race a whole game against the reindeer

The same run prints a balance table from simulated runners (see "Balance" below).

## 3. Seen in pictures

Pictures of the client windows from the runs above (`--shots`) were reviewed for: village and workshops, welcome card, level screen, paddocks for Comet, Cupid, Vixen and Dancer, a chase, the toy reveal card, results board with confetti, Toy Book and How to play panels. Found and fixed from the pictures: snow glare, the reveal card covering the view in the next paddock and showing through the results board. Still visible: Roblox's own chat window briefly covers the hearts panel when a chat system message appears.

The pictures are from a 1096 × 663 window only.

## 4. Not tested

- **People playing.** Whether it is fun, clear to a child, or fairly balanced for human reactions.
- **Phones and tablets.** Touch prompts, the on-screen thumbstick next to the HUD, text size on a small screen, performance on a mobile device. The HUD scales with screen size by calculation only.
- **Three or four real players at once**, and more than four (rule tests only).
- **Real internet lag.** All clients ran on the same PC as the server. A laggy player's position reaches the server late, which could make a catch or a safe-line crossing feel unfair, or (rarely) trip the anti-teleport check.
- **Saving the Toy Book** between visits. It only switches on in a published game; the code path has never run.
- **Hearing the sounds.** They load; nobody has listened to them.
- **Game controllers.**
- **Rojo.** `default.project.json` is in Rojo's format but Rojo was not installed.
- **Long sessions** (the longest run was about three and a half minutes).

## Balance (provisional)

Simulated runners with a 0.35-second hesitation and 0.3-second reaction time, per level, for the slowest and typical toy luck:

- Levels 1–2: every route escapes, even running in a straight line.
- Levels 3–7: a runner who steps out of the glowing lane always escapes. A runner who ignores the lane and runs straight is caught on Donner and Rudolph (red presents) and on Vixen, Rudolph and Dancer (green presents).
- In real sessions the test player was only ever caught on Blitzen and Dancer (levels 6 and 7), up to four times in a run.

So the intended lesson — "watch for the stomp, step aside" — is required from level 3. Whether that is too hard or too easy for the designers' age group is the main thing the family playtest should answer. Every number is in `src/shared/Config.luau`.

## Known limitations

- A prompt only works while it is on the player's screen (standard Roblox behaviour). A player facing away from their gate must turn the camera; the floating arrow shows where.
- Anti-cheat is basic: the server checks distance, ownership and movement speed inside paddocks. Speed hacks slower than the tolerance (35% over the allowed speed) or cheating outside the paddocks are not detected. For a private family game this is documented rather than solved.
- A player whose character is flung or falls out of a paddock while carrying a present is treated as caught.
- Sounds are simple jingles from Roblox's built-in effects. There is no music.
- Toy powers are speed and head start only.
- If more than four players join, the extra players watch until the next race.

## Family playtest checklist

Set-up is in [README.md](README.md#first-private-family-playtest). Play at least two full races with two or more players on different devices and note:

1. Did every player find their workshop and gate without help?
2. Did the youngest player understand "grab, run to the green line, open at the chest"?
3. Phone or tablet: are the Grab / Travel / Open buttons easy to tap? Is any text too small? Does anything overlap the thumbstick or jump button?
4. Is the chase exciting rather than scary? Is the charge warning noticed?
5. Which level felt too hard or too easy? How many times was each player caught?
6. Did anything unfair happen (caught after crossing the line, a present vanishing, a time-out that felt wrong)?
7. Did the race end with one clear winner, and did the next race start by itself with everyone reset?
8. After leaving and coming back: is the Toy Book still filled in?
9. Any stutter or slow-down, and on which device?
10. What do the designers want changed about Dasher and Prancer, the toys, or the reindeer personalities?

## Remaining tasks

1. Owner: review the pull request; do the family playtest (RR04).
2. Tune `Config.luau` from the playtest answers (reindeer speeds, charge warnings, lives, toy chances).
3. Fix whatever the phone/tablet test shows.
4. Confirm saving works in the published private experience.
5. Designers' choice on nine race levels versus seven plus two village reindeer.
6. Later polish: richer sounds and music, more toy powers, more scenery — after the rules feel right.
