#!/usr/bin/env bash
set -euo pipefail

python3 - <<'PY'
from pathlib import Path

build = Path("app/build.gradle.kts")
source = build.read_text(encoding="utf-8")
if 'versionName = "6.10.0"' not in source or "versionCode = 38" not in source:
    raise SystemExit("Unexpected Gradle version; refusing 6.11.0 patch")
source = source.replace('versionName = "6.10.0"', 'versionName = "6.11.0"', 1)
source = source.replace("versionCode = 38", "versionCode = 39", 1)
build.write_text(source, encoding="utf-8")

# Fix the three additional themes: previously their IDs were saved, but the
# palette switch fell through to the Ocean/Neon Blue default for all of them.
palette_file = Path("app/src/main/java/ru/netpause/app/ThemePalette.kt")
source = palette_file.read_text(encoding="utf-8")
old_declaration = 'fun palette(prefs: SharedPreferences): NetPausePalette = when (prefs.getString(KEY, OCEAN)) {'
new_declaration = '''fun palette(prefs: SharedPreferences): NetPausePalette =
        paletteForId(prefs.getString(KEY, OCEAN) ?: OCEAN)

    fun paletteForId(themeId: String): NetPausePalette = when (themeId) {'''
if old_declaration in source:
    source = source.replace(old_declaration, new_declaration, 1)
elif "fun paletteForId(themeId: String)" not in source:
    raise SystemExit("ThemePalette palette() declaration was not found")

new_theme_cases = '''        SUNSET -> NetPausePalette(
            0xFF1F0D10.toInt(), 0xFF431C22.toInt(),
            0xFF2B1419.toInt(), 0xFF4C2228.toInt(),
            0xFF974B4D.toInt(), 0xFFFF9A70.toInt(),
            0xFFE65E69.toInt(), 0xFF592A2D.toInt()
        )
        ARCTIC -> NetPausePalette(
            0xFF0A1622.toInt(), 0xFF14344B.toInt(),
            0xFF102334.toInt(), 0xFF1D3D52.toInt(),
            0xFF4285A4.toInt(), 0xFF73DEFF.toInt(),
            0xFF4199DC.toInt(), 0xFF1D485D.toInt()
        )
        SAKURA -> NetPausePalette(
            0xFF1D0D1B.toInt(), 0xFF431C37.toInt(),
            0xFF2C1427.toInt(), 0xFF4F2343.toInt(),
            0xFF99517B.toInt(), 0xFFFF97CA.toInt(),
            0xFFBE71E0.toInt(), 0xFF5E2C4F.toInt()
        )
'''
if "SUNSET -> NetPausePalette(" not in source:
    fallback = "        else -> NetPausePalette("
    if fallback not in source:
        raise SystemExit("ThemePalette fallback branch was not found")
    source = source.replace(fallback, new_theme_cases + fallback, 1)
if not all(token in source for token in (
    "SUNSET -> NetPausePalette(", "ARCTIC -> NetPausePalette(", "SAKURA -> NetPausePalette("
)):
    raise SystemExit("Not all three explicit theme palettes are present")
palette_file.write_text(source, encoding="utf-8")

# The mode picker is now an accordion. Closed by default, it shows one compact
# row with the saved mode; tapping that row expands/collapses all six choices.
overlay = Path("app/src/main/java/ru/netpause/app/OverlayService.kt")
source = overlay.read_text(encoding="utf-8")
start = source.find('        root.addView(text("ЧЕМ ТЫ БУДЕШЬ ЗАНИМАТЬСЯ?"')
end = source.find("        val activate = Button(this).apply {", start)
if start < 0 or end < 0:
    raise SystemExit("Could not locate the floating focus picker block")

focus_ui = '''        val selectedMode = FocusModeStore.validMode(
            prefs.getString(FocusModeStore.MODE_KEY, "study").orEmpty()
        )
        val selectedModeLabel = FocusModeStore.label(
            selectedMode,
            prefs.getString(FocusModeStore.CUSTOM_KEY, "").orEmpty()
        )

        val focusHeader = TextView(this).apply {
            text = "Режим: $selectedModeLabel  ▾"
            textSize = 12f
            gravity = Gravity.CENTER_VERTICAL
            setTextColor(Color.WHITE)
            background = rounded(palette.panelEnd, 10, palette.border)
            setPadding(dp(12), dp(9), dp(12), dp(9))
            isClickable = true
            isFocusable = true
            contentDescription = "Режим фокуса. Нажми, чтобы развернуть список."
        }
        root.addView(focusHeader, LinearLayout.LayoutParams(-1, dp(40)).apply {
            topMargin = dp(8)
        })

        val focusOptions = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            visibility = if (selectedMode == "custom") View.VISIBLE else View.GONE
        }
        root.addView(focusOptions, LinearLayout.LayoutParams(-1, -2).apply {
            topMargin = dp(5)
            bottomMargin = dp(7)
        })

        val modeRows = listOf(
            listOf("study" to "Учёба", "project" to "Проект"),
            listOf("reading" to "Чтение", "personal" to "Личное"),
            listOf("other" to "Другое", "custom" to "Свой режим")
        )
        modeRows.forEach { modes ->
            val row = LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL
                gravity = Gravity.CENTER
            }
            modes.forEach { (mode, label) ->
                val selected = selectedMode == mode
                val chip = TextView(this).apply {
                    text = (if (selected) "✓  " else "") + label
                    textSize = 12f
                    gravity = Gravity.CENTER
                    maxLines = 1
                    setTextColor(Color.WHITE)
                    background = GradientDrawable().apply {
                        setColor(if (selected) palette.accentSecondary else palette.panelStart)
                        cornerRadius = dp(10).toFloat()
                        setStroke(dp(1), if (selected) palette.accent else palette.border)
                    }
                    setPadding(dp(6), dp(9), dp(6), dp(9))
                    setOnClickListener {
                        chooseFocusMode(mode)
                        closePanel()
                        openPanel()
                    }
                }
                row.addView(chip, LinearLayout.LayoutParams(0, dp(39), 1f).apply {
                    if (mode == "study" || mode == "reading" || mode == "other") {
                        marginEnd = dp(6)
                    }
                })
            }
            focusOptions.addView(row, LinearLayout.LayoutParams(-1, -2).apply {
                bottomMargin = dp(6)
            })
        }

        val customFocusInput = EditText(this).apply {
            setSingleLine(true)
            textSize = 13f
            setTextColor(Color.WHITE)
            setHintTextColor(Color.GRAY)
            hint = "Свой режим: например, спорт или музыка"
            setText(prefs.getString(FocusModeStore.CUSTOM_KEY, "").orEmpty())
            filters = arrayOf(android.text.InputFilter.LengthFilter(24))
            background = rounded(palette.panelStart, 10, palette.border)
            setPadding(dp(11), dp(7), dp(11), dp(7))
            visibility = if (selectedMode == "custom") View.VISIBLE else View.GONE
        }
        focusOptions.addView(customFocusInput, LinearLayout.LayoutParams(-1, dp(42)).apply {
            topMargin = dp(2)
            bottomMargin = dp(7)
        })

        val saveCustomFocus = Button(this).apply {
            text = "СОХРАНИТЬ СВОЙ РЕЖИМ"
            isAllCaps = false
            textSize = 11f
            setTextColor(Color.WHITE)
            background = rounded(palette.accentSecondary, 10, palette.accent)
            visibility = if (selectedMode == "custom") View.VISIBLE else View.GONE
            setOnClickListener {
                val name = FocusModeStore.normalizeCustomName(customFocusInput.text.toString())
                if (name.isBlank()) {
                    Toast.makeText(this@OverlayService, "Введи название своего режима", Toast.LENGTH_SHORT).show()
                } else {
                    chooseFocusMode("custom", name)
                    closePanel()
                    openPanel()
                }
            }
        }
        focusOptions.addView(saveCustomFocus, LinearLayout.LayoutParams(-1, dp(36)).apply {
            bottomMargin = dp(4)
        })

        focusHeader.setOnClickListener {
            val expanded = focusOptions.visibility != View.VISIBLE
            focusOptions.visibility = if (expanded) View.VISIBLE else View.GONE
            focusHeader.text = "Режим: $selectedModeLabel  ${if (expanded) "▴" else "▾"}"
            if (expanded) {
                focusOptions.alpha = 0f
                focusOptions.animate().alpha(1f).setDuration(150L).start()
            }
        }

'''
source = source[:start] + focus_ui + source[end:]
overlay.write_text(source, encoding="utf-8")

# Regression tests specifically catch the prior "all new themes fall through to Neon Blue" bug.
test = Path("app/src/test/java/ru/netpause/app/ThemePaletteTest.kt")
test.write_text("""package ru.netpause.app

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotEquals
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
    fun threeNewThemesHaveDifferentPalettesAndAccents() {
        val sunset = NetPauseTheme.paletteForId(NetPauseTheme.SUNSET)
        val arctic = NetPauseTheme.paletteForId(NetPauseTheme.ARCTIC)
        val sakura = NetPauseTheme.paletteForId(NetPauseTheme.SAKURA)

        assertNotEquals(sunset.pageStart, arctic.pageStart)
        assertNotEquals(arctic.pageStart, sakura.pageStart)
        assertNotEquals(sunset.pageStart, sakura.pageStart)
        assertEquals(3, listOf(sunset.accent, arctic.accent, sakura.accent).toSet().size)
        assertTrue(sunset.accent != NetPauseTheme.paletteForId(NetPauseTheme.OCEAN).accent)
    }
}
""", encoding="utf-8")
PY
