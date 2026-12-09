#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

# This patch is strictly based on the verified 6.13.0 source state.
grep -q 'applicationId = "ru.netpause.app"' app/build.gradle.kts
grep -q 'versionName = "6.13.0"' app/build.gradle.kts
grep -q 'versionCode = 42' app/build.gradle.kts

B64="$RUNNER_TEMP/netpause-7.0.0.patch.xz.b64"
XZ="$RUNNER_TEMP/netpause-7.0.0.patch.xz"
PATCH="$RUNNER_TEMP/netpause-7.0.0.patch"
cat .ci/upgrade-7.0.0-part-*.b64 > "$B64"
base64 --decode "$B64" > "$XZ"
EXPECTED="$(awk '{print $1}' .ci/upgrade-7.0.0.patch.xz.sha256)"
printf '%s  %s\n' "$EXPECTED" "$XZ" | sha256sum --check -
xz --decompress --stdout "$XZ" > "$PATCH"
patch --batch --forward -p1 < "$PATCH"

# Normalize the translucent accent color overload on Android's Color API.
python3 - <<'PYFIX'
from pathlib import Path
source = Path("app/src/main/java/ru/netpause/app/VisualStylePreviewView.kt")
text = source.read_text(encoding="utf-8")
old = "Color.argb(120, accent)"
new = "((accent and 0x00FFFFFF) or (120 shl 24))"
if old in text:
    text = text.replace(old, new)
elif new not in text:
    raise SystemExit("Expected Glass preview color expression was not found")
source.write_text(text, encoding="utf-8")
PYFIX

grep -q 'applicationId = "ru.netpause.app"' app/build.gradle.kts
grep -q 'versionName = "7.0.0"' app/build.gradle.kts
grep -q 'versionCode = 43' app/build.gradle.kts
grep -q 'Комната питомца' app/src/main/java/ru/netpause/app/MainActivity.kt
grep -q 'private fun drawHedgehog' app/src/main/java/ru/netpause/app/IsometricRoomView.kt
grep -q 'petTypeLabel' app/src/main/java/ru/netpause/app/FocusWorld.kt
grep -q 'NetPauseVisualStyle.GLASS_3D' app/src/main/java/ru/netpause/app/MainActivity.kt
test -f RELEASE_NOTES_7.0.0_RU.md

echo 'NetPause 7.0.0 patch applied and validated.'
