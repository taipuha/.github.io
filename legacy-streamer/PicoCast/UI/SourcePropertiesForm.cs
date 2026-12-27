using System;
using System.Drawing;
using System.Windows.Forms;
using PicoCast;

namespace PicoCast.UI
{
    public sealed class SourcePropertiesForm : Form
    {
        private readonly SourceItem _source;
        private readonly TextBox _name;
        private readonly CheckBox _enabled;
        private readonly NumericUpDown _x;
        private readonly NumericUpDown _y;
        private readonly NumericUpDown _width;
        private readonly NumericUpDown _height;
        private readonly TextBox _path;

        public SourcePropertiesForm(SourceItem source, int frameWidth, int frameHeight)
        {
            _source = source;
            Text = "Source properties";
            StartPosition = FormStartPosition.CenterParent;
            ClientSize = new Size(430, 300);
            BackColor = Color.FromArgb(24, 27, 32);
            ForeColor = Color.Gainsboro;
            Font = new Font("Segoe UI", 9.0f);

            TableLayoutPanel layout = new TableLayoutPanel();
            layout.Dock = DockStyle.Fill;
            layout.Padding = new Padding(12);
            layout.ColumnCount = 2;
            layout.RowCount = 8;
            layout.ColumnStyles.Add(new ColumnStyle(SizeType.Absolute, 105));
            layout.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100));
            for (int index = 0; index < 8; index++)
                layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 32));

            _name = new TextBox { Text = source.Name, Dock = DockStyle.Fill };
            _enabled = new CheckBox { Text = "Enabled", Checked = source.Enabled };
            _x = Number(-frameWidth * 2, frameWidth * 2, source.X);
            _y = Number(-frameHeight * 2, frameHeight * 2, source.Y);
            _width = Number(1, frameWidth * 2, Math.Max(1, source.Width));
            _height = Number(1, frameHeight * 2, Math.Max(1, source.Height));
            _path = new TextBox { Text = source.ImagePath ?? string.Empty, Dock = DockStyle.Fill, ReadOnly = source.Kind != SourceKind.Image };

            AddRow(layout, 0, "Name", _name);
            AddRow(layout, 1, "State", _enabled);
            AddRow(layout, 2, "X / Y", Pair(_x, _y));
            AddRow(layout, 3, "Width / height", Pair(_width, _height));
            AddRow(layout, 4, "Image path", _path);

            FlowLayoutPanel buttons = new FlowLayoutPanel();
            buttons.Dock = DockStyle.Bottom;
            buttons.Height = 50;
            buttons.FlowDirection = FlowDirection.RightToLeft;
            buttons.Padding = new Padding(8);
            Button cancel = new Button { Text = "Cancel", DialogResult = DialogResult.Cancel, Width = 90 };
            Button ok = new Button { Text = "OK", Width = 90 };
            ok.Click += delegate { ApplyAndClose(); };
            buttons.Controls.Add(cancel);
            buttons.Controls.Add(ok);
            Controls.Add(layout);
            Controls.Add(buttons);
            AcceptButton = ok;
            CancelButton = cancel;
            Localization.Apply(this);
        }

        private static NumericUpDown Number(int minimumValue, int maximumValue, int value)
        {
            NumericUpDown number = new NumericUpDown();
            number.Minimum = minimumValue;
            number.Maximum = maximumValue;
            number.Value = Math.Max((int)number.Minimum, Math.Min((int)number.Maximum, value));
            number.Width = 75;
            return number;
        }

        private static Control Pair(Control first, Control second)
        {
            FlowLayoutPanel panel = new FlowLayoutPanel();
            panel.Dock = DockStyle.Fill;
            panel.WrapContents = false;
            panel.Controls.Add(first);
            panel.Controls.Add(second);
            return panel;
        }

        private static void AddRow(TableLayoutPanel layout, int row, string title, Control control)
        {
            Label label = new Label { Text = title, AutoSize = false, Dock = DockStyle.Fill, TextAlign = ContentAlignment.MiddleLeft };
            layout.Controls.Add(label, 0, row);
            layout.Controls.Add(control, 1, row);
        }

        private void ApplyAndClose()
        {
            _source.Name = _name.Text.Trim();
            if (_source.Name.Length == 0)
                _source.Name = Localization.T("Source");
            _source.Enabled = _enabled.Checked;
            _source.X = (int)_x.Value;
            _source.Y = (int)_y.Value;
            _source.Width = (int)_width.Value;
            _source.Height = (int)_height.Value;
            if (_source.Kind == SourceKind.Image)
                _source.ImagePath = _path.Text.Trim();
            DialogResult = DialogResult.OK;
            Close();
        }
    }
}
