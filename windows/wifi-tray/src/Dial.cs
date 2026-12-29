using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Windows.Forms;

namespace WiFiTray
{
    // A clock face set by clicking. The numbers set the minutes or the seconds, whichever is red.
    // Click the time in the middle to switch between them; - and + change it by 1.
    internal sealed class Dial : Control
    {
        internal enum Target { None, Number, Minutes, Seconds, Less, More, Switch }

        internal const int LogicalSize = 134;
        private const float FaceRadius = 66;
        private const float NumberRadius = 53;
        private const float CentreRadius = 40;

        private int totalSeconds;
        private bool locked;
        private bool settingSeconds;
        private Target hoverTarget = Target.None;
        private int hoverNumber;

        public Dial()
        {
            SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer |
                     ControlStyles.UserPaint | ControlStyles.Selectable, true);
            BackColor = Theme.Back;
            TabStop = true;
            AccessibleName = "Countdown dial";
            AccessibleDescription = "Up and Down change minutes. Left and Right change seconds.";
            AccessibleRole = AccessibleRole.Dial;
            Size = new Size(Theme.Px(LogicalSize), Theme.Px(LogicalSize));
        }

        public event EventHandler ValueChanged;

        public int TotalSeconds
        {
            get { return totalSeconds; }
            set
            {
                int next = Math.Max(0, Math.Min(59 * 60 + 59, value));
                if (next == totalSeconds) return;
                totalSeconds = next;
                AccessibleDefaultActionDescription = Countdown.Format(next);
                Invalidate();
                if (ValueChanged != null) ValueChanged(this, EventArgs.Empty);
            }
        }

        // Locked while counting down: the face then shows the time left.
        public bool Locked
        {
            get { return locked; }
            set { locked = value; settingSeconds = false; hoverTarget = Target.None; Invalidate(); }
        }

        internal bool SettingSeconds { get { return settingSeconds; } }

        // dx and dy are measured from the centre, before display scaling.
        internal static Target TargetAt(float dx, float dy, out int number)
        {
            number = 0;
            double distance = Math.Sqrt(dx * dx + dy * dy);
            if (distance > FaceRadius) return Target.None;
            if (distance > CentreRadius)
            {
                double degrees = Math.Atan2(dx, -dy) * 180 / Math.PI;
                if (degrees < 0) degrees += 360;
                number = (int)Math.Round(degrees / 30) % 12 * 5;
                return Target.Number;
            }
            if (dy < 9) return dx < 0 ? Target.Minutes : Target.Seconds;
            if (Math.Abs(dx) < 10) return Target.Switch;
            return dx < 0 ? Target.Less : Target.More;
        }

        private Target TargetAt(Point p, out int number)
        {
            return TargetAt((p.X - Width / 2f) / Theme.Scale, (p.Y - Height / 2f) / Theme.Scale, out number);
        }

        // Minutes and seconds each stop at 0 and 59, and never change each other.
        private void SetPart(bool seconds, int value)
        {
            int stopped = Math.Max(0, Math.Min(59, value));
            TotalSeconds = seconds ? totalSeconds / 60 * 60 + stopped : stopped * 60 + totalSeconds % 60;
        }

        private void Step(bool seconds, int change)
        {
            if (locked) return;
            settingSeconds = seconds;
            SetPart(seconds, (seconds ? totalSeconds % 60 : totalSeconds / 60) + change);
            Invalidate();
        }

        protected override void OnMouseDown(MouseEventArgs e)
        {
            base.OnMouseDown(e);
            Focus();
            if (locked || e.Button != MouseButtons.Left) return;
            int number;
            switch (TargetAt(e.Location, out number))
            {
                case Target.Number: SetPart(settingSeconds, number); break;
                case Target.Minutes: settingSeconds = false; break;
                case Target.Seconds: settingSeconds = true; break;
                case Target.Switch: settingSeconds = !settingSeconds; break;
                case Target.Less: Step(settingSeconds, -1); break;
                case Target.More: Step(settingSeconds, 1); break;
            }
            Invalidate();
        }

        protected override void OnMouseMove(MouseEventArgs e)
        {
            base.OnMouseMove(e);
            int number;
            Target target = TargetAt(e.Location, out number);
            if (locked) target = Target.None;
            SetHover(target, number);
        }

        protected override void OnMouseLeave(EventArgs e)
        {
            base.OnMouseLeave(e);
            SetHover(Target.None, 0);
        }

        private void SetHover(Target target, int number)
        {
            if (target == hoverTarget && number == hoverNumber) return;
            hoverTarget = target;
            hoverNumber = number;
            Cursor = target == Target.None ? Cursors.Default : Cursors.Hand;
            Invalidate();
        }

        protected override void OnMouseWheel(MouseEventArgs e)
        {
            base.OnMouseWheel(e);
            Step(settingSeconds, Math.Sign(e.Delta));
        }

        protected override bool IsInputKey(Keys keyData)
        {
            return keyData == Keys.Up || keyData == Keys.Down || keyData == Keys.Left ||
                   keyData == Keys.Right || base.IsInputKey(keyData);
        }

        protected override void OnKeyDown(KeyEventArgs e)
        {
            base.OnKeyDown(e);
            if (e.KeyCode == Keys.Up) Step(false, 1);
            if (e.KeyCode == Keys.Down) Step(false, -1);
            if (e.KeyCode == Keys.Right) Step(true, 1);
            if (e.KeyCode == Keys.Left) Step(true, -1);
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            Graphics g = e.Graphics;
            g.SmoothingMode = SmoothingMode.AntiAlias;
            FillCircle(g, 0, 0, FaceRadius, Theme.Soft);
            if (locked) DrawTimeLeft(g);
            else DrawNumbers(g);
            FillCircle(g, 0, 0, CentreRadius, Theme.Back);

            string time = Countdown.Format(totalSeconds);
            using (var big = new Font("Segoe UI Semibold", 17))
            using (var small = new Font("Segoe UI", 7))
            using (var sign = new Font("Segoe UI Semibold", 13))
            {
                if (locked)
                {
                    DrawText(g, time, big, Theme.Time, 0, -4);
                    DrawText(g, "to go", small, Theme.Muted, 0, 17);
                    return;
                }
                DrawTime(g, time, big);
                DrawText(g, settingSeconds ? "sec" : "min", small, Theme.Muted, 0, 17);
                DrawText(g, "\u2212", sign, hoverTarget == Target.Less ? Theme.Time : Theme.Main, -21, 16);
                DrawText(g, "+", sign, hoverTarget == Target.More ? Theme.Time : Theme.Main, 21, 16);
            }
        }

        private void DrawNumbers(Graphics g)
        {
            int value = settingSeconds ? totalSeconds % 60 : totalSeconds / 60;
            using (var font = new Font("Segoe UI Semibold", 8))
            {
                if (hoverTarget == Target.Number) FillNumber(g, hoverNumber, 12, Theme.Back);
                FillNumber(g, value, value % 5 == 0 ? 12 : 5, Theme.Time);
                for (int number = 0; number < 60; number += 5)
                {
                    PointF at = OnFace(number);
                    DrawText(g, number.ToString(), font, number == value ? Theme.Back : Theme.Main, at.X, at.Y);
                }
            }
        }

        // A full face is one hour.
        private void DrawTimeLeft(Graphics g)
        {
            if (totalSeconds == 0) return;
            float r = FaceRadius * Theme.Scale;
            using (var brush = new SolidBrush(Theme.Time))
                g.FillPie(brush, Width / 2f - r, Height / 2f - r, r * 2, r * 2, -90, totalSeconds / 10f);
        }

        private void DrawTime(Graphics g, string time, Font font)
        {
            string minutes = time.Substring(0, 2), seconds = time.Substring(3);
            float colon = TextWidth(g, ":", font);
            float offset = (colon + TextWidth(g, "00", font)) / 2 / Theme.Scale;
            DrawText(g, minutes, font, settingSeconds ? Theme.Main : Theme.Time, -offset, -4);
            DrawText(g, ":", font, Theme.Main, 0, -5);
            DrawText(g, seconds, font, settingSeconds ? Theme.Time : Theme.Main, offset, -4);
        }

        private static float TextWidth(Graphics g, string text, Font font)
        {
            return TextRenderer.MeasureText(g, text, font, Size.Empty, TextFormatFlags.NoPadding).Width;
        }

        private static PointF OnFace(int value)
        {
            double angle = value * 6 * Math.PI / 180;
            return new PointF(NumberRadius * (float)Math.Sin(angle), -NumberRadius * (float)Math.Cos(angle));
        }

        private void FillNumber(Graphics g, int value, float radius, Color color)
        {
            PointF at = OnFace(value);
            FillCircle(g, at.X, at.Y, radius, color);
        }

        private void FillCircle(Graphics g, float dx, float dy, float radius, Color color)
        {
            float r = radius * Theme.Scale;
            using (var brush = new SolidBrush(color))
                g.FillEllipse(brush, Width / 2f + dx * Theme.Scale - r, Height / 2f + dy * Theme.Scale - r, r * 2, r * 2);
        }

        private void DrawText(Graphics g, string text, Font font, Color color, float dx, float dy)
        {
            int half = Theme.Px(40);
            var area = new Rectangle((int)Math.Round(Width / 2f + dx * Theme.Scale) - half,
                (int)Math.Round(Height / 2f + dy * Theme.Scale) - half, half * 2, half * 2);
            TextRenderer.DrawText(g, text, font, area, color,
                TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter | TextFormatFlags.NoPadding);
        }
    }
}
