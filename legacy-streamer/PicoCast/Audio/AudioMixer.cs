using System;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Threading;

namespace PicoCast.Audio
{
    /// <summary>Fixed-rate stereo mixer and peak-meter provider.</summary>
    internal sealed class AudioMixer : IDisposable
    {
        private const int FramesPerBlock = 480; // 10 ms at 48 kHz
        private readonly AudioChannel _desktop;
        private readonly AudioChannel _microphone;
        private readonly WasapiCapture _desktopCapture;
        private readonly WasapiCapture _microphoneCapture;
        private readonly object _lifecycleSync;
        private readonly object _captureSync;
        private readonly byte[] _mixBuffer;
        private readonly byte[] _desktopBuffer;
        private readonly byte[] _microphoneBuffer;
        private GCHandle _mixPin;
        private Thread _thread;
        private volatile bool _running;
        private Action<IntPtr, int> _writer;
        private int _desktopVolumeMilli = 800;
        private int _microphoneVolumeMilli = 900;
        private int _desktopPeakDbMilli = -60000;
        private int _microphonePeakDbMilli = -60000;
        private bool _disposed;

        public AudioMixer()
        {
            _lifecycleSync = new object();
            _captureSync = new object();
            _desktop = new AudioChannel(true);
            _microphone = new AudioChannel(true);
            _desktopCapture = new WasapiCapture(AudioKind.Desktop, _desktop, OnCaptureError);
            _microphoneCapture = new WasapiCapture(AudioKind.Microphone, _microphone, OnCaptureError);
            _mixBuffer = new byte[FramesPerBlock * 2 * 2];
            _desktopBuffer = new byte[_mixBuffer.Length];
            _microphoneBuffer = new byte[_mixBuffer.Length];
        }

        public event Action<string> Error;
        public event Action<string> FatalError;

        public bool IsRunning { get { return _running; } }

        public float DesktopVolume
        {
            get { return Interlocked.CompareExchange(ref _desktopVolumeMilli, 0, 0) / 1000.0f; }
            set { Interlocked.Exchange(ref _desktopVolumeMilli, ToMilli(value)); }
        }

        public float MicrophoneVolume
        {
            get { return Interlocked.CompareExchange(ref _microphoneVolumeMilli, 0, 0) / 1000.0f; }
            set { Interlocked.Exchange(ref _microphoneVolumeMilli, ToMilli(value)); }
        }

        public float DesktopPeakDb
        {
            get { return Interlocked.CompareExchange(ref _desktopPeakDbMilli, 0, 0) / 1000.0f; }
        }

        public float MicrophonePeakDb
        {
            get { return Interlocked.CompareExchange(ref _microphonePeakDbMilli, 0, 0) / 1000.0f; }
        }

        public void SetChannelEnabled(AudioKind kind, bool enabled)
        {
            AudioChannel channel = kind == AudioKind.Desktop ? _desktop : _microphone;
            channel.Enabled = enabled;
            lock (_captureSync)
            {
                if (!_running)
                    return;
                WasapiCapture capture = kind == AudioKind.Desktop ? _desktopCapture : _microphoneCapture;
                if (enabled)
                {
                    if (!capture.IsRunning)
                        capture.Start();
                }
                else
                {
                    capture.Stop();
                }
            }
        }

        public void Start(Action<IntPtr, int> writer)
        {
            lock (_lifecycleSync)
            {
                if (_disposed)
                    throw new ObjectDisposedException("AudioMixer");
                // Preview can start the mixer with a null writer. Starting an
                // output later attaches its pipe without restarting capture.
                _writer = writer;
                if (!_running)
                {
                    if (_thread != null && _thread.IsAlive)
                    {
                        _thread.Join();
                        _thread = null;
                    }
                    _mixPin = GCHandle.Alloc(_mixBuffer, GCHandleType.Pinned);
                    _running = true;
                    _thread = new Thread(MixerLoop);
                    _thread.IsBackground = true;
                    _thread.Name = "PicoCast audio mixer";
                    _thread.Priority = ThreadPriority.AboveNormal;
                    _thread.Start();
                }
            }

            lock (_captureSync)
            {
                if (_desktop.Enabled && !_desktopCapture.IsRunning)
                    _desktopCapture.Start();
                if (_microphone.Enabled && !_microphoneCapture.IsRunning)
                    _microphoneCapture.Start();
            }
        }

        public void RequestStop()
        {
            _running = false;
            lock (_captureSync)
            {
                _desktopCapture.RequestStop();
                _microphoneCapture.RequestStop();
            }
        }

        public void Join()
        {
            Join(Timeout.Infinite);
        }

        public bool Join(int milliseconds)
        {
            Thread thread;
            lock (_lifecycleSync)
            {
                thread = _thread;
            }
            bool joined = thread == null || thread == Thread.CurrentThread || thread.Join(milliseconds);
            if (joined)
            {
                lock (_lifecycleSync)
                {
                    if (_thread == thread)
                        _thread = null;
                }
            }
            return joined;
        }

        public void Stop()
        {
            RequestStop();
            lock (_captureSync)
            {
                _desktopCapture.Stop();
                _microphoneCapture.Stop();
            }
            Join();
            _desktop.Clear();
            _microphone.Clear();
            lock (_lifecycleSync)
            {
                _writer = null;
                if (_mixPin.IsAllocated)
                    _mixPin.Free();
            }
            Interlocked.Exchange(ref _desktopPeakDbMilli, -60000);
            Interlocked.Exchange(ref _microphonePeakDbMilli, -60000);
        }

        private void MixerLoop()
        {
            double ticksPerBlock = Stopwatch.Frequency / 100.0;
            long nextBlock = Stopwatch.GetTimestamp();
            while (_running)
            {
                try
                {
                    _desktop.Read(_desktopBuffer, 0, FramesPerBlock);
                    _microphone.Read(_microphoneBuffer, 0, FramesPerBlock);
                    MixBlock();

                    Action<IntPtr, int> writer = _writer;
                    if (writer != null && _running)
                        writer(_mixPin.AddrOfPinnedObject(), _mixBuffer.Length);
                }
                catch (Exception ex)
                {
                    if (_running && FatalError != null)
                        FatalError("Audio mixer/pipe: " + ex.Message);
                    _running = false;
                    break;
                }

                nextBlock += (long)ticksPerBlock;
                long now = Stopwatch.GetTimestamp();
                long remaining = nextBlock - now;
                if (remaining > 0)
                {
                    long milliseconds = remaining * 1000 / Stopwatch.Frequency;
                    if (milliseconds > 0)
                        Thread.Sleep((int)milliseconds);
                    else
                        Thread.Sleep(1);
                }
                else
                {
                    nextBlock = now;
                }
            }
        }

        private void MixBlock()
        {
            int desktopVolume = Interlocked.CompareExchange(ref _desktopVolumeMilli, 0, 0);
            int microphoneVolume = Interlocked.CompareExchange(ref _microphoneVolumeMilli, 0, 0);
            int desktopPeak = 0;
            int microphonePeak = 0;

            for (int offset = 0; offset < _mixBuffer.Length; offset += 2)
            {
                int desktop = ReadInt16(_desktopBuffer, offset);
                int microphone = ReadInt16(_microphoneBuffer, offset);
                int desktopScaled = (int)(desktop * (desktopVolume / 1000.0));
                int microphoneScaled = (int)(microphone * (microphoneVolume / 1000.0));
                desktopPeak = Math.Max(desktopPeak, Math.Abs(desktopScaled));
                microphonePeak = Math.Max(microphonePeak, Math.Abs(microphoneScaled));
                int mixed = desktopScaled + microphoneScaled;
                if (mixed > short.MaxValue) mixed = short.MaxValue;
                if (mixed < short.MinValue) mixed = short.MinValue;
                WriteInt16(_mixBuffer, offset, mixed);
            }

            PublishPeak(ref _desktopPeakDbMilli, desktopPeak);
            PublishPeak(ref _microphonePeakDbMilli, microphonePeak);
        }

        private static void PublishPeak(ref int destination, int peak)
        {
            double db = peak <= 0 ? -60.0 : 20.0 * Math.Log10(peak / 32768.0);
            if (db < -60.0) db = -60.0;
            if (db > 0.0) db = 0.0;
            Interlocked.Exchange(ref destination, (int)Math.Round(db * 1000.0));
        }

        private static int ToMilli(float value)
        {
            if (float.IsNaN(value)) value = 0;
            if (value < 0) value = 0;
            if (value > 2) value = 2;
            return (int)Math.Round(value * 1000.0);
        }

        private static int ReadInt16(byte[] buffer, int offset)
        {
            return (short)(buffer[offset] | (buffer[offset + 1] << 8));
        }

        private static void WriteInt16(byte[] buffer, int offset, int value)
        {
            buffer[offset] = (byte)(value & 0xff);
            buffer[offset + 1] = (byte)((value >> 8) & 0xff);
        }

        private void OnCaptureError(string message)
        {
            Action<string> handler = Error;
            if (handler != null)
                handler(message);
        }

        public void Dispose()
        {
            if (_disposed)
                return;
            Stop();
            _disposed = true;
        }
    }
}
