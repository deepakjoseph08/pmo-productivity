using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Threading;
using System.Threading.Tasks;
using System.Windows.Forms;

namespace WiFiTray
{
    // Where each day sits, shared by the column heading and the rows. Sizes are before display scaling.
    internal sealed class DayScale
    {
        public const int Left = 384, Width = 404;
        public readonly DateTime First, Last;
        public readonly int Days;

        public DayScale(DateTime first, DateTime last)
        {
            First = first;
            Last = last;
            Days = (last - first).Days + 1;
        }

        public float X(DateTime day) { return Left + (day - First).Days * (float)Width / Days; }

        public RectangleF Column(DateTime day, float top, float height)
        {
            return Px(X(day), top, Width / (float)Days, height);
        }

        public bool StartsBefore(Leave leave) { return leave.Start < First; }
        public bool EndsAfter(Leave leave) { return leave.Finish > Last; }

        // A bar stops just inside its first and last day, so the day lines stay visible.
        // Where the leave goes on outside the window, it runs right up to the edge.
        public RectangleF Bar(Leave leave, float top, float height)
        {
            float left = StartsBefore(leave) ? X(First) : X(leave.Start) + 2;
            float right = EndsAfter(leave) ? X(Last.AddDays(1)) : X(leave.Finish.AddDays(1)) - 2;
            return Px(left, top, right - left, height);
        }

        public static RectangleF Px(float x, float y, float width, float height)
        {
            return new RectangleF(x * Theme.Scale, y * Theme.Scale, width * Theme.Scale, height * Theme.Scale);
        }
    }

    internal static class Draw
    {
        public static readonly Font Small = new Font("Segoe UI", 9);
        public static readonly Font SmallBold = new Font("Segoe UI Semibold", 9);
        public static readonly Font Name = new Font("Segoe UI Semibold", 10.5f);
        public static readonly Font Title = new Font("Segoe UI Semibold", 19);
        public static readonly Font Tiny = new Font("Segoe UI Semibold", 7.5f);

        // All mixed from the house colours in settings.ini.
        public static Color TodayShade { get { return Theme.Mix(Theme.Back, Theme.Time, 0.07f); } }
        public static Color DayOffShade { get { return Theme.Mix(Theme.Back, Theme.Soft, 0.6f); } }
        public static Color DayLine { get { return Theme.Mix(Theme.Back, Theme.Muted, 0.24f); } }
        public static Color FaintDayLine { get { return Theme.Mix(Theme.Back, Theme.Muted, 0.12f); } }

        public static string Day(DateTime day) { return day.ToString("ddd dd MMM", CultureInfo.InvariantCulture); }

        // "28 to 31 Dec", or "31 Dec to 01 Jan" when the month changes.
        public static string Dates(Leave l)
        {
            string last = l.Finish.ToString("dd MMM", CultureInfo.InvariantCulture);
            if (l.Start == l.Finish) return last;
            bool sameMonth = l.Start.Year == l.Finish.Year && l.Start.Month == l.Finish.Month;
            return l.Start.ToString(sameMonth ? "dd" : "dd MMM", CultureInfo.InvariantCulture) + " to " + last;
        }

        // Splits a long name into lines. It breaks after a space or an underscore, or anywhere if there is none.
        public static List<string> Wrap(string text, Font font, int width)
        {
            var lines = new List<string>();
            text = (text ?? "").Trim();
            while (text.Length > 0)
            {
                int fits = text.Length;
                while (fits > 1 && TextRenderer.MeasureText(text.Substring(0, fits), font, Size.Empty,
                    TextFormatFlags.NoPadding | TextFormatFlags.NoPrefix).Width > width) fits--;
                if (fits < text.Length)
                {
                    int gap = text.LastIndexOfAny(new[] { ' ', '_' }, fits - 1);
                    if (gap > 0) fits = gap + 1;
                }
                lines.Add(text.Substring(0, fits).TrimEnd());
                text = text.Substring(fits).TrimStart();
            }
            return lines;
        }

        // Shades today and the days off, then draws a faint line where each day starts and ends.
        // In the longer view the days are narrow, so the line that starts each week is the stronger one.
        public static void Days(Graphics g, DayScale scale, DateTime today, Func<DateTime, bool> isOff, float left, float top, float height,
            bool lines = true)
        {
            SmoothingMode before = g.SmoothingMode;
            g.SmoothingMode = SmoothingMode.None; // Keeps the lines one sharp pixel wide.
            int y = Theme.Px(top), bottom = Theme.Px(top + height);
            for (DateTime day = scale.First; day <= scale.Last.AddDays(1); day = day.AddDays(1))
            {
                int x = (int)Math.Round((left + scale.X(day)) * Theme.Scale);
                if (day <= scale.Last && (day == today || isOff(day)))
                {
                    int next = (int)Math.Round((left + scale.X(day.AddDays(1))) * Theme.Scale);
                    using (var brush = new SolidBrush(day == today ? TodayShade : DayOffShade)) g.FillRectangle(brush, x, y, next - x, bottom - y);
                }
                if (!lines) continue;
                bool strong = scale.Days <= 14 || day.DayOfWeek == DayOfWeek.Monday || day == scale.First || day > scale.Last;
                using (var brush = new SolidBrush(strong ? DayLine : FaintDayLine))
                    g.FillRectangle(brush, x, y, Math.Max(1, Theme.Px(1)), bottom - y);
            }
            g.SmoothingMode = before;
        }

        public static void Text(Graphics g, string text, Font font, Color color, float x, float y, float width, float height,
            TextFormatFlags align = TextFormatFlags.Left)
        {
            TextRenderer.DrawText(g, text, font, Rectangle.Round(DayScale.Px(x, y, width, height)), color, align |
                TextFormatFlags.VerticalCenter | TextFormatFlags.EndEllipsis | TextFormatFlags.NoPadding |
                TextFormatFlags.NoPrefix | TextFormatFlags.SingleLine);
        }

        public static void Line(Graphics g, float x, float y, float width)
        {
            using (var brush = new SolidBrush(Theme.Soft))
                g.FillRectangle(brush, x * Theme.Scale, Theme.Px(y), width * Theme.Scale, Math.Max(1, Theme.Px(1)));
        }
    }

    // Plain text you can press, so that only real buttons look like buttons.
    // A tab gets a thick line under it when it is the chosen view. A link is always underlined.
    internal sealed class TextButton : Button
    {
        private readonly bool tab;
        private bool chosen, hovering;

        public TextButton(string text, bool isTab)
        {
            Text = text;
            tab = isTab;
            BackColor = Theme.Back;
            Cursor = Cursors.Hand;
            Font = isTab ? new Font("Segoe UI Semibold", 9.75f) : Draw.SmallBold;
            if (isTab) AccessibleRole = AccessibleRole.RadioButton;
        }

        public bool Chosen
        {
            get { return chosen; }
            set
            {
                chosen = value;
                AccessibleDescription = value ? "Selected" : "";
                Invalidate();
            }
        }

        protected override void OnMouseEnter(EventArgs e) { base.OnMouseEnter(e); hovering = true; Invalidate(); }
        protected override void OnMouseLeave(EventArgs e) { base.OnMouseLeave(e); hovering = false; Invalidate(); }

        protected override void OnPaint(PaintEventArgs e)
        {
            Graphics g = e.Graphics;
            g.Clear(Theme.Back);
            bool strong = Enabled && (chosen || hovering || !tab);
            Color color = strong ? Theme.Main : Theme.Muted;
            TextFormatFlags flags = TextFormatFlags.NoPadding | TextFormatFlags.VerticalCenter
                | (tab ? TextFormatFlags.HorizontalCenter : TextFormatFlags.Left);
            TextRenderer.DrawText(g, Text, Font, ClientRectangle, color, flags);
            Size size = TextRenderer.MeasureText(g, Text, Font, Size.Empty, TextFormatFlags.NoPadding);
            using (var brush = new SolidBrush(color))
            {
                if (tab && chosen) g.FillRectangle(brush, 0, Height - Theme.Px(2), Width, Theme.Px(2));
                if (!tab) g.FillRectangle(brush, 0, (Height + size.Height) / 2, size.Width, Math.Max(1, Theme.Px(1)));
            }
            if (Focused && ShowFocusCues)
                using (var pen = new Pen(Theme.Main)) g.DrawRectangle(pen, 0, 0, Width - 1, Height - 1);
        }
    }

    // Windows would jump back to the first row each time the list gets the focus.
    internal sealed class RowScroller : System.Windows.Forms.Panel
    {
        protected override Point ScrollToControl(Control activeControl) { return DisplayRectangle.Location; }
    }

    // The rows: people on leave today, then people whose leave is coming up.
    // Tab reaches the list, and the arrow keys move between people.
    internal sealed class LeaveRows : Control
    {
        internal const int LogicalWidth = 788, RowHeight = 50, SectionHeight = 36, AwayLeft = 190, BackLeft = 294;
        internal const int Pad = 8; // Room on both sides for the outline of the chosen row.
        private const int NameWidth = 178, LineHeight = 15;

        private sealed class Row
        {
            public Leave Leave; // Null for a line of text.
            public string Text;
            public List<string> NameLines;
            public bool OpensMonth;
            public int Top, Height;
            public bool CanSelect { get { return Leave != null || OpensMonth; } }
        }

        private readonly List<Row> rows = new List<Row>();
        private readonly ToolTip tip = new ToolTip();
        private DayScale scale;
        private DateTime today;
        private Func<DateTime, bool> isOff;
        private Row pointed;
        private int selected = -1;

        public event Action MonthChosen;

        public LeaveRows()
        {
            SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.UserPaint
                | ControlStyles.Selectable, true);
            BackColor = Theme.Back;
            TabStop = true;
            AccessibleRole = AccessibleRole.List;
            AccessibleName = "People on leave";
        }

        internal IEnumerable<Leave> Shown { get { return rows.Where(r => r.Leave != null).Select(r => r.Leave); } }
        internal IEnumerable<string> Lines { get { return rows.Where(r => r.Leave == null).Select(r => r.Text); } }
        internal string SelectedText { get { return selected < 0 ? "" : Describe(rows[selected]); } }

        public void ShowList(LeaveList list, DateTime day, DayScale days, bool month, Func<DateTime, bool> dayOff)
        {
            today = day;
            scale = days;
            isOff = dayOff;
            rows.Clear();
            if (list != null)
            {
                List<Leave> now = list.OnLeave(day), next = list.Starting(day, days.Last);
                foreach (Leave l in now) Add(l);
                if (now.Count == 0) Add("Nobody");
                Add("Coming up");
                foreach (Leave l in next) Add(l);
                if (next.Count == 0) Add("Nobody by " + Draw.Day(days.Last));
                if (!month)
                {
                    DateTime end = LeaveList.MonthViewEnd(day);
                    int later = list.Starting(days.Last, end).Count;
                    if (later > 0) Add("Show " + later + " more, up to " + Draw.Day(end)).OpensMonth = true;
                }
            }
            pointed = null;
            tip.SetToolTip(this, null);
            if (selected >= rows.Count || (selected >= 0 && !rows[selected].CanSelect)) selected = rows.FindIndex(r => r.CanSelect);
            Size = new Size(Theme.Px(LogicalWidth + 2 * Pad), Theme.Px(LogicalHeight));
            Invalidate();
        }

        internal int LogicalHeight { get { return rows.Sum(r => r.Height); } }

        // A long leave name makes its row taller, so the whole name is always readable.
        private void Add(Leave leave)
        {
            List<string> lines = Draw.Wrap(leave.Name, Draw.Small, Theme.Px(NameWidth));
            int height = Math.Max(RowHeight, 20 + lines.Count * LineHeight + 10);
            rows.Add(new Row { Leave = leave, NameLines = lines, Top = LogicalHeight, Height = height });
        }

        private Row Add(string text)
        {
            var row = new Row { Text = text, Top = LogicalHeight, Height = SectionHeight };
            rows.Add(row);
            return row;
        }

        internal static string Details(Leave l)
        {
            return l.Name + "\n" + Draw.Dates(l) + (l.BackOn.HasValue ? ", back " + Draw.Day(l.BackOn.Value) : "");
        }

        private static string Describe(Row row)
        {
            return row.Leave == null ? row.Text : row.Leave.Engineer + ", " + Details(row.Leave).Replace("\n", ", ");
        }

        protected override void OnMouseMove(MouseEventArgs e)
        {
            base.OnMouseMove(e);
            Row row = RowAt(e.Y);
            if (row == pointed) return;
            pointed = row;
            Cursor = row != null && row.OpensMonth ? Cursors.Hand : Cursors.Default;
            tip.SetToolTip(this, row == null || row.Leave == null ? null : row.Leave.Engineer + "\n" + Details(row.Leave));
        }

        protected override void OnMouseClick(MouseEventArgs e)
        {
            base.OnMouseClick(e);
            Row row = RowAt(e.Y);
            if (e.Button == MouseButtons.Left && row != null && row.OpensMonth && MonthChosen != null) MonthChosen();
        }

        private Row RowAt(int y)
        {
            float logical = y / Theme.Scale;
            return rows.FirstOrDefault(r => logical >= r.Top && logical < r.Top + r.Height);
        }

        protected override void OnGotFocus(EventArgs e)
        {
            base.OnGotFocus(e);
            Select(selected >= 0 ? selected : rows.FindIndex(r => r.CanSelect));
        }

        protected override void OnLostFocus(EventArgs e) { base.OnLostFocus(e); Invalidate(); }

        // Without this, Windows uses these keys to move to the next button.
        protected override bool IsInputKey(Keys key)
        {
            return key == Keys.Up || key == Keys.Down || key == Keys.Home || key == Keys.End || key == Keys.Enter || base.IsInputKey(key);
        }

        protected override void OnKeyDown(KeyEventArgs e)
        {
            base.OnKeyDown(e);
            if (e.KeyCode == Keys.Down) Select(rows.FindIndex(selected + 1, r => r.CanSelect));
            if (e.KeyCode == Keys.Up && selected > 0) Select(rows.FindLastIndex(selected - 1, r => r.CanSelect));
            if (e.KeyCode == Keys.Home) Select(rows.FindIndex(r => r.CanSelect));
            if (e.KeyCode == Keys.End) Select(rows.FindLastIndex(r => r.CanSelect));
            if (e.KeyCode == Keys.Enter && selected >= 0 && rows[selected].OpensMonth && MonthChosen != null) MonthChosen();
        }

        private void Select(int index)
        {
            if (index < 0) return;
            selected = index;
            Invalidate();
            ScrollTo(rows[index]);
            AccessibilityNotifyClients(AccessibleEvents.Focus, index); // Screen readers then read the row aloud.
        }

        private void ScrollTo(Row row)
        {
            var scroller = Parent as ScrollableControl;
            if (scroller == null) return;
            int top = Theme.Px(row.Top), bottom = Theme.Px(row.Top + row.Height), now = -scroller.AutoScrollPosition.Y;
            if (top < now) scroller.AutoScrollPosition = new Point(0, top);
            else if (bottom > now + scroller.ClientSize.Height) scroller.AutoScrollPosition = new Point(0, bottom - scroller.ClientSize.Height);
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            Graphics g = e.Graphics;
            g.SmoothingMode = SmoothingMode.AntiAlias;
            if (rows.Count == 0) return;
            Draw.Days(g, scale, today, isOff, Pad, 0, LogicalHeight);
            foreach (Row row in rows)
            {
                if (row.Leave != null) PaintLeave(g, row);
                else PaintText(g, row);
                Draw.Line(g, Pad, row.Top, LogicalWidth);
            }
            if (!Focused || selected < 0) return;
            using (var pen = new Pen(Theme.Main, Theme.Px(2)))
                g.DrawRectangle(pen, Theme.Px(1), Theme.Px(rows[selected].Top + 1), Theme.Px(LogicalWidth + 2 * Pad - 2), Theme.Px(rows[selected].Height - 2));
        }

        private static void PaintText(Graphics g, Row row)
        {
            Draw.Text(g, row.Text, Draw.SmallBold, row.OpensMonth ? Theme.Main : Theme.Muted, Pad, row.Top + 6, 300, 26);
            if (!row.OpensMonth) return;
            int width = TextRenderer.MeasureText(g, row.Text, Draw.SmallBold, Size.Empty, TextFormatFlags.NoPadding).Width;
            using (var brush = new SolidBrush(Theme.Main))
                g.FillRectangle(brush, Theme.Px(Pad), Theme.Px(row.Top + 28), width, Math.Max(1, Theme.Px(1)));
        }

        private void PaintLeave(Graphics g, Row row)
        {
            Leave l = row.Leave;
            float text = row.Top + (row.Height - 20 - row.NameLines.Count * LineHeight) / 2f;
            Draw.Text(g, l.Engineer, Draw.Name, Theme.Main, Pad, text, NameWidth, 20);
            for (int i = 0; i < row.NameLines.Count; i++)
                Draw.Text(g, row.NameLines[i], Draw.Small, Theme.Muted, Pad, text + 20 + i * LineHeight, NameWidth + 4, LineHeight);
            Draw.Text(g, Draw.Dates(l), Draw.Small, Theme.Main, Pad + AwayLeft, row.Top, 102, row.Height);
            Draw.Text(g, l.BackOn.HasValue ? Draw.Day(l.BackOn.Value) : "", Draw.SmallBold, Theme.Main, Pad + BackLeft, row.Top, 86, row.Height);

            RectangleF bar = scale.Bar(l, row.Top + (row.Height - 18) / 2f, 18);
            bar.X += Pad * Theme.Scale;
            using (GraphicsPath shape = BarShape(bar, scale.StartsBefore(l), scale.EndsAfter(l)))
            using (var brush = new SolidBrush(l.Covers(today) ? Theme.Time : Theme.Main)) g.FillPath(brush, shape);
        }

        // A round end means the leave starts or stops there. A flat end means it goes on outside the window.
        internal static GraphicsPath BarShape(RectangleF bar, bool flatLeft, bool flatRight)
        {
            float round = Math.Min(bar.Height, bar.Width);
            var shape = new GraphicsPath();
            if (flatLeft) shape.AddLine(bar.Left, bar.Bottom, bar.Left, bar.Top);
            else
            {
                shape.AddArc(bar.Left, bar.Bottom - round, round, round, 90, 90);
                shape.AddArc(bar.Left, bar.Top, round, round, 180, 90);
            }
            if (flatRight) shape.AddLine(bar.Right, bar.Top, bar.Right, bar.Bottom);
            else
            {
                shape.AddArc(bar.Right - round, bar.Top, round, round, 270, 90);
                shape.AddArc(bar.Right - round, bar.Bottom - round, round, round, 0, 90);
            }
            shape.CloseFigure();
            return shape;
        }

        protected override AccessibleObject CreateAccessibilityInstance() { return new ListAccess(this); }

        // Lets a screen reader see each row, because the rows are drawn and are not separate controls.
        private sealed class ListAccess : ControlAccessibleObject
        {
            private readonly LeaveRows list;
            public ListAccess(LeaveRows owner) : base(owner) { list = owner; }
            public override int GetChildCount() { return list.rows.Count; }
            public override AccessibleObject GetChild(int index)
            {
                return index >= 0 && index < list.rows.Count ? new RowAccess(list, index) : null;
            }
            public override AccessibleObject GetFocused() { return list.Focused ? GetChild(list.selected) : null; }
            public override AccessibleObject GetSelected() { return GetChild(list.selected); }
        }

        private sealed class RowAccess : AccessibleObject
        {
            private readonly LeaveRows list;
            private readonly int index;
            public RowAccess(LeaveRows owner, int row) { list = owner; index = row; }

            private Row Row { get { return index < list.rows.Count ? list.rows[index] : new Row { Text = "" }; } }
            public override string Name { get { return Describe(Row); } set { } }
            public override AccessibleRole Role { get { return Row.OpensMonth ? AccessibleRole.Link : AccessibleRole.ListItem; } }
            public override AccessibleObject Parent { get { return list.AccessibilityObject; } }
            public override AccessibleStates State
            {
                get
                {
                    if (!Row.CanSelect) return AccessibleStates.ReadOnly;
                    AccessibleStates state = AccessibleStates.Focusable | AccessibleStates.Selectable;
                    return index == list.selected && list.Focused ? state | AccessibleStates.Focused | AccessibleStates.Selected : state;
                }
            }
            public override Rectangle Bounds
            {
                get { return list.RectangleToScreen(new Rectangle(0, Theme.Px(Row.Top), list.Width, Theme.Px(Row.Height))); }
            }
        }

        protected override void Dispose(bool disposing)
        {
            if (disposing) tip.Dispose();
            base.Dispose(disposing);
        }
    }

    internal sealed class LeaveWindow : Form
    {
        private const int LogicalWidth = 848, Side = 30, RowsTop = 164, TotalsHeight = 34, FooterHeight = 66;

        internal readonly LeaveRows Rows = new LeaveRows();
        internal readonly TextButton TwoWeeks = new TextButton("2 weeks", true);
        internal readonly TextButton Month = new TextButton("", true);
        internal readonly FlatButton RefreshButton = new FlatButton("Refresh", Theme.Soft, Theme.Main);
        internal readonly FlatButton FileButton = new FlatButton("Open in MS Project", Theme.Soft, Theme.Main);
        internal readonly FlatButton ExportButton = new FlatButton("Export to Excel", Theme.Main, Theme.Back);
        internal readonly TextButton ChangeButton = new TextButton("Change file", false);
        internal readonly FlatButton CloseButton = new FlatButton("\u00D7", Theme.Back, Theme.Muted);

        // Replaced by the tests, so they never start MS Project.
        internal Func<string, LeaveList> ReadFile = ProjectReader.Read;
        internal Action<string> ExportFile = ProjectReader.Export;
        internal Func<bool> ProjectIsOpen = ProjectReader.ProjectIsOpen;
        internal Func<DateTime> Today = delegate { return DateTime.Today; };

        private readonly RowScroller scroller = new RowScroller();
        private readonly System.Windows.Forms.Timer animation = new System.Windows.Forms.Timer();
        private readonly System.Windows.Forms.Timer watch = new System.Windows.Forms.Timer();
        private readonly string listPath, filePath;
        private readonly TaskScheduler ui;
        private LeaveList list;
        private string leaveFile = "";
        private DateTime failedSaveUtc = DateTime.MinValue; // Stops an automatic retry of the same failure.
        private DayScale scale;
        private DateTime shownDay;
        private bool projectOpen;
        private bool month;
        private bool statusIsError;
        private bool closeAfterReading;
        private bool keepStatus;
        private float step;

        internal string StatusText = "";
        internal bool Reading { get; private set; }

        public LeaveWindow(string dataFolder)
        {
            Directory.CreateDirectory(dataFolder);
            listPath = Path.Combine(dataFolder, "leave-list.txt");
            filePath = Path.Combine(dataFolder, "leave-file.txt");

            Text = "Who is on leave";
            FormBorderStyle = FormBorderStyle.None;
            StartPosition = FormStartPosition.Manual;
            AutoScaleMode = AutoScaleMode.None;
            BackColor = Theme.Back;
            DoubleBuffered = true;
            KeyPreview = true;

            scroller.AutoScroll = true;
            scroller.BackColor = Theme.Back;
            scroller.Controls.Add(Rows);
            Controls.AddRange(new Control[] { TwoWeeks, Month, scroller, ChangeButton, RefreshButton, FileButton, ExportButton, CloseButton });
            CloseButton.AccessibleName = "Close";
            CloseButton.Font = new Font("Segoe UI", 14);

            Rows.MonthChosen += delegate { ShowMonth(true); };
            TwoWeeks.Click += delegate { ShowMonth(false); };
            Month.Click += delegate { ShowMonth(true); };
            RefreshButton.Click += delegate { StartReading(); };
            FileButton.Click += delegate { if (File.Exists(leaveFile)) OpenProject(); else ChooseFile(); };
            ExportButton.Click += delegate { StartExport(); };
            ChangeButton.Click += delegate { ChooseFile(); };
            CloseButton.Click += delegate { Close(); };
            animation.Interval = 30;
            animation.Tick += delegate { step = (step + 0.012f) % 1; Invalidate(ProgressArea()); };
            watch.Interval = 2000;
            watch.Tick += delegate { Watch(); };
            watch.Start();

            IntPtr handle = Handle; // Creates the window now, so background work can report back.
            // Kept from the start: looked up later, it can point to a different thread.
            ui = TaskScheduler.FromCurrentSynchronizationContext();
            LoadSaved();
            RefreshView();
            CentreOnScreen();
        }

        private void LoadSaved()
        {
            try
            {
                if (File.Exists(filePath)) leaveFile = File.ReadAllText(filePath).Trim();
                list = LeaveList.Load(listPath);
                // A list from another file would name the wrong team.
                if (list != null && !string.Equals(list.SourceFile, leaveFile, StringComparison.OrdinalIgnoreCase)) list = null;
            }
            catch (IOException error) { SetStatus("Could not read the saved list: " + error.Message, true); }
            catch (UnauthorizedAccessException error) { SetStatus("Could not read the saved list: " + error.Message, true); }
        }

        // Runs when the window opens and whenever it comes to the front.
        internal void CheckFile()
        {
            if (Reading) return;
            projectOpen = ProjectIsOpen();
            if (!File.Exists(leaveFile))
            {
                SetStatus(leaveFile.Length == 0 ? "Choose your MS Project resource file to begin."
                    : "Cannot find " + Path.GetFileName(leaveFile) + ". Choose it again.", leaveFile.Length > 0);
            }
            else if (projectOpen) ShowProjectOpen();
            else
            {
                DateTime saved = File.GetLastWriteTimeUtc(leaveFile);
                if (list != null && list.IsCurrent(leaveFile, saved))
                {
                    if (!keepStatus) SetStatus(ReadText() + ". Up to date.", false);
                    keepStatus = false;
                }
                else if (saved != failedSaveUtc) StartReading();
            }
            RefreshView();
        }

        // Runs every 2 seconds, for what changes while the window just stays open:
        // midnight moves "today", and MS Project opens or closes.
        internal void Watch()
        {
            if (Reading) return;
            bool open = ProjectIsOpen();
            if (open == projectOpen && Today() == shownDay) return;
            if (projectOpen && !open) failedSaveUtc = DateTime.MinValue; // Closing MS Project may have cleared the problem.
            keepStatus = false;
            CheckFile();
        }

        private void ShowProjectOpen()
        {
            projectOpen = true;
            SetStatus(list == null ? "Close MS Project to read the leaves."
                : "Read " + ReadWhen() + ". Close MS Project to refresh or export.", list == null);
        }

        private string ReadText() { return Path.GetFileName(leaveFile) + ", read " + ReadWhen(); }

        private string ReadWhen()
        {
            string day = list.ReadAt.Date == DateTime.Today ? "today" : Draw.Day(list.ReadAt);
            return day + " at " + list.ReadAt.ToString("h:mm tt", CultureInfo.InvariantCulture);
        }

        internal void StartReading()
        {
            if (Reading) return;
            if (!File.Exists(leaveFile)) { CheckFile(); return; }
            if (ProjectIsOpen())
            {
                ShowProjectOpen();
                RefreshView();
                return;
            }

            SetStatus(list == null ? "Reading MS Project..." : "Reading MS Project... Showing the last list until then.", false);
            string file = leaveFile;
            DateTime saved = File.GetLastWriteTimeUtc(file);
            LeaveList read = null;
            RunInBackground(delegate { read = ReadFile(file); }, delegate(Exception error)
            {
                if (error != null)
                {
                    failedSaveUtc = saved;
                    SetStatus("Could not read the leaves: " + error.GetBaseException().Message, true);
                }
                else
                {
                    failedSaveUtc = DateTime.MinValue;
                    list = read;
                    SetStatus(ReadText() + ". Up to date.", false);
                    SaveList();
                }
            });
        }

        internal void StartExport()
        {
            if (Reading) return;
            if (!File.Exists(leaveFile)) { CheckFile(); return; }
            if (ProjectIsOpen())
            {
                ShowProjectOpen();
                RefreshView();
                return;
            }
            string file = leaveFile;
            SetStatus("Building the Excel report...", false);
            RunInBackground(delegate { ExportFile(file); }, delegate(Exception error)
            {
                if (error != null) SetStatus("Could not export: " + error.GetBaseException().Message, true);
                else SetStatus("The report is open in Excel. Save it there to keep it.", false);
                keepStatus = true; // Or the message would vanish as soon as this window comes to the front.
            });
        }

        // One job at a time, away from the window so it stays usable.
        private void RunInBackground(Action work, Action<Exception> done)
        {
            Reading = true;
            animation.Start();
            RefreshView();
            Task.Factory.StartNew(work, CancellationToken.None, TaskCreationOptions.LongRunning, TaskScheduler.Default)
                .ContinueWith(delegate(Task task)
            {
                Exception error = task.Exception; // Reading it also marks it as handled.
                if (IsDisposed) return;
                Reading = false;
                animation.Stop();
                done(error);
                RefreshView();
                if (closeAfterReading) Close();
            }, ui);
        }

        private void SaveList()
        {
            try { list.Save(listPath); }
            catch (IOException error) { SetStatus("Up to date, but the list was not saved: " + error.Message, true); }
            catch (UnauthorizedAccessException error) { SetStatus("Up to date, but the list was not saved: " + error.Message, true); }
        }

        private void ChooseFile()
        {
            using (var dialog = new OpenFileDialog { Title = "Choose your resource file", Filter = "MS Project files (*.mpp)|*.mpp" })
                if (dialog.ShowDialog(this) == DialogResult.OK) UseFile(dialog.FileName);
        }

        internal void UseFile(string file)
        {
            leaveFile = file;
            list = null;
            failedSaveUtc = DateTime.MinValue;
            try { File.WriteAllText(filePath, file); }
            catch (IOException error) { MessageBox.Show(this, "Your choice was not saved: " + error.Message, Text); }
            catch (UnauthorizedAccessException error) { MessageBox.Show(this, "Your choice was not saved: " + error.Message, Text); }
            CheckFile();
        }

        private void OpenProject()
        {
            try { using (Process.Start(leaveFile)) { } }
            catch (System.ComponentModel.Win32Exception error)
            {
                SetStatus("Could not open the file: " + error.Message, true);
                RefreshView();
            }
        }

        private void ShowMonth(bool show)
        {
            month = show;
            RefreshView();
        }

        private void SetStatus(string text, bool isError)
        {
            StatusText = text;
            statusIsError = isError;
        }

        private void RefreshView()
        {
            DateTime today = shownDay = Today(), end = LeaveList.MonthViewEnd(today);
            scale = new DayScale(today, month ? end : today.AddDays(13));
            TwoWeeks.Chosen = !month;
            Month.Chosen = month;
            Month.Text = "To " + end.ToString("dd MMM", CultureInfo.InvariantCulture);
            bool found = File.Exists(leaveFile);
            RefreshButton.Enabled = ExportButton.Enabled = !Reading && found && !projectOpen;
            ChangeButton.Enabled = !Reading;
            ChangeButton.Visible = found;
            FileButton.Text = found ? "Open in MS Project" : "Choose file";
            Rows.ShowList(list, today, scale, month, IsOff);
            Arrange();
            Invalidate();
        }

        // Before the first read there is no calendar yet, so only weekends are known.
        private bool IsOff(DateTime day)
        {
            if (list != null) return list.DaysOff.Contains(day);
            return day.DayOfWeek == DayOfWeek.Saturday || day.DayOfWeek == DayOfWeek.Sunday;
        }

        // The window is as tall as its rows, up to the height of the screen. Then the rows scroll.
        private void Arrange()
        {
            int most = (int)(Screen.FromControl(this).WorkingArea.Height / Theme.Scale) - 40;
            int rowsHeight = Math.Min(Math.Max(Rows.LogicalHeight, 90), most - RowsTop - TotalsHeight - FooterHeight);
            int height = RowsTop + rowsHeight + TotalsHeight + FooterHeight;
            ClientSize = new Size(Theme.Px(LogicalWidth), Theme.Px(height));
            Place(CloseButton, LogicalWidth - 42, 8, 30, 26);
            Place(Month, LogicalWidth - Side - 62, 66, 62, 26);
            Place(TwoWeeks, LogicalWidth - Side - 134, 66, 56, 26);
            // The scroll bar uses the empty margin on the right.
            Place(scroller, Side - LeaveRows.Pad, RowsTop, LogicalWidth - Side + LeaveRows.Pad - 2, rowsHeight);
            Place(ChangeButton, Side, height - 34, 66, 22);
            Place(ExportButton, LogicalWidth - Side - 116, height - 48, 116, 30);
            Place(FileButton, LogicalWidth - Side - 260, height - 48, 136, 30);
            Place(RefreshButton, LogicalWidth - Side - 340, height - 48, 72, 30);
            KeepOnScreen();
        }

        private static void Place(Control control, int left, int top, int width, int height)
        {
            control.SetBounds(Theme.Px(left), Theme.Px(top), Theme.Px(width), Theme.Px(height));
        }

        private void CentreOnScreen()
        {
            Rectangle area = Screen.FromPoint(Cursor.Position).WorkingArea;
            Location = new Point(area.Left + (area.Width - Width) / 2, area.Top + (area.Height - Height) / 3);
            KeepOnScreen();
        }

        private void KeepOnScreen()
        {
            Rectangle area = Screen.FromControl(this).WorkingArea;
            if (Bottom > area.Bottom) Top = Math.Max(area.Top, area.Bottom - Height);
        }

        private Rectangle ProgressArea()
        {
            return Rectangle.Round(DayScale.Px(Side, ClientSize.Height / Theme.Scale - FooterHeight + 4, LogicalWidth - 2 * Side, 3));
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            Graphics g = e.Graphics;
            g.SmoothingMode = SmoothingMode.AntiAlias;
            float height = ClientSize.Height / Theme.Scale;
            Draw.Text(g, Text, Draw.Small, Theme.Muted, Side, 10, 300, 22);

            DateTime today = shownDay;
            int count = list == null ? 0 : list.CountOut(today);
            Draw.Text(g, list == null ? "No list yet" : count == 0 ? "Nobody is on leave today"
                : count + " of " + list.Engineers + " on leave today", Draw.Title, Theme.Main, Side, 38, 520, 34);
            Draw.Text(g, today.ToString("dddd dd MMMM yyyy", CultureInfo.InvariantCulture), Draw.Small, Theme.Muted, Side, 73, 400, 18);

            Draw.Text(g, "On leave today", Draw.SmallBold, Theme.Muted, Side, 142, 180, 18);
            Draw.Text(g, "Away", Draw.SmallBold, Theme.Muted, Side + LeaveRows.AwayLeft, 142, 90, 18);
            Draw.Text(g, "Back on", Draw.SmallBold, Theme.Muted, Side + LeaveRows.BackLeft, 142, 80, 18);
            PaintDays(g, today);
            if (list != null) PaintTotals(g, today, height - FooterHeight - TotalsHeight);

            Rectangle bar = ProgressArea();
            if (Reading)
            {
                using (var track = new SolidBrush(Theme.Soft)) g.FillRectangle(track, bar);
                float x = bar.Left + (bar.Width * 1.3f) * step - bar.Width * 0.3f;
                float from = Math.Max(bar.Left, x), to = Math.Min(bar.Right, x + bar.Width * 0.3f);
                using (var moving = new SolidBrush(Theme.Main)) if (to > from) g.FillRectangle(moving, from, bar.Top, to - from, bar.Height);
            }
            else Draw.Line(g, Side, height - FooterHeight + 4, LogicalWidth - 2 * Side);
            Draw.Text(g, StatusText, Draw.Small, statusIsError ? Theme.Time : Theme.Muted, Side, height - 54, 436, 20);
        }

        // Two weeks: every day. The longer view: only today and Mondays, because the days are too narrow for more.
        private void PaintDays(Graphics g, DateTime today)
        {
            // The dates are wider than the days in the longer view, so there the lines only mark the bottom edge.
            Draw.Days(g, scale, today, IsOff, Side, 125, RowsTop - 125, !month);
            if (month) Draw.Days(g, scale, today, IsOff, Side, RowsTop - 5, 5);
            for (DateTime day = scale.First; day <= scale.Last; day = day.AddDays(1))
            {
                float left = Side + scale.X(day), wide = DayScale.Width / (float)scale.Days, middle = left + wide / 2;
                if (day == scale.First || day.Day == 1)
                {
                    // When the next month starts within a day or two, its name needs this space.
                    float room = (day.AddMonths(1).AddDays(1 - day.Day) - day).Days * wide;
                    float move = day == scale.First && room < 28 ? 28 - room : 0;
                    Draw.Text(g, day.ToString("MMM", CultureInfo.InvariantCulture), Draw.SmallBold, Theme.Main, left + 3 - move, 106, 40, 17);
                }
                if (month && day != today && (day.DayOfWeek != DayOfWeek.Monday || scale.X(day) - scale.X(today) < 28)) continue;
                Color color = day == today ? Theme.Time : IsOff(day) ? Theme.Muted : Theme.Main;
                if (!month) Draw.Text(g, day.ToString("ddd", CultureInfo.InvariantCulture).Substring(0, 2), Draw.Small,
                    day == today ? Theme.Time : Theme.Muted, middle - 14, 126, 28, 16, TextFormatFlags.HorizontalCenter);
                Draw.Text(g, day.Day.ToString(CultureInfo.InvariantCulture), Draw.SmallBold, color, middle - 14, 142, 28, 18, TextFormatFlags.HorizontalCenter);
            }
        }

        // How many people are out on each working day. It stays in view when the rows scroll.
        private void PaintTotals(Graphics g, DateTime today, float top)
        {
            Draw.Days(g, scale, today, IsOff, Side, top, TotalsHeight);
            using (var brush = new SolidBrush(Theme.Main)) g.FillRectangle(brush, DayScale.Px(Side, top, LeaveRows.LogicalWidth, 2));
            Draw.Text(g, "People out each day", Draw.SmallBold, Theme.Main, Side, top + 2, 300, TotalsHeight - 2);
            for (DateTime day = scale.First; day <= scale.Last; day = day.AddDays(1))
            {
                int count = IsOff(day) ? 0 : list.CountOut(day);
                float middle = Side + scale.X(day) + DayScale.Width / (float)scale.Days / 2;
                if (count > 0) Draw.Text(g, count.ToString(CultureInfo.InvariantCulture), month ? Draw.Tiny : Draw.SmallBold, Theme.Main,
                    middle - 14, top + 2, 28, TotalsHeight - 2, TextFormatFlags.HorizontalCenter);
            }
        }

        protected override CreateParams CreateParams
        {
            get
            {
                CreateParams p = base.CreateParams;
                p.ClassStyle |= 0x20000; // CS_DROPSHADOW
                return p;
            }
        }

        [DllImport("dwmapi.dll")]
        private static extern int DwmSetWindowAttribute(IntPtr window, int attribute, ref int value, int size);

        protected override void OnHandleCreated(EventArgs e)
        {
            base.OnHandleCreated(e);
            int round = 2; // Rounded corners. Windows 10 does not know this setting and keeps them square.
            DwmSetWindowAttribute(Handle, 33, ref round, sizeof(int));
        }

        // Ending the program during a read would leave a hidden MS Project behind. So the window
        // only hides, and the program ends when the read is done.
        protected override void OnFormClosing(FormClosingEventArgs e)
        {
            if (Reading && e.CloseReason == CloseReason.UserClosing)
            {
                e.Cancel = true;
                closeAfterReading = true;
                Hide();
            }
            base.OnFormClosing(e);
        }

        protected override void OnShown(EventArgs e)
        {
            base.OnShown(e);
            BringForward();
        }

        // Windows can open a program started by a task behind other windows. This puts it in front once.
        internal void BringForward()
        {
            closeAfterReading = false;
            Show();
            if (WindowState == FormWindowState.Minimized) WindowState = FormWindowState.Normal;
            TopMost = true;
            Activate();
            TopMost = false;
        }

        protected override void OnActivated(EventArgs e)
        {
            base.OnActivated(e);
            CheckFile();
        }

        protected override void OnKeyDown(KeyEventArgs e)
        {
            base.OnKeyDown(e);
            if (e.KeyCode == Keys.Escape) Close();
            if (e.KeyCode == Keys.F5) StartReading();
        }

        // The empty area at the top moves the window, like a title bar.
        protected override void WndProc(ref Message m)
        {
            base.WndProc(ref m);
            if (m.Msg != 0x84 || (int)m.Result != 1) return; // WM_NCHITTEST, HTCLIENT
            Point p = PointToClient(new Point((short)(m.LParam.ToInt64() & 0xFFFF), (short)(m.LParam.ToInt64() >> 16 & 0xFFFF)));
            if (p.Y < Theme.Px(100)) m.Result = (IntPtr)2; // HTCAPTION
        }

        protected override void Dispose(bool disposing)
        {
            if (disposing) { animation.Dispose(); watch.Dispose(); }
            base.Dispose(disposing);
        }
    }

    internal static class LeaveProgram
    {
        [STAThread]
        private static void Main(string[] args)
        {
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);

            bool first;
            using (var show = new EventWaitHandle(false, EventResetMode.AutoReset, @"Local\WiFiTray.Leaves.Show"))
            using (new Mutex(true, @"Local\WiFiTray.Leaves", out first))
            {
                if (!first) { show.Set(); return; } // Already open: bring that window forward instead.

                Settings.Load(Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "settings.ini")); // The tray reports mistakes.
                int data = Array.IndexOf(args, "--data"); // Used for testing, to keep away from the real list.
                string folder = data >= 0 && data + 1 < args.Length ? args[data + 1]
                    : Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "WiFiTray");
                using (var window = new LeaveWindow(folder))
                {
                    IntPtr handle = window.Handle; // Creates the window now, so the signal below can reach it.
                    RegisteredWaitHandle wait = ThreadPool.RegisterWaitForSingleObject(show, delegate
                    {
                        if (!window.IsDisposed) window.BeginInvoke((Action)window.BringForward);
                    }, null, Timeout.Infinite, false);
                    Application.Run(window);
                    wait.Unregister(null);
                }
            }
        }
    }
}
