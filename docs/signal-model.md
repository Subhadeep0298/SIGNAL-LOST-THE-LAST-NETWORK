# Signal model

The radio gameplay runs on a simplified but physically grounded link budget (`scripts/autoload/signal_simulator.gd`). The aim is that real radio intuition works in the game: height helps, aiming helps, obstacles and storms hurt.

## Link budget

```
Pr (dBm) = Pt + Gt + Gr - PL - cable_loss(1.5 dB)
SNR (dB) = Pr - Noise
```

- `Pt`: transmitter power converted from watts to dBm.
- `Gt`, `Gr`: antenna gains, including the directional pattern below.
- `PL`: path loss, below.

## Path loss

```
PL = FSPL(1 m) + 10 * n * log10(d) + obstacle_loss + weather_loss + clutter(3 dB)
FSPL(1 m) = 20 * log10(f_MHz) - 27.55
n = lerp(3.3, 2.3, clamp((avg_antenna_height - 2) / 38, 0, 1))
```

The exponent `n` models a log-distance environment. Low antennas in a city lose signal fast (n of about 3.3). High masts approach open-air propagation (n of about 2.3).

**Obstacles.** The city is rasterised onto a 10 m grid (200 x 200 cells). Each cell has a height and a loss value. The path is sampled every 25 m. Where the straight line between the antennas passes near or below an obstacle's height, that obstacle adds a share of its loss. The share is partial near the edge (a simple knife-edge approximation) and full when the line is well below the top. Each obstacle counts once, and the total is capped at 60 dB. The console lists every obstacle on the path.

**Weather.** Clear, rain and storm add path loss and raise the noise floor.

## Noise

```
Noise (dBm) = -174 + 10 * log10(bandwidth_Hz) + noise_figure + interference + weather_noise
```

Interference zones (the Rail Yard substation arcing and the Power Station switchgear) add noise that fades with distance from their centre.

## Antennas

| Antenna | Gain | Beamwidth |
|---|---|---|
| Workshop rooftop whip (telescopic) | 0 dBi | 360 deg |
| Tower omni (after repair) | 3 dBi | 360 deg |
| 3-element Yagi (you build it) | 9 dBi | 60 deg |

Directional gain falls off as `G - min(12 * (angle_off / beamwidth)^2, 20)`. Aiming 90 degrees off a Yagi throws away most of its advantage.

## Receiver (0.3)

The radio's receiver lives in `scripts/radio/rf_math.gd`. Like the rest of the model it is gameplay-grade: standard approximations, not a receiver design tool.

![Wide bandwidth](screenshots/26_radio_wide_bandwidth.png)

- **Bandwidth** (BW button): Narrow 12.5 kHz, Standard 25 kHz (default), Wide 200 kHz. Noise rises by `10 log10(BW / 25 kHz)` (+9 dB at 200 kHz). A 16 kHz voice signal loses about 1 dB in the narrow filter.
- **Selectivity**: a signal `off` MHz from the dial loses `6 (off / w)²` dB, capped at 60 dB, with `w = 0.1 MHz × sqrt(BW / 25 kHz)`. At the default bandwidth this is exactly the original tuning curve, so all Chapter 1 numbers are unchanged. The curve stands for the homebuilt set's broad front end and dial accuracy, not a crystal IF filter.
- **Interference (SINR)**: every other signal that leaks through the filter is added to the noise. The S-meter line shows SINR and names the interferers. A wide filter next to an adjacent station costs SINR; a narrow one rejects it.
- **Scanning** (`< SCAN` / `SCAN >`): steps 0.1 MHz at a time through the filter, in either direction, wrapping round the band, and stops on the first peak above the -6 dB squelch.
- **Spectrum view**: the trace is what the receiver sees through its filter at each frequency, so peaks widen and the floor rises with bandwidth. The tuned passband is shaded.

## Antenna orientation

- **Bearing** (Yagi): the directional pattern above.
- **Polarisation** (tower, Vertical / Horizontal): mismatch loss `-20 log10|cos Δ|`, capped at 20 dB (real cross-polar isolation). Settlements and the workshop whip are vertical, so a horizontal tower antenna costs 20 dB on those links. Older saves load as vertical.

## Multipath

The mean effect of ground reflections and scattering is already inside the log-distance exponent. What multipath adds is fading around that mean:

- Line of sight (no obstacle loss): Rician, K = 6 dB. Slight obstruction (under 6 dB): K = 0 dB. Blocked: Rayleigh.
- The network console shows the fading class and the share of time the weaker direction drops below the 10 dB link threshold, from the Nakagami-m approximation (`m = (K+1)² / (2K+1)`, outage = regularised lower incomplete gamma). For Rayleigh this is the exact `1 - exp(-threshold / mean)`.
- The radio's S-meter flutters with random Rician/Rayleigh samples (display only; discovery uses the mean). The mystery carrier does not fade, which is part of its mystery.

Link rules still use the mean SNR (10 dB both ways), so fading is information, not a new failure mode.

## Quality bands

| SNR | Quality |
|---|---|
| 20 dB or more | Excellent |
| 12 dB or more | Good |
| 6 dB or more | Weak |
| 0 dB or more | Garbled |
| below 0 dB | No signal |

A two-way link needs at least 10 dB SNR in both directions.

## Tuned Chapter 1 numbers (clear weather)

| Setup | Harbor SNR | Result |
|---|---|---|
| Workshop rooftop whip (receive only) | about 1.5 dB | garbled voice, a story hook |
| Tower, omni, 25 m, 10 W | about 8.9 dB | fails |
| Tower, Yagi aimed (bearing about 49 deg), 25 m, 6 W | about 12.7 dB | link established |
| Yagi aimed 90 degrees off | far below 10 dB | fails |
| Yagi aimed, 15 m mast | about 8.3 dB | fails |

These cases are covered by automated tests. `tests/tune_signal.gd` prints the full budget table if you change map or radio values.

## Coverage map

The network console's heat map evaluates the tower link budget to a handheld radio at 2 m on a 64 x 64 grid. It adds 16 dB of indoor penetration loss so the map shows realistic coverage for survivors inside buildings.

## Radio receiver signals

| Signal | Frequency | Notes |
|---|---|---|
| Mystery carrier | 104.3 MHz | constant -97 dBm, counting pattern, Chapter 1 mystery |
| Harbor Settlement | 98.6 MHz | 25 W transmitter, about 1.7 km north-east |
| City Hall emergency beacon (EAS) | 91.5 MHz | 0.01 W, faint |

The radio panel turns SNR into audio in real time (`AudioStreamGenerator`): noise, a morse-like carrier and voice-like modulation, mixed according to signal quality.
