# Communication network (v0.8)

Milestone 5 turns the single tower link of Chapter 1 into a city network. The Chapter 1 tower, its antenna, the Harbor link and the carrier work exactly as before; the network is a second radio system on 446 MHz that starts once the tower is repaired.

## Playing it

1. **Workshop hub.** Open the Workshop menu and choose **Network operations** (shown once the tower is repaired). Install the backbone radio at the hub (an RF module and coax). It runs on the tower circuit and adds its draw to the power panel.
2. **Build nodes.** Each district with a site shows survey stakes and orange tape once the hub is in and the district is open. Walk up to the stakes to open the node screen and build it with the parts listed.
3. **Watch the map.** The network map shows every site. Lines are working hops, coloured by link quality and drawn thicker when busy; a hop that carries more than it can flashes red and drops traffic dots. Tap a node to inspect it.
4. **Keep it running.** Solar nodes charge in daylight and drain at night. Every node wears down, faster in rain and storms and on the exposed ridge. Below 40% condition a node can fail; go there, inspect it, and fit the part that fixes the fault. A service visit (mechanical parts and copper wire) brings it back to 100%.
5. **Get paid.** Each settlement on the network sends a share of its supplies to workshop storage once a day while its service is at least 50%. Five communication contracts come from the survivors.

## Node kinds

| Kind | Antenna gain | Noise figure | Base draw | Power | Solar / battery | Wear |
|---|---|---|---|---|---|---|
| Workshop hub | 5 dBi | 5 dB | 8 W | tower circuit | none | 0.5× |
| Relay station (Kestrel Ridge) | 8 dBi | 4 dB | 14 W | solar | 60 W / 300 Wh | 1× (exposed: 1.5×) |
| Repeater (market, substation, cannery) | 5 dBi | 5 dB | 6 W | solar | 30 W / 120 Wh | 1× |
| Settlement node (6 sites) | 2 dBi | 6 dB | 3 W | the settlement's own | none | 0.8× |

Transmitter power is Low 50 mW, Normal 500 mW or High 2 W, and adds 3 W of draw per watt sent. Solar nodes take up to three extra solar cells (+20 W each) and three battery packs (+120 Wh each).

Settlements and the voice channels they need: Maple Row shelter 5, civil defence desk 4, St. Agnes 6, Railyard camp 8, university 3, research annex 3.

## Radio model

Each hop uses the game's existing link budget (`SignalSimulator.link_budget`): free-space and ground loss, the city's buildings, weather loss and clutter, antenna gains and heights, a 12.5 kHz channel and the receiver's noise figure. On top of that:

- **Channels.** Three channels (446.1, 446.3 and 446.5 MHz). A new node picks the channel least used by the nodes it hears most strongly. You can change power and channel from the workshop for any node the network can reach, or on site.
- **Hidden transmitters.** A node that can hear the sender waits its turn, so it doesn't interfere. A co-channel node that can't hear the sender (its received SNR from the sender is below 10 dB) talks over it, and its signal counts as interference at the receiver, 10 dB down for its share of airtime. The hop's SINR is signal over noise plus that interference. A hop is usable at 10 dB SINR or more, and the weaker of the two directions counts.
- **Capacity.** A hop carries 4, 8, 12, 16 or 24 voice channels as its SINR passes 10, 16, 22, 30 and 36 dB.
- **Routing.** Every online node is routed to the hub along the path with the most capacity (fewest hops on a tie). Then load is balanced: while any hop carries more than it can, the router moves a whole branch to another working hop if that lowers the total overload.
- **Congestion.** Each settlement's users load every hop on its route. Where a hop is over capacity, everyone behind it gets that fraction of service. Service below 50% means no daily supplies, and contracts that need "good service" don't count it.

## Power, wear and faults

The network is simulated in 10 minute steps against the game clock, and catches up after sleeping (up to 7 days). Solar output follows the daylight curve and weather (clear 100%, rain 50%, storm 20%). A solar node whose battery runs flat goes off the air and comes back when it reaches 20%.

Condition falls 0.3% an hour (times the node's wear factor, 1.5× in rain, 3× in storms, halved with Tomas in the crew). Once an hour below 40% a node may fail, with a chance of (40 − condition) / 300, and always at 0%. Faults depend on the weather and the node:

| Fault | Part to fix it |
|---|---|
| Water in the antenna connector | RF connector |
| Blown supply fuse | 10 A fuse |
| Failed battery cell (solar nodes) | 2 Li-ion cells |
| Antenna knocked out of line (wind, storms, exposed sites) | aluminium rod |
| Burnt relay driver | relay and NPN transistor |

You find out what broke by inspecting the node on site. With Sam in the crew a new fault is known straight away and you get a warning when a node wears below 35%. With Tomas, service costs only mechanical parts.

## Story and the Harbor docks

- Each settlement you connect for the first time gives XP and a journal entry.
- Three or more nodes on the air: a journal clue that the carrier sounds the same at every node at once.
- University and research annex both connected: `net_research_linked`.
- Four settlements plus the ridge relay: `net_regional`. Mara can guide you in, and the **Harbor Docks** open on the city map: cranes, a trawler on blocks, the harbormaster's office, a chandlery and a coastguard log that points out to sea.

## Contracts

| Contract | Client | Objective |
|---|---|---|
| Restore hospital communications | Leila | St. Agnes on the network with good service |
| Connect the Railyard camp | Elena | the Railyard camp on the network with good service |
| Restore emergency services | Leila | the civil defence desk and St. Agnes connected at once |
| A regional radio network | Sam | four settlements connected at once |
| Connect two research sites | Noor | the university and the research annex connected at once |

The objective types are `net_node` (`node`), `net_pair` (`a`, `b`) and `net_count` (`n`). They are checked against the network as it is, so a node that breaks before you hand in stops counting.

## Code

| File | What it does |
|---|---|
| `scripts/systems/net_sites.gd` | Constants: kinds, sites, power levels, capacity tiers, costs, faults and deterministic rolls |
| `scripts/autoload/net_grid.gd` | State, the radio model, routing and load balancing, power and wear simulation, actions, story, saves |
| `scripts/ui/net_map_view.gd` | The drawn network map |
| `scripts/ui/net_panel.gd` | The Network operations screen and node inspector |
| `scripts/world/district_world.gd` | Node sites in the districts and the Harbor docks |

Saves have a `net` section (hub, its power and channel, every node's condition, fault, battery, upgrades, power and channel, and the simulation clock). Saves without it load with no network. Damaged values are clamped, unknown sites are dropped and unknown faults become a fuse.

## Tests

`test_net` (61 checks) covers the data, locking before the tower, building on site, routing through the ridge, channel planning against everything on one channel, load balancing and congestion, transmitter power, a solar repeater on high power dying overnight and recovering in the morning, upgrades, wear in storms and on the ridge, faults found on site and repaired, Sam's and Tomas's perks, daily supplies, story flags and the Harbor unlock, the contracts, saving and loading (including old and damaged saves), touch target sizes, every node site in every district without crowding other things or scenery, and visiting the Harbor docks. Run it alone with `ONLY=net`.
