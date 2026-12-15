#!/bin/sh
# VinciCode — portable single-file .exe (run on Windows).
# For the .exe itself you must build on Windows with build.bat
# (PyInstaller does not produce Windows binaries from Linux).
# This script is for a Linux/macOS smoke-run of the source.
set -e

VENV=.venv/bin/activate
if [ -d .venv ]; then
    . "$VENV"
fi

echo "[VinciCode] Running from source (Ctrl+Shift+L focuses the window)…"
python main.py
