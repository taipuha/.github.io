using System;

namespace PicoCast.Audio
{
    /// <summary>A bounded, single-producer/single-consumer PCM ring.</summary>
    internal sealed class AudioChannel
    {
        // Two seconds of 48 kHz, stereo, signed 16-bit audio per channel.
        private const int RingLength = 48000 * 2 * 2 * 2;
        private readonly byte[] _ring;
        private readonly object _sync;
        private readonly object _conversionSync;
        private int _readPosition;
        private int _writePosition;
        private int _count;
        private PcmResampler _resampler;
        private byte[] _silence;
        private volatile bool _enabled;

        public AudioChannel(bool enabled)
        {
            _ring = new byte[RingLength];
            _sync = new object();
            _conversionSync = new object();
            _enabled = enabled;
        }

        public bool Enabled
        {
            get { return _enabled; }
            set
            {
                // A device enable/disable must not reset a resampler while a
                // packet is being converted on the WASAPI thread.
                lock (_conversionSync)
                {
                    lock (_sync)
                    {
                        if (_enabled == value)
                            return;
                        _enabled = value;
                        ClearLocked();
                        if (_resampler != null)
                            _resampler.Reset();
                    }
                }
            }
        }

        public void SetFormat(WasapiFormat format, int bufferFrames)
        {
            if (format == null)
                throw new ArgumentNullException("format");
            lock (_conversionSync)
            {
                lock (_sync)
                {
                    int maximumFrames = Math.Max(1, bufferFrames + 4096);
                    _resampler = new PcmResampler(format, maximumFrames);
                    _silence = new byte[checked(maximumFrames * format.BlockAlign)];
                    ClearLocked();
                }
            }
        }

        /// <summary>Called by one WASAPI capture thread for that channel.</summary>
        public void WriteNative(byte[] source, int byteCount, bool silent, bool discontinuity)
        {
            lock (_conversionSync)
            {
                PcmResampler resampler;
                lock (_sync)
                {
                    if (_resampler == null)
                        return;
                    if (discontinuity)
                    {
                        _resampler.Reset();
                        ClearLocked();
                    }
                    resampler = _resampler;
                }

                if (silent)
                {
                    lock (_sync)
                    {
                        if (_silence.Length < byteCount)
                            _silence = new byte[byteCount];
                        Array.Clear(_silence, 0, byteCount);
                        source = _silence;
                    }
                }

                resampler.Convert(source, byteCount, false);
                byte[] converted = resampler.Output;
                int convertedLength = resampler.OutputLength;
                if (convertedLength == 0)
                    return;

                lock (_sync)
                {
                    if (!ReferenceEquals(resampler, _resampler))
                        return;
                    WriteRingLocked(converted, convertedLength);
                }
            }
        }

        /// <summary>Reads exactly frames * 4 bytes, inserting silence on underrun.
        /// The mixer always consumes a fixed-size block.</summary>
        public void Read(byte[] destination, int offset, int frames)
        {
            if (destination == null)
                throw new ArgumentNullException("destination");
            int requested = checked(frames * 4);
            if (offset < 0 || offset + requested > destination.Length)
                throw new ArgumentOutOfRangeException("offset");

            lock (_sync)
            {
                if (!_enabled)
                {
                    Array.Clear(destination, offset, requested);
                    return;
                }

                int available = Math.Min(_count, requested);
                int copied = 0;
                while (copied < available)
                {
                    int part = Math.Min(available - copied, _ring.Length - _readPosition);
                    Buffer.BlockCopy(_ring, _readPosition, destination, offset + copied, part);
                    _readPosition = (_readPosition + part) % _ring.Length;
                    copied += part;
                }
                if (copied < _count)
                    _count -= copied;
                else
                    _count = 0;
                if (available < requested)
                    Array.Clear(destination, offset + available, requested - available);
            }
        }

        public void Clear()
        {
            lock (_conversionSync)
            {
                lock (_sync)
                {
                    ClearLocked();
                    if (_resampler != null)
                        _resampler.Reset();
                }
            }
        }

        private void ClearLocked()
        {
            _readPosition = 0;
            _writePosition = 0;
            _count = 0;
            Array.Clear(_ring, 0, _ring.Length);
        }

        private void WriteRingLocked(byte[] source, int byteCount)
        {
            int offset = 0;
            if (byteCount > _ring.Length)
            {
                offset = byteCount - _ring.Length;
                byteCount = _ring.Length;
            }

            int free = _ring.Length - _count;
            if (byteCount > free)
            {
                // Drop complete stereo frames, never half a sample frame.
                int drop = byteCount - free;
                drop = ((drop + 3) / 4) * 4;
                if (drop > _count)
                    drop = _count;
                _readPosition = (_readPosition + drop) % _ring.Length;
                _count -= drop;
            }

            int first = Math.Min(byteCount, _ring.Length - _writePosition);
            Buffer.BlockCopy(source, offset, _ring, _writePosition, first);
            int second = byteCount - first;
            if (second > 0)
                Buffer.BlockCopy(source, offset + first, _ring, 0, second);
            _writePosition = (_writePosition + byteCount) % _ring.Length;
            _count += byteCount;
        }
    }
}
