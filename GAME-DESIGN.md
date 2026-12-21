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

## What changed in release candidate 2

The owner played release candidate 1 and asked for two things: much more room in the places where presents are taken, and opponents when nobody else is online. The rules above are untouched.

| Need | Decision |
| --- | --- |
| Bigger territories | Every region is about 1.7 times as deep (208 to 290 studs; it was 122 to 170), which is 2.2 to 2.3 times the ground. Each has 28 places for a present (was 14) with 14 out at a time (was 9), spread over the whole depth; more walls with more gaps, six to ten hiding places, two sledge runs and three or four landmarks. See "The world". |
| Nobody to race | AI racers take the workshops that people leave empty, up to six racers in all. To the rules they are ordinary racers. See "AI racers". |
| Still a chase on the late levels | In a deeper region a present close to the village is out of the reindeer's reach. From Vixen's level on there are few of those or none: Nova's presents are all inside her cave, Dancer's all behind the front curtain, and Blitzen sleeps on the ice between the first two channels with the golden presents round him. |
| Phones | The world is bigger, so each device is sent less of it at a time (288 studs round its player, from 384). |

## Playing together

- **Roblox decides who is in a server.** Pressing Play on the game's page puts a player into a server with room, as in any Roblox game. A server holds six (the owner sets "Maximum Visitor Count" to 6; see PUBLISHING.md). When a server is full Roblox starts another, and the two never interact.
- **Play With Friends** opens Roblox's own invitation window (`SocialService:PromptGameInvite`), offered only when Roblox says this account may send invitations. A friend who accepts arrives in the inviter's server. Friends can also join from Roblox's Friends list. All age, privacy and parental settings are Roblox's and are not worked round.
- **Private servers**, free, when the owner allows them: a server for one family. The session label says "Private".
- **One world, one race per server.** Everybody is in the same village and walks to the same regions. One countdown, the same on every screen; rematches start by themselves.
- **Join the race that is running.** A player who arrives during a race starts at level one straight away, at a free workshop or at one an AI racer gives up (see "AI racers").
- **Come back.** A player who drops out and returns to the same server during the same race carries on where they were (level, toys, hearts). Leaving while carrying a present costs what a catch costs.
- **Who is here.** The standings list everyone in the server, racing or waiting, with friends marked 🤝, and the AI racers marked "AI". Every player has a name tag visible from far away. A short server name ("sleigh name", such as `HOLLY-42`) under the standings and on the menu lets two people check they are in the same game.
- **States.** Waiting (an empty server), countdown (everybody in the village: this is the lobby), racing, results with the winner and standings, and the next countdown (the rematch, equal again). The menu's status line and the banner at the top say which one it is and how long is left.
- **The server log** gets one line whenever somebody joins or leaves or a race starts: numbers only, no names.

**None of this has run on Roblox's servers yet.** Studio has one server. RELEASE-CHECKLIST.md lists the live checks.

## AI racers

When fewer than six people are in a server, AI racers take the workshops that are left, so a child who plays when no friend is online still has a race. These are developer decisions; every number is in `Config.luau` under "AI racers".

- **Who they are.** Five characters, each with its own name, coat, hat and habits. **Jingle**, a cautious beginner: slow, takes the nearest present, likes hiding places, often misses a warning. **Frost**, a balanced competitor. **Peppermint**, an unpredictable explorer who wanders off to presents all over the region. **Blizzard**, an aggressive risk-taker who goes for red and gold and hardly stops. **Snowball**, skilled and strategic: quick to react, remembers the short cuts and the toys. When fewer than five are needed, which ones turn up changes from race to race.
- **Always marked as AI.** The name tag over each figure has a second line, "AI racer"; the figure has an "AI" badge on its back; the standings show "AI Frost" in pale blue; the results say "Frost (AI) wins!"; the menu and the countdown call them "AI racers (computer players, marked AI)". They are not Roblox players: no account, no avatar, no profile, no chat, not in Roblox's player list, and nothing about them is counted anywhere on the platform.
- **The same rules.** To the rule engine an AI racer is an ordinary racer. It has three hearts, loses its present and a heart when caught, sits out ten seconds after the third catch, opens presents only at its own chest, gets one toy per present from the same chances, has the same two sparks per present, and every step it takes is judged by the same movement checks. `src/server/Rivals.luau` can do exactly what a person's device can: ask to take a present, ask to open the chest, ask to press a power button, and say where the racer walked. It walks at no more than the speed the rules allow that racer at that moment, times its `pace`, which is never above 1. It never writes to a racer's record, and nothing is advanced by a timer: an AI racer on level five walked out four times and carried four presents home past four reindeer.
- **Not perfect, on purpose.** Each takes a moment to react, sometimes does not notice a warning at all, dithers after grabbing, fumbles at the present, forgets the crawl-throughs and its toys some of the time, stops to look about, takes a while choosing at the way in, and admires each new toy. Each likes a present that is further out than the easy one, and becomes more careful on a level after its reindeer has caught it.
- **Three difficulties.** `Config.RIVAL_DIFFICULTY` is `"Gentle"` (the default), `"Normal"` or `"Tough"`. It changes how sharp they are and how much time they take over things, never their speed limit, hearts or toys. Against pretend players in the rule tests, Gentle is a close race for somebody who needs six to ten minutes for the seven levels, Normal for about five minutes, Tough for about three (TESTING.md). Gentle is the default because the game is for children and a first race should not be lost to a computer every time; a grown-up will find Gentle easy.
- **Patience.** An AI racer that is ahead of the best person takes a longer look at each new toy: on Gentle 12 to 24 seconds for every level it is ahead, on Normal 5 to 9 seconds for every level beyond the first, on Tough none; never more than a minute in all (`Config.RIVAL_REST_MAX_SECONDS`). It is a handicap on the AI racer; no person is made faster or given anything, and an AI racer that is level or behind plays as it always does.
- **People always come first.**
  - Every race starts with six racers: the people who are there, and AI racers for the rest. Six people means no AI racers.
  - A person who arrives during a race joins straight away at level one. If a workshop is free they get it. If AI racers have them all, the one furthest behind makes way at once (of two that are level, one with empty hands). The present it was carrying goes back to its place, its toys leave the shelf and its figure is removed. Nothing it had passes to the person, and the race is not restarted for anybody.
  - A person who dropped out and comes back during the same race gets their own workshop, level, toys and hearts back, even if an AI racer moved in meanwhile.
  - A workshop that comes free during a race stays free for 20 seconds in case its owner returns. Then an AI racer joins there at level one, as a late arrival would.
  - When the last person leaves, the AI racers go too. They never keep a server or a race alive: a race in which no person moves for five minutes restarts as before, however busy the AI racers are.
- **What counts.** AI racers have no Toy Book, no trophies and no saved data, and nothing they do is counted for anybody. For a person, a race against AI racers counts as a race and winning it as a win (`Config.RIVAL_RACES_COUNT`; set it to false and only races that had another person in them count). When an AI racer wins, the results say so and nobody's wins change.
- **In the world.** Their figures are built from simple shapes like everything else. The server moves them; each device animates the arms and legs. Players walk through them, as they do through each other. A figure arrives on a device whole or not at all.
- **What they cost the server.** At most one of them works out a new route in any one update, and each at most every 1.2 seconds. TESTING.md has the measured time.
- **The switch.** `Config.RIVALS_ENABLED = false` gives the game exactly as it was in release candidate 1: a lone player gets a practice run.

**Nobody has raced them yet.** The tests show that they follow the rules and finish races. Whether they are fun to race, and whether Gentle is right for the family's ages, is for the next playtest; the three difficulty lines and the five lists of habits are there to be changed.

## The world

A round world. The **village** is in the middle: the big tree, the winners' podium, Santa's sleigh with Dasher and Prancer, and six workshops in a ring. The village is the safe zone, ringed by a glowing green line. Around it, side by side all the way round, are the seven reindeer's homes. Each is a wedge that starts at the village edge and gets wider as it goes out, 208 to 290 studs deep.

| Level | Reindeer | Home | What is there |
| --- | --- | --- | --- |
| 1 | Comet | Sleepy Meadow | Open snow. A paddock fence with plenty of gates, a sheep pen, an orchard hedge, a far fence; a windmill, a haystack and a barn. The presents nearest the village are a safe first try: Comet sleeps a long way back. |
| 2 | Cupid | Candy Cane Lane | A gingerbread village of sixteen houses: streets, alleys and back gardens, a fountain and two candy towers. She naps in the village square. |
| 3 | Donner | Thunder Ridge | A mountain path that zig-zags between five rock walls. The walls have no wide gaps at all: a reindeer goes round each one, a player squeezes through the cracks. Two peaks and a watchtower. He sleeps on the middle ledge. |
| 4 | Vixen | Mischief Woods | Thickets with hollow logs to crawl through, ten hiding places, two great trees, a tree house and a secret glade in the far corner. She dozes in the big clearing. |
| 5 | Nova | Glimmer Hollow | A cave. Three mouths, a first cavern, and behind it three chambers with cracks between them; crystal spires and a geode. Every present is inside. She sleeps in the middle chamber, whose only wide door is at the back. |
| 6 | Blitzen | Lightning Lake | A frozen lake cut by channels of open water, with bridges for everybody and stepping stones for players; igloos, two lighthouses, a far island behind a moat. He sleeps on the ice between the first two channels, with the golden presents round him. |
| 7 | Dancer | Starlight Stage | The front curtain, the main stage with its two wings, the back curtain, and behind it dressing rooms and prop stores; giant presents and a bandstand. Every present is behind the front curtain. She rests centre stage. |

- **No gates, no loading.** You walk from your workshop along the ring road and through an archway with the reindeer's name and number. During a race only *your* next reindeer's name floats above its archway.
- **Ways through.** Walls have wide openings that everybody (and the reindeer) can use, and narrow crawl-throughs marked with a green lamp that only players fit through: a shortcut the reindeer has to go round.
- **Hiding places.** Step into one while the reindeer is not close and has not seen you go in, and it loses you: it looks about, then walks home. Stay too long and it sniffs you out (Nova almost at once).
- **Ground.** Deep snow slows you; smooth ice speeds you up.
- **Sledge runs.** Two strips of polished ice in every region, with nothing standing on them. Anybody on one runs 22% faster, with or without a present. They are a quicker way across, not always the shortest.
- **Landmarks.** Three or four big things per region that can be seen from far off (a windmill, a watchtower, a tree house, a lighthouse...), so that "the present behind the igloo" means something.
- **Getting home.** You are safe the moment you are inside the village circle, anywhere along its edge. Nobody is teleported: you carry the present to your own toy chest yourself.
- **Caught.** You pop back to the edge of the village right beside that region, ready to try again. Only the third catch (the time-out) sends you to your workshop.
- **Size.** Racing ground about 357,000 square studs (159,000 in release candidate 1, 63,000 in v0.5): from 36,400 in Comet's meadow to 62,200 on Dancer's stage. The whole world reaches about 375 studs from the tree. With six racers spread over seven regions there is room: a region is 80 studs wide at the village and 280 to 360 at its far end. Everything is built by code from simple shapes. The world is streamed: a device holds what is within about 288 studs of its player (never less than 96), and Roblox pauses a player briefly rather than let them walk into a part of the world that has not arrived. Characters are always sent everywhere; each reindeer arrives whole or not at all. See TESTING.md for what was measured.

## Presents

- Every region has 28 places a present can be (13 green, 10 red, 5 gold); 14 are out at a time (7 green, 5 red, 2 gold). Which fourteen changes every race and from server to server. They are spread over the whole region: at least three in the near third, the middle and the far third, and at least six on either side.
- **Green**: the shorter runs. On the early levels some are close enough to the village to be safe; the later the level, the fewer of those, and from Nova on a present is never just outside the village.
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
- A race that had opponents counts as a race (and a win) for whoever finishes it, even if everyone else has left by then. AI racers are opponents (`Config.RIVAL_RACES_COUNT`). A run that was solo from start to finish, which only happens with the AI racers switched off, is practice.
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

RR01–RR03 (playable race, seven levels, art and animation), family-playtest readiness, v0.6 and v1.0 release candidate 1 are done. The owner played candidate 1 in Studio. **v1.0 release candidate 2** is this document: bigger territories and AI racers. It has passed the automated and simulator checks; it has not run on Roblox's servers, and nobody has played this version. Publishing, payments, account settings and merging are the owner's (RELEASE-CHECKLIST.md, PUBLISHING.md).

Rollback points: tag `v1.0.0-rc1` (the candidate the owner played: smaller territories, no AI racers), and tags `v0.5-alpha` and `v0.6` (private testing only: do not make those public).
