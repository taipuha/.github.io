#requires -Version 5.1
# ============================================================================
#  GMod FPS Profile Switcher
#  Простое приложение для переключения профилей autoexec.cfg и резервного
#  копирования. Ничего лишнего:
#    * НЕ требует прав администратора;
#    * НЕ меняет реестр (только читает путь Steam, чтобы найти Garry's Mod);
#    * НЕ удаляет аддоны и не трогает workshop;
#    * НЕ лезет в память игры и не патчит файлы движка;
#    * меняет только garrysmod\cfg\autoexec.cfg и делает бэкапы перед этим.
#
#  Запуск: двойной клик по gmod-fps.cmd рядом с этим файлом
#          или: powershell -ExecutionPolicy Bypass -File gmod-fps.ps1
# ============================================================================

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

$ScriptDir    = Split-Path -Parent $MyInvocation.MyCommand.Path
$ProfilesDir  = Join-Path $ScriptDir 'profiles'
$SettingsFile = Join-Path $env:APPDATA 'gmod-fps\settings.ini'
$BackupRoot   = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'GMod-FPS-Backups'

$ProfileHigh = Join-Path $ProfilesDir 'autoexec_high.cfg'
$ProfileBase = Join-Path $ProfilesDir 'autoexec_base.cfg'
$ProfileTest = Join-Path $ProfilesDir 'autoexec_test.cfg'

# ----------------------------------------------------------------------------
#  Поиск установки Garry's Mod (только чтение, без записи в реестр)
# ----------------------------------------------------------------------------
function Get-SteamLibraries {
    $found = New-Object System.Collections.Generic.List[string]

    # 1. Стандартные пути
    $candidates = @(
        (Join-Path ${env:ProgramFiles(x86)} 'Steam'),
        (Join-Path $env:ProgramFiles 'Steam'),
        'C:\Steam',
        'D:\Steam',
        'C:\SteamLibrary',
        'D:\SteamLibrary',
        'E:\SteamLibrary'
    )
    foreach ($c in $candidates) {
        if ($c -and (Test-Path $c) -and -not ($found -contains $c)) { [void]$found.Add($c) }
    }

    # 2. Путь Steam из реестра (ТОЛЬКО чтение)
    try {
        $steamPath = (Get-ItemProperty -Path 'HKCU:\Software\Valve\Steam' -Name 'SteamPath' -ErrorAction Stop).SteamPath
        if ($steamPath) {
            $steamPath = $steamPath -replace '/', '\'
            if ((Test-Path $steamPath) -and -not ($found -contains $steamPath)) { [void]$found.Add($steamPath) }
        }
    } catch { }

    # 3. Библиотеки из libraryfolders.vdf (просто читаем текст)
    $snapshot = @($found)
    foreach ($lib in $snapshot) {
        $vdf = Join-Path $lib 'steamapps\libraryfolders.vdf'
        if (Test-Path $vdf) {
            try {
                $text = Get-Content -Path $vdf -Raw -ErrorAction Stop
                $pathMatches = [regex]::Matches($text, '"path"\s+"([^"]+)"')
                foreach ($m in $pathMatches) {
                    $p = $m.Groups[1].Value -replace '\\\\', '\'
                    if ((Test-Path $p) -and -not ($found -contains $p)) { [void]$found.Add($p) }
                }
            } catch { }
        }
    }

    return $found
}

function Find-GmodPath {
    foreach ($lib in (Get-SteamLibraries)) {
        $p = Join-Path $lib 'steamapps\common\GarrysMod'
        if (Test-Path (Join-Path $p 'garrysmod\cfg')) { return $p }
        $p2 = Join-Path $lib "steamapps\common\Garry's Mod"
        if (Test-Path (Join-Path $p2 'garrysmod\cfg')) { return $p2 }
    }
    return $null
}

function Load-SavedPath {
    if (Test-Path $SettingsFile) {
        try {
            $p = (Get-Content -Path $SettingsFile -Raw -ErrorAction Stop).Trim()
            if ($p -and (Test-Path (Join-Path $p 'garrysmod\cfg'))) { return $p }
        } catch { }
    }
    return $null
}

function Save-Path([string]$path) {
    try {
        $dir = Split-Path -Parent $SettingsFile
        if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
        Set-Content -Path $SettingsFile -Value $path -Encoding UTF8
    } catch { }
}

function Test-GmodPath([string]$path) {
    if (-not $path) { return $false }
    return (Test-Path (Join-Path $path 'garrysmod\cfg'))
}

# ----------------------------------------------------------------------------
#  Резервное копирование и восстановление
# ----------------------------------------------------------------------------
function New-Backup([string]$gmodPath) {
    $cfgDir = Join-Path $gmodPath 'garrysmod\cfg'
    $stamp  = Get-Date -Format 'yyyyMMdd-HHmmss'
    $dest   = Join-Path $BackupRoot $stamp
    # На случай двух нажатий в одну секунду
    $suffix = 1
    while (Test-Path $dest) {
        $suffix++
        $dest = Join-Path $BackupRoot ("$stamp-$suffix")
    }
    New-Item -ItemType Directory -Path $dest -Force | Out-Null

    $autoexec = Join-Path $cfgDir 'autoexec.cfg'
    $config   = Join-Path $cfgDir 'config.cfg'

    if (Test-Path $autoexec) {
        Copy-Item -Path $autoexec -Destination (Join-Path $dest 'autoexec.cfg') -Force
        Set-Content -Path (Join-Path $dest 'manifest.txt') -Value 'autoexec_existed=1' -Encoding ASCII
    } else {
        Set-Content -Path (Join-Path $dest 'manifest.txt') -Value 'autoexec_existed=0' -Encoding ASCII
    }
    if (Test-Path $config) {
        Copy-Item -Path $config -Destination (Join-Path $dest 'config.cfg') -Force
    }
    return $dest
}

function Get-LatestBackup {
    if (-not (Test-Path $BackupRoot)) { return $null }
    $dirs = @(Get-ChildItem -Path $BackupRoot -Directory | Sort-Object Name -Descending)
    if ($dirs.Count -eq 0) { return $null }
    return $dirs[0].FullName
}

function Restore-LatestBackup([string]$gmodPath) {
    $b = Get-LatestBackup
    if (-not $b) { throw 'Резервных копий пока нет.' }
    $cfgDir = Join-Path $gmodPath 'garrysmod\cfg'
    $autoexec = Join-Path $cfgDir 'autoexec.cfg'
    $config   = Join-Path $cfgDir 'config.cfg'

    $manifest = Join-Path $b 'manifest.txt'
    $existed = $true
    if (Test-Path $manifest) {
        $line = Get-Content -Path $manifest -Raw
        if ($line -match 'autoexec_existed=0') { $existed = $false }
    }

    if ($existed -and (Test-Path (Join-Path $b 'autoexec.cfg'))) {
        Copy-Item -Path (Join-Path $b 'autoexec.cfg') -Destination $autoexec -Force
    } elseif (-not $existed) {
        # autoexec.cfg не было до наших действий — убираем созданный нами файл
        if (Test-Path $autoexec) { Remove-Item -Path $autoexec -Force }
    }
    if (Test-Path (Join-Path $b 'config.cfg')) {
        Copy-Item -Path (Join-Path $b 'config.cfg') -Destination $config -Force
    }
    return $b
}

function Apply-Profile([string]$gmodPath, [string]$profileFile) {
    if (-not (Test-Path $profileFile)) { throw "Не найден файл профиля: $profileFile" }
    $backup = New-Backup $gmodPath
    $cfgDir = Join-Path $gmodPath 'garrysmod\cfg'
    Copy-Item -Path $profileFile -Destination (Join-Path $cfgDir 'autoexec.cfg') -Force
    return $backup
}

# ----------------------------------------------------------------------------
#  GUI
# ----------------------------------------------------------------------------
$form = New-Object System.Windows.Forms.Form
$form.Text = "Garry's Mod — FPS профили (без админа, без реестра)"
$form.Size = New-Object System.Drawing.Size(760, 480)
$form.StartPosition = 'CenterScreen'
$form.FormBorderStyle = 'FixedDialog'
$form.MaximizeBox = $false
$form.Font = New-Object System.Drawing.Font('Segoe UI', 9)

$lblPath = New-Object System.Windows.Forms.Label
$lblPath.Text = "Папка Garry's Mod:"
$lblPath.Location = New-Object System.Drawing.Point(15, 18)
$lblPath.AutoSize = $true
$form.Controls.Add($lblPath)

$txtPath = New-Object System.Windows.Forms.TextBox
$txtPath.Location = New-Object System.Drawing.Point(15, 42)
$txtPath.Size = New-Object System.Drawing.Size(600, 24)
$form.Controls.Add($txtPath)

$btnBrowse = New-Object System.Windows.Forms.Button
$btnBrowse.Text = 'Обзор...'
$btnBrowse.Location = New-Object System.Drawing.Point(625, 40)
$btnBrowse.Size = New-Object System.Drawing.Size(110, 28)
$form.Controls.Add($btnBrowse)

$lblStatus = New-Object System.Windows.Forms.Label
$lblStatus.Location = New-Object System.Drawing.Point(15, 78)
$lblStatus.Size = New-Object System.Drawing.Size(720, 80)
$lblStatus.BorderStyle = 'FixedSingle'
$lblStatus.BackColor = [System.Drawing.Color]::FromArgb(250, 250, 250)
$lblStatus.Padding = New-Object System.Windows.Forms.Padding(6)
$form.Controls.Add($lblStatus)

$btnHigh = New-Object System.Windows.Forms.Button
$btnHigh.Text = '1. Применить: Высокая графика + макс. FPS'
$btnHigh.Location = New-Object System.Drawing.Point(15, 172)
$btnHigh.Size = New-Object System.Drawing.Size(350, 42)
$btnHigh.BackColor = [System.Drawing.Color]::FromArgb(220, 245, 220)
$form.Controls.Add($btnHigh)

$btnBase = New-Object System.Windows.Forms.Button
$btnBase.Text = '2. Применить: Безопасный откат многопоточности'
$btnBase.Location = New-Object System.Drawing.Point(380, 172)
$btnBase.Size = New-Object System.Drawing.Size(365, 42)
$form.Controls.Add($btnBase)

$btnTest = New-Object System.Windows.Forms.Button
$btnTest.Text = '3. Применить: Профиль «Замер» (только счётчик FPS)'
$btnTest.Location = New-Object System.Drawing.Point(15, 222)
$btnTest.Size = New-Object System.Drawing.Size(350, 42)
$form.Controls.Add($btnTest)

$btnRestore = New-Object System.Windows.Forms.Button
$btnRestore.Text = '4. Восстановить последний бэкап'
$btnRestore.Location = New-Object System.Drawing.Point(380, 222)
$btnRestore.Size = New-Object System.Drawing.Size(365, 42)
$btnRestore.BackColor = [System.Drawing.Color]::FromArgb(255, 240, 210)
$form.Controls.Add($btnRestore)

$btnOpenCfg = New-Object System.Windows.Forms.Button
$btnOpenCfg.Text = 'Открыть папку cfg'
$btnOpenCfg.Location = New-Object System.Drawing.Point(15, 280)
$btnOpenCfg.Size = New-Object System.Drawing.Size(235, 34)
$form.Controls.Add($btnOpenCfg)

$btnOpenBackup = New-Object System.Windows.Forms.Button
$btnOpenBackup.Text = 'Открыть папку бэкапов'
$btnOpenBackup.Location = New-Object System.Drawing.Point(260, 280)
$btnOpenBackup.Size = New-Object System.Drawing.Size(235, 34)
$form.Controls.Add($btnOpenBackup)

$btnOpenProfiles = New-Object System.Windows.Forms.Button
$btnOpenProfiles.Text = 'Открыть папку профилей'
$btnOpenProfiles.Location = New-Object System.Drawing.Point(505, 280)
$btnOpenProfiles.Size = New-Object System.Drawing.Size(240, 34)
$form.Controls.Add($btnOpenProfiles)

$lblInfo = New-Object System.Windows.Forms.Label
$lblInfo.Location = New-Object System.Drawing.Point(15, 326)
$lblInfo.Size = New-Object System.Drawing.Size(730, 110)
$lblInfo.Text = @"
Как пользоваться:
 1) Убедись, что путь выше указывает на папку Garry's Mod (внутри должна быть garrysmod\cfg).
 2) Закрой Garry's Mod. Нажми «Применить: Высокая графика + макс. FPS» — приложение само
    сделает бэкап autoexec.cfg и config.cfg и положит новый autoexec.cfg.
    (Если autoexec.cfg не было — создаст его; откат вернёт всё как было.)
 3) Запусти игру, зайди на ту же карту и проверь FPS (в профиле включён cl_showfps 1).
 4) Если появились фризы/вылеты — нажми «Безопасный откат», либо «Восстановить последний бэкап».
Папка бэкапов:
 $BackupRoot
"@
$form.Controls.Add($lblInfo)

function Update-Status {
    $p = $txtPath.Text.Trim()
    if (Test-GmodPath $p) {
        $cfgDir = Join-Path $p 'garrysmod\cfg'
        $autoexec = Join-Path $cfgDir 'autoexec.cfg'
        $size = 0
        if (Test-Path $autoexec) { $size = (Get-Item $autoexec).Length }
        $b = Get-LatestBackup
        $bText = 'пока нет'
        if ($b) { $bText = $b }
        $aeText = 'отсутствует'
        if (Test-Path $autoexec) { $aeText = "есть ($size байт)" }
        $lblStatus.Text = "Путь корректен: $p`r`nautoexec.cfg: $aeText`r`nПоследний бэкап: $bText"
        $lblStatus.ForeColor = [System.Drawing.Color]::FromArgb(0, 100, 0)
    } else {
        $lblStatus.Text = "Папка Garry's Mod не найдена или путь неверный: $p`r`nУкажи папку вручную кнопкой «Обзор...» (например D:\Steam\steamapps\common\GarrysMod)"
        $lblStatus.ForeColor = [System.Drawing.Color]::FromArgb(160, 0, 0)
    }
}

$btnBrowse.Add_Click({
    $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
    $dlg.Description = "Выбери папку Garry's Mod (внутри должна быть папка garrysmod)"
    $dlg.ShowNewFolderButton = $false
    $start = $txtPath.Text.Trim()
    if ($start -and (Test-Path $start)) { $dlg.SelectedPath = $start }
    if ($dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
        $txtPath.Text = $dlg.SelectedPath
        Save-Path $dlg.SelectedPath
        Update-Status
    }
})

$btnHigh.Add_Click({
    $p = $txtPath.Text.Trim()
    if (-not (Test-GmodPath $p)) { [System.Windows.Forms.MessageBox]::Show("Сначала укажи корректную папку Garry's Mod.", 'Ошибка', 'OK', 'Error'); return }
    try {
        $b = Apply-Profile $p $ProfileHigh
        Save-Path $p
        Update-Status
        [System.Windows.Forms.MessageBox]::Show("Профиль «Высокая графика + макс. FPS» применён.`r`nБэкап сохранён: $b", 'Готово', 'OK', 'Information')
    } catch {
        [System.Windows.Forms.MessageBox]::Show("Не удалось применить профиль: $($_.Exception.Message)", 'Ошибка', 'OK', 'Error')
    }
})

$btnBase.Add_Click({
    $p = $txtPath.Text.Trim()
    if (-not (Test-GmodPath $p)) { [System.Windows.Forms.MessageBox]::Show("Сначала укажи корректную папку Garry's Mod.", 'Ошибка', 'OK', 'Error'); return }
    try {
        $b = Apply-Profile $p $ProfileBase
        Save-Path $p
        Update-Status
        [System.Windows.Forms.MessageBox]::Show("Профиль «Безопасный откат» применён.`r`nБэкап сохранён: $b", 'Готово', 'OK', 'Information')
    } catch {
        [System.Windows.Forms.MessageBox]::Show("Не удалось применить профиль: $($_.Exception.Message)", 'Ошибка', 'OK', 'Error')
    }
})

$btnTest.Add_Click({
    $p = $txtPath.Text.Trim()
    if (-not (Test-GmodPath $p)) { [System.Windows.Forms.MessageBox]::Show("Сначала укажи корректную папку Garry's Mod.", 'Ошибка', 'OK', 'Error'); return }
    try {
        $b = Apply-Profile $p $ProfileTest
        Save-Path $p
        Update-Status
        [System.Windows.Forms.MessageBox]::Show("Профиль «Замер» применён (только cl_showfps 1 и fps_max 0).`r`nБэкап сохранён: $b", 'Готово', 'OK', 'Information')
    } catch {
        [System.Windows.Forms.MessageBox]::Show("Не удалось применить профиль: $($_.Exception.Message)", 'Ошибка', 'OK', 'Error')
    }
})

$btnRestore.Add_Click({
    $p = $txtPath.Text.Trim()
    if (-not (Test-GmodPath $p)) { [System.Windows.Forms.MessageBox]::Show("Сначала укажи корректную папку Garry's Mod.", 'Ошибка', 'OK', 'Error'); return }
    try {
        $b = Restore-LatestBackup $p
        Update-Status
        [System.Windows.Forms.MessageBox]::Show("Исходные autoexec.cfg и config.cfg восстановлены из:`r`n$b", 'Готово', 'OK', 'Information')
    } catch {
        [System.Windows.Forms.MessageBox]::Show("Не удалось восстановить: $($_.Exception.Message)", 'Ошибка', 'OK', 'Error')
    }
})

$btnOpenCfg.Add_Click({
    $p = $txtPath.Text.Trim()
    if (Test-GmodPath $p) { Start-Process explorer.exe (Join-Path $p 'garrysmod\cfg') }
    else { [System.Windows.Forms.MessageBox]::Show("Папка Garry's Mod не найдена.", 'Ошибка', 'OK', 'Error') }
})

$btnOpenBackup.Add_Click({
    if (-not (Test-Path $BackupRoot)) { New-Item -ItemType Directory -Path $BackupRoot -Force | Out-Null }
    Start-Process explorer.exe $BackupRoot
})

$btnOpenProfiles.Add_Click({
    if (Test-Path $ProfilesDir) { Start-Process explorer.exe $ProfilesDir }
    else { [System.Windows.Forms.MessageBox]::Show('Папка profiles не найдена рядом со скриптом.', 'Ошибка', 'OK', 'Error') }
})

# Первичное определение пути
$detected = Load-SavedPath
if (-not $detected) { $detected = Find-GmodPath }
if ($detected) { $txtPath.Text = $detected }
Update-Status

[void]$form.ShowDialog()
