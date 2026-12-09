#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
PATCH_B64="$RUNNER_TEMP/netpause-6.13.0.patch.xz.b64"
PATCH_XZ="$RUNNER_TEMP/netpause-6.13.0.patch.xz"
PATCH_FILE="$RUNNER_TEMP/netpause-6.13.0.patch"

python3 - <<'PY'
from pathlib import Path
p = Path("app/build.gradle.kts")
s = p.read_text(encoding="utf-8")
if 'versionName = "6.12.0"' not in s or "versionCode = 41" not in s:
    raise SystemExit("Unexpected baseline; refusing to apply NetPause 6.13.0 patch")
PY

cat .ci/upgrade-6.13.0-part-*.b64 > "$PATCH_B64"
base64 --decode "$PATCH_B64" > "$PATCH_XZ"
EXPECTED="$(awk '{print $1}' .ci/upgrade-6.13.0.patch.xz.sha256)"
printf '%s  %s\n' "$EXPECTED" "$PATCH_XZ" | sha256sum --check -
xz --decompress --stdout "$PATCH_XZ" > "$PATCH_FILE"
patch --batch --forward -p1 < "$PATCH_FILE"

# Correct the alpha composition for the third gradient stop (ARGB color Int).
python3 - <<'PYFIX'
from pathlib import Path
p = Path("app/src/main/java/ru/netpause/app/VisualStylePreviewView.kt")
s = p.read_text(encoding="utf-8")
old = "Color.argb(32, accent)"
new = "((accent and 0x00FFFFFF) or (32 shl 24))"
count = s.count(old)
if count == 1:
    s = s.replace(old, new)
elif count == 0 and new in s:
    pass
else:
    raise SystemExit(f"Unexpected VisualStylePreviewView alpha expression count: {count}")
p.write_text(s, encoding="utf-8")
PYFIX

grep -q 'versionName = "6.13.0"' app/build.gradle.kts
grep -q 'versionCode = 42' app/build.gradle.kts
grep -q 'applicationId = "ru.netpause.app"' app/build.gradle.kts
grep -q 'NetPauseVisualStyle.GLASS_3D' app/src/main/java/ru/netpause/app/MainActivity.kt
grep -q 'withColorAlpha' app/src/main/java/ru/netpause/app/MainActivity.kt
grep -q 'drawIsoBox' app/src/main/java/ru/netpause/app/IsometricRoomView.kt
grep -q '0x00FFFFFF' app/src/main/java/ru/netpause/app/VisualStylePreviewView.kt
test -f app/src/main/java/ru/netpause/app/NetPauseVisualStyle.kt
test -f app/src/main/java/ru/netpause/app/VisualStylePreviewView.kt
test -f app/src/main/java/ru/netpause/app/WorldRoomMiniatureView.kt
test -f app/src/test/java/ru/netpause/app/NetPauseVisualStyleTest.kt
test -f RELEASE_NOTES_6.13.0_RU.md

echo "NetPause 6.13.0 Premium Visual System patch applied and version checks passed."
