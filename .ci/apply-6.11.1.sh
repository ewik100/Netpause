#!/usr/bin/env bash
set -euo pipefail

python3 - <<'PY'
from pathlib import Path

def once(path: Path, old: str, new: str, label: str) -> None:
    source = path.read_text(encoding="utf-8")
    count = source.count(old)
    if count != 1:
        raise SystemExit(f"Expected exactly one anchor for {label}, found {count}")
    path.write_text(source.replace(old, new, 1), encoding="utf-8")

build = Path("app/build.gradle.kts")
source = build.read_text(encoding="utf-8")
if 'versionName = "6.11.0"' not in source or "versionCode = 39" not in source:
    raise SystemExit("Unexpected Gradle version; refusing 6.11.1 patch")
source = source.replace('versionName = "6.11.0"', 'versionName = "6.11.1"', 1)
source = source.replace("versionCode = 39", "versionCode = 40", 1)
build.write_text(source, encoding="utf-8")

overlay = Path("app/src/main/java/ru/netpause/app/OverlayService.kt")
once(
    overlay,
    '''        val focusOptions = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            visibility = if (selectedMode == "custom") View.VISIBLE else View.GONE
        }''',
    '''        val focusOptions = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            visibility = View.GONE
        }''',
    "collapsed focus mode container"
)
old_arrow = '            focusHeader.text = "Режим: $selectedModeLabel  ' + '$' + '{if (expanded) "▴" else "▾"}"'
new_arrow = '            focusHeader.text = "Режим: $selectedModeLabel  " + (if (expanded) "▴" else "▾")'
once(overlay, old_arrow, new_arrow, "focus accordion arrow expression")
once(
    overlay,
    '''            focusOptions.visibility = if (expanded) View.VISIBLE else View.GONE
            focusHeader.text = "Режим: $selectedModeLabel  " + (if (expanded) "▴" else "▾")
            if (expanded) {''',
    '''            focusOptions.visibility = if (expanded) View.VISIBLE else View.GONE
            focusHeader.text = "Режим: $selectedModeLabel  " + (if (expanded) "▴" else "▾")
            focusHeader.contentDescription = if (expanded) {
                "Режим фокуса. Нажми, чтобы свернуть список."
            } else {
                "Режим фокуса. Нажми, чтобы развернуть список."
            }
            if (expanded) {''',
    "accordion accessibility state"
)

main = Path("app/src/main/java/ru/netpause/app/MainActivity.kt")
once(
    main,
    '''        const val EXTRA_OPEN_PERMISSIONS = "open_permissions"''',
    '''        const val EXTRA_OPEN_PERMISSIONS = "open_permissions"
        const val PRIVACY_POLICY_URL = "https://ewik100.github.io/Netpause/privacy-policy.html"''',
    "privacy policy URL constant"
)
once(
    main,
    '''            "ПРИВАТНОСТЬ" to "В приложении нет аккаунта, рекламы и аналитических SDK. Задачи, исключения и статистика хранятся на телефоне. Локальный VPN-фильтр не использует удалённый VPN-сервер.",''',
    '''            "ПРИВАТНОСТЬ" to "Нет аккаунта, рекламы или аналитики. Задачи, исключения и статистика хранятся на телефоне. Для проверки и установки обновлений используется Google Play In-App Updates; запросы обновления обрабатывает Google Play. Локальный VPN-фильтр не перенаправляет трафик на удалённый VPN-сервер.",''',
    "accurate privacy summary in About"
)
once(
    main,
    '''            "ЧТО НОВОГО" to "Версия 6.0.1: полностью бесплатная блокировка без ключей, подписок и дневных лимитов; быстрый запуск с главного экрана; улучшенная плавающая кнопка; проверка обновлений через Google Play.",''',
    '''            "ЧТО НОВОГО" to "Версия 6.11.1: отдельные палитры Sunset Ember, Arctic Ice и Sakura Bloom; компактный сворачиваемый список режимов; исправлено соответствие стрелки и состояния меню; подготовлена сборка Android App Bundle для Google Play.",''',
    "current release notes in About"
)
once(
    main,
    '''        setScreenContent(scroll)
    }

    private fun showDataTools() {''',
    '''        root.addView(
            makeStyledButton(tr("Политика конфиденциальности"), ButtonKind.SECONDARY) {
                try {
                    startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(PRIVACY_POLICY_URL)))
                } catch (_: Exception) {
                    Toast.makeText(
                        this,
                        tr("Не удалось открыть страницу политики конфиденциальности"),
                        Toast.LENGTH_LONG
                    ).show()
                }
            },
            LinearLayout.LayoutParams(-1, dp(46)).apply {
                topMargin = dp(4)
                bottomMargin = dp(6)
            }
        )
        setScreenContent(scroll)
    }

    private fun showDataTools() {''',
    "in-app privacy policy link"
)

language = Path("app/src/main/java/ru/netpause/app/AppLanguage.kt")
once(
    language,
    '''        "Резервная копия" to "Backup", "О NetPause" to "About NetPause",''',
    '''        "Резервная копия" to "Backup", "О NetPause" to "About NetPause",
        "Политика конфиденциальности" to "Privacy policy",
        "Не удалось открыть страницу политики конфиденциальности" to "Unable to open the privacy policy page",''',
    "privacy policy translations"
)

policy = Path("docs/privacy-policy.html")
source = policy.read_text(encoding="utf-8")
source = source.replace(
    "Последнее обновление: 27 ноября 2026 года · Версия приложения: 6.0",
    "Последнее обновление: 29 ноября 2026 года · Версия приложения: 6.11.1",
    1
)
old_privacy = "Задачи, настройки, статистика и список приложений-исключений хранятся на устройстве. NetPause не использует подписки, коды доступа, регистрацию аккаунта, рекламные сети, аналитику или собственную облачную синхронизацию. Локальный VPN-фильтр работает на телефоне и не перенаправляет трафик на удалённый VPN-сервер."
new_privacy = "Задачи, настройки, статистика и список приложений-исключений хранятся на устройстве. NetPause не использует подписки, коды доступа, регистрацию аккаунта, рекламные сети, рекламные SDK, аналитические SDK или собственную облачную синхронизацию. Для проверки доступности и установки обновлений приложение использует библиотеку Google Play In-App Updates; соответствующие запросы и доставку обновлений обрабатывает Google Play по своим правилам. Локальный VPN-фильтр работает на телефоне: пакеты приложений, не включённых в список исключений, отбрасываются локально, а трафик не перенаправляется на удалённый VPN-сервер."
if source.count(old_privacy) != 1:
    raise SystemExit("Privacy policy content anchor not found exactly once")
source = source.replace(old_privacy, new_privacy, 1)
policy.write_text(source, encoding="utf-8")

listing = Path("STORE_LISTING_RU.md")
source = listing.read_text(encoding="utf-8")
anchor = "NetPause временно ограничивает интернет у выбранных приложений Android, оставляя сеть доступной приложениям, которые пользователь добавил в список исключений."
addition = anchor + "\n\n**Как используется VPN:** NetPause использует Android VpnService как локальный фильтр на устройстве. Приложения из списка исключений и сам NetPause обходят фильтр; пакеты остальных приложений отбрасываются локально. Трафик не направляется на удалённый VPN-сервер."
if source.count(anchor) != 1:
    raise SystemExit("Store listing description anchor not found exactly once")
source = source.replace(anchor, addition, 1)
listing.write_text(source, encoding="utf-8")

Path("PUBLISH_READINESS_RU.md").write_text("""# NetPause 6.11.1 — подготовка к публикации

## Что проверяет CI
- Unit-тесты.
- Android Lint.
- Сборка Debug APK.
- Сборка подписанного Release APK.
- Сборка подписанного Android App Bundle (AAB).
- Проверка package name, versionCode/versionName, подписи и SHA-256.
- Архив полного исходного дерева и отчёты сборки.

## До отправки в Google Play
1. Объединить PR с линейкой 6.x и убедиться, что релизный исходный код находится в основной ветке.
2. Включить GitHub Pages для каталога docs основной ветки и проверить, что политика доступна по адресу https://ewik100.github.io/Netpause/privacy-policy.html без входа в аккаунт и географических ограничений.
3. Сверить upload-key SHA-256 в Play Console с сертификатом релизного AAB. Для нового приложения завершить настройку Play App Signing.
4. Заполнить Google Play Data safety, возрастной рейтинг, контактные данные, карточку приложения и декларации для VpnService и foreground services.
5. В описании магазина сохранить видимое объяснение локального VPN-фильтра: пакеты невыбранных приложений отбрасываются на устройстве; удалённого VPN-сервера нет.
6. Начать с внутреннего тестирования. Проверить установку и обновление поверх предыдущей подписанной версии, VPN, остановку и завершение таймера, список исключений, оверлей, перезапуск телефона, резервную копию и восстановление.
7. Проверить все семь тем, сворачивание/разворачивание режима, в том числе «Свой режим», и ссылку на политику внутри приложения на физическом POCO X5 Pro и ещё одном Android-устройстве.

## Что не подтверждает CI
Успешные тесты и сборка не подтверждают фактическое поведение на телефоне и не гарантируют одобрение Google Play. Допуск использования VpnService и декларации foreground services должны быть подтверждены в Play Console. APK предназначен для ручной установки/тестирования; для новой публикации Google Play использовать AAB.

## Данные сборки
- Package: ru.netpause.app
- Version: 6.11.1
- Version Code: 40
- Target SDK: 36
- Минимальный Android: API 26
""", encoding="utf-8")
PY
