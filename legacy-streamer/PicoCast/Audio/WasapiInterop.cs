using System;
using System.Runtime.InteropServices;

namespace PicoCast.Audio
{
    internal sealed class WasapiFormat
    {
        public int SampleRate;
        public int Channels;
        public int BitsPerSample;
        public int BlockAlign;
        public bool IsFloat;

        public int BytesPerSample { get { return BitsPerSample / 8; } }
    }

    [ComImport]
    [Guid("D666063F-1587-4E43-81F1-B948E807363F")]
    [InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    internal interface IMMDevice
    {
        [PreserveSig]
        int Activate(ref Guid interfaceId, uint context, IntPtr activationParameters, out IntPtr interfacePointer);

        [PreserveSig]
        int OpenPropertyStore(uint access, out IntPtr properties);

        [PreserveSig]
        int GetId(out IntPtr id);

        [PreserveSig]
        int GetState(out uint state);
    }

    [ComImport]
    [Guid("A95664D2-9614-4F35-A746-DE8DB63617E6")]
    [InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    internal interface IMMDeviceEnumerator
    {
        [PreserveSig]
        int EnumDevices(uint dataFlow, uint stateMask, out IntPtr devices);

        [PreserveSig]
        int GetDefaultDevice(uint dataFlow, uint role, out IntPtr device);

        [PreserveSig]
        int GetDevice([MarshalAs(UnmanagedType.LPWStr)] string id, out IntPtr device);

        [PreserveSig]
        int RegisterEndpointNotificationCallback(IntPtr callback);

        [PreserveSig]
        int UnregisterEndpointNotificationCallback(IntPtr callback);
    }

    [ComImport]
    [Guid("1CB9AD4C-DBFA-4C32-B178-C2F3A568A702")]
    [InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    internal interface IAudioClient
    {
        [PreserveSig]
        int Initialize(uint shareMode, uint flags, long bufferDuration, long periodicity, IntPtr format, IntPtr sessionGuid);

        [PreserveSig]
        int GetBufferSize(out uint bufferFrames);

        [PreserveSig]
        int GetStreamLatency(out long latency);

        [PreserveSig]
        int GetCurrentPadding(out uint padding);

        [PreserveSig]
        int IsFormatSupported(uint shareMode, IntPtr format, out IntPtr closestFormat);

        [PreserveSig]
        int GetMixFormat(out IntPtr format);

        [PreserveSig]
        int GetDevicePeriod(out long defaultPeriod, out long minimumPeriod);

        [PreserveSig]
        int Start();

        [PreserveSig]
        int Stop();

        [PreserveSig]
        int Reset();

        [PreserveSig]
        int SetEventHandle(IntPtr eventHandle);

        [PreserveSig]
        int GetService(ref Guid serviceId, out IntPtr servicePointer);
    }

    [ComImport]
    [Guid("C8ADBD64-E71E-48A0-A4DE-185C395CD317")]
    [InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    internal interface IAudioCaptureClient
    {
        [PreserveSig]
        int GetBuffer(
            out IntPtr data,
            out uint frames,
            out uint flags,
            out ulong devicePosition,
            out ulong qpcPosition);

        [PreserveSig]
        int ReleaseBuffer(uint frames);

        [PreserveSig]
        int GetNextPacketSize(out uint packetFrames);
    }

    internal static class WasapiInterop
    {
        internal static readonly Guid DeviceEnumeratorClsid = new Guid("BCDE0395-E52F-467C-8E3D-C4579291692E");
        internal static readonly Guid AudioClientIid = new Guid("1CB9AD4C-DBFA-4C32-B178-C2F3A568A702");
        internal static readonly Guid AudioCaptureClientIid = new Guid("C8ADBD64-E71E-48A0-A4DE-185C395CD317");

        internal const uint DataFlowRender = 0;
        internal const uint DataFlowCapture = 1;
        internal const uint RoleMultimedia = 1;
        internal const uint RoleCommunications = 2;
        internal const uint ShareModeShared = 0;
        internal const uint StreamFlagLoopback = 0x00020000;
        internal const uint BufferFlagDataDiscontinuity = 0x00000001;
        internal const uint BufferFlagSilent = 0x00000002;
        internal const uint ClsCtxAll = 23;

        internal static IMMDeviceEnumerator CreateEnumerator()
        {
            Type type = Type.GetTypeFromCLSID(DeviceEnumeratorClsid);
            if (type == null)
                throw new InvalidOperationException("Windows Audio device enumerator is unavailable.");
            return (IMMDeviceEnumerator)Activator.CreateInstance(type);
        }

        internal static IAudioClient ActivateAudioClient(IMMDevice device)
        {
            Guid id = AudioClientIid;
            IntPtr pointer;
            int hr = device.Activate(ref id, ClsCtxAll, IntPtr.Zero, out pointer);
            ThrowIfFailed(hr, "IMMDevice.Activate(IAudioClient)");
            try
            {
                return (IAudioClient)Marshal.GetObjectForIUnknown(pointer);
            }
            finally
            {
                if (pointer != IntPtr.Zero)
                    Marshal.Release(pointer);
            }
        }

        internal static IAudioCaptureClient GetCaptureClient(IAudioClient client)
        {
            Guid id = AudioCaptureClientIid;
            IntPtr pointer;
            int hr = client.GetService(ref id, out pointer);
            ThrowIfFailed(hr, "IAudioClient.GetService(IAudioCaptureClient)");
            try
            {
                return (IAudioCaptureClient)Marshal.GetObjectForIUnknown(pointer);
            }
            finally
            {
                if (pointer != IntPtr.Zero)
                    Marshal.Release(pointer);
            }
        }

        internal static WasapiFormat ReadMixFormat(IntPtr pointer)
        {
            if (pointer == IntPtr.Zero)
                throw new InvalidOperationException("WASAPI returned a null mix format.");
            // The caller retains ownership of the CO Task Mem pointer and
            // frees it after Initialize has consumed the format.
            int tag = Marshal.ReadInt16(pointer, 0) & 0xffff;
            WasapiFormat format = new WasapiFormat();
            format.Channels = Marshal.ReadInt16(pointer, 2) & 0xffff;
            format.SampleRate = Marshal.ReadInt32(pointer, 4);
            format.BlockAlign = Marshal.ReadInt16(pointer, 12) & 0xffff;
            format.BitsPerSample = Marshal.ReadInt16(pointer, 14) & 0xffff;

            if (tag == 0xfffe) // WAVEFORMATEXTENSIBLE
            {
                // SubFormat is a GUID at offset 24; its first DWORD is Data1.
                // Reading it directly also works on .NET Framework 4.8, where
                // System.Guid does not expose a public Data1 property.
                tag = Marshal.ReadInt32(pointer, 24) & 0xffff;
            }

            format.IsFloat = tag == 3;
            if (tag != 1 && !format.IsFloat)
                throw new InvalidOperationException("Unsupported WASAPI format tag " + tag + ".");
            if (format.Channels <= 0 || format.SampleRate <= 0 || format.BlockAlign <= 0)
                throw new InvalidOperationException("WASAPI returned an invalid mix format.");
            if (format.IsFloat && format.BitsPerSample != 32 && format.BitsPerSample != 64)
                throw new InvalidOperationException("Unsupported floating-point WASAPI format.");
            if (!format.IsFloat && format.BitsPerSample != 16 &&
                format.BitsPerSample != 24 && format.BitsPerSample != 32)
                throw new InvalidOperationException("Unsupported integer WASAPI format.");
            if (format.BlockAlign < format.Channels * format.BytesPerSample)
                throw new InvalidOperationException("WASAPI block alignment is invalid.");
            return format;
        }

        internal static void ThrowIfFailed(int hr, string operation)
        {
            if (hr < 0)
                throw new COMException(operation + " failed (HRESULT 0x" + hr.ToString("X8") + ").", hr);
        }

        internal static void ReleaseComObject(object value)
        {
            if (value != null && Marshal.IsComObject(value))
                Marshal.FinalReleaseComObject(value);
        }
    }
}
