using System;

namespace PicoCast.Audio
{
    /// <summary>
    /// Converts a WASAPI packet to signed 16-bit stereo and resamples it to
    /// 48 kHz. One frame of history is retained so linear interpolation does
    /// not click at packet boundaries. All arrays are reused after startup.
    /// </summary>
    internal sealed class PcmResampler
    {
        internal const int OutputSampleRate = 48000;
        private readonly WasapiFormat _format;
        private readonly double _sourceFramesPerOutputFrame;
        private short[] _stereo;
        private byte[] _output;
        private long _baseFrame;
        private double _nextSourceFrame;
        private short _previousLeft;
        private short _previousRight;
        private bool _havePrevious;

        public PcmResampler(WasapiFormat format, int maximumFrames)
        {
            _format = format;
            _sourceFramesPerOutputFrame = format.SampleRate / (double)OutputSampleRate;
            _stereo = new short[0];
            _output = new byte[0];
            EnsureCapacity(Math.Max(1, maximumFrames));
            Reset();
        }

        public byte[] Output { get { return _output; } }
        public int OutputLength { get; private set; }

        public void Reset()
        {
            _baseFrame = 0;
            _nextSourceFrame = 0;
            _previousLeft = 0;
            _previousRight = 0;
            _havePrevious = false;
            OutputLength = 0;
        }

        public void Convert(byte[] source, int byteCount, bool discontinuity)
        {
            if (source == null)
                throw new ArgumentNullException("source");
            if (discontinuity)
                Reset();
            if (byteCount < 0 || byteCount > source.Length)
                throw new ArgumentOutOfRangeException("byteCount");

            int frameSize = _format.BlockAlign;
            if (frameSize <= 0 || byteCount % frameSize != 0)
                throw new InvalidOperationException("WASAPI packet is not frame aligned.");
            int frames = byteCount / frameSize;
            if (frames == 0)
            {
                OutputLength = 0;
                return;
            }

            EnsureCapacity(frames);
            ConvertToStereo(source, frames);
            Resample(frames);
        }

        private void EnsureCapacity(int frames)
        {
            int requiredStereo = checked(frames * 2);
            if (_stereo.Length < requiredStereo)
                _stereo = new short[requiredStereo];

            // Include a few frames of lookahead and rounding headroom. The
            // normal WASAPI buffer-size allocation makes this a startup-only
            // allocation in almost all configurations.
            double estimated = (frames + 8.0) / _sourceFramesPerOutputFrame + 16.0;
            int requiredOutput = checked((int)Math.Ceiling(estimated) * 4);
            if (_output.Length < requiredOutput)
                _output = new byte[requiredOutput];
        }

        private void ConvertToStereo(byte[] source, int frames)
        {
            int channels = _format.Channels;
            int bytesPerSample = _format.BytesPerSample;
            int blockAlign = _format.BlockAlign;

            for (int frame = 0; frame < frames; frame++)
            {
                int inputOffset = frame * blockAlign;
                short left;
                short right;
                if (channels == 1)
                {
                    left = right = ReadSample(source, inputOffset);
                }
                else if (channels == 2)
                {
                    left = ReadSample(source, inputOffset);
                    right = ReadSample(source, inputOffset + bytesPerSample);
                }
                else
                {
                    // A deterministic, allocation-free downmix for 5.1/7.1
                    // devices: average all channels into both output channels.
                    int sum = 0;
                    for (int channel = 0; channel < channels; channel++)
                        sum += ReadSample(source, inputOffset + channel * bytesPerSample);
                    left = right = (short)(sum / channels);
                }
                _stereo[frame * 2] = left;
                _stereo[frame * 2 + 1] = right;
            }
        }

        private short ReadSample(byte[] source, int offset)
        {
            if (_format.IsFloat)
            {
                double sample;
                if (_format.BitsPerSample == 32)
                    sample = BitConverter.ToSingle(source, offset);
                else
                    sample = BitConverter.ToDouble(source, offset);
                if (double.IsNaN(sample))
                    sample = 0;
                if (sample > 1.0) sample = 1.0;
                if (sample < -1.0) sample = -1.0;
                return (short)(sample * 32767.0);
            }

            if (_format.BitsPerSample == 16)
            {
                return (short)(source[offset] | (source[offset + 1] << 8));
            }
            if (_format.BitsPerSample == 24)
            {
                int value = source[offset] |
                    (source[offset + 1] << 8) |
                    (source[offset + 2] << 16);
                if ((value & 0x00800000) != 0)
                    value |= unchecked((int)0xff000000);
                return (short)(value >> 8);
            }

            int integer = source[offset] |
                (source[offset + 1] << 8) |
                (source[offset + 2] << 16) |
                (source[offset + 3] << 24);
            return (short)(integer >> 16);
        }

        private void Resample(int frames)
        {
            OutputLength = 0;
            long endFrame = _baseFrame + frames;

            while (true)
            {
                // This guard matters only for unusually tiny packets or a
                // device rate change; normal packets never take this branch.
                if (_nextSourceFrame < _baseFrame - 1)
                    _nextSourceFrame = _baseFrame - 1;

                long leftIndex = (long)Math.Floor(_nextSourceFrame);
                double fraction = _nextSourceFrame - leftIndex;
                if (leftIndex >= endFrame)
                    break;
                if (leftIndex < _baseFrame - 1)
                    continue;

                if (fraction < 0.0000001)
                {
                    short leftExact = ReadFrame(leftIndex, frames, 0);
                    short rightExact = ReadFrame(leftIndex, frames, 1);
                    WriteOutput(leftExact, rightExact);
                    _nextSourceFrame += _sourceFramesPerOutputFrame;
                    continue;
                }

                long rightIndex = leftIndex + 1;
                if (rightIndex >= endFrame)
                    break; // Wait for the first frame of the next packet.

                short left0 = ReadFrame(leftIndex, frames, 0);
                short right0 = ReadFrame(leftIndex, frames, 1);
                short left1 = ReadFrame(rightIndex, frames, 0);
                short right1 = ReadFrame(rightIndex, frames, 1);
                short left = Interpolate(left0, left1, fraction);
                short right = Interpolate(right0, right1, fraction);
                WriteOutput(left, right);
                _nextSourceFrame += _sourceFramesPerOutputFrame;
            }

            int last = (frames - 1) * 2;
            _previousLeft = _stereo[last];
            _previousRight = _stereo[last + 1];
            _havePrevious = true;
            _baseFrame = endFrame;
        }

        private short ReadFrame(long index, int frames, int channel)
        {
            if (index == _baseFrame - 1 && _havePrevious)
                return channel == 0 ? _previousLeft : _previousRight;
            long offset = (index - _baseFrame) * 2 + channel;
            if (offset < 0 || offset >= frames * 2)
                return 0;
            return _stereo[(int)offset];
        }

        private static short Interpolate(short first, short second, double fraction)
        {
            double value = first + (second - first) * fraction;
            int rounded = (int)(value + (value >= 0 ? 0.5 : -0.5));
            if (rounded > short.MaxValue) return short.MaxValue;
            if (rounded < short.MinValue) return short.MinValue;
            return (short)rounded;
        }

        private void WriteOutput(short left, short right)
        {
            if (OutputLength + 4 > _output.Length)
            {
                // Defensive growth for unusual device rates/packet sizes. The
                // normal path has already precomputed enough capacity.
                int newLength = Math.Max(_output.Length * 2, OutputLength + 4);
                Array.Resize(ref _output, newLength);
            }
            _output[OutputLength++] = (byte)(left & 0xff);
            _output[OutputLength++] = (byte)((left >> 8) & 0xff);
            _output[OutputLength++] = (byte)(right & 0xff);
            _output[OutputLength++] = (byte)((right >> 8) & 0xff);
        }
    }
}
