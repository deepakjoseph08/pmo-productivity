using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Text;

namespace WiFiTray
{
    internal sealed class Leave
    {
        public string Engineer;
        public string Name;
        public DateTime Start;
        public DateTime Finish;
        public DateTime? BackOn; // Only known for leaves that had not ended when the file was read.

        public bool Covers(DateTime day) { return Start <= day && Finish >= day; }
    }

    // Every leave in the resource file, as it was at one moment. Saved so the window can open at once,
    // and so it still has a list to show while MS Project is open.
    internal sealed class LeaveList
    {
        private const string Header = "leave-list-2";
        private const string DateFormat = "yyyy-MM-dd";
        private static readonly CultureInfo Plain = CultureInfo.InvariantCulture;

        public readonly List<Leave> Leaves = new List<Leave>();
        // Weekends and public holidays in the project's calendar, for a year from the day the file was read.
        public readonly HashSet<DateTime> DaysOff = new HashSet<DateTime>();
        internal const int CalendarDays = 366;
        public int Engineers;
        public string SourceFile = "";
        public DateTime SourceSavedUtc;
        public DateTime ReadAt;

        // Change this to reorder the people on leave today, for example by BackOn to put the
        // first person back at the top. Today it matches the MS Project window: by name.
        private static int CompareToday(Leave a, Leave b)
        {
            int byName = string.Compare(a.Engineer, b.Engineer, StringComparison.CurrentCultureIgnoreCase);
            return byName != 0 ? byName : a.Start.CompareTo(b.Start);
        }

        public List<Leave> OnLeave(DateTime today)
        {
            List<Leave> found = Leaves.Where(l => l.Covers(today)).ToList();
            found.Sort(CompareToday);
            return found;
        }

        public List<Leave> Starting(DateTime today, DateTime last)
        {
            return Leaves.Where(l => l.Start > today && l.Start <= last)
                .OrderBy(l => l.Start).ThenBy(l => l.Engineer, StringComparer.CurrentCultureIgnoreCase).ToList();
        }

        public int CountOut(DateTime day)
        {
            return Leaves.Where(l => l.Covers(day)).Select(l => l.Engineer).Distinct().Count();
        }

        // The end of this month, or of next month when fewer than 15 days are left.
        // Same rule as QuickTabEnd in the MS Project macro.
        public static DateTime MonthViewEnd(DateTime today)
        {
            var first = new DateTime(today.Year, today.Month, 1);
            DateTime end = first.AddMonths(1).AddDays(-1);
            return end < today.AddDays(15) ? first.AddMonths(2).AddDays(-1) : end;
        }

        public bool IsCurrent(string file, DateTime savedUtc)
        {
            // The calendar was read a year ahead, so read again long before it runs out.
            return string.Equals(SourceFile, file, StringComparison.OrdinalIgnoreCase) && SourceSavedUtc == savedUtc
                && ReadAt.AddDays(300) > DateTime.Now;
        }

        public void Save(string path)
        {
            var text = new StringBuilder();
            text.AppendLine(string.Join("\t", Header, SourceSavedUtc.Ticks.ToString(Plain), ReadAt.Ticks.ToString(Plain),
                Engineers.ToString(Plain), Clean(SourceFile)));
            text.AppendLine(string.Join("\t", DaysOff.OrderBy(d => d).Select(d => d.ToString(DateFormat, Plain))));
            foreach (Leave l in Leaves)
                text.AppendLine(string.Join("\t", Clean(l.Engineer), Clean(l.Name), l.Start.ToString(DateFormat, Plain),
                    l.Finish.ToString(DateFormat, Plain), l.BackOn.HasValue ? l.BackOn.Value.ToString(DateFormat, Plain) : ""));

            // Written beside the old list first, so a crash cannot leave half a list.
            string next = path + ".new";
            File.WriteAllText(next, text.ToString(), Encoding.UTF8);
            File.Copy(next, path, true);
            File.Delete(next);
        }

        // Returns null when there is no list yet, or when it cannot be understood. Both mean: read again.
        public static LeaveList Load(string path)
        {
            if (!File.Exists(path)) return null;
            string[] lines = File.ReadAllLines(path, Encoding.UTF8);
            try
            {
                string[] top = lines[0].Split('\t');
                if (top[0] != Header) return null;
                var list = new LeaveList
                {
                    SourceSavedUtc = new DateTime(long.Parse(top[1], Plain), DateTimeKind.Utc),
                    ReadAt = new DateTime(long.Parse(top[2], Plain)),
                    Engineers = int.Parse(top[3], Plain),
                    SourceFile = top[4]
                };
                foreach (string day in lines[1].Split(new[] { '\t' }, StringSplitOptions.RemoveEmptyEntries)) list.DaysOff.Add(Day(day));
                foreach (string line in lines.Skip(2))
                {
                    string[] p = line.Split('\t');
                    list.Leaves.Add(new Leave
                    {
                        Engineer = p[0], Name = p[1], Start = Day(p[2]), Finish = Day(p[3]),
                        BackOn = p[4].Length == 0 ? (DateTime?)null : Day(p[4])
                    });
                }
                return list;
            }
            catch (FormatException) { return null; }
            catch (OverflowException) { return null; }
            catch (ArgumentOutOfRangeException) { return null; }
            catch (IndexOutOfRangeException) { return null; }
        }

        private static DateTime Day(string text) { return DateTime.ParseExact(text, DateFormat, Plain); }

        private static string Clean(string text) { return (text ?? "").Replace('\t', ' ').Replace('\r', ' ').Replace('\n', ' '); }
    }
}
