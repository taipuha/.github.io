@echo off
rem Nordgrad RP: установка на сервер Garry's Mod (Windows)
rem
rem Использование:
rem   install_server.bat C:\path\to\garrysmod
rem
rem Что делает:
rem   1. Копирует аддоны darkrpmodification и nordgrad_content в <garrysmod>\addons\
rem   2. Синхронизирует текстуры из map\materials\ в аддон nordgrad_content
rem      (источник правды - map\materials, генерируется tools\mapgen\build.py)
rem   3. Копирует карту rp_nordgrad_summer.bsp в <garrysmod>\maps\
rem
rem Необязательно: если рядом лежит свежескомпилированная карта без физики
rem (map\rp_nordgrad_summer_lit.bsp), второй аргумент repatch добавит к ней физику
rem утилитой tools\physcollide.py (нужен python из PATH) и установит результат:
rem   install_server.bat C:\path\to\garrysmod repatch
setlocal EnableDelayedExpansion

set "ROOT=%~dp0"
set "DEST=%~1"

if "%DEST%"=="" (
    echo Укажите папку garrysmod сервера, например:
    echo   install_server.bat C:\srcds\garrysmod
    exit /b 1
)

if not exist "%DEST%\addons" (
    echo Ошибка: папка '%DEST%' не найдена или это не папка garrysmod.
    exit /b 1
)

echo ==^> Аддон darkrpmodification
if exist "%DEST%\addons\darkrpmodification" rmdir /s /q "%DEST%\addons\darkrpmodification"
xcopy /e /i /q "%ROOT%garrysmod\addons\darkrpmodification" "%DEST%\addons\darkrpmodification" >nul
if errorlevel 1 goto :fail

echo ==^> Аддон nordgrad_content ^(текстуры карты^)
if exist "%DEST%\addons\nordgrad_content" rmdir /s /q "%DEST%\addons\nordgrad_content"
xcopy /e /i /q "%ROOT%garrysmod\addons\nordgrad_content" "%DEST%\addons\nordgrad_content" >nul
if errorlevel 1 goto :fail

echo ==^> Синхронизация текстур из map\materials
if exist "%DEST%\addons\nordgrad_content\materials\nordgrad" rmdir /s /q "%DEST%\addons\nordgrad_content\materials\nordgrad"
if exist "%DEST%\addons\nordgrad_content\materials\skybox" rmdir /s /q "%DEST%\addons\nordgrad_content\materials\skybox"
xcopy /e /i /q "%ROOT%map\materials\nordgrad" "%DEST%\addons\nordgrad_content\materials\nordgrad" >nul
if errorlevel 1 goto :fail
xcopy /e /i /q "%ROOT%map\materials\skybox" "%DEST%\addons\nordgrad_content\materials\skybox" >nul
if errorlevel 1 goto :fail

set "BSP_SRC=%ROOT%map\rp_nordgrad_summer.bsp"

if /i "%~2"=="repatch" if exist "%ROOT%map\rp_nordgrad_summer_lit.bsp" (
    echo ==^> Пересборка физики для свежескомпилированной карты
    where python >nul 2>&1
    if errorlevel 1 (
        echo Ошибка: нужен python в PATH для tools\physcollide.py
        exit /b 1
    )
    python "%ROOT%tools\physcollide.py" "%ROOT%map\rp_nordgrad_summer_lit.bsp" -m "%ROOT%map\materials" -o "%ROOT%map\rp_nordgrad_summer.bsp"
    if errorlevel 1 goto :fail
)

echo ==^> Карта rp_nordgrad_summer.bsp
copy /y "%BSP_SRC%" "%DEST%\maps\rp_nordgrad_summer.bsp" >nul
if errorlevel 1 goto :fail

echo.
echo Готово. Запуск сервера, например:
echo   srcds.exe -game garrysmod +map rp_nordgrad_summer +gamemode darkrp +hostport 27015
echo Не забудьте: контент CS:S для оружия DarkRP и строку  gmod_language "ru"  в server.cfg
exit /b 0

:fail
echo Ошибка установки ^(код %errorlevel%^).
exit /b 1
