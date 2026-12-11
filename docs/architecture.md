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

- `world.gd` (`World`): the coordinator. It owns the environment, lighting, rain, quality tiers, power and flag reactions, static batching, and the shared build helpers (`mat`, `box`, `cyl`, `omni`, `label3d`, `emissive`, `add_interactable`). It adds the two area scenes and calls `build(world)` on each.
- **Area scenes** (`scenes/world/*.tscn` + `scripts/world/areas/`):
  - `workshop.tscn` → `WorkshopArea`: electronics bench (GLB equipment, see [asset-pipeline.md](asset-pipeline.md)), component storage, comm lab, network console, power station, research station, living corner.
  - `street.tscn` → `StreetArea`: buildings, store, signs, vehicles, the cell tower and its cabinet, street props.
  Each area is a separate scene file, so authored nodes can be added in the editor under its root; they are batched by `World._merge_static` like the procedural geometry. Power- and flag-driven state (lights, screens, LEDs, tower beacon) stays in `World`, which the areas register into.
- `interactable.gd`: the prompt, highlight and quest marker for anything usable. What it *does* is data (below).
- `interaction_registry.gd` (`InteractionRegistry`): loads `data/interactions/interactions.json`.
- `city_map.gd`: the 2 km city used by the signal model (obstacles, ridge, interference zones, water, roads) and the network console's map coordinates.
- `player.gd`, `player_model.gd`, `follow_camera.gd`, `camera_math.gd`, `touch_gestures.gd`: character, model and orbit camera (see [controls.md](controls.md)).
- `loot_tables.gd`: container contents, wrecked-car salvage, starting storage, readable notes.

## Interactions are data

`data/interactions/interactions.json` says what each interactable does:

```json
"network_console": {"action": "panel", "panel": "network", "args": {"console": true}},
"comm_lab": {"action": "panel", "panel": "radio",
  "first_use": {"until_flag": "radio_inspected", "dialogue": "old_radio", "sfx": "radio_static"},
  "prompts": [{"unless_flag": "radio_inspected", "text": "Inspect old radio"}, {"text": "Use radio"}]},
"cot": {"action": "handler", "handler": "rest"}
```

- `panel` opens a GameUI panel (optional `args`, a journal `note` read on first use).
- `handler` calls a named method in `Game.handlers()` for multi-step logic (rest, car salvage, tower repair).
- Loot containers need no entry: anything in `LootTables.CONTAINERS` is a `container`.
- `prompts` are flag rules, first match wins. Prompts that need more than flags (the tower, container contents) stay in `Game._setup_prompts`.

`Game.run_interaction(id)` executes a definition. `InteractionRegistry.validate()` cross-checks the data against the placed interactables, `GameUI.PANELS`, the handlers, notes and dialogues; the test suite fails on any problem.

**Adding a station:** place it in the area script with `_w.add_interactable("id", "Prompt", pos)`, add an entry to the JSON, and (only if it needs custom logic) a handler in `Game`.

## Layers and boundaries

```
UI (scripts/ui)  ──reads/calls──▶  Managers (autoloads)  ◀──calls──  World + Game (scripts/world, game.gd)
       ▲                                │      ▲                              │
       └────────── EventBus signals ◀───┘      └── pure models: circuit/, radio/, camera_math, mesh_kit
```

Enforced by `test_architecture` in the suite:

- Autoload names and order are fixed (saves and boot depend on them).
- Autoload managers never reference UI or world classes; they notify through `EventBus`.
- Pure model code (`DeviceModels`, `DCSolver`, `RFMath`, `CameraMath`, `TouchGestures`, `MeshKit`) references no autoloads, so it is unit-testable and reusable.
- UI scripts never reach into `World`, the areas or `Game`.

Manager dependencies today (calls, not ownership):

| Manager | Uses |
|---|---|
| GameState | AudioManager, EventBus |
| InventoryManager | GameState, ResourceManager, Data, AudioManager, EventBus |
| ResourceManager | GameState, NetworkManager (tower load), AudioManager, EventBus |
| ResearchManager | GameState, InventoryManager, ResourceManager, Data |
| WorkshopManager | GameState, InventoryManager, Data |
| SignalSimulator | ResourceManager (weather) |
| NetworkManager | GameState, ResourceManager, ResearchManager, SignalSimulator, Data |
| QuestManager | most managers (evaluates objectives), SaveManager (autosave) |
| DialogueManager | GameState, Data |
| SaveManager | every stateful manager (`get_save_data` / `load_save_data`) |

ResourceManager and NetworkManager call each other (tower power draw vs. tower online); both only read state, so load order does not matter between them.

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
