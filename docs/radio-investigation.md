# Radio investigation (v0.7)

Milestone 4 adds a field scanner and a direction finder. Chapter 1's radio, its stations, the carrier and the Harbor link threshold work exactly as before; the new scanner sits on top of the same signal model.

## Getting the scanner

Sam gives you the **direction finding kit** (`df_kit`) when you ask "Anything odd on the bands besides the carrier?" after the intro. The kit adds:

- A **Field scanner and direction finder** button in the Workshop menu (works away from the workshop too).
- A **WIDEBAND** button on the workshop radio, which opens the scanner in lab mode: it uses the workshop receiver and antenna, and the direction finder is disabled there.

Panel key: `scanner` (`scripts/ui/scanner_panel.gd`), arguments `lab` (bool) and `tab`.

## Bands and filters

Defined in `scripts/systems/rf_sources.gd`.

| Band | Range | Dial step |
|---|---|---|
| FM (legacy) | 88 to 108 MHz | 100 kHz |
| VHF | 136 to 174 MHz | 5 kHz |
| UHF | 400 to 470 MHz | 5 kHz |

Filters (receiver bandwidth): narrow 12.5 kHz, standard 25 kHz, wide 200 kHz. FM always uses the Chapter 1 rule. The spectrum view can show the whole band, 2 MHz around the dial, or 200 kHz around the dial (the close zoom needs the spectrum analyzer from the lab annex).

## Reception model

`RfManager.reception(rx, freq, band, filter)` returns the strongest signal in the passband with its SINR:

- Received power: `SignalSimulator.link_budget` from the source's position, power, height and antenna gain to the receiver, plus the receiver's antenna gain. The handheld directional antenna has 6 dBi on boresight with a 60° beamwidth (7.5 dBi with the antenna range research), so where you point it matters.
- Noise floor: `SignalSimulator.noise_floor(bandwidth, noise_figure, position)`, which already includes interference and weather. The handheld's noise figure is 8 dB, lowered by the comm skill bonus to a minimum of 3.5 dB.
- Filter overlap: each signal contributes the fraction of its bandwidth that falls inside the filter. A wide noise source (the substation corona, the industrial hash) leaks into a narrow filter in proportion. A narrow filter rejects most of a neighbour; a wide filter lets it in.
- Each mode needs a minimum quality to be identified: voice 8 dB, data 10 dB, morse and beacon 4 dB, noise 3 dB.

SINR readings above 60 dB are shown as "SINR > 60 dB" with an overload hint, because a receiver standing next to a transmitter isn't realistic to read.

## Recording and identifying

Hold a signal for 4 seconds with **Record** (it is lost if the signal drops below 0 dB). Recordings are listed with their quality; **Identify** succeeds when the quality is above the mode's threshold and sets `rf_id_<id>`, adds a journal entry and 10 comm XP. Identifying the Chapter 1 carrier gives the special "7 3 1 2" analysis (`rf_carrier_analysed`) and, if you try to take a bearing on it, the scanner notes that it has no single direction (`rf_carrier_no_bearing`).

## Direction finding and triangulation

On the **Direction finder** tab, drag the dial (or use ±5°) and **Sweep** to plot received power against bearing. The peak points at the source, with a small, repeatable multipath error (up to ±6°, hashed from the district and source). **Take bearing** stores a line from the current district:

- Refused when the signal is below 3 dB.
- Refused in the source's own district (the receiver is overloaded; go somewhere else).
- A new bearing from the same district replaces the old one.

`RfManager.triangulate(lines)` intersects the bearing lines (least squares). It refuses lines closer than 15° (nearly parallel) and intersections behind a bearing. With two or more good lines the estimate is a point and a radius; if it lands within 230 m of the source, the source is located (`rf_located_<id>`, 25 XP). Bearings and the estimate circle are drawn on the city travel map.

Once located, a blinking lamp marks the site in the right district. Walking up to it and pressing **Investigate** finds the source (`rf_found_<id>`), gives its rewards and switches it off where that makes sense.

## The three hunts

Side missions from Sam (`s08`, `s09`, `s10`), each with steps tune, identify, bearing 1, bearing 2, locate, find:

| Mission | Signal | Where it ends up | What makes it different |
|---|---|---|---|
| `s08_hunt_voice` A Voice on FM | 106.7 MHz FM voice loop | Maple Row (homes) | The first hunt; clean and strong. |
| `s09_hunt_hash` Hash on the Railway Band | 8 MHz wide noise around 145 MHz | Cannery Industrial Estate | Not a transmitter: it fills empty channels until you find and switch off the faulty machine. Afterwards the railyard net is clear. |
| `s10_hunt_bursts` Bursts on 433 | 433.92 MHz data bursts | Meridian Research Annex | Needs the university telescope log. A key fob on 433.93 sits next to it, so the standard filter is spoiled: switch to narrow and tune slightly off to get a clean copy (`rf_clean_`). The telemetry stays on after you find it. |

Background sources: marine channel 16 (after hearing Harbor), the railyard net on 145.5 (after Elena's radio is fixed), the substation corona around 150 MHz, a morse weather beacon on 432.4 and the key fob.

## Save data

`RfManager` saves under the `rf` key: scanner settings (band, frequency per band, filter, span, bearing), recordings, identified sources and bearings. Saves without it load with defaults. The save version stays 3.

## Performance

Reception is cached per receiver, frequency and filter and cleared when the network, weather or active sources change. The panel recomputes four times a second and redraws the spectrum twice a second.

## Tests

`test_rf` in `tests/test_runner.gd` (run alone with `ONLY=rf`) checks the data, the filter maths, FM parity with the Chapter 1 radio, recording and identifying, sweeps, triangulation, Sam's dialogue, all three hunts end to end (including refusals), save and load with old and damaged data, and the panel and map in the running game.
