using System;
using System.Drawing;
using System.IO;
using System.Windows.Forms;
using PicoCast;

namespace PicoCast.UI
{
    public sealed class SettingsForm : Form
    {
        private readonly AppSettings _original;
        private readonly AppSettings _editing;
        private readonly ComboBox _profiles;
        private readonly ComboBox _language;
        private readonly TextBox _profileName;
        private readonly NumericUpDown _width;
        private readonly NumericUpDown _height;
        private readonly NumericUpDown _frameRate;
        private readonly ComboBox _rateControl;
        private readonly NumericUpDown _crf;
        private readonly NumericUpDown _videoBitrate;
        private readonly NumericUpDown _audioBitrate;
        private readonly TextBox _ffmpegPath;
        private readonly TextBox _recordDirectory;
        private readonly TextBox _streamUrl;
        private readonly CheckBox _preview;
        private bool _loadingProfile;

        public AppSettings UpdatedSettings { get { return _original; } }

        public SettingsForm(AppSettings settings)
        {
            _original = settings;
            _editing = settings.Clone();
            Text = "Settings and profiles";
            StartPosition = FormStartPosition.CenterParent;
            FormBorderStyle = FormBorderStyle.FixedDialog;
            MaximizeBox = false;
            MinimizeBox = false;
            ClientSize = new Size(680, 450);
            BackColor = Color.FromArgb(24, 27, 32);
            ForeColor = Color.Gainsboro;
            Font = new Font("Segoe UI", 9.0f);

            _profiles = new ComboBox { Width = 170, DropDownStyle = ComboBoxStyle.DropDownList };
            _profiles.SelectedIndexChanged += delegate { LoadSelectedProfile(); };
            _language = new ComboBox { Width = 170, DropDownStyle = ComboBoxStyle.DropDownList };
            _language.Items.Add("English");
            _language.Items.Add("Русский");
            _profileName = new TextBox { Width = 155 };
            _width = Number(160, 1920, 1280);
            _height = Number(90, 1080, 720);
            _frameRate = Number(1, 60, 30);
            _rateControl = new ComboBox { Width = 90, DropDownStyle = ComboBoxStyle.DropDownList };
            _rateControl.Items.Add("CRF");
            _rateControl.Items.Add("CBR");
            _crf = Number(0, 51, 24);
            _videoBitrate = Number(100, 50000, 3000);
            _audioBitrate = Number(32, 256, 96);
            _ffmpegPath = new TextBox { Width = 440 };
            _recordDirectory = new TextBox { Width = 440 };
            _streamUrl = new TextBox { Width = 550 };
            _preview = new CheckBox { Text = "Show preview (can be toggled at any time)" };

            TableLayoutPanel layout = new TableLayoutPanel();
            layout.Dock = DockStyle.Fill;
            layout.Padding = new Padding(12);
            layout.ColumnCount = 2;
            layout.RowCount = 10;
            layout.ColumnStyles.Add(new ColumnStyle(SizeType.Absolute, 125));
            layout.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100));
            for (int index = 0; index < 10; index++)
                layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 36));

            FlowLayoutPanel profileRow = new FlowLayoutPanel { Dock = DockStyle.Fill, WrapContents = false };
            profileRow.Controls.Add(_profiles);
            profileRow.Controls.Add(new Label { Text = "Name:", AutoSize = true, Margin = new Padding(8, 8, 2, 2) });
            profileRow.Controls.Add(_profileName);
            Button saveAs = new Button { Text = "Save as", Width = 70 };
            saveAs.Click += delegate { SaveAsProfile(); };
            profileRow.Controls.Add(saveAs);
            AddRow(layout, 0, "Output profile", profileRow);

            FlowLayoutPanel dimensions = new FlowLayoutPanel { Dock = DockStyle.Fill, WrapContents = false };
            dimensions.Controls.Add(new Label { Text = "Width", AutoSize = true, Margin = new Padding(0, 8, 4, 0) });
            dimensions.Controls.Add(_width);
            dimensions.Controls.Add(new Label { Text = "Height", AutoSize = true, Margin = new Padding(8, 8, 4, 0) });
            dimensions.Controls.Add(_height);
            dimensions.Controls.Add(new Label { Text = "FPS", AutoSize = true, Margin = new Padding(8, 8, 4, 0) });
            dimensions.Controls.Add(_frameRate);
            AddRow(layout, 1, "Video format", dimensions);

            FlowLayoutPanel rateRow = new FlowLayoutPanel { Dock = DockStyle.Fill, WrapContents = false };
            rateRow.Controls.Add(new Label { Text = "Rate control", AutoSize = true, Margin = new Padding(0, 8, 4, 0) });
            rateRow.Controls.Add(_rateControl);
            rateRow.Controls.Add(new Label { Text = "Audio kbps", AutoSize = true, Margin = new Padding(8, 8, 4, 0) });
            rateRow.Controls.Add(_audioBitrate);
            AddRow(layout, 2, "Encoding", rateRow);

            FlowLayoutPanel crfRow = new FlowLayoutPanel { Dock = DockStyle.Fill, WrapContents = false };
            crfRow.Controls.Add(new Label { Text = "CRF (0-51)", AutoSize = true, Margin = new Padding(0, 8, 4, 0) });
            crfRow.Controls.Add(_crf);
            crfRow.Controls.Add(new Label { Text = "CBR video kbps", AutoSize = true, Margin = new Padding(8, 8, 4, 0) });
            crfRow.Controls.Add(_videoBitrate);
            AddRow(layout, 3, "Rate values", crfRow);

            _ffmpegPath.Text = _editing.FfmpegPath;
            _recordDirectory.Text = _editing.RecordDirectory;
            _streamUrl.Text = _editing.StreamUrl;
            _preview.Checked = _editing.PreviewEnabled;
            _language.SelectedIndex = string.Equals(_editing.Language, "en", StringComparison.OrdinalIgnoreCase) ? 0 : 1;
            AddRow(layout, 4, "FFmpeg executable", WithBrowse(_ffmpegPath, BrowseFfmpeg));
            AddRow(layout, 5, "Recordings folder", WithBrowse(_recordDirectory, BrowseRecords));
            AddRow(layout, 6, "RTMP stream URL", _streamUrl);
            AddRow(layout, 7, "Startup", _preview);
            AddRow(layout, 8, "Language", _language);

            Label note = new Label();
            note.AutoSize = false;
            note.Dock = DockStyle.Fill;
            note.Text = "Default: libx264 / ultrafast / zerolatency / yuv420p. CBR is used for RTMP.";
            note.ForeColor = Color.Silver;
            AddRow(layout, 9, "About", note);

            FlowLayoutPanel buttons = new FlowLayoutPanel();
            buttons.Dock = DockStyle.Bottom;
            buttons.Height = 52;
            buttons.FlowDirection = FlowDirection.RightToLeft;
            buttons.Padding = new Padding(8);
            Button cancel = new Button { Text = "Cancel", DialogResult = DialogResult.Cancel, Width = 90 };
            Button ok = new Button { Text = "OK", Width = 90 };
            ok.Click += delegate { ApplyAndClose(); };
            Button delete = new Button { Text = "Delete profile", Width = 110 };
            delete.Click += delegate { DeleteProfile(); };
            buttons.Controls.Add(cancel);
            buttons.Controls.Add(ok);
            buttons.Controls.Add(delete);

            Controls.Add(layout);
            Controls.Add(buttons);
            AcceptButton = ok;
            CancelButton = cancel;
            RefreshProfileList();
            LoadSelectedProfile();
            Localization.Apply(this);
        }

        private static NumericUpDown Number(int minimum, int maximum, int value)
        {
            NumericUpDown number = new NumericUpDown();
            number.Minimum = minimum;
            number.Maximum = maximum;
            number.Value = value;
            number.Width = 85;
            return number;
        }

        private static Control WithBrowse(TextBox textBox, EventHandler browse)
        {
            FlowLayoutPanel panel = new FlowLayoutPanel { Dock = DockStyle.Fill, WrapContents = false };
            textBox.Dock = DockStyle.Fill;
            Button button = new Button { Text = "Browse...", Width = 85 };
            button.Click += browse;
            panel.Controls.Add(textBox);
            panel.Controls.Add(button);
            return panel;
        }

        private static void AddRow(TableLayoutPanel layout, int row, string title, Control control)
        {
            Label label = new Label { Text = title, Dock = DockStyle.Fill, TextAlign = ContentAlignment.MiddleLeft };
            layout.Controls.Add(label, 0, row);
            layout.Controls.Add(control, 1, row);
        }

        private void RefreshProfileList()
        {
            _loadingProfile = true;
            _profiles.Items.Clear();
            foreach (OutputProfile profile in _editing.Profiles)
                _profiles.Items.Add(profile.Name);
            int index = _profiles.Items.IndexOf(_editing.ActiveProfileName);
            if (index < 0 && _profiles.Items.Count > 0)
                index = 0;
            _profiles.SelectedIndex = index;
            _loadingProfile = false;
        }

        private OutputProfile SelectedProfile()
        {
            int index = _profiles.SelectedIndex;
            if (index >= 0 && index < _editing.Profiles.Count)
                return _editing.Profiles[index];
            return _editing.ActiveProfile;
        }

        private void LoadSelectedProfile()
        {
            if (_loadingProfile)
                return;
            OutputProfile profile = SelectedProfile();
            if (profile == null)
                return;
            _profileName.Text = profile.Name;
            _width.Value = profile.Width;
            _height.Value = profile.Height;
            _frameRate.Value = profile.FrameRate;
            _rateControl.SelectedItem = profile.RateControl;
            _crf.Value = profile.Crf;
            _videoBitrate.Value = profile.VideoBitrateKbps;
            _audioBitrate.Value = profile.AudioBitrateKbps;
        }

        private void StoreCurrentProfile()
        {
            OutputProfile profile = SelectedProfile();
            if (profile == null)
                return;
            string name = _profileName.Text.Trim();
            if (name.Length > 0)
                profile.Name = name;
            profile.Width = (int)_width.Value;
            profile.Height = (int)_height.Value;
            profile.FrameRate = (int)_frameRate.Value;
            profile.RateControl = _rateControl.SelectedItem == null ? "CRF" : _rateControl.SelectedItem.ToString();
            profile.Crf = (int)_crf.Value;
            profile.VideoBitrateKbps = (int)_videoBitrate.Value;
            profile.AudioBitrateKbps = (int)_audioBitrate.Value;
        }

        private void SaveAsProfile()
        {
            StoreCurrentProfile();
            string name = _profileName.Text.Trim();
            if (name.Length == 0)
            {
                MessageBox.Show(this, Localization.T("Enter a profile name first."), Text, MessageBoxButtons.OK, MessageBoxIcon.Information);
                return;
            }
            OutputProfile copy = SelectedProfile().Clone();
            copy.Name = name;
            _editing.Profiles.Add(copy);
            _editing.ActiveProfileName = name;
            RefreshProfileList();
            LoadSelectedProfile();
        }

        private void DeleteProfile()
        {
            if (_editing.Profiles.Count <= 1)
            {
                MessageBox.Show(this, Localization.T("At least one output profile is required."), Text, MessageBoxButtons.OK, MessageBoxIcon.Information);
                return;
            }
            int index = _profiles.SelectedIndex;
            if (index < 0)
                return;
            _editing.Profiles.RemoveAt(index);
            _editing.ActiveProfileName = _editing.Profiles[Math.Min(index, _editing.Profiles.Count - 1)].Name;
            RefreshProfileList();
            LoadSelectedProfile();
        }

        private void BrowseFfmpeg(object sender, EventArgs e)
        {
            using (OpenFileDialog dialog = new OpenFileDialog())
            {
                dialog.Filter = "FFmpeg executable|ffmpeg.exe|Executable files|*.exe|All files|*.*";
                dialog.FileName = _ffmpegPath.Text;
                if (dialog.ShowDialog(this) == DialogResult.OK)
                    _ffmpegPath.Text = dialog.FileName;
            }
        }

        private void BrowseRecords(object sender, EventArgs e)
        {
            using (FolderBrowserDialog dialog = new FolderBrowserDialog())
            {
                dialog.SelectedPath = _recordDirectory.Text;
                if (dialog.ShowDialog(this) == DialogResult.OK)
                    _recordDirectory.Text = dialog.SelectedPath;
            }
        }

        private void ApplyAndClose()
        {
            try
            {
                StoreCurrentProfile();
                OutputProfile active = SelectedProfile();
                if (active == null)
                    throw new InvalidOperationException(Localization.T("No output profile is selected."));
                if (string.IsNullOrWhiteSpace(active.Name))
                    throw new InvalidOperationException(Localization.T("The active profile needs a name."));
                active.Validate();
                _editing.ActiveProfileName = active.Name;
                _editing.PreviewEnabled = _preview.Checked;
                _editing.FfmpegPath = _ffmpegPath.Text.Trim();
                _editing.RecordDirectory = _recordDirectory.Text.Trim();
                _editing.StreamUrl = _streamUrl.Text.Trim();
                _editing.Language = _language.SelectedIndex == 0 ? "en" : "ru";
                if (string.IsNullOrWhiteSpace(_editing.FfmpegPath))
                    throw new InvalidOperationException(Localization.T("Select ffmpeg.exe."));
                if (string.IsNullOrWhiteSpace(_editing.RecordDirectory))
                    throw new InvalidOperationException(Localization.T("Select a recordings folder."));
                _original.CopyFrom(_editing);
                DialogResult = DialogResult.OK;
                Close();
            }
            catch (Exception ex)
            {
                MessageBox.Show(this, Localization.T(ex.Message), Text, MessageBoxButtons.OK, MessageBoxIcon.Warning);
            }
        }
    }
}
