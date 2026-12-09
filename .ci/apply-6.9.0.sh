#!/usr/bin/env bash
set -euo pipefail

python3 - <<'PY'
from pathlib import Path

def once(path, old, new, label):
    s = path.read_text(encoding="utf-8")
    if old not in s:
        raise SystemExit("Missing anchor: " + label)
    path.write_text(s.replace(old, new, 1), encoding="utf-8")

build = Path("app/build.gradle.kts")
s = build.read_text(encoding="utf-8")
if 'versionName = "6.8.0"' not in s or 'versionCode = 36' not in s:
    raise SystemExit("Unexpected Gradle version; refusing 6.9.0 patch")
s = s.replace('versionName = "6.8.0"', 'versionName = "6.9.0"', 1)
s = s.replace('versionCode = 36', 'versionCode = 37', 1)
build.write_text(s, encoding="utf-8")

palette = Path("app/src/main/java/ru/netpause/app/ThemePalette.kt")
s = palette.read_text(encoding="utf-8")
once(palette,
'''    const val MINIMAL = "minimal"

    val options = listOf(''',
'''    const val MINIMAL = "minimal"
    const val SUNSET = "sunset"
    const val ARCTIC = "arctic"
    const val SAKURA = "sakura"

    val options = listOf(''',
"theme identifiers")
s = palette.read_text(encoding="utf-8")
once(palette,
'''        NetPauseThemeOption(MINIMAL, "Dark Minimal", "Минимум свечения и спокойные контрасты")
    )''',
'''        NetPauseThemeOption(MINIMAL, "Dark Minimal", "Минимум свечения и спокойные контрасты"),
        NetPauseThemeOption(SUNSET, "Sunset Ember", "Тёплые янтарные и коралловые акценты"),
        NetPauseThemeOption(ARCTIC, "Arctic Ice", "Холодные ледяные голубые оттенки"),
        NetPauseThemeOption(SAKURA, "Sakura Bloom", "Мягкие розовые и лиловые оттенки")
    )''',
"theme options")
s = palette.read_text(encoding="utf-8")
once(palette,
'''        MINIMAL -> NetPausePalette(
            Color.rgb(10, 12, 17), Color.rgb(22, 27, 36),
            Color.rgb(18, 22, 29), Color.rgb(28, 33, 42),
            Color.rgb(66, 78, 94), Color.rgb(178, 204, 224),
            Color.rgb(113, 142, 165), Color.rgb(39, 48, 60)
        )
        else -> NetPausePalette(''',
'''        MINIMAL -> NetPausePalette(
            Color.rgb(10, 12, 17), Color.rgb(22, 27, 36),
            Color.rgb(18, 22, 29), Color.rgb(28, 33, 42),
            Color.rgb(66, 78, 94), Color.rgb(178, 204, 224),
            Color.rgb(113, 142, 165), Color.rgb(39, 48, 60)
        )
        SUNSET -> NetPausePalette(
            Color.rgb(31, 13, 16), Color.rgb(67, 28, 34),
            Color.rgb(43, 20, 25), Color.rgb(76, 34, 40),
            Color.rgb(151, 75, 77), Color.rgb(255, 154, 112),
            Color.rgb(230, 94, 105), Color.rgb(89, 42, 45)
        )
        ARCTIC -> NetPausePalette(
            Color.rgb(10, 22, 34), Color.rgb(20, 52, 75),
            Color.rgb(16, 35, 52), Color.rgb(29, 61, 82),
            Color.rgb(66, 133, 164), Color.rgb(115, 222, 255),
            Color.rgb(65, 153, 220), Color.rgb(29, 72, 93)
        )
        SAKURA -> NetPausePalette(
            Color.rgb(29, 13, 27), Color.rgb(67, 28, 55),
            Color.rgb(44, 20, 39), Color.rgb(79, 35, 67),
            Color.rgb(153, 81, 123), Color.rgb(255, 151, 202),
            Color.rgb(190, 113, 224), Color.rgb(94, 44, 79)
        )
        else -> NetPausePalette(''',
"theme palette cases")
palette.write_text(s, encoding="utf-8")

main = Path("app/src/main/java/ru/netpause/app/MainActivity.kt")
s = main.read_text(encoding="utf-8")
start = s.find('    private fun themeIndex(): Int = prefs.getInt("np_theme", 0).coerceIn(0, 2)')
end_marker = '    private fun makeText(value: String, size: Float, color: Int, bold: Boolean = false): TextView ='
end = s.find(end_marker, start)
if start < 0 or end < 0:
    raise SystemExit("Missing legacy theme helper block")
replacement = '''    // All screens read the same persisted palette as the Appearance selector.
    private fun themeAccent(): Int = NetPauseTheme.palette(prefs).accent
    private fun themeAccent2(): Int = NetPauseTheme.palette(prefs).accentSecondary
    private fun themeStroke(): Int = NetPauseTheme.palette(prefs).border
    private fun themedPageBackground(): GradientDrawable = pageBackground()
    private fun themedPanelBackground(): GradientDrawable = panelBackground()

'''
s = s[:start] + replacement + s[end:]
main.write_text(s, encoding="utf-8")

test = Path("app/src/test/java/ru/netpause/app/ThemePaletteTest.kt")
test.write_text("""package ru.netpause.app

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class ThemePaletteTest {
    @Test
    fun allSevenThemeChoicesHaveUniqueIds() {
        val options = NetPauseTheme.options
        assertEquals(7, options.size)
        assertEquals(7, options.map { it.id }.toSet().size)
    }

    @Test
    fun newColorSchemesAreAvailableInAppearanceOptions() {
        val ids = NetPauseTheme.options.map { it.id }.toSet()
        assertTrue(NetPauseTheme.SUNSET in ids)
        assertTrue(NetPauseTheme.ARCTIC in ids)
        assertTrue(NetPauseTheme.SAKURA in ids)
    }
}
""", encoding="utf-8")
PY
