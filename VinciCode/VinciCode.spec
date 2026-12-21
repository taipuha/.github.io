# -*- mode: python ; coding: utf-8 -*-
"""PyInstaller spec for VinciCode — single-file, windowed, no install.

Build (on Windows, inside the project folder):
    pyinstaller VinciCode.spec --noconfirm

Output: dist/VinciCode.exe  (portable single exe, icon embedded)
"""
from PyInstaller.utils.hooks import collect_all

block_cipher = None

datas = []
binaries = []
hiddenimports = []

# PySide6 needs a full collect to find platform plugins, DLLs and fonts.
_datas, _binaries, _hidden = collect_all("PySide6")
datas += _datas
binaries += _binaries
hiddenimports += _hidden

# Project assets + the seed rules bundle with the exe.
datas += [("assets", "assets"), ("data/rules.json", "data")]

hiddenimports += [
    "src", "src.ui", "src.config", "src.db", "src.parser", "src.search",
    "src.ai", "src.util", "src.hotkey", "src.ui.main_window",
    "src.ui.splash", "src.ui.theme", "src.ui.vitruvian", "src.ui.widgets",
]

a = Analysis(
    ["main.py"],
    pathex=[],
    binaries=binaries,
    datas=datas,
    hiddenimports=hiddenimports,
    hookspath=[],
    hooksconfig={},
    runtime_hooks=[],
    excludes=["matplotlib", "scipy", "pandas", "IPython", "jupyter"],
    noarchive=False,
    cipher=block_cipher,
)

pyz = PYZ(a.pure, a.zipped_data, cipher=block_cipher)

# Single-file, windowed (no console), embedded icon.
exe = EXE(
    pyz,
    a.scripts,
    [],
    exclude_binaries=True,
    name="VinciCode",
    debug=False,
    strip=False,
    upx=False,
    console=False,
    disable_windowed_traceback=False,
    icon="assets/icon.ico",
)
