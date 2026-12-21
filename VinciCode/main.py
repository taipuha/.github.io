# -*- coding: utf-8 -*-
"""VinciCode — Windows .exe mini AI assistant for «Обычный ДаркРП» rules.

«Пропорция — это ключ.»

Runs, shows an animated Vitruvian loading splash, loads the local rules DB
(falling back to the bundled seed), and tries a live refresh from the Google
Doc in the background. Ctrl+Shift+L raises the window from anywhere.
"""
from __future__ import annotations

import sys
from pathlib import Path

from PySide6.QtCore import QTimer, Qt, Signal
from PySide6.QtGui import QIcon, QFontDatabase
from PySide6.QtWidgets import QApplication

from src import config
from src.db import RulesDB
from src.ui.main_window import MainWindow
from src.ui.splash import VinciSplash
from src import hotkey

APP_ICON = Path(__file__).resolve().parent / "assets" / "icon.ico"


def _ensure_font():
    """Best-effort bundled-font load; the system stack is the fallback."""
    fonts = Path(__file__).resolve().parent / "assets" / "fonts"
    try:
        if fonts.exists():
            for f in fonts.glob("*.ttf"):
                QFontDatabase.addApplicationFont(str(f))
    except Exception:
        pass


class VinciCode(QApplication):
    hotkey_triggered = Signal()

    def __init__(self):
        super().__init__(sys.argv)
        self.setApplicationName(config.APP_NAME)
        self.setApplicationDisplayName(config.APP_NAME)
        self.setOrganizationName("VinciCode")
        self.setOrganizationDomain("vinci.code")
        self.setApplicationVersion(config.APP_VERSION)
        self.setWindowIcon(QIcon(str(APP_ICON)))
        _ensure_font()

        # Android: the APK is read-only, so data lives in the app's private
        # storage (AppDataLocation). Desktop just uses the bundle default.
        from src import config as _cfg
        if _cfg.IS_ANDROID:
            from PySide6.QtCore import QStandardPaths
            _data_dir = QStandardPaths.writableLocation(
                QStandardPaths.StandardLocation.AppDataLocation
            )
            if _data_dir:
                _cfg.set_runtime_data_dir(_data_dir)

        self.db = RulesDB()
        # Try a live refresh in the background (falls back to the seed).
        self._refresh_in_progress = False

        # Splash
        self.splash = VinciSplash()
        self.splash.setWindowIcon(QIcon(str(APP_ICON)))
        self.splash.show()
        self.splash.finished.connect(self._on_splash_done)

        self.main_window = None
        # Global hotkey — the worker thread only emits a signal, which is
        # safely queued into the GUI thread for execution.
        self.hotkey_triggered.connect(self._raise_window)
        hotkey.register_global_hotkey(
            config.HOTKEY_MODIFIERS, config.HOTKEY_VK,
            lambda: self.hotkey_triggered.emit())

    def _on_splash_done(self):
        self.splash.close()
        self.main_window = MainWindow(self.db)
        self.main_window.show()
        self.main_window.raise_window()
        # Background live refresh (does not block the UI).
        if not self._refresh_in_progress:
            self._refresh_in_progress = True
            QTimer.singleShot(600, self._background_refresh)

    def _background_refresh(self):
        try:
            from src.ui.main_window import RefreshWorker
            self._worker = RefreshWorker()
            self._worker.done.connect(self._on_bg_refresh_done)
            self._worker.error.connect(self._on_bg_refresh_error)
            self._worker.start()
        except Exception:
            self._refresh_in_progress = False

    def _on_bg_refresh_done(self, data):
        self.db.update_from_data(data, source="live")
        self._refresh_in_progress = False
        if self.main_window is not None:
            self.main_window._populate_sections()
            self.main_window._update_status()

    def _on_bg_refresh_error(self, err):
        self._refresh_in_progress = False
        # Transparent fallback: the seeded local DB is already loaded.

    def _raise_window(self):
        if self.main_window is not None:
            self.main_window.raise_window()

    def quit(self):
        try:
            self.db.close()
        except Exception:
            pass
        super().quit()


def main():
    app = VinciCode()
    sys.exit(app.exec())


if __name__ == "__main__":
    main()
