# Changelog

## 0.3.0 (in progress): Camera and mobile controls

- Orbit camera: swipe empty screen to look around, pinch to zoom; right-drag, Q/R, wheel and +/- on desktop; Home recentres.
- Movement is now relative to the camera. The default view is unchanged (same angle and distance as before).
- Camera collision with walls (sphere cast), frame-rate independent smoothing.
- Camera settings: sensitivity, smoothing, horizontal/vertical invert, pinch zoom, collision, reset view.
- Multitouch fix: a second finger can now press RUN, interact and the shortcut buttons while the first holds the joystick. Emulated mouse events no longer double-drive the joystick.
- 39 new tests (120 total), two new camera screenshots.

### Mobile UI
- Safe-area support (notches, punch holes, rounded corners) for the HUD, all panels, dialogue and main menu.
- Interface size setting (Standard, Large, Extra large) scales buttons and text together.
- Larger touch targets (64 px minimum), wider scrollbars, no text under 14 px.
- Responsive HUD objective card; main menu, bench, network console and workshop menu adapt to short and narrow screens instead of overflowing.
- Automated layout audit across 16:9, 19.5:9 and 20:9, notch insets and UI scales: 675 issues found before, 0 after. 21 new tests (141 total).

### Performance
- Profiler (`tests/perf.gd`): draw calls split 3D / shadow / UI, triangles, objects, memory, lights, particles at 5 spots x 3 tiers, and per-effect costs. Baseline and results in `docs/performance.md` (software renderer: counts valid, timings not).
- Character batching: 36 to 29 meshes; draw calls -7 per frame on Low/Medium, -28 on High.
- Settings: 30/60 FPS cap, automatic quality step-down when frames are too slow, on-screen performance overlay for measuring on phones.
- 11 new tests (152 total).

### Android
- Back button no longer quits the game: it opens/closes the pause menu and panels; on the main menu it closes a panel or exits.
- Going to the background (or losing focus) releases held touches, so the player no longer keeps walking after a call or the notification shade. Resume waits on the pause menu.
- Fixed: loading a save from the pause menu stopped the clock and disabled autosave until restart.
- Release signing in CI with your own key from repository secrets (tag `v*`), secret scan on every push, `tools/android/device_check.sh` adb smoke test and a device checklist (`docs/android-testing.md`). Not yet run on a physical device.
- 9 new tests (223 total).

### Architecture
- Workshop and street are separate scene components (`scenes/world/workshop.tscn`, `street.tscn`, `WorkshopArea`, `StreetArea`); `world.gd` shrank from 1,215 to 573 lines. Same geometry: draw calls identical at all 15 profiled spots.
- Interactions are data (`data/interactions/interactions.json`): panels, first-use dialogue, notes, prompt rules, named handlers. Game's hard-coded switch is gone.
- Architecture boundaries are tested: autoload order, managers free of UI/world references, pure model code, UI free of world references. Dependency table in `docs/architecture.md`.
- No save format change; all autoloads unchanged. 9 new tests (214 total).

### Electronics and radio simulation
- DC circuit solver with real device models: resistors, battery internal resistance, capacitors (RC transients), Shockley diodes and LEDs, Ebers-Moll transistors. Clearly marked as gameplay-grade, not engineering-grade (`docs/electronics-sim.md`).
- Multimeter now reads volts (with a realistic 10 MΩ meter load) and amps through any part. Build reports show solved values (LED tester: 31.5 mA, 218 mW in the resistor).
- Radio: selectable receiver bandwidth (12.5 / 25 / 200 kHz), scan in both directions, SINR with adjacent-signal interference, spectrum shows the receiver passband. Default bandwidth keeps all tuned numbers.
- Tower polarisation (vertical / horizontal), multipath fading class and link outage in the network console; the S-meter flutters with fading.
- Fixed a test-only error flood (7,000 "Lambda capture was freed" lines) from safe-area resize hooks outliving their panels.
- 43 new tests (205 total).

### Asset pipeline
- Reusable GLB assets listed in `data/assets/manifest.json`: 6 workshop instruments, 12 electronic components and the engineer with idle/walk/run animations.
- The electronics bench now uses the GLB oscilloscope, bench supply, multimeter, function generator, breadboard and soldering station (falls back to the old boxes if a file is missing). Workshop draw calls -2 to -5, triangles +2.6k.
- Per-category budgets (triangles, surfaces, texture size, file size) checked in CI. Blender conventions in `docs/asset-pipeline.md`.
- 10 new tests (162 total).

### CI
- GitHub Actions on every push: project validation (import, every script compiled, every resource loaded) and the full test suite; logs kept as an artifact; job fails on any failed check or script error.
- Debug APK job (main, manual, or `[build-apk]` in the commit message): unsigned APK plus a copy signed with a per-run throwaway key.

## 0.2.0: Realistic graphics (2026-12-11)

- Physically based materials: 12 generated tileable texture sets (albedo, normal, ORM) on everything in the world, with world-space triplanar mapping.
- New lighting: night sky with city glow for ambient light and reflections, AgX tonemapping, height fog, neon-tuned glow, colour grading, sodium spot street lamps.
- Wet street: rain makes surfaces darker and glossier, lamps and neon signs reflect on the ground, rain splashes, lens rain and lightning flash on High.
- Far more detail: window frames, lit windows with blinds, ledges, AC units, fire escape, billboard, overhead cables, kerbs, drains, litter, traffic light, steam, and a cluttered workshop with light shafts and dust.
- Rebuilt vehicles (van, wrecked sedan, parked hatchback) and a new, realistically proportioned engineer with knee and elbow joints.
- Performance: vertex-colour batching and High-only shadows. Medium now uses roughly a third to half of the draw calls of 0.1.0.
- Screenshot runner can render any quality tier (`SL_QUALITY`).

## 0.1.0: Milestone 1, vertical slice (2026-12-11)

- Chapter 1 "The Silence" is playable from start to finish: 7 main missions and 2 side missions.
- Workshop with 10 interactive stations, and a street with lootable containers, a wrecked car and a cell tower.
- Electronics bench with guided and advanced assembly, fault diagnosis and a multimeter. Three blueprints: LED tester, FM receiver, Yagi antenna.
- Signal simulator (log-distance path loss, obstacles, weather, noise, directional antennas) driving the radio, the network console and links.
- Live procedural radio audio, spectrum analyser and frequency scanning.
- Power grid, weather, survival stats and a 20-tech research tree.
- Autosave plus 3 manual save slots, with versioning, checksums and backup recovery.
- Touch controls, settings, wardrobe, pause and credits.
- 81 automated tests and a screenshot runner.
- Android export preset and a signed debug APK.
