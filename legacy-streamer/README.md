# PicoCast — lightweight Windows legacy streamer

PicoCast is a self-contained reference implementation of a small OBS-like
recorder/streamer for a legacy Windows PC. It is a native Win32/WASAPI/GDI
application hosted in **C# .NET Framework 4.8 WinForms**, with FFmpeg as the
software encoder. It has no Electron, Python, NAudio, managed FFmpeg wrapper,
or third-party UI dependency.

> **Hardware reality check.** A Pentium G2020, 4 GB DDR3, HD 4800 PC cannot be
> promised to sustain 1280x720/30 libx264 and keep the *combined* application +
> FFmpeg footprint below 80 MB. Those are acceptance targets, not facts that
> can be guaranteed in source code. This project keeps allocations and buffers
> bounded and provides lower-resolution/FPS profiles for benchmarking. A hard
> 80 MB total-process limit would require a C++ Win32/direct-libavcodec design,
> a smaller encoder configuration, and measurement of both processes.
>
> The screen backend in this version is the requested **optimized GDI fallback**,
> not a DXGI implementation. GDI can return black frames for full-screen
> DirectX, hardware overlays, and some protected windows. Reliable game capture
> on such a driver requires a DXGI-capable path/driver or a different capture
> backend.

## Features

- Minimalist dark WinForms UI with scenes and sources.
- Built-in Russian and English interface localization. Russian is the default for
  new settings; choose **Settings → Language** to switch languages. Changing the
  language rebuilds the visible UI immediately and is saved with the settings.
- Screen capture, Win32 window capture (`HWND` picker), cached static images,
  and desktop/microphone audio sources.
- Optional preview. With preview off and no active output, capture is suspended;
  with recording/streaming active, preview can be switched off without stopping
  encoding.
- Desktop loopback and microphone WASAPI capture, volume sliders, and segmented
  -60..0 dB peak meters. Live meters also run in preview-only mode; starting an
  output attaches the pipe writer without restarting audio capture.
- Recording to MP4 and one active RTMP/RTMPS stream at a time (Twitch/YouTube
  style FLV output).
- Named output profiles, CRF recording / bounded CBR streaming, and editable
  resolution/FPS for low-end fallback profiles.
- Global **F9** record, **F10** stream, and **F11** preview hotkeys through
  `RegisterHotKey`/`WM_HOTKEY`, including while minimized.
- Dedicated capture, WASAPI, audio-mixer, and FFmpeg encoder processes/threads.
  The application and encoder threads use above-normal priority where permitted.
- Top-down native DIB frame storage and direct `WriteFile` pipe pushes. The
  normal video path does not allocate a managed frame array per frame.

## Project structure

```text
legacy-streamer/
├── PicoCast.sln
├── PicoCast/
│   ├── PicoCast.csproj             # .NET Framework 4.8, x64, no NuGet packages
│   ├── App.config                  # workstation GC / .NET 4.8 runtime
│   ├── Program.cs                  # startup and ABOVE_NORMAL priority
│   ├── Models.cs                   # scenes, sources, settings, output profiles
│   ├── Localization.cs             # built-in English/Russian UI strings
│   ├── SettingsStore.cs            # XML settings persistence
│   ├── AppController.cs            # scene/output lifecycle controller
│   ├── MainForm.cs                 # dark UI and UI/controller event wiring
│   ├── Capture/
│   │   ├── NativeMethods.cs         # Win32/GDI declarations
│   │   ├── FrameBuffer.cs           # top-down DIB, native preview copies
│   │   ├── GdiCapturer.cs           # screen/window/image capture backend
│   │   └── CaptureEngine.cs         # scene snapshots and capture thread
│   ├── Audio/
│   │   ├── WasapiInterop.cs         # WASAPI COM interfaces and mix-format parsing
│   │   ├── WasapiCapture.cs         # one COM apartment/capture thread per device
│   │   ├── PcmResampler.cs          # PCM -> stereo -> 48 kHz conversion
│   │   ├── AudioChannel.cs          # bounded two-second PCM rings
│   │   └── AudioMixer.cs            # fixed-rate mix, volumes, dB peaks
│   ├── Encoding/
│   │   └── FfmpegPipe.cs            # FFmpeg process and two named pipes
│   ├── Hotkeys/GlobalHotkeys.cs
│   └── UI/                          # settings, window picker, source editor, meter
└── tools/
    ├── fetch-ffmpeg.ps1             # download/bundle Windows x64 FFmpeg
    ├── build.cmd                    # Release x64 MSBuild + FFmpeg copy
    ├── package.ps1                  # dist folder and ZIP
    └── README.md                    # FFmpeg/license notes
```

## Data flow

```text
GDI screen/window/image
        |
        v
FrameBuffer (top-down BGR24 DIB) ----> video named pipe ----
                                                        |
WASAPI loopback/mic -> PCM conversion/resampling ->     |-> ffmpeg.exe
        |                                                 |   libx264 + AAC
        v                                                 |   MP4 or RTMP/FLV
48 kHz stereo mixer (pinned buffer) ----> audio pipe -----+
```

One FFmpeg stdin cannot carry two independent raw streams. PicoCast therefore
uses two Windows named pipes, one for video and one for audio. Pipe names are
unique per output and are never written to disk. FFmpeg receives explicit raw
input formats, so it does not need to probe the pipes. Each producer connects on
its own thread. A normal stop joins both producers, closes the inputs for a clean
EOF, and lets FFmpeg flush before exit; a stuck producer triggers cancellation.

## Default encoding profile

| Setting | Default |
|---|---|
| Video | 1280x720, 30 FPS, BGR24 pipe input |
| Encoder | `libx264` |
| Preset / tune | `ultrafast` / `zerolatency` |
| Output pixels | `yuv420p` |
| Recording rate control | CRF 24 |
| Streaming rate control | CBR 3000 kbps, maxrate 3000 kbps, bufsize 6000 kbps |
| Audio | 48 kHz stereo PCM pipe input, AAC 96 kbps output |
| Encoder threads | 2 |
| Preview | Off at startup |

The settings dialog deliberately retains `ultrafast`, `zerolatency`, and
`yuv420p`; it allows resolution, frame rate, CRF/CBR, and bitrates to be changed
for benchmarking. Even dimensions are required by `yuv420p`.

## Build on Windows

### Prerequisites

1. Windows 10 x64 (the target build is Windows 10 Pro 19045).
2. Visual Studio 2022 with **.NET desktop development** and the **.NET Framework
   4.8 Developer Pack** targeting pack. The Build Tools workload is sufficient.
3. PowerShell 5.1 or later and internet access for the one-time FFmpeg download.
4. FFmpeg with `libx264`, native `aac`, MP4/FLV, RTMP, and Windows file/pipe
   support. The fetch script uses a Windows x64 GPL build.

### Visual Studio

1. Open `PicoCast.sln`.
2. Select **Release** and **x64**.
3. Build the solution. The output is
   `PicoCast/bin/x64/Release/PicoCast.exe`.
4. Run `tools/fetch-ffmpeg.ps1`, then copy `PicoCast/ffmpeg/ffmpeg.exe` beside
   `PicoCast.exe`, or select its full path in PicoCast **Settings**.
5. Set the recordings folder and, for streaming, an `rtmp://` or `rtmps://` URL.
   Keep the stream key private; FFmpeg error text can contain the output URL.

### Command line

From a Visual Studio Developer Command Prompt:

```cmd
cd legacy-streamer
powershell -ExecutionPolicy Bypass -File tools\fetch-ffmpeg.ps1
tools\build.cmd
```

`build.cmd` finds MSBuild on PATH or in a standard Visual Studio 2022 location,
builds `PicoCast.sln`, and copies FFmpeg next to the executable. The equivalent
MSBuild command is:

```cmd
msbuild PicoCast.sln /t:Rebuild /p:Configuration=Release /p:Platform=x64 /m
copy /y PicoCast\ffmpeg\ffmpeg.exe PicoCast\bin\x64\Release\ffmpeg.exe
```

Use Visual Studio's MSBuild for this old-style .NET Framework project. A bare
`dotnet build` is not a substitute for the .NET Framework 4.8 targeting pack and
Windows desktop reference assemblies. `dotnet msbuild` can work in a correctly
configured Windows VS/SDK environment, but it is not the recommended first path.

To make a redistributable folder and ZIP:

```powershell
powershell -ExecutionPolicy Bypass -File tools\package.ps1
```

The result is `dist/PicoCast-win64.zip`. FFmpeg and its license files are bundled
there, not committed to Git. See `tools/README.md` for license compliance.

## FFmpeg pipe contract

The generated command is equivalent to this example (the application substitutes
unique pipe names and quotes arguments):

```cmd
ffmpeg -nostdin -hide_banner -loglevel warning -y ^
  -f rawvideo -pixel_format bgr24 -video_size 1280x720 -framerate 30 ^
  -seekable 0 -i "\\.\pipe\PicoCast_video" ^
  -f s16le -ar 48000 -ac 2 -seekable 0 -i "\\.\pipe\PicoCast_audio" ^
  -map 0:v:0 -map 1:a:0 ^
  -c:v libx264 -preset ultrafast -tune zerolatency -pix_fmt yuv420p ^
  -r 30 -vsync cfr -threads 2 -crf 24 ^
  -c:a aac -b:a 96k -ar 48000 -ac 2 ^
  -f mp4 -movflags +faststart recording.mp4
```

For RTMP, the output options use `-b:v 3000k -maxrate 3000k -bufsize 6000k` and
`-f flv` instead of the MP4 muxer. If a build rejects `-seekable` or a named
pipe, use a standard full Windows FFmpeg build rather than a minimal custom
build; the application reports FFmpeg's stderr instead of hiding it.

## Validation on the target PC

This repository was developed in a Linux sandbox, so Windows compilation,
WASAPI, GDI, RTMP, and actual hardware performance still require validation on
the target machine.

1. Run `ffmpeg.exe -version` and confirm `libx264` and `aac` are present.
2. Record a 30-second test with preview off. Check the MP4 with `ffprobe` for
   1280x720, 30 FPS, H.264, yuv420p, and AAC audio.
3. Watch FFmpeg's speed and dropped-frame behavior. If 720p30 is not sustainable,
   create a profile such as 960x540/15 or 640x360/15; do not assume the default
   will fit the CPU.
4. Measure **both** `PicoCast.exe` and `ffmpeg.exe` working sets with Process
   Explorer/Task Manager while recording. The 80 MB requirement must specify
   whether it includes the encoder process; this implementation does not hide
   FFmpeg's memory.
5. Toggle preview repeatedly while recording and verify that encoding continues.
   With preview on and no output, verify that the audio meters move without
   creating an output. With preview off and no output, verify that capture and
   audio threads are suspended.
6. Test F9/F10/F11 while minimized and in a full-screen game. Some secure
   desktops/UWP windows can still prevent global input or capture.
7. Test desktop loopback and microphone independently, including a device whose
   mix format is float, 24-bit PCM, mono, or multichannel.
8. Test window capture on ordinary Win32 windows. Full-screen DirectX content
   may require the DXGI limitation described above.

## Known boundaries

- One output is active at a time. Simultaneous recording and streaming would
  require a second encoder or explicit frame/audio fan-out and more memory.
- The GDI backend uses the low-cost `COLORONADIB` stretch for screen/window
  sources and GDI+ Bilinear for static images. It is not a shader-based DXGI
  bilinear scaler; `HALFTONE` can be selected in `FrameBuffer.Blit` for slower,
  higher-quality GDI scaling.
- WinForms, GDI+, WASAPI COM, and FFmpeg can allocate internally. “Zero GC in
  the recording loop” is an design goal for PicoCast's own frame/audio buffers,
  not a guarantee about every framework or native dependency.
- Above-normal process priority can make the legacy PC less responsive. Change
  it to normal priority in `Program.cs` if the desktop stutters.
- GDI capture is not a substitute for DXGI on protected/full-screen DirectX
  content. No hardware encoder is used because the HD 4800 has neither NVENC nor
  AMD AMF support.
