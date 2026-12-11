# Circuit builder

The electronics bench (`scripts/ui/bench_panel.gd`, `scripts/ui/board_view.gd`) lets you assemble real circuits from parts in your inventory. `scripts/circuit/circuit_builder.gd` checks them.

## Blueprints

A blueprint (`scripts/data/blueprint_data.gd`) defines:

- `slots`: positions on the board, with accepted item ids, pin names and whether the part is polarised.
- `nets`: groups of pins that must be connected, with the expected voltage, the symptom shown if the net is open, and an engineering explanation.
- `supply_pos` / `supply_neg`: the power pins.
- `extra_cost`, `xp_reward`, `slot_hints`, `learning_notes`, `test_kind`.

| Blueprint | Level | Parts | Unlocked by |
|---|---|---|---|
| LED Continuity Tester | 1 | battery, switch, 220 ohm resistor, LED | Basic Circuits |
| Battery-Powered FM Receiver | 2 | 10 parts, 7 nets | Radio Receivers |
| 3-Element Yagi Antenna | 5 | reflector, driven element, director, coax feed | Antenna Theory |

## Evaluation

1. Wires and placed parts become a netlist. Connected pins are merged with union-find.
2. Each slot is checked: missing part, wrong part, or reversed polarity.
3. Each required net is checked. If it is open, the test reports the blueprint's symptom (for example "LED stays dark") and the explanation.
4. Shorts are detected, including a battery shorted across its own terminals.
5. On success the device is built: parts are consumed, XP is awarded and the device is added to inventory.

The multimeter reads volts between two pins or amps through a part. Numbers come from a DC solver with real device models (see [electronics-sim.md](electronics-sim.md)); `OL` means a pin with no DC path at all.

## Modes

- **Guided**: step-by-step highlights, tap-to-place, hints. This is the default for new players.
- **Advanced**: you choose parts yourself, get a schematic overlay, and see real fault reports.

Both modes are fully playable on touch and with a mouse (drag-and-drop or tap a tray item and then tap a slot).
