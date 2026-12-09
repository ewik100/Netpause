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

# Fix two regression-test assumptions found by the CI report, and make the palette
# calculation JVM-testable without android.graphics.Color mock methods.
python3 - <<'PY'
from pathlib import Path

style = Path("app/src/main/java/ru/netpause/app/NetPauseVisualStyle.kt")
source = style.read_text(encoding="utf-8")
source = source.replace("import android.graphics.Color", "")
source = source.replace("Color.rgb(", "rgb(").replace("Color.argb(", "argb(")
old_blend = """        return argb(
            (Color.alpha(first) * (1f - t) + Color.alpha(second) * t).toInt(),
            (Color.red(first) * (1f - t) + Color.red(second) * t).toInt(),
            (Color.green(first) * (1f - t) + Color.green(second) * t).toInt(),
            (Color.blue(first) * (1f - t) + Color.blue(second) * t).toInt()
        )
    }
}"""
new_blend = """        fun channel(color: Int, shift: Int): Int = (color ushr shift) and 0xFF
        return argb(
            (channel(first, 24) * (1f - t) + channel(second, 24) * t).toInt(),
            (channel(first, 16) * (1f - t) + channel(second, 16) * t).toInt(),
            (channel(first, 8) * (1f - t) + channel(second, 8) * t).toInt(),
            (channel(first, 0) * (1f - t) + channel(second, 0) * t).toInt()
        )
    }

    /** Pure ARGB helpers keep palette tests executable on the plain JVM. */
    private fun rgb(red: Int, green: Int, blue: Int): Int = argb(255, red, green, blue)

    private fun argb(alpha: Int, red: Int, green: Int, blue: Int): Int =
        ((alpha and 0xFF) shl 24) or
            ((red and 0xFF) shl 16) or
            ((green and 0xFF) shl 8) or
            (blue and 0xFF)
}"""
if old_blend not in source:
    raise SystemExit("Expected palette blend implementation not found")
source = source.replace(old_blend, new_blend)
style.write_text(source, encoding="utf-8")

test = Path("app/src/test/java/ru/netpause/app/NetPauseVisualStyleTest.kt")
source = test.read_text(encoding="utf-8")
old_test = """        val violet = NetPauseTheme.paletteForId(NetPauseTheme.VIOLET)
        val studio = NetPauseVisualStyle.materialPalette(NetPauseVisualStyle.STUDIO_3D, violet)
        val glass = NetPauseVisualStyle.materialPalette(NetPauseVisualStyle.GLASS_3D, violet)
        val clay = NetPauseVisualStyle.materialPalette(NetPauseVisualStyle.SOFT_3D, violet)
        val classic = NetPauseVisualStyle.materialPalette(NetPauseVisualStyle.CLASSIC, violet)

        assertTrue(studio.pageStart != glass.pageStart)
        assertTrue(glass.panelStart != clay.panelStart)
        assertTrue(clay.accent != classic.accent)
        assertTrue(studio.accent != violet.accent)
        assertEquals(violet, classic)"""
new_test = """        // Avoid ThemePalette.paletteForId here: Android Color.rgb is unavailable in
        // plain local JVM tests. The production renderer accepts these ARGB integers.
        val savedTheme = NetPausePalette(
            0xFF0E0C1F.toInt(), 0xFF271B49.toInt(),
            0xFF181230.toInt(), 0xFF2F2353.toInt(),
            0xFF68519E.toInt(), 0xFFB889FF.toInt(),
            0xFF6F66E9.toInt(), 0xFF3E2A5B.toInt()
        )
        val studio = NetPauseVisualStyle.materialPalette(NetPauseVisualStyle.STUDIO_3D, savedTheme)
        val glass = NetPauseVisualStyle.materialPalette(NetPauseVisualStyle.GLASS_3D, savedTheme)
        val clay = NetPauseVisualStyle.materialPalette(NetPauseVisualStyle.SOFT_3D, savedTheme)
        val classic = NetPauseVisualStyle.materialPalette(NetPauseVisualStyle.CLASSIC, savedTheme)

        assertTrue(studio.pageStart != glass.pageStart)
        assertTrue(glass.panelStart != clay.panelStart)
        assertTrue(clay.accent != classic.accent)
        assertTrue(studio.accent != savedTheme.accent)
        assertEquals(savedTheme, classic)"""
if old_test not in source:
    raise SystemExit("Expected palette test implementation not found")
test.write_text(source.replace(old_test, new_test), encoding="utf-8")

world = Path("app/src/main/java/ru/netpause/app/FocusWorld.kt")
source = world.read_text(encoding="utf-8")
old_story = "Это сухое, обычное помещение с морской тематикой, где питомец может отдыхать в своём укрытии."
new_story = "Это сухая комната с морской тематикой: здесь есть привычное укрытие, место для отдыха и спокойные бирюзовые детали."
if old_story not in source:
    raise SystemExit("Expected reef room story text not found")
world.write_text(source.replace(old_story, new_story), encoding="utf-8")

# Keep glass/3D reflections on the room architecture; draw the pet and furniture
# on top, rather than washing their details with a translucent overlay.
scene = Path("app/src/main/java/ru/netpause/app/IsometricRoomView.kt")
source = scene.read_text(encoding="utf-8")
old_order = """        drawRoomShell(canvas, style)
        drawFloorBoards(canvas, style)
        drawWindow(canvas, style)
        drawWallDetails(canvas, style)
        drawWallLamp(canvas, style)
        drawFloorRug(canvas, style)
        drawHideout(canvas, style)
        drawExerciseWheel(canvas, style)
        drawFoodAndWater(canvas, style)
        drawRoomPlants(canvas, style)
        drawPetBed(canvas, style)
        if (decorLevel >= 1) drawGarland(canvas, style)
        if (decorLevel >= 2) drawExtraComfort(canvas, style)
        if (decorLevel >= 3) drawPremiumDetails(canvas, style)
        if (showPet) drawPet(canvas, style)
        drawMaterialOverlay(canvas, style)
        drawFrame(canvas, style)"""
new_order = """        drawRoomShell(canvas, style)
        drawFloorBoards(canvas, style)
        // Apply room lighting to the empty architecture first. Furniture and the pet
        // are drawn afterwards, so glass reflections never wash out the main subject.
        drawMaterialOverlay(canvas, style)
        drawWindow(canvas, style)
        drawWallDetails(canvas, style)
        drawWallLamp(canvas, style)
        drawFloorRug(canvas, style)
        drawHideout(canvas, style)
        drawExerciseWheel(canvas, style)
        drawFoodAndWater(canvas, style)
        drawRoomPlants(canvas, style)
        drawPetBed(canvas, style)
        if (decorLevel >= 1) drawGarland(canvas, style)
        if (decorLevel >= 2) drawExtraComfort(canvas, style)
        if (decorLevel >= 3) drawPremiumDetails(canvas, style)
        if (showPet) drawPet(canvas, style)
        drawFrame(canvas, style)"""
if old_order not in source:
    raise SystemExit("Expected room rendering order not found")
scene.write_text(source.replace(old_order, new_order), encoding="utf-8")
PY

grep -q 'applicationId = "ru.netpause.app"' app/build.gradle.kts
grep -q 'versionName = "7.1.0"' app/build.gradle.kts
grep -q 'versionCode = 44' app/build.gradle.kts
grep -q 'fun materialPalette' app/src/main/java/ru/netpause/app/NetPauseVisualStyle.kt
grep -q 'private fun drawMaterialOverlay' app/src/main/java/ru/netpause/app/IsometricRoomView.kt
grep -q 'private fun visualPalette' app/src/main/java/ru/netpause/app/MainActivity.kt
test -f RELEASE_NOTES_7.1.0_RU.md

echo 'NetPause 7.1.0 global material UI patch applied and validated.'
