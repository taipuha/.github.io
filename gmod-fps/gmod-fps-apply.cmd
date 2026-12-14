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
rem    gmod-fps-apply.cmd                   - применить профиль «Высокая графика + макс. FPS»
rem    gmod-fps-apply.cmd /high             - то же самое
rem    gmod-fps-apply.cmd /base             - безопасный откат многопоточности
rem    gmod-fps-apply.cmd /test             - профиль «Замер» (только cl_showfps 1 + fps_max 0)
rem    gmod-fps-apply.cmd /restore          - вернуть autoexec.cfg и config.cfg из последнего бэкапа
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

$EmbeddedHigh = @'
// ============================================================================
//  Garry's Mod — профиль «Высокая графика + максимальный стабильный FPS»
//  Файл: GarrysMod/garrysmod/cfg/autoexec.cfg
//  Установка: gmod-fps-apply.cmd — сам находит игру и кладёт конфиг.
//
//  ПРИНЦИП ПРОФИЛЯ (под твою систему):
//  На твоём ПК высокие настройки графики дают БОЛЬШЕ FPS, чем низкие.
//  Поэтому здесь НЕТ ни одной команды, понижающей качество картинки
//  (никаких mat_picmip 2, r_shadows 0, mat_reducefillrate 1, r_rootlod 2 и т.п.).
//  Наоборот, качество явно закреплено на высоком уровне, а добавлены только
//  штатные команды движка, которые снимают лишние ограничения и распределяют
//  работу по ядрам CPU. Все команды ниже — существующие конвары Source/GMod.
// ============================================================================

// ---------------------------------------------------------------------------
// 1. Многопоточность и очередь рендера (штатные конвары Source/GMod)
// ---------------------------------------------------------------------------
gmod_mcore_test 1
mat_queue_mode 2
cl_threaded_bone_setup 1
cl_threaded_client_leaf_system 1
r_threaded_client_shadow_manager 1
r_threaded_particles 1
r_threaded_renderables 1
r_queued_ropes 1
studio_queue_mode 1

// ---------------------------------------------------------------------------
// 2. Снятие лишних ограничений (картинку не трогает)
// ---------------------------------------------------------------------------
// fps_max — ограничитель кадров (по умолчанию 300). 0 = без лимита движка.
fps_max 0
mat_powersavingsmode 0
engine_no_focus_sleep 1

// ---------------------------------------------------------------------------
// 3. Качество — НЕ понижаем, а явно закрепляем на высоком уровне.
// ---------------------------------------------------------------------------
r_rootlod 0
r_lod -1
mat_picmip -1
mat_reducefillrate 0
r_shadows 1
r_shadowrendertotexture 1
r_flashlightdepthtexture 1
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

// ---------------------------------------------------------------------------
// 4. Диагностика и сохранение
// ---------------------------------------------------------------------------
cl_showfps 1
// host_writeconfig сохраняет значения в config.cfg. Должна быть ПОСЛЕДНЕЙ.
host_writeconfig
'@

$EmbeddedBase = @'
// ============================================================================
//  Garry's Mod — профиль «Безопасный откат многопоточности»
//  Если после профиля high появились фризы/вылеты — применяй этот.
//  Качество НЕ понижает. Полный возврат: gmod-fps-apply.cmd /restore
// ============================================================================

gmod_mcore_test 1
mat_queue_mode -1
fps_max 300
cl_showfps 1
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
$mode = 'high'
$customCfg = $null
foreach ($a in $rawArgs) {
    if (-not $a) { continue }
    $t = $a.Trim('"')
    if ($t -ieq '/restore' -or $t -ieq '-restore') { $mode = 'restore' }
    elseif ($t -ieq '/base' -or $t -ieq '-base') { $mode = 'base' }
    elseif ($t -ieq '/test' -or $t -ieq '-test') { $mode = 'test' }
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
        $b = Get-LatestApplyBackup
        if (-not $b) { throw 'Резервных копий (apply-*) пока нет.' }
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
        if ($mode -eq 'high')   { $cfgText = $EmbeddedHigh; $profileName = 'Высокая графика + макс. FPS' }
        if ($mode -eq 'base')   { $cfgText = $EmbeddedBase; $profileName = 'Безопасный откат многопоточности' }
        if ($mode -eq 'test')   { $cfgText = $EmbeddedTest; $profileName = 'Замер' }
        if ($mode -eq 'custom') {
            $cfgText = [System.IO.File]::ReadAllText($customCfg, [System.Text.Encoding]::UTF8)
            $profileName = 'Свой файл: ' + $customCfg
        }
        if ($null -eq $cfgText) { throw 'Не удалось выбрать конфиг.' }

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
