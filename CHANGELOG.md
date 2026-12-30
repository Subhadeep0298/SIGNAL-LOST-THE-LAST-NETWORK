# Changelog

## 4.0.0: Street level (2026-12-30)

Built on Afterlight 3.0 (made by Astra), which added painted textures, portraits, modelled districts, the Field Guide and the Night Shift radio game to 1.0. All of that is here, plus:

- A street-level camera: behind the shoulder, low enough to see the sky and skyline. Swipe to look, pinch to zoom, and it turns behind you as you walk. It stays out of walls. The old angle is Settings > View > Overhead.
- New people: sculpted characters on a real skeleton, with walking, running and idle movement. Each of the 12 named survivors is dressed to match their portrait, and they look at you when you come near.
- A sky with moving cloud, a city skyline with a blinking mast, hills, and sea at the harbour and platform.
- Windows across the city light up as you finish chapters, connect settlements and repair the street.
- Rain soaks the streets, leaves puddles with ripples that reflect the sky, and they dry out afterwards.
- Indoor places have ceilings and walls. Level B stays dim until you restore its power.
- New wrecked car, radio van, road barriers, road surface and burn barrel fire.
- Lighter: Afterlight's 57 MB of scenery is 7 MB, split into chunks with lower-detail versions for distance. Textures are compressed for the phone's GPU instead of unpacked at start.
- Settings: view, look speed, invert, turn with me, and a 30 fps battery saver.
- Messages moved to the left edge so they no longer cover your character. Speech stays the same size and on screen.
- Fixed from Afterlight: textures were lost when you changed graphics quality; the Maple Row answering machine was behind a fence; the market's repeater mast overlapped a stall.
- 19 new checks (804 in total), including that everything you can use in all 14 districts can be walked to.
- Saves are still version 3.

## 1.0.0: The complete story (2026-12-30)

- Chapters 3 to 6: DEAD FREQUENCIES, THE NETWORK, THE SOURCE and LAST TRANSMISSION, with 16 missions, four endings and an epilogue shaped by your decisions.
- Three districts: Cinder Hill Earth Station, Meridian Level B and Lantern Control, Node One.
- Three builds: low-noise preamplifier, short wave transceiver and Lantern uplink.
- New screens: The Lantern file, satellite tracking, short wave, emergency power board, incident wall and epilogue.
- Side stories: Night Tapes (six hidden recordings), The Other Varga and Radio Watch.
- Fixed: a long blueprint list pushed the bench's board and test button off the screen.
- Fixed: an interact prompt could stay on screen after you left the district.
- Fixed: waiting a time that isn't a multiple of ten minutes lost the remainder.
- Bench footprints show only the part reference when the full name would run under the pins.
- `tests/run_all.sh` runs every suite in parallel. 93 new checks (785 in total).
- Saves are still version 3. Older saves continue at Chapter 3 once Chapter 2 is complete.

## 0.12.1: Fix for empty conversation boxes (2026-12-15)

- Fixed: when a conversation offered replies (the Harbor radio call, talking to survivors), the box could grow far taller than the screen and show up empty, because long reply buttons measured themselves before they knew their width. Replies now wrap inside buttons of normal height.
- Fixed: Elena's last line when she joins you was empty. She now says something, and any line with no words is skipped instead of showing an empty box.
- Starting a new game or loading a save in the middle of a conversation now closes the box.
- A new test plays every conversation down each branch in four game states and checks the real box on screen.
- 8 new checks (692 in total).

## 0.12.0: Supply respawn and Chapter 2, part two (2026-12-13)

- Supply respawn: searched containers fill up again. Once a container is empty, fresh parts turn up after 12 in-game hours (rare stashes and caches take twice as long). A refill brings back most of what was there plus sometimes a common component, so building many devices never runs you dry. Containers never pile up if you stay away. Notes, devices and quest items never respawn.
- Settings, Controls and gameplay: Supply respawn Off, Slow (24 h), Normal (12 h) or Fast (6 h).
- Empty containers say when they restock, both on the map label and in the container screen, and a short message tells you when fresh supplies have turned up.
- Chapter 2 now has a second part, "The Other Eight", after the decision:
  - Brownout (if you relinked): bring every network node back to 75% condition and give Leila a backup battery for St. Agnes.
  - Holding Out (if you stayed islanded): build the warden a solar charger and send Mara medical supplies and water as a peace offering.
  - Node Five: record a new burst and crack a second cipher. Its message depends on your decision.
  - Carrier East: aim the tower Yagi east (60 to 120 degrees) at dawn (05:00 to 08:00) and send the carrier. Rivermouth, node five of nine, answers, with a new character, Ines Varga.
  - Once Chapter 2 is complete, Rivermouth sends a parcel of parts to workshop storage every morning at 07:00.
- The 104.3 transmission screen shows the aftermath tasks, the second cipher and the carrier east status, with a button to open the network console.
- Saves still version 3. A 0.11 save that finished at the decision opens with part two waiting.
- 54 new checks (684 in total).

## 0.11.0: Chapter 2, FIRST CONNECTION (2026-12-13)

The eighth milestone of the expansion. An optional storyline that opens after Chapter 1; no Chapter 1 mission, dialogue or outcome changed.

- Four new missions about the encrypted transmission: log the new data bursts on 104.3 in three districts (by recording with the field scanner or through connected settlement nodes), decrypt them with four key wheels, hear the survivor groups, and decide.
- Survivor groups with different readings of the message: Harbor and the Railyard Camp want the city relinked; St. Agnes Hospital and the civil defence desk (new character Imani Reyes) fear what that would do. Each can be reached by radio, over your network, on your crew or in person.
- A decision with real effects. Relinking gives the workshop 60 W from the city line but sends a surge through every network node (much smaller with the substation restored). Holding the city islanded slows node wear by a quarter and brings medical supplies. Trust shifts with each group. Earlier choices change what is said.
- A new screen, The 104.3 transmission, in the Workshop menu, with the burst log, the cipher wheels, the groups and the decision, plus a Chapter 2 completion card.
- Conversations with many choices now grow upwards and stay on screen on small displays.
- Saves still version 3, with no new section. Older saves load with Chapter 2 waiting.
- 56 new checks (630 in total).

## 0.10.0: Skills and workshop automation (2026-12-13)

The seventh milestone of the expansion. Chapter 1 plays exactly as before, and the old skill levels that contracts, receivers and the backpack use come out the same.

- Six skill areas instead of three: electronics, RF engineering, power systems, networking, exploration, and repair and maintenance. Each grows from its own kind of work.
- Levels 2 and 3 of every skill unlock a new capability, never just a bigger number: sorting scrap by hand, a peak finder on the scanner sweep, close-in direction finding, field repairs with spare mechanical parts, a remote bypass for a burnt relay driver, walking through fog at full speed, spotting hidden stashes, and four crew routines.
- Workshop automation: battery charging, component sorting, power monitoring, network monitoring and equipment maintenance. Each unlocks with its skill and equipment and runs only with a recruited specialist who suits it, one routine per person. Routines run hour by hour on the game clock, catch up after a sleep (up to a day), log what they did and never level your own skills.
- A Crew and skills screen in the Workshop menu, with every routine's state, who can do it and a live status line, and every skill with what its levels unlock. The character tab lists the six skills.
- Saves still version 3. Older saves split their old XP across the new skills with every total kept, and start with nobody on a routine.
- 73 new checks (574 in total).

## 0.9.0: Day and night, weather and world restoration (2026-12-13)

The sixth milestone of the expansion. Night looks exactly as before and the old weather keeps its effect on solar, signal loss and noise.

- A day and night cycle on the game clock: sunrise, overcast daylight with a moving sun and shadows, sunset and night, blended smoothly. The lab annex and the Underground stay dark.
- Two new kinds of weather: fog (thick air, less solar, slower walking between districts) and gale (no mast work). Storms also stop mast work. Rain and fog let water into network nodes, wind damages antennas.
- Walking at night costs 25% more energy until your street lights work.
- City restoration: street lights on your street, a community radio station on FM 97.9, the Eastside substation feeder and the Maple Row shelter. Each is done on site with parts and changes the world: lamps, an ON AIR sign, floodlights, a lit shelter, a stronger street feed, a quieter VHF band and a daily pantry.
- A City restoration screen in the Workshop menu that also explains today's conditions.
- Built for phones: the sky only re-bakes when its colours move, no new particles or shadowed lights.
- Saves still version 3, with no new keys. Older saves load with nothing restored.
- 67 new checks (501 in total).

## 0.8.0: Communication network (2026-12-12)

The fifth milestone of the expansion. Chapter 1's tower, antenna, Harbor link and carrier work exactly as before; the network is a second radio system that starts once the tower is repaired.

- A backbone network on 446 MHz: a hub at the workshop, a relay station on Kestrel Ridge, three solar repeaters and six settlement nodes, each built on site in its district with real parts.
- Every hop uses the game's link budget, with three channels, hidden transmitters that interfere when they can't hear each other, link capacity in voice channels, routing along the widest path with load balancing, and congestion that cuts service.
- Power management: transmitter power (50 mW, 500 mW, 2 W), solar charging by daylight and weather, batteries that can run flat overnight, and solar and battery upgrades. The hub draws from the tower circuit.
- Wear and maintenance: condition falls faster in rain, storms and on the exposed ridge; worn nodes fail with one of five faults that you inspect and repair on site; service visits restore them. Sam warns early and spots faults, Tomas halves the wear.
- A Network operations screen (from the Workshop menu or any node site): a live map with link quality, load, congestion and traffic, and an inspector for every node with signal, power, battery, condition, settlement service and controls.
- Connected settlements send supplies to workshop storage once a day. Five communication contracts: the hospital, the Railyard camp, emergency services, a regional network and the two research sites.
- Story: journal entries per settlement, a clue about the carrier, and a regional network opens a new district, the Harbor Docks.
- Saves still version 3. Older saves load with no network.
- 61 new checks (434 in total).

## 0.7.0: Radio investigation (2026-12-12)

The fourth milestone of the expansion. Chapter 1's radio, its stations and the carrier work exactly as before.

- A field scanner and direction finder, from Sam's new direction finding kit. It opens from the Workshop menu anywhere in the city, or as WIDEBAND on the workshop radio.
- Three bands: FM, VHF (136 to 174 MHz) and UHF (400 to 470 MHz), with 5 kHz tuning, a scan button, three receiver filters (narrow, standard, wide) and three spectrum spans, with the waterfall.
- A signal meter with SINR, a quality reading and hints about noise, interference from a nearby signal, a partly covered filter or an overloaded receiver. Receiver sensitivity improves with the comm skill.
- Recording (hold a signal for 4 seconds) and identification, with a quality threshold for each kind of signal (voice, data, morse, beacon, noise). The carrier gives a special analysis and has no single direction.
- A directional antenna you aim by dragging a compass dial, a sweep that plots signal strength against bearing, and bearings taken from different districts. Two good bearings at a wide enough angle locate the source; bearings and the estimate show on the city map.
- Three signal hunts from Sam: a voice loop on FM, wide hash that drowns the railway band, and data bursts on 433 MHz next to a key fob that only a narrow filter separates. Each ends at a marked site in a district with a find and rewards.
- Background signals: the marine channel, the railyard camp net, substation noise, a morse weather beacon and a key fob.
- Saves still version 3. Older saves load with default scanner settings and nothing recorded.
- 66 new checks (373 in total).

## 0.6.0: Lab annex and contracts (2026-12-12)

The third milestone of the expansion. Chapter 1, the street, the districts and the existing circuit bench play exactly as before.

- A lab annex under the workshop, reached by a floor hatch once the workshop has power: a corridor and four rooms to set up (advanced electronics, RF, battery and, after Chapter 1, manufacturing), each lit and furnished as you install equipment.
- 20 instruments and machines, each with a real effect: a live oscilloscope, readings compared with a healthy board, better reception, a stronger tower antenna and transmitter, more battery capacity and solar charging, an energy monitor that sheds load before the breaker trips, scrap sorting, PCB etching, copies of modules, and automatic storage.
- Ten circuit projects with drawn schematics: pick part values, power up, and the board is simulated. Parts that overheat burn out (unless the programmable supply is installed). Three are repairs: probe the voltages, find the fault, replace the part. Each ends with a short lesson.
- A small electrical simulator for these projects, with a separate check that a circuit makes sense first. The old circuit bench is untouched.
- A contract board in the workshop and the annex: 13 jobs from the survivors with up to three difficulty levels, optional challenges with bonus rewards, and only jobs you can actually finish.
- New parts (zener and rectifier diodes, electrolytic capacitors, Li-ion cells, flat 9 V batteries, blank PCBs) in district containers and trader stock, and ten new modules you can build.
- A labs circuit on the power panel (45 W with three rooms).
- Saves still version 3. Older saves load with no rooms built and an empty board.
- 77 new checks (307 in total).

## 0.5.0: Districts (2026-12-12)

The second milestone of the expansion. Chapter 1 and the street play exactly as before; the city opens up around them.

- A city travel map, opened from the route board by the bus stop, from the Workshop menu, or from the exit sign in any district. It shows every district, where you are, the route, the walk time and the energy it costs. Walking takes game time (40 m a minute) and energy; with Noor in your crew it costs 40% less energy.
- Ten districts, each built only while you're there (one at a time, so the phone only draws one): Maple Row (homes), Lamington Electronics Market, Cannery Industrial Estate, St. Agnes Hospital, Kestrel University, Meridian Research Annex, Eastside Substation, Kestrel Ridge Relay, the Civil Defence Bunker and Railyard Camp.
- Each district has its own look and lighting, several containers to search (some rare), notes that tell what happened there, and a hidden stash.
- Districts unlock as the story moves: powering the workshop, Bill's radio, meeting Asha, the tower, a telescope log, a bunker keycard and finishing Chapter 1. New places are announced and added to the journal.
- Hazards: live transformers at the substation hurt you, the wind at the relay wears you out, and the bunker has no daylight.
- Three new survivors: Leila the medic at the hospital (Bill's daughter, recruit her for the field medic perk), Noor the explorer at the university (the scout perk shows hidden stashes and makes walking cheaper) and Elena the camp leader at the railyard (fix the camp's radio, trade with her, recruit her as organiser). Two new side jobs, "Bill's Daughter" and "The Dish on the Roof".
- Five new items, including antibiotics and the bunker keycard.
- Fixes: health no longer creeps back from zero, so passing out works properly; the objective arrow no longer points at the street from a district.
- Saves still version 3. Where you are is saved; older saves start at the workshop.
- 64 new checks (230 in total).

## 0.4.0: Survivors (2026-12-12)

The first milestone of the big expansion. Chapter 1 plays exactly as before; everything here is added around it.

- Five survivors on your street: Ravi (trader), Bill (retired bus driver), Tomas (mechanic), Asha (engineering student) and Sam (radio operator). Each has a look of their own, personality, background, skills, a name tag, short lines when you walk past, and turns to face you.
- Branching dialogue: conversation hubs you can come back to, choices that appear only when they make sense, locked choices that say what they need, trust that changes with what you say, story decisions that are remembered, and dialogue actions (give, take, start a job, recruit, open a screen).
- Three side jobs given in conversation: chips for Ravi, a battery for Bill's radio (which reveals the hospital shelter), and a tool kit for Tomas.
- Recruiting with real effects: Tomas repairs the fallen power line (+45 W into the battery day and night, the sparks stop), Asha gives +25% build XP and salvages scrap boards into parts, Sam adds 1.5 dB of receiver sensitivity. Recruits move into the workshop.
- Trading with Ravi: sell what you don't need for credit, buy from stock that refreshes daily; prices drop as he trusts you.
- People tab in the Field Kit: everyone you've met, their relationship, skills, recruit requirements, and one gift a day (liked gifts count more).
- Saves are now version 3. Older saves load with nobody recruited.
- 64 new checks (166 in total).

## 0.3.0: Premium look (2026-12-12)

Everything new is generated in code or is an open-licensed font, so the game files grow by under 1 MB (the exported game data is about 2.2 MB; an Android install is roughly 30 to 45 MB with the engine).

- Procedural surfaces: concrete, plaster, brick, pavers, asphalt with cracks, wood grain and brushed metal, each with colour variation, bumps (normal maps) and roughness. Generated at load from noise, mapped in world space so every block gets them.
- Wet streets: rain makes asphalt and pavements glossy with puddle patches that reflect lamps and neon, then they dry slowly when it stops. A dark night sky gives metal and water something to reflect.
- Lighting: AgX tone mapping keeps neon and sodium lamps rich instead of clipping to white; softer, wider bloom; gentle contrast and saturation.
- Light shafts under the street lamps and workshop ceiling lamps (they flicker with the lamp and switch off with the power).
- Screen finish: teal shadows and amber highlights, vignette, fine film grain, a red edge pulse when health is low, a white-blue lift on lightning, and slight lens colour fringing on High.
- Rain splashes around the player outdoors, dust drifting in the workshop air, a soft contact shadow under the player, and correctly sized sparks and fire.
- Title screen: night sky gradient, moon, a hazy second skyline that drifts, lightning with distant thunder, and a vignette.
- UI: Rajdhani display font for headings and buttons, panels with a drop shadow and lit top edge, glowing hover states.
- Graphics quality still scales it all: Low keeps only the surface colour (no post effects, light shafts or splashes), Medium adds detail and post effects, High adds wider bloom, colour fringing and more splashes.
- 5 new tests (102 in total).

## 0.2.0: Fixes and polish (2026-12-12)

Bugs fixed
- Pause now really pauses: the clock, hunger, thirst, weather and the world stop while the pause menu is open, and music dips. Settings or Save/Load opened from the pause menu go back to it.
- The Yagi antenna could be built without its mechanical parts. Builds now check and take every material, once.
- A mission started by another mission ignored objectives you had already done (for example a receiver built early) until something else happened. It now picks them up straight away.
- Tapping Continue twice on the chapter card started the intro twice and saved twice.
- Leaving the game for the menu or reloading a save sometimes silenced the next screen's ambience.
- Rain and wind sounds no longer depend on which scene set them last, and quit no longer saves twice.
- Removed an engine error on the electronics bench when the board was small (font size 0).

Gameplay and controls
- Objective compass: an arrow at the screen edge points to the next objective with its distance, and a distance tag sits over nearby markers.
- Floating touch joystick: touch anywhere in the lower left to move, with a dead zone and no stuck movement when a panel opens.
- Running needs a breather: when energy runs out you can't sprint again until it recovers a little.
- Warnings when food, water or health run low, and the low bars pulse.
- Story items now ask before you discard them and say what they are needed for. Deleting a save slot asks for a second tap.
- Keyboard: 1 to 4 pick dialogue replies, E or Space continue the chapter card, I, Tab and M close the panel they opened.
- The chapter complete card shows your stats (play time, devices built, techs, journal entries, link quality).

Look, sound and speed
- Panels slide in instead of only fading.
- Autosaves show as a quiet "Saved" line instead of a popup over the action.
- Ambience is muffled and quieter indoors, and follows the weather and power.
- Crossfades between music tracks no longer cut out when tracks change quickly; repeated identical sounds in the same instant are merged.
- The electronics bench draws its grid in one batch: about half the draw calls (1031 to 544).
- 16 new automated tests (97 in total).

## 0.1.0: Milestone 1, vertical slice (2026-12-11)

- Chapter 1 "The Silence" is playable from start to finish: 7 main missions and 2 side missions.
- Workshop with 10 interactive stations, and a street with lootable containers, a wrecked car and a cell tower.
- Electronics bench with guided and advanced assembly, fault diagnosis and a multimeter. Three blueprints: LED tester, FM receiver, Yagi antenna.
- Signal simulator (log-distance path loss, obstacles, weather, noise, directional antennas) driving the radio, the network console and links.
- Live procedural radio audio, spectrum analyser and frequency scanning.
- Power grid, weather, survival stats and a 20-tech research tree.
- Autosave plus 3 manual save slots, with versioning, checksums and backup recovery.
- Touch controls, settings, wardrobe, pause and credits.
- 81 automated tests and a screenshot runner.
- Android export preset and a signed debug APK.
