using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Windows.Forms;

namespace WiFiTray
{
    internal sealed class FlatButton : Button
    {
        private bool hovering;

        public FlatButton(string text, Color back, Color fore)
        {
            Text = text;
            BackColor = back;
            ForeColor = fore;
            Font = new Font("Segoe UI Semibold", 8.5f);
        }

        // Without this, clicking a button in the hover menu would take focus from the video.
        public void NeverTakeFocus() { SetStyle(ControlStyles.Selectable, false); }

        internal void Press() { OnClick(EventArgs.Empty); }

        protected override void OnMouseEnter(EventArgs e) { base.OnMouseEnter(e); hovering = true; Invalidate(); }
        protected override void OnMouseLeave(EventArgs e) { base.OnMouseLeave(e); hovering = false; Invalidate(); }

        protected override void OnPaint(PaintEventArgs e)
        {
            Color back = !Enabled ? Theme.Soft : hovering ? Theme.Mix(BackColor, Theme.Muted, 0.25f) : BackColor;
            Graphics g = e.Graphics;
            g.Clear(Theme.Back);
            g.SmoothingMode = SmoothingMode.AntiAlias;
            int d = Theme.Px(6);
            using (var shape = new GraphicsPath())
            using (var brush = new SolidBrush(back))
            {
                shape.AddArc(0, 0, d, d, 180, 90);
                shape.AddArc(Width - d - 1, 0, d, d, 270, 90);
                shape.AddArc(Width - d - 1, Height - d - 1, d, d, 0, 90);
                shape.AddArc(0, Height - d - 1, d, d, 90, 90);
                shape.CloseFigure();
                g.FillPath(brush, shape);
                if (Focused && ShowFocusCues)
                    using (var pen = new Pen(Theme.Time, Theme.Px(2))) g.DrawPath(pen, shape);
            }
            TextRenderer.DrawText(g, Text, Font, ClientRectangle, Enabled ? ForeColor : Theme.Muted,
                TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter | TextFormatFlags.NoPadding);
        }
    }

    // What the click window and the hover menu share: no title bar, a thin border and a shadow.
    internal abstract class Popup : Form
    {
        protected Popup(int width, int height)
        {
            Text = "WiFi Tray";
            FormBorderStyle = FormBorderStyle.None;
            StartPosition = FormStartPosition.Manual;
            AutoScaleMode = AutoScaleMode.None;
            ShowInTaskbar = false;
            BackColor = Theme.Back;
            Font = new Font("Segoe UI", 8.5f);
            ClientSize = new Size(Theme.Px(width), Theme.Px(height));
        }

        protected override CreateParams CreateParams
        {
            get
            {
                CreateParams p = base.CreateParams;
                p.ClassStyle |= 0x20000; // CS_DROPSHADOW
                p.ExStyle |= 0x8;        // WS_EX_TOPMOST
                return p;
            }
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            base.OnPaint(e);
            using (var pen = new Pen(Theme.Mix(Theme.Soft, Theme.Muted, 0.35f)))
                e.Graphics.DrawRectangle(pen, 0, 0, ClientSize.Width - 1, ClientSize.Height - 1);
        }

        protected static void Place(Control control, float left, float top, float width, float height)
        {
            control.SetBounds(Theme.Px(left), Theme.Px(top), Theme.Px(width), Theme.Px(height));
        }

        // Centred above the icon, and always fully on the screen.
        internal static Point PlaceAbove(Point icon, Size size, Rectangle area)
        {
            int gap = Theme.Px(8);
            int x = Math.Min(icon.X - size.Width / 2, area.Right - size.Width - gap);
            int y = Math.Min(icon.Y - Theme.Px(24), area.Bottom - gap) - size.Height;
            return new Point(Math.Max(area.Left + gap, x), Math.Max(area.Top + gap, y));
        }

        public void MoveAbove(Point icon) { Location = PlaceAbove(icon, Size, Screen.FromPoint(icon).WorkingArea); }
    }

    // Opens when the icon is clicked: set any time on the dial.
    internal sealed class Panel : Popup
    {
        public readonly Dial Dial = new Dial();
        public readonly FlatButton TimerButton = new FlatButton("Start timer", Theme.Main, Theme.Back);
        public readonly FlatButton EnableButton = new FlatButton("Enable Wi-Fi", Theme.Soft, Theme.Main);
        public DateTime HiddenAtUtc = DateTime.MinValue;

        public Panel() : base(150, 212)
        {
            KeyPreview = true;
            Dial.Location = new Point(Theme.Px(8), Theme.Px(8));
            Place(TimerButton, 8, 148, 134, 26);
            Place(EnableButton, 8, 178, 134, 26);
            Controls.AddRange(new Control[] { Dial, TimerButton, EnableButton });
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

    // Opens when the pointer rests on the icon: ready-made times, or the time left.
    internal sealed class HoverMenu : Popup
    {
        public readonly List<FlatButton> PresetButtons = new List<FlatButton>();
        public readonly FlatButton NowButton = new FlatButton("Now", Theme.Time, Theme.Back);
        public readonly FlatButton StopButton = new FlatButton("Cancel timer", Theme.Soft, Theme.Main);
        public readonly FlatButton EnableButton = new FlatButton("Enable Wi-Fi", Theme.Main, Theme.Back);
        public readonly FlatButton LeavesButton = new FlatButton("Who is on leave", Theme.Main, Theme.Back);
        public readonly Label Heading = new Label();
        public readonly Label LeavesHeading = new Label();
        public readonly Label TimeLeft = new Label();

        private readonly int bottomRow;
        private bool running;
        private float shareLeft;
        private DateTime changedAtUtc = DateTime.MinValue;

        public event Action<int> PresetChosen;
        public event Action NowChosen;
        public event Action CancelChosen;
        public event Action EnableChosen;
        public event Action LeavesChosen;

        public HoverMenu(int[] presets) : base(190, 134 + 31 * Rows(presets))
        {
            bottomRow = 36 + 31 * Rows(presets);
            Place(Heading, 10, 8, 170, 18);
            Heading.AutoEllipsis = true;
            Place(TimeLeft, 7, 25, 176, 42);
            TimeLeft.Font = new Font("Segoe UI Semibold", 22);
            TimeLeft.ForeColor = Theme.Time;
            Place(LeavesHeading, 10, bottomRow + 43, 170, 18);
            LeavesHeading.Text = "Team leave";
            LeavesHeading.ForeColor = Theme.Muted;
            Controls.AddRange(new Control[] { Heading, TimeLeft, LeavesHeading });

            foreach (int minutes in presets)
            {
                int chosen = minutes;
                var button = new FlatButton(minutes + " min", Theme.Soft, Theme.Main);
                Add(button, delegate { if (PresetChosen != null) PresetChosen(chosen); });
                PresetButtons.Add(button);
            }
            Add(NowButton, delegate { if (NowChosen != null) NowChosen(); });
            Add(StopButton, delegate { if (CancelChosen != null) CancelChosen(); });
            Add(EnableButton, delegate { if (EnableChosen != null) EnableChosen(); });

            Add(LeavesButton, delegate { if (LeavesChosen != null) LeavesChosen(); });
            Place(LeavesButton, 10, bottomRow + 62, 170, 26);

            var grid = new List<FlatButton>(PresetButtons);
            grid.Add(NowButton);
            for (int i = 0; i < grid.Count; i++) Place(grid[i], 10 + i % 3 * 58, 31 + i / 3 * 31, 54, 26);
            Place(StopButton, 10, bottomRow, 83, 26);
            Arrange();
        }

        private static int Rows(int[] presets) { return Math.Max(2, presets.Length / 3 + 1); }

        protected override bool ShowWithoutActivation { get { return true; } }

        protected override CreateParams CreateParams
        {
            get
            {
                CreateParams p = base.CreateParams;
                p.ExStyle |= 0x08000000 | 0x80; // WS_EX_NOACTIVATE, WS_EX_TOOLWINDOW
                return p;
            }
        }

        private void Add(FlatButton button, Action action)
        {
            button.NeverTakeFocus();
            button.Click += delegate
            {
                // The buttons just changed under the pointer, so this is the end of a double-click.
                if ((DateTime.UtcNow - changedAtUtc).TotalMilliseconds < 500) return;
                action();
            };
            Controls.Add(button);
        }

        public void ShowView(bool isRunning, string heading, bool isError, int secondsLeft, int totalSeconds)
        {
            Heading.Text = heading;
            Heading.ForeColor = isError ? Theme.Time : Theme.Muted;
            TimeLeft.Text = Countdown.Format(secondsLeft);
            shareLeft = totalSeconds > 0 ? Math.Min(1f, secondsLeft / (float)totalSeconds) : 0;
            if (running != isRunning)
            {
                running = isRunning;
                changedAtUtc = DateTime.UtcNow;
                Arrange();
            }
            if (running) Invalidate(BarArea());
        }

        private void Arrange()
        {
            foreach (FlatButton button in PresetButtons) button.Visible = !running;
            NowButton.Visible = !running;
            TimeLeft.Visible = StopButton.Visible = running;
            if (running) Place(EnableButton, 97, bottomRow, 83, 26);
            else Place(EnableButton, 10, bottomRow, 170, 26);
            Invalidate();
        }

        private Rectangle BarArea()
        {
            return new Rectangle(Theme.Px(10), Theme.Px(72), Theme.Px(170), Theme.Px(5));
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            base.OnPaint(e);
            using (var line = new SolidBrush(Theme.Soft))
                e.Graphics.FillRectangle(line, Theme.Px(10), Theme.Px(bottomRow + 36), Theme.Px(170), Theme.Px(1));
            if (!running) return;
            Rectangle bar = BarArea();
            using (var track = new SolidBrush(Theme.Soft)) e.Graphics.FillRectangle(track, bar);
            bar.Width = (int)(bar.Width * shareLeft);
            using (var left = new SolidBrush(Theme.Time)) e.Graphics.FillRectangle(left, bar);
        }
    }
}
