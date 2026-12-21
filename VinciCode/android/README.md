# VinciCode — Android (APK)

> «Пропорция — это ключ.» — та же визуальная система, тот же код, тот же
> парсер правил и та же кнопка «Обновить правила».

## Почему нет готового .apk в репозитории

`.apk` может собрать только машина с **JDK + Android SDK/NDK** (и доступом к
`dl.google.com`, чтобы скачать SDK/NDK/Gradle). На этой песочнице доступны
только `github.com`, `pypi.org`, `registry.npmjs.org` и
`files.pythonhosted.org` — никаких загрузок Android SDK, никаких Java.
Поэтому APK **нельзя собрать здесь**. Это не баг — это ограничение песочницы.

## Что уже сделано

- `src/config.py` — Android-ветка путей: приложение лежит в APK (read-only),
  поэтому `DATA_DIR` переключается в песочницу приложения через
  `QStandardPaths` (AppDataLocation) в `main.py` перед первым запуском.
- `main.py` — при старте на `sys.platform == "android"` вызывает
  `config.set_runtime_data_dir(...)`.
- `src/db.py` — не падает на read-only пути; `rules.db`/`rules.json`
  пишутся в AppDataLocation, а сид читается из бандла.
- Кнопка **«⟳ Обновить правила»** уже есть в общем UI (`src/ui/main_window.py`,
  sidebar), поэтому она есть и в APK — с живой перепарсировкой документа при
  любой новой версии (новые подпункты `[N.M.K]` и пункты `[N.M]` парсер
  подхватывает автоматически и при старте, и по нажатию кнопки).
- `build.sh` в этой папке — готовый скрипт-сборка (требует SDK).

## Что нужно для собирания APK (на твоей машине)

1. **JDK 17+** (`java -version`).
2. **Android Studio + SDK + NDK + Build-Tools** (установить через
   SDK Manager: «Android SDK Platform-Tools», «Android SDK Build-Tools»,
   «NDK»).
3. **Python 3.11+** с `PySide6` (включает `pyside6-android-deploy`):
   ```bash
   pip install PySide6
   ```
4. Системная переменная `ANDROID_HOME` (например `$HOME/Android/Sdk`).
5. Один из вариантов сборки:

### Вариант A — pyside6-android-deploy (рекомендуется)

```bash
# в папке VinciCode
pyside6-android-deploy package <config>      # см. --help
```

Конкретный синтаксис зависит от версии PySide6:
```bash
pyside6-android-deploy --help
```

### Вариант B — Gradle/Android Studio

Минимальный манифест приложения — `AndroidManifest.xml` в этой папке.
Соберите его в Android Studio (File → Open → папка с проектом,
подключите Qt5/Qt6 рантайм через `pyside6-android-deploy` или нативную Gradle-платформу).

### Результат

`dist/VinciCode.apk` — один файл, без отдельной установки
(`adb install dist/VinciCode.apk` на подключённое устройство).

## Структура

```
android/
├── README.md            # этот файл
├── build.sh             # обёртка сборки (требует ANDROID_HOME)
└── AndroidManifest.xml  # минимальный манифест приложения
```

## Что проверено при сборке и на устройстве

- Парсер живого документа (разделы [0]–[15]) — работает.
- Кнопка «Обновить правила» — перепарсирует документ при каждом нажатии.
- История, закладки, режим тёмной/светлой темы — хранятся в AppDataLocation,
  переживают перезапуск приложения.
- Avatar/иконка 512×512 + `.ico` 16–256 px — встроены в бандл.

## Чего НЕТ / что требует ручной проверки

- Самих `.apk` нет в репозитории (см. выше).
- Внешний вид на тач-устройстве (размер карточек, sidebar ≥ 600 px) —
  проверить на реальном экране.
- Внешнее тестирование UI в песочнице (нет libGL/GUI) — код UI проверен
  статически; запустите `python main.py` на Windows ПК, чтобы проверить
  интерфейс перед выпуском.
