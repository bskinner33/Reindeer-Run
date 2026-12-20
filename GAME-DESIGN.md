# Reindeer Run — game design v1.0

## Approved rules (unchanged)
Competitive multiplayer race. First to complete all seven levels wins: Comet, Cupid, Donner, Vixen, Nova, Blitzen, Dancer. (The designers' fifth reindeer was Rudolph. For the public game the name and look are original, because Rudolph is a protected character: see PUBLISHING.md, "Names and characters". Her place in the race and her behaviour are unchanged.) Reindeer are recognizable regular four-legged animals, sleeping beside presents. Picking up a present wakes the reindeer, which chases the carrier. Escape beyond its reach, return to your own base and open the present to reveal a magical toy. One successful present escape per level unlocks the next reindeer. No stealing from players or their bases. Getting caught costs the carried present and one of three lives; after the third catch, sit out for ten seconds then return to play. Players and Comet begin relatively slow, with Comet slower. Common, rare, epic and other toy rarities grant magical powers. Equal starting abilities every race. Dasher and Prancer are friendly village reindeer. No monetization, no paid loot boxes, no permanent competitive advantages.

Everything below is a developer choice made to turn those rules into a game. All numbers are provisional and live in `src/shared/Config.luau`.

## What changed for the public release (v1.0)

The owner decided to release publicly rather than wait for another private playtest. The rules above are untouched. These are the developer's decisions for a game that strangers can join:

| Need | Decision |
| --- | --- |
| Public multiplayer | Roblox's own matchmaking, friend invitations and private servers. The v0.6 system that moved everybody into the oldest server is removed: it would have moved strangers about and interrupted races. Each server runs its own race. |
| A way in | A main menu (Play Now, Play With Friends, How to play, Controls, Settings) over the live game. The race never waits for it. |
| First-time players | The objective bar counts the four steps of the first present and words them for the device in hand; one-time tips at the first catch and the first power. |
| Rare toys must not decide the race | Magic sparks (two button presses per present carried), a one-charge shield that uses a spark, lower speed cap, later reindeer shake magic off sooner, and a new single Mythic power in place of the old bundle. See "Powers". |
| Cheating | A movement check for every racer, not only carriers, in two parts (jumps, and lasting pace). See SECURITY.md. |
| Phones | The world is streamed to each device; a "Fewer effects" setting that also switches itself on. |
| Coming back | Trophies and a saved Toy Book: written, tested against a pretend store, and switched off until verified live. |
| Names | Level five is Nova. |

Earlier decisions (one open world without gates, the village as the safe place, late joiners join the running race, 30 toys in five rarities, six racers) stand. What the first family playtest said, and how v0.6 answered it, is in the history of this file at tag `v0.6`.

Automated tests check that the rules hold. They do not check that the game is fun.

## Playing together

- **Roblox decides who is in a server.** Pressing Play on the game's page puts a player into a server with room, as in any Roblox game. A server holds six (the owner sets "Maximum Visitor Count" to 6; see PUBLISHING.md). When a server is full Roblox starts another, and the two never interact.
- **Play With Friends** opens Roblox's own invitation window (`SocialService:PromptGameInvite`), offered only when Roblox says this account may send invitations. A friend who accepts arrives in the inviter's server. Friends can also join from Roblox's Friends list. All age, privacy and parental settings are Roblox's and are not worked round.
- **Private servers**, free, when the owner allows them: a server for one family. The session label says "Private".
- **One world, one race per server.** Everybody is in the same village and walks to the same regions. One countdown, the same on every screen; rematches start by themselves.
- **Join the race that is running.** A player who arrives during a race starts at level one straight away at a free workshop. A solo practice run becomes a real race, with a short countdown, when a second player arrives.
- **Come back.** A player who drops out and returns to the same server during the same race carries on where they were (level, toys, hearts). Leaving while carrying a present costs what a catch costs.
- **Who is here.** The standings list everyone in the server, racing or waiting, with friends marked 🤝. Every player has a name tag visible from far away. A short server name ("sleigh name", such as `HOLLY-42`) under the standings and on the menu lets two people check they are in the same game.
- **States.** Waiting (an empty server), countdown (everybody in the village: this is the lobby), racing, results with the winner and standings, and the next countdown (the rematch, equal again). The menu's status line and the banner at the top say which one it is and how long is left.
- **The server log** gets one line whenever somebody joins or leaves or a race starts: numbers only, no names.

**None of this has run on Roblox's servers yet.** Studio has one server. RELEASE-CHECKLIST.md lists the live checks.

## The world

A round world. The **village** is in the middle: the big tree, the winners' podium, Santa's sleigh with Dasher and Prancer, and six workshops in a ring. The village is the safe zone, ringed by a glowing green line. Around it, side by side all the way round, are the seven reindeer's homes. Each is a wedge that starts at the village edge and gets wider as it goes out, 120 to 170 studs deep.

| Level | Reindeer | Home | What is there |
| --- | --- | --- | --- |
| 1 | Comet | Sleepy Meadow | Open snow, fences, hay bales, a barn and a windmill. The reindeer sleeps at the far end. |
| 2 | Cupid | Candy Cane Lane | A gingerbread village: streets and alleys between houses, a fountain. She naps in the village square. |
| 3 | Donner | Thunder Ridge | A mountain path that zig-zags between rock walls, with a peak. He sleeps on the middle ledge. |
| 4 | Vixen | Mischief Woods | Thick woods, hollow logs, a great tree, the most hiding places. She dozes in the clearing. |
| 5 | Nova | Glimmer Hollow | A cave with two mouths, pillars and glowing crystals. |
| 6 | Blitzen | Lightning Lake | A frozen lake: open water to go round, bridges, smooth ice, a lighthouse. He sleeps on the island. |
| 7 | Dancer | Starlight Stage | Curtains, giant presents, bright lights, a bandstand. She rests centre stage. |

- **No gates, no loading.** You walk from your workshop along the ring road and through an archway with the reindeer's name and number. During a race only *your* next reindeer's name floats above its archway.
- **Ways through.** Walls have wide openings that everybody (and the reindeer) can use, and narrow crawl-throughs marked with a green lamp that only players fit through: a shortcut the reindeer has to go round.
- **Hiding places.** Step into one while the reindeer is not close and has not seen you go in, and it loses you: it looks about, then walks home. Stay too long and it sniffs you out (Nova almost at once).
- **Ground.** Deep snow slows you; smooth ice speeds you up.
- **Getting home.** You are safe the moment you are inside the village circle, anywhere along its edge. Nobody is teleported: you carry the present to your own toy chest yourself.
- **Caught.** You pop back to the edge of the village right beside that region, ready to try again. Only the third catch (the time-out) sends you to your workshop.
- **Size.** Racing ground about 159,000 square studs against 63,000 in v0.5; the whole world reaches about 250 studs from the tree. Everything is built by code from simple shapes. The world is streamed: a device holds what is within about 384 studs of its player (never less than 96), and Roblox pauses a player briefly rather than let them walk into a part of the world that has not arrived. Characters are always sent everywhere; each reindeer arrives whole or not at all. See TESTING.md for what was measured.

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
| ⚡ Zoom | button | Faster by 5 → 7 for 2 → 2.8 s; rests 18 → 14 s |
| 💨 Dash | button | A burst forward for about a third of a second; rests 14 → 10 s |
| 🎭 Decoy | button | Drops a decoy the reindeer chases instead of you for 2.5 → 4 s; rests 40 → 28 s. Only while you are being chased |
| ❄ Snow Flurry | button | Slows your level's reindeer to half speed or less for 2.5 → 3.5 s; rests 36 → 26 s |
| 🎵 Lullaby | button | **Mythic only.** Sings the reindeer chasing you back to sleep for 3.5 s; rests 50 s. Only while you carry a present and it is awake and after you |
| 🛡 Lucky Shield | by itself | Blocks one catch, using one magic spark; comes back when you open a present. One charge at most |
| 👟 Swift | by itself | A little faster while carrying: +0.25 → +1.0 |
| 🤫 Head Start | by itself | The reindeer takes longer to wake, up to +0.95 s |
| 🛷 Trail Boots | by itself | Faster whenever you are not carrying a present |
| ✨ Extra Spark | by itself | **Legendary.** One more magic spark per present |
| ❤ Warm Heart | at once | Gives back a lost heart |

Button powers appear as big buttons at the bottom of the screen (number keys 1–5 on a keyboard) and show a countdown while they rest.

### Keeping rare toys from deciding the race

With the v0.6 powers a lucky bag made every level automatic: in the first balance table of this work, a pretend beginner with three Epic toys brought home 21 of 21 green presents and 15 of 15 red ones on every level. v1.0 bounds what toys can add up to:

- **Magic sparks.** While you carry a present you may press power buttons twice (three times with Santa's Sleigh Bell). Sparks come back with the next present. Buttons pressed with nothing in hand are free, except that a Zoom or Dash pressed just before a grab and still running counts as a press for that present. More toys give more *choice* of what to press, not more presses.
- **The Lucky Shield** holds one charge and uses a spark when it blocks, so it competes with your buttons instead of adding to them.
- **Later reindeer shake magic off sooner.** Decoy, Snow Flurry, Lullaby and the dizziness after a shield last 90% as long on Vixen, 80% on Nova, 65% on Blitzen and 55% on Dancer.
- **Speed cap.** All Swift toys together add at most 1.0 to a carrier's 12 (it was 1.5).
- **The Mythic toy** used to give Zoom, Dash, Decoy, Flurry and a shield at once. It now gives one thing nothing else gives: Lullaby.

The same table after these changes is in TESTING.md. In short: the weakest bag still completes every level; the luckiest bag makes the early levels easy and leaves the last three a real chase.

## The reindeer

Reindeer speeds still rise from 10 to 13.5 as approved; a player carrying a present runs at 12. What makes later levels harder is behaviour, not speed.

- **All of them** find their way round walls and scenery, gallop when you are far ahead and slow to their chasing speed when close, never enter the village, and go for the nearest carrier (never a player without a present).
- **Comet** runs straight at you and yawns before starting. Level one is for learning.
- **Cupid** hops: she stops, a ring appears on the ground, and she pounces into it. Leave the ring.
- **Donner** stomps, then charges down a glowing lane. Step aside.
- **Vixen** runs to where you are going, not where you are, and pounces.
- **Nova** notices you from far away, charges from further, and sniffs out a hiding player quickly. Her antlers glow.
- **Blitzen** charges twice in a row.
- **Dancer** weaves as she chases and both pounces and charges.

Every special move is announced: the reindeer stops for about a second, the ground shows exactly where it will land or run, the screen shows a big warning ("STOMP! Leave the red lane!"), and there is a sound. After a miss the reindeer stands dizzy for a moment.

**Kept exciting, not frightening.** Friendly faces, "Zzz" when asleep, "phew" when they give up. Being caught is a gentle pop back to the village edge.

**Every level can be done with the weakest toys.** The rule tests include pretend players with no powers at all, a slow reaction (0.6 s) and a pause of 0.7 s after grabbing; they still get a green present home on every level: every time on Comet, about every second try on Blitzen and Dancer, where a miss costs a heart and another go (see TESTING.md for the numbers). Whether the levels feel right for the family's ages is a playtest question.

## Lives, time-out and fair play

- Three hearts. A catch costs the carried present and one heart. The third catch is a 10-second sit-out at the workshop, then three hearts again; level, toys and powers are kept.
- Counted as a catch, so nobody can dodge a penalty: resetting or dying while carrying, leaving the region any way except into the village, moving faster than your legs allow while carrying, leaving the game while carrying. Standing on top of scenery is no escape: the reindeer reaches you there.
- Moving impossibly with nothing in hand costs nothing: you are put back where you were a moment ago ("Whoa, too fast!").
- Resetting your character with a present that is already safe keeps the present and brings you back where you were in the village, not to your workshop: the walk home is part of the race.
- A race that had opponents counts as a race (and a win) for whoever finishes it, even if everyone else has left by then. A run that was solo from start to finish is practice.
- The server decides everything. A player's device sends only two kinds of thing: Roblox's built-in prompt presses (grab, open), and "I pressed this power button". The server checks distance, ownership, whether you have that power, whether it has rested and whether you have a spark, every time. SECURITY.md has the full review.
- A race ends after 25 minutes with "Time's up!" and no winner (only finishing level seven wins). A race nobody is playing restarts after five minutes.

## Screen and controls

Made for children who do not read much yet.

- **Main menu** on arrival: Play Now, Play With Friends, How to play, Controls, Settings, with the race's state and the server's name. A loading card covers the first seconds.
- **What to do next** is one short line at the bottom ("Follow the arrow to COMET!", "Sneak up and GRAB a present!", "RUN back to the village!", "SAFE! Open it at YOUR toy chest!") with an arrow beside it that turns to point the way. During a player's first present it also counts the steps, 1/4 to 4/4.
- In the world: a bouncing arrow over the goal ("THIS WAY!", "GRAB!", "SAFE HERE!", "OPEN HERE!") and a trail of sparkles along the ground leading to it.
- Hearts, sparks (✨2) and power buttons sit together at the bottom centre. Warnings appear large under the level banner.
- **Toy Book**: all 30 toys with their powers, and twelve trophies. A collection only.
- **Settings**: Music, Sounds, Fewer effects. For this visit, on this device; they change nothing about the race. Fewer effects (less snow and sparkle, no confetti, flashing or spinning, no shadows or bloom) switches itself on when the frame rate stays under 22 for twenty seconds.
- Nothing of ours is on the left (Roblox's chat and thumbstick) or the bottom right (jump button).
- One prompt button does grabbing and opening (E on a keyboard, tap on a touch screen, X on a gamepad).
- When somebody wins: their name large on every screen, confetti, and fireworks over the village.

## Trophies and the Toy Book

Cosmetic only. Twelve trophies (`Config.TROPHIES`), each "a number the server counted reached a value": first present, 50 presents, a gold present, 25 escapes, all seven levels, finishing without being caught, staying to the end of a race, a win, ten wins, ten different toys, a Mythic toy, every toy. The server awards them; a device cannot claim one. They give no speed, hearts, powers or toys, and a test fails if a trophy is ever given any field other than a picture, a name, a sentence and a target.

Saving these between visits is written and switched off (`SAVE_LIFETIME_STATS = false`). With saving off they last for the visit.

## Not built

- Uploaded art or recorded music. Sounds are jingles made from Roblox's built-in effects and the music is a music box of old tunes played on one of them. Nobody has listened to either yet.
- Gamepad buttons for the powers.
- Roblox badges (they are created on the Creator Hub by the owner; the trophies are inside the game).
- Anything to buy.

## Milestones

RR01–RR03 (playable race, seven levels, art and animation), family-playtest readiness and v0.6 are done. **v1.0 release candidate 1** is this document. It has passed the automated and simulator checks; it has not run on Roblox's servers or been played by people. Publishing, payments, account settings and merging are the owner's (RELEASE-CHECKLIST.md, PUBLISHING.md).

Rollback points: tags `v0.5-alpha` and `v0.6` (private testing only: do not make those public).
