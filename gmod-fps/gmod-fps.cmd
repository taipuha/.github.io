@echo off
chcp 65001 >nul
rem Запуск приложения-переключателя профилей Garry's Mod.
rem Права администратора не нужны.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0gmod-fps.ps1"
if errorlevel 1 pause
