using System;
using System.Drawing;
using System.Text;
using System.Windows.Forms;
using PicoCast.Capture;
using PicoCast;

namespace PicoCast.UI
{
    public sealed class WindowPickerForm : Form
    {
        private sealed class WindowEntry
        {
            public IntPtr Hwnd;
            public string Title;
            public override string ToString() { return Title + "  [0x" + Hwnd.ToInt64().ToString("X") + "]"; }
        }

        private readonly ListBox _windows;

        public WindowPickerForm()
        {
            Text = "Select a window";
            StartPosition = FormStartPosition.CenterParent;
            ClientSize = new Size(560, 360);
            BackColor = Color.FromArgb(24, 27, 32);
            ForeColor = Color.Gainsboro;
            Font = new Font("Segoe UI", 9.0f);

            _windows = new ListBox();
            _windows.Dock = DockStyle.Fill;
            _windows.BackColor = Color.FromArgb(35, 39, 46);
            _windows.ForeColor = Color.Gainsboro;
            _windows.BorderStyle = BorderStyle.None;
            _windows.DoubleClick += delegate { AcceptSelection(); };

            FlowLayoutPanel buttons = new FlowLayoutPanel();
            buttons.Dock = DockStyle.Bottom;
            buttons.Height = 48;
            buttons.FlowDirection = FlowDirection.RightToLeft;
            buttons.Padding = new Padding(8);
            Button cancel = new Button { Text = "Cancel", Width = 90, DialogResult = DialogResult.Cancel };
            Button select = new Button { Text = "Select", Width = 90 };
            select.Click += delegate { AcceptSelection(); };
            Button refresh = new Button { Text = "Refresh", Width = 90 };
            refresh.Click += delegate { RefreshWindows(); };
            buttons.Controls.Add(cancel);
            buttons.Controls.Add(select);
            buttons.Controls.Add(refresh);

            Controls.Add(_windows);
            Controls.Add(buttons);
            AcceptButton = select;
            CancelButton = cancel;
            Load += delegate { RefreshWindows(); };
            Localization.Apply(this);
        }

        public long SelectedHwnd { get; private set; }
        public string SelectedTitle { get; private set; }

        private void AcceptSelection()
        {
            WindowEntry entry = _windows.SelectedItem as WindowEntry;
            if (entry == null)
                return;
            SelectedHwnd = entry.Hwnd.ToInt64();
            SelectedTitle = entry.Title;
            DialogResult = DialogResult.OK;
            Close();
        }

        private void RefreshWindows()
        {
            _windows.BeginUpdate();
            _windows.Items.Clear();
            NativeMethods.EnumWindowsProc callback = delegate(IntPtr hwnd, IntPtr lParam)
            {
                if (!NativeMethods.IsWindowVisible(hwnd) || NativeMethods.IsIconic(hwnd))
                    return true;
                int length = NativeMethods.GetWindowTextLength(hwnd);
                if (length <= 0)
                    return true;
                StringBuilder title = new StringBuilder(length + 1);
                NativeMethods.GetWindowText(hwnd, title, title.Capacity);
                if (title.Length == 0)
                    return true;
                _windows.Items.Add(new WindowEntry { Hwnd = hwnd, Title = title.ToString() });
                return true;
            };
            NativeMethods.EnumWindows(callback, IntPtr.Zero);
            _windows.EndUpdate();
        }
    }
}
