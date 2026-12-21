# Reindeer Run — family quick start (v1.0)

One page for the grown-up who is setting up a game. No programming needed.

**What it is.** A Christmas race for six in one snowy world: up to six people, with AI racers (computer players, marked "AI") in any place a person has not taken, so there is a race even when no friend is online. Follow the arrow to a sleeping reindeer, grab a present, run back to the village before the reindeer catches you, and open the present at your own toy chest to find a magic toy with a power. First to beat all seven reindeer wins. There is nothing to buy, no adverts and no fighting. Being caught is a gentle pop back to the village.

![Moments from a staged session with four players and two AI racers](docs/demo-storyboard.jpg)

*Moments from a staged test session in Roblox Studio (test players shown as plain figures). Each picture is what the first player sees on their own screen.*

## 1. Try it on your own PC first (5 minutes)

You need Roblox Studio (free, signed in) and Python 3.

1. In this folder run `python tools/build_place.py`. It writes `build/ReindeerRun.rbxlx`.
2. In Roblox Studio: **File → Open from File…** and choose that file.
3. Press the blue **Play** button to play by yourself against five AI racers. Stop with the red **Stop** button.
4. For two people on one PC: next to the Play button, open the little list and choose **Server & Clients**, set **2** players, and press Play. Two game windows open, and four AI racers make up the six. Click in a window to play that player. Stop with the red **End Session** button.

Listen while you are there: nobody has heard the music or the sounds yet.

## 2. Put it on Roblox

Publishing, who can then play, and the settings to choose are in [PUBLISHING.md](PUBLISHING.md). The short version: publish privately first, do the live checks in [RELEASE-CHECKLIST.md](RELEASE-CHECKLIST.md), and only then make it public. **A public game is not automatically open to young children's accounts**: PUBLISHING.md explains the three ways in.

## 3. Playing with people you know

Roblox decides which server a player lands in. There are three sure ways to be together:

1. **Play With Friends** on the game's main menu opens Roblox's invitation window. Pick a friend; when they accept they arrive in your game.
2. **Join from the Friends list.** In the Roblox app, find your friend and press **Join**.
3. **A private server.** On the game's page choose **Servers → Create private server** (free, once the owner has allowed it). Everyone you give the link to plays in a server with nobody else.

**Check that you are together:** every screen shows a "sleigh name" under the standings (top right), for example `HOLLY-42`. The same name on two screens means the same game. Friends are marked 🤝 in the list.

A parent's settings in Roblox's Parental Controls decide whether a child's account may send or accept invitations, join private servers and chat. The game does not work round any of them.

## 4. Play

1. Press **Play Now** on the menu. **How to play** and **Controls** are there too.
2. **Follow the arrow.** The line at the bottom of the screen says what to do; the arrow next to it points the way, and a trail of sparkles on the ground leads there. The first time, it counts the steps: 1/4, 2/4, 3/4, 4/4.
3. Walk through the archway. The reindeer is asleep. **Grab a present** (press **E**, or tap the button). Green presents are the easier ones, red are a long run, gold is right beside the reindeer; red and gold hold better toys.
4. **Run back to the village.** Inside the glowing green ring you are safe. A big warning means the reindeer is about to do its special move: step out of the red lane, or run out of the ring on the ground.
5. Carry the present to **your** toy chest (your name is on your workshop) and **open** it. You get a toy, a power and the next reindeer.
6. **Powers.** Big buttons appear at the bottom of the screen: tap one (or press 1–5 on a keyboard) to zoom, dash, drop a decoy or slow the reindeer. While you carry a present you have **two magic sparks** (✨2 beside your hearts): two presses, so choose your moment.
7. Caught? You lose that present and one of three hearts, and pop back to the village edge. Lose all three and you rest for 10 seconds, then carry on where you were.

On a phone or tablet: move with the thumbstick on the left, jump with the button on the right. The **? Help** button repeats the steps at any time.

![The game in Studio's simulator of a phone](docs/demo-phone.jpg)

*Studio's phone simulator on a PC, not a real phone.*

## 5. Good to know

- **AI racers.** Six race at a time. Places that people have not taken go to AI racers: Jingle, Frost, Peppermint, Blizzard and Snowball. They are computer players, not people: "AI" is written over their heads, on their backs and beside their names in the standings. They play by exactly the same rules as you, get caught, make mistakes, and sometimes win. They cannot chat.
- **People come first.** When a person arrives, an AI racer gives up its place straight away; the race carries on for everybody else.
- **Too hard or too easy?** One line in `src/shared/Config.luau`, `Config.RIVAL_DIFFICULTY`, is `"Gentle"`, `"Normal"` or `"Tough"`. It is set to Gentle, which is meant for children; a grown-up will probably win easily and should try Normal or Tough. Change it and build again. `Config.RIVALS_ENABLED = false` switches the AI racers off.
- Someone who joins during a race starts racing straight away; someone who drops out and comes back carries on where they were.
- A race ends by itself after 25 minutes, and starts again if everybody stops playing for 5 minutes.
- Toy powers last for that race only. Every race starts everybody equal.
- The Toy Book and its trophies are emptied when you leave the game. Keeping them between visits is built but switched off until it has been checked on Roblox.
- **Settings** (on the menu) has switches for music, sounds and "Fewer effects". Fewer effects is gentler on the eyes and on slow phones.
- The chat window is Roblox's own and follows each player's Roblox account settings.
- This version (release candidate 2) has been tested by automated players on one PC and in Studio's phone and tablet simulator. **Nobody has played it, and it has not run on a real phone or tablet or on Roblox's own servers yet.** The version before it, with smaller reindeer homes and no AI racers, was played by its owner in Studio.

## 6. If something goes wrong

On a PC, the person who owns the game presses **F9**, chooses **Server** at the top and looks for lines starting with `[ReindeerRun]`. They say which sleigh this is, how many are here and racing, and which race it is; they contain no names. A photo of those lines is all that is needed.
