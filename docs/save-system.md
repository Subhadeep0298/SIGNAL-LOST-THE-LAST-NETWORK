# Save system

`scripts/autoload/save_manager.gd`

## Slots

`auto`, `1`, `2`, `3`, stored at `user://saves/slot_<id>.json`.

- **Autosave**: on a timer (Settings, 1 to 15 minutes, default 3), after mission rewards, when resting, and when Android sends the app to the background.
- **Manual**: from the pause menu, or by resting at the cot.

## File format (version 2)

```json
{
  "version": 2,
  "game": "signal_lost",
  "meta": { "player_name": "...", "chapter": 1, "mission": "...", "play_time": 0, "clock": "...", "timestamp": 0, "date": "..." },
  "payload": "<JSON string of every manager's save data>",
  "checksum": "<sha256 of payload>"
}
```

## Corruption resistance

1. Write to `slot_X.json.tmp`.
2. Read it back and validate the JSON and checksum.
3. Move the previous save to `slot_X.json.bak`.
4. Rename the temporary file into place.

When loading, if the main file is missing, unreadable or fails its checksum, the backup is loaded automatically. The test suite corrupts a save on purpose to check this.

## Versioning

`_migrate(version, data)` upgrades older payloads. Version 1 saves are migrated to version 2 on load. Version 3 (0.4.0) adds an `npcs` section (survivors met and recruited, story decisions, trader stock and credit, daily gifts); version 2 saves get an empty one, so they load with nobody recruited and every survivor where the story puts them. Since 0.5.0 the `world` section also has `area` (`home` or a district id) and `unlocked_districts`; saves without them start at the workshop with nothing announced. Since 0.6.0 the `workshop` section also has `labs`, `equipment`, `projects`, `packs`, `shed` and `shed_prev`, there is a `contracts` section (`offers`, `offers_day`, `active`, `completed`), and `world.in_labs` says the player is in the lab annex; older saves get empty labs and an empty board. Since 0.7.0 there is an `rf` section (scanner settings, recordings, identified signals and bearings); saves without it load with default settings and nothing recorded. Since 0.8.0 there is a `net` section (the hub, every network node's condition, fault, battery, upgrades, power and channel, and the simulation clock); saves without it load with no network, and damaged values are clamped. 0.9.0 adds no section: restorations are `restored_<id>` flags, the shelter pantry day is `world.shelter_pantry_day`, and the weather can now also be `fog` or `wind` (unknown values load as rain). 0.10.0 changes `game.skills` to six keys (`electronics`, `rf`, `power`, `networking`, `exploration`, `repair`); a save with the old `engineering` and `communication` keys is split on load with every total kept. The `workshop` section gains `crew`, `auto_hour`, `auto_log` and `auto_stats`; older saves start with nobody on a routine. 0.11.0 adds no section: Chapter 2 is missions, `c2_*` flags, the story decisions `quorum` and `harbor_told`, and `world.c2_wheels` (bad values are ignored); older saves load with Chapter 2 not started. When you add fields, bump `SAVE_VERSION` and add a migration step. Managers must also tolerate missing keys by falling back to defaults.
