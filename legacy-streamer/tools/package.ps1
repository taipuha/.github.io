[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
& (Join-Path $root 'tools\build.cmd')
if ($LASTEXITCODE -ne 0) {
    throw 'Build failed.'
}

$build = Join-Path $root 'PicoCast\bin\x64\Release'
$dist = Join-Path $root 'dist\PicoCast'
if (Test-Path $dist) {
    Remove-Item $dist -Recurse -Force
}
New-Item -ItemType Directory -Path $dist -Force | Out-Null
Copy-Item (Join-Path $build '*') $dist -Recurse -Force
$zip = Join-Path $root 'dist\PicoCast-win64.zip'
if (Test-Path $zip) {
    Remove-Item $zip -Force
}
Compress-Archive -Path (Join-Path $dist '*') -DestinationPath $zip -Force
Write-Host "Package created: $zip"
