# Testing

## Automated suite

```
godot --headless --path . --script res://tests/run_tests.gd
```

It prints `PASS`/`FAIL` for each check and ends with `RESULT: N passed, M failed`. The exit code is non-zero if anything fails.

The core checks cover:
- **Data**: every resource loads, ids are unique, references resolve (missions to items, blueprints to items, techs to blueprints).
- **Circuits**: correct builds pass; missing part, wrong part, reversed polarity, open net and short each give the right fault.
- **Signal**: the tuned Harbor budgets (omni fails, aimed Yagi passes, misaimed Yagi fails, 15 m mast fails), noise floor, quality bands.
- **Saves**: round trip, checksum mismatch falls back to backup, migration.
- **Playthrough**: the whole of Chapter 1, driven through the real UI panels (power, research, bench builds, looting, radio discovery, tower repair, Yagi mount, network console, Harbor dialogue choices), ending with `chapter1_complete`.
- **UI**: every panel opens without errors.
- **Persistence**: the end-of-chapter save reloads with chapter, link and tower intact.
- **Fixes (0.2)**: pause stops the clock and survival stats and settings opened from pause return to it; builds charge extra materials exactly once; a mission started by another picks up objectives already met; story items are protected from discarding; the chapter card finishes once; the objective compass finds the marker; low-stat warnings show once.
- **Visuals (0.3)**: surfaces get procedural textures, rain makes the street glossy and it dries back, Low quality turns post effects and surface detail off and High turns them on.

## Why the test entry point looks unusual

When Godot runs a file with `--script`, it compiles it before the autoloads exist. Any `class_name` script that mentions an autoload then fails to compile. So `tests/run_tests.gd` waits one frame and then `load()`s `tests/test_runner.gd` as a Node. Use the same pattern for new tool scripts.

## Screenshots

```
xvfb-run -a -s "-screen 0 1280x720x24" godot --fixed-fps 60 --path . --rendering-driver opengl3 --resolution 1280x720 --script res://tests/screenshots.gd
```

This saves 21 PNGs to `user://shots/` and prints draw calls for each shot. It is useful for visual regressions and for checking performance.

## Signal tuning table

```
godot --headless --path . --script res://tests/tune_signal.gd
```

## Running everything in parallel

```
tests/run_all.sh            # all 18 suites
tests/run_all.sh saga net   # only these
```

Each suite gets its own `user://` folder. Logs go to `/tmp/signal_lost_tests/`. The `saga` suite (93 checks) plays Chapters 3 to 6 through to each of the four endings, then checks the new places and screens in a running game. In its Chapter 4 run, the three connected settlements are set by flag if the test network doesn't link them. Channel planning itself is covered by `net`.

## Running one suite

Set `ONLY` to run a single newer suite while developing: `ONLY=rf` (radio investigation), `ONLY=net` (communication network), `ONLY=env` (day and night, weather and restoration) `ONLY=auto` (skills and automation) `ONLY=story` (Chapter 2) `ONLY=supply` (supply respawn and Chapter 2 part two) or `ONLY=dlg` (every conversation down each branch, and the conversation box on screen). `SHOTS=labs`, `SHOTS=radio`, `SHOTS=net`, `SHOTS=env`, `SHOTS=auto`, `SHOTS=story`, `SHOTS=supply` and `SHOTS=dlg` render just that milestone's screenshots.
