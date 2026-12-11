# Testing

## Automated suite

```
godot --headless --path . --script res://tests/run_tests.gd
```

It prints `PASS`/`FAIL` for each check and ends with `RESULT: N passed, M failed`. The exit code is non-zero if anything fails.

The 223 checks cover:
- **Data**: every resource loads, ids are unique, references resolve (missions to items, blueprints to items, techs to blueprints).
- **Circuits**: correct builds pass; missing part, wrong part, reversed polarity, open net and short each give the right fault.
- **Electronics models**: Ohm's law, RC charge/discharge (closed form and transient solver), diode and LED curves, transistor cutoff/active/saturation (hand formula and solver), bench readings (LED current, reversed LED, wrong part, ghost voltage, OL), receiver bias point and solver speed.
- **RF models**: bandwidth, selectivity and the unchanged default curve, SINR with an adjacent station, scanning both ways with wrap-around, polarisation loss, fading outage maths, link analysis and save compatibility.
- **Signal**: the tuned Harbor budgets (omni fails, aimed Yagi passes, misaimed Yagi fails, 15 m mast fails), noise floor, quality bands.
- **Saves**: round trip, checksum mismatch falls back to backup, migration.
- **Playthrough**: the whole of Chapter 1, driven through the real UI panels (power, research, bench builds, looting, radio discovery, tower repair, Yagi mount, network console, Harbor dialogue choices), ending with `chapter1_complete`.
- **UI**: every panel opens without errors.
- **Camera and touch controls**: orbit maths, gestures, real touch events through the viewport (joystick, RUN and camera swipe at once), pinch, panel blocking, mouse, camera-relative movement, wall collision, smoothing, settings persistence. See [controls.md](controls.md).
- **Android lifecycle**: back button on the menu and in game (never quits mid-game), backgrounding releases a held joystick and autosaves, resume waits on the pause menu, focus loss, loading the background autosave keeps the clock running. See [android-testing.md](android-testing.md).
- **Performance features**: auto-quality logic (steady, slow, hitches, 30 FPS target), FPS cap, character batching, overlay, in-game step-down. See [performance.md](performance.md).
- **Mobile UI layout**: safe-area maths, interface size persistence, and the layout audit over 18 phone configurations. See [mobile-ui.md](mobile-ui.md).
- **Architecture**: autoload names and order, managers free of UI/world references, pure model code free of autoloads, UI free of world references, interaction data valid against the world, panels, handlers, notes and dialogues, area scenes.
- **Asset pipeline**: manifest categories, every GLB within budget, palette material, missing-asset fallback, engineer animations, equipment sits on its origin, bench uses the GLBs. See [asset-pipeline.md](asset-pipeline.md).
- **Persistence**: the end-of-chapter save reloads with chapter, link and tower intact.

## Why the test entry point looks unusual

When Godot runs a file with `--script`, it compiles it before the autoloads exist. Any `class_name` script that mentions an autoload then fails to compile. So `tests/run_tests.gd` waits one frame and then `load()`s `tests/test_runner.gd` as a Node. Use the same pattern for new tool scripts.

## Screenshots

```
xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --resolution 1280x720 --script res://tests/screenshots.gd
```

This saves 26 PNGs to `user://shots/` and prints draw calls for each shot. It is useful for visual regressions and for checking performance.

## Signal tuning table

```
godot --headless --path . --script res://tests/tune_signal.gd
```
