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

# Small post-patch Kotlin fixes covered by the compile-validation pass.
python3 - <<'PYFIX'
from pathlib import Path
changes = {
    "intArrayOf(room.sky, Color.rgb(10, 17, 35)), Shader.TileMode.CLAMP)":
        "intArrayOf(room.sky, Color.rgb(10, 17, 35)), null, Shader.TileMode.CLAMP)",
    "intArrayOf(shade(room.accent, 1.3f), 0xFF152A49.toInt()), Shader.TileMode.CLAMP)":
        "intArrayOf(shade(room.accent, 1.3f), 0xFF152A49.toInt()), null, Shader.TileMode.CLAMP)",
    'button.text = "ПОНЯТНО"':
        '(button as? android.widget.Button)?.text = "ПОНЯТНО"',
}
paths = {
    "app/src/main/java/ru/netpause/app/IsometricRoomView.kt": list(changes.items())[:2],
    "app/src/main/java/ru/netpause/app/MainActivity.kt": [list(changes.items())[2]],
}
for name, replacements in paths.items():
    path = Path(name)
    source = path.read_text(encoding="utf-8")
    for old, new in replacements:
        count = source.count(old)
        if count == 1:
            source = source.replace(old, new)
        elif count == 0 and new in source:
            continue
        else:
            raise SystemExit(f"Expected one old or corrected Kotlin line in {name}, found {count}")
    path.write_text(source, encoding="utf-8")
PYFIX

grep -q 'versionName = "6.12.0"' app/build.gradle.kts
grep -q 'versionCode = 41' app/build.gradle.kts
grep -q 'applicationId = "ru.netpause.app"' app/build.gradle.kts
grep -q 'Page.WORLD' app/src/main/java/ru/netpause/app/MainActivity.kt
test -f app/src/main/java/ru/netpause/app/FocusWorld.kt
test -f app/src/main/java/ru/netpause/app/IsometricRoomView.kt
test -f app/src/main/java/ru/netpause/app/PacketTrafficStats.kt
test -f app/src/test/java/ru/netpause/app/WorldBackupTest.kt

echo "NetPause 6.12.0 patch applied and version checks passed."
