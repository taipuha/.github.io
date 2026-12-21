# VinciCode

> **«Пропорция — это ключ.»**
> Настольный Windows .exe — мини-ИИ-ассистент по правилам сервера
> «Обычный ДаркРП».

Leonardo-style engineering minimalism: precision, a golden-ratio layout,
Vitruvian geometry, thin gold lines on graphite. No textures, no noise —
modern premium, not old-fashioned.

![VinciCode](assets/avatar.png)

---

## Features

- **Auto-import rules** from the Google Doc
  ([link](https://docs.google.com/document/d/1Pprw_SwJ4EwnG6Jp6ya-QnY5HMxdFnbCZYmTV128rz8/edit?usp=drivesdk))
  into a local SQLite database + `rules.json` cache — all sections **[0]–[15]**.
  Every rule stores: number, name, punishment, full description.
- **Re-parse on demand** — the «⟳ Обновить правила» button re-fetches and
  re-parses the document in the background; falls back to the local copy when
  there is no network.
- **Mini-AI search**
  - offline lexical ranker (token overlap + phrase boost + Russian/English
    synonym expansion + fuzzy tolerance) covering the whole corpus;
  - optional semantic layer with `sentence-transformers` (blended in when the
    package + model are available);
  - optional natural-language answer generation via a **local Ollama** runtime.
- **Result card** — rule number `[N.N]`, name, punishment (ban days / warn /
  kick …). Description is hidden under a ▶ arrow and expands with a smooth
  260 ms animation (▶ → ▼).
- **History**, **bookmarks**, **copy**, **dark/light theme** (graphite + gold /
  white + graphite + gold), **Animated Vitruvian splash** on startup.
- **Global hotkey** `Ctrl+Shift+L` — raises / focuses the window from anywhere
  (system-wide on Windows).

## Visual

- **Palette:** graphite `#1A1A1E` + gold `#C9A227` + white `#FFFFFF`
  (light theme: white `#FAFAFA` + graphite + gold `#B8901A`).
- **Geometry:** Vitruvian circle + square + golden spiral as a faint watermark
  behind the results; compass in the corner; hairline gold frame around the
  window; avatar in a circular seal inside the sidebar.
- **Icon / avatar:** geometric Leonardo da Vinci profile in a circle and
  square (Vitruvian figure), thin gold lines on dark graphite, gears,
  golden-ratio accents — 512×512 source, exported to `.ico` (16–256 px).
- **Typography:** Inter / Manrope (geometric sans), `letter-spacing` kept
  wide for the engineering feel.

## Repository layout

```
VinciCode/
├── main.py                 # entry point (PySide6)
├── VinciCode.spec          # PyInstaller spec — single-file windowed exe
├── build.bat               # Windows build script (run on Windows)
├── run.sh                  # macOS/Linux smoke-run from source
├── assets/
│   ├── avatar.png          # 512×512 avatar (Leonardo in circle+square)
│   ├── icon.ico            # .ico 16–256 px
│   ├── icon_128.png        # small icons for in-app use
│   └── icon_256.png
├── data/
│   ├── rules.json          # bundled seed — all 16 sections / 110 items
│   └── rules.db            # local SQLite (created on first run)
├── src/
│   ├── config.py           # palette, geometry, paths, doc URLs
│   ├── util.py             # normalize/tokenize/synonyms/fuzzy
│   ├── parser.py           # Google Doc → structured rules (offline + live)
│   ├── db.py               # SQLite: sections, items, history, bookmarks, settings
│   ├── search.py           # offline ranker + optional semantic layer
│   ├── ai.py               # optional local Ollama answer generation
│   ├── hotkey.py           # Ctrl+Shift+L system hotkey (Windows API)
│   └── ui/
│       ├── theme.py       # graphite+gold stylesheet & light mirror
│       ├── vitruvian.py   # QPainter Vitruvian circle+square+spiral+compass
│       ├── splash.py      # animated gold-line splash
│       ├── widgets.py     # search bar, expandable rule card, lists
│       └── main_window.py # the assistant window
└── tools/build_seed.py     # builds the offline seed rules.json
```

## Build (Windows)

Requires Python 3.11+, `pip`, and the VinciCode folder to stay writable
(history/bookmarks/settings are written next to the `.exe`).

```bat
cd VinciCode
build.bat
```

Alternatively, step by step:

```bat
python -m pip install --upgrade pip
python -m pip install PySide6 pyinstaller pillow numpy requests
python -m PyInstaller VinciCode.spec --noconfirm
```

Result: `dist\VinciCode.exe` — a single portable exe with the embedded icon,
no install, no dependencies.

> **Why not built in this sandbox?**
> PyInstaller produces the Windows `.exe` only on Windows, and this sandbox
> runs Linux without a Windows host — so the source + spec + icons are
> shipped, and the one-command `build.bat` does the actual compile on a
> Windows machine.

## Android (APK)

VinciCode is source-compatible with Android (`pyside6-android-deploy` + Qt).
**No APK is compiled in this sandbox** (no JDK/Android SDK, and `dl.google.com`
is unreachable), but the project carries an Android-ready path:

- `src/config.py` — Android branch: app data lives in the app's private
  storage (`QStandardPaths` → AppDataLocation), resolved at runtime in `main.py`;
  the bundled seed is read from the read-only APK.
- `main.py` — overrides `DATA_DIR` before the first `RulesDB()` on Android.
- `src/ui/main_window.py` — phone-friendly minimum size on Android.
- `android/` — `README.md` (honest build guide), `build.sh`,
  `AndroidManifest.xml` (reference manifest).

**Как собрать APK** (на Windows / Linux машине с JDK 17+ и Android SDK):
`android/build.sh` — визуально проверьте `android/README.md`.

## Run from source (macOS / Linux / Windows)

```bash
python -m venv .venv
.venv/bin/activate          # Windows: .venv\Scripts\activate
pip install PySide6 pillow numpy requests
python main.py
```

## Optional: AI answers (Ollama)

1. Install [Ollama](https://ollama.com) and run it (`ollama serve`).
2. Pull a small model, e.g. `ollama pull llama3.1`.
3. In the app, enable «ИИ-ответ (Ollama)» in the sidebar.

The app stays fully functional without it — Ollama is purely opt-in.
Without a model, the yellow «ИИ формулирует ответ…» banner simply stays
hidden and the matched rule cards remain the source of truth.

## Optional: semantic search

```bash
pip install sentence-transformers
python -c "from sentence_transformers import SentenceTransformer; SentenceTransformer('sentence-transformers/all-MiniLM-L6-v2')"
```

The embedding layer is loaded lazily on first search. If the package or the
model is missing, the app degrades to the lexical ranker — no crash, no
placeholder mode.

## Notes / limitations

- Punishments are extracted heuristically from the doc's `[Наказание: …]`
  markers (see `src/parser.py`).
- The live refresh uses the public text-export URL; it needs network and a
  public doc. Offline: the bundled seed is used.
- The sandbox-side `.exe` cannot be produced in this Linux environment. The
  `.spec` + `build.bat` are provided so the compile happens on Windows.
