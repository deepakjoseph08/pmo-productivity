using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.IO;
using System.Linq;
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
                && !app.Menu.StopButton.Visible && app.Menu.LeavesButton.Visible, "hover: shows five presets, Now, Enable and Who is on leave");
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

        private static readonly DateTime Tuesday = new DateTime(2026, 12, 29);

        private static Leave L(string engineer, string name, int start, int finish, int back)
        {
            return new Leave
            {
                Engineer = engineer, Name = name, Start = Tuesday.AddDays(start), Finish = Tuesday.AddDays(finish),
                BackOn = back == 0 ? (DateTime?)null : Tuesday.AddDays(back)
            };
        }

        // Made-up people. Numbers are days from Tuesday 29-Dec-2026.
        private static LeaveList SampleList(string file)
        {
            var list = new LeaveList { Engineers = 9, SourceFile = file, SourceSavedUtc = File.GetLastWriteTimeUtc(file), ReadAt = DateTime.Now };
            list.Leaves.AddRange(new[]
            {
                L("Zed", "Year end leave", 0, 2, 3), L("QA_BEN", "DECEMBER_LEAVE_CONFIRMED_BY_MANAGER", -1, 0, 1),
                L("Amy", "Annual leave", -8, 40, 41), L("Cat", "Ended yesterday", -3, -1, 0),
                L("Dan", "Last day of two weeks", 13, 14, 15), L("Eve", "Starts tomorrow", 1, 1, 2),
                L("Fay", "First day after", 14, 14, 15), L("Gus", "Last day of January", 33, 35, 36), L("Hal", "February", 34, 34, 35)
            });
            for (int i = 0; i < LeaveList.CalendarDays; i++)
            {
                DateTime day = Tuesday.AddDays(i);
                if (day.DayOfWeek == DayOfWeek.Saturday || day.DayOfWeek == DayOfWeek.Sunday || i == 3) list.DaysOff.Add(day); // 3 = 1 January
            }
            return list;
        }

        // Contrast as the web accessibility rules (WCAG) measure it. Small text needs 4.5.
        private static double Contrast(Color a, Color b)
        {
            Func<Color, double> light = delegate(Color c)
            {
                double[] p = new double[] { c.R, c.G, c.B }.Select(v => v / 255).Select(v => v <= 0.03928 ? v / 12.92 : Math.Pow((v + 0.055) / 1.055, 2.4)).ToArray();
                return 0.2126 * p[0] + 0.7152 * p[1] + 0.0722 * p[2];
            };
            return (Math.Max(light(a), light(b)) + 0.05) / (Math.Min(light(a), light(b)) + 0.05);
        }

        private static string Names(IEnumerable<Leave> leaves) { return string.Join(",", leaves.Select(l => l.Engineer)); }

        private static void CheckLeaves(string folder)
        {
            string data = Path.Combine(folder, "leave-test");
            if (Directory.Exists(data)) Directory.Delete(data, true);
            Directory.CreateDirectory(data);
            string file = Path.Combine(data, "Sample.mpp"), saved = Path.Combine(data, "leave-list.txt");
            File.WriteAllText(file, "not a real project file");

            LeaveList list = SampleList(file);
            Check(Names(list.OnLeave(Tuesday)) == "Amy,QA_BEN,Zed", "leaves: today is sorted by name, ended leave is left out");
            Check(Names(list.Starting(Tuesday, Tuesday.AddDays(13))) == "Eve,Dan", "leaves: coming up covers day 1 to day 13, by date");
            Check(LeaveList.MonthViewEnd(new DateTime(2025, 12, 16)) == new DateTime(2025, 12, 31)
                && LeaveList.MonthViewEnd(new DateTime(2025, 12, 17)) == new DateTime(2026, 1, 31)
                && LeaveList.MonthViewEnd(new DateTime(2027, 1, 31)) == new DateTime(2027, 2, 28), "leaves: month end matches the macro's rule");

            list.Leaves[0].Name = "Tab\tand\nline";
            list.Save(saved);
            LeaveList back = LeaveList.Load(saved);
            Check(back != null && back.Leaves.Count == 9 && back.Engineers == 9 && back.Leaves[0].Name == "Tab and line"
                && back.Leaves[1].Start == list.Leaves[1].Start && back.Leaves[3].BackOn == null
                && back.Leaves[2].BackOn == list.Leaves[2].BackOn && back.DaysOff.SetEquals(list.DaysOff) && back.IsCurrent(file, list.SourceSavedUtc),
                "leaves: the saved list reads back the same");
            Check(!back.IsCurrent(file, list.SourceSavedUtc.AddSeconds(1)) && !back.IsCurrent(file + "x", list.SourceSavedUtc),
                "leaves: a changed or different file counts as out of date");
            back.ReadAt = DateTime.Now.AddDays(-301);
            Check(!back.IsCurrent(file, list.SourceSavedUtc), "leaves: read again before the calendar runs out");
            bool safe = true;
            foreach (string bad in new[] { "", "nonsense", "leave-list-1\t1\t1\t1\tf\n", "leave-list-2\tx\t1\t1\tf\n", "leave-list-2\t1\t1\t1\tf\n2026-13-01", "leave-list-2\t1\t1\t1\tf\n\nAmy\tTrip\t2026-13-01\t\t" })
            {
                File.WriteAllText(saved, bad);
                safe &= LeaveList.Load(saved) == null;
            }
            Check(safe && LeaveList.Load(saved + ".missing") == null, "leaves: a damaged or missing list is ignored");
            File.Delete(saved);

            var days = new DayScale(Tuesday, Tuesday.AddDays(13));
            RectangleF all = days.Bar(list.Leaves[2], 0, 18), one = days.Bar(list.Leaves[5], 0, 18), column = days.Column(Tuesday.AddDays(1), 0, 18);
            Check(all.Left >= DayScale.Left * Theme.Scale && all.Right <= (DayScale.Left + DayScale.Width) * Theme.Scale + 0.01f
                && all.Width > 400 * Theme.Scale, "leaves: bars stay inside the window");
            Check(one.Left > column.Left + 1 && one.Right < column.Right - 1, "leaves: a bar stops between its day lines");
            Check(days.StartsBefore(list.Leaves[1]) && !days.EndsAfter(list.Leaves[1]) && days.StartsBefore(list.Leaves[2]) && days.EndsAfter(list.Leaves[2])
                && !days.StartsBefore(list.Leaves[0]), "leaves: knows which leave goes on outside the window");
            using (GraphicsPath flat = LeaveRows.BarShape(new RectangleF(0, 0, 60, 18), true, false))
                Check(flat.IsVisible(1f, 1f) && !flat.IsVisible(59f, 1f), "leaves: flat end when it goes on, round end when it stops");
            Check(Draw.Dates(L("A", "", -1, 2, 3)) == "28 to 31 Dec" && Draw.Dates(L("A", "", 2, 3, 6)) == "31 Dec to 01 Jan"
                && Draw.Dates(L("A", "", 0, 0, 1)) == "29 Dec", "leaves: dates away are written out");
            const string longName = "DECEMBER_LEAVE_CONFIRMED_BY_MANAGER";
            List<string> wrapped = Draw.Wrap(longName, Draw.Small, Theme.Px(178)), unbroken = Draw.Wrap(new string('W', 60), Draw.Small, Theme.Px(178));
            Check(wrapped.Count == 2 && string.Concat(wrapped) == longName && wrapped[0].EndsWith("_") && string.Concat(unbroken).Length == 60
                && Draw.Wrap("", Draw.Small, 100).Count == 0, "leaves: a long name wraps and loses nothing");
            list.Leaves.Add(L("Amy", "Second entry on the same days", 0, 0, 1));
            Check(list.CountOut(Tuesday) == 3 && list.CountOut(Tuesday.AddDays(1)) == 3 && list.CountOut(Tuesday.AddDays(3)) == 1, "leaves: counts each person once a day");
            list.Leaves.RemoveAt(list.Leaves.Count - 1);
            Check(Contrast(Theme.Time, Draw.TodayShade) >= 4.5 && Contrast(Theme.Muted, Draw.DayOffShade) >= 4.5 && Contrast(Theme.Muted, Theme.Back) >= 4.5,
                "leaves: dates are easy to read on their shading");
            Check(Contrast(Draw.DayLine, Theme.Back) > 1.2 && Contrast(Draw.DayLine, Theme.Back) < 1.7 && Contrast(Draw.DayLine, Draw.DayOffShade) > 1.1,
                "leaves: day lines are faint but visible");
            CheckLeaveWindow(folder, data, file);
            Directory.Delete(data, true);
        }

        private static void CheckLeaveWindow(string folder, string data, string file)
        {
            int reads = 0, exports = 0;
            bool open = false, fail = false;
            DateTime now = Tuesday;
            Func<string, LeaveList> read = delegate(string f)
            {
                Thread.Sleep(300);
                reads++;
                if (fail) throw new InvalidOperationException("Test failure");
                return SampleList(f);
            };
            Action<string> export = delegate(string f)
            {
                Thread.Sleep(300);
                if (fail) throw new InvalidOperationException("Test failure");
                if (f == file) exports++;
            };
            Func<LeaveWindow> create = delegate
            {
                return new LeaveWindow(data) { ExportFile = export, ReadFile = read, ProjectIsOpen = delegate { return open; }, Today = delegate { return now; } };
            };

            using (LeaveWindow window = create())
            {
                window.CheckFile();
                Check(window.FileButton.Text == "Choose file" && reads == 0 && window.StatusText.StartsWith("Choose"), "window: first use asks for the file");
                window.UseFile(file);
                Check(window.Reading && !window.RefreshButton.Enabled, "window: reads the file straight away");
                Check(PumpUntil(delegate { return !window.Reading; }, 5000) && window.StatusText.EndsWith("Up to date."), "window: says when it is up to date");
                Check(Names(window.Rows.Shown) == "Amy,QA_BEN,Zed,Eve,Dan" && window.Rows.Lines.Last() == "Show 2 more, up to Sun 31 Jan",
                    "window: two weeks, with a count of later leave");
                window.Show();
                Pump(200);
                Save(window, folder, "leaves-two-weeks.png");
                window.Activate();
                window.Rows.Focus();
                Check(window.Rows.SelectedText.StartsWith("Amy, Annual leave, 21 Dec to 07 Feb"), "keyboard: the list starts at the first person");
                SendKey(window.Rows, Keys.Down);
                Check(window.Rows.SelectedText.StartsWith("QA_BEN"), "keyboard: down goes to the next person");
                Save(window, folder, "leaves-keyboard.png");
                SendKey(window.Rows, Keys.End);
                Check(window.Rows.SelectedText.StartsWith("Show 2 more"), "keyboard: End goes to the last choice");
                SendKey(window.Rows, Keys.Up);
                SendKey(window.Rows, Keys.Up);
                SendKey(window.Rows, Keys.Up);
                Check(window.Rows.SelectedText.StartsWith("Zed"), "keyboard: up skips the heading");
                AccessibleObject rows = window.Rows.AccessibilityObject;
                Check(rows.GetChildCount() == 7 && rows.GetChild(1).Name == "QA_BEN, DECEMBER_LEAVE_CONFIRMED_BY_MANAGER, 28 to 29 Dec, back Wed 30 Dec"
                    && rows.GetFocused().Name.StartsWith("Zed"), "keyboard: screen readers get every row");
                SendKey(window.Rows, Keys.End);
                SendKey(window.Rows, Keys.Enter);
                Check(window.Month.Chosen && window.Month.Text == "To 31 Jan", "keyboard: Enter opens the longer view");
                window.TwoWeeks.PerformClick();
                window.TwoWeeks.Focus();
                window.Month.PerformClick();
                Check(Names(window.Rows.Shown) == "Amy,QA_BEN,Zed,Eve,Dan,Fay,Gus", "window: the longer view adds later leave, up to the month end");
                Save(window, folder, "leaves-month.png");
                window.TwoWeeks.PerformClick();
                Check(window.Rows.Shown.Count() == 5, "window: 2 weeks goes back");
                window.CheckFile();
                Check(!window.Reading && reads == 1, "window: an unchanged file is not read again");
                window.ExportButton.PerformClick();
                Check(window.Reading && !window.ExportButton.Enabled && !window.RefreshButton.Enabled, "export: starts once, other jobs wait");
                PumpUntil(delegate { return !window.Reading; }, 5000);
                window.CheckFile();
                Check(exports == 1 && reads == 1 && window.StatusText.Contains("open in Excel"), "export: uses the chosen file and says it is done");
                open = true;
                window.Watch();
                Check(!window.ExportButton.Enabled && !window.RefreshButton.Enabled && window.StatusText.Contains("Close MS Project"), "watch: Export and Refresh switch off when MS Project opens");
                Save(window, folder, "leaves-project-open.png");
                window.StartExport();
                Check(!window.Reading && exports == 1 && window.StatusText.Contains("Close MS Project"), "export: never runs while MS Project is open");
                open = false;
                window.Watch();
                Check(window.ExportButton.Enabled && window.RefreshButton.Enabled && window.StatusText.EndsWith("Up to date.") && reads == 1, "watch: they come back when it closes");
                now = Tuesday.AddDays(1);
                window.Watch();
                Check(Names(window.Rows.Shown.Take(3)) == "Amy,Eve,Zed" && reads == 1, "watch: at midnight, today moves on by itself");
                now = Tuesday;
                window.Watch();
                fail = true;
                window.StartExport();
                PumpUntil(delegate { return !window.Reading; }, 5000);
                fail = false;
                Check(window.StatusText.Contains("Test failure") && window.ExportButton.Enabled, "export: a failure is shown and can be tried again");
            }

            using (LeaveWindow window = create())
            {
                window.CheckFile();
                Check(!window.Reading && window.FileButton.Text == "Open in MS Project" && window.Rows.Shown.Count() == 5
                    && File.ReadAllText(Path.Combine(data, "leave-file.txt")) == file, "window: the next start remembers the file");
            }

            open = true;
            File.SetLastWriteTimeUtc(file, DateTime.UtcNow.AddMinutes(1));
            using (LeaveWindow window = create())
            {
                window.CheckFile();
                Check(!window.Reading && reads == 1 && window.Rows.Shown.Count() == 5 && window.StatusText.Contains("Close MS Project"),
                    "window: with MS Project open, shows the saved list and does not read");
                open = false;
                fail = true;
                window.CheckFile();
                PumpUntil(delegate { return !window.Reading; }, 5000);
                Check(reads == 2 && window.StatusText.Contains("Test failure") && window.Rows.Shown.Count() == 5, "window: a failed read is shown and keeps the old list");
                window.CheckFile();
                Check(!window.Reading, "window: the same failure is not retried on its own");
                fail = false;
                window.StartReading();
                window.Show();
                Pump(50);
                Save(window, folder, "leaves-reading.png");
                window.Close();
                Check(!window.IsDisposed && !window.Visible, "window: closing during a read waits for it, out of sight");
                Check(PumpUntil(delegate { return window.IsDisposed; }, 5000) && reads == 3, "window: then it closes");
            }

            File.Delete(file);
            using (LeaveWindow window = create())
            {
                window.CheckFile();
                Check(window.StatusText.Contains("Cannot find Sample.mpp") && window.FileButton.Text == "Choose file", "window: a missing file can be chosen again");
            }
        }

        private static void SendKey(Control control, Keys key)
        {
            SendMessage(control.Handle, 0x100, (IntPtr)(int)key, IntPtr.Zero); // WM_KEYDOWN
        }

        private static void CheckLeaveButton(TrayApp app, List<string> notices, RecordingWifi wifi)
        {
            int starts = 0;
            wifi.Calls.Clear();
            app.StartLeaves = delegate { starts++; };
            app.Menu.LeavesButton.Press();
            Check(PumpUntil(delegate { return starts == 1; }, 2000) && !app.Menu.Visible, "tray: Who is on leave starts the window and closes the menu");
            app.StartLeaves = delegate { throw new InvalidOperationException("Test failure"); };
            app.OpenLeaves();
            Check(PumpUntil(delegate { return notices.Contains("Could not open the leave window"); }, 2000), "tray: a failure is reported");
            Check(wifi.Calls.Count == 0 && !app.Countdown.Running, "tray: the leave button never touches Wi-Fi");
            notices.Clear();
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
            CheckLeaves(folder);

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
            CheckLeaveButton(app, notices, wifi);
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
