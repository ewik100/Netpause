#!/usr/bin/env bash
set -euo pipefail

python3 - <<'PY'
from pathlib import Path

def once(path, old, new, label):
    s = path.read_text(encoding="utf-8")
    if old not in s:
        raise SystemExit("Missing anchor: " + label)
    path.write_text(s.replace(old, new, 1), encoding="utf-8")

# Version guard: this patch must run only after 6.9.0.
build = Path("app/build.gradle.kts")
s = build.read_text(encoding="utf-8")
if 'versionName = "6.9.0"' not in s or 'versionCode = 37' not in s:
    raise SystemExit("Unexpected Gradle version; refusing 6.10.0 patch")
s = s.replace('versionName = "6.9.0"', 'versionName = "6.10.0"', 1)
s = s.replace('versionCode = 37', 'versionCode = 38', 1)
build.write_text(s, encoding="utf-8")

# Give every color scheme a visibly different surface, not only a different button tint.
main = Path("app/src/main/java/ru/netpause/app/MainActivity.kt")
s = main.read_text(encoding="utf-8")
old_helpers = '''    private fun themedPageBackground(): GradientDrawable = pageBackground()
    private fun themedPanelBackground(): GradientDrawable = panelBackground()
'''
new_helpers = '''    private fun blendThemeColor(base: Int, accent: Int, amount: Float): Int {
        val t = amount.coerceIn(0f, 1f)
        return Color.rgb(
            (Color.red(base) * (1f - t) + Color.red(accent) * t).toInt(),
            (Color.green(base) * (1f - t) + Color.green(accent) * t).toInt(),
            (Color.blue(base) * (1f - t) + Color.blue(accent) * t).toInt()
        )
    }

    private fun themedPageBackground(): GradientDrawable = GradientDrawable(
        GradientDrawable.Orientation.TL_BR,
        intArrayOf(
            blendThemeColor(Color.rgb(8, 15, 31), themeAccent(), 0.13f),
            blendThemeColor(Color.rgb(25, 38, 70), themeAccent2(), 0.16f)
        )
    )

    private fun themedPanelBackground(): GradientDrawable = GradientDrawable(
        GradientDrawable.Orientation.TL_BR,
        intArrayOf(
            blendThemeColor(Color.rgb(14, 23, 45), themeAccent(), 0.10f),
            blendThemeColor(Color.rgb(29, 43, 76), themeAccent2(), 0.12f)
        )
    ).apply {
        cornerRadius = dp(22).toFloat()
        setStroke(dp(1), themeStroke())
    }
'''
once(main, old_helpers, new_helpers, "theme-aware page and panel backgrounds")

# Add a short animated brand intro on every fresh app launch. "Фокус" uses a light face.
s = main.read_text(encoding="utf-8")
main_source = main.read_text(encoding="utf-8")
if "import android.widget.FrameLayout" not in main_source:
    main_source = main_source.replace(
        "import android.widget.EditText\\n",
        "import android.widget.EditText\\nimport android.widget.FrameLayout\\n", 1
    )
    main.write_text(main_source, encoding="utf-8")
s = main.read_text(encoding="utf-8")
resume_marker = '''
    override fun onResume()'''
resume_index = s.find(resume_marker)
if resume_index < 0:
    raise SystemExit("Missing onResume boundary for launch animation")
before = s[:resume_index]
close_index = before.rfind('''
    }''')
if close_index < 0:
    raise SystemExit("Missing onCreate closing boundary")
s = before[:close_index] + '''
        window.decorView.post { showLaunchIntroOverlay() }''' + before[close_index:] + s[resume_index:]
main.write_text(s, encoding="utf-8")

intro = '''
    private fun showLaunchIntroOverlay() {
        val decor = window.decorView as? FrameLayout ?: return
        val root = FrameLayout(this).apply {
            alpha = 1f
            background = GradientDrawable(
                GradientDrawable.Orientation.TL_BR,
                intArrayOf(Color.rgb(7, 12, 27), Color.rgb(24, 19, 51))
            )
        }
        val ring = View(this).apply {
            background = GradientDrawable().apply {
                shape = GradientDrawable.OVAL
                setColor(Color.TRANSPARENT)
                setStroke(dp(2), themeAccent())
            }
            alpha = 0f
            scaleX = 0.72f
            scaleY = 0.72f
        }
        root.addView(ring, FrameLayout.LayoutParams(dp(142), dp(142), Gravity.CENTER).apply {
            bottomMargin = dp(92)
        })
        val emblem = ImageView(this).apply {
            setImageResource(R.drawable.netpause_emblem)
            scaleType = ImageView.ScaleType.FIT_CENTER
            alpha = 0f
            scaleX = 0.78f
            scaleY = 0.78f
            contentDescription = "NetPause"
        }
        root.addView(emblem, FrameLayout.LayoutParams(dp(94), dp(94), Gravity.CENTER).apply {
            bottomMargin = dp(92)
        })
        val focus = TextView(this).apply {
            text = "Фокус"
            textSize = 31f
            setTextColor(Color.WHITE)
            typeface = Typeface.create("sans-serif-light", Typeface.NORMAL)
            includeFontPadding = false
            gravity = Gravity.CENTER
            alpha = 0f
            translationY = dp(12).toFloat()
        }
        root.addView(focus, FrameLayout.LayoutParams(-2, -2, Gravity.CENTER).apply {
            topMargin = dp(46)
        })
        val caption = TextView(this).apply {
            text = "NETPAUSE  ·  ЦИФРОВОЙ БАЛАНС"
            textSize = 9f
            letterSpacing = 0.16f
            setTextColor(Color.rgb(155, 180, 215))
            gravity = Gravity.CENTER
            alpha = 0f
        }
        root.addView(caption, FrameLayout.LayoutParams(-1, -2, Gravity.CENTER).apply {
            topMargin = dp(104)
            leftMargin = dp(18)
            rightMargin = dp(18)
        })
        decor.addView(root, FrameLayout.LayoutParams(-1, -1))
        ring.animate().alpha(0.85f).scaleX(1.12f).scaleY(1.12f)
            .setDuration(760L).start()
        emblem.animate().alpha(1f).scaleX(1f).scaleY(1f)
            .setDuration(520L).setStartDelay(90L).start()
        focus.animate().alpha(1f).translationY(0f)
            .setDuration(520L).setStartDelay(180L).start()
        caption.animate().alpha(1f).setDuration(420L).setStartDelay(300L).start()
        mainHandler.postDelayed({
            if (!isFinishing && root.parent === decor) {
                root.animate().alpha(0f).setDuration(260L).withEndAction {
                    if (root.parent === decor) decor.removeView(root)
                }.start()
            }
        }, 760L)
    }

'''
once(main, "    private fun clearExpiredBlockState() {", intro + "    private fun clearExpiredBlockState() {",
     "launch intro method")

# The floating menu and floating button use the same selected palette as Appearance.
overlay = Path("app/src/main/java/ru/netpause/app/OverlayService.kt")
s = overlay.read_text(encoding="utf-8")
open_index = s.find("    private fun openPanel() {")
start = s.find('    private fun themeIndex(): Int = prefs.getInt("np_theme", 0).coerceIn(0, 2)')
if open_index < 0:
    raise SystemExit("Missing floating panel insertion point")
if start < 0:
    start = open_index
    end = open_index
else:
    end = open_index
helpers = '''    private fun themeAccent(): Int = NetPauseTheme.palette(prefs).accent
    private fun themeAccent2(): Int = NetPauseTheme.palette(prefs).accentSecondary
    private fun themeStroke(): Int = NetPauseTheme.palette(prefs).border

    private fun themeSurfaceStart(): Int {
        val accent = themeAccent()
        return Color.rgb(
            (Color.red(Color.rgb(14, 22, 45)) * 0.88f + Color.red(accent) * 0.12f).toInt(),
            (Color.green(Color.rgb(14, 22, 45)) * 0.88f + Color.green(accent) * 0.12f).toInt(),
            (Color.blue(Color.rgb(14, 22, 45)) * 0.88f + Color.blue(accent) * 0.12f).toInt()
        )
    }

    private fun themeSurfaceEnd(): Int {
        val accent = themeAccent2()
        return Color.rgb(
            (Color.red(Color.rgb(29, 44, 80)) * 0.84f + Color.red(accent) * 0.16f).toInt(),
            (Color.green(Color.rgb(29, 44, 80)) * 0.84f + Color.green(accent) * 0.16f).toInt(),
            (Color.blue(Color.rgb(29, 44, 80)) * 0.84f + Color.blue(accent) * 0.16f).toInt()
        )
    }

    private fun chooseFocusMode(mode: String, customName: String? = null) {
        prefs.edit()
            .putString(FocusModeStore.MODE_KEY, FocusModeStore.validMode(mode))
            .apply {
                if (customName != null) putString(
                    FocusModeStore.CUSTOM_KEY,
                    FocusModeStore.normalizeCustomName(customName)
                )
            }
            .apply()
    }

'''
s = s[:start] + helpers + s[end:]
# Use palette in the floating bubble artwork frame and its outline.
s = s.replace("intArrayOf(Color.rgb(20, 64, 105), Color.rgb(7, 24, 49))",
              "intArrayOf(themeAccent(), themeSurfaceEnd())", 1)
s = s.replace("setStroke(dp(2), Color.rgb(75, 215, 235))",
              "setStroke(dp(2), themeAccent())", 1)
s = s.replace("setStroke(dp(1), Color.argb(190, 75, 215, 235))",
              "setStroke(dp(1), themeAccent())", 1)

# Make the floating button background follow the selected theme in both states.
s = s.replace(
"""            if (active) intArrayOf(Color.rgb(18, 83, 88), Color.rgb(7, 28, 48))
            else intArrayOf(Color.rgb(30, 66, 112), Color.rgb(7, 24, 49))""",
"""            if (active) intArrayOf(palette.accentSecondary, palette.panelEnd)
            else intArrayOf(palette.accent, palette.panelEnd)""",
1
)
# Floating panel surface and stroke.
s = s.replace("intArrayOf(Color.rgb(14, 22, 45), Color.rgb(29, 44, 80))",
              "intArrayOf(themeSurfaceStart(), themeSurfaceEnd())", 1)
# Apply the selected theme border without damaging surrounding Kotlin lines.
panel_pos = s.find("private fun openPanel()")
panel_end = s.find("private fun makeActionButton", panel_pos)
if panel_pos < 0 or panel_end < 0:
    raise SystemExit("Missing floating panel block")
panel_chunk = s[panel_pos:panel_end]
panel_lines = panel_chunk.splitlines(keepends=True)
stroke_line = -1
for index, line in enumerate(panel_lines):
    if "setStroke(dp(1)," in line:
        stroke_line = index
        indent = line[:len(line) - len(line.lstrip())]
        ending = chr(10) if line.endswith(chr(10)) else ""
        panel_lines[index] = indent + "setStroke(dp(1), themeStroke())" + ending
        break
if stroke_line < 0:
    raise SystemExit("Missing floating panel border declaration")
panel_chunk = "".join(panel_lines)
s = s[:panel_pos] + panel_chunk + s[panel_end:]

# Replace the earlier focus prototype if present, then place the full selector
# between duration presets and the Start button (matching the main quick-launch order).
open_index = s.find("private fun openPanel()")
if open_index < 0:
    raise SystemExit("Missing floating panel")
old_focus_start = s.find('        root.addView(text("РЕЖИМ ФОКУСА"', open_index)
if old_focus_start >= 0:
    old_focus_end = s.find('        val allowedCount =', old_focus_start)
    if old_focus_end < 0:
        raise SystemExit("Cannot safely locate end of old floating focus section")
    s = s[:old_focus_start] + s[old_focus_end:]
print("OPEN PANEL SOURCE START", s[s.find("private fun openPanel()"):s.find("private fun openPanel()") + 7000])
print("FOCUS INSERT DIAGNOSTICS", s.find("private fun openPanel()"), s.find("root.addView(presets)"), s.find("val activate"), s.find("val startButton"), s.find("panelStartButton"), s.find("val stop = Button"))
presets_index = s.find("root.addView(presets)")
if presets_index >= 0:
    activate_index = s.find(chr(10), presets_index)
    activate_index = len(s) if activate_index < 0 else activate_index + 1
else:
    activate_index = s.find("val activate = Button(this).apply")
    if activate_index < 0:
        activate_index = s.find("val startButton = Button(this).apply")
    if activate_index < 0:
        activate_index = s.find("panelStartButton = activate")
    if activate_index < 0:
        activate_index = s.find("val stop = Button(this).apply")
    if activate_index < 0:
        raise SystemExit("Missing floating quick-launch action insertion point")
    activate_index = s.rfind("\\n", 0, activate_index) + 1
focus_ui = '''        root.addView(text("ЧЕМ ТЫ БУДЕШЬ ЗАНИМАТЬСЯ?", 12f, themeAccent(), true).apply {
            setPadding(0, dp(2), 0, dp(7))
        })
        root.addView(text(
            "Выбери цель блокировки — она сохранится для следующего запуска.",
            11f, Color.LTGRAY
        ).apply { setPadding(0, 0, 0, dp(8)) })

        val selectedMode = FocusModeStore.validMode(
            prefs.getString(FocusModeStore.MODE_KEY, "study").orEmpty()
        )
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
                        setColor(if (selected) themeAccent2() else Color.rgb(31, 43, 69))
                        cornerRadius = dp(10).toFloat()
                        setStroke(dp(1), if (selected) themeAccent() else themeStroke())
                    }
                    setPadding(dp(6), dp(9), dp(6), dp(9))
                    setOnClickListener {
                        if (mode == "custom") {
                            chooseFocusMode("custom")
                        } else {
                            chooseFocusMode(mode)
                        }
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
            root.addView(row, LinearLayout.LayoutParams(-1, -2).apply {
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
            background = rounded(Color.rgb(35, 49, 78), 10, themeStroke())
            setPadding(dp(11), dp(7), dp(11), dp(7))
            visibility = if (selectedMode == "custom") View.VISIBLE else View.GONE
        }
        root.addView(customFocusInput, LinearLayout.LayoutParams(-1, dp(42)).apply {
            topMargin = dp(2)
            bottomMargin = dp(7)
        })
        val saveCustomFocus = Button(this).apply {
            text = "СОХРАНИТЬ СВОЙ РЕЖИМ"
            isAllCaps = false
            textSize = 11f
            setTextColor(Color.WHITE)
            background = rounded(themeAccent2(), 10, themeAccent())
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
        root.addView(saveCustomFocus, LinearLayout.LayoutParams(-1, dp(36)).apply {
            bottomMargin = dp(10)
        })

'''
s = s[:activate_index] + focus_ui + s[activate_index:]

# Theme the floating panel's primary action instead of leaving it permanently cyan/blue.
s = s.replace("intArrayOf(Color.rgb(0, 170, 190), Color.rgb(70, 100, 240))",
              "intArrayOf(themeAccent(), themeAccent2())", 1)

# Make the selected floating palette refresh while the overlay is already running.
once(overlay,
"""    private fun updateBubbleTimer() {
        val left = SessionRuntime.remainingMs()
        val active = left > 0L
        bubbleTimer?.text = if (active) "ON" else "OFF"
""",
"""    private fun updateBubbleTimer() {
        val left = SessionRuntime.remainingMs()
        val active = left > 0L
        bubble?.background = GradientDrawable(
            GradientDrawable.Orientation.TL_BR,
            intArrayOf(themeAccent(), themeSurfaceEnd())
        ).apply {
            shape = GradientDrawable.OVAL
            setStroke(dp(2), themeAccent())
        }
        bubbleTimer?.text = if (active) "ON" else "OFF"
""",
"live floating palette refresh")

# Make the selected mode labels match the five chips and custom entry.
overlay.write_text(s, encoding="utf-8")
print("=== NETPAUSE 6.10 OVERLAY DEBUG ===")
import subprocess
subprocess.run(["bash", "-lc", "nl -ba app/src/main/java/ru/netpause/app/OverlayService.kt | sed -n '760,950p'"], check=True)


store = Path("app/src/main/java/ru/netpause/app/FocusModeStore.kt")
s = store.read_text(encoding="utf-8")
s = s.replace('''        "work" -> "Работа"
        "study" -> "Учёба"
        "rest" -> "Отдых"
        "custom" -> normalizeCustomName(customName).ifBlank { "Свой режим" }
        else -> "Работа"
''','''        "study" -> "Учёба"
        "project" -> "Проект"
        "reading" -> "Чтение"
        "personal" -> "Личное"
        "other" -> "Другое"
        "custom" -> normalizeCustomName(customName).ifBlank { "Свой режим" }
        else -> "Учёба"
''')
s = s.replace('''if (mode in setOf("work", "study", "rest", "custom")) mode else "work"''',
              '''if (mode in setOf("study", "project", "reading", "personal", "other", "custom")) mode else "study"''')
store.write_text(s, encoding="utf-8")

test = Path("app/src/test/java/ru/netpause/app/FocusModeStoreTest.kt")
test.write_text("""package ru.netpause.app

import org.junit.Assert.assertEquals
import org.junit.Test

class FocusModeStoreTest {
    @Test fun quickLaunchModesHaveExpectedLabels() {
        assertEquals("Учёба", FocusModeStore.label("study", ""))
        assertEquals("Проект", FocusModeStore.label("project", ""))
        assertEquals("Чтение", FocusModeStore.label("reading", ""))
        assertEquals("Личное", FocusModeStore.label("personal", ""))
        assertEquals("Другое", FocusModeStore.label("other", ""))
    }

    @Test fun customModeTrimsAndLimitsTheUserLabel() {
        assertEquals("Спорт", FocusModeStore.label("custom", "  Спорт   "))
        assertEquals(24, FocusModeStore.normalizeCustomName("А".repeat(40)).length)
        assertEquals("Свой режим", FocusModeStore.label("custom", "   "))
    }

    @Test fun unknownModeFallsBackToStudy() {
        assertEquals("study", FocusModeStore.validMode("unknown"))
        assertEquals("project", FocusModeStore.validMode("project"))
    }
}
""", encoding="utf-8")
PY
