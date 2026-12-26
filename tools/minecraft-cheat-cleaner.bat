@echo off
chcp 65001 >nul
title Minecraft Cheat Cleaner
setlocal

set "Q=%USERPROFILE%\Desktop\minecraft_quarantine"

echo ==============================================
echo    Minecraft Cheat Cleaner
echo ==============================================
echo.
echo Скрипт ПЕРЕНОСИТ найденные моды и клиенты в папку:
echo   %Q%
echo Миры (saves) и настройки НЕ трогаются. Удалить карантин можно позже вручную.
echo.
set "GO="
set /p "GO=Продолжить? (y/n): "
if /i not "%GO%"=="y" goto end

if not exist "%Q%" mkdir "%Q%"

echo.
echo [1/4] Перенос модов, версий и клиентов в карантин...
call :quar "%APPDATA%\.minecraft\mods" mods
call :quar "%APPDATA%\.minecraft\versions" versions
call :quar "%USERPROFILE%\.lunarclient" lunarclient
call :quar "%APPDATA%\.feather" feather

echo.
echo [2/4] Поиск подозрительных файлов в Загрузках и на рабочем столе...
echo (Ничего не удаляется, просто список. Проверьте его сами.)
dir /s /b "%USERPROFILE%\Downloads\*cheat*" "%USERPROFILE%\Downloads\*hack*" "%USERPROFILE%\Downloads\*inject*" "%USERPROFILE%\Downloads\*crack*" 2>nul
dir /s /b "%USERPROFILE%\Desktop\*cheat*" "%USERPROFILE%\Desktop\*hack*" "%USERPROFILE%\Desktop\*inject*" "%USERPROFILE%\Desktop\*crack*" 2>nul

echo.
echo [3/4] Программы, которые запускаются вместе с Windows (только просмотр)...
reg query "HKCU\Software\Microsoft\Windows\CurrentVersion\Run"
reg query "HKLM\Software\Microsoft\Windows\CurrentVersion\Run"

echo.
echo [4/4] Быстрая проверка Защитником Windows...
if exist "%ProgramFiles%\Windows Defender\MpCmdRun.exe" (
  "%ProgramFiles%\Windows Defender\MpCmdRun.exe" -Scan -ScanType 1
) else (
  echo Защитник не найден. Запустите проверку вручную.
)

echo.
echo ==============================================
echo Готово. Что делать дальше:
echo  1. Удалите папку %Q% полностью, когда убедитесь, что всё нужное не потеряно.
echo  2. Смените пароли от аккаунта Microsoft и Minecraft и включите 2FA.
echo  3. Если из списка автозапуска [3/4] есть незнакомые программы, удалите их.
echo  4. Не запускайте читы с сайтов и каналов, которые просят отключить антивирус.
echo ==============================================
goto end

:quar
if not exist "%~1" goto :eof
echo  Найдено: %~1
move "%~1" "%Q%\%~2_%RANDOM%" >nul 2>&1
if errorlevel 1 (echo  Не удалось перенести, возможно, файлы заняты. Закройте Minecraft и лаунчер.) else (echo  Перенесено.)
goto :eof

:end
echo.
pause
endlocal
exit /b
