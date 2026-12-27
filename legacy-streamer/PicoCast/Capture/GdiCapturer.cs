using System;
using System.Drawing;

namespace PicoCast.Capture
{
    /// <summary>
    /// Optimized GDI backend for legacy DirectX 10-class cards. It deliberately
    /// does not require a Direct3D 11 device. Full-screen DirectX/overlay content
    /// can still be black with GDI; DXGI is required for that specific case.
    /// </summary>
    internal sealed class GdiCapturer
    {
        public bool CaptureScreen(FrameBuffer frame, SourceItem source)
        {
            int left = NativeMethods.GetSystemMetrics(NativeMethods.SM_XVIRTUALSCREEN);
            int top = NativeMethods.GetSystemMetrics(NativeMethods.SM_YVIRTUALSCREEN);
            int width = NativeMethods.GetSystemMetrics(NativeMethods.SM_CXVIRTUALSCREEN);
            int height = NativeMethods.GetSystemMetrics(NativeMethods.SM_CYVIRTUALSCREEN);
            if (width <= 0 || height <= 0)
            {
                left = 0;
                top = 0;
                width = NativeMethods.GetSystemMetrics(NativeMethods.SM_CXSCREEN);
                height = NativeMethods.GetSystemMetrics(NativeMethods.SM_CYSCREEN);
            }
            if (width <= 0 || height <= 0)
                return false;

            IntPtr dc = NativeMethods.GetDC(IntPtr.Zero);
            if (dc == IntPtr.Zero)
                return false;
            try
            {
                RECT sourceRectangle = new RECT
                {
                    Left = left,
                    Top = top,
                    Right = left + width,
                    Bottom = top + height
                };
                return frame.Blit(dc, sourceRectangle, Destination(frame, source));
            }
            finally
            {
                NativeMethods.ReleaseDC(IntPtr.Zero, dc);
            }
        }

        public bool CaptureWindow(FrameBuffer frame, SourceItem source)
        {
            IntPtr hwnd = new IntPtr(source.Hwnd);
            if (hwnd == IntPtr.Zero || !NativeMethods.IsWindow(hwnd))
                return false;

            RECT windowRectangle;
            if (!NativeMethods.GetWindowRect(hwnd, out windowRectangle) ||
                windowRectangle.Width <= 0 || windowRectangle.Height <= 0)
                return false;

            // GetWindowDC is the fastest path for ordinary Win32 windows.
            IntPtr windowDc = NativeMethods.GetWindowDC(hwnd);
            if (windowDc != IntPtr.Zero)
            {
                try
                {
                    RECT windowSource = new RECT
                    {
                        Left = 0,
                        Top = 0,
                        Right = windowRectangle.Width,
                        Bottom = windowRectangle.Height
                    };
                    if (frame.Blit(windowDc, windowSource, Destination(frame, source)))
                        return true;
                }
                finally
                {
                    NativeMethods.ReleaseDC(hwnd, windowDc);
                }
            }

            // PrintWindow also works for many off-screen/windows-with-DC
            // failures. PW_RENDERFULLCONTENT asks modern apps to redraw content.
            if (PrintWindow(frame, hwnd, windowRectangle, source))
                return true;

            // Last resort: capture the visible screen rectangle. This is useful
            // for windows which refuse both GetWindowDC and PrintWindow.
            IntPtr desktopDc = NativeMethods.GetDC(IntPtr.Zero);
            if (desktopDc == IntPtr.Zero)
                return false;
            try
            {
                return frame.Blit(desktopDc, windowRectangle, Destination(frame, source));
            }
            finally
            {
                NativeMethods.ReleaseDC(IntPtr.Zero, desktopDc);
            }
        }

        private static bool PrintWindow(FrameBuffer frame, IntPtr hwnd, RECT rectangle, SourceItem source)
        {
            int width = rectangle.Width;
            int height = rectangle.Height;
            IntPtr desktopDc = NativeMethods.GetDC(IntPtr.Zero);
            if (desktopDc == IntPtr.Zero)
                return false;

            IntPtr memoryDc = IntPtr.Zero;
            IntPtr bitmap = IntPtr.Zero;
            IntPtr oldBitmap = IntPtr.Zero;
            try
            {
                memoryDc = NativeMethods.CreateCompatibleDC(desktopDc);
                bitmap = NativeMethods.CreateCompatibleBitmap(desktopDc, width, height);
                if (memoryDc == IntPtr.Zero || bitmap == IntPtr.Zero)
                    return false;
                oldBitmap = NativeMethods.SelectObject(memoryDc, bitmap);
                if (oldBitmap == IntPtr.Zero)
                    return false;

                if (!NativeMethods.PrintWindow(hwnd, memoryDc, NativeMethods.PW_RENDERFULLCONTENT))
                    return false;

                RECT sourceRectangle = new RECT { Left = 0, Top = 0, Right = width, Bottom = height };
                return frame.Blit(memoryDc, sourceRectangle, Destination(frame, source));
            }
            finally
            {
                if (memoryDc != IntPtr.Zero)
                {
                    if (oldBitmap != IntPtr.Zero)
                        NativeMethods.SelectObject(memoryDc, oldBitmap);
                    NativeMethods.DeleteDC(memoryDc);
                }
                if (bitmap != IntPtr.Zero)
                    NativeMethods.DeleteObject(bitmap);
                NativeMethods.ReleaseDC(IntPtr.Zero, desktopDc);
            }
        }

        public void DrawImage(FrameBuffer frame, Image image, SourceItem source)
        {
            frame.DrawImage(image, Destination(frame, source));
        }

        private static RECT Destination(FrameBuffer frame, SourceItem source)
        {
            if (source == null)
                return new RECT { Left = 0, Top = 0, Right = frame.Width, Bottom = frame.Height };
            int width = source.Width > 0 ? source.Width : frame.Width;
            int height = source.Height > 0 ? source.Height : frame.Height;
            return new RECT
            {
                Left = source.X,
                Top = source.Y,
                Right = source.X + width,
                Bottom = source.Y + height
            };
        }
    }
}
