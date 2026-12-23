# Reindeer Run — publishing on Roblox

For the owner. This is what Roblox asks of a public game today, what that means for a game meant for young children, and the settings to choose. Nothing here has been done for you: every step in this file is an account action, a payment or a publishing decision, and those are yours.

Roblox's rules were read on 19 December 2026 from the pages listed at the end. Roblox changed publishing, age groups and testing several times during 2026, so if a screen says something different from this file, the screen is right. Points that the documentation leaves open, or where two Roblox pages disagree, are marked **Not confirmed**.

## The one thing to know first

**Making a game public does not, by itself, let young children play it.**

Since June 2026 Roblox sorts accounts into three kinds: **Roblox Kids** (ages 5 to 8), **Roblox Select** (9 to 15) and the standard experience (16 and over). A newly public game can be found and played only by age-checked players of 16 and over. To be offered to Kids and Select accounts a game must also:

1. belong to an account that is in good standing, at least two days old, age-checked, with a verified creator (identity document for an adult) and 2-step verification switched on;
2. have the full content-ratings questionnaire filled in with a result of **Minimal** or **Mild** (Kids accounts see only those two; Select accounts also see Moderate);
3. have paid a one-time fee of 1,000 Robux for the game (refundable according to one Roblox page), **or** belong to an account that has held a Roblox subscription for two months in a row;
4. pass Roblox's evaluation: **100 different age-checked players of 16 or over who played it properly within 60 days** (the number was lowered on 19 November 2026), and 25 every 60 days after that to stay in.

There is a faster, expensive route: an "expedited review" for 50,000 Robux (described as refundable) answered within 48 hours.

So the honest picture for Christmas is this. The game can be built, published and working by then. Whether **a child's own account** can open it by then depends on which of three ways in you use:

| Way in | What it needs | Works by Christmas? |
| --- | --- | --- |
| **A. A parent allows this one game** on the child's account (Parental Controls, the "Allow" / approved-experience choice) | The game is public and rated. The parent approves it on each child's account. | **Not confirmed.** Roblox documents the choice for rated games that are not Restricted. Whether it also opens a Minimal-rated game that has not passed the evaluation yet could not be established from the documentation. It costs nothing to try: this is the first thing to test with a real child's account (step 6 below). |
| **B. Early testers** (the private route used so far) | Up to 10 invited friends, each age-checked; adult and child must be Trusted Friends; under-9s need a parent to switch on testing of unreleased games. | Yes for the family, with the difficulties already met. It does not reach friends' friends. |
| **C. The game passes Roblox's Kids and Select evaluation** | Everything in the numbered list above, then 100 engaged players of 16 or over within 60 days, or the 50,000 Robux expedited review. | Unlikely without paying for the expedited review. A family game does not gather 100 adult players in a week. |

My recommendation: publish as described below, fill in the questionnaire, then test way **A** with one child's account the same day. If A works, friends' parents can do the same and you need nothing else for Christmas. If it does not, use **B** for Christmas and decide about the fee and the evaluation afterwards. Do not pay for anything on the strength of this file alone: check the amount and the refund terms on the payment screen itself.

**Not confirmed:** whether the 1,000 Robux fee applies to reaching Select accounts as well as Kids accounts (two Roblox pages read differently), and the exact refund terms of both fees.

## What you do, in order

Tick these off in [RELEASE-CHECKLIST.md](RELEASE-CHECKLIST.md), which has the same steps with the checks that go with each. Its section 10 puts them in order with the play and live checks: the shortest responsible path to a public game.

### 1. The account (once)

- **Age check and creator verification.** Creator Hub → your avatar → Settings, or the banner Roblox shows when you try to publish. An adult verifies with an identity document.
- **2-step verification.** Roblox account Settings → Security.
- The account must be at least two days old and in good standing.

I have not looked at or changed any account setting.

### 2. Publish privately first

1. Open the build the owner approved, `build/ReindeerRun-rc4-approved.rbxlx`, in Roblox Studio (**File → Open from File…**). It is a byte-for-byte copy of the tested build of the tag `v1.0.0-rc4`; `python tools/build_place.py` at that tag makes the same file again as `build/ReindeerRun.rbxlx`. **Publish from the freshly opened file. Do not press Play first, do not change anything, and do not save it to disk:** Studio writes a file out again in its own form when it saves, and a file saved that way is no longer the tested one. Never publish the review file (any file with `review` in its name).
2. **File → Publish.** Choose the existing experience or create a new one. A newly published game is in **Playtest** mode: only you and the people you invite can open it.
3. Do the live checks in RELEASE-CHECKLIST.md ("Live checks on Roblox") while it is still private. They are the first time this game runs on Roblox's own servers.

### 3. Server size: six

Creator Hub → the experience → **Configurations → Places** → the place → **Access** → **Maximum Visitor Count: 6**.

The race has six places. With a larger server the seventh player waits for the next race, which is correct but dull. A script cannot set this number, and a newly published place may default to something else, so look at it after the first publish. The number the server is actually using is in its first log line (in the game press F9, choose Server: "room for 6 players").

### 4. The content-ratings questionnaire

Creator Hub → the experience → **Audience → Content Maturity** (wording may differ). Fill in the **full** questionnaire. Do not use the one-question "content may vary" shortcut: games rated that way are shown only to players of 16 and over and never to children under 9. An unrated game cannot be played by anyone.

Answer what the form asks, truthfully. These are the facts about the game to answer from:

| Topic | The game |
| --- | --- |
| Violence, blood, weapons | None. A reindeer that reaches a player "catches" them: the player loses the present they were carrying and one heart and appears back at the village edge. Nobody is hit, hurt or killed and there is nothing to fight with. |
| Fear | Reindeer chase the player and a warning flashes before a special move. Reindeer have friendly faces; there is no darkness, horror or jump-scare. One level is a cave lit by glowing crystals. The last level's reindeer, the final boss, is bigger than the others; he looks for players with a slow beam of light, marks whoever it finds with a steady gold star (which costs them nothing), and charges down a lane of light that is shown about a second beforehand. Being caught by him is the same as being caught by any reindeer. |
| Crude humour, romance, alcohol, tobacco, drugs, gambling | None. |
| Random rewards | **Yes, free ones.** Opening a present gives one toy chosen at random from 30. Presents are earned only by playing. Nothing random can be bought, there are no keys, spins, wheels or card-style imagery, and the chances are listed in GAME-DESIGN.md. |
| Buying things | Nothing can be bought. No Robux prices, game passes, developer products or adverts. |
| Chat and social | Roblox's own text chat only, which follows each account's age and parental settings. The game has no text boxes, no private messages, no player-written signs or names, and asks for nothing outside Roblox. "Play With Friends" opens Roblox's own invite window. |
| Player-made content | None. |
| Personal data | Off at launch. If the Toy Book saving is switched on later it stores counters (toys found, races, wins, best time, trophies) against the Roblox account number, and nothing else. See "Saved data" below. |

If any answer would have to be bent to reach Minimal, do not bend it: tell me which question it was and the game can be changed instead.

**Coming up:** Roblox says games offered to Kids and Select accounts will need an IARC rating by 2 February 2027 (driven by Australian rules). Watch for that step in the Creator Hub.

### 5. Go public

Creator Hub → the experience → **Publish settings → Manage Audience** (in Studio: **File → Manage Audience**) → **Public**.

While you are there:

- **Private servers, free:** Audience → **Access Settings** (this file earlier called the page Advanced Settings; use whichever the Creator Hub shows) → **Allow private servers** on, **Requires Robux** off. The owner asked for free private servers: with Requires Robux off they cost nothing, and nothing is spent to set this. A free private server gives a family a server of its own, which is the surest way of racing only with people you know. Private servers exist only once the game is public. A parent can restrict them for an account under 13.
- **Exclude from recommendations:** leave off if you want the game to be found. Switch it on for a quiet first week if you would rather only people with the link come.
- **Genre:** Adventure or Obby & Platformer are the closest; choose what the list offers.

This is the step that cannot be taken back quietly: from here strangers can join. Do it only after the live checks have passed.

### 6. Test with a real child's account

On the child's device, signed in as the child: search for the game, or open its link.

- If it opens: done.
- If Roblox says it is not available: on the parent's account open **Parental Controls** for that child and look for the game under blocked or approved experiences; choose **Allow**. Try again.
- If there is no way to allow it: the game needs the evaluation (way C) and the family uses early testers (way B) meanwhile. Please note down the exact message; it settles the "Not confirmed" above.

### 7. The Kids and Select fee, and the evaluation

Creator Hub → the experience → **Audience → Reach**. This is where the 1,000 Robux fee is paid, or waived if the account has had a subscription for two months, and where the evaluation's progress is shown. Decide this after step 6. Nothing has been paid or requested.

## The listing

The words and pictures for the game's page are in [release/](release/):

- [release/LISTING.md](release/LISTING.md): title, description, controls guide and information for parents, ready to paste.
- [release/art/](release/art/): `icon.png` (512 × 512, with `icon-1024.png` for a sharper upload), two logos (`logo-with-tagline.png`, `logo-stacked.png`) and the thumbnails (1920 × 1080). All are frames of the game itself with plain test figures; LISTING.md lists them in the order to upload. There is no video: see below.

The thumbnails were retaken for candidate 4: eight of them, `thumbnail-1-title.jpg` to `thumbnail-8-fireworks.jpg`, showing nine levels, Beacon, the new screen and the new headquarters. Candidate 3's seven are gone from the folder.

- [RELEASE-NOTES.md](RELEASE-NOTES.md): what is new in 1.0.

Roblox's sizes: icon square, at least 512 × 512; thumbnails 16:9, ideally 1920 × 1080, `.jpg` or `.png`, up to ten pictures and videos on the page, each best kept under 3 MB, free to upload; every upload is moderated. **The description box takes about 1,000 characters**, and the first 160 or so are what a search result and the phone app show before the rest is opened (Roblox's description and thumbnail pages, read on 23 December 2026). LISTING.md's description is cut to fit. A video on the page must be real gameplay; the account can upload three a month. The quickest way to make one is to play a race and record it with the Roblox app's own recorder or Windows' Game Bar (Win + G), about 30 seconds, using an avatar and a display name you are happy to show. No picture or text in `release/` shows a real person, a real account or anything about the children who designed the game; please keep the video the same.

The listing must not contain links to other sites or any contact details. Roblox removes those.

## Names and characters

A public game is a different thing from a family game, so the names were checked.

- **The ninth reindeer is "Beacon", this game's own character, not "Rudolph".** The other eight reindeer names come from the 1823 poem "A Visit from St. Nicholas", which belongs to everybody. Rudolph does not: the character was created in 1939 and is still under copyright in the United States (until about 2034), and "Rudolph the Red-Nosed Reindeer" is a registered trademark (US registration 1309723, held by The Rudolph Company, L.P.) that is actively licensed. A public Roblox game using the name or a glowing red nose could be taken down, and the designers' game with it.
  So the game's ninth reindeer, its final boss, is an original. **Beacon** is frost-white and bigger than the others, with a midnight-blue cape trimmed in gold, a gold star on his brow and antlers that glow like the northern lights. His nose is dark, like any reindeer's. He hunts with a searching light, marks whoever it finds with a star, and lives at Starlight Summit. The owner approved the name: "Beacon - The Legendary Ninth Reindeer". "The legendary ninth reindeer" is this game's own description of him: he is the ninth level of nine.
  What keeps him original, and must stay so in the game, the listing, the pictures and any video: **no red nose and no glowing nose; no licensed artwork, music or branding; nothing taken from the 1939 story, the song or the films** (no line of the song, no "most famous reindeer", no misfit story, no foggy Christmas Eve). The `release` test fails if a level or a toy in the build is named after the protected character or described with a red nose, as a reminder not to publish such a build.
  This is the developer's reading of the public facts above, not legal advice. The phrase "ninth reindeer" is one many people connect with the protected character, so the care above matters most on the game's page, where the words are read without the game.
  History: up to v0.6 the fifth level was called Rudolph (private family testing only). In release candidates 1 to 3 it was an original stand-in called Nova, a silvery reindeer in the cave. Nova is gone in candidate 4: Dasher has the cave, and Beacon is the ninth and last level.
- **Dasher, Dancer, Prancer, Vixen, Comet, Cupid, Donner, Blitzen, Santa, sleigh, North Pole:** traditional, free to use. The owner asked that these eight keep their traditional names, and they do. From candidate 4 all eight are levels.
- **Places and the club.** "Santa's Race Headquarters", "North Pole Racing Club" and the territories' names (Sleepy Meadow, Candy Cane Lane, Jingle Fairground, Thunder Ridge, Mischief Woods, Glimmer Hollow, Lightning Lake, Spotlight Stage, Starlight Summit) are this project's own, descriptive names. Like the title, they were not searched for.
- **The title "Reindeer Run".** Descriptive, and other games and products may share it. I did not search for it, because the project's name is not sent to outside services. Before going public, search Roblox for the exact title and look at the first page of results; if an established game has it, add a word (for example "Reindeer Run: North Pole Race"). A trademark search (USPTO's free search) for the title in games takes five minutes and is worth doing.
- **Music.** Five old melodies, each published before 1870, played note by note on a sound that ships inside Roblox: Jingle Bells (1857), Deck the Halls (Welsh, 18th century), We Wish You a Merry Christmas (English traditional), Jolly Old Saint Nicholas (1865), Up on the Housetop (1864). No recording by anyone else is used. **Nobody has listened to it yet**: the automated tests cannot hear. If it does not sound good, switch it off or paste the id of one of the free tracks from Roblox's Creator Store into `Config.MUSIC_SOUND_ID` (those are licensed for use inside Roblox only).
- **Everything else** (world, reindeer, toys, sounds, pictures) is built by this project's code from plain shapes and Roblox's built-in sounds, fonts and sparkle texture. No free models, no uploaded images, meshes or audio, nothing bought.

## Saved data

Saving the Toy Book between visits is **off** for launch (`SAVE_LIFETIME_STATS = false`), because it has never run against Roblox's real storage. Players keep their Toy Book for the length of a visit. RELEASE-CHECKLIST.md has the procedure for checking it in a private copy of the game before switching it on.

When it is on, the game stores one record per player in the data store `ReindeerRunLifetimeV1` under the key `u<UserId>`: counters only (which toys were found and how often, races, wins, presents, escapes, catches, best time, trophies) and a layout number. No name, no text, no chat, nothing about the device.

Roblox treats data stored against a user id as personal data. If Roblox sends a "right to be forgotten" message for a user id, the record must be deleted within 30 days: Creator Hub → the experience → **Data stores manager** → `ReindeerRunLifetimeV1` → key `u<that id>` → delete (Roblox also offers a deletion template that takes `{UserId}`). While saving is off there is nothing to delete.

## Sources

Read on 19 December 2026. Roblox's help-centre pages refused automated reading, so only their search summaries were seen; the Creator documentation and Developer Forum announcements were read in full.

- Kids and Select: `create.roblox.com/docs/production/publishing/kids-and-select`
- Publishing and audience: `create.roblox.com/docs/production/publishing/publish-experiences-and-places`
- Content maturity: `create.roblox.com/docs/production/promotion/content-maturity`
- Private servers: `create.roblox.com/docs/production/monetization/private-servers`
- Invite prompts: `create.roblox.com/docs/production/promotion/invite-prompts`
- Chat rules: `create.roblox.com/docs/chat/guidelines`
- Personal data and deletion requests: `create.roblox.com/docs/production/publishing/about-GDPR-and-CCPA` and `…/RTBF-and-creators`
- Instance streaming: `create.roblox.com/docs/workspace/streaming`
- Safety questions and answers: `about.roblox.com/safety-faqs`
- Descriptions and thumbnails (read 23 December 2026): `create.roblox.com/docs/production/publishing/descriptions` and `…/thumbnails`
- Developer Forum announcements (devforum.roblox.com/t/…): 4573166, 4630944, 4685717, 4930524, 4865780, 4554217, 3899317
