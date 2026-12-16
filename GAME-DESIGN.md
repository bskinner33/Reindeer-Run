# Reindeer Run — game design v0.4

## Approved rules
Competitive multiplayer race. First to complete all seven levels wins: Comet, Cupid, Donner, Vixen, Rudolph, Blitzen, Dancer. Reindeer are recognizable regular four-legged animals, sleeping beside presents. Picking up a present wakes the reindeer, which chases the carrier. Escape beyond its reach, return to your own base and open the present to reveal a magical toy. One successful present escape per level unlocks the next reindeer. No stealing from players or their bases. Getting caught costs the carried present and one of three lives; after the third catch, sit out for ten seconds then return to play. Players and Comet begin relatively slow, with Comet slower. Common, rare, epic and potentially other toy rarities grant magical powers.

## Recommended playable defaults (adjust after testing)
- 2–4 competitors; solo practice permitted. Equal starting stats every round. Mid-round joins wait for next race. First completed level seven ends race; results and automatic rematch. No persistent competitive power advantages.
- Safe line marks escape; return to base automatically on crossing for prototype, then explicitly open the present before advancing. One carried present at a time. Server owns all gift and level state. On catch, restore gift to arena and return player to base. Three lives reset after timeout; completed levels/toys retained within current round. No player combat.
- Initial speed 12 studs/s; deer 10–13.5 across seven levels; player cap 17. Common Wind-up Train (70%, +0.4 speed), Rare Magic Snow Globe (25%, +0.8 speed and +0.2s initial chase grace), Epic Toy Sleigh (5%, +1.2 speed and +0.5s grace). These are provisional, intentionally modest differences. Base grace 0.65s, cap 1.6s. Earned toys are free gameplay rewards, never paid random loot. Expand to visually distinctive powers after playtest, not before.
- Provide readable HUD with level, lives, speed, toy count, race countdown and winner. Clearly mark private bases and safe lines; mobile-compatible native prompts. Shared reindeer choose nearest eligible carrier. Prevent a gift from being claimed twice or opened at another base. Return unattended gifts; handle reset/death/disconnect and out-of-bounds safely.

## What the playable alpha does (developer decisions, v0.4)

The approved rules above are unchanged. Everything in this section is a developer choice made to turn them into a playable game. All numbers are provisional and live in `src/shared/Config.luau`.

### For the designers to decide

- **All nine reindeer.** The approved race has seven levels, so Dasher and Prancer were added as friendly reindeer hitched to Santa's sleigh in the village: you can walk up and pet them. All nine reindeer are in the game this way without making the race longer. If you would rather race all nine, set `NINE_REINDEER_RACE = true`: Dasher becomes level 3 (Racetrack Run) and Prancer level 6 (Prancing Peaks). Both ways have been test-played.
- **Seven toys to collect.** Common: Wind-up Train, Cuddly Teddy Bear, Little Toy Drum. Rare: Magic Snow Globe, Jolly Jack-in-the-Box. Epic: Comet's Toy Sleigh, North Star Wand. Names and looks are placeholders to change freely.

### The race

- **Rounds.** Waiting → countdown (15 s) → race → results (15 s) → countdown again. Up to four racers. With more than four players, those who sat out go first next time.
- **Solo practice.** One player alone plays a practice run (no win is recorded). When a second player arrives, practice ends and a real race starts after a 10-second countdown. If a race drops to one racer, it carries on as practice.
- **Joining late.** A player who joins during a race watches from the village and is in the next race.
- **Leaving.** A leaving player's present goes back to the paddock and their workshop is freed.

### Presents and the chase

- Each paddock has four presents: two **red** ones right beside the sleeping reindeer (short run, wakes it at point-blank range) and two **green** ones far behind it (long run past the reindeer, but a head start). This gives a real choice on every level.
- Taking a present wakes the reindeer after a short head start (0.65 s, raised by rare and epic toys up to 1.6 s). It chases the nearest player who is carrying a present and ignores everyone else.
- Crossing the green Safe Line secures the present and sends the player to their workshop. The reindeer cannot enter the safe zone. It then walks home and goes back to sleep.
- Only the present's owner can open it, and only at their own Toy Chest. Each opened present gives exactly one toy and unlocks exactly one level.

### The seven reindeer

| Level | Reindeer | Paddock | Personality |
| --- | --- | --- | --- |
| 1 | Comet | Sleepy Meadow | Slow sleepyhead; runs straight at you. For learning. |
| 2 | Cupid | Candy Cane Lane | A little quicker; starts to cut corners. |
| 3 | Donner | Thunder Ridge | First reindeer that stops, stomps and charges. |
| 4 | Vixen | Mischief Woods | Guesses where you will run; lots of trees to dodge. |
| 5 | Rudolph | Red-Nose Hollow | Glowing nose; charges from further away. |
| 6 | Blitzen | Lightning Lake | Fast, with quick charges. |
| 7 | Dancer | Starlight Stage | The finale: zig-zags while chasing and charges often. |

Speeds rise from 10 to 13.5 as approved, and each reindeer sleeps deeper in its paddock than the last, so runs get longer.

- **Exciting, not frightening.** A charge is always announced: the reindeer stops and stomps for about a second while a glowing lane on the ground shows exactly where it will dash. Step out of the lane and it rushes past, then stands dizzy for a moment. Reindeer have friendly faces, snore "Zzz" when asleep and say "phew" when they give up. Being caught is a gentle pop back to the workshop, never an attack.

### Lives, time-out and fair play

- Three hearts. A catch costs the carried present and one heart. The third catch is a 10-second sit-out at the workshop, then three hearts again; level, toys and powers are kept.
- Counted as a catch, so nobody can dodge a penalty: resetting or dying while carrying a present, leaving the paddock any way except across the Safe Line, and moving impossibly fast (teleport cheats). Resetting cannot shorten a time-out. A present that is already secured survives a reset.
- The server decides everything. Players' devices send no game commands at all; they only press the built-in prompts, and the server checks distance, ownership and timing every time.

### Toys and powers

- Rarity decides the power, as approved: Common 70% (+0.4 speed), Rare 25% (+0.8 speed, +0.2 s head start), Epic 5% (+1.2 speed, +0.5 s head start). Speed is capped at 17 and head start at 1.6 s. All toys of one rarity are equally strong.
- Powers last for the current race only. Every race starts everyone at speed 12 with no toys.
- **Toy Book and lifetime numbers** (races, wins, presents opened, great escapes, times caught, best finish) are kept between visits once the game is published. They are for fun only and are never read by the race rules, so returning players have no advantage.

### Screen and controls

- One button does everything: the on-screen prompt (E on a keyboard, tap on a touch screen). No other controls beyond walking.
- The screen shows the level track, hearts, speed, head start, toys, a standings board, a one-line "what to do now" message, and a floating arrow pointing at the next place to go.
- First visit shows a five-step "how to play" card. A noticeboard in the village repeats it.

## Not built yet

- Uploaded art, music or richer sounds. Sounds are little jingles made from Roblox's built-in effects.
- More toy powers beyond speed and head start (the design says to expand these after playtesting, not before).
- Player-versus-player interaction of any kind (the approved rules forbid stealing).

## Development milestones
RR01: run and repair two-client Comet loop and round lifecycle. RR02: complete all seven-stage race, balance rarity/powers, winner/reset, regression tests. RR03: recognizable animated reindeer, snow village, visual toy reveal, sounds and polish. RR04: private family playtest, desktop/mobile usability, exploit resistance and performance. RR05: adult approval before release. Do not add monetization, paid models, public publishing or real personal information. Keep the original game rules distinct from provisional developer choices.

Progress: RR01, RR02 and RR03 are built and machine-tested (see TESTING.md). RR04 (family playtest on real devices) is next and needs the owner. RR05 unchanged.
