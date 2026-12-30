# Architecture

Signal Lost is a single Godot 4.6 project written in GDScript. Game logic lives in autoload singletons. Content is data: Godot `Resource` files in `data/`. The world and UI are built in code, so there are very few `.tscn` files to maintain.

## Boot flow

`scenes/main.tscn` runs `scripts/main.gd`. It shows the main menu (`scripts/ui/main_menu.gd`). When you start or load a game, it creates the `Game` controller (`scripts/game.gd`). The Game controller builds the `World` (`scripts/world/world.gd`), the `Player`, the `FollowCamera` and the `GameUI` (HUD + panels).

## Autoloads (load order matters)

| Autoload | File | Responsibility |
|---|---|---|
| EventBus | `scripts/autoload/event_bus.gd` | Global signals (power_changed, power_tick, objective_changed, toasts, inventory_changed, ...) so systems never hold references to each other's UI. |
| Data | `scripts/autoload/data_registry.gd` | Loads every `.tres` in `data/` (items, blueprints, missions, techs, characters, dialogues, locations) by id. Uses `ResourceLoader.list_directory`, so it also works in exported builds. |
| Settings | `scripts/autoload/settings.gd` | Player settings in `user://settings.cfg`, kept separate from saves. |
| AudioManager | `scripts/autoload/audio_manager.gd` | Music/SFX/Ambient buses, SFX voice pool, music crossfades, ambience layers. |
| GameState | `scripts/autoload/game_state.gd` | Story flags, journal, trust, stats, skills (XP), cosmetics, world clock (1 real second = 1 game minute). |
| InventoryManager | `scripts/autoload/inventory_manager.gd` | Bag (12 slots + 2 per exploration level) and workshop storage. Consuming takes from the bag first, then storage. |
| ResourceManager | `scripts/autoload/resource_manager.gd` | Battery, solar, breaker and loads; weather cycle; survival decay (health, energy, food, water). Emits `power_tick` every second and `power_changed` only when the state changes. |
| ResearchManager | `scripts/autoload/research_manager.gd` | Tech tree state, costs, requirements, unlocks and multipliers. |
| WorkshopManager | `scripts/autoload/workshop_manager.gd` | Devices built, installed devices, partial assemblies on the bench. |
| SignalSimulator | `scripts/autoload/signal_simulator.gd` | RF propagation and link budgets. See [signal-model.md](signal-model.md). |
| NetworkManager | `scripts/autoload/network_manager.gd` | Tower configuration (antenna, bearing, mast height, TX power), link analysis, established links, the signals the radio can hear. |
| QuestManager | `scripts/autoload/quest_manager.gd` | Missions with sequential objectives (flag, item, build, research, link), rewards, and autosave requests. |
| DialogueManager | `scripts/autoload/dialogue_manager.gd` | Dialogue queue, choices, flags, journal entries, trust changes. Sets `dlg_<id>` when a dialogue finishes. |
| SaveManager | `scripts/autoload/save_manager.gd` | Slots, versioning, checksums, atomic writes. See [save-system.md](save-system.md). |
| UIManager | `scripts/autoload/ui_manager.gd` | Small helper for toasts and the active UI root. |

Each stateful manager exposes `get_save_data()` and `load_save_data(dict)`. SaveManager calls them in a fixed order (research before power, so research multipliers apply before battery values load).

## World (`scripts/world/`)

- `world.gd`: builds the workshop interior (stations: electronics bench, component storage, comm lab, network console, power station, research station, cot, locker, supply shelf, bench drawer) and the street (van, wrecked car, store, dumpster, rubble, lamps, burn barrel, neon signs, cell tower and cabinet, rain particles). Static geometry is merged per material into 12 m cells with `SurfaceTool` to keep draw calls low on mobile.
- `city_map.gd`: the 2 km city used by the signal model (obstacles with height and loss, Kestrel Ridge, interference zones, water, roads). It also defines map coordinates for the network console.
- `interactable.gd`: an `Area3D` with a prompt and a marker. `game.gd` dispatches interactions by id.
- `player.gd`, `player_model.gd`, `follow_camera.gd`: character controller (joystick or keyboard, run toggle, headlamp, footsteps), primitive character model with cosmetics, smoothed follow camera.
- `loot_tables.gd`: container contents, wrecked-car salvage, starting storage, readable notes.

## UI (`scripts/ui/`)

`ui_theme.gd` is the design system: colors, fonts, panel styles, and helpers such as `button`, `label` and `vbox`. Every panel extends `GamePanel` (`game_panel.gd`). `game_ui.gd` owns the HUD and opens panels by name:

| Panel | File |
|---|---|
| Electronics bench | `bench_panel.gd` + `board_view.gd` |
| Communication lab (radio) | `radio_panel.gd` + `spectrum_view.gd` |
| Network console | `network_panel.gd` + `map_view.gd` |
| Power station | `power_panel.gd` |
| Research station | `research_panel.gd` |
| Backpack / missions / journal / character | `inventory_panel.gd` |
| Containers, storage | `container_panel.gd`, `storage_panel.gd` |
| Wardrobe | `wardrobe_panel.gd` |
| Dialogue | `dialogue_box.gd` |
| Settings, save slots, pause, workshop menu, credits | `settings_panel.gd`, `save_slots_panel.gd`, `pause_panel.gd`, `workshop_menu_panel.gd`, `credits_panel.gd` |

Panels rebuild only when the data they show changes (signature checks), not every frame or power tick.

## Performance budget

- GL Compatibility renderer, so it runs on older Android GPUs.
- About 350 draw calls in the street at Medium quality (measured on a software renderer).
- Interior meshes do not cast shadows. The ground is tiled because the Compatibility renderer caps lights per object. Emissive materials are shared.
- The Low quality setting disables shadows and particles.

## Chapters 3 to 6

`Saga` (`scripts/systems/saga.gd`) is a static class that holds the chapter flow, puzzles and endings, with no state of its own. `SatPass` and `HfBand` are the satellite and short wave models. `game.gd` opens the matching screen when the player uses a story site, and `DistrictWorld.refresh_story_sites` places those sites.
