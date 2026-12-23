# Reindeer Run — release notes

## 1.0 — approved for release, 23 December 2026

Version 1.0 is the build of release candidate 4, unchanged. The owner played candidate 4 in Roblox Studio on 23 December 2026 and reported: **"RC4 owner acceptance passed - approved for v1.0 release."** All 12 categories on the owner's acceptance form passed. The owner finished a whole nine-level race in about nine minutes. Approved by name: Beacon, headquarters, the AI racers' appearance, the magic toys, finding the way, the territory sizes, the victory celebration and the rematch. On difficulty: one AI racer reached level 7 while most of the others were still on levels 2 and 3, and the owner is comfortable with that for the first release. **A feature freeze is in effect:** no change to difficulty, no new features, the approved build kept as it is, and only genuine release blockers found in live testing are fixed.

This is one adult playing in Studio (kind: People). It is not a child playing, and not the game on Roblox's servers or on a real phone: those are still to come (the live checks, and RELEASE-CHECKLIST.md, section 4: races with other people).

The build keeps the number it was tested and approved under: its first log line says `v1.0.0-rc4`. Renumbering it would mean building a different file. What remains is the owner's: publishing privately, the live checks, the listing, and going public (RELEASE-CHECKLIST.md, section 10). Saving stays off.

The description for the game's page was shortened to fit Roblox's box of about 1,000 characters (release/LISTING.md). Nothing in the game changed.

## 1.0.0 release candidate 4 — 23 December 2026

(Written before the owner's acceptance test above.)

The owner played candidate 3 in Studio and approved the core game: the territory sizes, the presents and where they are, meeting the reindeer, the escapes, opening in the safe zone, the automatic toy effects, the toy rewards, racing the AI racers, how a race starts, and playing again. The owner still asked for: all nine reindeer as levels, a final boss, active toy powers that are easier to use, clearer transitions between levels, a more professional headquarters, better-looking AI racers, a bigger winning moment, the listed screen defects fixed, and care for phones. This candidate is those things. The owner wants no further major additions after it unless a release blocker is found.

**One rule of the original game changes, at the owner's request:** the race has nine levels, not seven. Dasher and Prancer are levels now, and the ninth reindeer is a final boss. The owner approved his name: "Beacon - The Legendary Ninth Reindeer".

**Nobody has played this candidate.** It has not run on Roblox's servers or on a real phone.

### For players

- **Nine reindeer.** Comet, Cupid, Prancer, Donner, Vixen, Dasher, Blitzen, Dancer and Beacon, in that order. The first to beat all nine wins.
- **Prancer and the Jingle Fairground** (level 3, a new territory). "Hop, hop, hop! He never stops prancing": quick little pounces, one after another. A fence with turnstiles, a midway between hedges, the carousel square where he naps, market stalls, a big top and a carousel.
- **Dasher has the cave** (level 6, Glimmer Hollow), with the long fast dash and the keen nose that level had before. The level called Nova is gone.
- **Beacon, the final boss, at Starlight Summit** (level 9, a new territory). He is this game's own reindeer: frost-white, bigger than the others, with a midnight-blue cape, a gold star on his brow and glowing antlers. He hunts with light.
  - *Starlight Search.* His antlers brighten for about a second, then a beam of light sweeps slowly across the slope. A patch of light on the ground shows where it is. Stand behind rock, a crystal spire or a boulder, or in an ice cave, and it does not find you.
  - *Star Mark.* If the light finds you while you carry one of his presents, a gold star glows over you for a few seconds. It costs no heart and no present. While it glows, hiding places do not hide you.
  - *Northern Lights Charge.* He charges a marked racer down a lane of light, aimed at where they stood. Step out of the lane.
  - A Decoy draws his light and his charge, a Lullaby puts the light out, a Snow Flurry slows the sweep and the charge.
- **A finale.** Beating Beacon wins the race, and it does not look like finishing any other level: "BEACON IS BEATEN!" on every screen, the northern lights over the village, a gold CHAMPION star over the winner, then the podium, fireworks and confetti.
- **A results card.** Who won, the standings, the race's time, and your own race: reindeer beaten, toys found, hearts lost and one or two things you did well. RACE AGAIN is the one big button.
- **Magic buttons you can read.** Each has a big picture, its name, its key on a key cap, and says which state it is in: READY, ON!, resting (a bar and the seconds), or why it cannot be used (NO SPARKS, IT IS ASLEEP, CHASE ONLY). Sparks are tokens beside the hearts while you carry a present. Your first button has a TRY IT bubble. The AUTO strip is bigger.
- **From one level to the next.** "LEVEL 3 COMPLETE!", then "NEXT: LEVEL 4 - DONNER" with the place and what the reindeer is known for, and "FINAL BOSS" before Beacon. The game does not stop for it. The sparkle trail now leads round walls by a way you can walk, and a column of light stands at the next territory's way in.
- **A chase warning on the screen**, with an arrow towards the reindeer.
- **Santa's Race Headquarters looks like a race.** A gateway, a start grid with a chequered line and numbered places, a sign over the line, two race clocks, a podium with three heights, bunting, and a plate at every territory's way in.
- **AI racers look like five different racers.** A skater, an elf, a sledge racer, a candy cane and a snowball puffer, each in its own colour with an "AI" race bib on chest and back. They stand, walk, run, carry, cast, jump for joy, stumble when caught, sit out a time-out, and celebrate on the podium. Their name tags are plates that fade with distance and keep out of each other's way.
- **Gentle waits for you.** On the default difficulty an AI racer that is ahead of every person takes a much longer look at each new toy: half a minute to a minute for every level it is ahead.
- **A longer race.** A race may last 50 minutes before "Time's up!" (25 before).

### Under the bonnet

- **The order of the levels is a developer decision.** The owner proposed Dasher, Dancer, Prancer, Vixen, Comet, Cupid, Donner, Blitzen and then the boss, as a provisional order. It was not used: in the order above every approved territory keeps its approved reindeer and difficulty, only the cave needed a new owner, the one new ordinary territory comes early, and Beacon is last. The order is the order of the entries in `Config.LEVELS` (GAME-DESIGN.md, "What changed in release candidate 4").
- **Narrower territories.** Nine territories share the circle round the village that seven shared. Each is about a quarter narrower from side to side than in candidate 3; the seven old ones are as deep as they were. There are 40 places for presents in each, 360 in all, laid out again and measured. Loose scenery was cut by about a fifth per territory. The world still has more in it than candidate 3's: 14,194 parts where there were 12,297.
- **Dancer's territory is Spotlight Stage** (it was Starlight Stage), so that it does not clash with Starlight Summit.
- **Dasher and Blitzen charge more often, with longer warnings.** A charge comes round about every four and a half seconds on their levels (6 and 6.8 before), and each is announced for longer. Dasher's dash also starts from nearer (20 studs, 26 before) and is a little slower. The aim is that two button presses no longer cover a whole run home, while a racer with no toys has more dodges to make, and easier ones. Dancer rests a little longer between her special moves (6.2 seconds, 5.4 before). Some of these numbers are easier than in candidate 3 and some are harder; GAME-DESIGN.md has the table.
- **Toy magic wears off sooner on the last four levels**, so that toys help there but do not do the running.
- **Tried and dropped: one spark on two levels.** Giving Dasher's and Blitzen's presents one spark instead of two was tried and measured. It made no difference, because a single well-timed button press was enough, so it was withdrawn. Every present holds two sparks on every level, as before.
- **Tried and dropped: a much longer wait on Gentle.** It stretched a race to over half an hour without helping the slowest pretend player, who is held back by being caught, not by the AI racers. The moderate setting was kept.
- **Beacon's first search was moved.** His green presents, beside his bed, are meant to be the fairest and the far red and gold ones the hardest. The developer measured it the other way round at first, and moved the first search of a chase until the order was as intended. His red and gold presents are meant for racers with toys.
- **Beacon's light is the server's.** Where it points, what casts shadow, who is found and who is marked are worked out on the server from the territory's plan. A device draws the light; it cannot hide from it or mark anybody.
- **One new value from the server to each device** (`RRPath`, the corners of the way for the sparkle trail). Nothing new can be sent by a device: there is still one message, `Press`, carrying a power's name, `Open` or `Ready`.
- **No difficulty choice for private servers.** Considered and not added: it would be a second thing a device can ask the server for, and it cannot be exercised before the game is published.
- **One fix to the AI racers' walking.** An AI racer that opened a present just inside the safe line beside another territory's way in could stall there until its "stuck" recovery freed it. It now walks round by the ring road. Nothing else about how they play has changed.
- **Small things.** An AI racer's dot in the standings is the colour of its outfit and of its name tag's edge. The words SAFE ZONE painted on the ground at each way in were drawn sideways in candidate 3; they are the right way round now.
- **Screen defects from candidate 3's list, fixed:** RACE AGAIN over the toy strip; the small AUTO strip; the time-out dimming not reaching the screen's edges; name tags running through the level row; rest-time numbers over key letters; the chase label hidden behind the carried present; "press q"; the stray "+1" (now "+1 heart" or "+1 spark"); the headquarters sign hidden behind the countdown panel.
- **New tests.** A real session with Beacon (`boss`, part of `all`): one client goes to his level with the review tools, stands in his light, is marked and charged, then tries to bring a present home. Rule tests for his light, mark and charge. The `boss` session also checks the finale: every screen is told that Beacon is beaten, the northern lights are out, and the champion's star is over the winner. It slows Beacon for its first part only, so that his light finds a player who stands still before he does, and uses his real speed for the attempt to bring a present home. The `map` check covers 360 places: every green one on every level must come home with no toys; on the eight levels before the boss no more than one in twenty red or gold places may be out of reach without toys; Beacon's red and gold places are counted by themselves, and each must come home with toys. The repeated-race sessions (`soak`, `soakai`, `soak6`) now report a device's memory by kind, and check that the game's own share (instances, scripts, signals, screens) does not keep growing from race to race. The staged picture session has a scene of Beacon's light. A fourth pretend person, the "young player", in the AI racer tables. The one-suite-at-a-time lock now covers the whole PC, so two checkouts cannot run Studio at once.
- **The review file** (Studio only, never published) has nine level buttons; the last is marked "(final boss)".

**Tested**, all in Roblox Studio on one PC (TESTING.md has every figure). The whole regression was run twice in the night of 22 to 23 December 2026. The first run found one fault in the game's screen (a message drawn over the results card; fixed), three places for presents that failed the map check (five green presents were moved) and one faulty test. In the second run, on the final code, these have passed: the rule tests (134 passed, 0 failed), `map` (6, 0), `release` (38, 0), `slice` (86, 0), `powers` (62, 0), `boss` (18, 0), `play` (139, 0), `hud` (51, 0), `rivals1` (51, 0), `rivals3` (61, 0), `crowd4` (48, 0), `crowd3` (45, 0), `soak` (46, 0), `soakai` (44, 0), `rivals6` (33, 0), `crowd6` (50, 0) and `soak6` (76, 0); then `review` (38, 0), `levels` (11, 0) and the screen on five simulated phones and tablets (18 or 19 checks each, 0 failed; Simulator, not real devices). The four tight-streaming sessions were then repeated on the final code and passed (139, 48, 51 and 61 checks, 0 failed). Nothing has run on Roblox's servers or on a real phone.

### Not yet

- Played by anybody. Automated players cannot say whether Beacon is exciting or too hard, whether the new buttons are clear to a child, or whether the narrower territories still feel large enough. That is what the owner's acceptance test is for.
- Approved for difficulty. The owner has not approved it, and Gentle has not been tried by a young child.
- Seen as the owner proposed it: the level order is the developer's, and the territories are narrower than the ones the owner approved. The red presents on Dasher's and Blitzen's levels are harder than they were in candidate 3: with no toys a pretend player brings one home about half as often.
- Run on a real phone or on Roblox's servers. See RELEASE-CHECKLIST.md.
- Proper game-controller support. A game controller has basic buttons (X opens a present, Y is READY TO RACE, L1 and R1 are the first two powers), but the screen does not show them and nobody has tried them with a controller.
- Settled for difficulty. In the simulations the young pretend player beats the Gentle AI racers in two races of three and the slow one in none, and the slow one alone does not finish nine levels inside the 50-minute limit. With no toys a pretend player brings a green present home on every level (at the fewest in 48 of 96 goes, on Dancer's level; 70 of 96 on Beacon's); six red and gold places before the boss, and eleven of Beacon's 24, come home only with toys. With a typical handful of toys a pretend runner still brings home 39 presents of 40 on Blitzen's level in one of the two tables. Left for the acceptance test to judge (RELEASE-CHECKLIST.md, section 9).

## 1.0.0 release candidate 3 — 22 December 2026

(Tag `v1.0.0-rc3`. Played by the owner in Studio, who approved the core game and asked for what candidate 4 adds.)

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
