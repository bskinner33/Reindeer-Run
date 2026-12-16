# Reindeer Run — coding agent handoff

Read README.md and GAME-DESIGN.md. The owner wants a playable game, not additional concept work. Work on a feature branch, make focused commits, and open a PR for owner review. Do not merge or publish. This repository is public: never commit personal names, photos, credentials, private notes or real child information.

## Current state (update this when it changes)
The playable alpha is on branch `feature/playable-race`, awaiting owner review. The original single-script prototype (`src/ReindeerRun.server.lua`) was replaced by a tested rule engine (`src/server/RaceCore.luau`), a code-built world and a client HUD. Read README.md (setup, playtest procedure), GAME-DESIGN.md (rules and decisions) and TESTING.md (what was and was not tested, remaining tasks) before changing anything. Run `python tools/studio_test.py all` before and after every gameplay change; keep it green. All balance numbers stay in `src/shared/Config.luau`. Next milestone is RR04: the owner's private family playtest on real devices, then fixes from it.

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
