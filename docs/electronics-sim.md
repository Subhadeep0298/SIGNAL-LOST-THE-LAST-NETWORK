# Electronics simulation

The bench multimeter and the build reports come from a small circuit solver. It is a **gameplay-grade** simulator: physically grounded, tested against textbook results, and fast enough to run on every probe tap. It is **not** an engineering tool. Use SPICE (ngspice, LTspice) to design real hardware.

![Ammeter on the FM receiver](screenshots/25_bench_ammeter.png)

## What it models

| Part | Model (`scripts/circuit/device_models.gd`) | Values |
|---|---|---|
| Resistor | Ohm's law, power | 220 Ω, 10 kΩ (0.25 W) |
| Battery | EMF + internal resistance | 9 V, 1.5 Ω |
| Switch | closed contact | 0.02 Ω |
| Capacitor | open at DC; backward-Euler companion model in transients | 100 nF ceramic, 150 pF variable |
| Coil | its wire resistance at DC | 0.05 Ω (0.3 µH) |
| Speaker | voice-coil DC resistance | 6.5 Ω (8 Ω nominal) |
| Diode / LED | Shockley equation `I = Is(e^(V/nVt) - 1)` | LED 2.0 V at 20 mA (n 2); germanium 1N34A 0.3 V at 1 mA (n 1.4) |
| NPN transistor | Ebers-Moll (transport form), constant beta | 2N3904: Is 6.7 fA, beta 150, beta_r 4 |

Closed-form helpers for teaching and tests: series/parallel/divider, RC time constant, charge/discharge curve, time-to-voltage, stored energy, inrush current, diode + series resistor (bisection), and the paper method for a transistor switch (cutoff / active / saturation with Vbe 0.7 V and Vce(sat) 0.2 V).

## The solver (`scripts/circuit/dc_solver.gd`)

1. The board's wires are merged into nodes (the same union-find as the fault checker). Ground is the battery's negative terminal.
2. Each placed part with a model becomes an element. Parts with no DC behaviour (antennas, rods, coax) are skipped. A wrong part in a slot is simulated as what it really is: a capacitor where the resistor should be blocks DC, so the LED gets 0 mA.
3. Nodal analysis with Newton-Raphson. Diode and transistor junctions use SPICE's `pnjlim` step limiting; every node has a 1 pS leak (GMIN). Converges in about 10 iterations; about 1 ms per solve on a desktop CPU for the receiver board (measured in the tests), so every probe tap can re-solve.
4. Transients: backward Euler with a fixed step (RC charge and discharge are tested against `V(t) = Vs + (V0 - Vs)e^(-t/RC)`).

## In the game

- **Multimeter: VOLTS**: tap two pins. The meter's 10 MΩ input is part of the circuit, so readings behave like a real meter: an open return wire makes the LED anode read the full 9 V (no current, no drop across the resistor), and the cathode shows a "ghost" voltage of about 7.5 V through the LED's leakage. A pin with no DC path at all reads `OL`.
- **Multimeter: AMPS**: tap a part to read the current through it (an ammeter in series).
- **Build report**: the LED tester shows the solved supply sag, LED voltage, current (31.5 mA) and resistor dissipation (218 mW of its 0.25 W rating). The receiver shows supply current, Q1's Vbe/Vce and region, and the C2·R1 audio coupling time constant.
- The rule-based fault checker (missing, wrong, reversed, open, short) is unchanged; the solver adds numbers, it does not decide pass or fail.

## What it leaves out

Temperature, part tolerances, beta variation with current, breakdown and burn-out, capacitor ESR and leakage, inductance and all AC/RF behaviour (the receiver's tuning and detection are described by the blueprint, not simulated), contact resistance and wire resistance. Boards without a battery (the Yagi) keep the original nominal readings.

## Known issue found by the solver

The FM receiver blueprint biases Q1 through 10 kΩ straight from 9 V. With beta 150 that is about 120 mA of collector current and about 1 W in a transistor rated 625 mW. The game does not model overheating, so the build still works, but a later content pass should raise R1 (about 470 kΩ gives a sensible bias). This is reported, not changed, to keep the blueprint and saves as they are.
