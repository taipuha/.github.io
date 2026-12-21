# -*- coding: utf-8 -*-
"""Global hotkey Ctrl+Shift+L -> raise / focus the assistant window.

Uses the Windows API (RegisterHotKey) so the shortcut works even when the app is
not focused. On non-Windows platforms this is a safe no-op and the app falls
back to an in-app QShortcut.
"""
from __future__ import annotations

import sys
import threading

WM_HOTKEY = 0x0312


def register_global_hotkey(modifiers: int, vk: int, callback):
    """Register a system-wide hotkey. callback() is invoked on press."""
    if sys.platform != "win32":
        return False

    import ctypes
    import ctypes.wintypes

    user32 = ctypes.windll.user32
    if not user32.RegisterHotKey(None, 1, modifiers, vk):
        return False

    def loop():
        try:
            msg = ctypes.wintypes.MSG()
            while user32.GetMessageW(ctypes.byref(msg), None, 0, 0) != 0:
                if msg.message == WM_HOTKEY:
                    try:
                        callback()
                    except Exception:
                        pass
                user32.TranslateMessage(ctypes.byref(msg))
                user32.DispatchMessageW(ctypes.byref(msg))
        except Exception:
            pass

    t = threading.Thread(target=loop, daemon=True)
    t.start()
    return True
