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

        // Sends real mouse messages to the dial, without moving the user's pointer.
        private static void Drag(Dial dial, int x1, int y1, int x2, int y2)
        {
            IntPtr from = (IntPtr)(Theme.Px(y1) << 16 | Theme.Px(x1));
            IntPtr to = (IntPtr)(Theme.Px(y2) << 16 | Theme.Px(x2));
            SendMessage(dial.Handle, 0x201, (IntPtr)1, from); // Left button down
            SendMessage(dial.Handle, 0x200, (IntPtr)1, to);   // Move
            SendMessage(dial.Handle, 0x202, IntPtr.Zero, to); // Left button up
        }

        // Presses at the first dial value, moves through the rest, then lets go.
        private static void DragThrough(Dial dial, int radius, params double[] values)
        {
            IntPtr at = IntPtr.Zero;
            for (int i = 0; i < values.Length; i++)
            {
                double angle = values[i] * 6 * Math.PI / 180;
                int x = dial.Width / 2 + (int)Math.Round(radius * Theme.Scale * Math.Sin(angle));
                int y = dial.Height / 2 - (int)Math.Round(radius * Theme.Scale * Math.Cos(angle));
                at = (IntPtr)(y << 16 | x);
                SendMessage(dial.Handle, i == 0 ? 0x201 : 0x200, (IntPtr)1, at);
            }
            SendMessage(dial.Handle, 0x202, IntPtr.Zero, at);
        }

        private static void CheckStops(Dial dial)
        {
            const int minutes = 112, seconds = 84;

            dial.TotalSeconds = 20 * 60 + 30;
            DragThrough(dial, minutes, 20, 15);
            Check(dial.TotalSeconds == 15 * 60 + 30, "stops: minutes still drag backwards");
            DragThrough(dial, minutes, 15, 5, 55, 45);
            Check(dial.TotalSeconds == 30, "stops: minutes stop at 0 going backwards");
            DragThrough(dial, minutes, 0, 55, 45, 55, 5);
            Check(dial.TotalSeconds == 5 * 60 + 30, "stops: dial follows the pointer when it comes back");
            DragThrough(dial, minutes, 5, 30, 50, 5, 15);
            Check(dial.TotalSeconds == 59 * 60 + 30, "stops: minutes stop at 59 going forwards");

            dial.TotalSeconds = 10 * 60 + 5;
            DragThrough(dial, seconds, 5, 55, 40);
            Check(dial.TotalSeconds == 10 * 60, "stops: seconds stop at 0, minutes unchanged");
            DragThrough(dial, seconds, 0, 25, 50, 5);
            Check(dial.TotalSeconds == 10 * 60 + 59, "stops: seconds stop at 59, minutes unchanged");

            dial.TotalSeconds = 0;
            DragThrough(dial, minutes, 59.2);
            Check(dial.TotalSeconds == 0, "stops: grabbing the handle at 0 off-centre keeps 0");
            DragThrough(dial, minutes, 45);
            Check(dial.TotalSeconds == 45 * 60, "stops: clicking elsewhere on a ring still jumps there");

            dial.TotalSeconds = 0;
            DragThrough(dial, minutes, 0, 55, 40, 20, 0, 45, 30, 10, 0, 55, 0, 10);
            Check(dial.TotalSeconds == 10 * 60, "stops: extra turns past 0 do not need unwinding");

            dial.TotalSeconds = 0;
            SendMessage(dial.Handle, 0x100, (IntPtr)0x28, IntPtr.Zero); // Down arrow
            SendMessage(dial.Handle, 0x100, (IntPtr)0x25, IntPtr.Zero); // Left arrow
            Check(dial.TotalSeconds == 0, "stops: arrow keys stop at 0");
            dial.TotalSeconds = 59 * 60 + 59;
            SendMessage(dial.Handle, 0x100, (IntPtr)0x26, IntPtr.Zero); // Up arrow
            SendMessage(dial.Handle, 0x100, (IntPtr)0x27, IntPtr.Zero); // Right arrow
            Check(dial.TotalSeconds == 59 * 60 + 59, "stops: arrow keys stop at 59");

            Point top = dial.PointToScreen(new Point(dial.Width / 2, Theme.Px(18)));
            IntPtr screen = (IntPtr)(top.Y << 16 | (top.X & 0xFFFF));
            SendMessage(dial.Handle, 0x20A, (IntPtr)(120 << 16), screen); // Wheel up
            Check(dial.TotalSeconds == 59 * 60 + 59, "stops: scrolling stops at 59");
            dial.TotalSeconds = 0;
            SendMessage(dial.Handle, 0x20A, (IntPtr)(-120 << 16), screen); // Wheel down
            Check(dial.TotalSeconds == 0, "stops: scrolling stops at 0");
        }

        private static void Save(TrayApp app, string folder, string name)
        {
            using (var bitmap = new Bitmap(app.Panel.Width, app.Panel.Height))
            {
                app.Panel.DrawToBitmap(bitmap, new Rectangle(Point.Empty, bitmap.Size));
                bitmap.Save(Path.Combine(folder, name));
            }
        }

        [STAThread]
        private static int Main(string[] args)
        {
            Application.EnableVisualStyles();
            string folder = args[0];

            Check(Dial.ValueFromPoint(0, -10) == 0, "dial: top is 0");
            Check(Dial.ValueFromPoint(10, 0) == 15, "dial: right is 15");
            Check(Dial.ValueFromPoint(0, 10) == 30, "dial: bottom is 30");
            Check(Dial.ValueFromPoint(-10, 0) == 45, "dial: left is 45");
            Check(Dial.ValueFromPoint(-0.1f, -10) == 0, "dial: just left of top wraps to 0, not 60");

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
            app.ShowPanel();
            Pump(300);
            Save(app, folder, "panel-idle.png");

            Drag(app.Panel.Dial, 130, 18, 242, 130);
            Check(app.Panel.Dial.TotalSeconds == 15 * 60, "dial: dragging the outer ring sets 15 minutes");
            Drag(app.Panel.Dial, 130, 46, 130, 214);
            Check(app.Panel.Dial.TotalSeconds == 15 * 60 + 30, "dial: dragging the inner ring sets 30 seconds");
            CheckStops(app.Panel.Dial);

            app.Panel.Dial.TotalSeconds = 3;
            Click(app, app.Panel.TimerButton);
            Drag(app.Panel.Dial, 130, 18, 242, 130);
            Check(app.Panel.Dial.TotalSeconds == 3, "dial: locked while counting down");
            Check(app.Countdown.Running, "app: Start begins the countdown");
            Check(app.Tray.Text == "Wi-Fi off in 00:03", "app: tray tooltip shows 00:03");
            Pump(1300);
            Check(app.Tray.Text == "Wi-Fi off in 00:02", "app: tray tooltip counts down");
            Check(app.Panel.Dial.TotalSeconds == 2, "app: panel counts down");
            Check(wifi.Calls.Count == 0, "app: Wi-Fi untouched during countdown");
            app.Panel.Show();
            Check(app.Panel.EnableButton.Visible && app.Panel.EnableButton.Enabled, "app: Enable stays available");
            Check(PumpUntil(delegate { return wifi.Calls.Count == 1; }, 3000) && wifi.Calls[0] == "off",
                "app: Wi-Fi turned off at zero");
            Pump(200);
            Check(app.Panel.Status.Text == "Wi-Fi is off", "app: panel reports off");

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
            Check(app.Panel.Status.Text == "Wi-Fi is on", "app: panel reports on");

            app.Panel.Dial.TotalSeconds = 12 * 60 + 34;
            Click(app, app.Panel.TimerButton);
            Pump(100);
            Save(app, folder, "panel-running.png");
            Click(app, app.Panel.TimerButton);
            Check(!app.Countdown.Running && app.Panel.Dial.TotalSeconds == 754, "app: Cancel restores the chosen time");

            app.Panel.Dial.TotalSeconds = 0;
            Check(!app.Panel.TimerButton.Enabled, "app: cannot start a zero-length timer");

            wifi.Fail = true;
            app.EnableWifi();
            Pump(500);
            Check(app.Panel.Status.Text.Contains("Access denied"), "app: failures are shown");
            Save(app, folder, "panel-error.png");

            app.ExitThread();
            Console.WriteLine(failures == 0 ? "ALL PASSED" : failures + " FAILED");
            return failures;
        }
    }
}
