# Graphics (4.0)

Everything runs on the GL Compatibility renderer.

| Part | Where | Made by |
|---|---|---|
| Tiles, portraits, menu art, district models, Field Guide, Night Shift | `afterlight/` | Astra's Afterlight 3.0, converted by `tools/afterlight/build_textures.py` and `build_zones.gd` |
| Surfaces: rain, puddles, lit windows | `assets/shaders/surface.gdshaderinc` | code |
| Sky, clouds, skyline | `scripts/world/sky_dome.gd`, `sky_dome.gdshader`, `skyline.gdshader` | code |
| People | `scripts/world/human_rig.gd`, `assets/characters/` | `tools/characters/build_characters.py`, then `import_characters.gd` |
| Car and van | `assets/vehicles/` | `tools/vehicles/build_vehicles.py`, then `import_vehicles.gd` |
| Cloud and puddle noise | `assets/shaders/*.png` | `tools/afterlight/build_noise.py` |

- `afterlight/city.gd` puts materials on the street and places the district models. It also sets the shader globals: `sl_wet`, `sl_rain`, `sl_dark`, `sl_wind` and `sl_life` (0 in the blackout, 1 when the city is back). `World` sets `sl_sky`.
- `NpcModel.STYLES` lists the clothes and colours of each named survivor. Anyone else is built from their `look` data.
- Roofs and extra walls are in a node called `Shell`, hidden in the overhead view.
- Quality Low turns off normal maps, ripples and most lamps in districts.
- Not measured on a phone yet. In software rendering, High draws about 40k to 275k triangles and 100 to 570 draw calls per frame.
