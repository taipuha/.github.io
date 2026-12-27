using System;
using System.ComponentModel;
using System.Runtime.InteropServices;

namespace PicoCast.Hotkeys
{
    /// <summary>Form-owned global hotkeys. WndProc receives WM_HOTKEY even
    /// when the form is minimized or another full-screen application is active.</summary>
    internal sealed class GlobalHotkeys : IDisposable
    {
        public const int RecordId = 1;
        public const int StreamId = 2;
        public const int PreviewId = 3;

        private const uint ModNoRepeat = 0x4000;
        private readonly IntPtr _hwnd;
        private readonly int[] _ids;
        private readonly uint[] _keys;
        private bool[] _registered;

        public GlobalHotkeys(IntPtr hwnd)
        {
            _hwnd = hwnd;
            _ids = new int[] { RecordId, StreamId, PreviewId };
            _keys = new uint[] { 0x78, 0x79, 0x7a }; // F9, F10, F11
            _registered = new bool[_ids.Length];
        }

        public void Register()
        {
            Unregister();
            for (int index = 0; index < _ids.Length; index++)
            {
                if (!RegisterHotKey(_hwnd, _ids[index], ModNoRepeat, _keys[index]))
                {
                    int error = Marshal.GetLastWin32Error();
                    Unregister();
                    throw new Win32Exception(error, "Could not register global hotkey " + _keys[index].ToString("X") + ".");
                }
                _registered[index] = true;
            }
        }

        public void Unregister()
        {
            if (_registered == null)
                return;
            for (int index = 0; index < _ids.Length; index++)
            {
                if (_registered[index])
                {
                    UnregisterHotKey(_hwnd, _ids[index]);
                    _registered[index] = false;
                }
            }
        }

        public void Dispose()
        {
            Unregister();
        }

        [DllImport("user32.dll", SetLastError = true)]
        private static extern bool RegisterHotKey(IntPtr hwnd, int id, uint modifiers, uint virtualKey);

        [DllImport("user32.dll", SetLastError = true)]
        private static extern bool UnregisterHotKey(IntPtr hwnd, int id);
    }
}
