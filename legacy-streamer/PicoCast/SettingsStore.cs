using System;
using System.IO;
using System.Xml.Serialization;

namespace PicoCast
{
    /// <summary>Small XML settings store; no third-party configuration package.</summary>
    public sealed class SettingsStore
    {
        private readonly string _directory;
        private readonly string _settingsPath;
        private readonly XmlSerializer _serializer;

        public SettingsStore()
        {
            _directory = Path.Combine(
                Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
                "PicoCast");
            _settingsPath = Path.Combine(_directory, "settings.xml");
            _serializer = new XmlSerializer(typeof(AppSettings));
        }

        public AppSettings Load()
        {
            if (!File.Exists(_settingsPath))
                return AppSettings.CreateDefault();
            using (FileStream stream = File.OpenRead(_settingsPath))
            {
                AppSettings settings = (AppSettings)_serializer.Deserialize(stream);
                if (string.IsNullOrWhiteSpace(settings.Language))
                    settings.Language = "ru";
                if (settings.Scenes == null || settings.Scenes.Count == 0)
                    return AppSettings.CreateDefault();
                if (settings.Profiles == null || settings.Profiles.Count == 0)
                    settings.Profiles.Add(new OutputProfile());
                return settings;
            }
        }

        public void Save(AppSettings settings)
        {
            Directory.CreateDirectory(_directory);
            string temporary = _settingsPath + ".tmp";
            using (FileStream stream = File.Create(temporary))
            {
                _serializer.Serialize(stream, settings);
            }
            try
            {
                if (File.Exists(_settingsPath))
                {
                    string backup = _settingsPath + ".bak";
                    File.Replace(temporary, _settingsPath, backup);
                    if (File.Exists(backup))
                        File.Delete(backup);
                }
                else
                {
                    File.Move(temporary, _settingsPath);
                }
            }
            catch (IOException)
            {
                // Some network/legacy filesystems do not implement Replace.
                File.Copy(temporary, _settingsPath, true);
                File.Delete(temporary);
            }
        }

        public string SettingsPath
        {
            get { return _settingsPath; }
        }
    }
}
