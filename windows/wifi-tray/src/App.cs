using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.IO;
using System.Runtime.InteropServices;
using System.Threading;
using System.Threading.Tasks;
using System.Windows.Forms;

[assembly: System.Reflection.AssemblyTitle("WiFi Tray")]
[assembly: System.Reflection.AssemblyVersion("1.4.0.0")]

namespace WiFiTray
{
    internal sealed class TrayApp : ApplicationContext
    {
        internal readonly Panel Panel = new Panel();
        internal readonly HoverMenu Menu = new HoverMenu(Settings.Presets);
        internal readonly NotifyIcon Tray = new NotifyIcon();
        internal readonly Countdown Countdown = new Countdown();

        private readonly IWifi wifi;
        private readonly TaskScheduler ui;
        private readonly System.Windows.Forms.Timer timer = new System.Windows.Forms.Timer();
        private readonly ContextMenuStrip menu = new ContextMenuStrip();
        private readonly Dictionary<Color, Icon> icons = new Dictionary<Color, Icon>();
        private Task lastOperation = Task.FromResult(0);
        private int operationId;
        private int selectedSeconds = 5 * 60;
        private WifiState state = WifiState.Unknown;
        private bool turningOn;
        private bool statusIsError;

        private readonly System.Windows.Forms.Timer hoverTimer = new System.Windows.Forms.Timer();
        private Point iconPoint;
        private DateTime? hoverStartUtc;
        private DateTime? leftAtUtc;

        internal string StatusText = "";
        internal Action<string, string, ToolTipIcon> Notify;
        internal Action StartLeaves = LeaveTask.Start; // Replaced by the tests.

        public TrayApp(IWifi wifi)
        {
            this.wifi = wifi;
            Notify = delegate(string title, string text, ToolTipIcon kind) { Tray.ShowBalloonTip(10000, title, text, kind); };
            IntPtr handle = Panel.Handle; // Creates the window now, so background work can report back.
            ui = TaskScheduler.FromCurrentSynchronizationContext();

            Panel.Dial.TotalSeconds = selectedSeconds;
            Panel.Dial.ValueChanged += delegate { RefreshView(); };
            Panel.TimerButton.Click += delegate { ToggleTimer(); };
            Panel.EnableButton.Click += delegate { EnableWifi(); };
            Menu.PresetChosen += delegate(int minutes) { StartTimer(minutes * 60); };
            Menu.NowChosen += TurnOffNow;
            Menu.CancelChosen += delegate { if (Countdown.Running) ToggleTimer(); };
            Menu.EnableChosen += EnableWifi;
            Menu.LeavesChosen += OpenLeaves;

            menu.Items.Add("Open", null, delegate { ShowPanel(); });
            menu.Items.Add("Enable Wi-Fi", null, delegate { EnableWifi(); });
            menu.Items.Add("Who is on leave", null, delegate { OpenLeaves(); });
            menu.Items.Add("Exit", null, delegate { ExitThread(); });
            Tray.ContextMenuStrip = menu;
            Tray.MouseClick += OnTrayClick;
            Tray.MouseDown += delegate { EndHover(); };
            Tray.MouseMove += delegate { BeginHover(Cursor.Position, DateTime.UtcNow); hoverTimer.Start(); };
            hoverTimer.Interval = 100;
            hoverTimer.Tick += delegate
            {
                if (!HoverTick(Cursor.Position, DateTime.UtcNow)) hoverTimer.Stop();
            };

            timer.Interval = 250;
            timer.Tick += delegate { Tick(DateTime.UtcNow); };
            timer.Start();

            RefreshView();
            Tray.Visible = true;
            ReadStateInBackground();
        }

        private void OnTrayClick(object sender, MouseEventArgs e)
        {
            if (e.Button != MouseButtons.Left) return;
            // Clicking the icon while the panel is open first deactivates (hides) it.
            // Without this check the same click would immediately open it again.
            if ((DateTime.UtcNow - Panel.HiddenAtUtc).TotalMilliseconds < 300) return;
            ShowPanel();
        }

        internal void ShowPanel()
        {
            EndHover();
            Panel.MoveAbove(Cursor.Position);
            Panel.Show();
            Panel.Activate();
            ReadStateInBackground();
        }

        // Windows says when the pointer moves over the icon, but not when it leaves. So the icon's
        // position is remembered, and HoverTick checks whether the pointer is still near it.
        internal void BeginHover(Point pointer, DateTime nowUtc)
        {
            if (Panel.Visible || menu.Visible) return;
            iconPoint = pointer;
            if (!hoverStartUtc.HasValue) hoverStartUtc = nowUtc;
        }

        // Returns false once there is nothing left to watch.
        internal bool HoverTick(Point pointer, DateTime nowUtc)
        {
            if (!hoverStartUtc.HasValue) return false;
            int reach = Theme.Px(16);
            bool inside = Math.Abs(pointer.X - iconPoint.X) <= reach && Math.Abs(pointer.Y - iconPoint.Y) <= reach;
            if (!Menu.Visible)
            {
                if (!inside) { EndHover(); return false; }
                if ((nowUtc - hoverStartUtc.Value).TotalMilliseconds < 250) return true;
                RefreshView();
                Menu.MoveAbove(iconPoint);
                Menu.Show();
                ReadStateInBackground();
                return true;
            }

            if (inside || Menu.Bounds.Contains(pointer)) { leftAtUtc = null; return true; }
            if (!leftAtUtc.HasValue) leftAtUtc = nowUtc;
            // Long enough to cross the gap between the icon and the menu.
            if ((nowUtc - leftAtUtc.Value).TotalMilliseconds < 600) return true;
            EndHover();
            return false;
        }

        private void EndHover()
        {
            hoverStartUtc = null;
            leftAtUtc = null;
            Menu.Hide();
        }

        internal void TurnOffNow()
        {
            CancelCountdown();
            RunOperation(false);
            RefreshView();
        }

        private void StartTimer(int seconds)
        {
            selectedSeconds = seconds;
            Countdown.Start(TimeSpan.FromSeconds(seconds), DateTime.UtcNow);
            Panel.Dial.TotalSeconds = seconds;
            Panel.Dial.Locked = true;
            ShowState();
            RefreshView();
        }

        internal void ToggleTimer()
        {
            if (Countdown.Running)
            {
                CancelCountdown();
            }
            else if (Panel.Dial.TotalSeconds > 0)
            {
                StartTimer(Panel.Dial.TotalSeconds);
            }
            RefreshView();
        }

        internal void EnableWifi()
        {
            CancelCountdown(); // Must come first, so the countdown cannot turn Wi-Fi off again.
            RunOperation(true);
            RefreshView();
        }

        private void CancelCountdown()
        {
            Countdown.Cancel();
            Panel.Dial.Locked = false;
            Panel.Dial.TotalSeconds = selectedSeconds;
            ShowState();
        }

        internal void Tick(DateTime nowUtc)
        {
            if (!Countdown.Running) return;
            TimeSpan? late = Countdown.TryFinish(nowUtc);
            if (late.HasValue)
            {
                CancelCountdown();
                if (WiFiTray.Countdown.ShouldDisableWhenLate(late.Value)) RunOperation(false);
                else Notify("Wi-Fi left on", "The timer ended while the PC was asleep.", ToolTipIcon.Info);
            }
            else
            {
                Panel.Dial.TotalSeconds = Countdown.SecondsLeft(nowUtc);
            }
            RefreshView();
        }

        // Operations run one after another off the UI thread, so the last click always wins.
        private void RunOperation(bool enable)
        {
            int id = ++operationId;
            turningOn = enable;
            SetStatus(enable ? "Turning Wi-Fi on..." : "Turning Wi-Fi off...", false);
            lastOperation = lastOperation.ContinueWith(
                delegate { wifi.SetEnabled(enable); }, TaskScheduler.Default);
            lastOperation.ContinueWith(delegate(Task done)
            {
                if (done.IsFaulted) ReportError(enable, done.Exception.GetBaseException());
                if (id != operationId) return;
                turningOn = false;
                if (!done.IsFaulted)
                {
                    state = enable ? WifiState.On : WifiState.Off;
                    ShowState();
                }
                RefreshView();
            }, ui);
        }

        internal void OpenLeaves()
        {
            EndHover();
            Task.Factory.StartNew(delegate { StartLeaves(); }, CancellationToken.None, TaskCreationOptions.None,
                TaskScheduler.Default).ContinueWith(delegate(Task done)
            {
                if (done.IsFaulted) Notify("Could not open the leave window", done.Exception.GetBaseException().Message, ToolTipIcon.Error);
            }, ui);
        }

        private void ReportError(bool enable, Exception error)
        {
            string title = enable ? "Could not turn Wi-Fi on" : "Could not turn Wi-Fi off";
            SetStatus(title + ": " + error.Message, true);
            Notify(title, error.Message, ToolTipIcon.Error);
        }

        private void ReadStateInBackground()
        {
            int id = operationId;
            Task.Factory.StartNew(delegate { return wifi.GetState(); }, CancellationToken.None,
                TaskCreationOptions.None, TaskScheduler.Default).ContinueWith(delegate(Task<WifiState> read)
            {
                Exception error = read.Exception; // Reading it also marks it as handled.
                if (id != operationId) return;    // A newer on/off request owns the status text.
                if (error != null)
                {
                    state = WifiState.Unknown;
                    SetStatus(error.GetBaseException().Message, true);
                }
                else
                {
                    state = read.Result;
                    ShowState();
                }
                RefreshView();
            }, ui);
        }

        private void ShowState()
        {
            if (state == WifiState.On) SetStatus("Wi-Fi is on", false);
            else if (state == WifiState.Off) SetStatus("Wi-Fi is off", false);
            else SetStatus("Checking Wi-Fi...", false);
        }

        private void SetStatus(string text, bool isError)
        {
            StatusText = text;
            statusIsError = isError;
        }

        private void RefreshView()
        {
            bool running = Countdown.Running;
            Panel.TimerButton.Text = running ? "Cancel timer" : "Start timer";
            Panel.TimerButton.Enabled = running || Panel.Dial.TotalSeconds > 0;
            Panel.EnableButton.Text = Menu.EnableButton.Text = turningOn ? "Turning on..." : "Enable Wi-Fi";

            // The icon has no tooltip of its own, because it would cover the hover menu.
            string heading = running ? "Wi-Fi goes off in" : StatusText == "Wi-Fi is on" ? "Turn Wi-Fi off in" : StatusText;
            Menu.ShowView(running, heading, !running && statusIsError, Panel.Dial.TotalSeconds, selectedSeconds);

            Color color = running ? Theme.Time : state == WifiState.Off ? Theme.Muted : Theme.Main;
            Icon icon = GetIcon(color);
            if (Tray.Icon != icon) Tray.Icon = icon;
        }

        private Icon GetIcon(Color color)
        {
            Icon icon;
            if (icons.TryGetValue(color, out icon)) return icon;
            using (var bitmap = new Bitmap(32, 32))
            using (Graphics g = Graphics.FromImage(bitmap))
            using (var pen = new Pen(Theme.Back, 3.5f))
            using (var brush = new SolidBrush(color))
            using (var dot = new SolidBrush(Theme.Back))
            using (var tile = new GraphicsPath())
            {
                g.SmoothingMode = SmoothingMode.AntiAlias;
                foreach (Point corner in new[] { new Point(0, 0), new Point(17, 0), new Point(17, 17), new Point(0, 17) })
                    tile.AddArc(corner.X, corner.Y, 14, 14, corner.X == 0 ? (corner.Y == 0 ? 180 : 90) : (corner.Y == 0 ? 270 : 0), 90);
                tile.CloseFigure();
                g.FillPath(brush, tile);
                pen.StartCap = pen.EndCap = LineCap.Round;
                foreach (int r in new[] { 8, 15 }) g.DrawArc(pen, 16 - r, 24 - r, r * 2, r * 2, -132, 84);
                g.FillEllipse(dot, 13, 21, 6, 6);
                icon = Icon.FromHandle(bitmap.GetHicon());
            }
            icons.Add(color, icon); // Only three colours exist, so these live as long as the app.
            return icon;
        }

        protected override void ExitThreadCore()
        {
            timer.Stop();
            hoverTimer.Stop();
            Tray.Visible = false;
            Tray.Dispose();
            base.ExitThreadCore();
        }
    }

    // This app runs as administrator, but MS Project must not. Windows starts the leave window
    // through its own task, which install.ps1 sets up with normal rights.
    internal static class LeaveTask
    {
        internal const string Name = "WiFiTrayLeaves";

        public static void Start()
        {
            var info = new ProcessStartInfo(Path.Combine(Environment.SystemDirectory, "schtasks.exe"), "/run /tn " + Name)
            {
                UseShellExecute = false,
                CreateNoWindow = true
            };
            using (Process process = Process.Start(info))
            {
                if (!process.WaitForExit(10000)) throw new TimeoutException("Windows did not start it within 10 seconds.");
                if (process.ExitCode != 0) throw new InvalidOperationException("Run install.ps1 again, then try once more.");
            }
        }
    }

    internal static class Program
    {
        [DllImport("user32.dll", CharSet = CharSet.Unicode)]
        private static extern uint RegisterWindowMessage(string name);

        [DllImport("user32.dll", SetLastError = true)]
        private static extern bool ChangeWindowMessageFilter(uint message, uint action);

        [STAThread]
        private static void Main(string[] args)
        {
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);

            bool firstInstance;
            using (new Mutex(true, @"Local\WiFiTray.SingleInstance", out firstInstance))
            {
                if (!firstInstance)
                {
                    MessageBox.Show("WiFi Tray is already running. Look for its icon in the system tray.", "WiFi Tray");
                    return;
                }

                // Explorer sends this when the taskbar appears. Windows blocks it for elevated apps
                // by default, which would lose the icon if the app starts first at sign-in.
                ChangeWindowMessageFilter(RegisterWindowMessage("TaskbarCreated"), 1);

                List<string> problems = Settings.Load(Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "settings.ini"));
                bool simulate = Array.IndexOf(args, "--simulate") >= 0;
                var app = new TrayApp(simulate ? (IWifi)new SimulatedWifi() : new WmiWifi());
                if (problems.Count > 0) app.Notify("Using built-in settings", string.Join("\n", problems), ToolTipIcon.Warning);
                Application.Run(app);
            }
        }
    }
}
