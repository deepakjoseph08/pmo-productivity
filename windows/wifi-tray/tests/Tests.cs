using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Threading;
using System.Windows.Forms;

namespace WiFiTray
{
    // Runs the real app code against a fake adapter. The real Wi-Fi is only ever read.
    internal static class Tests
    {
        private sealed class RecordingWifi : IWifi
        {
            public readonly List<string> Calls = new List<string>();
            public bool Fail;
            private volatile bool on = true;

            public WifiState GetState() { return on ? WifiState.On : WifiState.Off; }

            public void SetEnabled(bool enable)
            {
                Thread.Sleep(200);
                if (Fail) throw new InvalidOperationException("Access denied (test)");
                on = enable;
                lock (Calls) Calls.Add(enable ? "on" : "off");
            }
        }

        private static int failures;

        private static void Check(bool ok, string name)
        {
            Console.WriteLine((ok ? "PASS  " : "FAIL  ") + name);
            if (!ok) failures++;
        }

        private static bool PumpUntil(Func<bool> condition, int milliseconds)
        {
            Stopwatch watch = Stopwatch.StartNew();
            while (!condition())
            {
                if (watch.ElapsedMilliseconds > milliseconds) return false;
                Application.DoEvents();
                Thread.Sleep(10);
            }
            return true;
        }

        private static void Pump(int milliseconds) { PumpUntil(delegate { return false; }, milliseconds); }

        // The panel hides when another window takes focus, and a hidden button ignores clicks.
        // Show it first, so using the PC during the tests cannot make them fail.
        private static void Click(TrayApp app, Button button)
        {
            app.Panel.Show();
            button.PerformClick();
        }

        [System.Runtime.InteropServices.DllImport("user32.dll")]
        private static extern IntPtr SendMessage(IntPtr window, int message, IntPtr w, IntPtr l);

        [System.Runtime.InteropServices.DllImport("user32.dll")]
        private static extern IntPtr GetForegroundWindow();

        // Sends a real mouse click, without moving the user's pointer. x and y are from the centre.
        private static void ClickAt(Control control, double x, double y)
        {
            int px = control.Width / 2 + (int)Math.Round(x * Theme.Scale);
            int py = control.Height / 2 + (int)Math.Round(y * Theme.Scale);
            IntPtr at = (IntPtr)(py << 16 | px);
            SendMessage(control.Handle, 0x201, (IntPtr)1, at);    // Left button down
            SendMessage(control.Handle, 0x202, IntPtr.Zero, at);  // Left button up
        }

        private static void ClickNumber(Dial dial, int number)
        {
            double angle = number * 6 * Math.PI / 180;
            ClickAt(dial, 53 * Math.Sin(angle), -53 * Math.Cos(angle));
        }

        private static void Key(Dial dial, int key) { SendMessage(dial.Handle, 0x100, (IntPtr)key, IntPtr.Zero); }

        private static void CheckDial(Dial dial)
        {
            const int less = -21, more = 21, row = 16;
            bool all = true;
            dial.TotalSeconds = 7;
            for (int number = 0; number < 60; number += 5)
            {
                ClickNumber(dial, number);
                all &= dial.TotalSeconds == number * 60 + 7;
            }
            Check(all, "dial: every number sets the minutes, seconds unchanged");

            ClickNumber(dial, 15);
            ClickAt(dial, more, row);
            ClickAt(dial, more, row);
            Check(dial.TotalSeconds == 17 * 60 + 7, "dial: + adds one minute per click");
            ClickAt(dial, less, row);
            Check(dial.TotalSeconds == 16 * 60 + 7, "dial: - takes one minute off");

            ClickAt(dial, 18, -4);
            Check(dial.SettingSeconds, "dial: clicking the seconds switches to seconds");
            ClickNumber(dial, 30);
            ClickAt(dial, more, row);
            Check(dial.TotalSeconds == 16 * 60 + 31, "dial: numbers and + then set the seconds");
            ClickAt(dial, -18, -4);
            Check(!dial.SettingSeconds, "dial: clicking the minutes switches back");
            ClickAt(dial, 0, 17);
            Check(dial.SettingSeconds, "dial: clicking min/sec switches too");
            ClickAt(dial, 0, 17);

            int before = dial.TotalSeconds;
            ClickAt(dial, 60, 60);
            Check(dial.TotalSeconds == before, "dial: clicking the corner does nothing");

            dial.TotalSeconds = 0;
            ClickAt(dial, less, row);
            Key(dial, 0x28); // Down
            Key(dial, 0x25); // Left
            Check(dial.TotalSeconds == 0, "stops: - and the arrow keys stop at 0");
            dial.TotalSeconds = 59 * 60 + 59;
            Key(dial, 0x27); // Right
            Key(dial, 0x26); // Up
            ClickAt(dial, more, row);
            Check(dial.TotalSeconds == 59 * 60 + 59, "stops: + and the arrow keys stop at 59");

            Point top = dial.PointToScreen(new Point(dial.Width / 2, Theme.Px(18)));
            IntPtr screen = (IntPtr)(top.Y << 16 | (top.X & 0xFFFF));
            SendMessage(dial.Handle, 0x20A, (IntPtr)(120 << 16), screen); // Wheel up
            Check(dial.TotalSeconds == 59 * 60 + 59, "stops: scrolling stops at 59");
            dial.TotalSeconds = 0;
            SendMessage(dial.Handle, 0x20A, (IntPtr)(-120 << 16), screen); // Wheel down
            Check(dial.TotalSeconds == 0, "stops: scrolling stops at 0");
        }

        private static void CheckSettings()
        {
            Color main = Theme.Main;
            int[] presets = Settings.Presets;
            Check(Settings.Apply(new[] { "# note", "", "main = #010203", "presets = 1, 20,59" }).Count == 0
                && Theme.Main.ToArgb() == Color.FromArgb(1, 2, 3).ToArgb() && string.Join(",", Settings.Presets) == "1,20,59",
                "settings: colours and presets are read");
            Check(Settings.Apply(new[] { "main = blue", "presets = 0", "presets = 60", "presets = ten", "presets =",
                "presets = 1,2,3,4,5,6,7,8,9", "nonsense" }).Count == 7
                && Theme.Main.ToArgb() == Color.FromArgb(1, 2, 3).ToArgb() && Settings.Presets.Length == 3,
                "settings: each mistake is reported and changes nothing");
            Theme.Main = main;
            Settings.Presets = presets;
            string shipped = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "settings.ini");
            Check(File.Exists(shipped) && Settings.Load(shipped).Count == 0 && Theme.Main.ToArgb() == main.ToArgb()
                && string.Join(",", Settings.Presets) == "5,10,15,30,45", "settings: the supplied file matches the built-in values");
            Check(Settings.Load(shipped + ".missing").Count == 0, "settings: a missing file is fine");
        }

        // Moves a pretend pointer, so the user's real one is never touched.
        private static void OpenMenu(TrayApp app, Point icon, DateTime now)
        {
            app.BeginHover(icon, now);
            app.HoverTick(icon, now.AddMilliseconds(300));
        }

        private static void CheckHover(TrayApp app, RecordingWifi wifi, string folder)
        {
            Rectangle area = Screen.PrimaryScreen.WorkingArea;
            var icon = new Point(area.Right - 150, area.Bottom + 20);
            var away = new Point(area.Left + 50, area.Top + 50);
            DateTime now = DateTime.UtcNow;
            app.Panel.Hide();
            Pump(100);

            app.BeginHover(icon, now);
            app.HoverTick(icon, now.AddMilliseconds(100));
            Check(!app.Menu.Visible, "hover: passing over the icon does not open the menu");
            Check(!app.HoverTick(away, now.AddMilliseconds(200)) && !app.Menu.Visible, "hover: leaving early cancels it");

            OpenMenu(app, icon, now);
            Pump(200);
            Check(app.Menu.Visible, "hover: resting on the icon opens the menu");
            Check(GetForegroundWindow() != app.Menu.Handle, "hover: the menu does not take focus");
            Check(area.Contains(app.Menu.Bounds), "hover: the menu is fully on the screen");
            Check(app.Menu.PresetButtons.Count == 5 && app.Menu.NowButton.Visible && app.Menu.EnableButton.Visible
                && !app.Menu.StopButton.Visible, "hover: shows five presets, Now and Enable");
            Check(app.Menu.Heading.Text == "Turn Wi-Fi off in", "hover: heading when idle");
            Save(app.Menu, folder, "hover-idle.png");
            SaveIcon(app, folder, "icon-on.png");

            var inMenu = new Point(app.Menu.Left + 20, app.Menu.Top + 20);
            app.HoverTick(away, now.AddMilliseconds(1000));
            app.HoverTick(inMenu, now.AddMilliseconds(1400));
            app.HoverTick(inMenu, now.AddMilliseconds(5000));
            Check(app.Menu.Visible, "hover: stays open while moving from the icon to the menu");

            wifi.Calls.Clear();
            Pump(600);
            ClickAt(app.Menu.PresetButtons[2], 0, 0);
            Check(app.Countdown.Running && app.Panel.Dial.TotalSeconds == 15 * 60, "hover: a real click on 15 min starts 15:00");
            Check(GetForegroundWindow() != app.Menu.Handle, "hover: clicking the menu does not take focus");
            app.Menu.EnableButton.Press();
            app.Menu.StopButton.Press();
            Check(app.Countdown.Running, "hover: a double-click cannot cancel the new timer");
            Pump(600);
            Check(app.Menu.TimeLeft.Visible && app.Menu.TimeLeft.Text.StartsWith("14:5") || app.Menu.TimeLeft.Text == "15:00",
                "hover: shows the time left");
            Save(app.Menu, folder, "hover-running.png");
            SaveIcon(app, folder, "icon-counting.png");
            app.Menu.StopButton.Press();
            Check(!app.Countdown.Running && app.Menu.NowButton.Visible, "hover: Cancel stops the timer");
            Check(wifi.Calls.Count == 0, "hover: Wi-Fi untouched so far");

            Pump(600);
            app.Menu.NowButton.Press();
            Check(PumpUntil(delegate { return wifi.Calls.Count == 1; }, 3000) && wifi.Calls[0] == "off", "hover: Now turns Wi-Fi off");
            Pump(200);
            Check(app.Menu.Heading.Text == "Wi-Fi is off", "hover: heading says Wi-Fi is off");
            SaveIcon(app, folder, "icon-off.png");

            app.Menu.PresetButtons[0].Press();
            Pump(600);
            app.Menu.EnableButton.Press();
            Check(!app.Countdown.Running, "hover: Enable cancels the countdown at once");
            Check(app.Menu.EnableButton.Text == "Turning on...", "hover: Enable shows it is working");
            Pump(600);
            Check(string.Join(",", wifi.Calls) == "off,on" && app.Menu.EnableButton.Text == "Enable Wi-Fi", "hover: Enable turns Wi-Fi on");

            app.HoverTick(away, now.AddMilliseconds(20000));
            app.HoverTick(away, now.AddMilliseconds(20700));
            Check(!app.Menu.Visible, "hover: closes after the pointer leaves");

            OpenMenu(app, icon, now);
            app.ShowPanel();
            Check(app.Panel.Visible && !app.Menu.Visible, "hover: clicking the icon swaps the menu for the dial");
            app.BeginHover(icon, now);
            Check(!app.HoverTick(icon, now.AddMilliseconds(300)), "hover: no menu while the dial is open");

            foreach (int count in new[] { 1, 2, 3, 8 })
            {
                var some = new int[count];
                for (int i = 0; i < count; i++) some[i] = 59;
                using (var menu = new HoverMenu(some))
                {
                    bool fits = true;
                    foreach (Control a in menu.Controls)
                        foreach (Control b in menu.Controls)
                            if (a is Button && b is Button && a != b && a != menu.StopButton && b != menu.StopButton)
                                fits &= !a.Bounds.IntersectsWith(b.Bounds) && menu.ClientRectangle.Contains(a.Bounds);
                    Check(fits, "hover: " + count + " preset(s) fit without overlap");
                }
            }
        }

        private static void SaveIcon(TrayApp app, string folder, string name)
        {
            using (Bitmap bitmap = app.Tray.Icon.ToBitmap()) bitmap.Save(Path.Combine(folder, name));
        }

        private static void Save(Form form, string folder, string name)
        {
            using (var bitmap = new Bitmap(form.Width, form.Height))
            {
                form.DrawToBitmap(bitmap, new Rectangle(Point.Empty, bitmap.Size));
                bitmap.Save(Path.Combine(folder, name));
            }
        }

        [STAThread]
        private static int Main(string[] args)
        {
            Application.EnableVisualStyles();
            string folder = args[0];

            CheckSettings();

            var now = new DateTime(2026, 1, 1, 0, 0, 0, DateTimeKind.Utc);
            var countdown = new Countdown();
            countdown.Start(TimeSpan.FromSeconds(90), now);
            Check(Countdown.Format(countdown.SecondsLeft(now)) == "01:30", "countdown: shows 01:30");
            Check(countdown.TryFinish(now.AddSeconds(89.9)) == null, "countdown: not finished early");
            Check(countdown.TryFinish(now.AddSeconds(90)) == TimeSpan.Zero, "countdown: finishes at zero");
            Check(countdown.TryFinish(now.AddSeconds(91)) == null, "countdown: fires only once");

            Check(WmiWifi.IsWifi(9u, "Renamed"), "adapter: found by media type");
            Check(WmiWifi.IsWifi(null, "Wi-Fi"), "adapter: found by name");
            Check(!WmiWifi.IsWifi(14u, "Ethernet"), "adapter: Ethernet is ignored");
            Check(!WmiWifi.IsWifi(10u, "Bluetooth Network Connection"), "adapter: Bluetooth is ignored");
            Check(new WmiWifi().GetState() == WifiState.On, "adapter: real Wi-Fi reads as on (read-only)");

            var wifi = new RecordingWifi();
            var app = new TrayApp(wifi);
            var notices = new List<string>();
            app.Notify = delegate(string title, string text, ToolTipIcon kind) { notices.Add(title); }; // No real pop-ups.
            app.ShowPanel();
            Pump(300);
            Save(app.Panel, folder, "panel-idle.png");

            Check(app.Panel.Width * app.Panel.Height * 4 <= Theme.Px(300) * Theme.Px(424) + 2000, "panel: 75% smaller than before");
            CheckDial(app.Panel.Dial);
            CheckHover(app, wifi, folder);
            wifi.Calls.Clear();

            app.Panel.Dial.TotalSeconds = 3;
            Click(app, app.Panel.TimerButton);
            ClickNumber(app.Panel.Dial, 15);
            ClickAt(app.Panel.Dial, 21, 16);
            Check(app.Panel.Dial.TotalSeconds == 3, "dial: locked while counting down");
            Check(app.Countdown.Running, "app: Start begins the countdown");
            Check(app.Menu.TimeLeft.Text == "00:03", "app: hover menu shows 00:03");
            Pump(1300);
            Check(app.Menu.TimeLeft.Text == "00:02", "app: hover menu counts down");
            Check(app.Panel.Dial.TotalSeconds == 2, "app: panel counts down");
            Check(wifi.Calls.Count == 0, "app: Wi-Fi untouched during countdown");
            app.Panel.Show();
            Check(app.Panel.EnableButton.Visible && app.Panel.EnableButton.Enabled, "app: Enable stays available");
            Check(PumpUntil(delegate { return wifi.Calls.Count == 1; }, 3000) && wifi.Calls[0] == "off",
                "app: Wi-Fi turned off at zero");
            Pump(200);
            Check(app.StatusText == "Wi-Fi is off", "app: panel reports off");

            wifi.Calls.Clear();
            app.Panel.Dial.TotalSeconds = 2;
            Click(app, app.Panel.TimerButton);
            Click(app, app.Panel.EnableButton);
            Check(!app.Countdown.Running, "app: Enable cancels the countdown at once");
            Pump(3000);
            Check(string.Join(",", wifi.Calls) == "on", "app: Enable wins, cancelled countdown never fires");

            wifi.Calls.Clear();
            app.Panel.Dial.TotalSeconds = 1;
            Click(app, app.Panel.TimerButton);
            app.Tick(DateTime.UtcNow.AddSeconds(1.1));
            Click(app, app.Panel.EnableButton);
            Pump(900);
            Check(string.Join(",", wifi.Calls) == "off,on", "app: Enable during disable ends with Wi-Fi on");
            Check(app.StatusText == "Wi-Fi is on", "app: panel reports on");

            app.Panel.Dial.TotalSeconds = 12 * 60 + 34;
            Click(app, app.Panel.TimerButton);
            Pump(100);
            Save(app.Panel, folder, "panel-running.png");
            Click(app, app.Panel.TimerButton);
            Check(!app.Countdown.Running && app.Panel.Dial.TotalSeconds == 754, "app: Cancel restores the chosen time");

            app.Panel.Dial.TotalSeconds = 0;
            Check(!app.Panel.TimerButton.Enabled, "app: cannot start a zero-length timer");

            wifi.Fail = true;
            app.EnableWifi();
            Pump(500);
            Check(app.StatusText.Contains("Access denied"), "app: failures are shown");
            Check(string.Join(",", notices) == "Could not turn Wi-Fi on", "app: a failure sends one notification");
            Save(app.Panel, folder, "panel-error.png");

            app.ExitThread();
            Console.WriteLine(failures == 0 ? "ALL PASSED" : failures + " FAILED");
            return failures;
        }
    }
}
