# Chapters 3 to 6 (spoilers)

The rules are in `scripts/systems/saga.gd`, the words in `tools/story_data.gd`. Chapter 3 opens when Chapter 2 is complete. Each later chapter opens when the one before it ends. The way in is always **Workshop menu > The Lantern file**, which also shows the current objective.

## What happened

Lantern is a ring of 66 satellites and nine ground nodes, built by Meridian to keep people talking in a disaster. Meridian found Greyfield, a self-copying fault in the firmware of nearly everything that talks. Ruth Halden had Lantern silence the world before the fault's clock ran out. The nine nodes were meant to lift the silence after nine hours. They lost each other instead, and Lantern has been asking for a quorum on 104.3 ever since.

## Chapter 3: DEAD FREQUENCIES

1. **Ghosts on the Band**: record and identify the copies on 107.3 MHz, 152.650 MHz and 468.100 MHz.
2. **Where the Echo Lives**: take two bearings on 468.100 MHz from different districts. They cross at Cinder Hill.
3. **Cinder Hill**: visit the earth station, check the repeater, build and fit the low-noise preamplifier.
4. **Overhead**: follow a satellite across the sky chart from the dish desk. Drag to aim and lead it, because the motors are slow. It takes 26 seconds of lock. Progress carries over between passes.

## Chapter 4: THE NETWORK

1. **A Seat at the Table**: connect three settlements and hold a council.
2. **Twelve Channels**: settle the diesel argument, then share 12 channels. Minimums are St. Agnes 3, Harbor 2, Railyard 2, Maple Row 1 and civil defence 1.
3. **Over the Horizon**: build the short wave transceiver and reach the other nodes. Each needs the right bearing, band and hour. Low bands carry at night, high bands by day. Five of nine nodes make a quorum (this city and Rivermouth already count).
4. **Who May Speak**: choose the network's charter.

## Chapter 5: THE SOURCE

1. **The Floor Below**: open the service lift at the Meridian annex.
2. **Cold Start**: the generator holds 1180 W, and motors draw more while starting. Solution: ventilation, server cooling, archive servers, corridor lights, door locks. Leave the situation wall off.
3. **Forty-Eight Minutes**: read the notes across the city and put the night in order.
4. **The Source**: play the archive recording and decide who should know.

## Chapter 6: LAST TRANSMISSION

1. **Due East**: build the Lantern uplink and take Mara's boat.
2. **Lamp Lit**: meet the keeper of node one.
3. **Roll Call**: call the nodes together and enter the release key (2 1 3 7).
4. **Last Transmission**: choose what to ask, then hold the uplink on a satellite until it is sent. The choice can change until then.

| Ending | Message | Nodes needed | Lasting effect |
|---|---|---|---|
| Dawn Chorus | ALL CLEAR | 5 | 60 W more from the city line |
| The Last Network | OPEN TO THE NINE | 9 | network nodes wear half as fast |
| Empty Sky | STAND DOWN | 5 | receivers hear 1.5 dB better |
| The Long Watch | KEEP HOLDING | none | the carrier stays on 104.3 |

The epilogue has up to ten pages, which depend on the ending, earlier decisions, recruits and side stories. The game carries on afterwards.

## Side stories

- **Night Tapes**: six recordings from 03:12, at Maple Row, St. Agnes, Kestrel Ridge, the civil defence bunker, Cinder Hill and Level B.
- **The Other Varga**: Tomas's sister is Ines at Rivermouth.
- **Radio Watch**: Elena's missing operator, Arjun.

## State

Save version is still 3. Progress is held in flags (`c3_*` to `c6_*`, `chapterN_complete`, `ending_*`), missions, `NpcManager.decisions` and `GameState.world`. Older saves with Chapter 2 complete load with Chapter 3 waiting.
