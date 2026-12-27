using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Windows.Forms;

namespace PicoCast.UI
{
    /// <summary>Compact segmented -60..0 dB peak meter.</summary>
    public sealed class PeakMeter : Control
    {
        private float _db = -60.0f;
        private readonly SolidBrush _background = new SolidBrush(Color.FromArgb(35, 39, 46));
        private readonly SolidBrush _low = new SolidBrush(Color.FromArgb(60, 180, 75));
        private readonly SolidBrush _medium = new SolidBrush(Color.FromArgb(230, 180, 50));
        private readonly SolidBrush _high = new SolidBrush(Color.FromArgb(235, 75, 65));

        public PeakMeter()
        {
            SetStyle(
                ControlStyles.OptimizedDoubleBuffer |
                ControlStyles.AllPaintingInWmPaint |
                ControlStyles.UserPaint,
                true);
            Size = new Size(180, 18);
            MinimumSize = new Size(80, 14);
        }

        public float Db
        {
            get { return _db; }
            set
            {
                if (_db == value)
                    return;
                _db = value;
                Invalidate();
            }
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            base.OnPaint(e);
            e.Graphics.Clear(Color.FromArgb(24, 27, 32));
            Rectangle bounds = ClientRectangle;
            bounds.Inflate(-2, -2);
            if (bounds.Width <= 0 || bounds.Height <= 0)
                return;

            const int segments = 30;
            int gap = 1;
            int segmentWidth = Math.Max(1, (bounds.Width - gap * (segments - 1)) / segments);
            for (int index = 0; index < segments; index++)
            {
                float threshold = -60.0f + index * 2.0f;
                SolidBrush brush = threshold < -12.0f ? _low : threshold < -6.0f ? _medium : _high;
                Rectangle segment = new Rectangle(
                    bounds.X + index * (segmentWidth + gap),
                    bounds.Y,
                    segmentWidth,
                    bounds.Height);
                e.Graphics.FillRectangle(index < (_db + 60.0f) / 2.0f ? brush : _background, segment);
            }
        }

        protected override void Dispose(bool disposing)
        {
            if (disposing)
            {
                _background.Dispose();
                _low.Dispose();
                _medium.Dispose();
                _high.Dispose();
            }
            base.Dispose(disposing);
        }
    }
}
