#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
PATCH_B64="$RUNNER_TEMP/netpause-6.12.0.patch.xz.b64"
PATCH_XZ="$RUNNER_TEMP/netpause-6.12.0.patch.xz"
PATCH_FILE="$RUNNER_TEMP/netpause-6.12.0.patch"

python3 - <<'PY'
from pathlib import Path
p = Path("app/build.gradle.kts")
s = p.read_text(encoding="utf-8")
if 'versionName = "6.11.1"' not in s or "versionCode = 40" not in s:
    raise SystemExit("Unexpected baseline; refusing to apply NetPause 6.12.0 patch")
PY

cat .ci/upgrade-6.12.0-part-*.b64 > "$PATCH_B64"
base64 --decode "$PATCH_B64" > "$PATCH_XZ"
EXPECTED="$(awk '{print $1}' .ci/upgrade-6.12.0.patch.xz.sha256)"
printf '%s  %s\n' "$EXPECTED" "$PATCH_XZ" | sha256sum --check -
xz --decompress --stdout "$PATCH_XZ" > "$PATCH_FILE"
patch --batch --forward -p1 < "$PATCH_FILE"

grep -q 'versionName = "6.12.0"' app/build.gradle.kts
grep -q 'versionCode = 41' app/build.gradle.kts
grep -q 'applicationId = "ru.netpause.app"' app/build.gradle.kts
grep -q 'Page.WORLD' app/src/main/java/ru/netpause/app/MainActivity.kt
test -f app/src/main/java/ru/netpause/app/FocusWorld.kt
test -f app/src/main/java/ru/netpause/app/IsometricRoomView.kt
test -f app/src/main/java/ru/netpause/app/PacketTrafficStats.kt
test -f app/src/test/java/ru/netpause/app/WorldBackupTest.kt

echo "NetPause 6.12.0 patch applied and version checks passed."
