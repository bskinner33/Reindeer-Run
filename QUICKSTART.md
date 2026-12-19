# Reindeer Run — family quick start (v0.6)

One page for the grown-up who is setting up the family game. No programming needed.

**What it is.** A Christmas race for 1–6 players in one snowy world. Follow the arrow to a sleeping reindeer, grab a present, run back to the village before the reindeer catches you, and open the present at your own toy chest to find a magic toy with a power. First to beat all seven reindeer wins. There is nothing to buy, no adverts and no fighting. Being caught is a gentle pop back to the village.

![Moments from automated test races](docs/demo-storyboard.jpg)

*Moments from automated two- and four-player test races in Roblox Studio (test players shown as plain figures). Each picture is what one player sees on their own screen.*

## What is new since your first playtest

- **Everybody plays in the same world.** No Travel Gates: you walk out of the village to the reindeer. Someone who joins late joins the race that is running.
- **A sleigh name on every screen** (under the standings, for example `HOLLY-42`) tells you whether you are in the same game. Same name = together.
- A much bigger world, more presents in different places every race, 30 toys with powers you use by tapping a button, and cleverer reindeer.

## 1. Try it on your own PC first (5 minutes)

You need Roblox Studio (free, signed in) and Python 3.

1. In this folder run `python tools/build_place.py`. It writes `build/ReindeerRun.rbxlx`.
2. In Roblox Studio: **File → Open from File…** and choose that file.
3. Next to the blue Play button, open the little list and choose **Server & Clients**, set **2** players, and press Play. Two game windows open: that is two players on one PC. Click in a window to play that player. Stop with the red **End Session** button.

## 2. Put the new version on Roblox, privately

1. In Studio, with the new file open: **File → Publish**, and choose the experience you made last time (or make a new one). Do **not** switch it to public.
2. Invited family members keep their access. To invite someone new: **File → Invite early testers** (in some Studio versions **File → Manage Audience**, or the **Collaborate** button, then **Early testers**). Roblox's own rules apply: you must be Roblox **Friends**, each of you must have done Roblox's **age check**, a parent and a child must also be **Trusted Friends**, and for a child under 9 a parent must switch on testing of unreleased games in Parental Controls.

## 3. Check that you are really together (the important test)

This is the one thing that could not be tested without you: it needs the published game and two devices.

1. Two people open the game on two different devices, a few seconds apart.
2. **Look at the sleigh name** under the standings (top right) on both screens.
   - **The same name, and you can see each other by the big tree:** you are together. The standings list both of you and "2 here".
   - **Different names:** Roblox started two separate servers. Wait about 20 seconds. The game should say "Taking you to your family's sleigh…" on the newer device and move that player across by itself. Afterwards both screens should show the same name.
3. If the names are still different after a minute: on the second device open the Roblox menu → **People/Friends**, find the first player and press **Join**. Please note down that this happened.
4. Have a third person join **while a race is running**: they should start racing at once, at their own workshop, at level 1.
5. One player leaves the game in the middle of a race and comes straight back: they should carry on at the level they were on.

If something goes wrong, the game's own notes help a lot. On a PC, the person who owns the game presses **F9**, chooses **Server** at the top and looks for lines starting with `[ReindeerRun]`: they say which sleigh this is, who is here, and what the gathering did. A photo of those lines is all that is needed.

**One question about the first playtest**, because it decides what to look at: when the children "ended up in separate worlds", could they see each other by the big tree at the start, before the race? If yes, they were on the same server and the old far-apart paddocks were the cause (removed now). If no, Roblox had put them on different servers (step 2 above is the fix, and this is its first real test).

## 4. Play

1. **Follow the arrow.** The line at the bottom of the screen says what to do; the arrow next to it points the way, and a trail of sparkles on the ground leads there.
2. Walk through the archway. The reindeer is asleep. **Grab a present** (press **E**, or tap the button). Green presents are the easier ones, red are a long run, gold is right beside the reindeer; red and gold hold better toys.
3. **Run back to the village.** Inside the glowing green ring you are safe. A big warning means the reindeer is about to do its special move: step out of the red lane, or run out of the ring on the ground.
4. Carry the present to **your** toy chest (your name is on your workshop) and **open** it. You get a toy, a power and the next reindeer.
5. **Powers.** Big buttons appear at the bottom of the screen: tap one (or press 1–4 on a keyboard) to zoom, dash, drop a decoy or slow the reindeer. Each needs a rest afterwards.
6. Caught? You lose that present and one of three hearts, and pop back to the village edge. Lose all three and you rest for 10 seconds, then carry on where you were.

On a phone or tablet: move with the thumbstick on the left, jump with the button on the right. The **? Help** button repeats the steps at any time.

![The game in Studio's simulator of a phone](docs/demo-phone.jpg)

*Studio's phone simulator on a PC, not a real phone. The right-hand picture is from the screen-layout test, which shows a warning, a message and resting power buttons all at once.*

## 5. Good to know

- Playing alone is a practice run. When a second player arrives, a real race starts after a short countdown.
- Up to six can race at once. A seventh waits and is first in line next time.
- A race ends by itself after 25 minutes, and starts again if everybody stops playing for 5 minutes.
- Toy powers last for that race only. Every race starts everybody equal.
- The Toy Book is emptied when you leave the game. Keeping it between visits is built but switched off until it has been checked in the published game.
- The chat window is Roblox's own and follows each player's Roblox account settings.
- This version has been tested by automated players on one PC and in Studio's phone and tablet simulator. **It has not been played by people, on a real phone or tablet, or on Roblox's own servers yet**: your family is the first.

## 6. Afterwards

Please play at least two full races with two or more people on different devices. The things worth noticing (were you together, did everyone find their way without help, which reindeer was too hard, were there enough presents and different toys) are listed in [TESTING.md](TESTING.md#second-family-playtest). More detail on everything above is in [README.md](README.md).
