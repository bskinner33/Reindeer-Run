# Reindeer Run — game design v1.0

## Approved rules
Competitive multiplayer race. First to complete all nine levels wins: Comet, Cupid, Prancer, Donner, Vixen, Dasher, Blitzen, Dancer and, last, Beacon, the final boss. (The designers' ninth reindeer was Rudolph. For the public game the ninth reindeer is this game's own character, because Rudolph is a protected character: see PUBLISHING.md, "Names and characters". The other eight keep their traditional names.) Reindeer are recognizable regular four-legged animals, sleeping beside presents. Picking up a present wakes the reindeer, which chases the carrier. Escape beyond its reach and open the present to reveal a magical toy. One successful present escape per level unlocks the next reindeer. No stealing from players or their bases. Getting caught costs the carried present and one of three lives; after the third catch, sit out for ten seconds then return to play. Players and Comet begin relatively slow, with Comet slower. Common, rare, epic and other toy rarities grant magical powers. Equal starting abilities every race. No monetization, no paid loot boxes, no permanent competitive advantages.

**Two approved rules have changed, both at the owner's request.**

- **Release candidate 3.** The original rule was "return to your own base and open the present". Now a present is opened where the racer stands, as soon as they are safe.
- **Release candidate 4.** The original race had seven levels, with Dasher and Prancer as friendly village reindeer. Now all nine reindeer are levels, and the ninth is a final boss. The owner approved the boss's name: "Beacon - The Legendary Ninth Reindeer", and asked that the other eight keep their traditional names.

Everything else above is as first approved.

Everything below is a developer choice made to turn those rules into a game. All numbers are provisional and live in `src/shared/Config.luau`.

Automated tests check that the rules hold. They do not check that the game is fun.

## What changed in release candidate 4

The owner played release candidate 3 in Studio and approved the core game: territory sizes, how many presents there are and where, meeting the reindeer, the escapes, opening in the safe zone, automatic toy effects, toy rewards, racing the AI racers, how a race starts, and playing again. Those stay as they were. The table is what the owner still asked for. After this milestone the owner wants no further major additions unless a release blocker is found.

| What the owner asked for | Decision |
| --- | --- |
| All nine reindeer as competitive levels | Nine levels. Prancer has a new territory, the Jingle Fairground. Dasher takes Glimmer Hollow, the cave. Dasher and Prancer no longer stand hitched to Santa's sleigh in the village; the sleigh stays. See "The world" and "The reindeer". |
| A final boss | **Beacon, the legendary ninth reindeer**, at Starlight Summit, a new territory. He hunts with light: Starlight Search, the Star Mark and the Northern Lights Charge. Beating him is how a race is won. See "Beacon, the final boss". |
| Active toy powers easier to use | The magic buttons were rebuilt: a big picture, the name, the key on its own key cap, and one of four states in words (READY, ON!, resting, or the reason it cannot be used). Sparks are tokens that empty one by one. The first button a player gets has a TRY IT bubble. See "Screen and controls". |
| Clearer transitions between levels | "LEVEL n COMPLETE!", then "NEXT: LEVEL n+1 - NAME" with the place and the reindeer's signature move, without stopping play. The sparkle trail follows a way that can be walked, and a still column of light stands at the next territory's way in. |
| A more professional headquarters | Santa's Race Headquarters of the North Pole Racing Club: a gateway, a start grid with a chequered line and numbered places, a gantry sign, two race clocks, a podium with three heights, bunting, and a plate at every territory's way in. Looks only. See "Playing together". |
| Better-looking AI racers | Five different outfits, each with its own colour and an "AI" race bib on chest and back; more animation; name tags on plates. Looks only: how they play is unchanged, with one fix. See "AI racers". |
| A bigger winning moment | The finale: "BEACON IS BEATEN!", the northern lights over the village, a gold CHAMPION star over the winner, then the podium, fireworks, confetti and a results card. See "Results". |
| Gentle suitable for younger children | Gentle AI racers that are ahead of every person wait much longer. The owner played candidate 4 on 23 December 2026 and is comfortable with this difficulty for the first release (one AI racer reached level 7 while most were on levels 2 and 3); no young child has tried it yet. See "AI racers" and the open points under "Keeping rare toys from deciding the race". |
| The listed screen defects fixed; care for phones | Fixed: RACE AGAIN over the toy strip, the small AUTO strip, the time-out dimming not reaching the screen edges, name tags running through the level row, rest-time numbers over key letters, the chase label hidden behind the carried present, "press q", the stray "+1", and the headquarters sign hidden behind the countdown panel. |

Owner decisions in candidate 4:

- All nine reindeer race.
- A final boss, named Beacon, "The Legendary Ninth Reindeer". The other eight keep their traditional names.
- No monetization. Saving stays off until it has been verified against Roblox's real storage. No merging, publishing, spending or account changes without the owner's approval.
- No further major feature expansion after this milestone unless a genuine release blocker is discovered.

Developer decisions in candidate 4, for the owner to know about:

- **The order of the levels.** Comet, Cupid, Prancer, Donner, Vixen, Dasher, Blitzen, Dancer, Beacon. The owner proposed Dasher, Dancer, Prancer, Vixen, Comet, Cupid, Donner, Blitzen and then the boss, said that the order was provisional, and allowed the first eight to be adjusted to keep a sensible difficulty curve and reuse the existing territories. **The owner's proposed order was not used.** The reason: this way every approved territory keeps its approved reindeer and its approved difficulty. Only the cave needed a new owner, and Dasher has it. The one new ordinary territory, Prancer's, is at level three, where a new and untried territory does least harm. Beacon is last. To reorder, change the order of the entries in `Config.LEVELS`: that is the whole change. Every level would then have to be measured again, because each reindeer's numbers were tuned for its place in the order.
- **The level called Nova is gone.** Nova was this game's own stand-in for the protected red-nosed reindeer. Beacon replaces it as this game's own original ninth reindeer. Dasher has Nova's cave, with that level's long fast dash and keen nose.
- **Dancer's territory is now "Spotlight Stage".** It was "Starlight Stage"; the name was changed so that it does not clash with Starlight Summit.
- **Narrower territories.** Nine territories share the circle round the village that seven shared, so each is about a quarter narrower from side to side. The depths of the seven old ones are unchanged. See "The world".
- **Beacon's numbers** (how often his light sweeps, how long the mark lasts, how long his charge is announced, his speed). All in his entry in `Config.LEVELS`, and listed under "Beacon, the final boss".
- **Three reindeer changed.** Dasher and Blitzen charge much more often than their levels did in candidate 3, each charge with a longer warning; Dasher's dash also starts from nearer and is a little slower, and he gallops more slowly when catching up. Dancer rests a little longer between her special moves. Some of these numbers are easier (warnings, range, speed) and some are harder (how often). The reason is under "The reindeer": two button presses should no longer cover a whole run home, while a racer with no toys gets more dodges, and easier ones.
- **One spark on two levels was tried and dropped.** Giving Dasher's and Blitzen's presents one spark instead of two was tried and measured. It made no difference, because a single well-timed button press was enough, so it was withdrawn. Every present holds two sparks on every level, as in candidate 3.
- **Toy magic wears off sooner on the last four levels**, so that toys help there but do not do the running. See "Keeping rare toys from deciding the race".
- **Gentle waits longer.** A Gentle AI racer that is ahead of every person takes half a minute to a minute over each new toy for every level it is ahead, two and a half minutes at the most. A much longer wait was tried first and not kept. See "AI racers".
- **The race time limit is 50 minutes.** It was 25. Nine levels take longer than seven.
- **No difficulty choice for private servers.** It was considered and not added. It would be a second thing a device can ask the server for, and it cannot be exercised before the game is published. The difficulty stays one word in `Config.luau`.
- **A new value from the server to each device, `RRPath`:** the corners of the walkable way to where the arrow points. The server works it out from its own maps. It reads nothing from devices. See SECURITY.md.

Rules that did not change: three hearts and a ten-second time-out, a catch costs the carried present, no stealing, an equal start every race, free toys, no monetization, the server decides everything, saving stays off until verified, presents open where the racer stands once safe, six racers to a server, people before AI racers, and no reindeer chases faster than a racer carrying a present.

What the earlier candidates changed (public matchmaking, magic sparks, the movement checks, streaming, trophies, the first bigger territories, the AI racers, guarded presents, opening where you stand, headquarters and READY TO RACE, the `Press` remote) is in the history of this file at tags `v1.0.0-rc1`, `v1.0.0-rc2` and `v1.0.0-rc3`, and its present form is described below.

**The owner played candidate 4 in Studio on 23 December 2026 and approved it for the 1.0 release, as it is, with a feature freeze** (RELEASE-CHECKLIST.md, section 4). What is said below was written before that test and rests on automated runs in Studio and on reading the code, not on people; where it says that something is not approved or is for the owner to judge, the owner has since accepted it for the first release.

## Playing together

- **Roblox decides who is in a server.** Pressing Play on the game's page puts a player into a server with room, as in any Roblox game. A server holds six (the owner sets "Maximum Visitor Count" to 6; see PUBLISHING.md). When a server is full Roblox starts another, and the two never interact.
- **Santa's Race Headquarters** is where everybody arrives and where everybody is between races: the middle of the village, in front of the big tree and before Comet's gate. Its signs carry the name of the place and of the club, the North Pole Racing Club (both are this game's own). What is there, all of it for looks:
  - a gateway on the avenue from the big tree, with lanterns and the name of the place;
  - the start grid: a numbered place for each of the six racers (1 to 6, seven studs apart) and a chequered start line;
  - a gantry over the line with the name on it, and a race clock on a bracket at each end, where the racers on the line and the people waiting behind them can both read it;
  - the winners' podium beside the avenue, three heights marked 1, 2 and 3;
  - bunting, and a plate on the ring road in front of every territory's way in that names the territory.

  The racers who will be in the next race stand on the grid where everybody can see them, people and AI racers, each under a name tag.
- **READY TO RACE** is the one big button at headquarters. Pressing it puts the player on the start line.
  - Alone, the race starts five seconds after the press.
  - With other people, the first press starts a wait of 20 seconds for the others. When everybody who is there is ready the wait is cut to five seconds. Nobody has to wait for somebody who never presses.
  - For the last five seconds the racers are held on the line and a big 3-2-1 counts down on every screen.
  - Somebody who has not pressed is not in the race: no race starts for a player who is still reading a panel or has stepped away. They can press at any time and join the running race at level one.
- **Play With Friends** opens Roblox's own invitation window (`SocialService:PromptGameInvite`), offered only when Roblox says this account may send invitations. A friend who accepts arrives in the inviter's server. Friends can also join from Roblox's Friends list. All age, privacy and parental settings are Roblox's and are not worked round.
- **Also at headquarters**: Toy Book, Controls, Settings, How to play. None of them is needed to start.
- **Private servers**, free, when the owner allows them: a server for one family. The session label says "Private".
- **One world, one race per server.** Everybody is in the same village and walks to the same territories.
- **Join the race that is running.** A player who arrives during a race sees headquarters and the button. Pressing it starts them at level one on the start line, in a free place or in one an AI racer gives up (see "AI racers").
- **Come back.** A player who drops out and returns to the same server during the same race carries on where they were (level, toys, hearts). Leaving while carrying a present costs what a catch costs.
- **Who is here.** The standings list everyone in the server, racing or waiting, with friends marked 🤝, and the AI racers marked "AI". A short server name ("sleigh name", such as `HOLLY-42`) under the standings lets two people check they are in the same game.
- **Each race needs a new "ready".** After the results everybody is back at headquarters; the RACE AGAIN button on the results card is the same press.
- **The server log** gets one line whenever somebody joins or leaves or a race starts: numbers only, no names.

### Results

A race is won by beating Beacon: opening one of his presents in the safe zone. The finale is different from finishing an ordinary level, which shows the toy card and the level banner and nothing more.

1. Every screen says "BEACON IS BEATEN!" with the winner: "YOU WIN! You beat all 9 reindeer!" on the winner's own screen, the winner's name on the others. An AI racer that wins is named with "(AI)", as everywhere else.
2. The northern lights come out over the village: a few long, still ribbons of colour that fade in slowly.
3. A gold star with the word CHAMPION stands over the winner, person or AI racer, until everybody is back at headquarters.
4. The first three stand on the podium. Fireworks go up over the village: 12 rockets on most screens, 28 and bigger ones on the winner's own, never more than two a second. Confetti falls, a little for everybody and wave after wave for the winner.
5. The results card comes up: who won, the standings (up to six rows: place, name, levels done, toys), the race's time, and the player's own race (reindeer beaten, toys found and how many were new to their Toy Book, hearts lost, and one or two lines on what they did well). RACE AGAIN is the one big button on it. Nothing else of ours is on the screen with the card.
6. After 18 seconds everybody is back at headquarters, equal again.

Nothing in the finale flashes. With "Fewer effects" the northern lights do not fade in, they are simply there; there are three slow fireworks (six for the winner) and no confetti. The lines on what a player did well are counted on that player's own device from what the server told it during the race. They are for that player's eyes: nothing is sent back and nothing is saved.

A race that runs out of time has no winner and no finale: the results show how far everybody got.

**None of this has run on Roblox's servers yet.** Studio has one server. RELEASE-CHECKLIST.md lists the live checks.

## AI racers

When fewer than six people are in a race, AI racers take the places that are left, so a child who plays when no friend is online still has a race. The owner raced them in candidates 2 and 3 and approved them as competition. Candidate 4 changes how they look, not how they play. Every number is in `Config.luau` under "AI racers".

- **Who they are.** Five characters, each with its own name, outfit, colour and habits. **Jingle**, a cautious beginner, dressed as an elf (green): slow, takes the nearest present, likes hiding places, often misses a warning. **Frost**, a balanced competitor, a skater (blue). **Peppermint**, an unpredictable explorer, striped like a candy cane (pink), who wanders off to presents all over the territory. **Blizzard**, an aggressive risk-taker in a sledge racer's suit (red), who goes for red and gold and hardly stops. **Snowball**, skilled and strategic, in a puffer coat (purple): quick to react, remembers the short cuts and the toys. When fewer than five are needed, which ones turn up changes from race to race.
- **Always marked as AI.** The name tag over each figure has a second line, "AI racer"; the figure wears a white race bib that says "AI" on its chest and on its back, edged in its own colour; the standings show "AI Frost" in pale blue, with a dot in the colour of its outfit and of its name tag's edge; the results say "Frost (AI) wins!"; headquarters calls them "AI racers (computer players, marked AI)". They are not Roblox players: no account, no avatar, no profile, no chat, not in Roblox's player list, and nothing about them is counted anywhere on the platform.
- **The same rules.** To the rule engine an AI racer is an ordinary racer. It has three hearts, loses its present and a heart when caught, sits out ten seconds after the third catch, can open a present only after carrying it over the safe line and only inside the safe zone, gets one toy per present from the same chances (its first toy has Zoom or Dash, like everybody's), has the same sparks per present, and every step it takes is judged by the same movement checks. Beacon's light finds it, marks it and charges it as it would a person. `src/server/Rivals.luau` can do exactly what a person's device can: ask to take a present, ask to open it, ask to press a power button, and say where the racer walked. It walks at no more than the speed the rules allow that racer at that moment, times its `pace`, which is never above 1. It never writes to a racer's record, and nothing is advanced by a timer: an AI racer on level five walked out four times and carried four presents home past four reindeer.
- **Not perfect, on purpose.** Each takes a moment to react, sometimes does not notice a warning at all, dithers after grabbing, fumbles at the present, forgets the crawl-throughs and its toys some of the time, stops to look about, takes a while choosing at the way in, and admires each new toy. Each likes a present that is further out than the easy one, and becomes more careful on a level after its reindeer has caught it.
- **Three difficulties.** `Config.RIVAL_DIFFICULTY` is `"Gentle"` (the default), `"Normal"` or `"Tough"`. It changes how sharp they are and how much time they take over things, never their speed limit, hearts or toys. Gentle is the default because the game is for children and a first race should not be lost to a computer every time; a grown-up will find Gentle easy. Players cannot choose the difficulty: it is one word in the file, the same for every server.

- **Measured, in simulations** (Automated (simulation): whole races played by the rule engine with pretend players, no real characters; TESTING.md, section 2). Among themselves, with a person who never moves, the five AI racers took 24:33 and 26:10 over the nine levels on Gentle, 9:36 and 9:06 on Normal, and 3:53 and 4:38 on Tough. Against Gentle, the young pretend player (new in candidate 4: 80% of the pace the rules allow, slow to react, presses its toys' buttons) won two of three races and was second in the third with eight levels done. The steady and the quick pretend players won all three. The slow one (72% of the pace, no toy powers) won none: sixth, fourth and sixth, with one, four and two levels done when an AI racer finished. Alone, with no AI racers at all, the slow one did not finish nine levels inside the 50-minute limit and was caught 80 times. Three races each is few. Whether a real younger child is like the young pretend player or like the slow one is not known, and the owner has not approved the difficulty.

- **The longer wait that was tried and dropped** (twice the patience, a longest look of four minutes; measured the same way while tuning on 22 December, and its log is not among the final ones): the five AI racers among themselves took 36 to 38 minutes over the nine levels, and the slow pretend player still won none of its races. It was dropped because it lengthened every race and did not help the player it was meant for, who loses time by being caught, not by being overtaken.

- **Patience.** An AI racer that is ahead of the best person takes a longer look at each new toy. On Gentle (changed in candidate 4): half a minute to a minute for every level it is ahead, depending on the character, and it starts as soon as it is ahead at all. On Normal: 5 to 9 seconds for every level beyond the first. On Tough: none. Never more than two and a half minutes in all (`Config.RIVAL_REST_MAX_SECONDS`; it was one minute in candidate 3, and Gentle's patience was 12 to 24 seconds a level). It is a handicap on the AI racer; no person is made faster or given anything, and an AI racer that is level or behind plays as it always does. It never waits for somebody who leads.
- **Why Gentle is not gentler still.** A much longer wait was tried first for candidate 4 (twice the patience, and up to four minutes in all). It stretched a race to over half an hour and did not help the slowest pretend player, who is held back by being caught, not by the AI racers. So the moderate setting above was kept.
- **People always come first.**
  - Every race starts with six racers: the people who said ready, and AI racers for the rest. Six people means no AI racers. Before anybody is ready the AI racers already stand on the line, with the first place kept free.
  - A person who presses READY during a race joins straight away at level one. If a place is free they get it. If AI racers have them all, the one furthest behind makes way at once (of two that are level, one with empty hands). The present it was carrying goes back where it was, its toys leave the shelf and its figure is removed. Nothing it had passes to the person, and the race is not restarted for anybody.
  - A person who dropped out and comes back during the same race gets their own place, level, toys and hearts back, even if an AI racer moved in meanwhile.
  - A place that comes free during a race stays free for 20 seconds in case its owner returns. Then an AI racer joins there at level one, as a late arrival would.
  - When the last person leaves, the AI racers go too. They never keep a server or a race alive: a race in which no person moves for five minutes restarts as before, however busy the AI racers are.
- **What counts.** AI racers have no Toy Book, no trophies and no saved data, and nothing they do is counted for anybody. For a person, a race against AI racers counts as a race and winning it as a win (`Config.RIVAL_RACES_COUNT`; set it to false and only races that had another person in them count). When an AI racer wins, the results say so and nobody's wins change.
- **In the world.** Their figures are built from simple shapes like everything else. The server moves them; each device makes the movement smooth and animates it: standing, walking and running, a present held up in both mittens, a wind-up and a throw of the arm with sparkles when a toy is used, a leap with a spin at a new toy, a stumble and a shake of the head when caught, sitting out a time-out, big jumps for the winner on the podium and hops and claps for second and third. No AI racer has a red or a glowing nose. Players walk through them, as they do through each other. A figure arrives on a device whole or not at all.
- **Name tags** (people's and AI racers') are plates with the name on one line and, for an AI racer, "AI racer" on a second, edged in the racer's own colour. They are not drawn through walls. They are full size up to 40 studs, smaller with distance, fade from 110 studs and are gone beyond 150. They are kept out from under the top of the screen, where the level row is. When two would cover each other on a screen the further one moves up a row (three rows at most), or hides if there is no room. A device does this for itself; it changes nothing in the race.
- **One fix to how they walk.** An AI racer that opened a present just inside the safe line beside another territory's way in could stall there until its "stuck" recovery freed it. It now walks round by the ring road.
- **What they cost the server.** At most one of them works out a new route in any one update, and each at most every 1.2 seconds. TESTING.md has the measured time.
- **The switch.** `Config.RIVALS_ENABLED = false` gives the people-only game: a lone player gets a practice run.

The owner approved this difficulty for the first release after playing candidate 4 (23 December 2026). Whether Gentle is right for the youngest of the family's ages is still not known: no young child has played candidate 4. The three difficulty lines and the five lists of habits are there to be changed.

## The world

A round world. The **village** is in the middle: the big tree, Santa's Race Headquarters with the start grid and the podium, Santa's sleigh, and six workshops in a ring. No reindeer is hitched to the sleigh any more: Dasher and Prancer have levels of their own. The village is the safe zone, ringed by a glowing green line with SAFE ZONE signs. The AI racers' way from one territory to the next keeps to the ring road round the village and goes round the podium, whose back board is solid; the sparkle trail on a person's screen follows the same kind of way. Around the village, side by side all the way round, are the nine reindeer's territories. Each is a wedge that starts at the village edge, about 73 studs wide there, and gets wider as it goes out: 288 to 412 studs deep and about 282 to 373 wide at the far end.

**Narrower than the owner approved.** In candidate 3 seven territories shared the circle; now nine do. Each wedge's half-angle went from 180/7 degrees (about 25.7) to 20, so every territory is about a quarter narrower from side to side than the one the owner played (96 studs at the village edge then, 370 to 480 at the far end). The depths of the seven old territories are unchanged. Their plans are the same plans on narrower ground, with the presents laid out again and measured. Whether they still feel large enough is for the owner to judge.

| Level | Reindeer | Territory | Depth | What is there |
| --- | --- | --- | --- | --- |
| 1 | Comet | Sleepy Meadow | 288 | Open snow. A paddock fence with plenty of gates, a sheep pen, an orchard hedge, a far fence; a windmill, a haystack and a barn. Comet sleeps in the middle of the big field with the presents in a ring round her. |
| 2 | Cupid | Candy Cane Lane | 314 | A gingerbread village: streets, alleys and back gardens, a fountain and two candy towers. She naps in the village square. |
| 3 | Prancer | Jingle Fairground | 327 | **New in candidate 4.** A fence with turnstiles along the front, a midway between two hedges, the carousel square, fenced all round, where he naps, market stalls to dodge behind, and the big top's yard at the far end; a big top, a carousel and a giant present. |
| 4 | Donner | Thunder Ridge | 340 | A mountain path that zig-zags between rock walls. The walls have no wide gaps: a reindeer goes round each one, a player squeezes through the cracks. Two peaks and a watchtower. He sleeps on the middle ledge. |
| 5 | Vixen | Mischief Woods | 360 | Thickets with hollow logs to crawl through, hiding places, two great trees, a tree house and a secret glade in the far corner. She dozes in the big clearing. |
| 6 | Dasher | Glimmer Hollow | 374 | A cave (Nova's in candidate 3). Three mouths, a first cavern, and behind it three chambers with cracks between them; crystal spires and a geode. He sleeps in the middle chamber, whose only wide door is at the back. |
| 7 | Blitzen | Lightning Lake | 386 | A frozen lake cut by channels of open water, with bridges for everybody and stepping stones for players; igloos, two lighthouses, a far island behind a moat. He sleeps on the ice between the first two channels. |
| 8 | Dancer | Spotlight Stage | 398 | The front curtain, the main stage with its two wings, the back curtain, and behind it dressing rooms and prop stores; giant presents and a bandstand. She rests centre stage. (Called Starlight Stage until candidate 4.) |
| 9 | Beacon | Starlight Summit | 412 | **New in candidate 4. The final boss.** A foothill ridge, a crevasse crossed by two ice bridges (and a row of ice pillars for players only), a lower slope with standing stones, his plateau between two crags, a second crevasse behind it, and the star field at the very top; ice caves to hide in, five crystal spires, the North Star spire at the top, and still ribbons of northern lights overhead. |

- **No gates, no loading.** You walk from the start line through an archway with the reindeer's name and number. During a race only *your* next reindeer's name floats above its archway, and a tall, still column of light stands at that way in.
- **Ways through.** Walls have wide openings that everybody (and the reindeer) can use, and narrow crawl-throughs marked with a green lamp that only players fit through: a shortcut the reindeer has to go round.
- **Hiding places.** Step into one while the reindeer is not close and has not seen you go in, and it loses you: it looks about, then walks home. Stay too long and it sniffs you out (Dasher almost at once). On Beacon's level a hiding place does not hide a racer who carries the Star Mark.
- **Ground.** Deep snow slows you; smooth ice speeds you up.
- **Sledge runs.** Two strips of polished ice in every territory, with nothing standing on them. Anybody on one runs 22% faster, with or without a present. They are a quicker way across, not always the shortest.
- **Landmarks.** Three or four big things per territory that can be seen from far off (a windmill, a watchtower, a tree house, a lighthouse, a big top...), so that "the present behind the igloo" means something. The summit has six: the North Star and five crystal spires, which also cast shadow from Beacon's light.
- **Getting home.** You are safe the moment you are inside the village circle, anywhere along its edge. Nobody is teleported there.
- **Caught.** You pop back to the edge of the village right beside that territory, ready to try again. The ten-second time-out after the third catch is sat out there too.
- **Workshops** are trophy rooms. Each racer has one for the race, in their colour, with their name on it and a shelf that fills with the toys they have found. Nobody has to go there.
- **Size.** Everything is built by code from simple shapes. Loose scenery in each territory was cut by about a fifth in candidate 4. With two more territories and the rebuilt headquarters the world is still bigger than candidate 3's for a device to hold (the figures are below). The world is streamed: a device holds what is within about 288 studs of its player (never less than 96), and Roblox pauses a player briefly rather than let them walk into a part of the world that has not arrived. Characters are always sent everywhere; each reindeer arrives whole or not at all. See TESTING.md for what was measured.

**Measured** (Automated, in Studio on one PC; TESTING.md, sections 1 and 4). The nine territories add up to 632,485 square studs of racing ground, a little less than candidate 3's seven (643,076). The smallest is Comet's meadow, 49,425, and the largest Beacon's summit, 89,300. The world reaches 512 studs from the tree (498 in candidate 3). It has 14,194 parts (12,297 in candidate 3), 529 lights and 222 particle emitters, none of them always on. How a real phone copes with that has not been measured.

## Presents

Every present belongs to the reindeer and is guarded by it. The owner approved the number of presents and how they are placed in candidate 3; candidate 4 keeps the same rules and lays the presents out again for the narrower ground and the two new territories.

- Every territory has 40 places a present can be (16 green, 14 red, 10 gold): 360 places in all. 20 are out at a time in each (9 green, 7 red, 4 gold). Which twenty changes every race and from server to server.
- **Nothing near the way in.** No present is nearer than 70 studs' walk from the safe line. To take any present a racer walks into the territory to where the reindeer sleeps.
- **Green**: in a ring round the sleeping reindeer and in its line of sight. Approachable, not effortless: it wakes, and it is close.
- **Red**: beyond the reindeer, further into the territory. The run home is long and goes past it.
- **Gold**: right beside the sleeping reindeer, or deep in the territory, well beyond the bed.
- Red and gold presents are luckier, and a golden one never holds a Common toy (the table under "Magic toys"), so risk is rewarded, but any present completes the level.
- **No present is out of reach.** The places a pretend player with no toys cannot bring home are tried again by pretend players who have toys and use them, and the map check fails if one stays out of reach even then.
- **Most presents come home without toys.** Every green present on every level, Beacon's included, must come home for a pretend player with no toys, or the map check fails. On the eight levels before the boss the check allows no more than one in twenty red and gold places to be out of reach without toys (candidate 3 allowed 8 of its 168). Beacon's red and gold presents are meant for racers with toys: the check counts them by themselves, and every one of them must come home for a pretend player who has toys and uses them.
- **The long ways home are chases, not walks.** The same check measures every run home: how much of it the reindeer is after the runner, how many charges or leaps it begins, the longest stretch of plain running, and what the runner passes that is worth a decision (hiding places, crawl-throughs the reindeer cannot follow through, sledge runs). The figures are in TESTING.md.
- When a present is opened, a new one of the same colour appears somewhere else a few seconds later. A present that is dropped (catch, leaving) goes back where it was.
- **Measured, place by place.** `python tools/studio_test.py map` has pretend players with no toys take every one of the 360 places six times and run home, and prints for each level and colour how often they got home, how long they were on the run, how far it was, and how near the reindeer came. A place nobody got home from gets twelve more goes with different luck before it is called impossible. The check fails if the reindeer stays more than 32 studs away at any place (no chase), if a green present anywhere cannot be brought home at all, if any place stays out of reach even with toys, or if more than one in twenty red and gold places on the eight levels before the boss is out of reach without toys. The places were laid out with `tools/place_presents.py`; after measuring, its `--move` moves only the bad places and leaves every place that measured well where it is. Each territory keeps a list of its measured bad spots (`avoid` in `Regions.luau`). The current table is in TESTING.md.

**Measured** (Automated (simulation), the `map` check; TESTING.md, section 1). The nearest present is 82 studs' walk from the way in on Comet's level, 97 on Blitzen's, 103 on Cupid's, 111 on Dancer's, and 144 to 185 on the other five (185 on Beacon's). In the real `slice` session the nearest present on Comet's level was 74 studs from the safe line. Red and gold places that no pretend player brought home without toys in eighteen goes: one on Vixen's level (a gold one), two on Dasher's (a red and a gold), three on Blitzen's (two red and a gold), and none on Comet's, Cupid's, Prancer's, Donner's or Dancer's. That is six of 192, where the check allows nine, and all six come home with toys. On Beacon's level it is eleven of his 24 red and gold places (five red, six gold), counted by themselves; each comes home with at least one of the three bags of toys the check tries.

**Red presents are harder than in candidate 3 on two levels.** On Dasher's and Blitzen's levels, where the reindeer now charges more often, a pretend player with no toys brings a red present home about half as often as in the candidate the owner approved: 33 of 84 goes on Dasher's level, where the cave had 65, and 24 of 84 on Blitzen's, where it was 59. Gold is about the same (29 of 60 from 35, and 25 from 21). Green is a little easier (63 of 96 from 54, and 74 from 65). Whether the red ones are still fair is for the owner to judge.

## Magic toys

30 toys; the list in `Config.TOYS` can grow to 60 or more without other changes (a toy without its own model borrows another's).

| Rarity | Chance (green present) | Red | Gold | Toys |
| --- | --- | --- | --- | --- |
| Common | 55% | 40% | **never** | 12 |
| Rare | 28% | 34% | 50% | 9 |
| Epic | 12% | 18% | 33% | 5 |
| Legendary | 4% | 6% | 13% | 3 |
| Mythic | 1% | 2% | 4% | 1 (Santa's Magic Sack) |

- **The risk buys something.** A golden present never holds a Common toy, and every second one holds an Epic toy or better (green: about one in six; red: one in four). Developer decision in candidate 3, after the owner asked that the hardest presents be worth their risk; before it a golden present was Common 22 times in 100. On the last level a toy can no longer help in that race, so there the green presents are the sensible ones and gold is for the Toy Book.
- **The first toy of every race has a button power.** Whatever the luck, a racer's first present of a race holds a toy that gives Zoom or Dash, of the rarity that was rolled (Common, Rare or Epic; a Legendary or Mythic roll gives the Epic one). It is the same for everybody, people and AI racers, so nobody gains on anybody; it means every player has a button to press from level two on, and learns what toys are for.
- **Fewer repeats.** Within a rarity, a toy you have not found during this visit always comes before one you have. After you have found them all, any may come.
- **A repeat is still worth having.** Finding the same power again makes it stronger (up to its top level). A toy that cannot make anything stronger gives back a heart instead.
- **Opening** bursts with sparkles where the racer stands, with a jingle that grows with the rarity, and shows a card: the toy turning, its name, how rare it is, a pill that says PRESS Q (or TAP on a touch screen) for a button power or AUTO for one that works by itself, one line on what it does, and its numbers.
- **Try it now.** After the first toy the game points at the new button ("5/5: try your magic") and a TRY IT bubble sits on the button itself, saying which key to press or to tap, until it has been pressed once.
- The Toy Book lists all 30 with the powers they give. It is a collection only.

### Powers

A toy gives one or more powers. Powers last for the current race only: every race starts everybody equal with none. **No power can touch another player**: they change your own running or your own level's reindeer, nothing else.

| Power | How | What it does (level 1 → top) | What you see |
| --- | --- | --- | --- |
| ⚡ Zoom | button | Faster by 5 → 7 for 2 → 2.8 s; rests 18 → 14 s | Gold streak at your heels, a wider view |
| 💨 Dash | button | A burst forward for about a third of a second; rests 14 → 10 s | The leap itself, a gold streak |
| 🎭 Decoy | button | Drops a decoy the reindeer chases instead of you for 2.5 → 4 s; rests 40 → 28 s. Only while you are being chased | A jack-in-the-box marked DECOY where you stood |
| ❄ Snow Flurry | button | Slows your level's reindeer to half speed or less for 2.5 → 3.5 s; rests 36 → 26 s | Snow swirling round the reindeer |
| 🎵 Lullaby | button | **Mythic only.** Sings the reindeer chasing you back to sleep for 3.5 s; rests 50 s. Only while you carry a present and it is awake and after you | The reindeer lies down: "Zzz... (lullaby)" |
| 🛡 Lucky Shield | by itself | Blocks one catch, using one magic spark; comes back when you open a present. One charge at most | A bubble round you that bursts; the reindeer stands dizzy |
| 👟 Swift | by itself | A little faster while carrying: +0.25 → +1.0 | A streak at your heels, the AUTO chip |
| 🤫 Head Start | by itself | The reindeer takes longer to wake, up to +0.95 s | A bar that counts the head start down |
| 🛷 Trail Boots | by itself | Faster whenever you are not carrying a present: +2 → +6 | A streak at your heels, the AUTO chip |
| ✨ Extra Spark | by itself | **Legendary.** One more magic spark per present | Three sparks instead of two |
| ❤ Warm Heart | at once | Gives back a lost heart | The heart comes back |

- **Button powers** are big buttons on the card at the bottom of the screen, with the hearts. Each has a big picture of the power, its name, and the key that works it on a separate key cap in a capital letter (Q, R, F, C, V in the order they were found; 1 to 5 work too; on a touch screen there are no key caps and you tap). A strip along the bottom of the button says, in words and in looks, which of four states it is in: **READY** (bright, a green READY); **ON!** (a thick gold rim while the power lasts); **resting** (dimmed, a bar that fills up and the seconds beside it, never drawn over the key cap); or **the reason it cannot be used now** (grey: NO SPARKS, IT IS ASLEEP, CHASE ONLY). Pressing gives feedback at once on the button. The server still decides whether anything happens: the reason shown is the screen's reading of what the server has told it, so that a player can see why before pressing. Rebuilt in candidate 4, after the owner asked for active toy powers to be easier to use.
- **Automatic powers** sit on their own strip above the card, marked AUTO, one chip each, worded as what the power is doing right now. The chips are bigger than in candidate 3. Tapping a chip says what it is. They need no pressing, and the strip says so. The owner approved the automatic toy effects in candidate 3; they work as they did.
- **Sparks** are tokens beside the hearts, one for every button press that is left for this present. They are on the screen exactly while a present is carried, and empty one by one as they are used.
- **Against Beacon.** A Decoy draws his light and his charge. A Lullaby puts the light out. A Snow Flurry slows the sweep and the charge. Zoom and Dash get you out of the lane. The Lucky Shield blocks a catch as usual. All of it lasts less than half as long on him as on the early reindeer (see below).
- `python tools/studio_test.py powers` uses every power in a real session and measures what happens to the character and the reindeer; the numbers are in TESTING.md. One honest note from that: a single Swift toy adds 2% to a carrier's speed, which nobody can see in the running itself. The streak and the chip show that it is there; the difference it makes is small by design (see the next section).

### Keeping rare toys from deciding the race

With the v0.6 powers a lucky bag made every level automatic. v1.0 bounds what toys can add up to:

- **Magic sparks.** While you carry a present you may press power buttons twice (three times with Santa's Sleigh Bell). Sparks come back with the next present. Buttons pressed with nothing in hand are free, except that a Zoom or Dash pressed just before a grab and still running counts as a press for that present. More toys give more *choice* of what to press, not more presses.
- **The Lucky Shield** holds one charge and uses a spark when it blocks, so it competes with your buttons instead of adding to them.
- **Later reindeer shake magic off sooner.** Decoy, Snow Flurry, Lullaby and the dizziness after a shield last 90% as long on Vixen, 55% on Dasher, and 45% on Blitzen, on Dancer and on Beacon. Shortened in candidate 4 for the levels after Vixen's (the cave was 80%, Blitzen 65%, Dancer 55%).
- **Two presses do not cover a run home.** On Dasher's and Blitzen's levels a charge now comes round about every four and a half seconds (it was 6 and 6.8), each with a longer warning. A racer with toys still has only two presses for the whole run, so most charges have to be dodged on foot. A racer with no toys has more dodges to make, and each is easier to see coming.
- **Speed cap.** All Swift toys together add at most 1.0 to a carrier's 12.
- **The Mythic toy** gives one thing nothing else gives: Lullaby.

The balance tables are in TESTING.md. The rule they are held to: with no toy powers every level can still be finished, and no bag of toys may make the late levels automatic. In candidate 3 a typical handful of toys brought a pretend runner home with 38 or 39 presents in 40 on the cave level and on Blitzen's, which was nearer to automatic than was meant. Candidate 4's answer is the two bullets above: shorter magic, and charges that come more often. (One spark instead of two on those levels was tried as well; it was measured, made no difference, and was dropped.) A pretend runner uses its buttons perfectly and a child will not, so the tables say more about the limits than about a real race.

**Measured** (Automated (simulation): one go at each of a level's 40 places, a noisy measure; TESTING.md, section 2). With no toys a beginner and a practised pretend runner bring home 39 and 40 of Comet's 40 presents, 9 and 12 of Vixen's, 25 and 20 of Dasher's, 25 and 21 of Blitzen's, 12 and 8 of Dancer's and 21 and 22 of Beacon's. With a typical handful of toys (Zoom 1, Dash 1, Decoy 1, Swift 2): 38 to 40 on each of the first four levels, 21 and 28 on Vixen's, 31 and 34 on Dasher's, 39 and 31 on Blitzen's, 20 and 15 on Dancer's, 32 and 32 on Beacon's. With the luckiest bag: 38 and 39 on Dasher's, 35 and 34 on Blitzen's, 21 and 24 on Dancer's, 35 and 34 on Beacon's. So Vixen, Dancer and Beacon are not automatic with any bag. **Dasher's and Blitzen's levels are still close to it in some cells.** With the typical handful the cave level came down (from 39 and 38 in candidate 3), Blitzen's came down for one pretend runner and not for the other (from 38 and 34), and the luckiest bag brings home about what it did (40 and 39 on the cave level, 35 and 37 on Blitzen's, in candidate 3). The question stays open for the owner's playtest.

## The reindeer

A player carrying a present runs at 12. The eight ordinary reindeer chase at 10 (Comet) to 12 (Dancer), Beacon at 11.6, and all of them gallop faster than that to catch up when they are more than 20 studs behind. **No reindeer chases faster than a racer carrying a present.** What makes later levels harder is behaviour, not speed.

- **All of them** find their way round walls and scenery, never enter the village, and go for the nearest carrier (never a player without a present).
- **1. Comet** runs straight at you and yawns before starting. Level one is for learning.
- **2. Cupid** hops: she stops, a ring appears on the ground, and she pounces into it. Leave the ring.
- **3. Prancer** (new as a level in candidate 4). "Hop, hop, hop! He never stops prancing." Quick little pounces one after another: a shorter pounce than Cupid's into a smaller ring, announced for about a second, with a short rest between and the next one a few seconds later. In the carousel square the side gates matter, because he does not stay still for long.
- **4. Donner** stomps, then charges down a glowing lane. Step aside.
- **5. Vixen** runs to where you are going, not where you are, and pounces.
- **6. Dasher** (in the cave that was Nova's, with that level's behaviour). He notices you from far away, has a long, fast dash, and sniffs out a hiding player after two and a half seconds.
- **7. Blitzen** charges twice in a row.
- **8. Dancer** weaves as she chases and both pounces and charges.
- **9. Beacon** hunts with light. See below.

Every special move is announced: the reindeer stops for about a second, the ground shows exactly where it will land or run, the screen shows a big warning ("STOMP! Leave the red lane!"), and there is a sound. After a miss the reindeer stands dizzy for a moment. While a reindeer is after a player, a chase warning is on that player's screen with an arrow that points towards the reindeer (in candidate 3 the label was in the world and often hidden behind the carried present).

**Changed in candidate 4.** Dasher, Blitzen and Dancer have new numbers. Some are easier than in candidate 3 (longer warnings, a shorter range, a slower dash) and some are harder (how often a charge comes). The aim: in candidate 3 a racer with toys could cover a whole run home on these levels with two button presses. Now a charge comes round so often that two presses do not, and most charges are dodged on foot; and because each is announced for longer, a racer with no toys has more dodges to make, and easier ones.

| Reindeer | | Candidate 3 | Candidate 4 |
| --- | --- | --- | --- |
| Dasher (the cave; Nova's numbers in candidate 3) | begins a dash within | 26 studs | 20 studs |
| | warning before the dash | 0.9 seconds | 1.1 seconds |
| | speed of the dash | 38 | 36 |
| | rest after a dash | 1.7 seconds | 1.4 seconds |
| | before the next special move | 6.0 seconds | 4.5 seconds |
| | gallop when catching up | 18 | 16 |
| Blitzen | warning before the first charge | 1.0 second | 1.15 seconds |
| | warning before the second charge | 0.95 seconds | 1.1 seconds |
| | rest after a charge | 1.7 seconds | 1.4 seconds |
| | before the next pair of charges | 6.8 seconds | 4.5 seconds |
| Dancer | before the next charge or pounce | 5.4 seconds | 6.2 seconds |

Not changed: every chasing speed; how long a dash or charge lasts; Blitzen's range (20 studs), charge speed (35), gallop (19) and the one second between his two charges; Dancer's warnings, ranges and speeds; and everything about Comet, Cupid, Donner and Vixen, except that their territories are narrower. Toy magic is shorter on Dasher, Blitzen and Dancer (see "Keeping rare toys from deciding the race").

**Kept exciting, not frightening.** Friendly faces, "Zzz" when asleep, "phew" when they give up. Being caught is a gentle pop back to the village edge. Beacon is bigger than the others, but nothing about him flashes or jumps out.

**Every level can be done with no toy powers at all.** The measurements use pretend players with no powers, a slow reaction and a pause after grabbing. Every green present on every level, Beacon's included, must come home for them, or the map check fails. Red and gold presents are harder everywhere, and Beacon's are meant for racers with toys. Any present completes a level, so no level needs a red or a gold one. Whether the levels feel right for the family's ages is a playtest question, and the owner has not approved the difficulty.

**Measured** (Automated (simulation), the `map` check: pretend players with no toys, six goes at each place; TESTING.md, section 1). Goes that got home:

| Level | Green, of 96 | Red, of 84 | Gold, of 60 |
| --- | --- | --- | --- |
| 1 Comet | 95 | 83 | 59 |
| 2 Cupid | 90 | 75 | 52 |
| 3 Prancer | 75 | 65 | 55 |
| 4 Donner | 81 | 65 | 47 |
| 5 Vixen | 57 | 48 | 25 |
| 6 Dasher | 63 | 33 | 29 |
| 7 Blitzen | 74 | 24 | 25 |
| 8 Dancer | 48 | 29 | 20 |
| 9 Beacon | 70 | 24 | 13 |

Every green place on every level came home at least once in its first six goes. Beacon is the hardest level for gold presents and level with Blitzen for red ones; for green ones Dancer, Vixen and Dasher are harder than he is. Dancer's green figure was 55 in the run before five presents were moved on two other levels, so read it as about half.

### Beacon, the final boss

Beacon is this game's own character (PUBLISHING.md, "Names and characters"). He is frost-white and bigger than the others, with a midnight-blue cape trimmed in gold, a gold star on his brow and antlers that glow like the northern lights. His nose is dark, like any reindeer's. The owner approved his name, "Beacon - The Legendary Ninth Reindeer". His level is the ninth and last, and finishing it wins the race.

He chases at 11.6, a little slower than a carrier runs, like the rule for every reindeer. He leans a little towards your way home, as Vixen does. He is dangerous for his three abilities. All three are decided on the server; a device only draws them.

- **Starlight Search.** Four and a half seconds into a chase, and again about six seconds after each sweep (not when he is within 9 studs), his antlers brighten for about a second (0.9): that is the warning. Then a beam of light sweeps slowly across an arc of about 75 degrees, taking 1.8 seconds, while he keeps coming. A patch of light on the ground shows exactly where the beam is. The beam is about 25 degrees wide and reaches 90 studs. A racer carrying one of his presents who is in the beam, in the open, with nothing solid between them and him, and not in a hiding place, is seen. Rock walls, landmarks, crystal spires, boulders and big scenery cast shadow. Fences, crevasses and open water do not. When he has lost everybody he stands still and sweeps a wider arc (about 160 degrees) instead of looking left and right.
- **Star Mark.** Whoever the light finds glows for eight seconds: a steady gold star over them, on every device. Being found costs no heart and no present. While the mark lasts, hiding places do not hide them, and he may charge them. The mark goes when the present is safe or lost.
- **Northern Lights Charge.** Only at a marked racer, from up to 64 studs away. It is announced with a lane of light for about a second (1.15). It is aimed at where they stood when it began, not at where they are going. It carries on well past that spot (32 studs; an ordinary charge stops 6 studs past), and it crosses crevasses. Rock, landmarks and the borders stop it. Stepping out of the lane dodges it.

So the way home from his plateau is from shadow to shadow, and the ice bridges are where there is no shadow. The summit was drawn for that: standing stones on the lower slope, crags either side of the plateau, five crystal spires, eight hiding places (ice caves), and rows of ice pillars across the crevasses that only a player can use.

- **Counters.** A Decoy draws the light and the charge. A Lullaby puts the light out. A Snow Flurry slows the sweep and the charge. Zoom and Dash get you out of the lane. The Lucky Shield blocks a catch as usual. Toy magic lasts 45% as long on him, as on Blitzen and Dancer.
- **No toy is needed for a green present.** Shadow is the answer to the light, and a step out of the lane is the answer to the charge. The map check holds his green presents to the same rule as every other level's: they must come home for a pretend player with no toys. His red and gold presents are meant for racers with toys; the check counts them by themselves, and each must come home for a pretend player who has toys and uses them.
- **Which of his presents are fairest.** The green ones, beside his bed, are meant to be the fairest, and the far ones, red and gold, the hardest. The developer measured it the other way round at first: the red presents came home more often than the green. The first search of a chase was then moved (it comes four and a half seconds into a chase now; it was three), and the level was measured again. After the first full regression three of his green places that still measured badly were moved (one came home in none of eighteen goes, two in 2 of 18). The final measure, with no toys: green 70 of 96 goes, red 24 of 84, gold 13 of 60. So the order is now as intended.
- **Nothing flashes.** The sweep is slow and the star is steady. With "Fewer effects" the patch of light is drawn flat with no glow and the spot light on his brow stays off; what is in the light is the same.
- **Beating him** is how a race is won, and it has its own finale (see "Results").

His numbers are provisional developer choices like every other: the `beam` and `charge` lines of his entry in `Config.LEVELS`. He has one charge, not two. Nobody has played against him. What is known comes from rule tests (the sweep is announced and slow, the mark costs nothing, stepping out of the lane dodges the charge, rock and hiding places block the light, a decoy draws it, a Lullaby puts it out) and from one automated real session (`boss`). In its first part a client stands in his light, is marked and charged; for that part only the session slows him, so that his light finds a player who stands still before he does. Then, at his real speed, the client tries to bring one of his presents home. When it does, the session checks the finale: every screen is told that Beacon is beaten, the northern lights are out over the village, and the champion's star is over the winner.

**Measured** (TESTING.md, sections 1 and 2). In the `map` check (Automated (simulation)), pretend players with no toys bring his green presents home in 70 of 96 goes, his red in 24 of 84 and his gold in 13 of 60. Eleven of his 24 red and gold places came home in none of eighteen goes without toys. Each of the eleven came home with at least one of the three bags of toys the check tries, and one red place only with the Mythic toy. In the difficulty tables, with a typical handful of toys, both pretend runners bring home 32 of his 40 presents; with the luckiest bag 35 and 34. In the real `boss` session (Automated, one client; 18 passed, 0 failed) the light found a player standing in the open, the mark cost nothing, the charge cost a heart, one green present came home at the first try with no toys, and the finale showed on that player's screen.

## Lives, time-out and fair play

- Three hearts. A catch costs the carried present and one heart. The third catch is a 10-second sit-out at the village edge, then three hearts again; level, toys and powers are kept.
- Counted as a catch, so nobody can dodge a penalty: resetting or dying while carrying, leaving the territory any way except into the village, moving faster than your legs allow while carrying, leaving the game while carrying. Standing on top of scenery is no escape: the reindeer reaches you there.
- Moving impossibly with nothing in hand costs nothing: you are put back where you were a moment ago ("Whoa, too fast!").
- **A safe present.** Once a present has been carried over the safe line the reindeer cannot take it. It can be opened only inside the safe zone: step back out with it and the button says "BACK OVER THE GREEN LINE". Resetting your character with a safe present keeps it and brings you back where you were.
- A race that had opponents counts as a race (and a win) for whoever finishes it, even if everyone else has left by then. AI racers are opponents (`Config.RIVAL_RACES_COUNT`). A run that was solo from start to finish, which only happens with the AI racers switched off, is practice.
- The server decides everything. A player's device sends only two kinds of thing: Roblox's built-in prompt press for taking a present, and one short word on the `Press` remote ("I pressed this power button", "open my present", "I am ready"). The server checks distance, ownership, whether the present was really carried to safety, whether you have that power, whether it has rested and whether you have a spark, every time. Beacon's light, his mark and his charge are worked out on the server too. SECURITY.md has the full review.
- A race ends after 50 minutes with "Time's up!" and no winner (only finishing level nine wins). It was 25 minutes with seven levels. A race nobody is playing restarts after five minutes.

**Measured** (TESTING.md, section 2). In simulations a pretend person alone finishes the nine levels in 3:57 (quick), 6:21 (steady) or 8:27 (young). A race that a person wins against AI racers took 3:47 to 9:33. A race that an AI racer wins took 19 to 26 minutes on Gentle when the person was far behind (and 7:29 in the one race the young pretend player lost: a Gentle AI racer waits only while it is ahead of every person), 7 to 11 and a half minutes on Normal, and 4 to 5 on Tough. In real sessions a two-player race took 4:08, and a Gentle race with one person took 15:25 with the test's shorter waits. So 50 minutes is about twice the longest race that anybody won. The one run that reached the limit is the slow pretend person alone, who was caught 80 times and had not finished. Whether 20 to 25 minutes is a good length for a race that a child loses to a Gentle AI racer is for the owner to judge.

## Screen and controls

Made for children who do not read much yet. The screen was rebuilt in candidate 4 on one visual kit, so that every button and card is made the same way: one typeface for titles and one for text, the same colours everywhere (green for safe and go, gold for magic and prizes, red for danger, blue for information), the same rounded cards, and every key on a key cap in a capital letter. On a touch screen there are no key caps and the word is "Tap".

- **At headquarters**: one big READY TO RACE button with a line under it that says what will happen, and four small buttons: Play With Friends, Toy Book, Controls, Settings. A first-time player gets a short welcome card that closes with one tap; it never holds a race up, because no race starts for them until they press the button.
- **The three big buttons** are the same shape and size: READY TO RACE (Enter), OPEN PRESENT (E) and RACE AGAIN (Enter).
- **What to do next** is one short line at the bottom ("Follow the arrow to COMET!", "Sneak up and GRAB a present!", "RUN back over the green line!", "SAFE! Open your present!") with an arrow beside it that turns to point the way. During a player's first present it also counts the steps, 1/5 to 5/5; the fifth is trying the first toy's power.
- **In the world**: a bouncing arrow over the goal ("THIS WAY!", "GRAB!", "SAFE HERE!", "BACK HERE!") and a trail of sparkles along the ground leading to it. From candidate 4 the trail and the arrow follow a way that can be walked, round walls and round the podium, which the server works out and sends (the player attribute `RRPath`: up to twelve corner points). A tall, still column of light stands at the way into the player's next territory.
- **From one level to the next**: after the toy card, a banner at the top says "LEVEL 3 COMPLETE!" and then "NEXT: LEVEL 4 - DONNER" with the name of the place and the reindeer's signature move ("Charge: step out of the lane"). Before the last level it says "FINAL BOSS: LEVEL 9 - BEACON". Play does not stop for it. The owner asked for clearer transitions between levels after candidate 3.
- **OPEN PRESENT** is a big gold button at the bottom centre, there only while the player holds a safe present inside the safe zone. E on a keyboard, a tap on a touch screen.
- **Hearts, sparks and the magic buttons** are on one card at the bottom centre (on a phone, beside the right thumb), with the AUTO strip above it. The buttons and their four states are described under "Powers". A gain is written out: "+1 heart", "+1 spark".
- **Warnings** appear large at the top centre, under the level banner. The level banner, the row of level numbers and the warnings sit on solid backings, so name tags in the world never show through them. A chase warning has an arrow towards the reindeer.
- **A time-out** dims the whole screen, edge to edge.
- **The results card** is described under "Results". Nothing else of ours is on the screen with it.
- **Toy Book**: all 30 toys with their powers, and twelve trophies. A collection only.
- **Settings**: Music, Sounds, Fewer effects. For this visit, on this device; they change nothing about the race. Fewer effects (less snow and sparkle, no confetti, flashing or spinning, no shadows or bloom, no wider view on Zoom, a flat patch for Beacon's light, the northern lights without the fade) switches itself on when the frame rate stays under 22 for twenty seconds.
- Nothing of ours is on the left (Roblox's chat and thumbstick) or the bottom right (jump button).
- Taking a present is Roblox's own prompt (E on a keyboard, tap on a touch screen, X on a gamepad).

Fixed from the list of screen defects seen in candidate 3: RACE AGAIN sat over the toy strip; the AUTO strip was very small; the time-out dimming stopped short of the screen's edges; name tags ran through the level row; rest-time numbers were drawn over key letters; the chase label was hidden behind the carried present; one hint said "press q"; a stray "+1" appeared with nothing after it; the headquarters sign was hidden behind the countdown panel. Also fixed: the words SAFE ZONE painted on the ground at each way in were drawn sideways in candidate 3. Whether the new screen is clear to a child, and how it looks on a real phone, nobody has seen yet: the screen checks are automated runs in Studio and in Studio's Device Simulator.

## Trophies and the Toy Book

Cosmetic only. Twelve trophies (`Config.TROPHIES`), each "a number the server counted reached a value": first present, 50 presents, a gold present, 25 escapes, all nine reindeer, finishing without being caught, staying to the end of a race, a win, ten wins, ten different toys, a Mythic toy, every toy. The server awards them; a device cannot claim one. They give no speed, hearts, powers or toys, and a test fails if a trophy is ever given any field other than a picture, a name, a sentence and a target.

Saving these between visits is written and switched off (`SAVE_LIFETIME_STATS = false`). With saving off they last for the visit.

## Not built

- Uploaded art or recorded music. Sounds are jingles made from Roblox's built-in effects and the music is a music box of old tunes played on one of them.
- Proper game-controller support. A game controller has basic buttons (X opens a present, Y is READY TO RACE, L1 and R1 are the first two powers), but the screen does not show them and nobody has tried them with a controller.
- A difficulty choice for players or for private servers. Considered for candidate 4 and left out (see "What changed in release candidate 4").
- Roblox badges (they are created on the Creator Hub by the owner; the trophies are inside the game).
- Anything to buy.

## Milestones

RR01–RR03 (playable race, seven levels, art and animation), family-playtest readiness, v0.6, and v1.0 release candidates 1, 2 and 3 are done. The owner played candidates 1, 2 and 3 in Studio, and approved the core game in candidate 3. **v1.0 release candidate 4** (23 December 2026) is this document: all nine reindeer as levels, Beacon as the final boss with a finale, a rebuilt screen, a better-looking headquarters and AI racers. The owner played it in Studio on 23 December 2026 and approved it for the 1.0 release; a feature freeze is in effect. It has not run on Roblox's servers or on a real phone. Publishing, payments, account settings and merging are the owner's (RELEASE-CHECKLIST.md, PUBLISHING.md).

Rollback points: tag `v1.0.0-rc3` (the candidate the owner played last: seven levels, Nova in the cave, the old screen), tag `v1.0.0-rc2` (presents all over the territory, opening at your own toy chest, a menu instead of headquarters), tag `v1.0.0-rc1` (smaller territories, no AI racers), and tags `v0.5-alpha` and `v0.6` (private testing only: do not make those public).
