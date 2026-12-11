# SIGNAL LOST: THE LAST NETWORK

Milestone 1: vertical slice (Chapter 1, "The Silence"), now with realistic graphics (0.2.0). Android-first, Godot 4.6, GDScript, GL Compatibility renderer, landscape.

## Run it

- Desktop: install Godot 4.6.x (standard build). Open `project.godot` in the editor and press F5, or run `godot --path .`.
- Android: build the APK with the included export preset (see [docs/android-build.md](docs/android-build.md)), or install a prebuilt debug APK (arm64, Android 7+). Debug APKs are signed with a throwaway key, for testing only.
- Build your own APK: Editor > Project > Export > Android (preset included). You need the Android SDK (build-tools + platform-tools), Java 17+, and Godot 4.6.1 export templates.

## Controls

| Action | Touch | Keyboard |
|---|---|---|
| Move (relative to the camera) | left virtual joystick | WASD / arrows |
| Look around | swipe on empty screen | right-drag, Q / R |
| Zoom | pinch | wheel, + / - |
| Run | RUN button (toggle) | Shift |
| Interact | context button bottom right | E / Space |
| Backpack, missions, journal | Bag | I / Tab |
| City map / network console | Map | M |
| Workshop menu | Workshop | (button) |
| Pause, settings, save/load | II | Esc / P |

## Chapter 1 walkthrough (what the slice contains)

1. The Silence: wake in the workshop, connect solar, close the breaker in the power station.
2. Dead Air: inspect the old radio, research Basic Circuits, build the LED Continuity Tester on the electronics bench.
3. Parts Run: go outside, loot the van, store, dumpster and rubble; salvage the wrecked car radio with the toolkit.
4. The Receiver: research Radio Receivers, assemble the 10-part FM receiver (guided or advanced mode, with fault diagnosis and a multimeter).
5. Voices in the Static: scan in the communication lab. Find the mystery carrier (104.3 MHz) and a garbled Harbor voice (98.6 MHz).
6. Height Matters: repair the cell tower cabinet (fuse + copper wire), bring it online.
7. First Connection: research Antenna Theory, build the 3-element Yagi, mount it at 25 m, aim it at Harbor in the network console and call them. Chapter complete.

Side missions: Supplies (survival loop) and Recordings (story notes).

## Graphics

Physically based materials (12 generated texture sets), a night sky with city glow, AgX tonemapping, fog, neon glow, sodium street lamps, wet-street reflections, rain splashes and lens rain, detailed facades, vehicles, workshop clutter and a jointed character. Three quality tiers. See [docs/graphics.md](docs/graphics.md).

## Systems

- Signal simulator (`scripts/autoload/signal_simulator.gd`): log-distance path loss with a terrain-dependent exponent, knife-edge obstacle loss along the path (buildings, Kestrel Ridge), weather fade, interference zones, thermal noise floor, antenna gain and directional pattern, Pr = Pt + Gt + Gr - PL, SNR quality bands. The numbers are tuned so the omni antenna fails and only an aimed Yagi at 25 m closes the Harbor link.
- Circuit builder (`scripts/circuit/circuit_builder.gd`): netlist evaluation with union-find. Detects missing parts, wrong parts, reversed polarity, open nets and shorts, and gives a symptom plus engineering explanation. Multimeter reads node voltages.
- Live radio audio: noise, morse-like carrier and voice-like modulation generated in real time and shaped by SNR.
- Power: battery (1200 Wh), solar with weather, breaker, loads (lights, bench, comms, tower + TX power).
- Survival: health, energy, food, water; rest at the cot; pass out if energy runs out.
- Inventory: limited bag (grows with exploration skill), workshop storage, rarity, item details.
- Research tree: 20 techs in 5 branches (Chapter 1 techs playable, later ones chapter-locked).
- Network console: coverage heat map, interference overlay, tower antenna/bearing/height/power, link budget breakdown.
- Saves: autosave + 3 manual slots, versioned JSON with SHA-256 checksum, atomic write (temp, validate, backup, rename), automatic fallback to backup on corruption, migration from v1.
- Settings: music/SFX/ambient volume, graphics quality (Low/Medium/High), touch controls on/off, guided or advanced assembly, camera shake, text speed, autosave interval.
- Cosmetics: wardrobe (cosmetic only, no monetization hooks in the story path).

## Documentation

- [Architecture](docs/architecture.md): autoloads, world, UI, performance budget
- [Signal model](docs/signal-model.md): the link budget and tuned Chapter 1 numbers
- [Circuit builder](docs/circuit-builder.md): blueprints, netlist evaluation, faults
- [Electronics simulation](docs/electronics-sim.md): device models, DC solver, multimeter, what is simplified
- [Save system](docs/save-system.md): slots, format, corruption recovery, migrations
- [Content and data](docs/content-and-data.md): how to add items, missions and techs
- [Android build](docs/android-build.md): exporting APKs and release signing in CI
- [Android testing](docs/android-testing.md): lifecycle tests, adb device check, manual device checklist
- [Camera and controls](docs/controls.md): orbit camera, multitouch, settings
- [Mobile UI](docs/mobile-ui.md): safe areas, touch targets, interface size, layout audit
- [CI](docs/ci.md): GitHub Actions validation, tests, logs and debug APK
- [Asset pipeline](docs/asset-pipeline.md): GLB equipment, components and character, budgets, Blender conventions
- [Performance](docs/performance.md): profiler, baseline numbers, what changed and what was measured
- [Testing](docs/testing.md): test suite, screenshots, tuning table
- [Changelog](CHANGELOG.md)

![Screenshots](docs/screenshots/overview.png)

## Project structure

```
project.godot, export_presets.cfg, icon.svg
scenes/main.tscn              entry scene (menu <-> game)
scripts/main.gd, game.gd      app flow and gameplay controller (interactions)
scripts/autoload/             EventBus, Data, Settings, AudioManager, GameState, InventoryManager,
                              ResourceManager, ResearchManager, WorkshopManager, SignalSimulator,
                              NetworkManager, QuestManager, DialogueManager, SaveManager, UIManager
scripts/data/                 Resource classes: ItemData, BlueprintData, MissionData, TechData,
                              CharacterData, DialogueData, LocationData
scripts/circuit/              CircuitBuilder
scripts/world/                World builder, player, camera, city map, interactables, loot tables
scripts/ui/                   theme, HUD, joystick, all panels (bench, radio, network, power,
                              research, inventory, storage, wardrobe, settings, saves, dialogue)
data/                         generated .tres resources (items, blueprints, missions, techs,
                              dialogues, characters, locations)
assets/audio/                 procedurally generated WAV sfx, ambience and music
assets/textures/              generated PBR texture sets (albedo, normal, ORM)
assets/models/                reusable GLB equipment, components and character (manifest in data/assets/)
tools/assets/                 GLB exporter and budget validator
tools/build_data.gd           regenerates everything in data/
tools/gen_audio.py            regenerates assets/audio (Python + numpy)
tools/gen_textures.py         regenerates the PBR textures in assets/textures (numpy + Pillow)
tools/android/v2sign.py       minimal APK v2 signer used for the debug APK
tests/                        automated test suite and screenshot runner
docs/                         technical documentation and screenshots
```

## Tests

```
godot --headless --path . --script res://tests/run_tests.gd
```

152 checks: data integrity, circuit faults, signal budgets (omni fails, aimed Yagi passes, misaimed Yagi fails, low mast fails), save/load including corruption recovery, a complete Chapter 1 playthrough driven through the real UI, every panel opening, save/reload of the finished chapter, the camera and multitouch controls, and a mobile layout audit at 16:9, 19.5:9 and 20:9.

Screenshots (needs a display or xvfb):
```
xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 --script res://tests/screenshots.gd
```

Regenerate data after editing `tools/build_data.gd`:
```
godot --headless --path . --script res://tools/build_data.gd
```

## Known limitations

- Not yet tested on a physical Android device; performance was measured on a software renderer (about 85 to 155 draw calls at Medium, about 420 at High). Use Low on weak phones and High only on recent flagships.
- The debug APK is signed with a throwaway key. Use your own keystore for anything you distribute.
- Graphics are realistic-leaning but fully procedural (generated PBR textures on built-up shapes). There are no hand-modelled or scanned assets, no real-time reflections (wet-street reflections are faked), and no ambient occlusion beyond the texture maps, because the Compatibility renderer does not offer them. No voice acting.
- Only Chapter 1 is playable. Chapters 2 to 5 techs and locations exist as data and are locked.
- No localisation yet (English only). No cloud saves.
- Monetization (cosmetic store) is not implemented; the wardrobe has free cosmetics only.
