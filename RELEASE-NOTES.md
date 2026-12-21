# Reindeer Run — release notes

## 1.0.0 release candidate 2 — 20 December 2026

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
