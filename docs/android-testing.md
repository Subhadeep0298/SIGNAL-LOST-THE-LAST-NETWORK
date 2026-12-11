# Android testing

Three layers, from cheapest to most real:

1. **Automated, every push (CI, headless).** The test suite drives the Android lifecycle through Godot's own notifications: back button, app paused/resumed, focus loss, plus synthetic multitouch through the viewport. It catches logic bugs, not device bugs.
2. **`tools/android/device_check.sh` (adb, about 5 minutes).** Installs the APK on a connected phone and checks install, cold start, crashes, back button, background/resume, the autosave, memory and frame stats. Writes a report folder.
3. **Manual checklist (below, about 20 minutes per device).** Multitouch feel, gameplay, layout on the real cutout, performance with the in-game overlay.

**Status:** layers 1 and 2 are written and layer 1 runs in CI. No physical device or emulator was available while building 0.3 (the build machine cannot download the Android SDK), so layers 2 and 3 have **not been run yet**. Results go in the table at the end.

## Bugs found and fixed by the lifecycle tests (0.3)

| Bug | Effect on a phone | Fix |
|---|---|---|
| `quit_on_go_back` was on (Godot default) | The Android back button **closed the game** instead of opening the pause menu | Off in `project.godot`; back closes the open panel, else opens pause; on the main menu it closes a panel, else exits |
| Held touches survived backgrounding | Finger on the joystick when a call or the notification shade arrives: Android never sends the release, so the player **kept walking** on return | `Game.release_touches()` on pause and focus loss (joystick, run, camera gestures) |
| Resume dropped straight into play | Survival timers running before the player has their hands on the phone | Resume opens the pause menu |
| Loading a save from the pause menu | The old game's exit ran after the new game's start and cleared `in_game`: **clock stopped and autosave silently disabled** until restart | `main.gd` removes the old game immediately |

## Device matrix

Test at least one device per row. Aspect ratios match the layout audit (16:9, 19.5:9, 20:9).

| Class | Example | Why |
|---|---|---|
| Low-end, Android 7 to 9, 2 to 3 GB, Mali/Adreno 3xx-5xx | Galaxy A10, Redmi 7A | 30 FPS target, Low quality, minimum API 24 |
| Mid-range, 19.5:9 or 20:9 with a punch hole | Galaxy A5x, Pixel 6a | 60 FPS target, safe areas, the common case |
| Tablet or 16:9 | any | Wide layout, large touch area |

## Manual checklist

Use a debug APK (CI artifact or `docs/android-build.md`). Turn on Settings > Performance overlay.

| # | Area | Steps | Expected |
|---|---|---|---|
| 1 | Install | Install from the APK | Installs; icon and name "Signal Lost" |
| 2 | Startup | Launch from the icon | Main menu within 5 s, landscape, no black bars, nothing under the cutout |
| 3 | Rotation | Rotate the phone both ways | Stays landscape; flips 180 degrees cleanly; HUD stays clear of the cutout on both sides |
| 4 | Gameplay | New game, finish the intro, power the workshop, build the LED tester | Everything responds to touch; text readable at arm's length |
| 5 | Multitouch | Hold the joystick with the left thumb and, at the same time: press RUN, tap the interact button, swipe the camera with the right thumb, pinch | All work together; the camera never moves when you start on a button; letting go of one finger does not affect the others |
| 6 | Touch vs UI | Open the bench; drag parts and wires; scroll the parts tray | Board takes drags; the world camera does not move behind panels |
| 7 | Back button | In game, press back; press back again; open the bench and press back; press back on the main menu | Pause opens; pause closes; bench closes; app exits from the menu |
| 8 | Background | Walk with the joystick held, pull down the notification shade, let go, close the shade | Player stopped; game is fine |
| 9 | Resume | Press home, wait 30 s, return | Pause menu is showing; time did not pass; audio resumes |
| 10 | Save/load | Rest at the cot (saves), force-stop the app (Settings > Apps), relaunch, Continue | Progress restored; in-game clock runs (watch the HUD time) |
| 11 | Load from pause | Pause > Load another slot, play 2 minutes, background the app, relaunch | Clock ran after the load and the autosave has the latest progress |
| 12 | Memory | Play 10 minutes, inside and outside; `adb shell dumpsys meminfo com.signallost.lastnetwork` | Total PSS under 600 MB on a 3 GB phone; no growth after re-entering the street a few times |
| 13 | Performance | Overlay on; stand in the street in rain at Low / Medium / High | Low-end: 30 FPS or better at Low. Mid-range: 60 at Medium. If auto quality steps down, the toast says so |
| 14 | Thermal | Play 15 minutes at the device's default quality | No throttling below the targets above; phone warm, not hot |
| 15 | Interruptions | Receive a call or alarm mid-game | Game pauses and saves; resumes to the pause menu |
| 16 | Storage full / low battery | Optional | Saving fails with a message, never a crash |

## Running the adb script

```
tools/android/device_check.sh build/signal_lost_debug.apk
```

It asks you to start a game and to play for a minute at two points. The report folder has `report.md`, `logcat.txt`, `meminfo.txt`, `gfxinfo.txt` and, on debug builds, the list of save files.

## Results

| Date | Device | Android | Build | Script | Manual (1-16) | Notes |
|---|---|---|---|---|---|---|
| | | | | | | |
