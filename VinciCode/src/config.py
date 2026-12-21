# -*- coding: utf-8 -*-
"""VinciCode — configuration, constants and shared paths.

"Пропорция — это ключ."  Engineering-minimalist DarkRP rules assistant.
"""
from __future__ import annotations

import sys
from pathlib import Path

# ---------------------------------------------------------------------------
# Paths
# ---------------------------------------------------------------------------
APP_DIR = Path(__file__).resolve().parent.parent          # .../VinciCode
SRC_DIR = APP_DIR / "src"

IS_ANDROID = sys.platform.startswith("android")
IS_FROZEN = getattr(sys, "frozen", False)

if IS_FROZEN:
    # Single-file .exe: keep user data (history, bookmarks, settings) next to
    # the executable so it persists between launches. Assets + seed rules are
    # read from the temporary bundle inside the APK/exe.
    BASE_DIR = Path(sys.executable).resolve().parent
    BUNDLED_DIR = Path(sys._MEIPASS) if hasattr(sys, "_MEIPASS") else APP_DIR
elif IS_ANDROID:
    # APK: the bundle is read-only; the writable data dir is chosen at runtime
    # by main.py via QStandardPaths (needs an existing QApplication).
    BASE_DIR = APP_DIR
    BUNDLED_DIR = APP_DIR
else:
    BASE_DIR = APP_DIR
    BUNDLED_DIR = APP_DIR

DATA_DIR = BASE_DIR / "data"
ASSETS_DIR = BUNDLED_DIR / "assets"
SEED_JSON = BUNDLED_DIR / "data" / "rules.json"

# The default dirs may be read-only on some platforms (Android APK) — the
# runtime (main.py) overrides DATA_DIR before use, so never hard-fail here.
for _d in (ASSETS_DIR, DATA_DIR):
    try:
        _d.mkdir(parents=True, exist_ok=True)
    except Exception:
        pass

DB_PATH = DATA_DIR / "rules.db"
RULES_JSON = DATA_DIR / "rules.json"


def set_runtime_data_dir(path):
    """Point DATA_DIR / DB_PATH / RULES_JSON at *path*.

    Used at runtime on Android (and any platform where the default location is
    read-only), where the app's private storage is only known after a
    QApplication exists.
    """
    global DATA_DIR, DB_PATH, RULES_JSON
    DATA_DIR = Path(path)
    DATA_DIR.mkdir(parents=True, exist_ok=True)
    DB_PATH = DATA_DIR / "rules.db"
    RULES_JSON = DATA_DIR / "rules.json"
    # The writable rules.json cache is seeded from the bundled seed when absent.
    if not RULES_JSON.exists() and SEED_JSON.exists():
        try:
            import shutil
            RULES_JSON.write_text(SEED_JSON.read_text(encoding="utf-8"), encoding="utf-8")
        except Exception:
            pass

# ---------------------------------------------------------------------------
# Google Docs source
# ---------------------------------------------------------------------------
DOC_ID = "1Pprw_SwJ4EwnG6Jp6ya-QnY5HMxdFnbCZYmTV128rz8"
DOC_URL = f"https://docs.google.com/document/d/{DOC_ID}/edit?usp=drivesdk"
DOC_EXPORT_TXT = f"https://docs.google.com/document/d/{DOC_ID}/export?format=txt"
DOC_EXPORT_HTML = f"https://docs.google.com/document/d/{DOC_ID}/export?format=html"

# Default User-Agent so Google Docs export responds cleanly.
USER_AGENT = (
    "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 "
    "(KHTML, like Gecko) Chrome/124.0 Safari/537.36"
)

# ---------------------------------------------------------------------------
# Golden ratio — the spine of the whole layout
# ---------------------------------------------------------------------------
PHI = 1.618033988749895
PHI_INV = 1.0 / PHI


def golden(n: float, step: int = 1) -> float:
    """Return n / phi**step — used to derive harmonious sub-dimensions."""
    return n / (PHI ** step)


# ---------------------------------------------------------------------------
# Palette — graphite + gold + white
# ---------------------------------------------------------------------------
class Palette:
    GRAPHITE = "#1A1A1E"      # primary dark background
    GRAPHITE_2 = "#232329"    # raised surface
    GRAPHITE_3 = "#2E2E36"    # card / input surface
    GRAPHITE_LINE = "#3A3A44" # hairline borders
    GOLD = "#C9A227"          # primary accent
    GOLD_SOFT = "#E3C766"     # hover / glow
    GOLD_DIM = "#8A6F1C"      # dimmed gold
    WHITE = "#FFFFFF"
    TEXT = "#EDEDF2"          # primary text on dark
    TEXT_DIM = "#9A9AA6"      # secondary text
    DANGER = "#C0473B"        # punishment emphasis
    OK = "#5BAE8E"


# Light theme mirror
class LightPalette:
    BG = "#FAFAFA"
    SURFACE = "#FFFFFF"
    SURFACE_2 = "#F1F1F4"
    LINE = "#E2E2E8"
    GOLD = "#B8901A"
    GOLD_SOFT = "#D8B23C"
    GOLD_DIM = "#8A6F1C"
    TEXT = "#1A1A1E"
    TEXT_DIM = "#5C5C66"
    DANGER = "#B23A2E"
    OK = "#3E8E6E"


# ---------------------------------------------------------------------------
# Typography
# ---------------------------------------------------------------------------
FONT_STACK = "Inter, Manrope, 'Segoe UI', Roboto, 'Helvetica Neue', Arial, sans-serif"
FONT_MONO = "'JetBrains Mono', 'SF Mono', Consolas, 'Liberation Mono', monospace"

APP_NAME = "VinciCode"
APP_SUBTITLE = "Пропорция — это ключ"
APP_VERSION = "1.0.0"

# Window geometry derived from the golden ratio.
WINDOW_W = 1100
WINDOW_H = int(WINDOW_W * PHI_INV * 1.0 + 120)   # ~798 -> harmonious
SIDEBAR_W = int(WINDOW_W * PHI_INV * PHI_INV)    # ~420 golden sidebar

# Global hotkey: Ctrl+Shift+L
HOTKEY_MODIFIERS = 0x0002 | 0x0004   # MOD_CONTROL | MOD_SHIFT
HOTKEY_VK = 0x4C                     # 'L'
