#requires -Version 5.1
# ============================================================================
#  gmod-test.ps1 — авто-тестер Garry's Mod
#
#  Что делает (всё безопасно, без админа, без реестра, без правок движка):
#    1) находит установку Garry's Mod (Steam + libraryfolders.vdf, чтение);
#    2) бэкапит текущие autoexec.cfg и config.cfg в Документы\GMod-FPS-Backups\;
#    3) кладёт в garrysmod\lua\autorun\client временный lua-бенчмарк
#       (zz_gmod_fps_benchmark.lua) и запускает игру через Steam
#       с параметрами: -console -condebug +map gm_construct
#       (локальная одиночная игра на стандартной карте gm_construct);
#    4) ждёт, пока бенчмарк отработает (15 с замера + 5 с прогрева) и запишет
#       garrysmod\data\gmod_fps_benchmark.txt;
#    5) показывает всю собранную характеристику в текстовом поле с кнопкой
#       «Копировать всё» и сохраняет её в файл на Рабочий стол;
#    6) по кнопке убирает временный lua-скрипт и (по желанию) восстанавливает
#       autoexec.cfg из бэкапа.
#
#  Запуск: gmod-test.cmd (или powershell -ExecutionPolicy Bypass -File gmod-test.ps1)
# ============================================================================

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
try { [System.Windows.Forms.Application]::EnableVisualStyles() } catch { }

$ScriptDir    = Split-Path -Parent $MyInvocation.MyCommand.Path
$LuaSource    = Join-Path $ScriptDir 'gmod_benchmark.lua'
$SettingsFile = Join-Path $env:APPDATA 'gmod-fps\settings.ini'
$BackupRoot   = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'GMod-FPS-Backups'
$LuaRelName   = 'zz_gmod_fps_benchmark.lua'

# ---------------------------- поиск игры -----------------------------------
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
        $cands += 'C:\Steam'; $cands += 'D:\Steam'
        foreach ($c in $cands) {
            if ($c -and (Test-Path (Join-Path $c 'steam.exe'))) { $p = $c; break }
        }
        if (-not $p) {
            foreach ($c in $cands) { if ($c -and (Test-Path $c)) { $p = $c; break } }
        }
    }
    return $p
}

function Get-SteamLibraries {
    $libs = New-Object System.Collections.Generic.List[string]
    $sr = Get-SteamRoot
    if ($sr -and -not $libs.Contains($sr)) { [void]$libs.Add($sr) }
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
    return $libs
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
    foreach ($lib in (Get-SteamLibraries)) {
        foreach ($nm in @('GarrysMod', "Garry's Mod")) {
            $gp = Join-Path $lib ("steamapps\common\" + $nm)
            if (Test-Path (Join-Path $gp 'garrysmod\cfg')) { return $gp }
        }
    }
    return $null
}

function Save-Setting([string]$path) {
    try {
        $dir = Split-Path -Parent $SettingsFile
        if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
        Set-Content -LiteralPath $SettingsFile -Value $path -Encoding UTF8
    } catch { }
}

# ---------------------------- GUI ------------------------------------------
$form = New-Object System.Windows.Forms.Form
$form.Text = "Garry's Mod — авто-тестер (без админа, без реестра)"
$form.Size = New-Object System.Drawing.Size(880, 640)
$form.StartPosition = 'CenterScreen'
$form.FormBorderStyle = 'FixedDialog'
$form.MaximizeBox = $false
$form.Font = New-Object System.Drawing.Font('Segoe UI', 9)

$lblPath = New-Object System.Windows.Forms.Label
$lblPath.Text = "Папка Garry's Mod:"
$lblPath.Location = New-Object System.Drawing.Point(15, 14)
$lblPath.AutoSize = $true
$form.Controls.Add($lblPath)

$txtPath = New-Object System.Windows.Forms.TextBox
$txtPath.Location = New-Object System.Drawing.Point(15, 36)
$txtPath.Size = New-Object System.Drawing.Size(700, 24)
$form.Controls.Add($txtPath)

$btnBrowse = New-Object System.Windows.Forms.Button
$btnBrowse.Text = 'Обзор...'
$btnBrowse.Location = New-Object System.Drawing.Point(725, 34)
$btnBrowse.Size = New-Object System.Drawing.Size(125, 28)
$form.Controls.Add($btnBrowse)

$lblStatus = New-Object System.Windows.Forms.Label
$lblStatus.Location = New-Object System.Drawing.Point(15, 72)
$lblStatus.Size = New-Object System.Drawing.Size(835, 46)
$lblStatus.BorderStyle = 'FixedSingle'
$lblStatus.BackColor = [System.Drawing.Color]::FromArgb(250, 250, 250)
$lblStatus.Padding = New-Object System.Windows.Forms.Padding(6)
$form.Controls.Add($lblStatus)

$btnRun = New-Object System.Windows.Forms.Button
$btnRun.Text = "1. Запустить тест (войдёт в локалку и соберёт характеристику)"
$btnRun.Location = New-Object System.Drawing.Point(15, 126)
$btnRun.Size = New-Object System.Drawing.Size(430, 40)
$btnRun.BackColor = [System.Drawing.Color]::FromArgb(220, 245, 220)
$form.Controls.Add($btnRun)

$btnRead = New-Object System.Windows.Forms.Button
$btnRead.Text = '2. Прочитать готовый отчёт (если тест уже прошёл)'
$btnRead.Location = New-Object System.Drawing.Point(455, 126)
$btnRead.Size = New-Object System.Drawing.Size(395, 40)
$form.Controls.Add($btnRead)

$btnCopy = New-Object System.Windows.Forms.Button
$btnCopy.Text = 'Скопировать всё в буфер обмена'
$btnCopy.Location = New-Object System.Drawing.Point(15, 174)
$btnCopy.Size = New-Object System.Drawing.Size(250, 36)
$form.Controls.Add($btnCopy)

$btnSave = New-Object System.Windows.Forms.Button
$btnSave.Text = 'Сохранить в файл (Рабочий стол)'
$btnSave.Location = New-Object System.Drawing.Point(275, 174)
$btnSave.Size = New-Object System.Drawing.Size(250, 36)
$form.Controls.Add($btnSave)

$btnCleanup = New-Object System.Windows.Forms.Button
$btnCleanup.Text = 'Убрать временный lua-скрипт'
$btnCleanup.Location = New-Object System.Drawing.Point(535, 174)
$btnCleanup.Size = New-Object System.Drawing.Size(250, 36)
$form.Controls.Add($btnCleanup)

$txtOut = New-Object System.Windows.Forms.TextBox
$txtOut.Location = New-Object System.Drawing.Point(15, 218)
$txtOut.Size = New-Object System.Drawing.Size(835, 365)
$txtOut.Multiline = $true
$txtOut.ScrollBars = 'Both'
$txtOut.WordWrap = $false
$txtOut.ReadOnly = $true
$txtOut.Font = New-Object System.Drawing.Font('Consolas', 9)
$form.Controls.Add($txtOut)

function Set-Status([string]$text, [bool]$ok = $true) {
    $lblStatus.Text = $text
    if ($ok) { $lblStatus.ForeColor = [System.Drawing.Color]::FromArgb(0, 100, 0) }
    else { $lblStatus.ForeColor = [System.Drawing.Color]::FromArgb(160, 0, 0) }
}

function Test-GmodPath([string]$p) {
    return ($p -and (Test-Path (Join-Path $p 'garrysmod\cfg')))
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

function Remove-TempLua([string]$GmodPath) {
    $dst = Join-Path $GmodPath ("garrysmod\lua\autorun\client\" + $LuaRelName)
    if (Test-Path $dst) { Remove-Item -LiteralPath $dst -Force; return $true }
    return $false
}

function Read-Report([string]$GmodPath) {
    $report = Join-Path $GmodPath 'garrysmod\data\gmod_fps_benchmark.txt'
    if (-not (Test-Path $report)) { return $null }
    return [System.IO.File]::ReadAllText($report, [System.Text.Encoding]::UTF8)
}

function Build-FullCharacteristic([string]$GmodPath, [string]$reportText) {
    $lines = New-Object System.Collections.Generic.List[string]
    $lines.Add('===== GARRY''S MOD: ХАРАКТЕРИСТИКА (авто-тест) =====')
    $lines.Add('Собрано: ' + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'))
    $lines.Add('')

    # --- Система (только чтение, без админа) ---
    $lines.Add('--- Система ---')
    try { $lines.Add('OS: ' + (Get-CimInstance Win32_OperatingSystem -ErrorAction Stop).Caption) } catch { }
    try {
        $cs = Get-CimInstance Win32_ComputerSystem -ErrorAction Stop
        $ramGb = [math]::Round($cs.TotalPhysicalMemory / 1073741824, 1)
        $lines.Add('RAM_total_GB: ' + $ramGb)
    } catch { }
    try {
        $cpu = Get-CimInstance Win32_Processor -ErrorAction Stop | Select-Object -First 1
        $lines.Add('CPU: ' + ($cpu.Name -replace '\s+', ' ').Trim())
        $lines.Add('CPU_cores_logical: ' + $cpu.NumberOfLogicalProcessors)
    } catch { }
    try {
        $gpus = @(Get-CimInstance Win32_VideoController -ErrorAction Stop)
        foreach ($g in $gpus) {
            $lines.Add('GPU: ' + $g.Name)
            if ($g.CurrentHorizontalResolution -and $g.CurrentVerticalResolution) {
                $lines.Add('GPU_desktop_resolution: ' + $g.CurrentHorizontalResolution + 'x' + $g.CurrentVerticalResolution)
            }
            if ($g.CurrentRefreshRate) { $lines.Add('GPU_refresh_rate: ' + $g.CurrentRefreshRate + ' Hz') }
            if ($g.AdapterRAM) { $lines.Add('GPU_vram_bytes_reported: ' + $g.AdapterRAM) }
        }
    } catch { }
    $lines.Add('')

    # --- Установка GMod ---
    $lines.Add('--- Установка Garry''s Mod ---')
    $lines.Add('GMod_path: ' + $GmodPath)
    $lines.Add('lua_autorun_client_used: ' + (Join-Path $GmodPath ("garrysmod\lua\autorun\client\" + $LuaRelName)))
    try {
        $exe = Join-Path $GmodPath 'bin\win64\gmod.exe'
        if (Test-Path $exe) {
            $vi = (Get-Item $exe).VersionInfo
            $lines.Add('gmod_x64_exe_version: ' + $vi.FileVersion)
            $lines.Add('gmod_x64_branch_present: yes')
        } else { $lines.Add('gmod_x64_branch_present: no') }
    } catch { }
    try {
        $hl2 = Join-Path $GmodPath 'hl2.exe'
        if (Test-Path $hl2) {
            $vi2 = (Get-Item $hl2).VersionInfo
            $lines.Add('hl2_exe_version: ' + $vi2.FileVersion)
        }
    } catch { }
    try {
        $addonsDir = Join-Path $GmodPath 'garrysmod\addons'
        $cnt = 0
        if (Test-Path $addonsDir) {
            $cnt = @(Get-ChildItem -LiteralPath $addonsDir -File -Filter '*.gma' -ErrorAction SilentlyContinue).Count
        }
        $lines.Add('local_gma_addons_count: ' + $cnt)
    } catch { }
    try {
        $cfgDir = Join-Path $GmodPath 'garrysmod\cfg'
        $lines.Add('autoexec_exists: ' + (Test-Path (Join-Path $cfgDir 'autoexec.cfg')))
        $lines.Add('config_exists: ' + (Test-Path (Join-Path $cfgDir 'config.cfg')))
    } catch { }
    $lines.Add('')

    $lines.Add('--- Данные из игры (gmod_fps_benchmark.txt) ---')
    if ($reportText) { $lines.Add($reportText.TrimEnd()) }
    else { $lines.Add('(отчёт игры ещё не готов)') }
    $lines.Add('')
    $lines.Add('===== КОНЕЦ ХАРАКТЕРИСТИКИ =====')
    return ($lines -join "`r`n")
}

$script:LastReport = $null

$btnBrowse.Add_Click({
    $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
    $dlg.Description = "Выбери папку Garry's Mod (внутри должна быть папка garrysmod)"
    $dlg.ShowNewFolderButton = $false
    $start = $txtPath.Text.Trim()
    if ($start -and (Test-Path $start)) { $dlg.SelectedPath = $start }
    if ($dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
        $p = $dlg.SelectedPath
        if (Test-GmodPath $p) {
            $txtPath.Text = $p
            Save-Setting $p
            Set-Status ("Путь корректен: " + $p)
        } else {
            Set-Status ("В выбранной папке нет garrysmod\cfg: " + $p) $false
        }
    }
})

$btnRun.Add_Click({
    try {
        $p = $txtPath.Text.Trim()
        if (-not (Test-GmodPath $p)) {
            [System.Windows.Forms.MessageBox]::Show("Сначала укажи корректную папку Garry's Mod (внутри должна быть папка garrysmod).", 'Ошибка', 'OK', 'Error')
            return
        }
        if (-not (Test-Path $LuaSource)) {
            [System.Windows.Forms.MessageBox]::Show("Не найден файл gmod_benchmark.lua рядом с gmod-test.ps1.", 'Ошибка', 'OK', 'Error')
            return
        }

        # Закрыть игру, если она уже запущена (иначе autorun не подхватится)
        $procs = @(Get-Process -Name 'gmod','hl2' -ErrorAction SilentlyContinue)
        if ($procs.Count -gt 0) {
            $ans = [System.Windows.Forms.MessageBox]::Show("Garry's Mod уже запущен. Закрыть его, чтобы тест прошёл корректно?", 'Игра запущена', 'YesNo', 'Question')
            if ($ans -ne [System.Windows.Forms.DialogResult]::Yes) { return }
            foreach ($pr in $procs) { try { $pr | Stop-Process -Force -ErrorAction SilentlyContinue } catch { } }
            Start-Sleep -Seconds 2
        }

        # 1. Бэкап настроек
        $backup = New-Backup $p 'test'

        # 2. Положить lua-бенчмарк
        $luaDir = Join-Path $p 'garrysmod\lua\autorun\client'
        if (-not (Test-Path $luaDir)) { New-Item -ItemType Directory -Path $luaDir -Force | Out-Null }
        $luaDst = Join-Path $luaDir $LuaRelName
        Copy-Item -LiteralPath $LuaSource -Destination $luaDst -Force

        # 3. Удалить старый отчёт, чтобы не прочитать устаревший
        $report = Join-Path $p 'garrysmod\data\gmod_fps_benchmark.txt'
        if (Test-Path $report) { Remove-Item -LiteralPath $report -Force -ErrorAction SilentlyContinue }

        # 4. Запуск игры через Steam (appid 4000) в локальную одиночную карту
        $steamRoot = Get-SteamRoot
        $steamExe = $null
        if ($steamRoot) { $steamExe = Join-Path $steamRoot 'steam.exe' }
        if (-not $steamExe -or -not (Test-Path $steamExe)) {
            throw 'Не найден steam.exe. Запусти Garry''s Mod вручную на карте gm_construct — тест сработает сам.'
        }
        $argLine = '-applaunch 4000 -console -condebug +map gm_construct'
        Set-Status "Запускаю Garry's Mod (локальная игра gm_construct)... Идёт замер (около 25-30 сек после загрузки карты)."
        Start-Process -FilePath $steamExe -ArgumentList $argLine

        # 5. Ждать отчёт (до 180 секунд, опрашивая файл)
        $deadline = (Get-Date).AddSeconds(180)
        $got = $false
        while ((Get-Date) -lt $deadline) {
            [System.Windows.Forms.Application]::DoEvents()
            if (Test-Path $report) {
                # убедимся, что файл дописан
                Start-Sleep -Milliseconds 300
                $txt = Read-Report $p
                if ($txt -and $txt -match 'status=ok') { $got = $true; break }
            }
            Start-Sleep -Milliseconds 500
        }

        if (-not $got) {
            Set-Status "Отчёт не появился за 180 сек. Игра могла не загрузить карту. Можно нажать «2. Прочитать готовый отчёт» позже." $false
            return
        }

        $script:LastReport = Read-Report $p
        $txtOut.Text = Build-FullCharacteristic $p $script:LastReport
        Set-Status "Готово! Отчёт собран. Жми «Скопировать всё» и пришли текст сюда в чат." $true
        try { Remove-TempLua $p | Out-Null } catch { }
    } catch {
        Set-Status ("Ошибка: " + $_.Exception.Message) $false
        [System.Windows.Forms.MessageBox]::Show(("Ошибка: " + $_.Exception.Message), 'Ошибка', 'OK', 'Error')
    }
})

$btnRead.Add_Click({
    try {
        $p = $txtPath.Text.Trim()
        if (-not (Test-GmodPath $p)) { Set-Status "Неверный путь к Garry's Mod." $false; return }
        $txt = Read-Report $p
        if (-not $txt) {
            Set-Status "Файл garrysmod\data\gmod_fps_benchmark.txt не найден. Сначала запусти тест." $false
            return
        }
        $script:LastReport = $txt
        $txtOut.Text = Build-FullCharacteristic $p $txt
        Set-Status "Отчёт прочитан."
    } catch {
        Set-Status ("Ошибка: " + $_.Exception.Message) $false
    }
})

$btnCopy.Add_Click({
    if (-not $txtOut.Text) { Set-Status "Пока нечего копировать — сначала запусти тест или прочитай отчёт." $false; return }
    try {
        [System.Windows.Forms.Clipboard]::SetText($txtOut.Text)
        Set-Status "Скопировано в буфер обмена. Вставь это в чат."
    } catch { Set-Status ("Не удалось скопировать: " + $_.Exception.Message) $false }
})

$btnSave.Add_Click({
    if (-not $txtOut.Text) { Set-Status "Пока нечего сохранять — сначала запусти тест или прочитай отчёт." $false; return }
    try {
        $desk = [Environment]::GetFolderPath('Desktop')
        $fn = Join-Path $desk ('gmod_characteristic_' + (Get-Date -Format 'yyyyMMdd_HHmmss') + '.txt')
        [System.IO.File]::WriteAllText($fn, $txtOut.Text, (New-Object System.Text.UTF8Encoding($false)))
        Set-Status ("Сохранено: " + $fn)
    } catch { Set-Status ("Не удалось сохранить: " + $_.Exception.Message) $false }
})

$btnCleanup.Add_Click({
    $p = $txtPath.Text.Trim()
    if (-not (Test-GmodPath $p)) { Set-Status "Неверный путь к Garry's Mod." $false; return }
    $removed = Remove-TempLua $p
    if ($removed) { Set-Status "Временный lua-скрипт удалён." }
    else { Set-Status "Временный lua-скрипт уже отсутствует." }
})

# ---------------------------- инициализация ---------------------------------
$detected = Find-GmodRoot
if ($detected) {
    $txtPath.Text = $detected
    if (-not (Test-Path $SettingsFile)) { Save-Setting $detected }
    Set-Status ("Garry's Mod найден: " + $detected)
} else {
    Set-Status "Garry's Mod не найден автоматически. Укажи папку кнопкой «Обзор...»." $false
}

[void]$form.ShowDialog()
