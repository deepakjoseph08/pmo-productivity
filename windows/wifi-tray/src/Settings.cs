using System;
using System.Collections.Generic;
using System.Drawing;
using System.Globalization;
using System.IO;
using System.Text.RegularExpressions;

namespace WiFiTray
{
    // Colours and sizes used by every window. settings.ini can change the colours.
    internal static class Theme
    {
        public static Color Back = Color.FromArgb(255, 255, 255);
        public static Color Main = Color.FromArgb(18, 38, 79);
        public static Color Time = Color.FromArgb(211, 32, 47);
        public static Color Soft = Color.FromArgb(227, 232, 242);
        public static Color Muted = Color.FromArgb(93, 106, 134);

        public static readonly float Scale = ReadScale();

        public static int Px(float logical) { return (int)Math.Round(logical * Scale); }

        public static Color Mix(Color a, Color b, float share)
        {
            return Color.FromArgb((int)(a.R + (b.R - a.R) * share), (int)(a.G + (b.G - a.G) * share),
                (int)(a.B + (b.B - a.B) * share));
        }

        private static float ReadScale()
        {
            using (Graphics g = Graphics.FromHwnd(IntPtr.Zero)) return g.DpiX / 96f;
        }
    }

    internal static class Settings
    {
        public static int[] Presets = { 5, 10, 15, 30, 45 };

        // Returns one message per problem. A problem never stops the app: the built-in value stays.
        public static List<string> Load(string path)
        {
            if (!File.Exists(path)) return new List<string>();
            try
            {
                return Apply(File.ReadAllLines(path));
            }
            catch (IOException error) { return new List<string> { error.Message }; }
            catch (UnauthorizedAccessException error) { return new List<string> { error.Message }; }
        }

        internal static List<string> Apply(string[] lines)
        {
            var problems = new List<string>();
            foreach (string raw in lines)
            {
                string line = raw.Trim();
                if (line.Length == 0 || line[0] == '#') continue;
                int equals = line.IndexOf('=');
                string name = equals < 0 ? line : line.Substring(0, equals).Trim().ToLowerInvariant();
                string value = equals < 0 ? "" : line.Substring(equals + 1).Trim();
                if (!Set(name, value)) problems.Add("Check \"" + name + "\" in settings.ini.");
            }
            return problems;
        }

        private static bool Set(string name, string value)
        {
            switch (name)
            {
                case "presets": return SetPresets(value);
                case "background": return SetColor(value, ref Theme.Back);
                case "main": return SetColor(value, ref Theme.Main);
                case "time": return SetColor(value, ref Theme.Time);
                case "soft": return SetColor(value, ref Theme.Soft);
                case "muted": return SetColor(value, ref Theme.Muted);
                default: return false;
            }
        }

        private static bool SetPresets(string value)
        {
            var minutes = new List<int>();
            foreach (string part in value.Split(','))
            {
                int number;
                if (!int.TryParse(part.Trim(), NumberStyles.None, CultureInfo.InvariantCulture, out number)) return false;
                if (number < 1 || number > 59) return false;
                minutes.Add(number);
            }
            if (minutes.Count > 8) return false;
            Presets = minutes.ToArray();
            return true;
        }

        private static bool SetColor(string value, ref Color color)
        {
            if (!Regex.IsMatch(value, "^#[0-9a-fA-F]{6}$")) return false;
            color = ColorTranslator.FromHtml(value);
            return true;
        }
    }
}
