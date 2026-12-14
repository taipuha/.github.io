@echo off
chcp 65001 >nul
rem ===========================================================================
rem  gmod-test.cmd -- авто-тестер Garry's Mod: сам находит игру, сам заходит
rem  в локальную одиночную игру (gm_construct), замеряет FPS, собирает
rem  характеристику и даёт скопировать её в буфер обмена.
rem
rem  Права администратора НЕ нужны. Реестр НЕ изменяется (только чтение пути
rem  Steam). Аддоны НЕ удаляются. Временный lua-скрипт убирается после теста.
rem ===========================================================================
set "HERE=%~dp0"
if not exist "%HERE%tools\gmod-test.ps1" (
  echo Не найден "%HERE%tools\gmod-test.ps1" рядом с этим файлом.
  pause
  exit /b 1
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%HERE%tools\gmod-test.ps1"
if errorlevel 1 pause
exit /b 0
