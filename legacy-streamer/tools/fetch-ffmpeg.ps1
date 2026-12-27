[CmdletBinding()]
param(
    [string]$Destination = (Join-Path $PSScriptRoot '..\PicoCast\ffmpeg'),
    [string]$AssetName = 'ffmpeg-master-latest-win64-gpl.zip'
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$headers = @{
    'User-Agent' = 'PicoCast-ffmpeg-fetch'
    'Accept' = 'application/vnd.github+json'
}

# BtbN publishes Windows GPL builds with libx264 and the native AAC encoder.
# Pin AssetName/release after validating the exact binary on the target PC.
$release = Invoke-RestMethod `
    -Uri 'https://api.github.com/repos/BtbN/FFmpeg-Builds/releases/latest' `
    -Headers $headers
$asset = $release.assets | Where-Object { $_.name -eq $AssetName } | Select-Object -First 1
if ($null -eq $asset) {
    throw "Asset '$AssetName' was not found in the latest FFmpeg-Builds release."
}

$temp = Join-Path ([IO.Path]::GetTempPath()) ("PicoCast-ffmpeg-" + [guid]::NewGuid().ToString('N'))
$zip = "$temp.zip"
New-Item -ItemType Directory -Path $temp -Force | Out-Null
try {
    Write-Host "Downloading $($asset.name) ..."
    Invoke-WebRequest -Uri $asset.browser_download_url -OutFile $zip -Headers $headers
    Expand-Archive -Path $zip -DestinationPath $temp -Force

    $ffmpeg = Get-ChildItem -Path $temp -Filter 'ffmpeg.exe' -Recurse | Select-Object -First 1
    if ($null -eq $ffmpeg) {
        throw 'The archive does not contain ffmpeg.exe.'
    }
    $ffprobe = Get-ChildItem -Path $temp -Filter 'ffprobe.exe' -Recurse | Select-Object -First 1

    New-Item -ItemType Directory -Path $Destination -Force | Out-Null
    Copy-Item $ffmpeg.FullName (Join-Path $Destination 'ffmpeg.exe') -Force
    if ($null -ne $ffprobe) {
        Copy-Item $ffprobe.FullName (Join-Path $Destination 'ffprobe.exe') -Force
    }

    # Keep any license/readme files supplied in the archive beside the binary.
    $licenseDir = Join-Path $Destination 'licenses'
    New-Item -ItemType Directory -Path $licenseDir -Force | Out-Null
    Get-ChildItem -Path $temp -Recurse -File |
        Where-Object { $_.Name -match 'COPYING|LICENSE|README' } |
        Copy-Item -Destination $licenseDir -Force

    Write-Host "Installed: $(Join-Path $Destination 'ffmpeg.exe')"
    & (Join-Path $Destination 'ffmpeg.exe') -version | Select-Object -First 3
}
finally {
    Remove-Item -Path $temp, $zip -Recurse -Force -ErrorAction SilentlyContinue
}
