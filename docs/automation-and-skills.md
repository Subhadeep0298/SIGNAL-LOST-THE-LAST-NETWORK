# Skills and workshop automation (0.10)

Milestone 7 of the expansion. Two linked systems: six skill areas whose levels unlock new things to do, and workshop routines that recruited specialists can be put on once you have the skill behind them.

Code: `scripts/systems/skills.gd` (class `Skills`), `scripts/systems/automation.gd` (class `Automation`), `scripts/ui/crew_panel.gd` (the Crew and skills screen). State lives in `GameState.skills` and in `WorkshopManager` (`crew`, `auto_hour`, `auto_log`, `auto_stats`).

## Skills

| Skill | Grows from | Level 2 | Level 3 |
|---|---|---|---|
| Electronics | building devices, lab circuits, research, salvage | Sorting routine (crew) | Sort scrap by hand, without the sorting bins |
| RF engineering | recording, identifying and tracking signals, the Yagi, radio contact | Peak finder: a scanner sweep also turns the antenna to the strongest direction, refined to 2° | Close-in direction finding: inside a hunt transmitter's own district one bearing locates it |
| Power systems | Li-ion packs, street lights, the substation | Charging routine (crew) | Power watch routine (crew): shedding without an energy monitor |
| Networking | building nodes, settlements and nodes coming online, tower links | Network watch routine (crew) | Remote bypass: a burnt relay driver is switched to its spare from the workshop, once a day per node |
| Exploration | searching, travel, districts | Fog no longer slows travel | Each district's stash is marked until searched |
| Repair and maintenance | servicing and repairing nodes, the junction box, the shelter | Field repair: 2 mechanical parts stand in for a missing exact part (not antennas) | Maintenance routine (crew) |

100 XP per level, as before. Every ability is a capability, not a bigger number. Reaching a level that unlocks something shows a toast naming the ability.

### The old three skills

Before 0.10 there were `engineering`, `exploration` and `communication`. They still work everywhere:

- `add_xp("engineering", n)` goes to electronics and `add_xp("communication", n)` goes to RF (`Skills.ALIAS`). Data files (missions, dialogue, contracts, lab projects, signal rewards) keep using the old names.
- `skill_level("engineering")` is the level of electronics + power + repair XP added together, and `skill_level("communication")` of RF + networking (`Skills.LEGACY`). So contract levels, receiver sensitivity and backpack size behave exactly as before for the same total XP.
- Some code now gives XP to a more precise skill (servicing a node gives repair, building one gives networking and repair, the Yagi gives RF). Totals are the same as before.

### Older saves

A save whose `skills` has `engineering` or `communication` but no `electronics` is split on load (`Skills.migrate`): engineering 50% electronics, 25% power, 25% repair; communication 60% RF, 40% networking; exploration unchanged. Rounding goes to the first share, so the totals are exact.

## Automation

Five routines. Each needs its ability, the equipment it runs on, and one recruited specialist who suits the job. A person can only be on one routine; putting them on another moves them.

| Routine | Unlock | Equipment | Who can do it | What it does |
|---|---|---|---|---|
| Battery charging | Power 2 | charging station | Asha, Tomas, Elena | Each game hour, one flat 9 V battery is charged into storage (20 Wh) while the bank is above 50% |
| Component sorting | Electronics 2 | component sorting bins | Asha, Leila, Elena | Every 4 game hours, 2 scrap boards become 3 parts in storage |
| Power monitoring | Power 3 | none | Asha, Tomas, Sam | Lights and labs off below 30%, back on above 50% (the energy monitor uses 12% and 25%); the radio stays on; a running forecast of hours left |
| Network monitoring | Networking 2 | the network hub | Sam, Noor, Elena | A new fault is known at once and reported with the part it needs; worn nodes are flagged early |
| Equipment maintenance | Repair 3 | at least one node built | Tomas, Noor, Leila | At 09:00 each day the most worn node below 70% (and not broken) is serviced with parts from your bag or storage |

Routines run on the game clock from the power tick (`WorkshopManager.energy_monitor_tick` calls `Automation.tick`). Each whole game hour since the last run is processed in order, capped at 24 hours, so sleeping catches up without flooding. Routines never give you XP; you level by doing things yourself.

The last 12 things the crew did are kept in a log shown on the Crew and skills screen, with a running count per routine.

## Screen

**Workshop menu → Crew and skills.** Two tabs:

- **Workshop routines**: each routine's state (locked with the reason, ready, or running with who), what it does, who could do it, a live status line, and a button per recruited candidate. Tap a name to put them on; tap again or Stop to take them off.
- **Skills**: six cards with level, progress and both abilities, unlocked or not.

The character tab of the inventory screen lists the six skills too.

## Saves

`game.skills` now holds six keys. `workshop` gains `crew` (routine → person), `auto_hour`, `auto_log` and `auto_stats`. Older saves load with nobody on a routine and their skills split as above. Save version stays 3.

## Tests

`ONLY=auto` runs the 73 checks for this milestone: skill data, old names and levels, migration of an old save, every ability, every routine (unlocks, staffing, timing, catch-up, power shedding, fault reports, daily service), saves, and the screens in the running game. `SHOTS=auto` takes screenshots 67 to 69.

## Screenshots

![Workshop routines](screenshots/67_crew_routines.png)
![Skills](screenshots/68_skills.png)
![Skills on the character tab](screenshots/69_inventory_skills.png)
