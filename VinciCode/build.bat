@echo off
REM VinciCode — build the portable Windows .exe (single file, no install)
REM Usage: build.bat   (from the VinciCode folder)

set PYTHON_EXE=python

echo [VinciCode] Installing build dependencies…
%PYTHON_EXE% -m pip install --upgrade pip
%PYTHON_EXE% -m pip install PySide6 pyinstaller pillow numpy requests

echo.
echo [VinciCode] Building .exe …
%PYTHON_EXE% -m PyInstaller VinciCode.spec --noconfirm --clean

echo.
echo [VinciCode] Done. Single-file exe:  dist\VinciCode.exe
pause
