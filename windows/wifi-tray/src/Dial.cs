using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Windows.Forms;

namespace WiFiTray
{
    internal static class Theme
    {
        public static readonly Color Back = Color.FromArgb(28, 30, 36);
        public static readonly Color Track = Color.FromArgb(52, 56, 66);
        public static readonly Color Text = Color.FromArgb(240, 242, 246);
        public static readonly Color Muted = Color.FromArgb(165, 171, 184);
        public static readonly Color Minutes = Color.FromArgb(92, 156, 255);
        public static readonly Color Seconds = Color.FromArgb(64, 208, 170);
        public static readonly Color Warning = Color.FromArgb(255, 180, 70);
        public static readonly Color Error = Color.FromArgb(255, 125, 125);

        public static readonly float Scale = ReadScale();

        public static int Px(float logical) { return (int)Math.Round(logical * Scale); }

        private static float ReadScale()
        {
            using (Graphics g = Graphics.FromHwnd(IntPtr.Zero)) return g.DpiX / 96f;
        }
    }

    // Two rings: outer = minutes, inner = seconds. Drag, scroll, or use the arrow keys.
    internal sealed class Dial : Control
    {
        private enum Ring { None, Minutes, Seconds }

        private const float MinuteRadius = 112;
        private const float SecondRadius = 84;
        private const float RingWidth = 14;

        private int totalSeconds;
        private bool locked;
        private Ring dragging = Ring.None;
        private int dragPosition; // Where the pointer is; below 0 or above 59 once it passes an end.

        public Dial()
        {
            SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer |
                     ControlStyles.UserPaint | ControlStyles.Selectable, true);
            BackColor = Theme.Back;
            TabStop = true;
            AccessibleName = "Countdown dial";
            AccessibleDescription = "Up and Down change minutes. Left and Right change seconds.";
            AccessibleRole = AccessibleRole.Dial;
            Size = new Size(Theme.Px(260), Theme.Px(260));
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

        // Locked while counting down: the rings then show the time left.
        public bool Locked
        {
            get { return locked; }
            set { locked = value; dragging = Ring.None; Invalidate(); }
        }

        // 0 is at the top and values run clockwise.
        internal static int ValueFromPoint(float dx, float dy)
        {
            double degrees = Math.Atan2(dx, -dy) * 180 / Math.PI;
            if (degrees < 0) degrees += 360;
            return (int)Math.Round(degrees / 6) % 60;
        }

        private PointF Offset(Point p) { return new PointF(p.X - Width / 2f, p.Y - Height / 2f); }

        private Ring RingAt(Point p)
        {
            PointF o = Offset(p);
            double distance = Math.Sqrt(o.X * o.X + o.Y * o.Y) / Theme.Scale;
            if (distance > (MinuteRadius + SecondRadius) / 2) return Ring.Minutes;
            return distance > SecondRadius - 18 ? Ring.Seconds : Ring.None;
        }

        private int GetPart(Ring ring) { return ring == Ring.Minutes ? totalSeconds / 60 : totalSeconds % 60; }

        // Each ring stops at 0 and 59, like a kitchen timer.
        private void SetPart(Ring ring, int value)
        {
            int stopped = Math.Max(0, Math.Min(59, value));
            if (ring == Ring.Minutes) TotalSeconds = stopped * 60 + totalSeconds % 60;
            if (ring == Ring.Seconds) TotalSeconds = totalSeconds / 60 * 60 + stopped;
        }

        private void Step(Ring ring, int change)
        {
            if (locked) return;
            SetPart(ring, GetPart(ring) + change);
        }

        private int ValueAt(Point p)
        {
            PointF o = Offset(p);
            return ValueFromPoint(o.X, o.Y);
        }

        // The shorter way round from one position to a value: 59 to 0 is +1, not -59.
        private static int ShortestMove(int from, int to)
        {
            int move = (to - from) % 60;
            if (move > 30) move -= 60;
            if (move < -30) move += 60;
            return move;
        }

        private void StartDrag(Point p)
        {
            dragging = RingAt(p);
            int value = ValueAt(p);
            dragPosition = GetPart(dragging);
            // A press on the handle picks it up. A press anywhere else on the ring jumps there.
            if (Math.Abs(ShortestMove(dragPosition, value)) > 1) dragPosition = value;
            DragTo(p);
        }

        private void DragTo(Point p)
        {
            dragPosition += ShortestMove(dragPosition, ValueAt(p));
            // Forget full extra turns, so they never need unwinding.
            if (dragPosition <= -60) dragPosition += 60;
            if (dragPosition >= 119) dragPosition -= 60;
            SetPart(dragging, dragPosition);
        }

        protected override void OnMouseDown(MouseEventArgs e)
        {
            base.OnMouseDown(e);
            Focus();
            if (locked || e.Button != MouseButtons.Left) return;
            StartDrag(e.Location);
        }

        protected override void OnMouseMove(MouseEventArgs e)
        {
            base.OnMouseMove(e);
            Cursor = !locked && RingAt(e.Location) != Ring.None ? Cursors.Hand : Cursors.Default;
            if (dragging != Ring.None) DragTo(e.Location);
        }

        protected override void OnMouseUp(MouseEventArgs e)
        {
            base.OnMouseUp(e);
            dragging = Ring.None;
        }

        protected override void OnMouseWheel(MouseEventArgs e)
        {
            base.OnMouseWheel(e);
            Step(RingAt(e.Location), Math.Sign(e.Delta));
        }

        protected override bool IsInputKey(Keys keyData)
        {
            return keyData == Keys.Up || keyData == Keys.Down || keyData == Keys.Left ||
                   keyData == Keys.Right || base.IsInputKey(keyData);
        }

        protected override void OnKeyDown(KeyEventArgs e)
        {
            base.OnKeyDown(e);
            if (e.KeyCode == Keys.Up) Step(Ring.Minutes, 1);
            if (e.KeyCode == Keys.Down) Step(Ring.Minutes, -1);
            if (e.KeyCode == Keys.Right) Step(Ring.Seconds, 1);
            if (e.KeyCode == Keys.Left) Step(Ring.Seconds, -1);
        }

        protected override void OnGotFocus(EventArgs e) { base.OnGotFocus(e); Invalidate(); }
        protected override void OnLostFocus(EventArgs e) { base.OnLostFocus(e); Invalidate(); }

        protected override void OnPaint(PaintEventArgs e)
        {
            Graphics g = e.Graphics;
            g.SmoothingMode = SmoothingMode.AntiAlias;
            DrawRing(g, MinuteRadius, totalSeconds / 60, Theme.Minutes);
            DrawRing(g, SecondRadius, totalSeconds % 60, Theme.Seconds);

            using (var big = new Font("Segoe UI Semibold", 27))
            using (var small = new Font("Segoe UI", 8.5f))
            {
                int mid = Height / 2;
                DrawCentered(g, Countdown.Format(totalSeconds), big, Theme.Text, mid - Theme.Px(8));
                if (locked)
                {
                    DrawCentered(g, "until Wi-Fi off", small, Theme.Muted, mid + Theme.Px(27));
                }
                else
                {
                    DrawCentered(g, "outer: minutes", small, Theme.Minutes, mid + Theme.Px(23));
                    DrawCentered(g, "inner: seconds", small, Theme.Seconds, mid + Theme.Px(39));
                }
            }
        }

        private void DrawCentered(Graphics g, string text, Font font, Color color, int centerY)
        {
            var area = new Rectangle(0, centerY - Theme.Px(30), Width, Theme.Px(60));
            TextRenderer.DrawText(g, text, font, area, color,
                TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter | TextFormatFlags.NoPadding);
        }

        private void DrawRing(Graphics g, float logicalRadius, int value, Color color)
        {
            float r = logicalRadius * Theme.Scale;
            float cx = Width / 2f;
            float cy = Height / 2f;
            var box = new RectangleF(cx - r, cy - r, r * 2, r * 2);
            using (var track = new Pen(Theme.Track, RingWidth * Theme.Scale))
            using (var arc = new Pen(color, RingWidth * Theme.Scale))
            {
                arc.StartCap = LineCap.Round;
                g.DrawEllipse(track, box);
                if (value > 0) g.DrawArc(arc, box, -90, value * 6);
            }
            if (locked) return;

            double angle = value * 6 * Math.PI / 180;
            float kx = cx + r * (float)Math.Sin(angle);
            float ky = cy - r * (float)Math.Cos(angle);
            float knob = 10 * Theme.Scale;
            using (var fill = new SolidBrush(Focused ? Color.White : Theme.Text))
            using (var edge = new Pen(color, 3 * Theme.Scale))
            {
                g.FillEllipse(fill, kx - knob, ky - knob, knob * 2, knob * 2);
                g.DrawEllipse(edge, kx - knob, ky - knob, knob * 2, knob * 2);
            }
        }
    }
}
