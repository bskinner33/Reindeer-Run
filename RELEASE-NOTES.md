# Reindeer Run — release notes

## 1.0.0 release candidate 3 — 22 December 2026

The owner played candidate 2. Racing the AI racers was fun. The rest was not ready: the territories were still too small, presents near the way in could be taken without meeting the reindeer, it was not clear how to use a toy or whether it did anything, walking back to your own toy chest was confusing, and the lobby was hard to understand. This candidate is a redesign of those things, not a change of numbers.

**One rule of the original game changes, at the owner's request:** a present is opened where you stand, as soon as you are safe, instead of at your own toy chest.

### For players

- **Santa's Race Headquarters.** Everybody arrives in front of the big tree, at a start line with six coloured places. The other racers are already standing on it. One big button, **READY TO RACE**, puts you on the line; alone, the race starts five seconds later, with a 3-2-1 on the screen. With other people it waits up to 20 seconds for them, and never for somebody who does not press. Nobody is put into a race they did not ask for.
- **Bigger territories, and every present guarded.** Each territory is about 1.8 times the size it was. There are 40 places a present can be (28 before), with 20 out at a time (14 before), and **none of them is near the way in**: green presents lie in a ring round the sleeping reindeer, red ones beyond it, gold ones right beside it or deep in the territory behind it. To take any present you have to go in, wake the reindeer, and get away.
- **Golden presents are worth it.** A golden present never holds a Common toy, and every second one holds an Epic toy or better (a green one: about one in six).
- **OPEN PRESENT.** Cross the green safe line and a big button appears. Press it and the present opens where you stand. No walk to a toy chest. The workshops are still there, as trophy rooms that fill with the toys you find.
- **Your first toy has a button.** The first present of every race holds a toy with Zoom or Dash, for everybody alike, and the game asks you to try it straight away.
- **Powers you can find and see.** Button powers are big buttons with their key on them (Q, R, F, C, V, or a tap). A button glows while its power works and shows the seconds while it rests, and says why when it cannot be used. Powers that work by themselves have their own strip marked AUTO. In the world: a bubble round you while the Lucky Shield is ready, which bursts when it saves you; a bar that counts your head start down while the reindeer wakes; streaks at your heels when a toy makes you faster; snow round a slowed reindeer.
- **A card for every toy** with its name, how rare it is, whether its power is a button or automatic, what it does and its numbers.
- **AI racers look better.** Their names fit in the race table, their name tags no longer show through walls or cover each other, they move smoothly, hold their presents up, cast their magic and jump for joy. "1 toy", not "1 toys".
- **Results.** The first three stand on the podium; then everybody is back at headquarters.

### Under the bonnet

- **Reindeer are no faster than a carrier.** They chase at 10 to 12 (a carrier runs at 12; the fastest was 13.5), and still gallop to catch up when they are far behind. With every present guarded, the runs home are long, and a reindeer that is simply faster catches everybody on them. The later reindeer are dangerous for what they do, not for their speed.
- **Every present place is measured.** A check has pretend players with no toys take each of the 280 places six times and run home. It fails if any present can be taken without the reindeer coming near, or if a green present cannot be brought home at all. A place nobody gets home from is tried twelve more times, then by pretend players with toys: no present may be out of reach even with toys. The same check measures the pursuit on every run home (how much of it the reindeer is after the runner, the charges and leaps to dodge, the longest stretch of plain running) and what there is to choose from on the way. The tables are in TESTING.md.
- **Phones and tablets.** With the new lobby and the wider race table, six things on small or very large touch screens overlapped or were cut off (the Help and Toy Book buttons under Roblox's jump button, the lobby's title, the toy card on the smallest phone, one long message). Found by the screen-layout session and fixed in the screen.
- **Dash really dashes.** On a real client the dash was nearly over before the character had picked up speed. The player's own device now carries the dash out at the speed the server set, no faster; the server judges the result with the same movement checks as any other step.
- **Nobody walks into the podium.** The AI racers' way from one territory to the next went straight past the winners' podium and could clip the end of its solid back board; test players walking the same line were stopped there. The way now goes round it. Found by the three-, four- and six-client sessions.
- **The one message a device may send** is now called `Press` and carries one short word: a power's name, `Open` or `Ready`. The server opens a present only for the racer it saw take it and carry it over the line, only inside the safe zone, and only once (SECURITY.md).
- **A quick look round, in Studio only.** `python tools/build_place.py --review` builds a second file with a small panel: jump to any of the seven territories, get every magic toy, refill magic and hearts. It is for the owner's review of the game; it is a separate file, the panel and its server code are left out of the file that is played and published (the build stops if a trace of them is found), and even inside the review file they start only in Studio, in a file that was never published (README.md, "Looking round quickly").
- **New tests**: the first minutes of a new player from headquarters to the second reindeer (`slice`); every toy power used on a real client with the character's and the reindeer's real movement measured (`powers`); the present measurements (`map`); rule tests for headquarters, opening, the first toy and present placement. Tests run one at a time by themselves now: a second run waits for the first.

### Not yet

- Played by anybody. Automated players cannot say whether the territories feel exciting, whether the powers are noticeable enough for a child, or whether headquarters is clear. That is what the next playtest is for.
- Settled for difficulty. In the simulations a handful of toys makes levels five and six nearly certain for a pretend runner, the slowest pretend player never beats the Gentle AI racers, and two gold presents come home only with toys. Left for the playtest to judge (RELEASE-CHECKLIST.md, section 9).
- Tidied on the screen. A few small things seen in pictures were left as they are: RACE AGAIN sits over the toy strip after a win, and on a phone the AUTO strip is very small and name tags can crowd each other at headquarters (TESTING.md, section 5).
- Run on a real phone or on Roblox's servers. See RELEASE-CHECKLIST.md.
- Proper game-controller support. A game controller has basic buttons (X opens a present, Y is READY TO RACE, L1 and R1 are the first two powers), but the screen does not show them and nobody has tried them with a controller.

## 1.0.0 release candidate 2 — 20 December 2026

(Tag `v1.0.0-rc2`. Played by the owner in Studio.)

The owner played candidate 1 and asked for two things: more room where the presents are, and somebody to race when no friend is online. No rule of the game has changed.

### For players

- **Much bigger reindeer homes.** Each of the seven is about 2.3 times the size it was. There are 28 places a present can be in each (14 before), with 14 out at a time (9 before), spread from the village edge to the far corners.
- **More ways through.** More walls with more gaps, crawl-throughs that only a player fits through, six to ten hiding places in every home, and two **sledge runs** of polished ice in each: run along one and you go faster.
- **Landmarks.** A windmill, candy towers, a watchtower, a tree house, a geode, lighthouses, a bandstand: three or four in every home, so you can tell where you are.
- **Later homes are cleverer.** Comet's meadow still has safe presents near the village for a first try. Nova's presents are all inside her cave; Dancer's are all behind the curtain; Blitzen sleeps on the ice in the middle of the golden ones.
- **AI racers.** When fewer than six people are playing, Jingle, Frost, Peppermint, Blizzard and Snowball take the other places. They are computer players, marked "AI" over their heads, on their backs and in the standings. They walk out, grab presents, get chased and caught, lose hearts, sit out time-outs, open presents at their own workshops, find toys and use them, and they can win. They follow exactly the same rules as people and have no secret advantages.
- **People come first.** A person who arrives takes an AI racer's place straight away, at level one, without the race stopping for anybody else. Six people means no AI racers.
- **Races against AI racers count.** They are races, not practice, and winning one is a win.
- **The race table fits six names on small phones.** With six racers always in it, the table's rows now get shorter on a short screen so the Help and Toy Book buttons stay clear of Roblox's jump button.

### Under the bonnet

- **One set of rules.** To the rule engine an AI racer is an ordinary racer. The part that decides what it does can only ask for what a player's device can ask for, and every step it takes goes through the same movement checks.
- **Three difficulties** (`Config.RIVAL_DIFFICULTY`: Gentle, which is the default, Normal and Tough) and a list of habits for each of the five, all in `Config.luau`. On Gentle and Normal an AI racer that gets ahead of the best person takes longer rests, so a child who keeps going can catch up; it never gets slower feet or easier reindeer, and on Tough it does not wait at all. `Config.RIVALS_ENABLED = false` gives the game as it was.
- **Nothing counted for an AI racer**: no saved data, no Toy Book, no trophies, no platform activity. A server with no people in it has no AI racers either.
- **Phones.** The world is bigger, so less of it is sent to a device at a time (288 studs round the player instead of 384). The AI racers' figures are built from simple shapes; the server moves one part of each and every device animates the rest.
- **New tests**: the AI racers' own rule tests, three real sessions (one person with five AI racers, three with three, six people), five races in a row with two people and four AI racers, and a map check that every gap, crawl-through and sledge run is clear. TESTING.md has the results.

### Not yet

- Played by anybody. Whether the AI racers are fun to race, and whether Gentle suits the family's ages, is what the next playtest is for.
- Run on a real phone or on Roblox's servers. See RELEASE-CHECKLIST.md.
- Gamepad buttons for the powers.

## 1.0.0 release candidate 1 — 19 December 2026

(Tag `v1.0.0-rc1`. Played by the owner in Studio.)

The first version meant for the public. It keeps every rule of the game the designers made (seven reindeer, grab and run, open at your own workshop, three hearts, a ten-second rest, no stealing, magic toys, everyone equal at the start) and changes what a public game needs.

### For players

- **A main menu.** Play Now, Play With Friends, How to play, Controls and Settings. The race never waits for the menu: press Play and you are in.
- **Play With Friends** opens Roblox's own invitation window. Friends are marked 🤝 in the standings.
- **A first-present guide.** The bar at the bottom counts the four steps (1/4 to 4/4) the first time, with words that match your device.
- **Magic sparks.** While you carry a present you can use magic twice. Choosing when matters more than having the most toys.
- **A new Mythic power: Lullaby.** Santa's Magic Sack sings your reindeer back to sleep for a few seconds. Powerful, once in a long while, and it no longer hands out every other power at once.
- **Fairer rare toys.** The Lucky Shield blocks one catch and uses a spark; later reindeer shake off decoys, flurries and lullabies more quickly; running speed from toys is capped lower.
- **Trophies.** Twelve little trophies in the Toy Book for things like your first present, a gold present, finishing without being caught and finding every toy. They are pictures only.
- **Nova.** The fifth reindeer is Nova of Glimmer Hollow, with a silvery coat and glowing antlers. She spots you from far away and sniffs out hiding places.
- **Music and settings.** A music box of old Christmas tunes, and switches for music, sounds and "Fewer effects". Fewer effects switches itself on if your device is struggling.
- **Fireworks** over the village when somebody wins.

### Under the bonnet

- **Roblox's own matchmaking.** The system that gathered everybody into the oldest server is gone. Each server runs its own race; nobody is ever moved between servers.
- **The world is sent to each device bit by bit** (instance streaming) instead of all 5,734 parts at once, for phones and tablets.
- **Stricter movement checks** for every racer, with or without a present, built to forgive a connection that stutters for a couple of seconds.
- **No shortcuts.** Jumping to a present or a chest and pressing in the same instant is refused; resetting your character with a safe present no longer skips the walk to the workshop; a Zoom pressed just before a grab counts as one of that present's two sparks.
- **A race stays a race.** If everyone else leaves, finishing still counts as a win.
- **A second pair of eyes.** An independent read of the code before this candidate found the points above and a handful more; all were fixed and each has a test (SECURITY.md).
- **Saved progress, ready but off.** The Toy Book, trophies, wins and best time can be kept between visits. This is switched off until it has been checked against Roblox's real storage.
- **No personal information** in the server log.

### Not yet

- Played by people, run on a real phone, or run on Roblox's servers in this version. See RELEASE-CHECKLIST.md.
- Gamepad buttons for the powers.

## Earlier versions

- **0.6 "Multiplayer & Fun"** (tag `v0.6`): one open world without gates, 30 toys in five rarities, power buttons, cleverer reindeer. Private family testing only.
- **0.5 alpha** (tag `v0.5-alpha`): the first playable seven-level race. Private family testing only.
