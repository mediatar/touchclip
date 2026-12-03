# TouchClip

<div align="center">

**Нативная macOS-утилита в строке меню для управления одной рукой с трекпада: копирование текста и фото, вставка, Enter и скриншот области — без кликов и клавиатуры.**

[![macOS 14+](https://img.shields.io/badge/macOS-14%2B-000000?style=for-the-badge&logo=apple&logoColor=white)](https://github.com/mediatar/touchclip)
[![Apple Silicon](https://img.shields.io/badge/Apple_Silicon-arm64-1D4ED8?style=for-the-badge&logo=apple&logoColor=white)](https://github.com/mediatar/touchclip/releases)
[![Swift 6](https://img.shields.io/badge/Swift-6.0-F05138?style=for-the-badge&logo=swift&logoColor=white)](https://swift.org)
[![License: MIT](https://img.shields.io/badge/License-MIT-22C55E?style=for-the-badge)](LICENSE)
[![Latest Release](https://img.shields.io/github/v/release/mediatar/touchclip?style=for-the-badge&color=0891B2)](https://github.com/mediatar/touchclip/releases/latest)
[![Author](https://img.shields.io/badge/Author-Bologa_Maxim_(@mediatar)-6366F1?style=for-the-badge&logo=github)](https://github.com/mediatar)

</div>

---

## О проекте

**TouchClip** читает сырые мультитач-кадры трекпада напрямую через `MultitouchSupport.framework` и превращает естественные жесты «удержание + двойной тап другим пальцем» в мгновенные действия. Утилита сама понимает контекст: выделили ли вы текст, навели курсор на картинку в браузере или поставили курсор в поле ввода.

Написана на чистом **Swift 6** + **SwiftUI** + **AppKit** с **нулевым числом внешних зависимостей**.

---

## Жесты

| Жест на трекпаде | Действие | Контекст и поведение |
| --- | --- | --- |
| **1 палец лежит + 2 удара 2-м** | `⌘C` / Фото / `⌘V` | Если текст выделен (или только что выделен перетаскиванием — даже с ещё зажатой кнопкой мыши) → `⌘C`. Если открыто/под курсором изображение → копирует картинку в буфер. Если курсор в поле ввода → `⌘V`. |
| **2 пальца лежат + 2 удара 3-м** | `Enter ↩` | Отправляет подтверждение / перенос строки без отрыва руки от трекпада. |
| **3 пальца лежат + 2 удара 4-м** | Скриншот `⌃⇧⌘4` | Запускает системное выделение области прямо в буфер обмена (сам HUD TouchClip на снимок не попадает). |

> **Защита от случайных срабатываний:** скролл двумя пальцами, зум, правый клик, жесты 3–4 пальцами и случайные касания ладонью по краям трекпада автоматически отфильтровываются.

---

## Ключевые возможности

- **Умный режим (`Авто`)**: сам различает выделение текста, активное перетаскивание, поле ввода и изображение (поддерживается переключение и в ручные режимы `Только ⌘C` / `Только ⌘V`).
- **Копирование фото с веб-страниц и вьюеров**: по наведению на картинку в браузере/Telegram/Electron (`AXManualAccessibility` + контекстное меню) или по активному `AXImage` (Просмотр, Фото).
- **Работает в любой раскладке (RU / EN)**: шорткаты отправляются по аппаратным keyCode (`CGEvent`), раскладка клавиатуры не мешает.
- **Гибкое ограничение зоны трекпада**: независимая настройка всех 4 границ (Слева / Справа / Сверху / Снизу) прямо перетаскиванием ручек на мини-трекпаде или ползунками, готовые пресеты (`Стандарт`, `Правша`, `Левша`, `Центр`, `Весь тач`) и отдельный игнор нижних углов от ладони + отсечение микрокасаний короче `15 мс`.
- **Современное меню с 3 вкладками и песочницей**: вкладки **Главная**, **Зона** и **Тест** + отдельное окно тестирования со счётчиками `⌘C / ⌘V / ↩ / ⌖`, полем для проверки вставки/Enter, превью буфера обмена и живым логом.
- **Тактильный отклик и HUD**: лёгкая вибрация трекпада (Taptic Engine) и аккуратная плашка у курсора.

---

## Установка

### Вариант 1 — Готовый установщик `.dmg` (рекомендуется)

1. Скачай `TouchClip-*-arm64.dmg` со страницы [**Releases**](https://github.com/mediatar/touchclip/releases/latest).
2. Открой образ и перетащи **TouchClip.app** в папку **Applications**.
3. Сними карантин Gatekeeper (см. раздел [Первый запуск и разрешения](#первый-запуск-и-разрешения-macos)).

### Вариант 2 — Установка одной командой в терминале

Скрипт скачает последний релиз `.zip`, распакует в `/Applications/TouchClip.app`, снимет флаг карантина и сразу запустит утилиту:

```bash
curl -fsSL https://raw.githubusercontent.com/mediatar/touchclip/main/scripts/install.sh | bash
```

### Вариант 3 — Сборка из исходников

Требуется macOS 14+ и Swift 6 (Xcode или Command Line Tools):

```bash
git clone https://github.com/mediatar/touchclip.git
cd touchclip
./scripts/install.sh --from-source
```

Или собрать `.dmg` и `.zip` локально в папку `build/`:

```bash
./scripts/build-dmg.sh 1.0.0
```

---

## Первый запуск и разрешения macOS

1. **Gatekeeper (при скачивании из интернета):** поскольку приложение подписано ad-hoc без платного сертификата Apple Developer ID, при ручной установке из `.dmg` сними карантин одной командой (при установке через `install.sh` это делается автоматически):
   ```bash
   xattr -cr /Applications/TouchClip.app
   ```
2. **Универсальный доступ (Accessibility):** при первом запуске открой иконку руки в строке меню → нажми **«Открыть настройки»** (`Системные настройки → Конфиденциальность и безопасность → Универсальный доступ`) и включи **TouchClip**. Это нужно для чтения выделенного текста и отправки `⌘C` / `⌘V` / `↩`.

---

## Архитектура

```text
Sources/
├── CMultitouchBridge/   # Динамическая загрузка MultitouchSupport.framework (dlopen/dlsym) и C-коллбек
├── TouchClipCore/       # Чистая логика без UI: распознаватели жестов и контекстный ActionDecider
│   ├── TouchContact.swift
│   ├── GestureSettings.swift
│   ├── TipDoubleTapRecognizer.swift
│   ├── TwoHoldDoubleTapRecognizer.swift   # MultiHold, TwoHold (Enter), ThreeHold (Screenshot)
│   └── ActionDecider.swift
└── TouchClip/           # macOS Menu Bar приложение (SwiftUI + AppKit + Accessibility)
    ├── TouchClipApp.swift
    ├── AppModel.swift
    ├── MenuBarView.swift
    ├── TrackpadZoneCanvas.swift
    ├── TestingPlaygroundView.swift
    ├── PlaygroundWindowController.swift
    ├── MultitouchManager.swift
    ├── MouseSelectionTracker.swift
    ├── AccessibilityInspector.swift
    ├── ShortcutSender.swift
    └── HUDOverlayController.swift
Tests/
└── TouchClipCoreTests/  # 49 юнит-тестов конечных автоматов, зоны и логики выбора действия
scripts/
├── generate-icon.swift  # Генератор AppIcon.icns
├── build-app.sh         # Сборка и ad-hoc подпись TouchClip.app
├── build-dmg.sh         # Упаковка .dmg, .zip и SHA256SUMS.txt
└── install.sh           # Установщик из релиза или исходников
```

---

## Тестирование

```bash
swift test
```

*(Если на машине установлены только Command Line Tools без полного Xcode:)*

```bash
swift test --disable-sandbox -Xswiftc -load-plugin-library -Xswiftc /Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/testing/libTestingMacros.dylib
```

---

## Автор

**Bologa Maxim ([@mediatar](https://github.com/mediatar))**

- GitHub: [https://github.com/mediatar](https://github.com/mediatar)
- Email: `webmoney96@yandex.ru`

## Лицензия

Проект распространяется под лицензией [MIT](LICENSE).
