@echo off
setlocal
cd /d "%~dp0.."

if not exist "PicoCast\ffmpeg\ffmpeg.exe" (
    echo FFmpeg is missing. Run: powershell -ExecutionPolicy Bypass -File tools\fetch-ffmpeg.ps1
    exit /b 1
)

set "MSBUILD=msbuild"
where msbuild >nul 2>nul
if errorlevel 1 (
    if exist "%ProgramFiles%\Microsoft Visual Studio\2022\Community\MSBuild\Current\Bin\MSBuild.exe" (
        set "MSBUILD=%ProgramFiles%\Microsoft Visual Studio\2022\Community\MSBuild\Current\Bin\MSBuild.exe"
    ) else if exist "%ProgramFiles%\Microsoft Visual Studio\2022\BuildTools\MSBuild\Current\Bin\MSBuild.exe" (
        set "MSBUILD=%ProgramFiles%\Microsoft Visual Studio\2022\BuildTools\MSBuild\Current\Bin\MSBuild.exe"
    ) else if exist "%ProgramFiles%\Microsoft Visual Studio\2022\Enterprise\MSBuild\Current\Bin\MSBuild.exe" (
        set "MSBUILD=%ProgramFiles%\Microsoft Visual Studio\2022\Enterprise\MSBuild\Current\Bin\MSBuild.exe"
    ) else if exist "%ProgramFiles%\Microsoft Visual Studio\2022\Professional\MSBuild\Current\Bin\MSBuild.exe" (
        set "MSBUILD=%ProgramFiles%\Microsoft Visual Studio\2022\Professional\MSBuild\Current\Bin\MSBuild.exe"
    ) else if exist "%ProgramFiles(x86)%\Microsoft Visual Studio\2022\Community\MSBuild\Current\Bin\MSBuild.exe" (
        set "MSBUILD=%ProgramFiles(x86)%\Microsoft Visual Studio\2022\Community\MSBuild\Current\Bin\MSBuild.exe"
    ) else if exist "%ProgramFiles(x86)%\Microsoft Visual Studio\2022\Enterprise\MSBuild\Current\Bin\MSBuild.exe" (
        set "MSBUILD=%ProgramFiles(x86)%\Microsoft Visual Studio\2022\Enterprise\MSBuild\Current\Bin\MSBuild.exe"
    ) else (
        echo MSBuild was not found. Install Visual Studio 2022 with the .NET desktop workload and .NET Framework 4.8 targeting pack.
        exit /b 1
    )
)

"%MSBUILD%" PicoCast.sln /t:Rebuild /p:Configuration=Release /p:Platform=x64 /m
if errorlevel 1 exit /b 1

copy /y "PicoCast\ffmpeg\ffmpeg.exe" "PicoCast\bin\x64\Release\ffmpeg.exe" >nul
if exist "PicoCast\ffmpeg\*.dll" copy /y "PicoCast\ffmpeg\*.dll" "PicoCast\bin\x64\Release\" >nul
if exist "PicoCast\ffmpeg\ffprobe.exe" copy /y "PicoCast\ffmpeg\ffprobe.exe" "PicoCast\bin\x64\Release\ffprobe.exe" >nul
if exist "PicoCast\ffmpeg\licenses" xcopy /e /i /y "PicoCast\ffmpeg\licenses" "PicoCast\bin\x64\Release\licenses" >nul

echo Built PicoCast\bin\x64\Release\PicoCast.exe with FFmpeg beside it.
endlocal
