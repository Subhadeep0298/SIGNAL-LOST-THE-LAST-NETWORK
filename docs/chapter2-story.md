# Chapter 2: FIRST CONNECTION (0.11)

An optional storyline about the encrypted transmission. It opens only after Chapter 1 is complete and changes nothing in Chapter 1: no Chapter 1 mission, dialogue or outcome is edited, and Chapter 1 does not chain into it. The player starts it when they want to.

## How it starts

- Workshop menu → **The 104.3 transmission** → *Listen to the carrier*, or
- ask Sam "There's something riding on the carrier now."

Starting it moves the game to chapter 2 (which opens the research marked for chapter 2, such as Power Electronics and RF Transmitters) and hands over the field scanner if the player never got it from Sam.

## The four missions

| Mission | What the player does | Systems it uses |
|---|---|---|
| Echoes in the Carrier | Get copies of the new data bursts on 104.3 from three districts: record the carrier with the field scanner in each place, or connect settlement nodes, whose operators log the bursts for you. | Radio investigation (0.7), network (0.8), travel (0.5) |
| The Key | Decrypt the bursts. Each of four wheels shifts every fourth letter, so progress shows as you turn them. The key is the four numbers the carrier has always counted: 7 3 1 2. A hint is on hand. | Clues from Chapter 1 |
| Two Answers | Hear one survivor group that wants the city relinked and one that fears it (see below). | Survivors (0.4), network, travel |
| Quorum | Decide what the city sends back. You can only choose once. | Network, restoration (0.9) |

The decrypted message: *CONTINUITY NODE FOUR OF NINE. CITY GRID ISLANDED AT THREE TWELVE BY CASCADE GUARD. HOLDING FOR QUORUM. ANSWER SYNC TO RELINK ALL FEEDERS AT ONCE.* An automatic grid protection system cut the city into islands at 03:12 and is still waiting for enough nodes to answer. This city is node four of nine, which points beyond the city for later chapters.

## The survivor groups

| Group | Who | View | How to reach them |
|---|---|---|---|
| Harbor Settlement | Mara | Wants the city relinked (the desalination pump, the cold store) | The Chapter 1 radio link, from this screen or the comm lab radio |
| Railyard Camp | Elena | Wants it relinked (power for the rail line) | Railyard camp node connected, Elena on your crew, or visit |
| St. Agnes Hospital | Dr. Leila Okoye | Fears it (a surge into the fridges and oxygen) | St. Agnes roof node connected, Leila on your crew, or visit |
| Civil defence desk | Imani Reyes (new) | Fears it, and explains the drill: restore the substation first | Civil defence emergency desk node connected, or visit the Underground |

Mara also asks how much you tell her; that choice is saved as the decision `harbor_told` (`all` or `hope`).

## The decision and what it changes

| | Answer the sync (relink) | Send HOLD (keep the districts islanded) |
|---|---|---|
| Power | The workshop gets 60 W more on its city line | No change |
| Network | Every built node takes a surge: 35% condition, or 10% if the substation is restored first | Nodes wear 25% more slowly from then on |
| Supplies | None | 2 first aid kits, antibiotics and a lithium battery pack |
| People | Mara and Elena trust you more; Leila and Reyes less | Leila and Reyes trust you more; Mara a little and Elena more clearly less |
| Ending | The carrier now counts "five of nine" | The bursts stop; the carrier keeps counting |

The Chapter 1 decision about answering the carrier changes what Sam says at this point. A "Not yet" option and a confirmation step let the player back out before committing. A Chapter 2 completion card follows, with the outcome and the chapter stats.

## Code

- `scripts/systems/story.gd` (`Story`): mission order, the burst log, the cipher, the groups and how to reach them, the decision and its effects (`feed_bonus_w`, `wear_mult`, `NetGrid.surge`).
- `scripts/ui/transmission_panel.gd`: the screen (status, burst log, decryption wheels, groups, decision). Large buttons for touch.
- Data in `tools/build_data.gd` (`_chapter2`): missions `c2_01_echoes` to `c2_04_quorum`, dialogues `c2_*`, the character `warden`.
- Hooks: recordings (`RfManager.save_recording`), network changes (`NetGrid._status_changed`), node wear, the street feed, the HUD free-roam line, the comm lab radio call, Sam's dialogue and the chapter card in `game.gd`.
- The conversation box now grows upwards, so dialogues with many choices stay on screen on small displays.

## Saves

No new save section and no version bump. Chapter 2 state is missions, `c2_*` flags, the decisions `quorum` and `harbor_told` (with the matching `decision_*` flags), and `world.c2_wheels` for the wheel positions. Saves from before 0.11 load with Chapter 2 waiting to be started; damaged wheel values are ignored.

## Tests

`ONLY=story` runs the 56 checks: data and the untouched Chapter 1, the gate, starting, burst logging by recording and by network, the cipher maths and partial progress, reaching each group, both sides needed, saving mid-chapter, "Not yet" and going back, both outcomes and their effects (including a restored substation), the decision being final, Sam's offer, and old saves. `SHOTS=story` renders screenshots 70 to 75.

## Screenshots

![Burst log](screenshots/71_ch2_bursts.png)
![Decryption wheels, two of four right](screenshots/72_ch2_cipher.png)
![Survivor groups and the decision](screenshots/73_ch2_groups_decision.png)
![The decision](screenshots/74_ch2_decision.png)
![Chapter 2 complete](screenshots/75_ch2_complete.png)
