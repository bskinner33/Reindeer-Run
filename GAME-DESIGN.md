# Reindeer Run — game design v1.0

## Approved rules
Competitive multiplayer race. First to complete all seven levels wins: Comet, Cupid, Donner, Vixen, Nova, Blitzen, Dancer. (The designers' fifth reindeer was Rudolph. For the public game the name and look are original, because Rudolph is a protected character: see PUBLISHING.md, "Names and characters". Her place in the race and her behaviour are unchanged.) Reindeer are recognizable regular four-legged animals, sleeping beside presents. Picking up a present wakes the reindeer, which chases the carrier. Escape beyond its reach and open the present to reveal a magical toy. One successful present escape per level unlocks the next reindeer. No stealing from players or their bases. Getting caught costs the carried present and one of three lives; after the third catch, sit out for ten seconds then return to play. Players and Comet begin relatively slow, with Comet slower. Common, rare, epic and other toy rarities grant magical powers. Equal starting abilities every race. Dasher and Prancer are friendly village reindeer. No monetization, no paid loot boxes, no permanent competitive advantages.

**One approved rule changed in release candidate 3, at the owner's request.** The original rule was "return to your own base and open the present". Now a present is opened where the racer stands, as soon as they are safe. Everything else above is as first approved.

Everything below is a developer choice made to turn those rules into a game. All numbers are provisional and live in `src/shared/Config.luau`.

Automated tests check that the rules hold. They do not check that the game is fun.

## What changed in release candidate 3

The owner played release candidate 2. Racing the AI racers was fun and stays. Everything else below is a redesign in answer to that review.

| What the owner found | Decision |
| --- | --- |
| Territories still too small; presents near the way in could be taken without meeting the reindeer | Territories have about 1.8 times the ground of candidate 2 (288 to 398 studs deep; the village is wider too, 100 studs). **Every present is in the reindeer's danger zone**: beside it, round it, or beyond it. None is nearer than 70 studs' walk from the safe line. The map check measures, for every place a present can be, the run home, the seconds on the run, and how close the reindeer gets to somebody who simply runs; it fails if a present can be taken with no chase, or if a green present cannot be brought home without toys. See "Presents". |
| Not enough presents | 40 places in every territory (16 green, 14 red, 10 gold), 20 out at a time (9, 7, 4). |
| Walking back to your own toy chest was confusing | Cross the safe line and a big OPEN PRESENT button appears (E on a keyboard). The server opens a present only for the racer it saw take it and carry it over the line, and only while that racer is inside the safe zone. If the button is not pressed the present opens by itself after 20 seconds. Workshops stay as trophy rooms that show the toys of the race. |
| Unclear how to use toys; automatic toys did nothing you could see | The first present of every race holds a toy with a button power (Zoom or Dash), for everybody alike, and the game has the player try it at once. Button powers are big buttons with a key name, a ready, working and resting look, and a reason when they cannot be used. Automatic powers have their own strip marked AUTO, say what they are doing, and show it in the world (a shield bubble that bursts, a head-start bar while the reindeer wakes, streaks at the heels). See "Magic toys". |
| The lobby was unintuitive | Santa's Race Headquarters: a start line with six coloured places in front of Comet's gate, the other racers standing on it, and one big READY TO RACE button. A race never starts for somebody who has not pressed it. See "Playing together". |
| AI racers' presentation | Name tags are hidden behind walls, shrink with distance and move apart instead of overlapping; names fit the race table; "1 toy"; smoother movement on each device; carrying, magic and cheering poses. |

Developer decisions that came with the redesign, for the owner to know about:

- **No reindeer chases faster than a racer carrying a present.** Chasing speeds are now 10 (Comet) to 12 (Dancer); a carrier runs at 12. They were 10 to 13.5. With every present guarded and runs home of 10 to 35 seconds, a reindeer that is simply faster catches everybody on the long runs whatever they do. What makes the later reindeer dangerous is what they do (pounces, charges, running to where you are going), and that they gallop to catch up when they have fallen behind. The rests between Vixen's, Nova's, Blitzen's and Dancer's special moves are a little longer for the same reason.
- **The one remote that clients may use is now called `Press`.** It carries one short word: the name of a power button, `Open`, or `Ready`. See SECURITY.md.
- **Each race needs a new "ready".** After the results everybody is back at headquarters; the RACE AGAIN button on the results card is the same press.

Rules that did not change: seven reindeer in the same order, three hearts and a ten-second time-out, a catch costs the carried present, no stealing, an equal start every race, free toys, no monetization, the server decides everything, saving stays off until verified.

What the earlier candidates changed (public matchmaking, magic sparks, the movement checks, streaming, trophies, the name Nova, the first bigger territories, the AI racers) is in the history of this file at tags `v1.0.0-rc1` and `v1.0.0-rc2`, and its present form is described below.

## Playing together

- **Roblox decides who is in a server.** Pressing Play on the game's page puts a player into a server with room, as in any Roblox game. A server holds six (the owner sets "Maximum Visitor Count" to 6; see PUBLISHING.md). When a server is full Roblox starts another, and the two never interact.
- **Santa's Race Headquarters** is where everybody arrives and where everybody is between races: the middle of the village, in front of the big tree, with a start line of six coloured places before Comet's gate, a big clock over it, and the winners' podium beside it. The racers who will be in the next race stand on the line where everybody can see them, people and AI racers, each under a name tag.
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
- **Results.** When somebody finishes the seventh level: their name large on every screen, confetti, fireworks, the first three on the podium, and a results card with a RACE AGAIN button. After 18 seconds everybody is back at headquarters, equal again.
- **The server log** gets one line whenever somebody joins or leaves or a race starts: numbers only, no names.

**None of this has run on Roblox's servers yet.** Studio has one server. RELEASE-CHECKLIST.md lists the live checks.

## AI racers

When fewer than six people are in a race, AI racers take the places that are left, so a child who plays when no friend is online still has a race. The owner raced them in candidate 2 and asked for them to stay. Every number is in `Config.luau` under "AI racers".

- **Who they are.** Five characters, each with its own name, coat, hat and habits. **Jingle**, a cautious beginner: slow, takes the nearest present, likes hiding places, often misses a warning. **Frost**, a balanced competitor. **Peppermint**, an unpredictable explorer who wanders off to presents all over the territory. **Blizzard**, an aggressive risk-taker who goes for red and gold and hardly stops. **Snowball**, skilled and strategic: quick to react, remembers the short cuts and the toys. When fewer than five are needed, which ones turn up changes from race to race.
- **Always marked as AI.** The name tag over each figure has a second line, "AI racer"; the figure has an "AI" badge on its back; the standings show "AI Frost" in pale blue; the results say "Frost (AI) wins!"; headquarters calls them "AI racers (computer players, marked AI)". They are not Roblox players: no account, no avatar, no profile, no chat, not in Roblox's player list, and nothing about them is counted anywhere on the platform.
- **The same rules.** To the rule engine an AI racer is an ordinary racer. It has three hearts, loses its present and a heart when caught, sits out ten seconds after the third catch, can open a present only after carrying it over the safe line and only inside the safe zone, gets one toy per present from the same chances (its first toy has Zoom or Dash, like everybody's), has the same two sparks per present, and every step it takes is judged by the same movement checks. `src/server/Rivals.luau` can do exactly what a person's device can: ask to take a present, ask to open it, ask to press a power button, and say where the racer walked. It walks at no more than the speed the rules allow that racer at that moment, times its `pace`, which is never above 1. It never writes to a racer's record, and nothing is advanced by a timer: an AI racer on level five walked out four times and carried four presents home past four reindeer.
- **Not perfect, on purpose.** Each takes a moment to react, sometimes does not notice a warning at all, dithers after grabbing, fumbles at the present, forgets the crawl-throughs and its toys some of the time, stops to look about, takes a while choosing at the way in, and admires each new toy. Each likes a present that is further out than the easy one, and becomes more careful on a level after its reindeer has caught it.
- **Three difficulties.** `Config.RIVAL_DIFFICULTY` is `"Gentle"` (the default), `"Normal"` or `"Tough"`. It changes how sharp they are and how much time they take over things, never their speed limit, hearts or toys. TESTING.md has how long each takes over the seven levels. Gentle is the default because the game is for children and a first race should not be lost to a computer every time; a grown-up will find Gentle easy.
- **Patience.** An AI racer that is ahead of the best person takes a longer look at each new toy: on Gentle 12 to 24 seconds for every level it is ahead, on Normal 5 to 9 seconds for every level beyond the first, on Tough none; never more than a minute in all (`Config.RIVAL_REST_MAX_SECONDS`). It is a handicap on the AI racer; no person is made faster or given anything, and an AI racer that is level or behind plays as it always does.
- **People always come first.**
  - Every race starts with six racers: the people who said ready, and AI racers for the rest. Six people means no AI racers. Before anybody is ready the AI racers already stand on the line, with the first place kept free.
  - A person who presses READY during a race joins straight away at level one. If a place is free they get it. If AI racers have them all, the one furthest behind makes way at once (of two that are level, one with empty hands). The present it was carrying goes back where it was, its toys leave the shelf and its figure is removed. Nothing it had passes to the person, and the race is not restarted for anybody.
  - A person who dropped out and comes back during the same race gets their own place, level, toys and hearts back, even if an AI racer moved in meanwhile.
  - A place that comes free during a race stays free for 20 seconds in case its owner returns. Then an AI racer joins there at level one, as a late arrival would.
  - When the last person leaves, the AI racers go too. They never keep a server or a race alive: a race in which no person moves for five minutes restarts as before, however busy the AI racers are.
- **What counts.** AI racers have no Toy Book, no trophies and no saved data, and nothing they do is counted for anybody. For a person, a race against AI racers counts as a race and winning it as a win (`Config.RIVAL_RACES_COUNT`; set it to false and only races that had another person in them count). When an AI racer wins, the results say so and nobody's wins change.
- **In the world.** Their figures are built from simple shapes like everything else. The server moves them; each device makes the movement smooth and animates it: walking and sprinting, leaning into a turn, a present held overhead and a look over the shoulder when running with it, a cast with a burst of sparkles when a power is used, a jump for joy at a new toy, cheering at the results. Players walk through them, as they do through each other. A figure arrives on a device whole or not at all.
- **Name tags** (people's and AI racers') are not drawn through walls, get smaller with distance, and when two would cover each other on a screen the further one moves up a row, or hides if there is no room. A device does this for itself; it changes nothing in the race.
- **What they cost the server.** At most one of them works out a new route in any one update, and each at most every 1.2 seconds. TESTING.md has the measured time.
- **The switch.** `Config.RIVALS_ENABLED = false` gives the people-only game: a lone player gets a practice run.

Whether Gentle is right for the family's ages is still a playtest question; the three difficulty lines and the five lists of habits are there to be changed.

## The world

A round world. The **village** is in the middle: the big tree, Santa's Race Headquarters with the start line and the podium, Santa's sleigh with Dasher and Prancer, and six workshops in a ring. The village is the safe zone, ringed by a glowing green line with SAFE ZONE signs. The AI racers' way from one territory to the next keeps to the ring road round the village and goes round the podium, whose back board is solid (people find their own way; the arrow points straight at where they are going). Around it, side by side all the way round, are the seven reindeer's territories. Each is a wedge that starts at the village edge, 96 studs wide, and gets wider as it goes out: 288 to 398 studs deep and 370 to 480 wide at the far end.

| Level | Reindeer | Territory | What is there |
| --- | --- | --- | --- |
| 1 | Comet | Sleepy Meadow | Open snow. A paddock fence with plenty of gates, a sheep pen, an orchard hedge, a far fence; a windmill, a haystack and a barn. Comet sleeps in the middle of the big field with the presents in a ring round her. |
| 2 | Cupid | Candy Cane Lane | A gingerbread village: streets, alleys and back gardens, a fountain and two candy towers. She naps in the village square. |
| 3 | Donner | Thunder Ridge | A mountain path that zig-zags between rock walls. The walls have no wide gaps: a reindeer goes round each one, a player squeezes through the cracks. Two peaks and a watchtower. He sleeps on the middle ledge. |
| 4 | Vixen | Mischief Woods | Thickets with hollow logs to crawl through, hiding places, two great trees, a tree house and a secret glade in the far corner. She dozes in the big clearing. |
| 5 | Nova | Glimmer Hollow | A cave. Three mouths, a first cavern, and behind it three chambers with cracks between them; crystal spires and a geode. She sleeps in the middle chamber. |
| 6 | Blitzen | Lightning Lake | A frozen lake cut by channels of open water, with bridges for everybody and stepping stones for players; igloos, two lighthouses, a far island behind a moat. He sleeps on the ice between the first two channels. |
| 7 | Dancer | Starlight Stage | The front curtain, the main stage with its two wings, the back curtain, and behind it dressing rooms and prop stores; giant presents and a bandstand. She rests centre stage. |

- **No gates, no loading.** You walk from the start line through an archway with the reindeer's name and number. During a race only *your* next reindeer's name floats above its archway.
- **Ways through.** Walls have wide openings that everybody (and the reindeer) can use, and narrow crawl-throughs marked with a green lamp that only players fit through: a shortcut the reindeer has to go round.
- **Hiding places.** Step into one while the reindeer is not close and has not seen you go in, and it loses you: it looks about, then walks home. Stay too long and it sniffs you out (Nova almost at once).
- **Ground.** Deep snow slows you; smooth ice speeds you up.
- **Sledge runs.** Two strips of polished ice in every territory, with nothing standing on them. Anybody on one runs 22% faster, with or without a present. They are a quicker way across, not always the shortest.
- **Landmarks.** Three or four big things per territory that can be seen from far off (a windmill, a watchtower, a tree house, a lighthouse...), so that "the present behind the igloo" means something.
- **Getting home.** You are safe the moment you are inside the village circle, anywhere along its edge. Nobody is teleported there.
- **Caught.** You pop back to the edge of the village right beside that territory, ready to try again. The ten-second time-out after the third catch is sat out there too.
- **Workshops** are trophy rooms now. Each racer has one for the race, in their colour, with their name on it and a shelf that fills with the toys they have found. Nobody has to go there.
- **Size.** Racing ground about 643,000 square studs (357,000 in candidate 2, 159,000 in candidate 1): from 66,000 in Comet's meadow to 112,200 on Dancer's stage. The whole world reaches about 500 studs from the tree. Everything is built by code from simple shapes. The world is streamed: a device holds what is within about 288 studs of its player (never less than 96), and Roblox pauses a player briefly rather than let them walk into a part of the world that has not arrived. Characters are always sent everywhere; each reindeer arrives whole or not at all. See TESTING.md for what was measured.

## Presents

Every present belongs to the reindeer and is guarded by it.

- Every territory has 40 places a present can be (16 green, 14 red, 10 gold); 20 are out at a time (9 green, 7 red, 4 gold). Which twenty changes every race and from server to server.
- **Nothing near the way in.** No present is nearer than 70 studs' walk from the safe line, and the nearest is usually much further (75 studs in Comet's meadow, 90 to 170 in the others). To take any present a racer walks into the territory to where the reindeer sleeps.
- **Green**: in a ring round the sleeping reindeer, 30 to 47 studs from it and in its line of sight. Approachable, not effortless: it wakes, and it is close.
- **Red**: beyond the reindeer, further into the territory. The run home is long and goes past it.
- **Gold**: four right beside the sleeping reindeer (about ten studs), and six deep in the territory, well beyond the bed: at the far end where a runner with no toys can still get home from there, nearer in on the hardest levels (Blitzen's lake above all) where measuring showed nobody could.
- Red and gold presents are luckier, and a golden one never holds a Common toy (the table under "Magic toys"), so risk is rewarded, but any present completes the level.
- **No present is out of reach.** The places a pretend player with no toys cannot bring home are tried again by pretend players who have toys and use them, and the map check fails if one stays out of reach even then.
- **The long ways home are chases, not walks.** The same check measures every run home: how much of it the reindeer is after the runner, how many charges or leaps it begins, the longest stretch of plain running, and what the runner passes that is worth a decision (hiding places, crawl-throughs the reindeer cannot follow through, sledge runs). The figures are in TESTING.md.
- When a present is opened, a new one of the same colour appears somewhere else a few seconds later. A present that is dropped (catch, leaving) goes back where it was.
- **Measured, place by place.** `python tools/studio_test.py map` has pretend players with no toys take every one of the 280 places six times and run home, and prints for each level and colour how often they got home, how long they were on the run, how far it was, and how near the reindeer came. A place nobody got home from gets twelve more goes with different luck before it is called impossible. The check fails if the reindeer stays more than 32 studs away at any place (no chase), or if a green present anywhere cannot be brought home at all. The places were laid out with `tools/place_presents.py`; after measuring, its `--move` moves only the bad places (one with no chase to where the reindeer can see it from her bed, one nobody got home from nearer the middle and nearer home) and leaves every place that measured well where it is. Each territory keeps a list of its measured bad spots (`avoid` in `Regions.luau`). The current table is in TESTING.md.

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
- **Try it now.** After the first toy the game points at the new button ("5/5: try your magic") until it has been pressed once.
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

- **Button powers** are big round buttons at the bottom of the screen, each with its picture, its name and its key (Q, R, F, C, V in the order they were found; 1 to 5 work too; on a touch screen you tap them). A button is **ready** (bright), **working** (glowing, while the power lasts) or **resting** (dimmed, with the seconds counting down). Pressing one that cannot be used says why in a short line: it is resting, no sparks are left for this present, the reindeer is asleep, nothing is chasing you.
- **Automatic powers** sit on their own strip above the hearts, marked AUTO, one chip each, worded as what it is doing. Tapping a chip says what it is. They need no pressing, and the strip says so.
- **Sparks** (✨) are beside the hearts.
- `python tools/studio_test.py powers` uses every power in a real session and measures what happens to the character and the reindeer; the numbers are in TESTING.md. One honest note from that: a single Swift toy adds 2% to a carrier's speed, which nobody can see in the running itself. The streak and the chip show that it is there; the difference it makes is small by design (see the next section).

### Keeping rare toys from deciding the race

With the v0.6 powers a lucky bag made every level automatic. v1.0 bounds what toys can add up to:

- **Magic sparks.** While you carry a present you may press power buttons twice (three times with Santa's Sleigh Bell). Sparks come back with the next present. Buttons pressed with nothing in hand are free, except that a Zoom or Dash pressed just before a grab and still running counts as a press for that present. More toys give more *choice* of what to press, not more presses.
- **The Lucky Shield** holds one charge and uses a spark when it blocks, so it competes with your buttons instead of adding to them.
- **Later reindeer shake magic off sooner.** Decoy, Snow Flurry, Lullaby and the dizziness after a shield last 90% as long on Vixen, 80% on Nova, 65% on Blitzen and 55% on Dancer.
- **Speed cap.** All Swift toys together add at most 1.0 to a carrier's 12.
- **The Mythic toy** gives one thing nothing else gives: Lullaby.

The balance tables are in TESTING.md. In short, for pretend runners: with no toy powers every level can still be finished, though on Vixen and Dancer most tries end in a catch; toys make Comet, Cupid and Donner easy; Vixen and Dancer stay a real chase whatever the bag (the luckiest brings home about half to two thirds of the presents there). **Open question:** on Nova and Blitzen a typical handful of toys, used well, brings home 38 or 39 presents in 40, which is nearer to automatic than was meant. A pretend runner uses its buttons perfectly and a child will not, so this is left for the playtest to judge before any number is changed.

## The reindeer

A player carrying a present runs at 12. Reindeer chase at 10 (Comet) to 12 (Dancer), and gallop faster than that to catch up when they are more than 20 studs behind. What makes later levels harder is behaviour, not speed.

- **All of them** find their way round walls and scenery, never enter the village, and go for the nearest carrier (never a player without a present).
- **Comet** runs straight at you and yawns before starting. Level one is for learning.
- **Cupid** hops: she stops, a ring appears on the ground, and she pounces into it. Leave the ring.
- **Donner** stomps, then charges down a glowing lane. Step aside.
- **Vixen** runs to where you are going, not where you are, and pounces.
- **Nova** notices you from far away, charges from further, and sniffs out a hiding player quickly. Her antlers glow.
- **Blitzen** charges twice in a row.
- **Dancer** weaves as she chases and both pounces and charges.

Every special move is announced: the reindeer stops for about a second, the ground shows exactly where it will land or run, the screen shows a big warning ("STOMP! Leave the red lane!"), and there is a sound. After a miss the reindeer stands dizzy for a moment.

**Kept exciting, not frightening.** Friendly faces, "Zzz" when asleep, "phew" when they give up. Being caught is a gentle pop back to the village edge.

**Every level can be done with no toy powers at all.** The measurements use pretend players with no powers, a slow reaction and a pause after grabbing. They bring a green present home every time on Comet, and less often level by level, down to about every second try on Dancer, where a miss costs a heart and another go. Red and gold presents are harder everywhere, and on the last two levels most tries for one end in a catch. TESTING.md has the numbers. Whether the levels feel right for the family's ages is a playtest question.

## Lives, time-out and fair play

- Three hearts. A catch costs the carried present and one heart. The third catch is a 10-second sit-out at the village edge, then three hearts again; level, toys and powers are kept.
- Counted as a catch, so nobody can dodge a penalty: resetting or dying while carrying, leaving the territory any way except into the village, moving faster than your legs allow while carrying, leaving the game while carrying. Standing on top of scenery is no escape: the reindeer reaches you there.
- Moving impossibly with nothing in hand costs nothing: you are put back where you were a moment ago ("Whoa, too fast!").
- **A safe present.** Once a present has been carried over the safe line the reindeer cannot take it. It can be opened only inside the safe zone: step back out with it and the button says "BACK OVER THE GREEN LINE". Resetting your character with a safe present keeps it and brings you back where you were.
- A race that had opponents counts as a race (and a win) for whoever finishes it, even if everyone else has left by then. AI racers are opponents (`Config.RIVAL_RACES_COUNT`). A run that was solo from start to finish, which only happens with the AI racers switched off, is practice.
- The server decides everything. A player's device sends only two kinds of thing: Roblox's built-in prompt press for taking a present, and one short word on the `Press` remote ("I pressed this power button", "open my present", "I am ready"). The server checks distance, ownership, whether the present was really carried to safety, whether you have that power, whether it has rested and whether you have a spark, every time. SECURITY.md has the full review.
- A race ends after 25 minutes with "Time's up!" and no winner (only finishing level seven wins). A race nobody is playing restarts after five minutes.

## Screen and controls

Made for children who do not read much yet. One typeface for titles and one for text, the same colours everywhere (green for safe and go, gold for magic and prizes, red for danger), and the same rounded cards.

- **At headquarters**: one big READY TO RACE button with a line under it that says what will happen, and four small buttons: Play With Friends, Toy Book, Controls, Settings. A first-time player gets a short welcome card that closes with one tap; it never holds a race up, because no race starts for them until they press the button.
- **What to do next** is one short line at the bottom ("Follow the arrow to COMET!", "Sneak up and GRAB a present!", "RUN back over the green line!", "SAFE! Open your present!") with an arrow beside it that turns to point the way. During a player's first present it also counts the steps, 1/5 to 5/5; the fifth is trying the first toy's power.
- **In the world**: a bouncing arrow over the goal ("THIS WAY!", "GRAB!", "SAFE HERE!", "BACK HERE!") and a trail of sparkles along the ground leading to it.
- **OPEN PRESENT** is a big gold button in the middle of the screen, there only while the player holds a safe present inside the safe zone. E on a keyboard, a tap on a touch screen.
- Hearts, sparks (✨2), the AUTO strip and the power buttons sit together at the bottom centre. Warnings appear large under the level banner.
- **Toy Book**: all 30 toys with their powers, and twelve trophies. A collection only.
- **Settings**: Music, Sounds, Fewer effects. For this visit, on this device; they change nothing about the race. Fewer effects (less snow and sparkle, no confetti, flashing or spinning, no shadows or bloom, no wider view on Zoom) switches itself on when the frame rate stays under 22 for twenty seconds.
- Nothing of ours is on the left (Roblox's chat and thumbstick) or the bottom right (jump button).
- Taking a present is Roblox's own prompt (E on a keyboard, tap on a touch screen, X on a gamepad).

## Trophies and the Toy Book

Cosmetic only. Twelve trophies (`Config.TROPHIES`), each "a number the server counted reached a value": first present, 50 presents, a gold present, 25 escapes, all seven levels, finishing without being caught, staying to the end of a race, a win, ten wins, ten different toys, a Mythic toy, every toy. The server awards them; a device cannot claim one. They give no speed, hearts, powers or toys, and a test fails if a trophy is ever given any field other than a picture, a name, a sentence and a target.

Saving these between visits is written and switched off (`SAVE_LIFETIME_STATS = false`). With saving off they last for the visit.

## Not built

- Uploaded art or recorded music. Sounds are jingles made from Roblox's built-in effects and the music is a music box of old tunes played on one of them.
- Proper game-controller support. A game controller has basic buttons (X opens a present, Y is READY TO RACE, L1 and R1 are the first two powers), but the screen does not show them and nobody has tried them with a controller.
- Roblox badges (they are created on the Creator Hub by the owner; the trophies are inside the game).
- Anything to buy.

## Milestones

RR01–RR03 (playable race, seven levels, art and animation), family-playtest readiness, v0.6, and v1.0 release candidates 1 and 2 are done. The owner played candidates 1 and 2 in Studio. **v1.0 release candidate 3** is this document: guarded presents in bigger territories, opening where you stand, toys you can see working, Santa's Race Headquarters. It has not run on Roblox's servers, and nobody has played this version. Publishing, payments, account settings and merging are the owner's (RELEASE-CHECKLIST.md, PUBLISHING.md).

Rollback points: tag `v1.0.0-rc2` (the candidate the owner played last: presents all over the territory, opening at your own toy chest, a menu instead of headquarters), tag `v1.0.0-rc1` (smaller territories, no AI racers), and tags `v0.5-alpha` and `v0.6` (private testing only: do not make those public).
