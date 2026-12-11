#!/usr/bin/env bash
# Fails if signing keys or passwords are committed. Runs in CI on every push.
# Checks tracked files only (git ls-files), so local, git-ignored keys are fine.
set -uo pipefail
fail=0
key_files=$(git ls-files | grep -Ei '\.(jks|keystore|p12|pfx|pem|key)$' || true)
if [ -n "$key_files" ]; then
  echo "Committed key/keystore files (remove them and rotate the keys):"
  echo "$key_files"
  fail=1
fi
pk=$(git grep -lE -- '-----BEGIN ([A-Z]+ )?PRIVATE KEY-----' -- . ':!tools/ci/check_secrets.sh' || true)
if [ -n "$pk" ]; then
  echo "Private key material found in:"
  echo "$pk"
  fail=1
fi
# Godot keeps release keystore settings in export_presets.cfg; they must stay
# empty in the repo (CI and developers supply them outside git).
if grep -nE '^keystore/(release|release_user|release_password|debug_password)="[^"]+' export_presets.cfg; then
  echo "export_presets.cfg contains keystore credentials; clear them and use CI secrets."
  fail=1
fi
if [ $fail -eq 0 ]; then echo "Secret scan passed: no keys or keystore credentials in the repository."; fi
exit $fail
