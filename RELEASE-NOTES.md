# Reindeer Run — release notes

## 1.0.0 release candidate 1 — 19 December 2026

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
