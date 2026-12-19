# Reindeer Run — game design v0.6 "Multiplayer & Fun"

## Approved rules (unchanged)
Competitive multiplayer race. First to complete all seven levels wins: Comet, Cupid, Donner, Vixen, Rudolph, Blitzen, Dancer. Reindeer are recognizable regular four-legged animals, sleeping beside presents. Picking up a present wakes the reindeer, which chases the carrier. Escape beyond its reach, return to your own base and open the present to reveal a magical toy. One successful present escape per level unlocks the next reindeer. No stealing from players or their bases. Getting caught costs the carried present and one of three lives; after the third catch, sit out for ten seconds then return to play. Players and Comet begin relatively slow, with Comet slower. Common, rare, epic and other toy rarities grant magical powers. Equal starting abilities every race. Dasher and Prancer are friendly village reindeer. No monetization, no paid loot boxes, no permanent competitive advantages.

Everything below is a developer choice made to turn those rules into a game. All numbers are provisional and live in `src/shared/Config.luau`.

## What the first family playtest said, and what v0.6 does about it

| The family said | What changed |
| --- | --- |
| "Players joined but ended up in separate worlds instead of racing together" | One shared, open world; a late joiner joins the race that is running; servers gather players into one; a "sleigh name" on every screen shows whether you are in the same game. See "Playing together". |
| Finding and entering the Travel Gate was confusing | There are no gates. You walk out of the village into the reindeer's home. An arrow on the screen, an arrow over the goal and a trail of sparkles on the ground always show where to go next. |
| The world is too small | The racing ground is about two and a half times larger: seven regions round one village, each with its own look, walls, shortcuts and hiding places. |
| Not enough presents | 14 places for presents in every region, 9 out at any time, in different places every race; when one is opened a new one appears somewhere else. |
| The same toys too often | 30 toys in five rarities; toys you have not found this visit come first. |
| Too easy | From the second level on the reindeer naps in the middle of its presents, finds its way round walls, gallops to catch up, and has its own special move. |
| Should be more enjoyable and social | Toy powers you use with a button (Zoom, Dash, Decoy, Snow Flurry), friends' names over their heads wherever they are, everyone in the same places. |

Whether these changes make the game fun is something only the second family playtest can say. The automated tests check that the rules hold; they do not check enjoyment.

## Playing together

- **One world.** Everybody is in the same village and walks to the same regions. In v0.5 each level was a separate far-away paddock reached by a gate, and anyone who joined during a race waited alone in the village: two ways of feeling "in separate worlds" even on the same server.
- **Join the race that is running.** A player who arrives during a race starts at level one straight away, if a workshop is free (six workshops). A solo practice run becomes a real race, with a short countdown, when a second player arrives. If all six workshops are taken, the newcomer is first in line for the next race.
- **Come back.** A player who drops out and returns during the same race carries on where they were (level, toys, hearts). Leaving while carrying a present costs what a catch costs, so leaving is never a way round a penalty.
- **Gathering into one server** (`PLAY_TOGETHER`). On Roblox's own servers, if a second server of the game starts while the first still has room, the newer server sends its players to the older one. It is switched off automatically in Studio and in private servers, moves nobody more than twice, and gives up quietly if Roblox refuses. **This has only been tested against a pretend Roblox**; the owner's test in the published game is the first real one (steps in QUICKSTART.md).
- **"Are we in the same game?"** Every server has a short name such as `HOLLY-42`, shown under the standings on every screen and in the Help panel. Same name on every screen means the same server. The server also writes one line to its log whenever somebody joins, leaves or a race starts.
- **Seeing each other.** Every player has a name tag that can be seen from far away and through scenery, with their workshop colour, level and hearts during a race. The standings list everyone here, racing or waiting.
- **Starting together.** One countdown, the same on every screen; everybody starts at their own workshop at the same moment; rematches start by themselves.

## The world

A round world. The **village** is in the middle: the big tree, the winners' podium, Santa's sleigh with Dasher and Prancer, and six workshops in a ring. The village is the safe zone, ringed by a glowing green line. Around it, side by side all the way round, are the seven reindeer's homes. Each is a wedge that starts at the village edge and gets wider as it goes out, 120 to 170 studs deep.

| Level | Reindeer | Home | What is there |
| --- | --- | --- | --- |
| 1 | Comet | Sleepy Meadow | Open snow, fences, hay bales, a barn and a windmill. The reindeer sleeps at the far end. |
| 2 | Cupid | Candy Cane Lane | A gingerbread village: streets and alleys between houses, a fountain. She naps in the village square. |
| 3 | Donner | Thunder Ridge | A mountain path that zig-zags between rock walls, with a peak. He sleeps on the middle ledge. |
| 4 | Vixen | Mischief Woods | Thick woods, hollow logs, a great tree, the most hiding places. She dozes in the clearing. |
| 5 | Rudolph | Red-Nose Hollow | A cave with two mouths, pillars and glowing crystals. |
| 6 | Blitzen | Lightning Lake | A frozen lake: open water to go round, bridges, smooth ice, a lighthouse. He sleeps on the island. |
| 7 | Dancer | Starlight Stage | Curtains, giant presents, bright lights, a bandstand. She rests centre stage. |

- **No gates, no loading.** You walk from your workshop along the ring road and through an archway with the reindeer's name and number. During a race only *your* next reindeer's name floats above its archway.
- **Ways through.** Walls have wide openings that everybody (and the reindeer) can use, and narrow crawl-throughs marked with a green lamp that only players fit through: a shortcut the reindeer has to go round.
- **Hiding places.** Step into one while the reindeer is not close and has not seen you go in, and it loses you: it looks about, then walks home. Stay too long and it sniffs you out (Rudolph almost at once).
- **Ground.** Deep snow slows you; smooth ice speeds you up.
- **Getting home.** You are safe the moment you are inside the village circle, anywhere along its edge. Nobody is teleported: you carry the present to your own toy chest yourself.
- **Caught.** You pop back to the edge of the village right beside that region, ready to try again. Only the third catch (the time-out) sends you to your workshop.
- **Size.** Racing ground about 159,000 square studs against 63,000 in v0.5; the whole world reaches about 250 studs from the tree. Everything is built by code from simple shapes; streaming is off (see TESTING.md for the part count and frame rates measured).

## Presents

- Every region has 14 places a present can be; 9 are out at a time (5 green, 3 red, 1 gold). Which nine changes every race and from server to server.
- **Green**: the shorter runs. On Comet's level they are well away from the reindeer; from the second level on, the reindeer sleeps among them, so every present starts a real chase.
- **Red**: deep in the region, beyond the reindeer. A long run home.
- **Gold**: right beside the sleeping reindeer.
- Red and gold presents are luckier (better toy chances), so risk is rewarded, but any present completes the level.
- When a present is opened, a new one of the same colour appears somewhere else a few seconds later. A present that is dropped (catch, leaving) goes back where it was.

## Magic toys

30 toys now; the list in `Config.TOYS` can grow to 60 or more without other changes (a toy without its own model borrows another's).

| Rarity | Chance (green present) | Red | Gold | Toys |
| --- | --- | --- | --- | --- |
| Common | 55% | 40% | 22% | 12 |
| Rare | 28% | 34% | 38% | 9 |
| Epic | 12% | 18% | 26% | 5 |
| Legendary | 4% | 6% | 10% | 3 |
| Mythic | 1% | 2% | 4% | 1 (Santa's Magic Sack) |

- **Fewer repeats.** Within a rarity, a toy you have not found during this visit always comes before one you have. After you have found them all, any may come.
- **A repeat is still worth having.** Finding the same power again makes it stronger (up to its top level). A toy that cannot make anything stronger gives back a heart instead.
- **Opening** shows the toy turning, its rarity, a picture and name of the power, and one short line on how to use it, with a burst of sparkles at the chest and a jingle that grows with the rarity.
- The Toy Book lists all 30 with the powers they give. It is a collection only.

### Powers

A toy gives one or more powers. Powers last for the current race only: every race starts everybody equal with none. **No power can touch another player**: they change your own running or your own level's reindeer, nothing else.

| Power | How | What it does (level 1 → top) |
| --- | --- | --- |
| ⚡ Zoom | button | Much faster for 2 → 2.8 s; rests 18 → 14 s |
| 💨 Dash | button | A burst forward for about a third of a second; rests 14 → 10 s |
| 🎭 Decoy | button | Drops a decoy the reindeer chases instead of you for 3 → 5 s; rests 40 → 28 s. Only while you are being chased |
| ❄ Snow Flurry | button | Slows your level's reindeer to half speed or less for 2.5 → 3.5 s; rests 36 → 26 s |
| 🛡 Lucky Shield | by itself | Blocks one catch (two at top level); comes back when you open a present |
| 👟 Swift | by itself | A little faster while carrying, up to +1.5 |
| 🤫 Head Start | by itself | The reindeer takes longer to wake, up to +0.95 s |
| 🛷 Trail Boots | by itself | Faster whenever you are not carrying a present |
| ❤ Warm Heart | at once | Gives back a lost heart |

Button powers appear as big buttons at the bottom of the screen (number keys 1–4 on a keyboard) and show a countdown while they rest.

## The reindeer

Reindeer speeds still rise from 10 to 13.5 as approved; a player carrying a present runs at 12. What makes later levels harder is behaviour, not speed.

- **All of them** find their way round walls and scenery, gallop when you are far ahead and slow to their chasing speed when close, never enter the village, and go for the nearest carrier (never a player without a present).
- **Comet** runs straight at you and yawns before starting. Level one is for learning.
- **Cupid** hops: she stops, a ring appears on the ground, and she pounces into it. Leave the ring.
- **Donner** stomps, then charges down a glowing lane. Step aside.
- **Vixen** runs to where you are going, not where you are, and pounces.
- **Rudolph** notices you from far away, charges from further, and sniffs out a hiding player quickly.
- **Blitzen** charges twice in a row.
- **Dancer** weaves as she chases and both pounces and charges.

Every special move is announced: the reindeer stops for about a second, the ground shows exactly where it will land or run, the screen shows a big warning ("STOMP! Leave the red lane!"), and there is a sound. After a miss the reindeer stands dizzy for a moment.

**Kept exciting, not frightening.** Friendly faces, "Zzz" when asleep, "phew" when they give up. Being caught is a gentle pop back to the village edge.

**Every level can be done with the weakest toys.** The rule tests include pretend players with no powers at all, a slow reaction (0.6 s) and a pause of 0.7 s after grabbing; they still get a green present home on every level: every time on Comet, about every second try on Blitzen and Dancer, where a miss costs a heart and another go (see TESTING.md for the numbers). Whether the levels feel right for the family's ages is a playtest question.

## Lives, time-out and fair play

- Three hearts. A catch costs the carried present and one heart. The third catch is a 10-second sit-out at the workshop, then three hearts again; level, toys and powers are kept.
- Counted as a catch, so nobody can dodge a penalty: resetting or dying while carrying, leaving the region any way except into the village, moving impossibly fast (teleport cheats), leaving the game while carrying. Standing on top of scenery is no escape: the reindeer reaches you there.
- The server decides everything. A player's device sends only two kinds of thing: Roblox's built-in prompt presses (grab, open), and "I pressed this power button". The server checks distance, ownership, whether you have that power and whether it has rested, every time.
- A race ends after 25 minutes with "Time's up!" and no winner (only finishing level seven wins). A race nobody is playing restarts after five minutes.

## Screen and controls

Made for children who do not read much yet.

- **What to do next** is one short line at the bottom ("Follow the arrow to COMET!", "Sneak up and GRAB a present!", "RUN back to the village!", "SAFE! Open it at YOUR toy chest!") with an arrow beside it that turns to point the way.
- In the world: a bouncing arrow over the goal ("THIS WAY!", "GRAB!", "SAFE HERE!", "OPEN HERE!") and a trail of sparkles along the ground leading to it.
- Hearts and power buttons sit together at the bottom centre. Warnings appear large under the level banner.
- The first visit shows a four-picture card (present, reindeer, toy chest, trophy). The same four steps are on a board at every workshop.
- Nothing of ours is on the left (Roblox's chat and thumbstick) or the bottom right (jump button).
- One prompt button does grabbing and opening (E on a keyboard, tap on a touch screen).

## Not built yet

- Uploaded art, music or richer sounds (sounds are jingles made from Roblox's built-in effects).
- A real-device check of anything (the owner's second playtest is the first).
- Private-server or friend-invite buttons inside the game: Roblox's own "Join friend" and the early-tester link are used instead.
- Saving the Toy Book between visits is written but switched off (`SAVE_LIFETIME_STATS = false`) until the owner has verified it in the published game.

## Milestones

RR01–RR03 (playable race, seven levels, art and animation) and the family-playtest readiness work are done. RR04: first family playtest done by the owner; **v0.6 answers its feedback and is ready for the second playtest**, which needs the owner (see TESTING.md, "Second family playtest"). RR05: adult approval before any release. No monetization, paid models, public publishing or real personal information.

`v0.5-alpha` (git tag) is the version the first playtest used; it is kept as a rollback point.
