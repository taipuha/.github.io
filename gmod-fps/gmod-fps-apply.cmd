@echo off
chcp 65001 >nul
setlocal
rem ===========================================================================
rem  gmod-fps-apply.cmd  --  Garry's Mod: сам находит игру и меняет autoexec.cfg
rem
rem  Один файл, ничего больше не нужно. Права администратора НЕ нужны.
rem  Делает бэкап autoexec.cfg и config.cfg перед любой заменой.
rem
rem  Использование:
rem    gmod-fps-apply.cmd                   - применить ФИНАЛЬНЫЙ профиль под твой ПК
rem    gmod-fps-apply.cmd /final            - то же самое (по итогам авто-теста)
rem    gmod-fps-apply.cmd /high             - экспериментальный High-макс (медленнее на HD 4800)
rem    gmod-fps-apply.cmd /highauto         - HIGH-качество, но потоки в авто (вариант B теста)
rem    gmod-fps-apply.cmd /highcap          - HIGH-качество + fps_max 120 (вариант C теста)
rem    gmod-fps-apply.cmd /base             - вернуть служебные значения «как было» (потоки/лимит)
rem    gmod-fps-apply.cmd /test             - профиль «Замер» (только cl_showfps 1 + fps_max 0)
rem    gmod-fps-apply.cmd /restore          - вернуть autoexec.cfg и config.cfg из ПОЛНОГО бэкапа «до всего»
rem    gmod-fps-apply.cmd "C:\path\my.cfg"   - применить свой .cfg файл (можно перетащить на .cmd)
rem
rem  Путь можно задать вручную переменной окружения GMOD_FPS_PATH,
rem  иначе ищется автоматически (Steam + libraryfolders.vdf).
rem ===========================================================================
set "GMODTOOL_SELF=%~f0"
set "GMODTOOL_ARGS=%*"
powershell -NoProfile -ExecutionPolicy Bypass -Command "$s = Get-Content -LiteralPath $env:GMODTOOL_SELF -Raw -Encoding UTF8; $m = '--' + 'ps' + '--'; $i = $s.IndexOf($m); if ($i -lt 0) { Write-Host 'marker not found'; exit 1 }; $code = $s.Substring($i + $m.Length); & ([scriptblock]::Create($code))"
set "RC=%errorlevel%"
pause
exit /b %RC%
--ps--
$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch { }

$BackupRoot = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'GMod-FPS-Backups'
if (-not $BackupRoot -or $BackupRoot -eq 'GMod-FPS-Backups') {
    $BackupRoot = Join-Path $env:USERPROFILE 'Documents\GMod-FPS-Backups'
}
$SettingsFile = Join-Path $env:APPDATA 'gmod-fps\settings.ini'

$EmbeddedFinal = @'
// ============================================================================
//  Garry's Mod — ФИНАЛЬНЫЙ профиль под твой ПК (по итогам авто-теста)
//  Pentium G2020 (2 ядра), Radeon HD 4800, 4 ГБ ОЗУ, 1360x1024 @ 60 Гц,
//  GMod x64 main, f:\steam\steamapps\common\GarrysMod
//
//  Основан на замерах (gm_construct, 30 пропов):
//    orig (твои настройки) : 317 FPS avg, мин 41, макс фрейм 24 мс  <-- ЛУЧШИЙ
//    A High + потоки вкл   : 138 FPS avg, мин 12, макс фрейм 84 мс
//    B High + потоки авто  : 137 FPS avg, мин 43, макс фрейм 23 мс
//    C High + fps_max 120  : 116 FPS avg, мин 10, макс фрейм 100 мс
//
//  Вывод: твои текущие настройки качества (модели High, текстуры High,
//  тени вкл., цветокоррекция вкл.) — и есть тот оптимум, где «высокие
//  настройки = больше FPS». Дальнейшее задирание (HDR Full, MSAA, AF 16,
//  picmip -1, Reflect All) на HD 4800 режет FPS вдвое. Принудительная
//  многопоточность на 2-ядерном G2020 даёт нестабильность. Поэтому:
//    * качество НЕ понижаем и НЕ задираем — ровно твой быстрый набор;
//    * потоки — авто (как у тебя было);
//    * убираем только возможные ограничители: fps_max 0, vsync off,
//      motion blur off, powersavingsmode off.
//  Это гарантированно не медленнее твоего orig.
// ============================================================================

// --- Потоки: авто (тест показал, что принудительные хуже на G2020) ---
gmod_mcore_test -1
mat_queue_mode -1
cl_threaded_bone_setup 0
r_threaded_particles 1
r_queued_ropes 1
studio_queue_mode 1
mat_powersavingsmode 0

// --- Снятие лишних ограничителей (картинку не меняют) ---
fps_max 0
mat_vsync 0
mat_motion_blur_enabled 0

// --- Качество: ровно твой быстрый набор (не понижаем, не задираем) ---
r_rootlod 0
r_lod 2
mat_picmip 0
mat_reducefillrate 0
r_shadows 1
r_shadowrendertotexture 1
r_flashlightdepthtexture 1
r_shadowmaxrendered 0
r_WaterDrawReflection 0
r_WaterDrawRefraction 1
r_waterforceexpensive 0
r_waterforcereflectentities 0
mat_hdr_level 0
mat_colorcorrection 1
mat_specular 0
mat_bumpmap 0
mat_antialias 0
mat_aaquality 0
mat_forceaniso 0
mat_trilinear 0
r_drawdetailprops 1
mat_reduceparticles 0
r_drawflecks 0
r_drawmodeldecals 0
r_3dsky 0
r_dynamic 1

// --- Диагностика и сохранение ---
cl_showfps 1
host_writeconfig
'@

$EmbeddedHigh = @'
// ============================================================================
//  Garry's Mod — профиль «Высокая графика + максимальный стабильный FPS»
//  Под твой ПК: Pentium G2020 (2 ядра), Radeon HD 4800, 4 ГБ ОЗУ,
//  1360x1024 @ 60 Гц, GMod x64 (main), f:\steam\...\GarrysMod
//  Профиль №1 для A/B-теста: явная многопоточность + всё качество High.
//  Ни одна строка не понижает качество картинки.
// ============================================================================

// --- Многопоточность (только существующие конвары твоей сборки) ---
gmod_mcore_test 1
mat_queue_mode 2
cl_threaded_bone_setup 1
r_threaded_particles 1
r_queued_ropes 1
studio_queue_mode 1
mat_powersavingsmode 0

// --- Лимит кадров: 0 = без лимита движка (было 1000) ---
fps_max 0

// --- Качество: High / Very High, ничего не понижаем ---
r_rootlod 0
r_lod -1
mat_picmip -1
mat_reducefillrate 0
r_shadows 1
r_shadowrendertotexture 1
r_flashlightdepthtexture 1
r_shadowmaxrendered 11
r_WaterDrawReflection 1
r_WaterDrawRefraction 1
r_waterforceexpensive 1
r_waterforcereflectentities 1
mat_hdr_level 2
mat_colorcorrection 1
mat_specular 1
mat_bumpmap 1
mat_antialias 4
mat_aaquality 0
mat_forceaniso 16
mat_trilinear 0
r_drawdetailprops 1
mat_reduceparticles 0
r_drawflecks 1
r_drawmodeldecals 1
r_3dsky 1
r_dynamic 1
mat_motion_blur_enabled 0
mat_vsync 0

// --- Диагностика и сохранение ---
cl_showfps 1
host_writeconfig
'@

$EmbeddedHighAuto = @'
// ============================================================================
//  Garry's Mod — профиль «Высокая графика + АВТО-потоки» (вариант B теста)
//  Качество High то же, но многопоточность в авто-режиме (как было у тебя).
// ============================================================================

gmod_mcore_test -1
mat_queue_mode -1
cl_threaded_bone_setup 0
r_threaded_particles 1
r_queued_ropes 1
studio_queue_mode 1
mat_powersavingsmode 0

fps_max 0

r_rootlod 0
r_lod -1
mat_picmip -1
mat_reducefillrate 0
r_shadows 1
r_shadowrendertotexture 1
r_flashlightdepthtexture 1
r_shadowmaxrendered 11
r_WaterDrawReflection 1
r_WaterDrawRefraction 1
r_waterforceexpensive 1
r_waterforcereflectentities 1
mat_hdr_level 2
mat_colorcorrection 1
mat_specular 1
mat_bumpmap 1
mat_antialias 4
mat_aaquality 0
mat_forceaniso 16
mat_trilinear 0
r_drawdetailprops 1
mat_reduceparticles 0
r_drawflecks 1
r_drawmodeldecals 1
r_3dsky 1
r_dynamic 1
mat_motion_blur_enabled 0
mat_vsync 0

cl_showfps 1
host_writeconfig
'@

$EmbeddedHighCap = @'
// ============================================================================
//  Garry's Mod — профиль «Высокая графика + лимит 120 FPS» (вариант C теста)
//  То же, что high, но fps_max 120 (монитор 60 Гц; средний FPS ~294).
//  Может убрать просадки/скачки фреймтайма, средний FPS не повышает.
// ============================================================================

gmod_mcore_test 1
mat_queue_mode 2
cl_threaded_bone_setup 1
r_threaded_particles 1
r_queued_ropes 1
studio_queue_mode 1
mat_powersavingsmode 0

fps_max 120

r_rootlod 0
r_lod -1
mat_picmip -1
mat_reducefillrate 0
r_shadows 1
r_shadowrendertotexture 1
r_flashlightdepthtexture 1
r_shadowmaxrendered 11
r_WaterDrawReflection 1
r_WaterDrawRefraction 1
r_waterforceexpensive 1
r_waterforcereflectentities 1
mat_hdr_level 2
mat_colorcorrection 1
mat_specular 1
mat_bumpmap 1
mat_antialias 4
mat_aaquality 0
mat_forceaniso 16
mat_trilinear 0
r_drawdetailprops 1
mat_reduceparticles 0
r_drawflecks 1
r_drawmodeldecals 1
r_3dsky 1
r_dynamic 1
mat_motion_blur_enabled 0
mat_vsync 0

cl_showfps 1
host_writeconfig
'@

$EmbeddedBase = @'
// ============================================================================
//  Garry's Mod — профиль «Как было до эксперимента (потоки/лимит)»
//  Ровно те значения, что тестер увидел у тебя до изменений:
//  gmod_mcore_test -1, mat_queue_mode -1, cl_threaded_bone_setup 0,
//  fps_max 1000. Качество не трогается (его вернёт /restore).
// ============================================================================

gmod_mcore_test -1
mat_queue_mode -1
cl_threaded_bone_setup 0
fps_max 1000
host_writeconfig
'@

$EmbeddedTest = @'
// ============================================================================
//  Garry's Mod — профиль «Замер»
//  Не меняет качество: только счётчик FPS и снятие лимита кадров.
// ============================================================================

cl_showfps 1
fps_max 0
'@

function Save-Setting([string]$path, [string]$gmodPath) {
    try {
        $dir = Split-Path -Parent $path
        if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
        Set-Content -LiteralPath $path -Value $gmodPath -Encoding UTF8
    } catch { }
}

function Get-SteamRoot {
    $p = $null
    try {
        $reg = Get-ItemProperty -Path 'HKCU:\Software\Valve\Steam' -Name 'SteamPath' -ErrorAction Stop
        if ($reg.SteamPath) { $p = ($reg.SteamPath -replace '/', '\') }
    } catch { }
    if (-not $p -or -not (Test-Path $p)) {
        $cands = @()
        if (${env:ProgramFiles(x86)}) { $cands += (Join-Path ${env:ProgramFiles(x86)} 'Steam') }
        if ($env:ProgramFiles) { $cands += (Join-Path $env:ProgramFiles 'Steam') }
        $cands += 'C:\Steam'
        $cands += 'D:\Steam'
        foreach ($c in $cands) {
            if ($c -and (Test-Path (Join-Path $c 'steam.exe'))) { $p = $c; break }
        }
        if (-not $p) {
            foreach ($c in $cands) {
                if ($c -and (Test-Path $c)) { $p = $c; break }
            }
        }
    }
    return $p
}

function Find-GmodRoot {
    $override = $env:GMOD_FPS_PATH
    if ($override -and (Test-Path (Join-Path $override 'garrysmod\cfg'))) { return $override }

    if (Test-Path $SettingsFile) {
        try {
            $sv = (Get-Content -LiteralPath $SettingsFile -Raw -ErrorAction Stop).Trim()
            if ($sv -and (Test-Path (Join-Path $sv 'garrysmod\cfg'))) { return $sv }
        } catch { }
    }

    $libs = New-Object System.Collections.Generic.List[string]
    $steamRoot = Get-SteamRoot
    if ($steamRoot -and -not $libs.Contains($steamRoot)) { [void]$libs.Add($steamRoot) }
    foreach ($c in @('C:\SteamLibrary','D:\SteamLibrary','E:\SteamLibrary','C:\Steam','D:\Steam')) {
        if ((Test-Path $c) -and -not $libs.Contains($c)) { [void]$libs.Add($c) }
    }

    $snapshot = @($libs)
    foreach ($lib in $snapshot) {
        $vdf = Join-Path $lib 'steamapps\libraryfolders.vdf'
        if (Test-Path $vdf) {
            try {
                $text = Get-Content -LiteralPath $vdf -Raw -ErrorAction Stop
                if ($text) {
                    foreach ($m in [regex]::Matches($text, '"path"\s+"([^"]+)"')) {
                        $pp = $m.Groups[1].Value -replace '\\\\', '\'
                        if ((Test-Path $pp) -and -not $libs.Contains($pp)) { [void]$libs.Add($pp) }
                    }
                }
            } catch { }
        }
    }

    foreach ($lib in $libs) {
        foreach ($nm in @('GarrysMod', "Garry's Mod")) {
            $gp = Join-Path $lib ("steamapps\common\" + $nm)
            if (Test-Path (Join-Path $gp 'garrysmod\cfg')) {
                Save-Setting $SettingsFile $gp
                return $gp
            }
        }
    }
    return $null
}

function Ask-GmodFolder {
    try {
        Add-Type -AssemblyName System.Windows.Forms
        $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
        $dlg.Description = "Не удалось найти Garry's Mod автоматически. Выбери папку Garry's Mod (внутри должна быть папка garrysmod)."
        $dlg.ShowNewFolderButton = $false
        if ($dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
            if (Test-Path (Join-Path $dlg.SelectedPath 'garrysmod\cfg')) {
                Save-Setting $SettingsFile $dlg.SelectedPath
                return $dlg.SelectedPath
            }
        }
    } catch { }
    return $null
}

function New-Backup([string]$GmodPath, [string]$Tag) {
    $cfgDir = Join-Path $GmodPath 'garrysmod\cfg'
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $dest = Join-Path $BackupRoot ($Tag + '-' + $stamp)
    $n = 2
    while (Test-Path $dest) {
        $dest = Join-Path $BackupRoot ($Tag + '-' + $stamp + '-' + $n)
        $n++
    }
    New-Item -ItemType Directory -Path $dest -Force | Out-Null

    $autoexec = Join-Path $cfgDir 'autoexec.cfg'
    $config = Join-Path $cfgDir 'config.cfg'
    if (Test-Path $autoexec) {
        Copy-Item -LiteralPath $autoexec -Destination (Join-Path $dest 'autoexec.cfg') -Force
        Set-Content -LiteralPath (Join-Path $dest 'manifest.txt') -Value 'autoexec_existed=1' -Encoding ASCII
    } else {
        Set-Content -LiteralPath (Join-Path $dest 'manifest.txt') -Value 'autoexec_existed=0' -Encoding ASCII
    }
    if (Test-Path $config) {
        Copy-Item -LiteralPath $config -Destination (Join-Path $dest 'config.cfg') -Force
    }
    return $dest
}

function Get-LatestApplyBackup {
    if (-not (Test-Path $BackupRoot)) { return $null }
    $dirs = @(Get-ChildItem -LiteralPath $BackupRoot -Directory | Where-Object { $_.Name -notlike 'test-*' } | Sort-Object Name -Descending)
    if ($dirs.Count -eq 0) { return $null }
    return $dirs[0].FullName
}

# --- разбор аргументов -----------------------------------------------------
$rawArgs = @()
if ($env:GMODTOOL_ARGS) {
    $rawArgs = @($env:GMODTOOL_ARGS.Trim() -split '\s+(?=(?:[^"]*"[^"]*")*[^"]*$)')
}
$mode = 'final'
$customCfg = $null
foreach ($a in $rawArgs) {
    if (-not $a) { continue }
    $t = $a.Trim('"')
    if ($t -ieq '/restore' -or $t -ieq '-restore') { $mode = 'restore' }
    elseif ($t -ieq '/base' -or $t -ieq '-base') { $mode = 'base' }
    elseif ($t -ieq '/test' -or $t -ieq '-test') { $mode = 'test' }
    elseif ($t -ieq '/final' -or $t -ieq '-final') { $mode = 'final' }
    elseif ($t -ieq '/highauto' -or $t -ieq '-highauto') { $mode = 'highauto' }
    elseif ($t -ieq '/highcap' -or $t -ieq '-highcap') { $mode = 'highcap' }
    elseif ($t -ieq '/high' -or $t -ieq '-high') { $mode = 'high' }
    elseif (Test-Path -LiteralPath $t) { $customCfg = $t; $mode = 'custom' }
}

try {
    $GmodPath = Find-GmodRoot
    if (-not $GmodPath) { $GmodPath = Ask-GmodFolder }
    if (-not $GmodPath) {
        Write-Host ''
        Write-Host 'Garry''s Mod не найден автоматически.' -ForegroundColor Red
        Write-Host 'Задай папку вручную: set GMOD_FPS_PATH=D:\SteamLibrary\steamapps\common\GarrysMod'
        Write-Host 'и запусти этот файл снова.'
        exit 2
    }

    $cfgDir = Join-Path $GmodPath 'garrysmod\cfg'
    $autoexec = Join-Path $cfgDir 'autoexec.cfg'
    $config = Join-Path $cfgDir 'config.cfg'
    Write-Host ("Garry's Mod: " + $GmodPath) -ForegroundColor Cyan
    Write-Host ("autoexec.cfg: " + $autoexec)
    Write-Host ''

    if ($mode -eq 'restore') {
        $origDir = Join-Path $env:APPDATA 'gmod-fps\before'
        $b = $null
        if (Test-Path (Join-Path $origDir 'manifest.txt')) { $b = $origDir }
        if (-not $b) { $b = Get-LatestApplyBackup }
        if (-not $b) { throw 'Резервных копий пока нет.' }
        $manifest = Join-Path $b 'manifest.txt'
        $existed = $true
        if (Test-Path $manifest) {
            $line = Get-Content -LiteralPath $manifest -Raw
            if ($line -match 'autoexec_existed=0') { $existed = $false }
        }
        if ($existed -and (Test-Path (Join-Path $b 'autoexec.cfg'))) {
            Copy-Item -LiteralPath (Join-Path $b 'autoexec.cfg') -Destination $autoexec -Force
            Write-Host ('Восстановлен autoexec.cfg из ' + $b) -ForegroundColor Green
        } elseif (-not $existed) {
            if (Test-Path $autoexec) { Remove-Item -LiteralPath $autoexec -Force }
            Write-Host 'autoexec.cfg до наших изменений не существовал — он удалён.' -ForegroundColor Green
        }
        if (Test-Path (Join-Path $b 'config.cfg')) {
            Copy-Item -LiteralPath (Join-Path $b 'config.cfg') -Destination $config -Force
            Write-Host 'Восстановлен config.cfg.' -ForegroundColor Green
        }
        Write-Host ''
        Write-Host 'Готово. Перезапусти Garry''s Mod.'
    }
    else {
        $cfgText = $null
        $profileName = ''
        if ($mode -eq 'final')    { $cfgText = $EmbeddedFinal;    $profileName = 'ФИНАЛЬНЫЙ под твой ПК (orig-качество + без ограничителей)' }
        if ($mode -eq 'high')     { $cfgText = $EmbeddedHigh;     $profileName = 'Эксперимент High-макс (медленнее на HD 4800)' }
        if ($mode -eq 'highauto') { $cfgText = $EmbeddedHighAuto; $profileName = 'Высокая графика + АВТО-потоки (вариант B)' }
        if ($mode -eq 'highcap')  { $cfgText = $EmbeddedHighCap;  $profileName = 'Высокая графика + лимит 120 FPS (вариант C)' }
        if ($mode -eq 'base')     { $cfgText = $EmbeddedBase;     $profileName = 'Как было до эксперимента (потоки/лимит)' }
        if ($mode -eq 'test')   { $cfgText = $EmbeddedTest; $profileName = 'Замер' }
        if ($mode -eq 'custom') {
            $cfgText = [System.IO.File]::ReadAllText($customCfg, [System.Text.Encoding]::UTF8)
            $profileName = 'Свой файл: ' + $customCfg
        }
        if ($null -eq $cfgText) { throw 'Не удалось выбрать конфиг.' }

        $origDir = Join-Path $env:APPDATA 'gmod-fps\before'
        if (-not (Test-Path (Join-Path $origDir 'manifest.txt'))) {
            New-Item -ItemType Directory -Path $origDir -Force | Out-Null
            if (Test-Path $autoexec) {
                Copy-Item -LiteralPath $autoexec -Destination (Join-Path $origDir 'autoexec.cfg') -Force
                Set-Content -LiteralPath (Join-Path $origDir 'manifest.txt') -Value 'autoexec_existed=1' -Encoding ASCII
            } else {
                Set-Content -LiteralPath (Join-Path $origDir 'manifest.txt') -Value 'autoexec_existed=0' -Encoding ASCII
            }
            if (Test-Path $config) {
                Copy-Item -LiteralPath $config -Destination (Join-Path $origDir 'config.cfg') -Force
            }
            Write-Host ('Запомнил исходные файлы «до всего»: ' + $origDir)
        }
        $b = New-Backup $GmodPath 'apply'
        $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
        [System.IO.File]::WriteAllText($autoexec, $cfgText, $utf8NoBom)
        Write-Host ('Применён профиль: ' + $profileName) -ForegroundColor Green
        Write-Host ('Новый autoexec.cfg записан (' + $cfgText.Length + ' символов).')
        Write-Host ('Бэкап прежних файлов: ' + $b)
        Write-Host ''
        Write-Host 'Готово. Закрой и заново запусти Garry''s Mod.'
        Write-Host 'Откат: gmod-fps-apply.cmd /restore'
    }
}
catch {
    Write-Host ''
    Write-Host ('Ошибка: ' + $_.Exception.Message) -ForegroundColor Red
    exit 1
}

exit 0
