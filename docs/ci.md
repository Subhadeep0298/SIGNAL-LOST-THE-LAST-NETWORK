# Continuous integration

Workflow: `.github/workflows/ci.yml`.

## On every push: "Validate and test"

1. Installs Godot 4.6.1 (official Linux build from the GitHub release, cached).
2. `tools/ci/validate.sh`
   - `godot --headless --import` (fails on script or resource errors in the log)
   - `tools/ci/check_scripts.gd`: compiles every `.gd` under `scripts/`, `tests/`, `tools/` from scratch and loads every resource in `data/` plus `scenes/main.tscn`.
3. `tools/ci/run_tests.sh`: runs `tests/run_tests.gd`. The job fails if the runner exits non-zero, any check prints `FAIL`, the `RESULT` line is missing (crash or hang, 25 min timeout), or a GDScript runtime error (`SCRIPT ERROR`) is printed. The result line and failures go to the job summary.
4. Logs (`ci-logs/`: Godot version, import, validation, full test log, failures) are uploaded as the `test-logs-<run>` artifact, also when the job fails. Kept 30 days.

Run the same thing locally:

```
bash tools/ci/validate.sh && bash tools/ci/run_tests.sh   # GODOT=/path/to/godot if not on PATH
```

## Debug APK job

Runs after tests pass, on pushes to `main`, on a manual run (Actions > CI > Run workflow), or when a commit message contains `[build-apk]`.

- Downloads only the Android export templates, uses the runner's Android SDK and Java 17.
- Exports `build/signal_lost_debug_unsigned.apk` with the existing "Android" preset (`package/signed=false`).
- Also produces `signal_lost_debug.apk`, zipaligned and signed with a **throwaway key generated in the job and deleted after**. It installs on a test phone but must never be distributed.
- Artifact: `signal-lost-debug-apk-<run>`, kept 14 days.

## Release signing

Distributable builds must be signed with your own release keystore. Never commit it (`.gitignore` excludes `*.keystore`). For a CI release job, store the keystore as a base64 repository secret and decode it only inside the job. The workflow does not do release signing yet.

## Secret scan and release job (0.3)

- `tools/ci/check_secrets.sh` runs first in the test job: it fails on committed keystores or key files (`.jks`, `.keystore`, `.p12`, `.pfx`, `.pem`, `.key`), private key blocks, or keystore passwords in `export_presets.cfg`.
- The **Release APK** job runs on `v*` tags or a manual run with "release" ticked. It needs the four `ANDROID_*` secrets; see [android-build.md](android-build.md#release-signing).
