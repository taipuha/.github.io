using System;
using System.Collections.Generic;
using System.Windows.Forms;

namespace PicoCast
{
    /// <summary>Small built-in English/Russian string table for the WinForms UI.</summary>
    internal static class Localization
    {
        private static string _language = "ru";

        private static readonly Dictionary<string, string> Russian =
            new Dictionary<string, string>(StringComparer.Ordinal)
            {
                { "PicoCast - lightweight legacy streaming", "PicoCast — лёгкий стример для старых ПК" },
                { "SCENES", "СЦЕНЫ" },
                { "SOURCES", "ИСТОЧНИКИ" },
                { "Add", "Добавить" },
                { "Remove", "Удалить" },
                { "Screen capture", "Захват экрана" },
                { "Window capture...", "Захват окна..." },
                { "Static image...", "Статическое изображение..." },
                { "Desktop audio", "Аудио системы" },
                { "Microphone", "Микрофон" },
                { "Properties", "Свойства" },
                { "Preview", "Предпросмотр" },
                { "  Preview off saves render work; encoding continues when an output is active.", "  Выключенный предпросмотр экономит ресурсы; кодирование продолжается при активном выходе." },
                { "DESKTOP AUDIO", "АУДИО СИСТЕМЫ" },
                { "MICROPHONE", "МИКРОФОН" },
                { "-60.0 dB", "-60.0 дБ" },
                { "dB", "дБ" },
                { "Start Recording", "Начать запись" },
                { "Stop Recording", "Остановить запись" },
                { "Start Streaming", "Начать трансляцию" },
                { "Stop Streaming", "Остановить трансляцию" },
                { "Settings", "Настройки" },
                { "Ready - preview is off by default", "Готов — предпросмотр выключен по умолчанию" },
                { "Ready - capture is suspended", "Готов — захват приостановлен" },
                { "Preview only", "Только предпросмотр" },
                { "Recording", "Запись" },
                { "Streaming", "Трансляция" },
                { "F9 record   F10 stream   F11 preview", "F9 запись   F10 трансляция   F11 предпросмотр" },
                { "Scene", "Сцена" },
                { "Scene {0}", "Сцена {0}" },
                { "Main", "Основная" },
                { "Source", "Источник" },
                { "Screen", "Экран" },
                { "Window", "Окно" },
                { "Image", "Изображение" },
                { "AudioInput", "Аудио" },
                { "[off] ", "[выкл] " },
                { "Keep at least one scene.", "Оставьте хотя бы одну сцену." },
                { "Window capture", "Захват окна" },
                { "Stop the active stream first.", "Сначала остановите активную трансляцию." },
                { "Stop the active recording first.", "Сначала остановите активную запись." },
                { "Stop the active output before opening video settings.", "Остановите активный выход перед открытием настроек видео." },
                { "Global hotkeys unavailable: ", "Глобальные горячие клавиши недоступны: " },
                { "PicoCast output stopped", "Выход PicoCast остановлен" },
                { "Could not stop cleanly: ", "Не удалось корректно завершить работу: " },
                { "Settings could not be loaded; defaults were used. ", "Не удалось загрузить настройки; используются значения по умолчанию. " },
                { "Settings and profiles", "Настройки и профили" },
                { "Show preview (can be toggled at any time)", "Показывать предпросмотр (можно включать в любой момент)" },
                { "Name:", "Название:" },
                { "Save as", "Сохранить как" },
                { "Output profile", "Профиль выхода" },
                { "Width", "Ширина" },
                { "Height", "Высота" },
                { "FPS", "FPS" },
                { "Video format", "Формат видео" },
                { "Rate control", "Регулирование потока" },
                { "Audio kbps", "Аудио, кбит/с" },
                { "Encoding", "Кодирование" },
                { "CRF (0-51)", "CRF (0-51)" },
                { "CBR video kbps", "Видео CBR, кбит/с" },
                { "Rate values", "Значения потока" },
                { "FFmpeg executable", "Исполняемый файл FFmpeg" },
                { "Recordings folder", "Папка для записей" },
                { "RTMP stream URL", "URL RTMP-трансляции" },
                { "Startup", "При запуске" },
                { "Default: libx264 / ultrafast / zerolatency / yuv420p. CBR is used for RTMP.", "По умолчанию: libx264 / ultrafast / zerolatency / yuv420p. Для RTMP используется CBR." },
                { "About", "О программе" },
                { "Cancel", "Отмена" },
                { "OK", "ОК" },
                { "Delete profile", "Удалить профиль" },
                { "Browse...", "Обзор..." },
                { "Enter a profile name first.", "Сначала введите название профиля." },
                { "At least one output profile is required.", "Нужен хотя бы один профиль выхода." },
                { "No output profile is selected.", "Профиль выхода не выбран." },
                { "The active profile needs a name.", "Активный профиль должен иметь название." },
                { "Select ffmpeg.exe.", "Выберите ffmpeg.exe." },
                { "Select a recordings folder.", "Выберите папку для записей." },
                { "Source properties", "Свойства источника" },
                { "Enabled", "Включён" },
                { "Name", "Название" },
                { "State", "Состояние" },
                { "Width / height", "Ширина / высота" },
                { "Image path", "Путь к изображению" },
                { "Select a window", "Выберите окно" },
                { "Select", "Выбрать" },
                { "Refresh", "Обновить" },
                { "Language", "Язык" },
                { "Recording saved.", "Запись сохранена." },
                { "Stop the active recording or stream before starting another output.", "Сначала остановите активную запись или трансляцию." },
                { "Enter an rtmp:// or rtmps:// stream URL in Settings.", "Введите rtmp:// или rtmps:// URL трансляции в настройках." },
                { "Stop the active output before changing video settings.", "Остановите активный выход перед изменением настроек видео." },
                { "The scene does not belong to this profile.", "Сцена не принадлежит этому профилю." },
                { "Video dimensions must be between 160x90 and 1920x1080.", "Размеры видео должны быть от 160x90 до 1920x1080." },
                { "yuv420p requires even width and height.", "Для yuv420p ширина и высота должны быть чётными." },
                { "Frame rate must be between 1 and 60 FPS.", "Частота кадров должна быть от 1 до 60 FPS." },
                { "Rate control must be CRF or CBR.", "Регулирование потока должно быть CRF или CBR." },
                { "CRF must be between 0 and 51.", "CRF должен быть от 0 до 51." },
                { "Video bitrate must be between 100 and 50000 kbps.", "Битрейт видео должен быть от 100 до 50000 кбит/с." },
                { "Audio bitrate must be between 32 and 256 kbps.", "Битрейт аудио должен быть от 32 до 256 кбит/с." },
                { "This low-end profile intentionally supports only the ultrafast preset.", "Этот профиль для старых ПК поддерживает только пресет ultrafast." },
                { "This low-end profile intentionally supports only zerolatency tune.", "Этот профиль для старых ПК поддерживает только настройку zerolatency." },
                { "The output pixel format must be yuv420p.", "Формат пикселей выхода должен быть yuv420p." },
                { "PicoCast could not start.\n\n", "PicoCast не удалось запустить.\n\n" }
            };

        internal static string Language
        {
            get { return _language; }
        }

        internal static void SetLanguage(string language)
        {
            _language = !string.IsNullOrWhiteSpace(language) &&
                language.StartsWith("en", StringComparison.OrdinalIgnoreCase) ? "en" : "ru";
        }

        internal static string T(string text)
        {
            if (string.IsNullOrEmpty(text) || _language == "en")
                return text;
            string translated;
            return Russian.TryGetValue(text, out translated) ? translated : text;
        }

        internal static string Format(string format, params object[] args)
        {
            return string.Format(T(format), args);
        }

        /// <summary>Translates static WinForms text without touching paths,
        /// profile names, scene names, combo-box values, or list contents.</summary>
        internal static void Apply(Control control)
        {
            if (control == null)
                return;
            if (control is Form || control is Label || control is Button ||
                control is CheckBox || control is RadioButton || control is GroupBox)
            {
                control.Text = T(control.Text);
            }
            if (control.ContextMenuStrip != null)
                Apply(control.ContextMenuStrip);
            foreach (Control child in control.Controls)
                Apply(child);
        }

        internal static void Apply(ContextMenuStrip menu)
        {
            if (menu == null)
                return;
            foreach (ToolStripItem item in menu.Items)
            {
                ToolStripMenuItem menuItem = item as ToolStripMenuItem;
                if (menuItem == null)
                    continue;
                menuItem.Text = T(menuItem.Text);
                Apply(menuItem.DropDown);
            }
        }
    }
}
