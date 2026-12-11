#!/usr/bin/env bash
# On-device smoke test for Signal Lost. Needs adb and one connected device
# (USB debugging on). Usage:
#   tools/android/device_check.sh path/to/signal_lost.apk [report_dir]
# Covers what adb can drive: install, cold start time, crash scan, back
# button, background/resume, rotation lock, memory, frame stats and the
# autosave written when the app is backgrounded. Multitouch, gameplay and
# visual checks are manual: see docs/android-testing.md.
set -uo pipefail
APK="${1:?usage: device_check.sh app.apk [report_dir]}"
PKG="com.signallost.lastnetwork"
OUT="${2:-device-report-$(date +%Y%m%d-%H%M%S)}"
mkdir -p "$OUT"
LOG="$OUT/report.md"
pass=0; fail=0
note() { echo "$*" | tee -a "$LOG"; }
ok()   { note "- PASS $*"; pass=$((pass + 1)); }
bad()  { note "- FAIL $*"; fail=$((fail + 1)); }
foreground() { adb shell dumpsys activity activities 2>/dev/null | grep -E "mResumedActivity|topResumedActivity" | grep -q "$PKG"; }
running() { adb shell pidof "$PKG" >/dev/null 2>&1; }

command -v adb >/dev/null || { echo "adb not found (Android platform-tools)"; exit 2; }
[ "$(adb devices | awk 'NR>1 && $2=="device"' | wc -l)" -eq 1 ] || { echo "Connect exactly one device (adb devices)"; exit 2; }

note "# Signal Lost device check"
note ""
note "Device: $(adb shell getprop ro.product.manufacturer | tr -d '\r') $(adb shell getprop ro.product.model | tr -d '\r'), Android $(adb shell getprop ro.build.version.release | tr -d '\r') (API $(adb shell getprop ro.build.version.sdk | tr -d '\r')), ABI $(adb shell getprop ro.product.cpu.abi | tr -d '\r')"
note "Screen: $(adb shell wm size | tr -d '\r' | tail -1), $(adb shell wm density | tr -d '\r' | tail -1)"
note "APK: $APK"
note ""

# 1. Install
adb uninstall "$PKG" >/dev/null 2>&1
if adb install -r "$APK" > "$OUT/install.txt" 2>&1; then ok "install"; else bad "install ($(tail -1 "$OUT/install.txt"))"; note "Stopping: nothing else can run."; exit 1; fi

# 2. Cold start
adb logcat -c
START=$(adb shell am start -W -n "$PKG/com.godot.game.GodotApp" 2>&1 | tr -d '\r')
echo "$START" > "$OUT/start.txt"
TT=$(echo "$START" | awk -F': ' '/TotalTime/{print $2}')
if [ -n "$TT" ]; then ok "cold start: ${TT} ms to first frame (target under 5000 ms)"; else bad "cold start (see start.txt)"; fi
sleep 8
running && ok "running 8 s after launch" || bad "process died after launch"

# 3. Rotation lock (landscape)
adb shell settings put system accelerometer_rotation 0
adb shell settings put system user_rotation 0
sleep 2
ORIENT=$(adb shell dumpsys input | grep -m1 -E "SurfaceOrientation|orientation=" | tr -d '\r')
note "- INFO orientation after forcing portrait: $ORIENT (expect landscape: 1 or 3 / ROTATION_90/270)"
adb shell settings put system accelerometer_rotation 1

# 4. Back button on the main menu leaves the app (main menu has nothing open)
adb shell input keyevent KEYCODE_BACK
sleep 2
if running && foreground; then note "- INFO back on the main menu kept the app open (a panel was open?)"; else ok "back on the main menu leaves the app"; fi

# 5. Start a game: tap Continue/New Game is manual. Ask the tester.
adb shell am start -n "$PKG/com.godot.game.GodotApp" >/dev/null 2>&1
note ""
note "Start a new game (or Continue) on the device, walk a few steps, then press Enter here."
read -r _
adb shell input keyevent KEYCODE_BACK
sleep 1
foreground && ok "back in game keeps the app open (pause menu should be showing: check the screen)" || bad "back in game closed the app"
adb shell input keyevent KEYCODE_BACK
sleep 1

# 6. Background and resume
adb shell input keyevent KEYCODE_HOME
sleep 3
running && ok "survives going to the background" || bad "killed when backgrounded"
if adb shell run-as "$PKG" ls files 2>/dev/null | tr -d '\r' | grep -q "saves"; then
  adb shell run-as "$PKG" ls -l files/saves 2>/dev/null | tr -d '\r' > "$OUT/saves.txt"
  grep -q "auto" "$OUT/saves.txt" && ok "autosave present after backgrounding (files/saves, see saves.txt)" || bad "no autosave after backgrounding"
else
  note "- INFO cannot read app files (release build or run-as blocked): check Load Game shows an autosave"
fi
adb shell am start -n "$PKG/com.godot.game.GodotApp" >/dev/null 2>&1
sleep 3
foreground && ok "resumes to the foreground (game should wait on the pause menu)" || bad "did not resume"

# 7. Memory and frame stats (play for a minute first for meaningful numbers)
note ""
note "Play normally for about 60 s (walk outside, open the bench and radio), then press Enter."
read -r _
adb shell dumpsys meminfo "$PKG" > "$OUT/meminfo.txt"
PSS=$(awk '/TOTAL PSS:/{print $3; exit} /TOTAL:/{print $2; exit}' "$OUT/meminfo.txt")
[ -n "$PSS" ] && note "- INFO memory: total PSS ${PSS} KB (budget: under 600000 KB on a 3 GB phone)" || note "- INFO memory: see meminfo.txt"
adb shell dumpsys gfxinfo "$PKG" > "$OUT/gfxinfo.txt"
JANK=$(grep -m1 "Janky frames" "$OUT/gfxinfo.txt" | tr -d '\r')
[ -n "$JANK" ] && note "- INFO $JANK (gfxinfo counts Android UI frames; use the in-game performance overlay for game FPS)"

# 8. Crash scan
adb logcat -d > "$OUT/logcat.txt"
if grep -E "FATAL EXCEPTION|SIGSEGV|SIGABRT|Fatal signal" "$OUT/logcat.txt" | grep -qi -E "godot|$PKG"; then bad "crash in logcat (see logcat.txt)"; else ok "no native or Java crash in logcat"; fi
SE=$(grep -c "SCRIPT ERROR" "$OUT/logcat.txt")
[ "$SE" -eq 0 ] && ok "no GDScript errors in logcat" || bad "$SE GDScript errors in logcat (grep 'SCRIPT ERROR' logcat.txt)"

note ""
note "Automated: $pass passed, $fail failed. Now do the manual checks in docs/android-testing.md."
[ "$fail" -eq 0 ] || exit 1
