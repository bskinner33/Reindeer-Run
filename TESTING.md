# Reindeer Run — test results, known limitations, remaining tasks

Last updated 2026-12-17 for branch `feature/playable-race`. All runs were on one Windows 11 PC with Roblox Studio 0.751.

This file keeps five kinds of evidence apart, because they are not equally strong:

1. **Real session, automated** — a real Studio server with two, three or four real Roblox clients on this PC; characters really walk, prompts are really pressed by each client, the server and the client screens are inspected.
2. **Studio Device Simulator** — the same real sessions with the clients running inside Studio's phone and tablet simulator (real screen size, notch, touch thumbstick and jump button). It is still this PC's processor, graphics card, mouse and network: **it is not a real-device test.**
3. **Rule tests** — the game's rule engine and saving code run inside Studio's Luau engine with a fake clock, fake positions and a pretend data store. Fast and exact, but no real characters, physics, network or Roblox storage.
4. **Seen in pictures** — pictures of the test windows, looked at by the developer.
5. **Not tested** — nobody and nothing has checked it.

Nothing here has been played by a person yet, and nothing has run on a real phone or tablet. **Do not call the game ready until the family playtest below has been done.**

`python tools/studio_test.py all` runs everything in sections 1 to 3 except the device runs and the solo balance probe. The table is the last run of each suite on the final code of this milestone (17 December 2026, run suite by suite).

| Suite | What | Result |
| --- | --- | --- |
| `unit` | Rule tests: race rules 36, saving 16, test switch 4 | 56 passed, 0 failed |
| `release` | The file that would be published | 26 passed, 0 failed |
| `play` | Two clients, whole game | 94 passed, 0 failed |
| `hud` | Screen layout, PC window + ten modelled screens | 18 passed, 0 failed |
| `crowd4` | Four clients | 39 passed, 0 failed |
| `crowd3` | Three clients | 36 passed, 0 failed |
| `soak` | Four clients, five races in a row, then an idle race | 44 passed, 0 failed |
| `hud --device …` | Screen layout in the Device Simulator, five devices | all passed (below) |
| `levels` | One client, all seven levels (balance probe) | 9 passed, 0 failed |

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

### Three and four players: `crowd4` — 39 passed, 0 failed; `crowd3` — 36 passed, 0 failed

Every client is played at once by the test. Each run is one full seven-level race plus the start of a rematch, about three and a half minutes.

| Area | Checked in the real session |
| --- | --- |
| Start | All three or four players become racers, each at their own workshop, with equal stats; every screen's standings list them all |
| Gates | Everyone presses their own Travel Gate at the same moment; all arrive; the reindeer stays asleep |
| Same present, same moment | All four (or three) players press one present together: exactly one gets it, exactly one character carries a present. The others then press a second present together: again exactly one. Two carriers in one paddock each either escape or lose exactly their present and one heart |
| Opening together | Two players open at their own chests at the same moment: each gets exactly one toy and one level; nobody else gains anything |
| Leaving mid-race | A player leaves while carrying a present: removed, present back in the paddock (not lost, not duplicated), workshop freed, the race carries on as a real race, standings on screen shrink by one |
| Competing finish | Two players each complete six levels and hold their seventh present, secured. Both press their own Toy Chest at the same moment: the race ends with **exactly one winner**; the other keeps six levels and six toys; the results list winner, runner-up and others in order without the player who left; every remaining screen shows the results exactly once; pressing the chest again does nothing |
| Leaving between races | Four players: one leaves while the results are showing, and the rematch is a real race for the two who stay. Three players: the runner-up leaves during the countdown, and the rematch is a practice run for the one who stays |
| Rematch | Starts by itself; every race stat reset; shelves empty, presents back, reindeer asleep; a level can be completed again |
| Rules watch | About 17 times a second for the whole session the test checked that every owned present is held by exactly its owner, lives and toy powers are within limits and no two racers share a workshop: never broken (about 2,800 looks in each four-player run) |
| Health | No script errors on any client, no errors or warnings on the server, 60 updates per second, no update slower than 100 ms |

Which player wins the same-moment presses differs from run to run (it depends on whose press reaches the server first); the checks are about there being exactly one, not about who.

### Five races in a row: `soak` — 44 passed, 0 failed

Four clients play five 45-second races back to back (each ended by the race time limit, set short for the test), then a race that nobody plays. In every race two players play properly, one takes a risky present and stands still (caught again and again), and one takes a present and resets their character. In total: 30 toys won, 40 catches, 20 resets while carrying.

| Measured at the same quiet moment at the start of each later race | Race 2 | 3 | 4 | 5 | 6 |
| --- | --- | --- | --- | --- | --- |
| Objects on the server (without the players' own characters) | 4,061 | 4,061 | 4,061 | 4,061 | 4,061 |
| Objects in the world on a client | 4,031 | 4,031 | 4,031 | 4,031 | 4,031 |
| Screen objects on a client | 95 | 95 | 95 | 95 | 95 |
| Server script memory (KB) | 1,857 | 1,477 | 1,901 | 1,480 | 1,737 |
| Client script memory (KB) | 2,596 | 2,625 | 3,032 | 2,466 | 2,452 |
| Server total memory (MB, includes Studio itself) | 1,662 | 1,655 | 1,669 | 1,656 | 1,670 |
| Client total memory (MB, includes Studio itself) | 1,845 | 1,867 | 1,855 | 1,872 | 1,866 |

Server: 60 updates per second in every race, none slower than 100 ms. Client: 56 to 60 frames per second. Object counts were identical in all three runs of this test; script memory goes up and down as Roblox tidies it; total memory moves by 10 to 25 MB in both directions. Nothing keeps growing from race to race: no leak was found.

Run history, for honesty: this test passed, then failed once (33 passed, 6 failed), then passed. The failure was in the test, not the game: it looked at how the race had ended only after all four test players had finished what they were doing, and in that run one of them was slow, so the results screen had already given way to the next race. The test now looks at the moment the race ends, and the test players stop at once when a race is over (and that is checked). The measurements in the failed run were the same as in the others.

The same run checks on real clients what the rule tests check with a fake clock:

- **Race time limit:** each race ends with no winner, the screen says "Time's up!", and players were warned once beforehand. Every following race starts clean.
- **Idle restart:** with nobody moving, the players are warned, then told, and the race restarts with a countdown (after 14 seconds in the test; 5 minutes in the real settings) and everybody gets a fresh race. One player walking about keeps a race going past that time.

Limits: the whole session is about six and a half minutes. An hour-long family session has not been run.

### The file that would be published: `release` — 26 passed, 0 failed

`python tools/build_place.py` writes the file you play and publish. This suite opens that file in Studio and checks:

- it contains no test code at all: 14 scripts, none from a `Tests` folder, none of the test remote's or test service's names anywhere in any script, and no remote that a client could send game commands through;
- saving is off, the race has seven levels;
- in a real two-client session of that file the server reports test mode off, the only remote is the server-to-client message channel, and a normal race starts;
- a client that fires that channel at the server, sets fake attributes on itself and presses every prompt in the game from far away 38 times changes nothing on the server.

The test build (a separate file, never published) additionally refuses to enable its test controls unless three things are all true: it is running inside Studio, the place has never been published (place id 0), and it was started by the test tool. Those rules are rule-tested (4 tests).

Limit: this is still inside Studio. Nothing has been checked in a published experience, because nothing has been published.

### Solo practice, all seven levels: `python tools/studio_test.py levels` — 9 passed, 0 failed

One real client plays every level against the real reindeer using the "careful" green presents. The last six runs all finished all seven levels:

| Run | Time | Caught | Where |
| --- | --- | --- | --- |
| 1 | 135 s | 2 | Dancer ×2 |
| 2 | 106 s | 0 | — |
| 3 | 174 s | 4 | Blitzen ×3 (all by charges, with the worst possible toy luck), Dancer ×1 |
| 4 | 118 s | 1 | Blitzen ×1 |
| 5 (17 December) | 105 s | 0 | — |
| 6 (17 December, final code of this milestone) | 107 s | 0 | — |

After run 3, Blitzen's and Dancer's charge warnings were made 0.1 s longer; run 4 is with that change. One run is not proof that the change is enough: levels 6 and 7 are where a real player is most likely to be caught, and how hard they should be is a playtest question.

With `NINE_REINDEER_RACE = true` the same probe finished all nine levels (11 passed, 0 failed; caught twice, both on Dancer).

## 2. Studio Device Simulator: `python tools/studio_test.py hud --device <ids>`

The screen was laid out again for this milestone because the first layout collided with Roblox's own controls: on the PC window, Roblox's chat covered the hearts panel, the Help and Toy Book buttons and the left end of the level banner. Now nothing of ours is on the left of the screen at all (see GAME-DESIGN.md, "Screen and controls").

The `hud` suite walks one client through ten screen states (racing, Roblox chat open, a long pop-up message, toy reveal, time-out, Help, Toy Book, welcome card, results, results when time ran out) and checks in each: nothing of ours is off the screen, no fixed panels overlap each other, none overlaps Roblox's chat window, thumbstick or jump button (measured on that client), pop-up messages stay clear of the standings, no text is cut off, and no text is less than 11 pixels tall.

| Screen | How | Size (pixels) | Result | Smallest text |
| --- | --- | --- | --- | --- |
| PC window | real client | 1096 × 663 | pass | 16.6 px |
| Samsung Galaxy A06 | Device Simulator, touch | 705 × 338 | pass | 11.4 px |
| iPhone 13 | Device Simulator, touch | 749 × 388 | pass | 11.4 px |
| iPhone 16 Pro Max | Device Simulator, touch | 830 × 439 | pass | 11.4 px |
| Samsung Galaxy Tab A9 | Device Simulator, touch | 1339 × 798 | pass | 19.9 px |
| iPad (10th generation) | Device Simulator, touch | 1179 × 819 | pass | 20.5 px |
| Ten more sizes from 640 × 360 to 1920 × 1080 | calculated: the display laid out for that size on the PC client, with Roblox's controls placed where they were measured to be | — | pass | 11.4 px at the smallest |

(An iPhone XR run earlier in the work also passed; it was made before the last two checks were added.) Sizes are what the simulated client reported, inside the notch. The device runs were made earlier the same day than the last full run; the only code changed in between is in the test players' walking and pressing helpers, which the screen check does not use.

In some Studio sessions a test client starts without Roblox's top bar (the strip with the Roblox and chat buttons; the client then reports it as 0 pixels high instead of 58). The check passes in both states: the last PC-window run was without the top bar (smallest text 18.0 px), earlier runs of the same code with it (16.6 px). Whether that ever happens outside Studio is unknown; the display does not depend on it.

Found and fixed from these runs and their pictures:

- The level banner's second line was 10.95 pixels tall on a 640 × 360 screen: banner narrowed so the text stays at 11.4.
- Pop-up messages ("Is anyone playing? Walk a few steps…") ran over the standings on a small phone: they now use only the middle of the screen and shrink before they wrap further.
- One device run measured the screen before the simulator had finished switching to the device: the check now waits until two looks a second apart agree, and fails if the client is not a touch device.

Still visible in the pictures, not ours to fix:

- When a session starts, Roblox shows its own one-time notice "Chat translation is on for supported languages" under the chat button. On a phone it covers the left end of the level banner for a few seconds.
- The toy reveal card is drawn over the level banner and the hearts strip on a small phone for the few seconds it is shown. On purpose: on a 338-pixel-high screen the card cannot be readable and avoid both.

What the Device Simulator cannot tell: whether the buttons are comfortable for a child's thumb, whether 11-pixel text is readable on a real 6-inch screen held at arm's length, how fast a real phone draws the village, how Roblox's chat behaves on a real device, and anything about real touch (the simulator's "touch" is a mouse).

## 3. Rule tests: `python tools/studio_test.py unit` — 56 passed, 0 failed

**Race rules (36).** These cover every acceptance rule, including ones a real session cannot reach:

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
- Race time limit: ends the race with standings and no winner, counts as a race played but not a win; the rematch is clean; a win just before the limit still wins; zero switches it off
- Idle restart: warning, then restart; a successful prompt or walking a few studs counts as playing, fidgeting on the spot does not; waiting players get the next turn; all racers leaving is handled

**Saving (16), against a pretend data store.** Saving is off by default and then never touches the store, and it never switches on in an unpublished place. When on: stored numbers and this visit's are added together, and junk in the store is ignored; each save writes only what was earned since the last one, on top of whatever the store holds at that moment, so another server's save is never overwritten; a failed save loses nothing and counts nothing twice; two saves at once for one player cannot happen (the second waits, and later earnings go into the next write); a player who leaves while a save is running, or before their data has even loaded, still has this visit's numbers added on top of the old ones; a load that keeps failing lets the visit carry on and still cannot wipe old data; the last save is retried with a pause and gives up quietly after the set number of tries; rejoining while the earlier visit is still saving reads the finished save; when the server closes, everybody is saved at once and a data store that never answers cannot hold the server open for ever; Studio test players without a real account id are never stored; the regular two-minute save only writes for players with something new.

**Test switch (4).** The automated-test controls switch on only in Studio, only in a never-published place, only when started by the test tool.

The same run prints a balance table from simulated runners (see "Balance" below).

## 4. Seen in pictures

Pictures of the client windows from the runs above (`--shots`) were reviewed for: village and workshops, welcome card, level screen, paddocks for Comet, Cupid, Vixen and Dancer, a chase, the toy reveal card, results board with confetti, Toy Book and How to play panels, and (new) every screen state on the simulated Galaxy A06 and iPad. Found and fixed from the pictures: snow glare, the reveal card covering the view in the next paddock and showing through the results board, and the phone findings listed in section 2.

The pictures in `docs/` (used by QUICKSTART.md) come from these automated runs with `--plain-avatars`, which dresses the test players as plain coloured figures: Studio otherwise dresses every test player in the avatar of the account that is signed in. No picture of a real account's name or avatar is in the repository.

## 5. Not tested

- **People playing.** Whether it is fun, clear to a child, or fairly balanced for human reactions.
- **Real phones and tablets.** Everything in section 2 is Studio's simulator on a PC. Real touch, real thumb reach, readability on a real small screen, speed and battery on a real device, and the Roblox app's own behaviour on iOS and Android are untested.
- **A published experience.** Nothing has been published. Publishing, inviting early testers, joining from the Roblox app, and Roblox's age-check and Trusted Friends conditions are described from Roblox's documentation only.
- **Saving against Roblox's real storage.** Tested against a pretend store only, and switched off by default.
- **Real internet lag.** All clients ran on the same PC as the server. A laggy player's position reaches the server late, which could make a catch or a safe-line crossing feel unfair, or (rarely) trip the anti-teleport check.
- **More than four players in a real session**, and a player joining a real session in the middle of a race (both rule tests only; Studio starts all test clients together).
- **Hearing the sounds.** They load; nobody has listened to them.
- **Game controllers.**
- **Rojo.** `default.project.json` is in Rojo's format but Rojo was not installed.
- **Long sessions.** The longest run is five races in about six and a half minutes.
- **The full 20-minute time limit and 5-minute idle restart at their real lengths.** The rules were run with a fake clock at full length and on real clients with short settings (45 and 14 seconds).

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
- The Toy Book and lifetime numbers last for one visit (saving is switched off by default).
- A race that reaches the 20-minute limit has no winner, however far ahead somebody was.

## Family playtest checklist

Set-up is in [QUICKSTART.md](QUICKSTART.md) (one page) and [README.md](README.md#first-private-family-playtest). Play at least two full races with two or more players on different devices and note:

1. Could every invited player open the game? If not, what did Roblox say (age check, Trusted Friends, parental controls)?
2. Did every player find their workshop and gate without help?
3. Did the youngest player understand "grab, run to the green line, open at the chest"?
4. Phone or tablet: are the Grab / Travel / Open buttons easy to tap? Is any text too small to read? Does anything of ours sit under a thumb, the thumbstick, the jump button or Roblox's chat?
5. Is the chase exciting rather than scary? Is the charge warning noticed?
6. Which level felt too hard or too easy? How many times was each player caught?
7. Did anything unfair happen (caught after crossing the line, a present vanishing, a time-out that felt wrong)?
8. Did the race end with one clear winner, and did the next race start by itself with everyone reset?
9. Any stutter or slow-down, and on which device?
10. What do the designers want changed about the toys or the reindeer personalities?

## Remaining tasks

1. Owner: review the pull request; publish privately and do the family playtest (RR04).
2. Fix whatever real phones and tablets show.
3. Tune `Config.luau` from the playtest answers (reindeer speeds, charge warnings, lives, toy chances, the 20-minute and 5-minute limits).
4. Owner: try saving in the published private experience (README, "Saving the Toy Book between visits"); only then consider switching it on by default.
5. Later polish: richer sounds and music, more toy powers, more scenery — after the rules feel right.
