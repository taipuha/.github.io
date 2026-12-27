using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Threading;

namespace PicoCast.Capture
{
    /// <summary>Owns the capture thread and composites the active scene.</summary>
    public sealed class CaptureEngine : IDisposable
    {
        private readonly FrameBuffer _frame;
        private readonly GdiCapturer _capturer;
        private readonly object _sceneSync;
        private readonly object _lifecycleSync;
        private List<SourceItem> _sources;
        private readonly Dictionary<string, Bitmap> _imageCache;
        private readonly HashSet<string> _failedImages;
        private readonly HashSet<string> _reportedErrors;
        private Thread _thread;
        private volatile bool _running;
        private int _frameRate;
        private bool _disposed;

        public CaptureEngine(FrameBuffer frame)
        {
            _frame = frame ?? throw new ArgumentNullException("frame");
            _capturer = new GdiCapturer();
            _sceneSync = new object();
            _lifecycleSync = new object();
            _sources = new List<SourceItem>();
            _imageCache = new Dictionary<string, Bitmap>(StringComparer.OrdinalIgnoreCase);
            _failedImages = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
            _reportedErrors = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
            _frameRate = 30;
        }

        public event Action<FrameBuffer> FrameReady;
        public event Action<string> Error;
        public event Action<string> FatalError;

        public bool IsRunning { get { return _running; } }
        public FrameBuffer Frame { get { return _frame; } }

        public void SetFrameRate(int framesPerSecond)
        {
            if (framesPerSecond < 1 || framesPerSecond > 60)
                throw new ArgumentOutOfRangeException("framesPerSecond");
            _frameRate = framesPerSecond;
        }

        /// <summary>Replaces the scene snapshot. Called on the UI thread only;
        /// the capture thread never allocates a scene list per frame.</summary>
        public void SetScene(Scene scene)
        {
            if (scene == null)
                throw new ArgumentNullException("scene");
            List<SourceItem> snapshot = new List<SourceItem>();
            foreach (SourceItem source in scene.Sources)
                snapshot.Add(source.Clone());

            lock (_sceneSync)
            {
                _sources = snapshot;
                ClearImageCache();
                _failedImages.Clear();
                _reportedErrors.Clear();
            }
        }

        public void Start()
        {
            lock (_lifecycleSync)
            {
                if (_disposed)
                    throw new ObjectDisposedException("CaptureEngine");
                if (_running)
                    return;
                if (_thread != null && _thread.IsAlive)
                {
                    _thread.Join();
                    _thread = null;
                }
                _running = true;
                _thread = new Thread(CaptureLoop);
                _thread.IsBackground = true;
                _thread.Name = "PicoCast capture";
                _thread.Priority = ThreadPriority.AboveNormal;
                _thread.Start();
            }
        }

        public void RequestStop()
        {
            _running = false;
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
            Join();
        }

        private void CaptureLoop()
        {
            double ticksPerFrame = Stopwatch.Frequency / (double)_frameRate;
            long nextFrame = Stopwatch.GetTimestamp();
            while (_running)
            {
                try
                {
                    RenderFrame();
                    Action<FrameBuffer> ready = FrameReady;
                    if (ready != null)
                        ready(_frame);
                }
                catch (Exception ex)
                {
                    if (_running)
                    {
                        Action<string> fatal = FatalError;
                        if (fatal != null)
                            fatal("Capture/encoding pipe: " + ex.Message);
                    }
                    _running = false;
                    break;
                }

                nextFrame += (long)ticksPerFrame;
                long now = Stopwatch.GetTimestamp();
                long remaining = nextFrame - now;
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
                    // Do not try to catch up with a burst after a stalled encoder.
                    nextFrame = now;
                }
            }
        }

        private void RenderFrame()
        {
            lock (_frame.SyncRoot)
            {
                _frame.Begin();
                lock (_sceneSync)
                {
                    // _sources is replaced, never mutated, while this lock is held.
                    foreach (SourceItem source in _sources)
                    {
                        if (!source.Enabled || source.Kind == SourceKind.AudioInput)
                            continue;
                        try
                        {
                            switch (source.Kind)
                            {
                                case SourceKind.Screen:
                                    _capturer.CaptureScreen(_frame, source);
                                    break;
                                case SourceKind.Window:
                                    _capturer.CaptureWindow(_frame, source);
                                    break;
                                case SourceKind.Image:
                                    Bitmap image = GetImage(source.ImagePath);
                                    if (image != null)
                                        _capturer.DrawImage(_frame, image, source);
                                    break;
                            }
                        }
                        catch (Exception ex)
                        {
                            ReportError(source.Name + ": " + ex.Message);
                        }
                    }
                }
            }
        }

        private Bitmap GetImage(string path)
        {
            if (string.IsNullOrWhiteSpace(path) || _failedImages.Contains(path))
                return null;
            Bitmap cached;
            if (_imageCache.TryGetValue(path, out cached))
                return cached;

            try
            {
                using (Image loaded = Image.FromFile(path))
                {
                    cached = new Bitmap(loaded);
                }
                _imageCache[path] = cached;
                return cached;
            }
            catch
            {
                _failedImages.Add(path);
                throw;
            }
        }

        private void ClearImageCache()
        {
            foreach (Bitmap bitmap in _imageCache.Values)
                bitmap.Dispose();
            _imageCache.Clear();
        }

        private void ReportError(string message)
        {
            if (!_reportedErrors.Add(message))
                return;
            Action<string> handler = Error;
            if (handler != null)
                handler(message);
        }

        public void Dispose()
        {
            if (_disposed)
                return;
            Stop();
            lock (_sceneSync)
            {
                ClearImageCache();
                _sources.Clear();
            }
            _disposed = true;
        }
    }
}
