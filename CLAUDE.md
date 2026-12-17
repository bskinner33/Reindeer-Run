# Reindeer Run — coding agent handoff

Read README.md and GAME-DESIGN.md. The owner wants a playable game, not additional concept work. Work on a feature branch, make focused commits, and open a PR for owner review. Do not merge or publish. This repository is public: never commit personal names, photos, credentials, private notes or real child information.

## Current state (update this when it changes)
The playable alpha is on branch `feature/playable-race` (PR #1), reviewed positively and now through the "family playtest readiness" milestone; it awaits the owner's private family playtest. Do not redesign or add large features before human playtest feedback. Owner decisions: seven race levels by default, Dasher and Prancer as friendly village reindeer, red versus green presents, toys cosmetic between races, original rules unchanged, no monetization. Read README.md (setup), QUICKSTART.md (the parent's one-page guide), GAME-DESIGN.md (rules and decisions) and TESTING.md (what was and was not tested, remaining tasks) before changing anything.

- The rules are a tested engine (`src/server/RaceCore.luau`) behind a thin Roblox adapter (`src/server/Main.server.luau`); the world is built by code; the HUD is `src/client/Hud.client.luau`. All balance numbers stay in `src/shared/Config.luau`.
- `python tools/build_place.py` builds the file for playing and publishing, which contains no test code (every folder named `Tests` is left out, and the build refuses to finish if test words are found). `--with-tests` builds the separate test file. Keep all test-only code inside `Tests` folders.
- Run `python tools/studio_test.py all` before and after every gameplay change and keep it green (about half an hour: rule tests, the publish-file check, a two-player game, the screen-layout check, four- and three-player games, five races in a row). `hud --device <id>` repeats the screen check inside Studio's Device Simulator.
- Saving between visits is off (`SAVE_LIFETIME_STATS = false`) until the owner has verified it in the published private game. Do not switch it on by default.
- Next milestone is RR04: the owner's private family playtest on real devices, then fixes from it. Device Simulator results are not real-device results; say which one a result is.

## First task: RR01/RR02 — playable race (done; kept for reference)
Review `src/ReindeerRun.server.lua`, an untested single-script placeholder prototype. Get solo practice and two-client Studio server testing working before adding polish. Preserve the approved seven-level rules; use configurable provisional balance values. Keep server authoritative for gift ownership, distance, zone crossing, lives, timeout, progression and results. Refactor into modules only as justified; retain a simple native Studio installation or provide a verified Rojo setup. Add robust state lifecycle and test coverage. Do not introduce third-party free-model scripts, paid assets, persistent player power or monetization. Prefer free original geometry initially. No public publishing.

## Acceptance tests
- Two players start at separate bases with equal stats. Join late waits for next race. Solo practice works.
- Present pickup wakes deer; competing pickup cannot duplicate a gift. Catch removes carried gift and one life. Crossing safe line prevents further catches; only own base can open own secured gift.
- Third catch enforces 10-second timeout, then restores three lives and preserves level/toys. Reset/death/disconnect cannot bypass penalties or duplicate gifts. Out-of-range prompts and teleport/remote abuse rejected or explicitly documented as unaddressed prototype risks.
- Common, rare, epic toy rewards have distinct bounded effects, with clear HUD feedback. Each successful delivery/open unlocks exactly one next level. First seventh completion wins exactly once; results and rematch reset all round stats. No unfair persistent advantage.
- Test local server with two clients, repeated rounds, player departure, mobile prompts and performance. If Studio access is unavailable, run available Luau static checks and provide precise manual steps; distinguish untested runtime behavior from passing checks.

## Deliverable
Working source, local Studio setup, test results and known limitations, short gameplay instructions, reviewable PR. Stop for owner approval. Subsequent milestone: Christmas art and regular animated reindeer, toy presentation, sound, mobile polish. Do not claim the game is ready until runtime verified.
