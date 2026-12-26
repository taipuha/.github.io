@echo off
chcp 65001 >nul
title GMod FPS Optimizer
setlocal

set "OUT=%USERPROFILE%\Desktop\pc_info.txt"
set "ADMIN=нет"
net session >nul 2>&1
if not errorlevel 1 set "ADMIN=да"

:menu
cls
echo ==============================================
echo    GMod FPS Optimizer
echo ==============================================
echo  Права администратора: %ADMIN%
if "%ADMIN%"=="нет" echo  Совет: для полной оптимизации запустите от имени администратора.
echo.
echo  [1] Собрать информацию о ПК (файл откроется в блокноте)
echo  [2] Оптимизировать Windows для игр
echo  [3] Очистить временные файлы
echo  [4] Оптимизировать Garry's Mod (кэш + параметры запуска)
echo  [5] Всё сразу: 1, 2, 3, 4
echo  [0] Выход
echo.
set "CH="
set /p "CH=Выберите пункт и нажмите Enter: "
if "%CH%"=="1" goto m1
if "%CH%"=="2" goto m2
if "%CH%"=="3" goto m3
if "%CH%"=="4" goto m4
if "%CH%"=="5" goto m5
if "%CH%"=="0" goto end
goto menu

:m1
call :info
pause
goto menu

:m2
call :optimize
pause
goto menu

:m3
call :clean
pause
goto menu

:m4
call :gmod
pause
goto menu

:m5
call :info
call :optimize
call :clean
call :gmod
echo.
echo Готово! Перезагрузите ПК для полного применения настроек.
pause
goto menu

:end
endlocal
exit /b

:: ---------------------------------------------------------------
:: 1. Информация о системе
:: ---------------------------------------------------------------
:info
echo Сбор информации о системе...
powershell -NoProfile -ExecutionPolicy Bypass -Command "$os=Get-CimInstance Win32_OperatingSystem; $cs=Get-CimInstance Win32_ComputerSystem; $cpu=Get-CimInstance Win32_Processor; $gpus=Get-CimInstance Win32_VideoController; $ram=[math]::Round($cs.TotalPhysicalMemory/1GB,1); $lines=@(); $lines+='=== SYSTEM ==='; $lines+='OS: '+$os.Caption+' (build '+$os.BuildNumber+')'; $lines+='PC model: '+$cs.Manufacturer+' '+$cs.Model; $lines+='=== CPU ==='; foreach($c in $cpu){$lines+=$c.Name.Trim()+' | cores: '+$c.NumberOfCores+' | threads: '+$c.NumberOfLogicalProcessors+' | max MHz: '+$c.MaxClockSpeed}; $lines+='=== RAM ==='; $lines+='Total: '+$ram+' GB'; foreach($m in (Get-CimInstance Win32_PhysicalMemory)){$lines+='Stick: '+[math]::Round($m.Capacity/1GB,1)+' GB, '+$m.Speed+' MHz'}; $lines+='=== GPU ==='; foreach($g in $gpus){$lines+=$g.Name+' | driver: '+$g.DriverVersion+' | driver date: '+$g.DriverDate+' | resolution: '+$g.CurrentHorizontalResolution+'x'+$g.CurrentVerticalResolution+' | Hz: '+$g.CurrentRefreshRate}; $lines+='=== DISKS ==='; foreach($d in (Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3')){$lines+=$d.DeviceID+' total '+[math]::Round($d.Size/1GB,0)+' GB, free '+[math]::Round($d.FreeSpace/1GB,0)+' GB'}; try{ foreach($p in (Get-PhysicalDisk)){$lines+='Physical disk: '+$p.FriendlyName+' | type: '+$p.MediaType} }catch{}; $lines | Out-File -FilePath '%OUT%' -Encoding utf8"
echo === POWER PLAN === >> "%OUT%"
powercfg /getactivescheme >> "%OUT%" 2>nul
echo === STEAM / GMOD === >> "%OUT%"
for /f "tokens=2*" %%A in ('reg query "HKCU\Software\Valve\Steam" /v SteamPath 2^>nul') do echo Steam: %%B>> "%OUT%"
if exist "%OUT%" start "" notepad "%OUT%"
echo.
echo Файл сохранён: %OUT%
echo Скопируйте его содержимое и отправьте мне.
goto :eof

:: ---------------------------------------------------------------
:: 2. Оптимизация Windows
:: ---------------------------------------------------------------
:optimize
echo Настройка электропитания (высокая производительность)...
powercfg /setactive 8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c >nul 2>&1
if errorlevel 1 echo  Схема недоступна. На ноутбуке включите "Максимальная производительность" вручную.
echo Отключение записи Game DVR / Xbox Game Bar...
reg add "HKCU\System\GameConfigStore" /v GameDVR_Enabled /t REG_DWORD /d 0 /f >nul 2>&1
reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\GameDVR" /v AppCaptureEnabled /t REG_DWORD /d 0 /f >nul 2>&1
reg add "HKCU\Software\Microsoft\GameBar" /v AutoGameModeEnabled /t REG_DWORD /d 1 /f >nul 2>&1
echo Визуальные эффекты: режим наилучшего быстродействия...
reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects" /v VisualFXSetting /t REG_DWORD /d 2 /f >nul 2>&1
if "%ADMIN%"=="нет" goto noadmin
echo Системные приоритеты для игр...
reg add "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile" /v NetworkThrottlingIndex /t REG_DWORD /d 4294967295 /f >nul 2>&1
reg add "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile" /v SystemResponsiveness /t REG_DWORD /d 0 /f >nul 2>&1
reg add "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games" /v "GPU Priority" /t REG_DWORD /d 8 /f >nul 2>&1
reg add "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games" /v Priority /t REG_DWORD /d 6 /f >nul 2>&1
reg add "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games" /v "Scheduling Category" /t REG_SZ /d High /f >nul 2>&1
reg add "HKLM\SYSTEM\CurrentControlSet\Control\PriorityControl" /v Win32PrioritySeparation /t REG_DWORD /d 38 /f >nul 2>&1
reg add "HKLM\SYSTEM\CurrentControlSet\Control\GraphicsDrivers" /v HwSchMode /t REG_DWORD /d 2 /f >nul 2>&1
echo Готово.
goto :eof

:noadmin
echo  Пропущено (нужны права администратора): системные твики.
goto :eof

:: ---------------------------------------------------------------
:: 3. Очистка временных файлов
:: ---------------------------------------------------------------
:clean
echo Очистка временных файлов...
del /q /f /s "%TEMP%\*" >nul 2>&1
del /q /f /s "%LOCALAPPDATA%\NVIDIA\DXCache\*" >nul 2>&1
del /q /f /s "%LOCALAPPDATA%\NVIDIA\GLCache\*" >nul 2>&1
del /q /f /s "%LOCALAPPDATA%\D3DSCache\*" >nul 2>&1
if "%ADMIN%"=="да" del /q /f /s "%WINDIR%\Temp\*" >nul 2>&1
echo Готово.
goto :eof

:: ---------------------------------------------------------------
:: 4. Garry's Mod: кэш и параметры запуска
:: ---------------------------------------------------------------
:gmod
echo Поиск Garry's Mod...
set "GMOD="
for /f "tokens=2*" %%A in ('reg query "HKCU\Software\Valve\Steam" /v SteamPath 2^>nul') do set "STEAM=%%B"
if defined STEAM set "GMOD=%STEAM%\steamapps\common\GarrysMod"
if exist "%GMOD%\garrysmod\" goto gfound
echo Автоматически не найден.
set "GMOD="
set /p "GMOD=Вставьте путь к папке GarrysMod (Enter - пропустить): "
if not defined GMOD goto gskip
if not exist "%GMOD%\garrysmod\" echo Неверный путь. & goto gskip

:gfound
echo Найдено: %GMOD%
echo Очистка кэша GMod (загруженное заново скачается при входе на сервер)...
del /q /f /s "%GMOD%\garrysmod\cache\*" >nul 2>&1
del /q /f /s "%GMOD%\garrysmod\download\*" >nul 2>&1

:gskip
set "LO=-novid -nojoy -high -nosplash -malloc=system +gmod_mcore_test 1 +mat_queue_mode 2"
>"%USERPROFILE%\Desktop\gmod_launch_options.txt" echo %LO%
echo %LO%| clip
echo.
echo Параметры запуска GMod (уже в буфере обмена и на рабочем столе):
echo   %LO%
echo.
echo Вставьте их: Steam - Библиотека - ПКМ по Garry's Mod - Свойства - Общие - Параметры запуска.
echo Если игра вылетает, уберите +mat_queue_mode 2.
goto :eof
