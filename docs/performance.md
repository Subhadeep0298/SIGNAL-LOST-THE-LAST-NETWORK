# Performance (0.3.0)

## Budget

- Target: steady 30 FPS (33.3 ms) on lower-end phones at Low, 60 FPS (16.7 ms) on capable phones at Medium/High.
- Renderer: GL Compatibility (OpenGL ES 3.0), landscape 1280x720 UI, 3D resolution scale 0.7 / 0.85 / 1.0 by tier.

## How to measure

| Tool | Command | What it is good for |
|---|---|---|
| Profiler | `godot --path . --resolution 1280x720 --script res://tests/perf.gd` (`SL_PERF_FRAMES`, `SL_PERF_LABEL`) | Draw calls (3D / shadow / UI), triangles, objects, memory, lights, particles at 5 fixed spots x 3 tiers, plus the cost of each effect switched off. Writes `user://perf/perf_<label>.csv`. |
| Draw-call breakdown | `xvfb-run -a godot --path . --resolution 1280x720 --script res://tests/drawcall_breakdown.gd` | Hides one group at a time and reports the draw-call drop. |
| CPU-only profile | same with `--headless` | Script, particle and physics time without rendering. |
| On-device overlay | Settings > Show performance overlay | FPS, average and worst frame time per 0.5 s, draw calls, triangles, VRAM, RAM, tier. Use this on a real phone. |

**Measurement honesty:** the numbers below were taken in a cloud container with Mesa llvmpipe (a CPU software rasteriser). Draw calls, triangles, object counts and memory are properties of the scene and are valid. Frame times from llvmpipe (70 to 900 ms) say nothing about a phone GPU and are not reported as results. No on-device numbers exist yet: that is Objective 7.

## Baseline (before this change), 1280x720, rain

| Tier | Spot | Draw calls (3D + UI) | Triangles | Video memory |
|---|---|---|---|---|
| Low | workshop | 193 (157 + 36) | 45.7k | 45 MB |
| Low | street (van) | 127 (96 + 31) | 29.4k | 45 MB |
| Medium | workshop | 199 (168 + 31) | 46.8k | 48 MB |
| Medium | street (van) | 134 (103 + 31) | 30.9k | 48 MB |
| High | workshop | 500 (469 + 31) | 99.0k | 83 MB |
| High | street (van) | 419 (388 + 31) | 91.2k | 83 MB |

Where the 3D draw calls go (hide-one-group test, Medium):

| Group | Workshop spot | Street spot |
|---|---|---|
| Player character | 34 | 36 |
| Workshop geometry (merged) | 63 | 0 |
| Street geometry (merged) | 54 | 61 |
| FX (light shafts, reflections) | 9 | 6 |

On High, dynamic lights add about 230 draw calls (shadowed lights need an extra pass per lit object on this renderer) and the player about 140 (one pass per light).

Isolated costs at Medium, street:

| Effect off | Draw calls | Triangles | CPU process time (headless) |
|---|---|---|---|
| Rain + splash particles (1,240 CPU particles) | -2 | -2.5k | within noise (about 0.5 ms on desktop) |
| Light shafts | -6 | small | within noise |
| Post FX | -1 | 0 | within noise |

CPU (headless, desktop x86): process 2 to 8 ms, physics 1.5 to 3 ms per frame. The fixed costs are small: target selection 0.008 ms, camera collision 0.004 ms, character animation 0.004 ms per call.

## What changed

| Change | Measured effect |
|---|---|
| Character batching: plain-colour parts on each joint share one vertex-colour material (`PlayerModel._merge_parts`) | 36 to 29 meshes. Draw calls -7 on Low/Medium, -28 on High at every spot (see after table) |
| Frame-rate cap: Settings > 30 FPS (battery saver) / 60 FPS | `Engine.max_fps`; halves GPU and CPU work per second at 30 |
| Auto quality: if the 5 s average frame time is over 1.2x the budget, drop one tier and say so (only ever down, 8 s cooldown, loading hitches ignored) | Logic tested; needs device validation |
| Performance overlay | Enables the on-device measurements Objective 7 needs |

After (same spots):

| Tier | Workshop | Street (van) | Street (tower) | Street (store) |
|---|---|---|---|---|
| Low | 193 to 186 | 127 to 121 | 116 to 109 | 108 to 101 |
| Medium | 199 to 192 | 134 to 127 | 125 to 118 | 113 to 106 |
| High | 500 to 472 | 419 to 391 | 406 to 378 | 360 to 332 |

Triangles and memory unchanged (same geometry, fewer batches).

Asset pipeline (Objective 3): the bench GLBs share one material, workshop draw calls a further -2 (Low/Medium) to -5 (High); see [asset-pipeline.md](asset-pipeline.md).

## Already in place (0.2.0) and verified

- Static batching: world geometry merged per material per 12 m cell (`World._merge_static`), vertex-colour shared materials.
- Textures: VRAM compressed (ETC2/ASTC on Android, `compress/mode=2`), mipmaps on.
- Quality tiers scale 3D resolution (0.7 / 0.85 / 1.0), particles (350 / 1100 / 2200 rain), glow, MSAA (High only), shadows (High only, 1 lamp + moon).

## Tried and rejected

- **Distance culling (visibility ranges) for small props and FX** at 24 / 30 / 40 m: no measurable draw-call change at any spot (the 3/4 camera already frustum-culls far detail), so it was not kept.
- **MultiMesh**: repeated props are already merged into static batches; MultiMesh would not lower draw calls further here. Candidates for later: rain as a shader-animated MultiMesh (would remove CPU particle simulation).

## Next, needs a phone

- Read FPS and frame time with the overlay at Low / Medium / High in the workshop and street, on one low-end and one mid-range device.
- If GPU-bound on Low: lower the 3D scale to 0.6 and drop glow. If CPU-bound: move rain to a GPU/shader solution.
