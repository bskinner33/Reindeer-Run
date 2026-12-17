# Reindeer Run — family quick start

One page for the grown-up who is setting up the first family game. No programming needed.

**What it is.** A Christmas race for 1–4 players. Sneak up to a sleeping reindeer, grab a present, run to the green line before the reindeer catches you, and open the present at your workshop to find a magic toy. First to beat all seven reindeer wins. There is nothing to buy, no adverts and no fighting. Being caught is a gentle pop back to your workshop.

![Six moments from a four-player test race](docs/demo-storyboard.jpg)

*Six moments from an automated four-player test race in Roblox Studio (test players shown as plain figures). Each picture is what one player sees on their own screen.*

## 1. Try it on your own PC first (5 minutes)

You need Roblox Studio (free, signed in) and Python 3.

1. In this folder run `python tools/build_place.py`. It writes `build/ReindeerRun.rbxlx`.
2. In Roblox Studio: **File → Open from File…** and choose that file.
3. Next to the blue Play button, open the little list and choose **Server & Clients**, set **2** players, and press Play. Two game windows open: that is two players on one PC. Click in a window to play that player. Stop with the red **End Session** button.

## 2. Put it on Roblox, privately (once)

1. In Studio, with the game open: **File → Publish**. Make a new experience, give it any name, and save.
2. That is all. A newly published game can only be opened by you until you invite people. Do **not** switch it to public.

## 3. Invite the family

In Studio, once the game is published: **File → Invite early testers** (in some Studio versions this is **File → Manage Audience**, or the **Collaborate** button at the top right, then **Early testers**). Pick up to 10 people from your Roblox friends. They get a notification in the Roblox app (or you can copy a link for them), and then they can open the game on a PC, tablet or phone.

Roblox has its own safety rules for this, and they apply to you and to each person you invite:

- You and every invited player must be **Roblox Friends** and must each have completed Roblox's **age check**.
- If a player is in a different age group from you (a parent inviting a child, for example), you must also be **Trusted Friends** with them. For a child under 13, a parent has to approve that in Roblox's Parental Controls.
- For children under 9, playing games that are still being tested is switched off until a parent switches it on in Parental Controls.

If an invited player cannot open the game, it is almost always one of these three. Roblox changes these screens from time to time; if yours looks different, follow Roblox's own wording.

## 4. Play

1. Find **your** workshop: your name is on the sign. Walk to the glowing **Travel Gate** and press **E** (on a phone or tablet, tap the button that appears).
2. The reindeer is asleep. **Grab a present.** Red presents are right next to it: quick but risky. Green presents are far behind it: slower but safer.
3. **Run to the green Safe Line.** If the reindeer stops and stomps, step out of the glowing lane and it will rush past you.
4. Back at your workshop, **open the present at your Toy Chest**. You get a toy and the next reindeer.
5. Caught? You lose that present and one of three hearts. Lose all three and you rest for 10 seconds, then carry on where you were.

On a phone or tablet: move with the thumbstick on the left, jump with the button on the right. The **? Help** button on the right repeats these steps at any time.

![The game in Studio's simulator of an iPhone 13](docs/demo-phone.jpg)

## 5. Good to know

- Playing alone is a practice run. When a second player arrives, a real race starts.
- A race ends by itself after 20 minutes, and starts again if everybody stops playing for 5 minutes.
- Toys make you a little faster during that race only. Every race starts everybody equal.
- The Toy Book is emptied when you leave the game. Keeping it between visits is built but switched off until it has been checked in the published game.
- The chat window is Roblox's own and follows each player's Roblox account settings.
- This has been tested by automated players on one PC and in Studio's phone and tablet simulator. **It has not been played on a real phone or tablet yet**: your family is the first.

## 6. Afterwards

The ten things worth noticing while you play (was it clear, which reindeer was too hard, did anything look wrong on the tablet) are listed in [TESTING.md](TESTING.md#family-playtest-checklist). More detail on everything above is in [README.md](README.md).
