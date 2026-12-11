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
