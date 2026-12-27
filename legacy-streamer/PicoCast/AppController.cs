using System;
using System.IO;
using PicoCast.Audio;
using PicoCast.Capture;
using PicoCast.Encoding;

namespace PicoCast
{
    /// <summary>Coordinates scenes, capture, audio, and the single active output.</summary>
    internal sealed class AppController : IDisposable
    {
        private readonly SettingsStore _store;
        private readonly object _sync;
        private AppSettings _settings;
        private FrameBuffer _frame;
        private CaptureEngine _capture;
        private AudioMixer _audio;
        private FfmpegPipe _output;
        private OutputKind _activeOutput;
        private Scene _currentScene;
        private DateTime _outputStartedUtc;
        private bool _shuttingDown;
        private bool _disposed;

        public AppController(AppSettings settings, SettingsStore store)
        {
            _settings = settings ?? throw new ArgumentNullException("settings");
            _store = store ?? throw new ArgumentNullException("store");
            Localization.SetLanguage(_settings.Language);
            _sync = new object();
            _audio = new AudioMixer();
            _audio.Error += OnAudioError;
            _audio.FatalError += OnCaptureFatal;
            if (_settings.Scenes.Count == 0)
                _settings.Scenes.Add(new Scene { Name = Localization.T("Main") });
            _currentScene = _settings.Scenes[0];
            NormalizeScreenSources();
            CreateCapture();
            UpdateAudioSources();
        }

        public event Action<string> Error;
        public event Action<string> Status;
        public event Action<string> OutputError;
        public event Action OutputChanged;
        public event Action CaptureStateChanged;

        internal AppSettings Settings { get { return _settings; } }
        internal Scene CurrentScene { get { return _currentScene; } }
        internal FrameBuffer Frame { get { return _frame; } }
        internal AudioMixer Audio { get { return _audio; } }
        internal OutputKind ActiveOutput { get { return _activeOutput; } }
        internal bool IsRecording { get { return _activeOutput == OutputKind.Recording; } }
        internal bool IsStreaming { get { return _activeOutput == OutputKind.Streaming; } }
        internal TimeSpan Elapsed
        {
            get { return _activeOutput == OutputKind.None ? TimeSpan.Zero : DateTime.UtcNow - _outputStartedUtc; }
        }

        private void CreateCapture()
        {
            OutputProfile profile = _settings.ActiveProfile;
            profile.Validate();
            _frame = new FrameBuffer(profile.Width, profile.Height);
            _capture = new CaptureEngine(_frame);
            _capture.SetFrameRate(profile.FrameRate);
            _capture.FrameReady += OnFrameReady;
            _capture.Error += OnCaptureError;
            _capture.FatalError += OnCaptureFatal;
            _capture.SetScene(_currentScene);
        }

        private void OnFrameReady(FrameBuffer frame)
        {
            FfmpegPipe pipe = _output;
            // Preview capture can already be running while StartOutput is
            // creating FFmpeg. Skip frames until the pipe is actually ready.
            if (pipe != null && _activeOutput != OutputKind.None && pipe.IsStarted)
                pipe.WriteVideo(frame.Pixels, frame.Stride, frame.Width, frame.Height);
        }

        public void SetCurrentScene(Scene scene)
        {
            if (scene == null || !_settings.Scenes.Contains(scene))
                throw new ArgumentException(Localization.T("The scene does not belong to this profile."), "scene");
            _currentScene = scene;
            _capture.SetScene(scene);
            UpdateAudioSources();
            CaptureStateChanged?.Invoke();
        }

        public void NotifySceneChanged()
        {
            _capture.SetScene(_currentScene);
            UpdateAudioSources();
            CaptureStateChanged?.Invoke();
        }

        private void UpdateAudioSources()
        {
            bool desktopEnabled = false;
            bool microphoneEnabled = false;
            float desktopVolume = 0.8f;
            float microphoneVolume = 0.9f;
            foreach (SourceItem source in _currentScene.Sources)
            {
                if (source.Kind != SourceKind.AudioInput || !source.Enabled)
                    continue;
                if (source.AudioChannel == AudioKind.Desktop)
                {
                    desktopEnabled = true;
                    desktopVolume = source.Volume;
                }
                else if (source.AudioChannel == AudioKind.Microphone)
                {
                    microphoneEnabled = true;
                    microphoneVolume = source.Volume;
                }
            }
            _audio.DesktopVolume = desktopVolume;
            _audio.MicrophoneVolume = microphoneVolume;
            _audio.SetChannelEnabled(AudioKind.Desktop, desktopEnabled);
            _audio.SetChannelEnabled(AudioKind.Microphone, microphoneEnabled);
        }

        public void SetPreviewEnabled(bool enabled)
        {
            _settings.PreviewEnabled = enabled;
            EnsureCaptureState();
        }

        public void SetAudioVolume(AudioKind kind, float volume)
        {
            if (kind == AudioKind.Desktop)
                _audio.DesktopVolume = volume;
            else
                _audio.MicrophoneVolume = volume;
            foreach (SourceItem source in _currentScene.Sources)
            {
                if (source.Kind == SourceKind.AudioInput && source.AudioChannel == kind)
                    source.Volume = volume;
            }
        }

        private void EnsureCaptureState()
        {
            if (_shuttingDown)
                return;
            bool needed = _activeOutput != OutputKind.None || _settings.PreviewEnabled;
            if (needed)
            {
                if (!_capture.IsRunning)
                    _capture.Start();
                // With no output this starts a silent mixer solely for live
                // volume/peak meters. StartOutput later attaches its writer.
                if (!_audio.IsRunning)
                {
                    Action<IntPtr, int> writer = null;
                    if (_activeOutput != OutputKind.None && _output != null)
                        writer = _output.WriteAudio;
                    _audio.Start(writer);
                }
            }
            else
            {
                // Stop even after a worker reported an error: IsRunning can
                // already be false while its thread is still unwinding.
                _capture.Stop();
                _audio.Stop();
            }
            CaptureStateChanged?.Invoke();
        }

        public void StartRecording()
        {
            StartOutput(OutputKind.Recording);
        }

        public void StartStreaming()
        {
            StartOutput(OutputKind.Streaming);
        }

        private void StartOutput(OutputKind kind)
        {
            lock (_sync)
            {
                if (_activeOutput != OutputKind.None)
                    throw new InvalidOperationException(Localization.T("Stop the active recording or stream before starting another output."));
                _settings.ActiveProfile.Validate();
            }

            string output;
            if (kind == OutputKind.Recording)
            {
                Directory.CreateDirectory(_settings.RecordDirectory);
                string filename = "PicoCast_" + DateTime.Now.ToString("yyyyMMdd_HHmmss") + ".mp4";
                output = Path.Combine(_settings.RecordDirectory, filename);
                string basePath = Path.Combine(_settings.RecordDirectory, Path.GetFileNameWithoutExtension(filename));
                int suffix = 1;
                while (File.Exists(output))
                {
                    output = basePath + "_" + suffix.ToString() + ".mp4";
                    suffix++;
                }
            }
            else
            {
                output = _settings.StreamUrl;
                if (string.IsNullOrWhiteSpace(output) ||
                    (!output.StartsWith("rtmp://", StringComparison.OrdinalIgnoreCase) &&
                     !output.StartsWith("rtmps://", StringComparison.OrdinalIgnoreCase)))
                    throw new InvalidOperationException(Localization.T("Enter an rtmp:// or rtmps:// stream URL in Settings."));
            }

            FfmpegPipe pipe = new FfmpegPipe(_settings.FfmpegPath, _settings.ActiveProfile, output, kind == OutputKind.Streaming);
            pipe.Error += OnOutputPipeError;
            lock (_sync)
            {
                _output = pipe;
                _activeOutput = kind;
                _outputStartedUtc = DateTime.UtcNow;
            }

            try
            {
                pipe.Start();
                _capture.SetScene(_currentScene);
                _capture.SetFrameRate(_settings.ActiveProfile.FrameRate);
                if (!_capture.IsRunning)
                    _capture.Start();
                _audio.Start(pipe.WriteAudio);
                OutputChanged?.Invoke();
            }
            catch
            {
                try { StopOutput(); }
                catch { }
                throw;
            }
        }

        public void StopOutput()
        {
            FfmpegPipe pipe;
            OutputKind stopped;
            lock (_sync)
            {
                if (_activeOutput == OutputKind.None)
                    return;
                pipe = _output;
                stopped = _activeOutput;
                _output = null;
                _activeOutput = OutputKind.None;
            }

            bool graceful = false;
            try
            {
                // Let both producers finish their current writes. Only cancel
                // them if a stuck producer cannot be joined within the timeout;
                // otherwise closing the pipes gives FFmpeg a clean EOF and it
                // can flush the recording/stream before exiting.
                _capture.RequestStop();
                _audio.RequestStop();
                bool captureJoined = _capture.Join(5000);
                bool audioJoined = _audio.Join(5000);
                graceful = captureJoined && audioJoined;
                if (!graceful && pipe != null)
                    pipe.Abort();

                _capture.Join();
                _audio.Stop();
                if (pipe != null)
                {
                    if (graceful)
                        pipe.Complete();
                    else
                        pipe.Abort();
                }
            }
            finally
            {
                if (pipe != null)
                    pipe.Dispose();
                EnsureCaptureState();
                OutputChanged?.Invoke();
            }
            if (stopped == OutputKind.Recording)
                Status?.Invoke(Localization.T("Recording saved."));
        }

        private void OnOutputPipeError(string message)
        {
            if (_activeOutput != OutputKind.None)
                OutputError?.Invoke(message);
        }

        private void OnCaptureFatal(string message)
        {
            if (_activeOutput != OutputKind.None)
                OutputError?.Invoke(message);
            else
                Error?.Invoke(message);
        }

        private void OnCaptureError(string message)
        {
            Error?.Invoke(message);
        }

        private void OnAudioError(string message)
        {
            // A missing microphone or loopback device must not stop video
            // capture. The mixer continues to emit silence for that channel.
            Error?.Invoke(message);
        }

        public void ApplySettings(AppSettings updated)
        {
            if (updated == null)
                throw new ArgumentNullException("updated");
            if (_activeOutput != OutputKind.None)
                throw new InvalidOperationException(Localization.T("Stop the active output before changing video settings."));
            updated.ActiveProfile.Validate();

            string sceneName = _currentScene == null ? null : _currentScene.Name;
            _capture.Stop();
            _capture.Dispose();
            _frame.Dispose();
            _settings = updated;
            Localization.SetLanguage(_settings.Language);
            if (_settings.Scenes.Count == 0)
                _settings.Scenes.Add(new Scene { Name = Localization.T("Main") });
            _currentScene = null;
            foreach (Scene scene in _settings.Scenes)
            {
                if (scene.Name == sceneName)
                {
                    _currentScene = scene;
                    break;
                }
            }
            if (_currentScene == null)
                _currentScene = _settings.Scenes[0];
            NormalizeScreenSources();
            CreateCapture();
            UpdateAudioSources();
            EnsureCaptureState();
        }

        private void NormalizeScreenSources()
        {
            OutputProfile profile = _settings.ActiveProfile;
            foreach (Scene scene in _settings.Scenes)
            {
                foreach (SourceItem source in scene.Sources)
                {
                    if (source.Kind == SourceKind.Screen)
                    {
                        source.X = 0;
                        source.Y = 0;
                        source.Width = profile.Width;
                        source.Height = profile.Height;
                    }
                }
            }
        }

        public void SaveSettings()
        {
            _store.Save(_settings);
        }

        public void Shutdown()
        {
            if (_shuttingDown)
                return;
            _shuttingDown = true;
            try
            {
                if (_activeOutput != OutputKind.None)
                    StopOutput();
                _capture.Stop();
                _audio.Stop();
            }
            finally
            {
                _capture.Dispose();
                _audio.Dispose();
                _frame.Dispose();
                _disposed = true;
            }
        }

        public void Dispose()
        {
            if (_disposed)
                return;
            Shutdown();
        }
    }
}
