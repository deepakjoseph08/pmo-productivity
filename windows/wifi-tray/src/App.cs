using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Runtime.InteropServices;
using System.Threading;
using System.Threading.Tasks;
using System.Windows.Forms;

[assembly: System.Reflection.AssemblyTitle("WiFi Tray")]
[assembly: System.Reflection.AssemblyVersion("1.0.1.0")]

namespace WiFiTray
{
    internal sealed class Panel : Form
    {
        public readonly Dial Dial = new Dial();
        public readonly Button TimerButton = new Button();
        public readonly Button EnableButton = new Button();
        public readonly Label Status = new Label();
        public DateTime HiddenAtUtc = DateTime.MinValue;

        public Panel()
        {
            Text = "WiFi Tray";
            FormBorderStyle = FormBorderStyle.None;
            StartPosition = FormStartPosition.Manual;
            AutoScaleMode = AutoScaleMode.None;
            ShowInTaskbar = false;
            TopMost = true;
            KeyPreview = true;
            BackColor = Theme.Back;
            Font = new Font("Segoe UI", 10);
            ClientSize = new Size(Theme.Px(300), Theme.Px(424));

            Dial.Location = new Point(Theme.Px(20), Theme.Px(14));
            Place(Status, 280, 34);
            Status.TextAlign = ContentAlignment.MiddleCenter;
            Style(TimerButton, 320, Theme.Minutes, Color.FromArgb(14, 22, 38));
            Style(EnableButton, 368, Theme.Track, Theme.Text);
            EnableButton.Text = "Enable Wi-Fi";
            Controls.AddRange(new Control[] { Dial, Status, TimerButton, EnableButton });
        }

        private static void Place(Control control, int top, int height)
        {
            control.SetBounds(Theme.Px(20), Theme.Px(top), Theme.Px(260), Theme.Px(height));
        }

        private static void Style(Button button, int top, Color back, Color fore)
        {
            Place(button, top, 40);
            button.FlatStyle = FlatStyle.Flat;
            button.FlatAppearance.BorderSize = 0;
            button.BackColor = back;
            button.ForeColor = fore;
        }

        public void SetStatus(string text, Color color)
        {
            Status.Text = text;
            Status.ForeColor = color;
        }

        protected override void OnDeactivate(EventArgs e)
        {
            base.OnDeactivate(e);
            HidePanel();
        }

        protected override void OnKeyDown(KeyEventArgs e)
        {
            base.OnKeyDown(e);
            if (e.KeyCode == Keys.Escape) HidePanel();
        }

        protected override void OnFormClosing(FormClosingEventArgs e)
        {
            // Alt+F4 hides the panel. Only Exit in the tray menu ends the app.
            if (e.CloseReason == CloseReason.UserClosing)
            {
                e.Cancel = true;
                HidePanel();
            }
            base.OnFormClosing(e);
        }

        private void HidePanel()
        {
            HiddenAtUtc = DateTime.UtcNow;
            Hide();
        }
    }

    internal sealed class TrayApp : ApplicationContext
    {
        internal readonly Panel Panel = new Panel();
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

        public TrayApp(IWifi wifi)
        {
            this.wifi = wifi;
            IntPtr handle = Panel.Handle; // Creates the window now, so background work can report back.
            ui = TaskScheduler.FromCurrentSynchronizationContext();

            Panel.Dial.TotalSeconds = selectedSeconds;
            Panel.Dial.ValueChanged += delegate { RefreshView(); };
            Panel.TimerButton.Click += delegate { ToggleTimer(); };
            Panel.EnableButton.Click += delegate { EnableWifi(); };

            menu.Items.Add("Open", null, delegate { ShowPanel(); });
            menu.Items.Add("Enable Wi-Fi", null, delegate { EnableWifi(); });
            menu.Items.Add("Exit", null, delegate { ExitThread(); });
            Tray.ContextMenuStrip = menu;
            Tray.MouseClick += OnTrayClick;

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
            Rectangle area = Screen.FromPoint(Cursor.Position).WorkingArea;
            Panel.Location = new Point(area.Right - Panel.Width - Theme.Px(12), area.Bottom - Panel.Height - Theme.Px(12));
            Panel.Show();
            Panel.Activate();
            ReadStateInBackground();
        }

        internal void ToggleTimer()
        {
            if (Countdown.Running)
            {
                CancelCountdown();
            }
            else if (Panel.Dial.TotalSeconds > 0)
            {
                selectedSeconds = Panel.Dial.TotalSeconds;
                Countdown.Start(TimeSpan.FromSeconds(selectedSeconds), DateTime.UtcNow);
                Panel.Dial.Locked = true;
                ShowState();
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
                else Tray.ShowBalloonTip(10000, "Wi-Fi left on", "The timer ended while the PC was asleep.", ToolTipIcon.Info);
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
            Panel.SetStatus(enable ? "Turning Wi-Fi on..." : "Turning Wi-Fi off...", Theme.Warning);
            lastOperation = lastOperation.ContinueWith(
                delegate { wifi.SetEnabled(enable); }, TaskScheduler.Default);
            lastOperation.ContinueWith(delegate(Task done)
            {
                if (done.IsFaulted) ReportError(enable, done.Exception.GetBaseException());
                if (id != operationId) return;
                if (!done.IsFaulted)
                {
                    state = enable ? WifiState.On : WifiState.Off;
                    ShowState();
                }
                RefreshView();
            }, ui);
        }

        private void ReportError(bool enable, Exception error)
        {
            string title = enable ? "Could not turn Wi-Fi on" : "Could not turn Wi-Fi off";
            Panel.SetStatus(title + ": " + error.Message, Theme.Error);
            Tray.ShowBalloonTip(10000, title, error.Message, ToolTipIcon.Error);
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
                    Panel.SetStatus(error.GetBaseException().Message, Theme.Error);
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
            if (state == WifiState.On) Panel.SetStatus("Wi-Fi is on", Theme.Seconds);
            else if (state == WifiState.Off) Panel.SetStatus("Wi-Fi is off", Theme.Muted);
            else Panel.SetStatus("Checking Wi-Fi...", Theme.Muted);
        }

        private void RefreshView()
        {
            bool running = Countdown.Running;
            Panel.TimerButton.Text = running ? "Cancel timer" : "Start timer";
            Panel.TimerButton.Enabled = running || Panel.Dial.TotalSeconds > 0;

            string tip = "WiFi Tray - no timer running";
            if (running) tip = "Wi-Fi off in " + WiFiTray.Countdown.Format(Panel.Dial.TotalSeconds);
            else if (state == WifiState.Off) tip = "WiFi Tray - Wi-Fi is off";
            if (Tray.Text != tip) Tray.Text = tip;

            Color color = running ? Theme.Warning : state == WifiState.Off ? Theme.Muted : Theme.Seconds;
            Icon icon = GetIcon(color);
            if (Tray.Icon != icon) Tray.Icon = icon;
        }

        private Icon GetIcon(Color color)
        {
            Icon icon;
            if (icons.TryGetValue(color, out icon)) return icon;
            using (var bitmap = new Bitmap(32, 32))
            using (Graphics g = Graphics.FromImage(bitmap))
            using (var pen = new Pen(color, 3.5f))
            using (var brush = new SolidBrush(color))
            {
                g.SmoothingMode = SmoothingMode.AntiAlias;
                pen.StartCap = pen.EndCap = LineCap.Round;
                foreach (int r in new[] { 8, 15, 22 }) g.DrawArc(pen, 16 - r, 27 - r, r * 2, r * 2, -132, 84);
                g.FillEllipse(brush, 13, 24, 6, 6);
                icon = Icon.FromHandle(bitmap.GetHicon());
            }
            icons.Add(color, icon); // Only three colours exist, so these live as long as the app.
            return icon;
        }

        protected override void ExitThreadCore()
        {
            timer.Stop();
            Tray.Visible = false;
            Tray.Dispose();
            base.ExitThreadCore();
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

                bool simulate = Array.IndexOf(args, "--simulate") >= 0;
                Application.Run(new TrayApp(simulate ? (IWifi)new SimulatedWifi() : new WmiWifi()));
            }
        }
    }
}
