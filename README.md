# Такт

Журнал силових тренувань українською з керуванням Spotify. Нативний SwiftUI, iOS 17+, watchOS 10+. Дані зберігаються на iPhone, реєстрація не потрібна, стартова історія порожня. Стан перевірок описано в [PROGRESS.md](PROGRESS.md).

## Збірка без Mac

Кожен `git push` запускає GitHub Actions (`.github/workflows/build.yml`): тести ядра, збірку `.ipa`, UI-тести зі знімками. Готовий файл лежить у завершеному запуску, розділ Artifacts, назва `ipa`. Особистого плану в ньому немає.

### Встановлення з Windows через Sideloadly

1. Під’єднайте iPhone кабелем і підтвердьте довіру до комп’ютера.
2. Відкрийте Sideloadly, перетягніть `Takt.ipa`, введіть свій Apple ID і натисніть Start.
3. На iPhone: Параметри → Основні → VPN і керування пристроєм → довірте своєму Apple ID.
4. Параметри → Приватність і безпека → Режим розробника, увімкніть і перезавантажте iPhone.

З безкоштовним Apple ID підпис діє 7 днів. Потім установіть той самий файл повторно поверх наявного, дані збережуться. Застосунок годинника так не встановлюється, для нього потрібен Mac.

## Збірка на Mac

Потрібні Xcode з платформами iOS і watchOS та XcodeGen.

```bash
brew install xcodegen
bash verify.sh generate      # створює Takt.xcodeproj
bash verify.sh               # усі тести, збірка, знімки
bash verify.sh ipa           # непідписаний .ipa у dist
bash verify.sh ui UDID       # UI-тести на конкретному симуляторі
```

Окремі команди після генерації:

```bash
swift test --package-path Core
xcodebuild -project Takt.xcodeproj -scheme Takt -destination 'platform=iOS Simulator,name=iPhone 17' test
xcodebuild -project Takt.xcodeproj -scheme TaktWatch -destination 'generic/platform=watchOS Simulator' CODE_SIGNING_ALLOWED=NO build
```

Щоб запустити на своєму iPhone і годиннику, додайте Apple ID в Xcode → Settings → Accounts, виберіть свою Team для цілей Takt, TaktActivity і TaktWatch та за потреби змініть префікс `ua.takt.journal` у `project.yml`. Виберіть схему Takt, свій iPhone і Run.

## Особистий план

Файл `Private/Days.takt` не потрапляє в git. За його наявності кнопка «Додати мої 3 дні» показує план одразу. Без нього виберіть `Days.takt` у «Файлах».

## Spotify

1. Створіть застосунок Web API у [Dashboard](https://developer.spotify.com/dashboard). Потрібен Premium.
2. Додайте Redirect URI без змін: `ua.takt.journal.connect://oauth/spotify`
3. Скопіюйте Client ID і вставте його в Такті, вкладка «Музика». Перезбірка не потрібна. Client Secret ніде не вводьте.
4. Увійдіть, виберіть пристрій і запустіть плейлист. Якщо пристрою немає, увімкніть будь-який трек у Spotify і натисніть «Оновити».

Під час збірки на Mac Client ID можна вказати заздалегідь: `cp -n Local.xcconfig.example Local.xcconfig` і заповнити `SPOTIFY_CLIENT_ID`.

## Імпорт зі Strong і копії

Strong → Settings → Export Strong Data → зберегти у «Файли». У Такті: Профіль → «Імпортувати Strong або відновити копію». Перед записом видно кількість занять, приклади, невідомі вправи та помилки. Повторний імпорт того самого файлу нічого не додає, а кожен імпорт можна відкотити.

Для перенесення даних використовуйте повну JSON-копію. Вона містить медіа й не містить даних Spotify. Відновлення замінює поточний журнал.

## Дозволи

Сповіщення, «Здоров’я» і вхід у Spotify запитуються лише тоді, коли ви вмикаєте відповідну функцію.

Джерела наведено в [SOURCES.md](SOURCES.md).
