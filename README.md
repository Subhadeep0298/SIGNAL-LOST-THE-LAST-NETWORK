# SIGNAL LOST: THE LAST NETWORK

The complete story, Chapters 1 to 6 with four endings. Android-first, Godot 4.6, GDScript, GL Compatibility renderer, landscape.

![Workshop street at night](docs/screenshots/v4_street.jpg)

Version 4.0 uses the painted art, portraits, Field Guide and Night Shift from Astra's Afterlight 3.0 edition. See [docs/graphics.md](docs/graphics.md).

## Run it

- Desktop: install Godot 4.6.x (standard build). Open `project.godot` in the editor and press F5, or run `godot --path .`.
- Android: build the APK with the included export preset (see [docs/android-build.md](docs/android-build.md)), or install a prebuilt debug APK (arm64, Android 7+). Debug APKs are signed with a throwaway key, for testing only.
- Build your own APK: Editor > Project > Export > Android (preset included). You need the Android SDK (build-tools + platform-tools), Java 17+, and Godot 4.6.1 export templates.

## Controls

| Action | Touch | Keyboard |
|---|---|---|
| Move | touch anywhere in the lower left and drag (floating joystick) | WASD / arrows |
| Look around | swipe the right of the screen | right mouse drag, Q / R |
| Zoom | pinch | wheel, + / - |
| Run | RUN button (toggle) | Shift |
| Interact, continue dialogue | context button bottom right | E / Space |
| Pick a dialogue reply | tap the reply | 1 to 4 |
| Backpack, missions, journal | Bag | I / Tab (press again to close) |
| City map / network console | Map | M (press again to close) |
| Workshop menu | Workshop | (button) |
| Pause, settings, save/load | II | Esc / P |

The pause menu really pauses: the clock, hunger, thirst and weather stop until you resume. An orange arrow at the screen edge points to the current objective when it is off screen.

## Chapter 1 walkthrough (what the slice contains)

1. The Silence: wake in the workshop, connect solar, close the breaker in the power station.
2. Dead Air: inspect the old radio, research Basic Circuits, build the LED Continuity Tester on the electronics bench.
3. Parts Run: go outside, loot the van, store, dumpster and rubble; salvage the wrecked car radio with the toolkit.
4. The Receiver: research Radio Receivers, assemble the 10-part FM receiver (guided or advanced mode, with fault diagnosis and a multimeter).
5. Voices in the Static: scan in the communication lab. Find the mystery carrier (104.3 MHz) and a garbled Harbor voice (98.6 MHz).
6. Height Matters: repair the cell tower cabinet (fuse + copper wire), bring it online.
7. First Connection: research Antenna Theory, build the 3-element Yagi, mount it at 25 m, aim it at Harbor in the network console and call them. Chapter complete.

Side missions: Supplies (survival loop) and Recordings (story notes).

## Survivors (0.4)

Five survivors live on your street, each with a personality, background, skills, barks and branching conversations that remember what you said:

- Ravi Menon, trader (at the burn barrel): barter with credit, prices improve with trust, and a job hunting chips for Harbor.
- Bill Okoye, retired bus driver (bus stop): bring a 9 V battery for his radio and learn where the shelters are.
- Tomas Varga, mechanic (arrives when the workshop has power): rebuild his tool kit, recruit him, and he repairs the fallen power line so the street feeds 45 W into your battery day and night.
- Asha Rao, engineering student (arrives after your first build): recruit her once you know semiconductors; builds give 25% more XP and she strips circuit board scrap into parts.
- Sam Achebe, radio operator (arrives after Chapter 1): recruit him for +1.5 dB receiver sensitivity.

Recruits move into the workshop. The People tab in the Field Kit shows everyone you've met, how they feel about you, what it takes to recruit them, and lets you give one gift a day.

## Districts (0.5)

The city travel map (route board by the bus stop, the Workshop menu, or any district's exit sign) takes you to ten districts. Walking costs game time and energy, and only the district you're in is built, so it stays light on a phone.

- Maple Row and Lamington Electronics Market are open from the start; the others unlock as the story moves (workshop power, Bill's radio, meeting Asha, the tower, a telescope log, a bunker keycard, finishing Chapter 1).
- Every district has containers to search, notes about what happened there and a hidden stash. The substation's live transformers hurt, the relay's wind tires you, and the bunker is dark.
- New survivors: Leila (medic, St. Agnes Hospital), Noor (explorer, Kestrel University) and Elena (leader and trader, Railyard Camp), each with a side job and a recruit perk.

## Lab annex and contracts (0.6)

Once the workshop has power, the hatch in the floor leads to the lab annex. Set up four rooms, install instruments that improve the radio, tower, batteries and storage, and design or repair circuits on a simulated bench with drawn schematics. The contract board (workshop and annex) offers jobs from the survivors at three difficulty levels. See `docs/labs-and-contracts.md`.

## Radio investigation (0.7)

Ask Sam about odd signals to get the direction finding kit. The field scanner covers FM, VHF and UHF with filters, a spectrum and waterfall, recording and identification, and a directional antenna. Take bearings from different districts to locate a transmitter on the city map, then go and find it. Three hunts are included. See `docs/radio-investigation.md`.

## Communication network (0.8)

Once the tower is repaired, install a backbone radio at the workshop and build relays, repeaters and settlement nodes across the city. Plan channels, manage solar power and batteries, keep nodes serviced and repair faults on site. Connected settlements send supplies daily, five contracts pay for the work, and a regional network opens the Harbor Docks. See `docs/communication-network.md`.

## Day, night and restoration (0.9)

The clock now drives sunrise, daylight, sunset and night. Fog slows walking, gales keep you off masts, and dark streets make night walks tiring. Restore your street lights, start a community radio station, repair the Eastside substation feeder and reopen the Maple Row shelter, and see each change in the world. See `docs/world-and-weather.md`.

## Skills and automation (0.10)

Six skill areas (electronics, RF, power, networking, exploration, repair) whose levels unlock new things to do, and five workshop routines that recruited specialists run for you once you have the skill and equipment behind them: charging, sorting, power monitoring, network monitoring and maintenance. See `docs/automation-and-skills.md`.

## Chapter 2: FIRST CONNECTION (0.11)

An optional storyline once Chapter 1 is done: data bursts ride on the 104.3 carrier. Log them in three districts, crack the four digit cipher, hear survivor groups who disagree about what it means, and decide whether to relink the city or keep it islanded. The choice changes power, the network, supplies and who trusts you. See `docs/chapter2-story.md`.

Part two, "The Other Eight" (0.12), follows the choice: deal with its aftermath, crack a second message from node five, then aim the tower east at dawn to reach Rivermouth, which sends a parcel of parts every morning afterwards.

## Chapters 3 to 6 (1.0)

The rest of the story, started from Workshop menu > The Lantern file once Chapter 2 is done:

- **Chapter 3, DEAD FREQUENCIES**: hunt copies of the carrier on three bands, find the Cinder Hill earth station and track a satellite by hand.
- **Chapter 4, THE NETWORK**: run a council, share out twelve channels and reach other cities by short wave.
- **Chapter 5, THE SOURCE**: get into Meridian Level B, bring its power up in the right order and piece together the night of the blackout.
- **Chapter 6, LAST TRANSMISSION**: cross to node one and send one message. Four endings, each with its own epilogue and lasting effect.

There are three new districts, three new builds, three side stories and six hidden recordings. See `docs/chapters3-6-story.md` (full spoilers).

## Supply respawn (0.12)

Searched containers fill up again 12 in-game hours after you empty them, so parts never run out however much you build. Rare stashes take twice as long. Change the rate or turn it off in Settings (Off, Slow 24 h, Normal 12 h, Fast 6 h).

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
- [Labs and contracts](docs/labs-and-contracts.md): lab rooms, the circuit solver, projects and the contract board
- [Radio investigation](docs/radio-investigation.md): bands, filters, recording, direction finding and the signal hunts
- [Communication network](docs/communication-network.md): nodes, the radio model, routing, power, wear, contracts and the Harbor docks
- [Day, night, weather and restoration](docs/world-and-weather.md): the day cycle, fog and wind, and the four restoration projects
- [Skills and automation](docs/automation-and-skills.md): the six skills and their abilities, the crew routines and how old saves are split
- [Chapter 2 story](docs/chapter2-story.md): the encrypted transmission, the survivor groups, the decision and what it changes
- [Chapters 3 to 6 story](docs/chapters3-6-story.md): missions, puzzle solutions and endings (spoilers)
- [Save system](docs/save-system.md): slots, format, corruption recovery, migrations
- [Content and data](docs/content-and-data.md): how to add items, missions and techs
- [Android build](docs/android-build.md): exporting and signing APKs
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
scripts/world/                World builder, procedural surfaces (surface_kit.gd), player, camera, city map, interactables, loot tables
scripts/ui/                   theme, HUD, joystick, all panels (bench, radio, network, power,
                              research, inventory, storage, wardrobe, settings, saves, dialogue)
data/                         generated .tres resources (items, blueprints, missions, techs,
                              dialogues, characters, locations)
assets/audio/                 procedurally generated WAV sfx, ambience and music
assets/fonts/                 Rajdhani display font (SIL Open Font License)
tools/build_data.gd           regenerates everything in data/
tools/story_data.gd           Chapters 3 to 6 content, used by build_data.gd
tools/gen_audio.py            regenerates assets/audio (Python + numpy)
tools/android/v2sign.py       minimal APK v2 signer used for the debug APK
tests/                        automated test suite and screenshot runner
docs/                         technical documentation and screenshots
```

## Tests

```
godot --headless --path . --script res://tests/run_tests.gd
```

804 checks (`tests/run_all.sh` runs all 18 suites in parallel): data integrity, circuit faults, signal budgets (omni fails, aimed Yagi passes, misaimed Yagi fails, low mast fails), save/load including corruption recovery, a complete Chapter 1 playthrough driven through the real UI, every panel opening, save/reload of the finished chapter, and regression checks for the 0.2 fixes (pause, build costs, mission chaining, discard protection, objective compass) the 0.3 visuals (procedural surfaces, wet streets, quality settings), the 0.4 survivors (dialogue branches and locked choices, side missions, recruiting and its effects, trading, gifts, saves and older saves, survivors in the world), and the 0.5 districts (travel costs and unlocks, every district built and searched, notes and stashes, hazards, the new survivors, saving inside a district and older saves), and the 0.6 labs (the circuit solver on known circuits, which choices pass every project, every repair fault, room and equipment effects, contracts, saves, and walking into the annex), and the 0.7 radio investigation (filter and interference maths, FM matching the Chapter 1 radio, recording and identifying, sweeps, triangulation, all three hunts from start to finish, saves, and the scanner and map in the running game), and the 0.8 network (channel planning and hidden transmitters, routing and congestion, power overnight, wear and repairs, supplies, contracts, saves, node sites in every district and the Harbor docks), and the 0.9 world (the day palette and its smoothness, fog, wind and night effects, every restoration project and its effect in the world, and the sky not re-baking needlessly), and the 0.10 skills and automation (old skill names and levels, splitting an old save, every ability, every routine with its unlocks, staffing, timing and catch-up, saves, and the Crew and skills screen), and the 0.11 Chapter 2 story (the untouched Chapter 1, burst logging, the cipher, reaching each group, both outcomes and their effects, saves mid-chapter and older saves), and the 0.12 additions (containers refilling on time, never piling up, the setting, both aftermath routes, the node five cipher, the dawn carrier, the daily parcel and 0.11 saves gaining part two), and every conversation played down each branch with the real box checked on screen (0.12.1).

Screenshots (needs a display or xvfb):
```
xvfb-run -a godot --fixed-fps 60 --path . --rendering-driver opengl3 --resolution 1280x720 --script res://tests/screenshots.gd
```

Regenerate data after editing `tools/build_data.gd`:
```
godot --headless --path . --script res://tools/build_data.gd
```

## Known limitations

- Not yet tested on a physical Android device; performance was measured on a software renderer (about 350 draw calls in the street at Medium quality). Use Low quality on weak phones.
- The debug APK is signed with a throwaway key. Use your own keystore for anything you distribute.
- Art is stylised primitives and procedural audio, not final assets. No voice acting.
- No localisation yet (English only). No cloud saves.
- Monetization (cosmetic store) is not implemented; the wardrobe has free cosmetics only.
