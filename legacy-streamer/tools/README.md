# Build and bundle tools

`fetch-ffmpeg.ps1` downloads a Windows x64 GPL FFmpeg build from the
`BtbN/FFmpeg-Builds` GitHub release, copies `ffmpeg.exe` (and `ffprobe.exe` when
present) into `PicoCast/ffmpeg`, and retains supplied license/readme files.
The binary is intentionally not committed to Git.

```powershell
cd legacy-streamer
powershell -ExecutionPolicy Bypass -File tools\fetch-ffmpeg.ps1
tools\build.cmd
```

For a reproducible release, pin the FFmpeg asset/version and record its SHA-256
hash in the release notes. The default asset is
`ffmpeg-master-latest-win64-gpl-shared.zip`; use `-AssetName` to select another
asset from the same release. The script also copies the shared build's DLLs so
`ffmpeg.exe` can run beside PicoCast. Verify that the selected build contains `libx264`, the
native `aac` encoder, FLV/MP4 muxers, RTMP, and Windows file/named-pipe support:

```cmd
ffmpeg.exe -hide_banner -encoders | findstr libx264
ffmpeg.exe -hide_banner -protocols | findstr /i "file pipe rtmp"
```

FFmpeg and x264 are separate projects with their own licenses. A GPL build
requires corresponding license/source-offer compliance when distributed. Keep
the archive's license files in the package; do not treat the original PicoCast
source as relicensing FFmpeg.

`package.ps1` builds Release x64, copies the executable and FFmpeg into
`dist/PicoCast`, and creates `dist/PicoCast-win64.zip`. Generated `bin`, `obj`,
`ffmpeg`, and `dist` directories are ignored by Git.
