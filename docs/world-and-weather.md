# Day and night, weather and world restoration (0.9)

Milestone 6 of the expansion. Chapter 1 plays as before: night looks exactly as the game always looked, the weather keeps its old effect on solar power, signal loss and noise, and nothing here needs a new save key.

![Sunrise](screenshots/57_street_sunrise.png)
![Midday](screenshots/58_street_midday.png)
![Sunset](screenshots/59_street_sunset.png)
![Restored street lights at night](screenshots/61_street_night_restored.png)

## Day and night

The clock already ran at one game minute per real second. `World.update_cycle()` now follows it twice a second:

| Time | Part of the day | Look |
|---|---|---|
| 20:30 to 05:00 | Night | The original palette: moonlight at 0.32, blue ambient at 0.5, dark blue fog. |
| 05:00 to 07:30 | Sunrise | Low sun in the east, warm orange horizon and fog. |
| 07:30 to 18:00 | Day | Overcast daylight, sun up to about 62° at noon, grey fog, exposure 1.0. |
| 18:00 to 20:30 | Sunset | Low sun in the west, red horizon, then fading to night. |

Keyframes (`World.KEYS`) are blended with a smoothstep, so light never jumps (the test checks the largest step in 0.1 hour slices). The one directional light is the sun by day and the moon by night. Rain, storms and fog dim the daylight and grey the sky and fog.

The lab annex and dark districts (the Underground) are `underground`: they always use the night palette, as before.

### Cost on phones

- Lights, ambient, fog colour and exposure are plain property sets, twice a second.
- The sky material re-bakes its reflections, so it is only changed when its colours have moved by more than a small amount. Through the day it doesn't change at all; through a sunrise it changes about once every 3 game minutes. `World.sky_pushes` counts this and the tests check it.
- No new particles, no new shadowed lights. Restored places add at most three unshadowed omni lights in a district.

## Weather

| State | Label | Solar | Rain | Signal loss | Noise | Fog | Wind |
|---|---|---|---|---|---|---|---|
| clear | Overcast | 1.0 | 0 | 0 dB | 0 dB | 0 | 0.2 |
| rain | Rain | 0.5 | 0.6 | 1.5 dB | 1 dB | 0.2 | 0.4 |
| storm | Storm | 0.2 | 1.0 | 4 dB | 3 dB | 0.3 | 1.0 |
| fog (new) | Fog | 0.6 | 0 | 0.5 dB | 0 dB | 1.0 | 0 |
| wind (new) | Gale | 0.9 | 0 | 0.3 dB | 0.5 dB | 0 | 1.0 |

Changes: clear goes to rain, fog or wind; rain to clear, storm or fog; storm to rain or wind; fog to clear or rain; wind to clear, rain or storm.

Effects only where they matter:

- **Rain** wears outdoor network nodes faster and lets water into their boxes (as before), and wets the streets.
- **Storms** add 3 dB of noise on every band and bring lightning (as before).
- **Wind** at 0.8 or more (a gale or a storm) stops mast work: building relays and repeaters, fitting solar panels on them and repairing a broken antenna. Wind damages antennas more often and blows the rain sideways.
- **Fog** thickens the air, cuts solar to 60%, lets damp into node boxes, and makes walking between districts take longer (at least 10 minutes more). It doesn't make walking more tiring.
- **Night**: walking between districts costs 25% more energy in the dark, until your street lights are restored.

The Travel screen and the City restoration screen say which of these apply right now.

![Fog](screenshots/62_street_fog.png)

## World restoration

Each project is done on site with parts and sets one flag, `restored_<id>`. `Restoration` (`scripts/systems/restoration.gd`) holds the rules; the world scenes read the flags.

| Project | Where | Needs first | Parts | What changes |
|---|---|---|---|---|
| Street lights | Your street (control box on the first lamp pole) | Street power line repaired | 2 copper wire, 1 fuse, 1 relay | Before: two lamps dead, one flickering. After: all seven burn steadily at night and switch off by day. Night walks cost no extra energy. |
| Community radio | Your street (from the City restoration screen) | Tower on the air | TX module, audio amp board, microcontroller | Your own station on FM 97.9 (in the scanner and the comm lab) and a lit ON AIR sign over the workshop door. |
| Substation feeder | Eastside Substation (feeder cabinet) | Street power line repaired | Transformer, 3 copper wire, 2 mechanical parts, 2 fuses | Street feed to the workshop goes from 45 W to 90 W, yard floodlights come on, and the arcing insulators stop hissing on VHF. |
| Maple Row shelter | Maple Row (shelter door) | Maple Row on your radio network | Solar cell, 2 Li-ion cells, 2 LEDs, 2 food, 2 water | Lit windows and a SHELTER OPEN sign; the pantry gives an energy bar and a bottle of water once a day. |

Doing all four sets `city_restoration_complete`. Each one writes a journal entry and gives experience.

The City restoration screen opens from the Workshop menu (once the street power line is repaired) or from any project's site. At the shelter door you first collect the day's share if it's waiting.

![Substation at night](screenshots/64_substation_restored_night.png)
![Shelter at dusk](screenshots/65_shelter_reopened_dusk.png)
![Restoration screen](screenshots/66_restoration_screen.png)

## Saves

Nothing new is saved: the time of day comes from the clock, the weather was already saved (unknown values fall back to rain), restorations are flags and the pantry day sits in `world.shelter_pantry_day`. Older saves load with nothing restored and play exactly as before.

## Tests

`ONLY=env` runs the 67 checks for this milestone: weather data and reachability, the old weather values unchanged, fog and wind effects on travel and masts, the day palette and its smoothness, night walking costs, every project's rules and effects, the pantry, saves and older saves, and in the running game the lamps before and after, the sun at noon, the sky not re-baking needlessly, fog and storm visuals, the lab annex staying dark, district sites not overlapping scenery, the shelter door and the Workshop menu button. `SHOTS=env` renders the screenshots above.
