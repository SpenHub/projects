# SkateHorde roadmap

Goal: a complete skate roguelite, good enough to sell on Steam. Gameplay comes first.
Look: the simple, warm, hazy style of the game Over the Hill. Flat colours, no textures, no neon.

Work top to bottom. Tick a box only when it is in the game and tested.

## 1. A full run
- [x] Enemy types that each need a different answer
- [x] Elites
- [x] Boss attacks you dodge by skating
- [x] Final boss, winning, and endless mode
- [x] Over the Hill look, first pass

## 2. Reasons to come back
- [x] Save file: records, coins, unlocks
- [x] More skaters and boards, each with its own rule
- [x] Unlock goals and an item log
- [x] Difficulty levels
- [x] Run summary screen

## 3. Deeper runs
- [x] Several stages, with a way to leave each one
- [x] Choices with a cost: shops, cursed items, item trading
- [x] Active skills with cooldowns
- [x] Lip tricks, reverts and wall rides

## 4. Feel and polish
- [x] Sound effects and music
- [x] Skater model and animation
- [x] Hit effects, trails, screen shake
- [x] HUD redesign and item icons
- [x] First-run tutorial

## 5. Ready to sell
- [x] Settings: volume, video, controls, accessibility
- [x] Balance pass using simulated runs (bots only; people still need to test it)
- [x] Performance pass (150 enemies: game code under 3 ms a step, 300 fps on an RTX 4080 SUPER; still untested on a slow PC)
- [ ] Windows and Linux builds (presets ready; needs Godot export templates)
- [ ] Steam achievements (tracked in game, not yet connected to Steam) and cloud saves
- [x] Store page images in Steam's sizes, staged in the game (store_art/, made by tests/store_art.gd; redo once the name is final)

## 6. Extras added after the main plan
- [x] Daily Run: same skater, board and starting luck for everyone each day; best score kept per day
- [x] Mods (like Risk of Rain 2's Artifacts): Swarm, Fragile, Moon Gravity, Kin; unlock by winning on Normal
- [x] Marker that points to the exit van
- [x] Pause when the window loses focus or a controller disconnects; closing the window keeps the run's coins
- [ ] Online leaderboard for the Daily Run (needs Steamworks)

## Needs a person
- Playtesting for feel
- A final name
- A Steamworks account and the store fee
