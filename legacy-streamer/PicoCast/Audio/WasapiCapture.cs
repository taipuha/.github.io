using System;
using System.Runtime.InteropServices;
using System.Threading;

namespace PicoCast.Audio
{
    /// <summary>One dedicated WASAPI capture thread and its COM apartment.</summary>
    internal sealed class WasapiCapture
    {
        private readonly AudioKind _kind;
        private readonly AudioChannel _channel;
        private readonly Action<string> _errorHandler;
        private readonly object _lifecycleSync;
        private Thread _thread;
        private volatile bool _running;
        private IMMDeviceEnumerator _enumerator;
        private IMMDevice _device;
        private IAudioClient _client;
        private IAudioCaptureClient _captureClient;
        private WasapiFormat _format;
        private byte[] _nativeBuffer;
        private bool _comInitialized;

        public WasapiCapture(AudioKind kind, AudioChannel channel, Action<string> errorHandler)
        {
            _kind = kind;
            _channel = channel;
            _errorHandler = errorHandler;
            _lifecycleSync = new object();
        }

        public bool IsRunning { get { return _running; } }

        public void Start()
        {
            lock (_lifecycleSync)
            {
                if (_running)
                    return;
                if (_thread != null && _thread.IsAlive)
                {
                    _thread.Join();
                    _thread = null;
                }
                _running = true;
                _thread = new Thread(Run);
                _thread.IsBackground = true;
                _thread.Name = _kind == AudioKind.Desktop ? "PicoCast WASAPI desktop" : "PicoCast WASAPI mic";
                _thread.Priority = ThreadPriority.AboveNormal;
                _thread.Start();
            }
        }

        public void RequestStop()
        {
            _running = false;
        }

        public void Stop()
        {
            RequestStop();
            Thread thread;
            lock (_lifecycleSync)
            {
                thread = _thread;
            }
            if (thread != null && thread != Thread.CurrentThread)
                thread.Join();
            lock (_lifecycleSync)
            {
                if (_thread == thread)
                    _thread = null;
            }
        }

        private void Run()
        {
            try
            {
                int hr = CoInitializeEx(IntPtr.Zero, 0x2); // COINIT_APARTMENTTHREADED
                WasapiInterop.ThrowIfFailed(hr, "CoInitializeEx");
                _comInitialized = true;
                Initialize();
                if (!_running)
                    return;
                WasapiInterop.ThrowIfFailed(_client.Start(), "IAudioClient.Start");
                CaptureLoop();
            }
            catch (Exception ex)
            {
                if (_running && _errorHandler != null)
                    _errorHandler(_kind + " audio: " + ex.Message);
            }
            finally
            {
                CleanupCom();
                if (_comInitialized)
                {
                    CoUninitialize();
                    _comInitialized = false;
                }
                _running = false;
            }
        }

        private void Initialize()
        {
            _enumerator = WasapiInterop.CreateEnumerator();
            uint flow = _kind == AudioKind.Desktop
                ? WasapiInterop.DataFlowRender
                : WasapiInterop.DataFlowCapture;
            uint role = _kind == AudioKind.Desktop
                ? WasapiInterop.RoleMultimedia
                : WasapiInterop.RoleCommunications;

            IntPtr devicePointer;
            int hr = _enumerator.GetDefaultDevice(flow, role, out devicePointer);
            WasapiInterop.ThrowIfFailed(hr, "IMMDeviceEnumerator.GetDefaultDevice");
            try
            {
                _device = (IMMDevice)Marshal.GetObjectForIUnknown(devicePointer);
            }
            finally
            {
                if (devicePointer != IntPtr.Zero)
                    Marshal.Release(devicePointer);
            }

            _client = WasapiInterop.ActivateAudioClient(_device);
            IntPtr formatPointer;
            hr = _client.GetMixFormat(out formatPointer);
            WasapiInterop.ThrowIfFailed(hr, "IAudioClient.GetMixFormat");
            try
            {
                // Shared-mode WASAPI must be initialized with the device's mix
                // format. The resampler handles the conversion afterwards.
                uint flags = _kind == AudioKind.Desktop
                    ? WasapiInterop.StreamFlagLoopback
                    : 0;
                hr = _client.Initialize(
                    WasapiInterop.ShareModeShared,
                    flags,
                    200000, // 20 ms in 100-ns units
                    0,
                    formatPointer,
                    IntPtr.Zero);
                WasapiInterop.ThrowIfFailed(hr, "IAudioClient.Initialize");
                _format = WasapiInterop.ReadMixFormat(formatPointer);
            }
            finally
            {
                if (formatPointer != IntPtr.Zero)
                    Marshal.FreeCoTaskMem(formatPointer);
            }

            uint bufferFrames;
            hr = _client.GetBufferSize(out bufferFrames);
            WasapiInterop.ThrowIfFailed(hr, "IAudioClient.GetBufferSize");
            _captureClient = WasapiInterop.GetCaptureClient(_client);
            _channel.SetFormat(_format, (int)bufferFrames);
            int required = checked((int)bufferFrames * _format.BlockAlign + _format.BlockAlign * 2);
            _nativeBuffer = new byte[Math.Max(required, _format.BlockAlign * 2)];
        }

        private void CaptureLoop()
        {
            while (_running)
            {
                uint packetFrames;
                int hr = _captureClient.GetNextPacketSize(out packetFrames);
                WasapiInterop.ThrowIfFailed(hr, "IAudioCaptureClient.GetNextPacketSize");
                if (packetFrames == 0)
                {
                    Thread.Sleep(5);
                    continue;
                }

                IntPtr data;
                uint frames;
                uint flags;
                ulong devicePosition;
                ulong qpcPosition;
                hr = _captureClient.GetBuffer(
                    out data,
                    out frames,
                    out flags,
                    out devicePosition,
                    out qpcPosition);
                WasapiInterop.ThrowIfFailed(hr, "IAudioCaptureClient.GetBuffer");
                try
                {
                    int byteCount = checked((int)frames * _format.BlockAlign);
                    EnsureNativeBuffer(byteCount);
                    bool silent = (flags & WasapiInterop.BufferFlagSilent) != 0;
                    if (!silent && data != IntPtr.Zero && byteCount > 0)
                        Marshal.Copy(data, _nativeBuffer, 0, byteCount);
                    else if (byteCount > 0)
                        Array.Clear(_nativeBuffer, 0, byteCount);

                    _channel.WriteNative(
                        _nativeBuffer,
                        byteCount,
                        silent,
                        (flags & WasapiInterop.BufferFlagDataDiscontinuity) != 0);
                }
                finally
                {
                    hr = _captureClient.ReleaseBuffer(frames);
                    if (hr < 0 && _running)
                        WasapiInterop.ThrowIfFailed(hr, "IAudioCaptureClient.ReleaseBuffer");
                }
            }
        }

        private void EnsureNativeBuffer(int byteCount)
        {
            if (_nativeBuffer == null || _nativeBuffer.Length < byteCount)
                _nativeBuffer = new byte[Math.Max(byteCount, _format.BlockAlign * 2)];
        }

        private void CleanupCom()
        {
            if (_client != null)
            {
                try { _client.Stop(); }
                catch { }
            }
            WasapiInterop.ReleaseComObject(_captureClient);
            WasapiInterop.ReleaseComObject(_client);
            WasapiInterop.ReleaseComObject(_device);
            WasapiInterop.ReleaseComObject(_enumerator);
            _captureClient = null;
            _client = null;
            _device = null;
            _enumerator = null;
            _nativeBuffer = null;
        }

        [DllImport("ole32.dll")]
        private static extern int CoInitializeEx(IntPtr reserved, uint context);

        [DllImport("ole32.dll")]
        private static extern void CoUninitialize();
    }
}
