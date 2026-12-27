using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.Windows.Forms;
using PicoCast.Capture;
using PicoCast.Hotkeys;
using PicoCast.UI;

namespace PicoCast
{
    public sealed class MainForm : Form
    {
        private const int WmHotkey = 0x0312;
        private readonly SettingsStore _store;
        private readonly AppController _controller;
        private readonly Timer _timer;
        private ListBox _sceneList;
        private ListBox _sourceList;
        private PictureBox _preview;
        private Bitmap _previewBitmap;
        private CheckBox _previewCheck;
        private TrackBar _desktopVolume;
        private TrackBar _microphoneVolume;
        private PicoCast.UI.PeakMeter _desktopMeter;
        private PicoCast.UI.PeakMeter _microphoneMeter;
        private Label _desktopDb;
        private Label _microphoneDb;
        private Label _statusLabel;
        private Label _elapsedLabel;
        private Button _recordButton;
        private Button _streamButton;
        private GlobalHotkeys _hotkeys;
        private bool _rebinding;
        private bool _updatingVolumes;
        private bool _updatingPreview;
        private bool _outputErrorPending;
        private bool _closing;
        private string _startupError;

        public MainForm()
        {
            _store = new SettingsStore();
            AppSettings settings;
            try
            {
                settings = _store.Load();
            }
            catch (Exception ex)
            {
                settings = AppSettings.CreateDefault();
                _startupError = Localization.T("Settings could not be loaded; defaults were used. ") + ex.Message;
            }
            Localization.SetLanguage(settings.Language);

            _controller = new AppController(settings, _store);
            _controller.Error += OnControllerError;
            _controller.Status += OnControllerStatus;
            _controller.OutputError += OnOutputError;
            _controller.OutputChanged += delegate { UpdateButtons(); };
            _controller.CaptureStateChanged += delegate { UpdateButtons(); };
            // Honor a saved preview setting and start live audio meters when
            // preview was enabled at startup.
            _controller.SetPreviewEnabled(_controller.Settings.PreviewEnabled);

            Text = "PicoCast - lightweight legacy streaming";
            ClientSize = new Size(1120, 700);
            MinimumSize = new Size(900, 590);
            BackColor = Color.FromArgb(24, 27, 32);
            ForeColor = Color.Gainsboro;
            Font = new Font("Segoe UI", 9.0f);
            BuildUi();
            RebuildPreviewBitmap();
            RebindScenes();
            UpdateVolumeControls();
            UpdateButtons();
            RegisterHotkeys();
            Localization.Apply(this);

            _timer = new Timer();
            _timer.Interval = 100;
            _timer.Tick += delegate { OnTimerTick(); };
            _timer.Start();
            Shown += delegate
            {
                if (!string.IsNullOrEmpty(_startupError))
                    MessageBox.Show(this, _startupError, Text, MessageBoxButtons.OK, MessageBoxIcon.Warning);
            };
        }

        private void BuildUi()
        {
            TableLayoutPanel root = new TableLayoutPanel();
            root.Dock = DockStyle.Fill;
            root.ColumnCount = 3;
            root.RowCount = 2;
            root.ColumnStyles.Add(new ColumnStyle(SizeType.Absolute, 255));
            root.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100));
            root.ColumnStyles.Add(new ColumnStyle(SizeType.Absolute, 265));
            root.RowStyles.Add(new RowStyle(SizeType.Percent, 100));
            root.RowStyles.Add(new RowStyle(SizeType.Absolute, 108));

            root.Controls.Add(BuildScenesPanel(), 0, 0);
            root.Controls.Add(BuildPreviewPanel(), 1, 0);
            root.Controls.Add(BuildMixerPanel(), 2, 0);
            Control controls = BuildControlPanel();
            root.Controls.Add(controls, 0, 1);
            root.SetColumnSpan(controls, 3);
            Controls.Add(root);
        }

        private Control BuildScenesPanel()
        {
            TableLayoutPanel panel = NewTable(1, 6);
            panel.RowStyles.Add(new RowStyle(SizeType.Absolute, 25));
            panel.RowStyles.Add(new RowStyle(SizeType.Percent, 36));
            panel.RowStyles.Add(new RowStyle(SizeType.Absolute, 36));
            panel.RowStyles.Add(new RowStyle(SizeType.Absolute, 25));
            panel.RowStyles.Add(new RowStyle(SizeType.Percent, 64));
            panel.RowStyles.Add(new RowStyle(SizeType.Absolute, 36));

            panel.Controls.Add(MakeLabel("SCENES"), 0, 0);
            _sceneList = MakeList();
            _sceneList.SelectedIndexChanged += delegate { OnSceneSelected(); };
            panel.Controls.Add(_sceneList, 0, 1);
            FlowLayoutPanel sceneButtons = new FlowLayoutPanel { Dock = DockStyle.Fill, WrapContents = false };
            sceneButtons.Controls.Add(MakeButton("Add", delegate { AddScene(); }));
            sceneButtons.Controls.Add(MakeButton("Remove", delegate { RemoveScene(); }));
            panel.Controls.Add(sceneButtons, 0, 2);

            panel.Controls.Add(MakeLabel("SOURCES"), 0, 3);
            _sourceList = MakeList();
            _sourceList.DoubleClick += delegate { EditSourceProperties(); };
            panel.Controls.Add(_sourceList, 0, 4);
            FlowLayoutPanel sourceButtons = new FlowLayoutPanel { Dock = DockStyle.Fill, WrapContents = false };
            Button addSource = MakeButton("Add", null);
            ContextMenuStrip addMenu = new ContextMenuStrip();
            addMenu.Items.Add("Screen capture", null, delegate { AddScreenSource(); });
            addMenu.Items.Add("Window capture...", null, delegate { AddWindowSource(); });
            addMenu.Items.Add("Static image...", null, delegate { AddImageSource(); });
            addMenu.Items.Add("Desktop audio", null, delegate { AddAudioSource(AudioKind.Desktop); });
            addMenu.Items.Add("Microphone", null, delegate { AddAudioSource(AudioKind.Microphone); });
            addSource.ContextMenuStrip = addMenu;
            addSource.Click += delegate { addMenu.Show(addSource, new Point(0, addSource.Height)); };
            sourceButtons.Controls.Add(addSource);
            sourceButtons.Controls.Add(MakeButton("Properties", delegate { EditSourceProperties(); }));
            sourceButtons.Controls.Add(MakeButton("Remove", delegate { RemoveSource(); }));
            panel.Controls.Add(sourceButtons, 0, 5);
            return panel;
        }

        private Control BuildPreviewPanel()
        {
            TableLayoutPanel panel = NewTable(1, 2);
            panel.RowStyles.Add(new RowStyle(SizeType.Absolute, 38));
            panel.RowStyles.Add(new RowStyle(SizeType.Percent, 100));
            FlowLayoutPanel header = new FlowLayoutPanel { Dock = DockStyle.Fill, WrapContents = false };
            _previewCheck = new CheckBox { Text = "Preview", AutoSize = true, ForeColor = Color.Gainsboro };
            _previewCheck.Checked = _controller.Settings.PreviewEnabled;
            _previewCheck.CheckedChanged += delegate { OnPreviewChanged(); };
            header.Controls.Add(_previewCheck);
            header.Controls.Add(MakeLabel("  Preview off saves render work; encoding continues when an output is active."));
            panel.Controls.Add(header, 0, 0);
            _preview = new PictureBox();
            _preview.Dock = DockStyle.Fill;
            _preview.BackColor = Color.Black;
            _preview.SizeMode = PictureBoxSizeMode.Zoom;
            panel.Controls.Add(_preview, 0, 1);
            return panel;
        }

        private Control BuildMixerPanel()
        {
            TableLayoutPanel panel = NewTable(1, 8);
            panel.RowStyles.Add(new RowStyle(SizeType.Absolute, 28));
            panel.RowStyles.Add(new RowStyle(SizeType.Absolute, 32));
            panel.RowStyles.Add(new RowStyle(SizeType.Absolute, 24));
            panel.RowStyles.Add(new RowStyle(SizeType.Absolute, 25));
            panel.RowStyles.Add(new RowStyle(SizeType.Absolute, 28));
            panel.RowStyles.Add(new RowStyle(SizeType.Absolute, 32));
            panel.RowStyles.Add(new RowStyle(SizeType.Absolute, 24));
            panel.RowStyles.Add(new RowStyle(SizeType.Absolute, 25));

            panel.Controls.Add(MakeLabel("DESKTOP AUDIO"), 0, 0);
            _desktopVolume = MakeTrackBar(AudioKind.Desktop);
            panel.Controls.Add(_desktopVolume, 0, 1);
            _desktopMeter = new PicoCast.UI.PeakMeter { Dock = DockStyle.Fill };
            panel.Controls.Add(_desktopMeter, 0, 2);
            _desktopDb = MakeLabel("-60.0 dB");
            panel.Controls.Add(_desktopDb, 0, 3);

            panel.Controls.Add(MakeLabel("MICROPHONE"), 0, 4);
            _microphoneVolume = MakeTrackBar(AudioKind.Microphone);
            panel.Controls.Add(_microphoneVolume, 0, 5);
            _microphoneMeter = new PicoCast.UI.PeakMeter { Dock = DockStyle.Fill };
            panel.Controls.Add(_microphoneMeter, 0, 6);
            _microphoneDb = MakeLabel("-60.0 dB");
            panel.Controls.Add(_microphoneDb, 0, 7);
            return panel;
        }

        private Control BuildControlPanel()
        {
            TableLayoutPanel panel = NewTable(5, 2);
            panel.ColumnStyles.Clear();
            panel.ColumnStyles.Add(new ColumnStyle(SizeType.Absolute, 155));
            panel.ColumnStyles.Add(new ColumnStyle(SizeType.Absolute, 155));
            panel.ColumnStyles.Add(new ColumnStyle(SizeType.Absolute, 105));
            panel.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100));
            panel.ColumnStyles.Add(new ColumnStyle(SizeType.Absolute, 125));
            panel.RowStyles.Clear();
            panel.RowStyles.Add(new RowStyle(SizeType.Absolute, 48));
            panel.RowStyles.Add(new RowStyle(SizeType.Absolute, 30));

            _recordButton = MakeButton("Start Recording", delegate { ToggleRecording(); });
            _streamButton = MakeButton("Start Streaming", delegate { ToggleStreaming(); });
            panel.Controls.Add(_recordButton, 0, 0);
            panel.Controls.Add(_streamButton, 1, 0);
            panel.Controls.Add(MakeButton("Settings", delegate { OpenSettings(); }), 2, 0);
            _statusLabel = MakeLabel("Ready - preview is off by default");
            _statusLabel.Dock = DockStyle.Fill;
            panel.Controls.Add(_statusLabel, 3, 0);
            _elapsedLabel = MakeLabel("00:00:00");
            _elapsedLabel.Dock = DockStyle.Fill;
            panel.Controls.Add(_elapsedLabel, 4, 0);
            Label hotkeyLabel = MakeLabel("F9 record   F10 stream   F11 preview");
            panel.Controls.Add(hotkeyLabel, 0, 1);
            panel.SetColumnSpan(hotkeyLabel, 4);
            return panel;
        }

        private static TableLayoutPanel NewTable(int columns, int rows)
        {
            TableLayoutPanel panel = new TableLayoutPanel();
            panel.Dock = DockStyle.Fill;
            panel.Padding = new Padding(8);
            panel.ColumnCount = columns;
            panel.RowCount = rows;
            panel.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100));
            return panel;
        }

        private static Label MakeLabel(string text)
        {
            return new Label
            {
                Text = text,
                AutoSize = false,
                Dock = DockStyle.Fill,
                ForeColor = Color.Silver,
                TextAlign = ContentAlignment.MiddleLeft
            };
        }

        private static ListBox MakeList()
        {
            return new ListBox
            {
                Dock = DockStyle.Fill,
                IntegralHeight = false,
                BackColor = Color.FromArgb(35, 39, 46),
                ForeColor = Color.Gainsboro,
                BorderStyle = BorderStyle.None,
                Font = new Font("Segoe UI", 9.0f)
            };
        }

        private static Button MakeButton(string text, EventHandler click)
        {
            Button button = new Button
            {
                Text = text,
                Height = 30,
                Margin = new Padding(2),
                BackColor = Color.FromArgb(45, 50, 58),
                ForeColor = Color.Gainsboro,
                FlatStyle = FlatStyle.Flat
            };
            button.FlatAppearance.BorderColor = Color.FromArgb(75, 82, 92);
            if (click != null)
                button.Click += click;
            return button;
        }

        private TrackBar MakeTrackBar(AudioKind kind)
        {
            TrackBar track = new TrackBar();
            track.Dock = DockStyle.Fill;
            track.Minimum = 0;
            track.Maximum = 100;
            track.TickStyle = TickStyle.None;
            track.ValueChanged += delegate { OnVolumeChanged(kind); };
            return track;
        }

        private void RebindScenes()
        {
            _rebinding = true;
            _sceneList.BeginUpdate();
            _sceneList.Items.Clear();
            int selected = 0;
            for (int index = 0; index < _controller.Settings.Scenes.Count; index++)
            {
                Scene scene = _controller.Settings.Scenes[index];
                _sceneList.Items.Add(scene);
                if (ReferenceEquals(scene, _controller.CurrentScene))
                    selected = index;
            }
            _sceneList.EndUpdate();
            if (_sceneList.Items.Count > 0)
                _sceneList.SelectedIndex = selected;
            _rebinding = false;
            OnSceneSelected();
        }

        private void RebindSources()
        {
            _sourceList.BeginUpdate();
            _sourceList.Items.Clear();
            if (_controller.CurrentScene != null)
                foreach (SourceItem source in _controller.CurrentScene.Sources)
                    _sourceList.Items.Add(source);
            _sourceList.EndUpdate();
        }

        private void OnSceneSelected()
        {
            if (_rebinding)
                return;
            Scene scene = _sceneList.SelectedItem as Scene;
            if (scene == null)
                return;
            try
            {
                _controller.SetCurrentScene(scene);
                RebindSources();
                UpdateVolumeControls();
            }
            catch (Exception ex)
            {
                ShowError(ex);
            }
        }

        private void AddScene()
        {
            Scene scene = new Scene { Name = Localization.Format("Scene {0}", _controller.Settings.Scenes.Count + 1) };
            _controller.Settings.Scenes.Add(scene);
            RebindScenes();
            _sceneList.SelectedItem = scene;
            OnSceneSelected();
        }

        private void RemoveScene()
        {
            if (_controller.Settings.Scenes.Count <= 1)
            {
                MessageBox.Show(this, Localization.T("Keep at least one scene."), Text, MessageBoxButtons.OK, MessageBoxIcon.Information);
                return;
            }
            Scene scene = _sceneList.SelectedItem as Scene;
            if (scene == null)
                return;
            _controller.Settings.Scenes.Remove(scene);
            RebindScenes();
        }

        private void AddScreenSource()
        {
            FrameBuffer frame = _controller.Frame;
            _controller.CurrentScene.Sources.Add(new SourceItem
            {
                Name = Localization.T("Screen capture"),
                Kind = SourceKind.Screen,
                Enabled = true,
                X = 0,
                Y = 0,
                Width = frame.Width,
                Height = frame.Height
            });
            SourcesChanged();
        }

        private void AddWindowSource()
        {
            using (WindowPickerForm picker = new WindowPickerForm())
            {
                if (picker.ShowDialog(this) != DialogResult.OK)
                    return;
                FrameBuffer frame = _controller.Frame;
                _controller.CurrentScene.Sources.Add(new SourceItem
                {
                    Name = string.IsNullOrWhiteSpace(picker.SelectedTitle) ? Localization.T("Window capture") : picker.SelectedTitle,
                    Kind = SourceKind.Window,
                    Enabled = true,
                    Hwnd = picker.SelectedHwnd,
                    WindowTitle = picker.SelectedTitle,
                    X = frame.Width / 8,
                    Y = frame.Height / 8,
                    Width = frame.Width * 3 / 4,
                    Height = frame.Height * 3 / 4
                });
                SourcesChanged();
            }
        }

        private void AddImageSource()
        {
            using (OpenFileDialog dialog = new OpenFileDialog())
            {
                dialog.Filter = "Images|*.png;*.jpg;*.jpeg;*.bmp;*.gif|All files|*.*";
                if (dialog.ShowDialog(this) != DialogResult.OK)
                    return;
                int imageWidth;
                int imageHeight;
                using (Image image = Image.FromFile(dialog.FileName))
                {
                    imageWidth = image.Width;
                    imageHeight = image.Height;
                }
                Rectangle bounds = FitBounds(imageWidth, imageHeight);
                _controller.CurrentScene.Sources.Add(new SourceItem
                {
                    Name = System.IO.Path.GetFileName(dialog.FileName),
                    Kind = SourceKind.Image,
                    Enabled = true,
                    ImagePath = dialog.FileName,
                    X = bounds.X,
                    Y = bounds.Y,
                    Width = bounds.Width,
                    Height = bounds.Height
                });
                SourcesChanged();
            }
        }

        private Rectangle FitBounds(int sourceWidth, int sourceHeight)
        {
            FrameBuffer frame = _controller.Frame;
            if (sourceWidth <= 0 || sourceHeight <= 0)
                return new Rectangle(0, 0, frame.Width, frame.Height);
            double scale = Math.Min(
                frame.Width * 0.75 / sourceWidth,
                frame.Height * 0.75 / sourceHeight);
            int width = Math.Max(2, (int)(sourceWidth * scale));
            int height = Math.Max(2, (int)(sourceHeight * scale));
            return new Rectangle((frame.Width - width) / 2, (frame.Height - height) / 2, width, height);
        }

        private void AddAudioSource(AudioKind kind)
        {
            foreach (SourceItem source in _controller.CurrentScene.Sources)
            {
                if (source.Kind == SourceKind.AudioInput && source.AudioChannel == kind)
                {
                    source.Enabled = true;
                    SourcesChanged();
                    return;
                }
            }
            _controller.CurrentScene.Sources.Add(new SourceItem
            {
                Name = kind == AudioKind.Desktop ? Localization.T("Desktop audio") : Localization.T("Microphone"),
                Kind = SourceKind.AudioInput,
                AudioChannel = kind,
                Enabled = true,
                Volume = kind == AudioKind.Desktop ? 0.8f : 0.9f
            });
            SourcesChanged();
        }

        private void RemoveSource()
        {
            SourceItem source = _sourceList.SelectedItem as SourceItem;
            if (source == null)
                return;
            _controller.CurrentScene.Sources.Remove(source);
            SourcesChanged();
        }

        private void EditSourceProperties()
        {
            SourceItem source = _sourceList.SelectedItem as SourceItem;
            if (source == null)
                return;
            using (SourcePropertiesForm form = new SourcePropertiesForm(source, _controller.Frame.Width, _controller.Frame.Height))
            {
                if (form.ShowDialog(this) == DialogResult.OK)
                    SourcesChanged();
            }
        }

        private void SourcesChanged()
        {
            try
            {
                _controller.NotifySceneChanged();
                RebindSources();
                UpdateVolumeControls();
            }
            catch (Exception ex)
            {
                ShowError(ex);
            }
        }

        private void OnVolumeChanged(AudioKind kind)
        {
            if (_updatingVolumes)
                return;
            TrackBar track = kind == AudioKind.Desktop ? _desktopVolume : _microphoneVolume;
            _controller.SetAudioVolume(kind, track.Value / 100.0f);
        }

        private void UpdateVolumeControls()
        {
            if (_controller.CurrentScene == null)
                return;
            float desktop = _controller.Audio.DesktopVolume;
            float microphone = _controller.Audio.MicrophoneVolume;
            foreach (SourceItem source in _controller.CurrentScene.Sources)
            {
                if (source.Kind != SourceKind.AudioInput)
                    continue;
                if (source.AudioChannel == AudioKind.Desktop)
                    desktop = source.Volume;
                else if (source.AudioChannel == AudioKind.Microphone)
                    microphone = source.Volume;
            }
            _updatingVolumes = true;
            _desktopVolume.Value = (int)Math.Max(0, Math.Min(100, desktop * 100));
            _microphoneVolume.Value = (int)Math.Max(0, Math.Min(100, microphone * 100));
            _updatingVolumes = false;
        }

        private void OnPreviewChanged()
        {
            if (_updatingPreview)
                return;
            try
            {
                _controller.SetPreviewEnabled(_previewCheck.Checked);
                UpdateButtons();
            }
            catch (Exception ex)
            {
                ShowError(ex);
            }
        }

        private void ToggleRecording()
        {
            try
            {
                if (_controller.IsRecording)
                    _controller.StopOutput();
                else if (_controller.ActiveOutput == OutputKind.None)
                    _controller.StartRecording();
                else
                    MessageBox.Show(this, Localization.T("Stop the active stream first."), Text, MessageBoxButtons.OK, MessageBoxIcon.Information);
                UpdateButtons();
            }
            catch (Exception ex)
            {
                ShowError(ex);
            }
        }

        private void ToggleStreaming()
        {
            try
            {
                if (_controller.IsStreaming)
                    _controller.StopOutput();
                else if (_controller.ActiveOutput == OutputKind.None)
                    _controller.StartStreaming();
                else
                    MessageBox.Show(this, Localization.T("Stop the active recording first."), Text, MessageBoxButtons.OK, MessageBoxIcon.Information);
                UpdateButtons();
            }
            catch (Exception ex)
            {
                ShowError(ex);
            }
        }

        private void OpenSettings()
        {
            if (_controller.ActiveOutput != OutputKind.None)
            {
                MessageBox.Show(this, Localization.T("Stop the active output before opening video settings."), Text, MessageBoxButtons.OK, MessageBoxIcon.Information);
                return;
            }
            AppSettings draft = _controller.Settings.Clone();
            using (SettingsForm form = new SettingsForm(draft))
            {
                if (form.ShowDialog(this) != DialogResult.OK)
                    return;
                try
                {
                    _controller.ApplySettings(form.UpdatedSettings);
                    _controller.SaveSettings();
                    RebuildUi();
                }
                catch (Exception ex)
                {
                    ShowError(ex);
                }
            }
        }

        private void RebuildUi()
        {
            // Recreate the controls so all static text uses the newly selected
            // language. The controller, capture engine, and hotkeys stay alive.
            if (_preview != null)
                _preview.Image = null;
            if (_previewBitmap != null)
            {
                _previewBitmap.Dispose();
                _previewBitmap = null;
            }
            while (Controls.Count > 0)
            {
                Control oldControl = Controls[0];
                Controls.Remove(oldControl);
                oldControl.Dispose();
            }
            BuildUi();
            RebuildPreviewBitmap();
            RebindScenes();
            UpdateVolumeControls();
            UpdateButtons();
            Localization.Apply(this);
        }

        private void RebuildPreviewBitmap()
        {
            _preview.Image = null;
            if (_previewBitmap != null)
                _previewBitmap.Dispose();
            OutputProfile profile = _controller.Settings.ActiveProfile;
            _previewBitmap = new Bitmap(profile.Width, profile.Height, PixelFormat.Format24bppRgb);
            _preview.Image = _previewBitmap;
        }

        private void UpdateButtons()
        {
            if (_recordButton == null)
                return;
            _recordButton.Text = Localization.T(_controller.IsRecording ? "Stop Recording" : "Start Recording");
            _streamButton.Text = Localization.T(_controller.IsStreaming ? "Stop Streaming" : "Start Streaming");
            _updatingPreview = true;
            _previewCheck.Checked = _controller.Settings.PreviewEnabled;
            _updatingPreview = false;
            if (_controller.ActiveOutput != OutputKind.None)
            {
                _statusLabel.Text = Localization.T(_controller.IsRecording ? "Recording" : "Streaming");
            }
            else if (_controller.Settings.PreviewEnabled)
            {
                _statusLabel.Text = Localization.T("Preview only");
            }
            else
            {
                _statusLabel.Text = Localization.T("Ready - capture is suspended");
            }
        }

        private void OnTimerTick()
        {
            if (_closing)
                return;
            if (_controller.ActiveOutput != OutputKind.None)
                _elapsedLabel.Text = _controller.Elapsed.ToString(@"hh\:mm\:ss");
            else
                _elapsedLabel.Text = "00:00:00";

            _desktopMeter.Db = _controller.Audio.DesktopPeakDb;
            _microphoneMeter.Db = _controller.Audio.MicrophonePeakDb;
            _desktopDb.Text = _controller.Audio.DesktopPeakDb.ToString("0.0") + " " + Localization.T("dB");
            _microphoneDb.Text = _controller.Audio.MicrophonePeakDb.ToString("0.0") + " " + Localization.T("dB");

            if (_previewCheck.Checked && _previewBitmap != null)
            {
                try
                {
                    _controller.Frame.CopyToBitmap(_previewBitmap);
                    _preview.Invalidate();
                }
                catch (ObjectDisposedException) { }
                catch (InvalidOperationException) { }
            }
        }

        private void RegisterHotkeys()
        {
            try
            {
                _hotkeys = new GlobalHotkeys(Handle);
                _hotkeys.Register();
            }
            catch (Exception ex)
            {
                _statusLabel.Text = Localization.T("Global hotkeys unavailable: ") + ex.Message;
            }
        }

        protected override void WndProc(ref Message m)
        {
            if (m.Msg == WmHotkey && !_closing)
            {
                int id = m.WParam.ToInt32();
                if (id == GlobalHotkeys.RecordId)
                {
                    ToggleRecording();
                    return;
                }
                if (id == GlobalHotkeys.StreamId)
                {
                    ToggleStreaming();
                    return;
                }
                if (id == GlobalHotkeys.PreviewId)
                {
                    _updatingPreview = true;
                    _previewCheck.Checked = !_previewCheck.Checked;
                    _updatingPreview = false;
                    OnPreviewChanged();
                    return;
                }
            }
            base.WndProc(ref m);
        }

        private void OnControllerError(string message)
        {
            PostToUi(delegate { _statusLabel.Text = Localization.T(message); });
        }

        private void OnControllerStatus(string message)
        {
            PostToUi(delegate { _statusLabel.Text = Localization.T(message); });
        }

        private void OnOutputError(string message)
        {
            if (_outputErrorPending)
                return;
            _outputErrorPending = true;
            PostToUi(delegate
            {
                try
                {
                    if (_controller.ActiveOutput != OutputKind.None)
                        _controller.StopOutput();
                }
                catch (Exception ex)
                {
                    _statusLabel.Text = ex.Message;
                }
                _outputErrorPending = false;
                UpdateButtons();
                MessageBox.Show(this, message, Localization.T("PicoCast output stopped"), MessageBoxButtons.OK, MessageBoxIcon.Error);
            });
        }

        private void PostToUi(Action action)
        {
            if (_closing || IsDisposed || Disposing)
                return;
            try
            {
                if (InvokeRequired)
                    BeginInvoke(action);
                else
                    action();
            }
            catch (ObjectDisposedException) { }
            catch (InvalidOperationException) { }
        }

        private void ShowError(Exception ex)
        {
            if (_closing)
                return;
            MessageBox.Show(this, Localization.T(ex.Message), Text, MessageBoxButtons.OK, MessageBoxIcon.Error);
        }

        protected override void OnFormClosing(FormClosingEventArgs e)
        {
            if (_closing)
            {
                base.OnFormClosing(e);
                return;
            }
            _closing = true;
            _timer.Stop();
            if (_hotkeys != null)
                _hotkeys.Dispose();
            try
            {
                _controller.Shutdown();
            }
            catch (Exception ex)
            {
                _closing = false;
                e.Cancel = true;
                MessageBox.Show(this, Localization.T("Could not stop cleanly: ") + ex.Message, Text, MessageBoxButtons.OK, MessageBoxIcon.Error);
                base.OnFormClosing(e);
                return;
            }
            _preview.Image = null;
            if (_previewBitmap != null)
            {
                _previewBitmap.Dispose();
                _previewBitmap = null;
            }
            base.OnFormClosing(e);
        }
    }
}
