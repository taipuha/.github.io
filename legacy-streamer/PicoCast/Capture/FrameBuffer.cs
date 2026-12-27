using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;

namespace PicoCast.Capture
{
    /// <summary>
    /// Owns a top-down, 24-bit DIB. The DIB is both the GDI render target and
    /// the native memory passed to FFmpeg, avoiding a managed frame copy.
    /// </summary>
    public sealed class FrameBuffer : IDisposable
    {
        private readonly int _width;
        private readonly int _height;
        private readonly int _packedStride;
        private readonly int _stride;
        private IntPtr _dc;
        private IntPtr _dib;
        private IntPtr _oldBitmap;
        private IntPtr _bits;
        private Graphics _graphics;
        private bool _disposed;
        internal readonly object SyncRoot = new object();

        public FrameBuffer(int width, int height)
        {
            if (width <= 0 || height <= 0)
                throw new ArgumentOutOfRangeException("width", "Frame dimensions must be positive.");

            _width = width;
            _height = height;
            _packedStride = checked(width * 3);
            _stride = (_packedStride + 3) & ~3; // DIB rows are DWORD aligned.

            BITMAPINFO info = new BITMAPINFO();
            info.Header.Size = (uint)Marshal.SizeOf(typeof(BITMAPINFOHEADER));
            info.Header.Width = width;
            info.Header.Height = -height; // Negative height = top-down DIB.
            info.Header.Planes = 1;
            info.Header.BitCount = 24;
            info.Header.Compression = 0; // BI_RGB
            info.Header.SizeImage = (uint)(_stride * height);

            _dc = NativeMethods.CreateCompatibleDC(IntPtr.Zero);
            if (_dc == IntPtr.Zero)
                throw new InvalidOperationException("CreateCompatibleDC failed.");

            _dib = NativeMethods.CreateDIBSection(_dc, ref info, 0, out _bits, IntPtr.Zero, 0);
            if (_dib == IntPtr.Zero || _bits == IntPtr.Zero)
            {
                NativeMethods.DeleteDC(_dc);
                _dc = IntPtr.Zero;
                throw new InvalidOperationException("CreateDIBSection failed; the frame buffer could not be allocated.");
            }

            _oldBitmap = NativeMethods.SelectObject(_dc, _dib);
            if (_oldBitmap == IntPtr.Zero || _oldBitmap == new IntPtr(-1))
            {
                NativeMethods.DeleteObject(_dib);
                NativeMethods.DeleteDC(_dc);
                _dc = IntPtr.Zero;
                _dib = IntPtr.Zero;
                throw new InvalidOperationException("SelectObject failed for the frame DIB.");
            }

            _graphics = Graphics.FromHdc(_dc);
            _graphics.CompositingMode = System.Drawing.Drawing2D.CompositingMode.SourceOver;
            _graphics.CompositingQuality = System.Drawing.Drawing2D.CompositingQuality.HighSpeed;
            _graphics.InterpolationMode = System.Drawing.Drawing2D.InterpolationMode.Bilinear;
            _graphics.PixelOffsetMode = System.Drawing.Drawing2D.PixelOffsetMode.HighSpeed;
            _graphics.SmoothingMode = System.Drawing.Drawing2D.SmoothingMode.HighSpeed;
            Begin();
        }

        public int Width { get { return _width; } }
        public int Height { get { return _height; } }
        public int Stride { get { return _stride; } }
        public int PackedStride { get { return _packedStride; } }
        public int ByteCount { get { return _packedStride * _height; } }
        public IntPtr Pixels { get { return _bits; } }
        internal IntPtr Dc { get { return _dc; } }

        public void Begin()
        {
            ThrowIfDisposed();
            NativeMethods.PatBlt(_dc, 0, 0, _width, _height, NativeMethods.BLACKNESS);
        }

        /// <summary>Stretches a GDI source into a destination rectangle.</summary>
        internal bool Blit(IntPtr sourceDc, RECT source, RECT destination)
        {
            ThrowIfDisposed();
            if (source.Width <= 0 || source.Height <= 0 || destination.Width <= 0 || destination.Height <= 0)
                return false;

            // COLORONADIB is the low-cost GDI stretch path. Still images use
            // GDI+ Bilinear below; HALFTONE can be selected for higher quality.
            NativeMethods.SetStretchBltMode(_dc, NativeMethods.COLORONADIB);
            NativeMethods.SetBrushOrgEx(_dc, 0, 0, IntPtr.Zero);
            return NativeMethods.StretchBlt(
                _dc,
                destination.Left,
                destination.Top,
                destination.Width,
                destination.Height,
                sourceDc,
                source.Left,
                source.Top,
                source.Width,
                source.Height,
                NativeMethods.SRCCOPY);
        }

        internal void DrawImage(Image image, RECT destination)
        {
            ThrowIfDisposed();
            if (image == null || destination.Width <= 0 || destination.Height <= 0)
                return;
            _graphics.DrawImage(
                image,
                new Rectangle(destination.Left, destination.Top, destination.Width, destination.Height));
        }

        /// <summary>Copies the native frame to an existing preview bitmap.
        /// This method is called only when preview is enabled.</summary>
        public void CopyToBitmap(Bitmap target)
        {
            ThrowIfDisposed();
            if (target == null || target.Width != _width || target.Height != _height)
                throw new ArgumentException("Preview bitmap dimensions do not match the frame.", "target");

            lock (SyncRoot)
            {
                BitmapData data = target.LockBits(
                    new Rectangle(0, 0, _width, _height),
                    ImageLockMode.WriteOnly,
                    PixelFormat.Format24bppRgb);
                try
                {
                    for (int y = 0; y < _height; y++)
                    {
                        IntPtr source = IntPtr.Add(_bits, y * _stride);
                        IntPtr destination = IntPtr.Add(data.Scan0, y * data.Stride);
                        NativeMethods.RtlMoveMemory(destination, source, (uint)_packedStride);
                    }
                }
                finally
                {
                    target.UnlockBits(data);
                }
            }
        }

        /// <summary>Copies a packed top-down frame to a managed array.</summary>
        public void CopyTo(byte[] destination)
        {
            ThrowIfDisposed();
            if (destination == null || destination.Length < ByteCount)
                throw new ArgumentException("Destination is too small.", "destination");
            lock (SyncRoot)
            {
                for (int y = 0; y < _height; y++)
                {
                    Marshal.Copy(
                        IntPtr.Add(_bits, y * _stride),
                        destination,
                        y * _packedStride,
                        _packedStride);
                }
            }
        }

        private void ThrowIfDisposed()
        {
            if (_disposed)
                throw new ObjectDisposedException("FrameBuffer");
        }

        public void Dispose()
        {
            if (_disposed)
                return;
            _disposed = true;

            if (_graphics != null)
            {
                _graphics.Dispose();
                _graphics = null;
            }
            if (_dc != IntPtr.Zero)
            {
                if (_oldBitmap != IntPtr.Zero)
                    NativeMethods.SelectObject(_dc, _oldBitmap);
                if (_dib != IntPtr.Zero)
                    NativeMethods.DeleteObject(_dib);
                NativeMethods.DeleteDC(_dc);
            }
            _dc = IntPtr.Zero;
            _dib = IntPtr.Zero;
            _bits = IntPtr.Zero;
            _oldBitmap = IntPtr.Zero;
        }
    }
}
