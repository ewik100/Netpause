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
if 'versionName = "6.7.0"' not in s or 'versionCode = 35' not in s:
    raise SystemExit("Unexpected Gradle version; refusing 6.8.0 patch")
s = s.replace('versionName = "6.7.0"', 'versionName = "6.8.0"', 1)
s = s.replace('versionCode = 35', 'versionCode = 36', 1)
build.write_text(s, encoding="utf-8")

# A small pure Kotlin model makes mode labels and custom names predictable and testable.
Path("app/src/main/java/ru/netpause/app/FocusModeStore.kt").write_text("""package ru.netpause.app

object FocusModeStore {
    const val MODE_KEY = "focus_mode"
    const val CUSTOM_KEY = "focus_custom_label"

    fun normalizeCustomName(value: String): String =
        value.trim().replace(Regex("\\s+"), " ").take(24)

    fun label(mode: String, customName: String): String = when (mode) {
        "work" -> "Работа"
        "study" -> "Учёба"
        "rest" -> "Отдых"
        "custom" -> normalizeCustomName(customName).ifBlank { "Свой режим" }
        else -> "Работа"
    }

    fun validMode(mode: String): String =
        if (mode in setOf("work", "study", "rest", "custom")) mode else "work"
}
""", encoding="utf-8")

test = Path("app/src/test/java/ru/netpause/app/FocusModeStoreTest.kt")
test.write_text("""package ru.netpause.app

import org.junit.Assert.assertEquals
import org.junit.Test

class FocusModeStoreTest {
    @Test fun standardModesHaveStableRussianLabels() {
        assertEquals("Работа", FocusModeStore.label("work", ""))
        assertEquals("Учёба", FocusModeStore.label("study", ""))
        assertEquals("Отдых", FocusModeStore.label("rest", ""))
    }

    @Test fun customModeTrimsAndLimitsTheUserLabel() {
        assertEquals("Чтение", FocusModeStore.label("custom", "  Чтение   "))
        assertEquals(24, FocusModeStore.normalizeCustomName("А".repeat(40)).length)
        assertEquals("Свой режим", FocusModeStore.label("custom", "   "))
    }

    @Test fun unknownModeFallsBackToWork() {
        assertEquals("work", FocusModeStore.validMode("unknown"))
        assertEquals("study", FocusModeStore.validMode("study"))
    }
}
""", encoding="utf-8")

main = Path("app/src/main/java/ru/netpause/app/MainActivity.kt")
s = main.read_text(encoding="utf-8")

# Palette is persisted locally and shared with the overlay service.
once(main,
"""    private fun pageBackground(): GradientDrawable = GradientDrawable(
        GradientDrawable.Orientation.TL_BR,
        intArrayOf(Color.rgb(8, 15, 31), Color.rgb(25, 38, 70))
    )

    private fun panelBackground(): GradientDrawable = GradientDrawable(
        GradientDrawable.Orientation.TL_BR,
        intArrayOf(Color.rgb(14, 23, 45), Color.rgb(29, 43, 76))
    ).apply {
        cornerRadius = dp(22).toFloat()
        setStroke(dp(1), Color.rgb(55, 92, 145))
    }
""",
"""    private fun themeIndex(): Int = prefs.getInt("np_theme", 0).coerceIn(0, 2)
    private fun themeAccent(): Int = when (themeIndex()) {
        1 -> Color.rgb(174, 105, 255)
        2 -> Color.rgb(45, 205, 145)
        else -> Color.rgb(0, 190, 205)
    }
    private fun themeAccent2(): Int = when (themeIndex()) {
        1 -> Color.rgb(83, 91, 245)
        2 -> Color.rgb(30, 145, 125)
        else -> Color.rgb(65, 95, 225)
    }
    private fun themeStroke(): Int = when (themeIndex()) {
        1 -> Color.rgb(116, 79, 175)
        2 -> Color.rgb(55, 135, 115)
        else -> Color.rgb(55, 92, 145)
    }

    private fun pageBackground(): GradientDrawable = GradientDrawable(
        GradientDrawable.Orientation.TL_BR,
        when (themeIndex()) {
            1 -> intArrayOf(Color.rgb(17, 10, 34), Color.rgb(43, 22, 72))
            2 -> intArrayOf(Color.rgb(7, 24, 27), Color.rgb(14, 54, 48))
            else -> intArrayOf(Color.rgb(8, 15, 31), Color.rgb(25, 38, 70))
        }
    )

    private fun panelBackground(): GradientDrawable = GradientDrawable(
        GradientDrawable.Orientation.TL_BR,
        when (themeIndex()) {
            1 -> intArrayOf(Color.rgb(27, 18, 49), Color.rgb(47, 31, 77))
            2 -> intArrayOf(Color.rgb(12, 39, 38), Color.rgb(20, 61, 55))
            else -> intArrayOf(Color.rgb(14, 23, 45), Color.rgb(29, 43, 76))
        }
    ).apply {
        cornerRadius = dp(22).toFloat()
        setStroke(dp(1), themeStroke())
    }
""", "MainActivity theme helpers")

once(main,
"""            background = GradientDrawable(
                GradientDrawable.Orientation.LEFT_RIGHT,
                intArrayOf(Color.rgb(0, 165, 190), Color.rgb(65, 95, 225))
            ).apply { cornerRadius = dp(14).toFloat() }""",
"""            background = GradientDrawable(
                GradientDrawable.Orientation.LEFT_RIGHT,
                intArrayOf(themeAccent(), themeAccent2())
            ).apply { cornerRadius = dp(14).toFloat() }""", "themed main action button")

helpers = """
    private fun saveFocusMode(mode: String, customName: String = prefs.getString(FocusModeStore.CUSTOM_KEY, "").orEmpty()) {
        prefs.edit()
            .putString(FocusModeStore.MODE_KEY, FocusModeStore.validMode(mode))
            .putString(FocusModeStore.CUSTOM_KEY, FocusModeStore.normalizeCustomName(customName))
            .apply()
    }

    private fun showCustomFocusDialog() {
        val input = EditText(this).apply {
            setSingleLine(true)
            textSize = 16f
            setText(prefs.getString(FocusModeStore.CUSTOM_KEY, "").orEmpty())
            hint = "Например: Чтение, спорт, проект"
            filters = arrayOf(android.text.InputFilter.LengthFilter(24))
        }
        android.app.AlertDialog.Builder(this)
            .setTitle("Название своего режима")
            .setMessage("Напиши, для чего включаешь блокировку.")
            .setView(input)
            .setNegativeButton("Отмена", null)
            .setPositiveButton("Сохранить") { _, _ ->
                val name = FocusModeStore.normalizeCustomName(input.text.toString())
                if (name.isBlank()) {
                    Toast.makeText(this, "Введи название режима", Toast.LENGTH_SHORT).show()
                } else {
                    saveFocusMode("custom", name)
                    showDashboard()
                }
            }
            .show()
    }

    private fun focusModeLabel(): String = FocusModeStore.label(
        prefs.getString(FocusModeStore.MODE_KEY, "work").orEmpty(),
        prefs.getString(FocusModeStore.CUSTOM_KEY, "").orEmpty()
    )

"""
once(main, "    private fun startSession(minutes: Int) {", helpers + "    private fun startSession(minutes: Int) {", "MainActivity focus helpers")

# Add compact focus presets to the dashboard. Selecting a mode changes only the next session profile.
focus_ui = """
        val focusCard = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(13), dp(12), dp(13), dp(12))
            background = panelBackground()
        }
        focusCard.addView(makeText("РЕЖИМ ФОКУСА", 12f, themeAccent(), true))
        focusCard.addView(makeText(
            "Выбери, для чего отключить интернет. Настройка применяется к следующему запуску.",
            10f, Color.LTGRAY
        ).apply { setPadding(0, dp(4), 0, dp(9)) })
        val selectedFocus = FocusModeStore.validMode(prefs.getString(FocusModeStore.MODE_KEY, "work").orEmpty())
        val focusRows = listOf(
            listOf("work" to "Работа", "study" to "Учёба"),
            listOf("rest" to "Отдых", "custom" to focusModeLabel())
        )
        focusRows.forEach { rowModes ->
            val row = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
            rowModes.forEach { (mode, label) ->
                val chosen = mode == selectedFocus
                val chip = TextView(this).apply {
                    text = (if (chosen) "✓  " else "") + label
                    textSize = 11f
                    gravity = Gravity.CENTER
                    maxLines = 1
                    ellipsize = android.text.TextUtils.TruncateAt.END
                    setTextColor(Color.WHITE)
                    background = GradientDrawable().apply {
                        setColor(if (chosen) themeAccent2() else Color.rgb(31, 43, 69))
                        cornerRadius = dp(11).toFloat()
                        setStroke(dp(1), if (chosen) themeAccent() else themeStroke())
                    }
                    setPadding(dp(5), dp(9), dp(5), dp(9))
                    setOnClickListener {
                        if (mode == "custom") showCustomFocusDialog()
                        else { saveFocusMode(mode); showDashboard() }
                    }
                }
                row.addView(chip, LinearLayout.LayoutParams(0, dp(38), 1f).apply {
                    if (mode == "work" || mode == "rest") marginEnd = dp(6)
                })
            }
            focusCard.addView(row, LinearLayout.LayoutParams(-1, -2).apply {
                bottomMargin = dp(6)
            })
        }
        root.addView(focusCard, LinearLayout.LayoutParams(-1, -2).apply {
            bottomMargin = dp(12)
        })

        val themeCard = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(13), dp(11), dp(13), dp(11))
            background = panelBackground()
        }
        themeCard.addView(makeText("ЦВЕТОВАЯ ТЕМА", 11f, themeAccent(), true))
        val themeRow = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
        listOf("Классика", "Фиолетовая", "Изумрудная").forEachIndexed { index, label ->
            val selected = themeIndex() == index
            val color = when (index) {
                1 -> Color.rgb(174, 105, 255)
                2 -> Color.rgb(45, 205, 145)
                else -> Color.rgb(0, 190, 205)
            }
            val chip = TextView(this).apply {
                text = (if (selected) "✓ " else "") + label
                textSize = 10f
                gravity = Gravity.CENTER
                setTextColor(Color.WHITE)
                background = GradientDrawable().apply {
                    setColor(if (selected) color else Color.rgb(31, 43, 69))
                    cornerRadius = dp(10).toFloat()
                    setStroke(dp(1), color)
                }
                setPadding(dp(4), dp(9), dp(4), dp(9))
                setOnClickListener {
                    prefs.edit().putInt("np_theme", index).apply()
                    showDashboard()
                }
            }
            themeRow.addView(chip, LinearLayout.LayoutParams(0, dp(36), 1f).apply {
                if (index < 2) marginEnd = dp(5)
            })
        }
        themeCard.addView(themeRow, LinearLayout.LayoutParams(-1, -2).apply {
            topMargin = dp(7)
        })
        root.addView(themeCard, LinearLayout.LayoutParams(-1, -2).apply {
            bottomMargin = dp(12)
        })

"""
once(main, "        root.addView(hero, LinearLayout.LayoutParams(-1, -2).apply { bottomMargin = dp(8) })\n", 
      "        root.addView(hero, LinearLayout.LayoutParams(-1, -2).apply { bottomMargin = dp(8) })\n" + focus_ui,
      "dashboard focus and theme cards")

# Selected duration chips and slider follow the selected accent.
once(main, "if (selected) Color.rgb(0, 145, 170) else Color.rgb(35, 51, 80)",
     "if (selected) themeAccent2() else Color.rgb(35, 51, 80)", "duration selected fill")
once(main, "if (selected) Color.rgb(100, 230, 240) else Color.rgb(67, 91, 130)",
     "if (selected) themeAccent() else themeStroke()", "duration selected stroke")
once(main, "progressTintList = android.content.res.ColorStateList.valueOf(Color.rgb(0, 205, 215))",
     "progressTintList = android.content.res.ColorStateList.valueOf(themeAccent())", "duration slider")
once(main, "thumbTintList = android.content.res.ColorStateList.valueOf(Color.rgb(125, 235, 245))",
     "thumbTintList = android.content.res.ColorStateList.valueOf(themeAccent2())", "duration thumb")

main.write_text(s, encoding="utf-8")

# The floating panel gets the same mode selector and theme palette, without launching a separate screen.
overlay = Path("app/src/main/java/ru/netpause/app/OverlayService.kt")
s = overlay.read_text(encoding="utf-8")

overlay_helpers = """
    private fun themeIndex(): Int = prefs.getInt("np_theme", 0).coerceIn(0, 2)
    private fun themeAccent(): Int = when (themeIndex()) {
        1 -> Color.rgb(174, 105, 255)
        2 -> Color.rgb(45, 205, 145)
        else -> Color.rgb(0, 190, 205)
    }
    private fun themeAccent2(): Int = when (themeIndex()) {
        1 -> Color.rgb(83, 91, 245)
        2 -> Color.rgb(30, 145, 125)
        else -> Color.rgb(65, 95, 225)
    }
    private fun themeStroke(): Int = when (themeIndex()) {
        1 -> Color.rgb(116, 79, 175)
        2 -> Color.rgb(55, 135, 115)
        else -> Color.rgb(65, 105, 165)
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

"""
once(overlay, "    private fun openPanel() {", overlay_helpers + "    private fun openPanel() {", "overlay palette and focus helpers")

once(overlay,
"""            background = GradientDrawable(
                GradientDrawable.Orientation.TL_BR,
                intArrayOf(Color.rgb(14, 22, 45), Color.rgb(29, 44, 80))
            ).apply {
                cornerRadius = dp(24).toFloat()
                setStroke(dp(1), Color.rgb(65, 105, 165))
            }""",
"""            background = GradientDrawable(
                GradientDrawable.Orientation.TL_BR,
                when (themeIndex()) {
                    1 -> intArrayOf(Color.rgb(27, 18, 49), Color.rgb(47, 31, 77))
                    2 -> intArrayOf(Color.rgb(12, 39, 38), Color.rgb(20, 61, 55))
                    else -> intArrayOf(Color.rgb(14, 22, 45), Color.rgb(29, 44, 80))
                }
            ).apply {
                cornerRadius = dp(24).toFloat()
                setStroke(dp(1), themeStroke())
            }""", "overlay panel theme")

once(overlay, 'val brand = text("NETPAUSE", 18f, Color.rgb(100, 230, 240), true)',
     'val brand = text("NETPAUSE", 18f, themeAccent(), true)', "overlay brand accent")

overlay_focus = """
        root.addView(text("РЕЖИМ ФОКУСА", 12f, themeAccent(), true).apply {
            setPadding(0, dp(2), 0, dp(7))
        })
        root.addView(text(
            "Выбери цель блокировки для следующего запуска.",
            11f, Color.LTGRAY
        ).apply { setPadding(0, 0, 0, dp(7)) })
        val selectedMode = FocusModeStore.validMode(prefs.getString(FocusModeStore.MODE_KEY, "work").orEmpty())
        val modeRows = listOf(
            listOf("work" to "Работа", "study" to "Учёба"),
            listOf("rest" to "Отдых", "custom" to "Свой режим")
        )
        modeRows.forEach { modes ->
            val row = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
            modes.forEach { (mode, label) ->
                val chosen = selectedMode == mode
                val chip = TextView(this).apply {
                    text = (if (chosen) "✓  " else "") + label
                    textSize = 11f
                    gravity = Gravity.CENTER
                    maxLines = 1
                    ellipsize = android.text.TextUtils.TruncateAt.END
                    setTextColor(Color.WHITE)
                    background = GradientDrawable().apply {
                        setColor(if (chosen) themeAccent2() else Color.rgb(31, 43, 69))
                        cornerRadius = dp(10).toFloat()
                        setStroke(dp(1), if (chosen) themeAccent() else themeStroke())
                    }
                    setPadding(dp(4), dp(8), dp(4), dp(8))
                    setOnClickListener {
                        if (mode == "custom") {
                            prefs.edit().putString(FocusModeStore.MODE_KEY, "custom").apply()
                            Toast.makeText(this@OverlayService, "Введи название своего режима ниже", Toast.LENGTH_SHORT).show()
                            closePanel()
                            openPanel()
                        } else {
                            chooseFocusMode(mode)
                            closePanel()
                            openPanel()
                        }
                    }
                }
                row.addView(chip, LinearLayout.LayoutParams(0, dp(36), 1f).apply {
                    if (mode == "work" || mode == "rest") marginEnd = dp(6)
                })
            }
            root.addView(row, LinearLayout.LayoutParams(-1, -2).apply {
                bottomMargin = dp(5)
            })
        }
        val customFocusInput = EditText(this).apply {
            setSingleLine(true)
            textSize = 13f
            setTextColor(Color.WHITE)
            setHintTextColor(Color.GRAY)
            hint = "Свой режим: например, чтение"
            setText(prefs.getString(FocusModeStore.CUSTOM_KEY, "").orEmpty())
            filters = arrayOf(android.text.InputFilter.LengthFilter(24))
            background = rounded(Color.rgb(35, 49, 78), 10, themeStroke())
            setPadding(dp(11), dp(7), dp(11), dp(7))
            visibility = if (selectedMode == "custom") View.VISIBLE else View.GONE
        }
        root.addView(customFocusInput, LinearLayout.LayoutParams(-1, dp(42)).apply {
            topMargin = dp(3)
            bottomMargin = dp(9)
        })
        val saveCustomFocus = Button(this).apply {
            text = "СОХРАНИТЬ НАЗВАНИЕ РЕЖИМА"
            isAllCaps = false
            textSize = 10f
            setTextColor(Color.WHITE)
            background = rounded(Color.rgb(45, 58, 95), 10, themeStroke())
            visibility = if (selectedMode == "custom") View.VISIBLE else View.GONE
            setOnClickListener {
                val name = FocusModeStore.normalizeCustomName(customFocusInput.text.toString())
                if (name.isBlank()) {
                    Toast.makeText(this@OverlayService, "Введи название режима", Toast.LENGTH_SHORT).show()
                } else {
                    chooseFocusMode("custom", name)
                    Toast.makeText(this@OverlayService, "Режим «$name» сохранён", Toast.LENGTH_SHORT).show()
                    closePanel()
                    openPanel()
                }
            }
        }
        root.addView(saveCustomFocus, LinearLayout.LayoutParams(-1, dp(36)).apply {
            bottomMargin = dp(10)
        })

        val themeRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
        }
        listOf("Классика", "Фиолетовая", "Изумрудная").forEachIndexed { index, label ->
            val color = when (index) {
                1 -> Color.rgb(174, 105, 255)
                2 -> Color.rgb(45, 205, 145)
                else -> Color.rgb(0, 190, 205)
            }
            val chip = TextView(this).apply {
                text = (if (themeIndex() == index) "✓ " else "") + label
                textSize = 9f
                gravity = Gravity.CENTER
                setTextColor(Color.WHITE)
                background = rounded(
                    if (themeIndex() == index) color else Color.rgb(31, 43, 69),
                    9, color
                )
                setPadding(dp(3), dp(8), dp(3), dp(8))
                setOnClickListener {
                    prefs.edit().putInt("np_theme", index).apply()
                    closePanel()
                    openPanel()
                }
            }
            themeRow.addView(chip, LinearLayout.LayoutParams(0, dp(34), 1f).apply {
                if (index < 2) marginEnd = dp(5)
            })
        }
        root.addView(text("СТИЛЬ ПРИЛОЖЕНИЯ", 10f, themeAccent(), true).apply {
            setPadding(0, dp(4), 0, dp(6))
        })
        root.addView(themeRow, LinearLayout.LayoutParams(-1, -2).apply {
            bottomMargin = dp(12)
        })

"""
once(overlay, '        val allowedCount = prefs.getStringSet("allowed_apps", emptySet())?.size ?: 0',
     overlay_focus + '        val allowedCount = prefs.getStringSet("allowed_apps", emptySet())?.size ?: 0',
     "overlay focus and theme selectors")

# The custom mode must be named before the timer starts; this does not change VPN routing or allow-list behavior.
once(overlay,
"""                } else if (VpnService.prepare(this@OverlayService) != null) {""",
"""                } else if (
                    prefs.getString(FocusModeStore.MODE_KEY, "work") == "custom" &&
                    FocusModeStore.normalizeCustomName(customFocusInput.text.toString()).isBlank()
                ) {
                    Toast.makeText(this@OverlayService, "Сначала укажи название своего режима", Toast.LENGTH_SHORT).show()
                } else if (VpnService.prepare(this@OverlayService) != null) {""",
"overlay custom mode validation")
once(overlay,
"""                    prefs.edit().putInt("last_minutes", mins).apply()
                    val service = Intent(this@OverlayService, BlockVpnService::class.java)""",
"""                    val focusName = if (prefs.getString(FocusModeStore.MODE_KEY, "work") == "custom") {
                        FocusModeStore.normalizeCustomName(customFocusInput.text.toString())
                    } else {
                        FocusModeStore.label(
                            prefs.getString(FocusModeStore.MODE_KEY, "work").orEmpty(),
                            prefs.getString(FocusModeStore.CUSTOM_KEY, "").orEmpty()
                        )
                    }
                    prefs.edit()
                        .putInt("last_minutes", mins)
                        .putString(FocusModeStore.CUSTOM_KEY,
                            if (prefs.getString(FocusModeStore.MODE_KEY, "work") == "custom") focusName
                            else prefs.getString(FocusModeStore.CUSTOM_KEY, "").orEmpty())
                        .apply()
                    val service = Intent(this@OverlayService, BlockVpnService::class.java)""",
"overlay focus persistence")
once(overlay,
"""            background = GradientDrawable(
                GradientDrawable.Orientation.LEFT_RIGHT,
                intArrayOf(Color.rgb(0, 170, 190), Color.rgb(70, 100, 240))
            ).apply { cornerRadius = dp(14).toFloat() }""",
"""            background = GradientDrawable(
                GradientDrawable.Orientation.LEFT_RIGHT,
                intArrayOf(themeAccent(), themeAccent2())
            ).apply { cornerRadius = dp(14).toFloat() }""", "overlay activate theme")

overlay.write_text(s, encoding="utf-8")
PY
