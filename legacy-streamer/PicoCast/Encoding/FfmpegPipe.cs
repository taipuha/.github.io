using System;
using System.Collections.Generic;
using System.ComponentModel;
using System.Diagnostics;
using System.IO;
using System.IO.Pipes;
using System.Runtime.InteropServices;
using System.Text;
using Microsoft.Win32.SafeHandles;

namespace PicoCast.Encoding
{
    /// <summary>
    /// Hosts one FFmpeg process and two independent Windows named pipes:
    /// raw BGR24 video and signed 16-bit 48 kHz stereo audio.
    /// </summary>
    public sealed class FfmpegPipe : IDisposable
    {
        private readonly string _ffmpegPath;
        private readonly OutputProfile _profile;
        private readonly string _output;
        private readonly bool _streaming;
        private readonly object _sync;
        private readonly object _errorSync;
        private readonly object _videoWriteSync;
        private readonly object _audioWriteSync;
        private readonly StringBuilder _errorLog;
        private Process _process;
        private NamedPipeServerStream _videoPipe;
        private NamedPipeServerStream _audioPipe;
        private string _videoPipeName;
        private string _audioPipeName;
        private volatile bool _connected;
        private volatile bool _videoConnected;
        private volatile bool _audioConnected;
        private volatile bool _closing;
        private bool _disposed;

        public FfmpegPipe(string ffmpegPath, OutputProfile profile, string output, bool streaming)
        {
            if (string.IsNullOrWhiteSpace(ffmpegPath))
                throw new ArgumentException("An FFmpeg executable path is required.", "ffmpegPath");
            if (profile == null)
                throw new ArgumentNullException("profile");
            if (string.IsNullOrWhiteSpace(output))
                throw new ArgumentException("An output path or RTMP URL is required.", "output");
            profile.Validate();
            _ffmpegPath = ResolveFfmpegPath(ffmpegPath);
            _profile = profile.Clone();
            _output = output;
            _streaming = streaming;
            _sync = new object();
            _errorSync = new object();
            _videoWriteSync = new object();
            _audioWriteSync = new object();
            _errorLog = new StringBuilder();
        }

        public event Action<string> Error;

        public bool IsStarted { get { return _connected && !_closing; } }

        public string LastError
        {
            get
            {
                lock (_errorSync)
                {
                    return _errorLog.ToString();
                }
            }
        }

        public static string ResolveFfmpegPath(string configuredPath)
        {
            if (!string.IsNullOrWhiteSpace(configuredPath) && File.Exists(configuredPath))
                return Path.GetFullPath(configuredPath);

            string besideApplication = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "ffmpeg.exe");
            if (File.Exists(besideApplication))
                return besideApplication;

            // Let CreateProcess search PATH for a bare ffmpeg.exe name. A full
            // path which does not exist is reported by Process.Start below.
            return configuredPath;
        }

        public void Start()
        {
            lock (_sync)
            {
                if (_disposed)
                    throw new ObjectDisposedException("FfmpegPipe");
                if (_process != null)
                    throw new InvalidOperationException("This FFmpeg pipe has already been started.");
                _closing = false;
                _connected = false;
                _videoConnected = false;
                _audioConnected = false;
                _videoPipeName = NewPipeName("v");
                _audioPipeName = NewPipeName("a");
                _videoPipe = CreatePipe(_videoPipeName);
                try
                {
                    _audioPipe = CreatePipe(_audioPipeName);
                }
                catch
                {
                    CloseInputs();
                    throw;
                }

                try
                {
                    ProcessStartInfo startInfo = new ProcessStartInfo();
                    startInfo.FileName = _ffmpegPath;
                    startInfo.Arguments = BuildArguments();
                    startInfo.UseShellExecute = false;
                    startInfo.CreateNoWindow = true;
                    startInfo.RedirectStandardError = true;
                    startInfo.RedirectStandardOutput = false;

                    _process = new Process();
                    _process.StartInfo = startInfo;
                    _process.EnableRaisingEvents = true;
                    _process.ErrorDataReceived += OnErrorDataReceived;
                    _process.Exited += OnProcessExited;
                    if (!_process.Start())
                        throw new InvalidOperationException("Process.Start returned false for FFmpeg.");
                    try
                    {
                        _process.PriorityClass = ProcessPriorityClass.AboveNormal;
                    }
                    catch { }
                    _process.BeginErrorReadLine();

                    // Producers connect lazily on their own threads. Waiting for
                    // both connections here could deadlock if FFmpeg probes one
                    // input before it opens the other input.
                    _connected = true;
                }
                catch (Exception ex)
                {
                    _closing = true;
                    CloseInputs();
                    AbortProcess();
                    string detail = LastError;
                    if (!string.IsNullOrWhiteSpace(detail))
                        detail = "\n\nFFmpeg: " + detail;
                    throw new InvalidOperationException(
                        "Could not start FFmpeg. Check the executable, codecs, and input pipes." + detail,
                        ex);
                }
            }
        }

        public void WriteVideo(IntPtr pixels, int stride, int width, int height)
        {
            if (pixels == IntPtr.Zero)
                throw new ArgumentException("Pixel pointer is null.", "pixels");
            int packedStride = checked(width * 3);
            if (stride < packedStride)
                throw new ArgumentException("DIB stride is smaller than a packed row.", "stride");

            lock (_videoWriteSync)
            {
                EnsureConnected();
                EnsureVideoConnected();
                SafeFileHandle handle = _videoPipe.SafeFileHandle;
                bool added = false;
                handle.DangerousAddRef(ref added);
                try
                {
                    IntPtr nativeHandle = handle.DangerousGetHandle();
                    if (stride == packedStride)
                    {
                        // The normal 1280x720 DIB is already packed: one
                        // contiguous native write per frame, not 720 syscalls.
                        WriteNative(nativeHandle, pixels, checked(packedStride * height));
                    }
                    else
                    {
                        for (int y = 0; y < height; y++)
                            WriteNative(nativeHandle, IntPtr.Add(pixels, y * stride), packedStride);
                    }
                }
                finally
                {
                    if (added)
                        handle.DangerousRelease();
                }
            }
        }

        public void WriteAudio(IntPtr pcm, int byteCount)
        {
            if (pcm == IntPtr.Zero || byteCount <= 0)
                return;
            lock (_audioWriteSync)
            {
                EnsureConnected();
                EnsureAudioConnected();
                SafeFileHandle handle = _audioPipe.SafeFileHandle;
                bool added = false;
                handle.DangerousAddRef(ref added);
                try
                {
                    WriteNative(handle.DangerousGetHandle(), pcm, byteCount);
                }
                finally
                {
                    if (added)
                        handle.DangerousRelease();
                }
            }
        }

        private void EnsureVideoConnected()
        {
            if (_videoConnected)
                return;
            NamedPipeServerStream pipe = _videoPipe;
            if (pipe == null)
                throw new IOException("The FFmpeg video pipe is unavailable.");
            pipe.WaitForConnection();
            if (_closing)
                throw new IOException("The FFmpeg video pipe was closed while connecting.");
            _videoConnected = true;
        }

        private void EnsureAudioConnected()
        {
            if (_audioConnected)
                return;
            NamedPipeServerStream pipe = _audioPipe;
            if (pipe == null)
                throw new IOException("The FFmpeg audio pipe is unavailable.");
            pipe.WaitForConnection();
            if (_closing)
                throw new IOException("The FFmpeg audio pipe was closed while connecting.");
            _audioConnected = true;
        }

        private void EnsureConnected()
        {
            if (!_connected || _closing || _videoPipe == null || _audioPipe == null)
                throw new IOException("The FFmpeg input pipe is not connected.");
        }

        private static void WriteNative(IntPtr handle, IntPtr buffer, int byteCount)
        {
            int offset = 0;
            while (offset < byteCount)
            {
                uint written;
                bool success = WriteFile(
                    handle,
                    IntPtr.Add(buffer, offset),
                    (uint)(byteCount - offset),
                    out written,
                    IntPtr.Zero);
                if (!success)
                {
                    int error = Marshal.GetLastWin32Error();
                    throw new IOException(
                        "FFmpeg pipe write failed: " + new Win32Exception(error).Message,
                        new Win32Exception(error));
                }
                if (written == 0)
                    throw new IOException("FFmpeg pipe write made no progress.");
                offset += (int)written;
            }
        }

        public void CloseInputs()
        {
            lock (_sync)
            {
                _closing = true;
                _connected = false;
                _videoConnected = false;
                _audioConnected = false;
                CancelPipe(_videoPipe);
                CancelPipe(_audioPipe);
                if (_videoPipe != null)
                {
                    _videoPipe.Dispose();
                    _videoPipe = null;
                }
                if (_audioPipe != null)
                {
                    _audioPipe.Dispose();
                    _audioPipe = null;
                }
            }
        }

        public void Complete()
        {
            CloseInputs();
            Process process;
            lock (_sync)
            {
                process = _process;
            }
            if (process == null)
                return;
            try
            {
                bool exited = process.HasExited;
                if (!exited && process.WaitForExit(10000))
                    exited = true;
                if (!exited)
                {
                    process.Kill();
                    if (!process.WaitForExit(2000))
                        throw new TimeoutException("FFmpeg did not exit after being killed.");
                }
                process.WaitForExit();
            }
            catch (InvalidOperationException) { }
            finally
            {
                lock (_sync)
                {
                    if (_process == process)
                        _process = null;
                    if (process != null)
                        process.Dispose();
                }
            }
        }

        public void Abort()
        {
            _closing = true;
            _connected = false;
            CloseInputs();
            AbortProcess();
        }

        private void AbortProcess()
        {
            Process process;
            lock (_sync)
            {
                process = _process;
            }
            if (process == null)
                return;
            try
            {
                if (!process.HasExited)
                {
                    process.Kill();
                    process.WaitForExit(2000);
                }
            }
            catch { }
            finally
            {
                lock (_sync)
                {
                    if (_process == process)
                        _process = null;
                    process.Dispose();
                }
            }
        }

        private string BuildArguments()
        {
            List<string> arguments = new List<string>();
            arguments.Add("-nostdin");
            arguments.Add("-hide_banner");
            arguments.Add("-loglevel");
            arguments.Add("warning");
            arguments.Add("-y");

            arguments.Add("-f");
            arguments.Add("rawvideo");
            arguments.Add("-pixel_format");
            arguments.Add("bgr24");
            arguments.Add("-video_size");
            arguments.Add(_profile.Width + "x" + _profile.Height);
            arguments.Add("-framerate");
            arguments.Add(_profile.FrameRate.ToString());
            arguments.Add("-seekable");
            arguments.Add("0");
            arguments.Add("-i");
            arguments.Add(PipePath(_videoPipeName));

            arguments.Add("-f");
            arguments.Add("s16le");
            arguments.Add("-ar");
            arguments.Add("48000");
            arguments.Add("-ac");
            arguments.Add("2");
            arguments.Add("-seekable");
            arguments.Add("0");
            arguments.Add("-i");
            arguments.Add(PipePath(_audioPipeName));

            arguments.Add("-map");
            arguments.Add("0:v:0");
            arguments.Add("-map");
            arguments.Add("1:a:0");
            arguments.Add("-c:v");
            arguments.Add("libx264");
            arguments.Add("-preset");
            arguments.Add(_profile.Preset);
            arguments.Add("-tune");
            arguments.Add(_profile.Tune);
            arguments.Add("-pix_fmt");
            arguments.Add(_profile.PixelFormat);
            arguments.Add("-r");
            arguments.Add(_profile.FrameRate.ToString());
            arguments.Add("-vsync");
            arguments.Add("cfr");
            arguments.Add("-threads");
            arguments.Add("2");

            // Recordings default to CRF; RTMP outputs always use bounded CBR,
            // which is the interoperable choice for Twitch and YouTube.
            if (_profile.RateControl == "CRF" && !_streaming)
            {
                arguments.Add("-crf");
                arguments.Add(_profile.Crf.ToString());
            }
            else
            {
                arguments.Add("-b:v");
                arguments.Add(_profile.VideoBitrateKbps + "k");
                arguments.Add("-maxrate");
                arguments.Add(_profile.VideoBitrateKbps + "k");
                arguments.Add("-bufsize");
                arguments.Add((_profile.VideoBitrateKbps * 2) + "k");
            }

            arguments.Add("-c:a");
            arguments.Add("aac");
            arguments.Add("-b:a");
            arguments.Add(_profile.AudioBitrateKbps + "k");
            arguments.Add("-ar");
            arguments.Add("48000");
            arguments.Add("-ac");
            arguments.Add("2");

            if (_streaming)
            {
                arguments.Add("-f");
                arguments.Add("flv");
                arguments.Add(_output);
            }
            else
            {
                arguments.Add("-f");
                arguments.Add("mp4");
                arguments.Add("-movflags");
                arguments.Add("+faststart");
                arguments.Add(_output);
            }

            List<string> quoted = new List<string>(arguments.Count);
            foreach (string argument in arguments)
                quoted.Add(QuoteWindowsArgument(argument));
            return string.Join(" ", quoted.ToArray());
        }

        private static NamedPipeServerStream CreatePipe(string name)
        {
            return new NamedPipeServerStream(
                name,
                PipeDirection.Out,
                1,
                PipeTransmissionMode.Byte,
                // WriteFile below is synchronous and supplies a null OVERLAPPED
                // pointer. Independent writer threads provide stream isolation.
                PipeOptions.None,
                64 * 1024,
                64 * 1024);
        }

        private static string NewPipeName(string suffix)
        {
            return "PicoCast_" + Guid.NewGuid().ToString("N") + "_" + suffix;
        }

        private static string PipePath(string name)
        {
            return "\\\\.\\pipe\\" + name;
        }

        private static string QuoteWindowsArgument(string value)
        {
            if (value == null)
                return "\"\"";
            StringBuilder result = new StringBuilder();
            result.Append('"');
            int backslashes = 0;
            foreach (char character in value)
            {
                if (character == '\\')
                {
                    backslashes++;
                }
                else if (character == '"')
                {
                    result.Append('\\', backslashes * 2 + 1);
                    result.Append('"');
                    backslashes = 0;
                }
                else
                {
                    result.Append('\\', backslashes);
                    result.Append(character);
                    backslashes = 0;
                }
            }
            result.Append('\\', backslashes * 2);
            result.Append('"');
            return result.ToString();
        }

        private void OnErrorDataReceived(object sender, DataReceivedEventArgs e)
        {
            if (e.Data == null)
                return;
            lock (_errorSync)
            {
                if (_errorLog.Length < 16000)
                    _errorLog.AppendLine(e.Data);
            }
        }

        private void OnProcessExited(object sender, EventArgs e)
        {
            if (_closing || _process == null)
                return;
            try
            {
                if (_process.ExitCode != 0)
                    ReportError("FFmpeg exited with code " + _process.ExitCode + ". " + LastError);
            }
            catch { }
        }

        private void ReportError(string message)
        {
            Action<string> handler = Error;
            if (handler != null)
                handler(message);
        }

        private static void CancelPipe(NamedPipeServerStream pipe)
        {
            if (pipe == null)
                return;
            try
            {
                CancelIoEx(pipe.SafeFileHandle.DangerousGetHandle(), IntPtr.Zero);
            }
            catch { }
        }

        public void Dispose()
        {
            if (_disposed)
                return;
            Abort();
            _disposed = true;
        }

        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern bool WriteFile(
            IntPtr file,
            IntPtr buffer,
            uint bytesToWrite,
            out uint bytesWritten,
            IntPtr overlapped);

        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern bool CancelIoEx(IntPtr file, IntPtr overlapped);
    }
}
