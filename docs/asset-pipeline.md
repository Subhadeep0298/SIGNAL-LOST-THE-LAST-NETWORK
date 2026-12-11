# Asset pipeline

Reusable 3D assets are GLB files listed in `data/assets/manifest.json`. The game loads them through `AssetLibrary`; each has a triangle, surface, texture and file-size budget that CI enforces.

![Bench equipment and the baked engineer](screenshots/24_bench_assets.png)

## What is in it (0.3.0)

| Category | Assets | Source | Typical size |
|---|---|---|---|
| Equipment | oscilloscope, bench_psu, multimeter, function_generator, soldering_station, breadboard | `scripts/assets/equipment_models.gd` | 250 to 1,170 triangles, 1 surface |
| Components | resistor, ceramic_cap, electrolytic_cap, led_red, diode, transistor_npn, battery_9v, toggle_switch, tuning_coil, variable_cap, speaker, telescopic_antenna | `scripts/assets/component_models.gd` | 60 to 340 triangles, 1 surface, real-world size |
| Character | engineer, with idle / walk / run animations (30 FPS) | `scripts/assets/character_baker.gd` (bakes `PlayerModel`) | 4,836 triangles, 10 surfaces (one per joint) |

The six equipment assets replace the plain boxes on the electronics bench. The components and the engineer are ready for later chapters (inventory previews, building on the breadboard, NPC survivors); they are not placed in the world yet. The player keeps the procedural `PlayerModel`, because cosmetics recolour it at runtime.

All built-in assets use one shared vertex-colour material (`MeshKit.palette()`), so no textures are needed and `World._merge_static` folds every piece of equipment into the same batch.

## Files

```
data/assets/manifest.json         ids, categories, paths, budgets, required animations
assets/models/equipment/*.glb     generated
assets/models/components/*.glb    generated
assets/models/characters/*.glb    generated
scripts/assets/mesh_kit.gd        box / cylinder / sphere builder with vertex colours
scripts/assets/asset_library.gd   runtime loader: instantiate(id), instantiate_or(id, fallback)
tools/assets/export_glb.gd        rebuilds every procedural asset as GLB
tools/assets/validate_assets.gd   budget check (also run by tools/ci/validate.sh)
```

## Commands

```
godot --headless --path . --script res://tools/assets/export_glb.gd      # regenerate GLBs
godot --headless --path . --import                                         # import them
godot --headless --path . --script res://tools/assets/validate_assets.gd  # check budgets
```

## Using an asset in a scene

```gdscript
var scope := AssetLibrary.instantiate("oscilloscope")    # null if the file is missing
var thing := AssetLibrary.instantiate_or("speaker", func(): return my_procedural_speaker())
```

`World._place_asset(parent, id, pos)` does this for the bench and falls back to the original boxes if a GLB is missing, so a broken export never leaves the bench empty.

## Budgets

| Category | Triangles | Surfaces | Texture | File |
|---|---|---|---|---|
| character | 8,000 | 16 | 1024 px | 2 MB |
| equipment | 3,000 | 2 | 512 px | 512 KB |
| component | 1,200 | 1 | 256 px | 256 KB |
| prop | 4,000 | 4 | 1024 px | 1 MB |

Every surface is a draw call per light pass, so surfaces are budgeted as tightly as triangles. The engineer first exported at 17,140 triangles; capping the primitive segment counts at export time (`PlayerModel.low_poly`) brought it to 4,836 without changing the in-game player.

## Adding a hand-made asset (Blender)

1. Model in metres, origin at the bottom centre. The front faces +X for equipment (the bench front), -Z for characters (Godot forward).
2. Apply transforms. Name nodes plainly (`Body`, `ArmL`), since animation tracks use node names.
3. Keep to one material where possible. If textured: albedo + normal + ORM, power-of-two sizes within the budget. Godot compresses them to ETC2/ASTC on Android (`compress/mode=2`).
4. Animations: name the actions exactly as the manifest lists them (`idle`, `walk`, `run`).
5. Collision: add a `-col` suffix to a simple mesh for a generated static body, or keep collision in the scene that places the asset.
6. LOD: Godot generates mesh LODs on import; keep the default on.
7. Export GLB to the manifest path and set `"source": "authored"` so `export_glb.gd` never overwrites it. Leave `"material": "palette"` off for textured assets.
8. Run the validator, then the tests.

## Measured cost

Workshop draw calls with the software renderer (`tests/perf.gd`, 8 frames per spot). Before is the same branch with the bench boxes restored.

| Tier | Workshop | Workshop bench |
|---|---|---|
| Low | 186 to 184 | 177 to 175 |
| Medium | 192 to 190 | 184 to 182 |
| High | 472 to 469 | 482 to 477 |

Triangles go up by about 2,600 in the workshop (2.5k of about 46k), and memory is unchanged at 45 / 48 / 83 MB. The equipment is more detailed yet costs fewer draw calls, because the six coloured boxes each had their own material and the GLBs share one. Frame times from the software renderer are not meaningful; check on a device with the performance overlay.

## Known limits

- The built-in assets are procedural low-poly models, not sculpted art. The pipeline is ready for Blender assets, but none are included.
- The engineer GLB has no skeleton: each joint is a separate mesh (rigid animation). Fine for NPCs at gameplay distance; a skinned rig needs an authored asset.
- Components are not placed in the world yet.
