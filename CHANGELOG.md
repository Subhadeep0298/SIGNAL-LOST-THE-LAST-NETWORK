# Changelog

## 0.2.0: Fixes and polish (2026-12-12)

Bugs fixed
- Pause now really pauses: the clock, hunger, thirst, weather and the world stop while the pause menu is open, and music dips. Settings or Save/Load opened from the pause menu go back to it.
- The Yagi antenna could be built without its mechanical parts. Builds now check and take every material, once.
- A mission started by another mission ignored objectives you had already done (for example a receiver built early) until something else happened. It now picks them up straight away.
- Tapping Continue twice on the chapter card started the intro twice and saved twice.
- Leaving the game for the menu or reloading a save sometimes silenced the next screen's ambience.
- Rain and wind sounds no longer depend on which scene set them last, and quit no longer saves twice.
- Removed an engine error on the electronics bench when the board was small (font size 0).

Gameplay and controls
- Objective compass: an arrow at the screen edge points to the next objective with its distance, and a distance tag sits over nearby markers.
- Floating touch joystick: touch anywhere in the lower left to move, with a dead zone and no stuck movement when a panel opens.
- Running needs a breather: when energy runs out you can't sprint again until it recovers a little.
- Warnings when food, water or health run low, and the low bars pulse.
- Story items now ask before you discard them and say what they are needed for. Deleting a save slot asks for a second tap.
- Keyboard: 1 to 4 pick dialogue replies, E or Space continue the chapter card, I, Tab and M close the panel they opened.
- The chapter complete card shows your stats (play time, devices built, techs, journal entries, link quality).

Look, sound and speed
- Panels slide in instead of only fading.
- Autosaves show as a quiet "Saved" line instead of a popup over the action.
- Ambience is muffled and quieter indoors, and follows the weather and power.
- Crossfades between music tracks no longer cut out when tracks change quickly; repeated identical sounds in the same instant are merged.
- The electronics bench draws its grid in one batch: about half the draw calls (1031 to 544).
- 16 new automated tests (97 in total).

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
