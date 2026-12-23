# Reindeer Run — family quick start (v1.0)

One page for the grown-up who is setting up a game. No programming needed.

**What it is.** A Christmas race for six in one snowy world: up to six people, with AI racers (computer players, marked "AI") in any place a person has not taken, so there is a race even when no friend is online. Follow the arrow into a sleeping reindeer's territory, take one of the presents it guards, run back over the safe line before it catches you, and open the present there and then to find a magic toy with a power. There are nine reindeer, and the ninth is the final boss: Beacon, the legendary ninth reindeer, who looks for you with a beam of light. First to beat all nine wins. There is nothing to buy, no adverts and no fighting. Being caught is a gentle pop back to the village.

![Moments from a staged session with four players and two AI racers](docs/demo-storyboard.jpg)

*Frames from a staged, automated test session of release candidate 4 in Roblox Studio (test players shown as plain figures). Not a recording of people playing, and not a real phone or Roblox's servers.*

## 1. Try it on your own PC first (5 minutes)

You need Roblox Studio (free, signed in) and Python 3.

1. In this folder run `python tools/build_place.py`. It writes `build/ReindeerRun.rbxlx`.
2. In Roblox Studio: **File → Open from File…** and choose that file.
3. Press the blue **Play** button, then the big **READY TO RACE** button in the game, to play by yourself against five AI racers. Stop with the red **Stop** button.
   *In a hurry?* `python tools/build_place.py --review` writes a second file, `build/ReindeerRun-review.rbxlx`, with a small panel at the left of the screen: nine buttons that put you at each reindeer's territory (the last, marked "final boss", is Beacon's), **ALL MAGIC TOYS**, and **REFILL MAGIC + HEARTS**. It is for looking round in Studio only. Never publish that file.
4. For two people on one PC: next to the Play button, open the little list and choose **Server & Clients**, set **2** players, and press Play. Two game windows open, and four AI racers make up the six. Click in a window to play that player, and press READY TO RACE in each. Stop with the red **End Session** button.


## 2. Put it on Roblox

Publishing, who can then play, and the settings to choose are in [PUBLISHING.md](PUBLISHING.md). The short version: publish privately first, do the live checks in [RELEASE-CHECKLIST.md](RELEASE-CHECKLIST.md), and only then make it public. **A public game is not automatically open to young children's accounts**: PUBLISHING.md explains the three ways in.

## 3. Playing with people you know

Roblox decides which server a player lands in. There are three sure ways to be together:

1. **Play With Friends**, a button at Santa's Race Headquarters (where everybody arrives), opens Roblox's invitation window. Pick a friend; when they accept they arrive in your game.
2. **Join from the Friends list.** In the Roblox app, find your friend and press **Join**.
3. **A private server.** On the game's page choose **Servers → Create private server** (free, once the owner has allowed it). Everyone you give the link to plays in a server with nobody else.

**Check that you are together:** every screen shows a "sleigh name" under the standings (top right), for example `HOLLY-42`. The same name on two screens means the same game. Friends are marked 🤝 in the list.

A parent's settings in Roblox's Parental Controls decide whether a child's account may send or accept invitations, join private servers and chat. The game does not work round any of them.

## 4. Play

1. Everybody arrives at **Santa's Race Headquarters**, by the start grid with its six numbered places. Press **READY TO RACE**. Alone, the race starts five seconds later. With others, it waits up to 20 seconds for them to press too; anybody who does not press stays behind and can join later with the same button.
2. **Follow the arrow.** The line at the bottom of the screen says what to do; the arrow next to it points the way, a trail of sparkles on the ground leads there by a way you can walk, and a column of light stands at the way in to your next territory. The first time, the line counts the steps: 1/5 to 5/5.
3. Walk through the archway and on into the territory. The reindeer is asleep, and every present is near it or beyond it. **Grab a present** (press **E**, or tap the button). Green presents lie in a ring round the reindeer, red ones are beyond it, gold ones are right beside it or at the far end; red and gold hold better toys.
4. **Run back over the glowing green line.** Inside it you are safe. While the reindeer is after you a warning on the screen has an arrow that points towards it. A big warning means the reindeer is about to do its special move: step out of the lane, or run out of the ring on the ground.
5. Safe? A big **OPEN PRESENT** button appears. Press it (or **E**). You get a toy, a power and the next reindeer. Nobody has to walk to a toy chest; if the button is not pressed, the present opens by itself after 20 seconds. A banner at the top says "LEVEL 1 COMPLETE!" and then who is next ("NEXT: LEVEL 2 - CUPID"), where she lives and what she is known for. You can keep walking while it shows.
6. **Powers.** The first toy of every race gives a big button at the bottom of the screen, with a **TRY IT** bubble on it: tap it, or press **Q**. Later toys add more buttons (**R, F, C, V**) to zoom, dash, drop a decoy or slow the reindeer, and powers that work by themselves, which sit on a strip marked **AUTO**. Every button says what state it is in: **READY**, **ON!** while it works, a bar and the seconds while it rests, or the reason it cannot be used just now (**NO SPARKS**, **IT IS ASLEEP**, **CHASE ONLY**). While you carry a present you have **two magic sparks**, shown as tokens beside your hearts: two presses, so choose your moment.
7. Caught? You lose that present and one of three hearts, and pop back to the village edge. Lose all three and you rest for 10 seconds, then carry on where you were.
8. **The final boss.** The ninth reindeer, Beacon, lives at Starlight Summit. Now and then his antlers brighten for about a second, and then a beam of light sweeps slowly across the mountain; a patch of light on the ground shows where it is. If it finds you while you carry one of his presents, a gold star glows over you for a few seconds. That costs nothing by itself, but while the star glows hiding places do not hide you, and he may charge down a lane of light at the spot where you stood. So: keep rock, a crystal spire or a boulder between you and him when the antlers brighten, or be inside an ice cave before the light comes, and step out of the lane. Nothing in it flashes.
9. Beating Beacon wins the race: "BEACON IS BEATEN!", the northern lights over the village, a gold CHAMPION star over the winner, the first three on the podium, fireworks, and a results card with everybody's place and your own race. Press **RACE AGAIN** for the next one; everybody is back at headquarters, equal again.

On a phone or tablet: move with the thumbstick on the left, jump with the button on the right. The **? Help** button repeats the steps at any time.

![The game in Studio's simulator of a phone](docs/demo-phone.jpg)

*Studio's phone simulator on a PC, not a real phone.*

## 5. Good to know

- **AI racers.** Six race at a time. Places that people have not taken go to AI racers: Jingle (an elf), Frost (a skater), Peppermint (a candy cane), Blizzard (a sledge racer) and Snowball (in a puffer coat). They are computer players, not people: "AI racer" is written under their names over their heads, "AI" is on a race bib on their chests and backs, and beside their names in the standings. They play by exactly the same rules as you, get caught, make mistakes, and sometimes win. They cannot chat.
- **People come first.** When a person arrives, an AI racer gives up its place straight away; the race carries on for everybody else.
- **Too hard or too easy?** One line in `src/shared/Config.luau`, `Config.RIVAL_DIFFICULTY`, is `"Gentle"`, `"Normal"` or `"Tough"`. It is set to Gentle, which is meant for children: a Gentle AI racer that gets ahead of every person stops for a long look at each new toy, so that a child who keeps going can catch up. A grown-up will probably win easily and should try Normal or Tough. Change it and build again. Whether Gentle suits a young child has not been tried with one. `Config.RIVALS_ENABLED = false` switches the AI racers off.
- Someone who joins during a race presses READY TO RACE and starts racing straight away; someone who drops out and comes back carries on where they were.
- The six workshops in the village are trophy rooms: each racer's fills with the toys they find during the race. Nobody needs to go there.
- A race ends by itself after 50 minutes, and starts again if everybody stops playing for 5 minutes.
- Toy powers last for that race only. Every race starts everybody equal.
- The Toy Book and its trophies are emptied when you leave the game. Keeping them between visits is built but switched off until it has been checked on Roblox.
- **Settings** (a button at headquarters) has switches for music, sounds and "Fewer effects". Fewer effects is gentler on the eyes and on slow phones: less snow and sparkle, no confetti, a few slow fireworks, and Beacon's light drawn as a flat patch with no glow.
- The chat window is Roblox's own and follows each player's Roblox account settings.
- This version (release candidate 4) has been tested by automated players on one PC and in Studio's phone and tablet simulator. **The owner has played it in Studio and approved it for the 1.0 release (23 December 2026); it has not run on a real phone or tablet or on Roblox's own servers yet.** The three versions before it were played by the owner in Studio too. The owner approved the core game in the third; this one adds what the owner still asked for: all nine reindeer, the final boss, clearer buttons and a bigger finish.

## 6. If something goes wrong

On a PC, the person who owns the game presses **F9**, chooses **Server** at the top and looks for lines starting with `[ReindeerRun]`. They say which sleigh this is, how many are here and racing, and which race it is; they contain no names. A photo of those lines is all that is needed.
