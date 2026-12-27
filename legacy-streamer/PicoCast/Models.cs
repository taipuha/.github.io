using System;
using System.Collections.Generic;
using System.IO;
using System.Xml.Serialization;

namespace PicoCast
{
    public enum SourceKind
    {
        Screen,
        Window,
        Image,
        AudioInput
    }

    public enum AudioKind
    {
        Desktop,
        Microphone
    }

    public enum OutputKind
    {
        None,
        Recording,
        Streaming
    }

    /// <summary>A serializable scene source. Hwnd is stored as long so profiles
    /// remain portable between 32-bit and 64-bit profile editors.</summary>
    public sealed class SourceItem
    {
        public string Name { get; set; }
        public SourceKind Kind { get; set; }
        public bool Enabled { get; set; }
        public long Hwnd { get; set; }
        public string WindowTitle { get; set; }
        public string ImagePath { get; set; }
        public AudioKind AudioChannel { get; set; }
        public float Volume { get; set; }
        public int X { get; set; }
        public int Y { get; set; }
        public int Width { get; set; }
        public int Height { get; set; }

        public SourceItem()
        {
            Name = Localization.T("Source");
            Enabled = true;
            Volume = 1.0f;
            Width = 1280;
            Height = 720;
        }

        public SourceItem Clone()
        {
            return (SourceItem)MemberwiseClone();
        }

        public override string ToString()
        {
            return (Enabled ? string.Empty : Localization.T("[off] ")) + Name + "  (" + Localization.T(Kind.ToString()) + ")";
        }
    }

    public sealed class Scene
    {
        public string Name { get; set; }
        public List<SourceItem> Sources { get; set; }

        public Scene()
        {
            Name = Localization.T("Scene");
            Sources = new List<SourceItem>();
        }

        public Scene Clone()
        {
            Scene copy = new Scene();
            copy.Name = Name;
            copy.Sources = new List<SourceItem>();
            foreach (SourceItem source in Sources)
            {
                copy.Sources.Add(source.Clone());
            }
            return copy;
        }

        public override string ToString()
        {
            return Name;
        }
    }

    public sealed class OutputProfile
    {
        public string Name { get; set; }
        public int Width { get; set; }
        public int Height { get; set; }
        public int FrameRate { get; set; }
        public string RateControl { get; set; }
        public int Crf { get; set; }
        public int VideoBitrateKbps { get; set; }
        public int AudioBitrateKbps { get; set; }
        public string Preset { get; set; }
        public string Tune { get; set; }
        public string PixelFormat { get; set; }

        public OutputProfile()
        {
            Name = "Legacy 720p30";
            Width = 1280;
            Height = 720;
            FrameRate = 30;
            RateControl = "CRF";
            Crf = 24;
            VideoBitrateKbps = 3000;
            AudioBitrateKbps = 96;
            Preset = "ultrafast";
            Tune = "zerolatency";
            PixelFormat = "yuv420p";
        }

        public OutputProfile Clone()
        {
            return (OutputProfile)MemberwiseClone();
        }

        public void Validate()
        {
            if (Width < 160 || Width > 1920 || Height < 90 || Height > 1080)
                throw new InvalidOperationException("Video dimensions must be between 160x90 and 1920x1080.");
            if ((Width & 1) != 0 || (Height & 1) != 0)
                throw new InvalidOperationException("yuv420p requires even width and height.");
            if (FrameRate < 1 || FrameRate > 60)
                throw new InvalidOperationException("Frame rate must be between 1 and 60 FPS.");
            if (RateControl != "CRF" && RateControl != "CBR")
                throw new InvalidOperationException("Rate control must be CRF or CBR.");
            if (Crf < 0 || Crf > 51)
                throw new InvalidOperationException("CRF must be between 0 and 51.");
            if (VideoBitrateKbps < 100 || VideoBitrateKbps > 50000)
                throw new InvalidOperationException("Video bitrate must be between 100 and 50000 kbps.");
            if (AudioBitrateKbps < 32 || AudioBitrateKbps > 256)
                throw new InvalidOperationException("Audio bitrate must be between 32 and 256 kbps.");
            if (Preset != "ultrafast")
                throw new InvalidOperationException("This low-end profile intentionally supports only the ultrafast preset.");
            if (Tune != "zerolatency")
                throw new InvalidOperationException("This low-latency profile intentionally supports only zerolatency tune.");
            if (PixelFormat != "yuv420p")
                throw new InvalidOperationException("The output pixel format must be yuv420p.");
        }
    }

    public sealed class AppSettings
    {
        public bool PreviewEnabled { get; set; }
        public string Language { get; set; }
        public string FfmpegPath { get; set; }
        public string RecordDirectory { get; set; }
        public string StreamUrl { get; set; }
        public List<Scene> Scenes { get; set; }
        public List<OutputProfile> Profiles { get; set; }
        public string ActiveProfileName { get; set; }

        public AppSettings()
        {
            PreviewEnabled = false; // Preview off is the low-power default.
            Language = "ru";
            FfmpegPath = "ffmpeg.exe";
            RecordDirectory = Path.Combine(
                Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
                "PicoCast",
                "Recordings");
            StreamUrl = string.Empty;
            Scenes = new List<Scene>();
            Profiles = new List<OutputProfile>();
            ActiveProfileName = "Legacy 720p30";
        }

        public static AppSettings CreateDefault()
        {
            AppSettings settings = new AppSettings();
            OutputProfile profile = new OutputProfile();
            settings.Profiles.Add(profile);

            Scene scene = new Scene();
            scene.Name = Localization.T("Main");
            scene.Sources.Add(new SourceItem
            {
                Name = Localization.T("Screen capture"),
                Kind = SourceKind.Screen,
                Enabled = true,
                X = 0,
                Y = 0,
                Width = profile.Width,
                Height = profile.Height
            });
            scene.Sources.Add(new SourceItem
            {
                Name = Localization.T("Desktop audio"),
                Kind = SourceKind.AudioInput,
                AudioChannel = AudioKind.Desktop,
                Enabled = true,
                Volume = 0.8f
            });
            scene.Sources.Add(new SourceItem
            {
                Name = Localization.T("Microphone"),
                Kind = SourceKind.AudioInput,
                AudioChannel = AudioKind.Microphone,
                Enabled = true,
                Volume = 0.9f
            });
            settings.Scenes.Add(scene);
            return settings;
        }

        [XmlIgnore]
        public OutputProfile ActiveProfile
        {
            get
            {
                if (Profiles == null || Profiles.Count == 0)
                    return new OutputProfile();
                foreach (OutputProfile profile in Profiles)
                {
                    if (string.Equals(profile.Name, ActiveProfileName, StringComparison.OrdinalIgnoreCase))
                        return profile;
                }
                return Profiles[0];
            }
        }

        public AppSettings Clone()
        {
            AppSettings copy = new AppSettings();
            copy.PreviewEnabled = PreviewEnabled;
            copy.Language = Language;
            copy.FfmpegPath = FfmpegPath;
            copy.RecordDirectory = RecordDirectory;
            copy.StreamUrl = StreamUrl;
            copy.ActiveProfileName = ActiveProfileName;
            copy.Scenes = new List<Scene>();
            copy.Profiles = new List<OutputProfile>();
            if (Scenes != null)
                foreach (Scene scene in Scenes)
                    copy.Scenes.Add(scene.Clone());
            if (Profiles != null)
                foreach (OutputProfile profile in Profiles)
                    copy.Profiles.Add(profile.Clone());
            return copy;
        }

        public void CopyFrom(AppSettings other)
        {
            PreviewEnabled = other.PreviewEnabled;
            Language = other.Language;
            FfmpegPath = other.FfmpegPath;
            RecordDirectory = other.RecordDirectory;
            StreamUrl = other.StreamUrl;
            ActiveProfileName = other.ActiveProfileName;
            AppSettings clone = other.Clone();
            Scenes = clone.Scenes;
            Profiles = clone.Profiles;
        }
    }
}
