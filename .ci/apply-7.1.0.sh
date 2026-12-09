#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

# Apply only to the already validated 7.0.0 source tree. The patch excludes .ci and .github because CI owns these files from the checked-out branch.
grep -q 'applicationId = "ru.netpause.app"' app/build.gradle.kts
grep -q 'versionName = "7.0.0"' app/build.gradle.kts
grep -q 'versionCode = 43' app/build.gradle.kts

B64="$RUNNER_TEMP/netpause-7.1.0.patch.xz.b64"
XZ="$RUNNER_TEMP/netpause-7.1.0.patch.xz"
PATCH="$RUNNER_TEMP/netpause-7.1.0.patch"
cat .ci/upgrade-7.1.0-part-*.b64 > "$B64"
base64 --decode "$B64" > "$XZ"
EXPECTED="$(awk '{print $1}' .ci/upgrade-7.1.0.patch.xz.sha256)"
printf '%s  %s\n' "$EXPECTED" "$XZ" | sha256sum --check -
xz --decompress --stdout "$XZ" > "$PATCH"
patch --batch --forward -p1 < "$PATCH"

grep -q 'applicationId = "ru.netpause.app"' app/build.gradle.kts
grep -q 'versionName = "7.1.0"' app/build.gradle.kts
grep -q 'versionCode = 44' app/build.gradle.kts
grep -q 'fun materialPalette' app/src/main/java/ru/netpause/app/NetPauseVisualStyle.kt
grep -q 'private fun drawMaterialOverlay' app/src/main/java/ru/netpause/app/IsometricRoomView.kt
grep -q 'private fun visualPalette' app/src/main/java/ru/netpause/app/MainActivity.kt
test -f RELEASE_NOTES_7.1.0_RU.md

echo 'NetPause 7.1.0 global material UI patch applied and validated.'
