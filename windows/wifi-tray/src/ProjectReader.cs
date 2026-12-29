using System;
using System.Diagnostics;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Threading;

namespace WiFiTray
{
    // Reads the leaves out of the resource file, or runs its Excel export, with a hidden MS Project.
    // Rules: never save, never go around the user's macro settings, never use an MS Project the user has open, never leave one running.
    internal static class ProjectReader
    {
        internal const string OpenMessage = "MS Project is open.";
        private const string ExportMacro = "ExportResourceLeavesToExcel_Silent";
        private const int TimeLimitSeconds = 60;

        // The hidden MS Project this app started. It needs a few seconds to end after its work is done.
        private static volatile int hidden;

        // Only an MS Project the user has open counts, not our own one that is still closing.
        public static bool ProjectIsOpen()
        {
            int[] running = RunningIds("WINPROJ");
            if (!running.Contains(hidden)) hidden = 0; // Ended. Windows can give its number to another program.
            return running.Any(id => id != hidden);
        }

        private static void WaitForHidden()
        {
            for (int i = 0; i < 75 && hidden != 0 && RunningIds("WINPROJ").Contains(hidden); i++) Thread.Sleep(200);
        }

        private static int[] RunningIds(string program)
        {
            using (Process me = Process.GetCurrentProcess())
            {
                Process[] all = Process.GetProcessesByName(program);
                int[] ids = all.Where(p => p.SessionId == me.SessionId).Select(p => p.Id).ToArray();
                foreach (Process p in all) p.Dispose();
                return ids;
            }
        }

        public static LeaveList Read(string file)
        {
            var list = new LeaveList { SourceFile = file, SourceSavedUtc = File.GetLastWriteTimeUtc(file), ReadAt = DateTime.Now };
            RunWithLimit(delegate(Action<int> started) { ReadCopy(file, list, started); });
            return list;
        }

        // Runs the export macro saved in the resource file, so the report is the same one
        // that Export to Excel gives inside MS Project. This opens the file itself, read-only: MS Project
        // allows its macros where the user trusts them, and would rightly stop and ask about a copy.
        public static void Export(string file)
        {
            RunWithLimit(delegate(Action<int> started) { RunHidden(file, true, RunExport, started); });
        }

        private static void RunExport(object app)
        {
            int[] before = RunningIds("EXCEL");
            Call(app, "Macro", ExportMacro);
            // The macro shows its own message when it fails, so look for the Excel it should have opened.
            int excel = RunningIds("EXCEL").Except(before).FirstOrDefault();
            if (excel == 0) throw new InvalidOperationException("The export macro did not open Excel.");
            using (Process p = Process.GetProcessById(excel)) SetForegroundWindow(p.MainWindowHandle);
        }

        [DllImport("user32.dll")]
        private static extern bool SetForegroundWindow(IntPtr window);

        private static void RunWithLimit(Action<Action<int>> work)
        {
            Exception error = null;
            int hiddenId = 0;
            var thread = new Thread(delegate()
            {
                try { work(delegate(int id) { hiddenId = id; }); }
                catch (Exception e) { error = e; } // Passed on below, on the caller's thread.
            });
            thread.SetApartmentState(ApartmentState.STA); // Office expects this kind of thread.
            thread.IsBackground = true;
            thread.Start();
            if (!thread.Join(TimeSpan.FromSeconds(TimeLimitSeconds)))
            {
                bool stopped = StopHidden(hiddenId);
                if (!stopped) hidden = 0; // It is showing a question, so it is now the user's.
                thread.Join(TimeSpan.FromSeconds(5)); // Time to delete the temporary copy.
                throw new TimeoutException(stopped ? "MS Project did not answer within " + TimeLimitSeconds + " seconds."
                    : "MS Project is waiting for an answer. Look for its window.");
            }
            if (error != null) throw new InvalidOperationException(error.Message, error);
        }

        // Stops the MS Project this app started, and only while it still has no window.
        // Returns false when it is showing one, because then the question is for the user.
        private static bool StopHidden(int id)
        {
            if (id == 0) return true;
            try
            {
                using (Process p = Process.GetProcessById(id))
                {
                    if (p.ProcessName != "WINPROJ") return true;
                    if (p.MainWindowHandle != IntPtr.Zero) return false;
                    p.Kill();
                }
            }
            catch (ArgumentException) { }          // Already closed.
            catch (InvalidOperationException) { }  // Closed while looking.
            return true;
        }

        private static void ReadCopy(string file, LeaveList list, Action<int> started)
        {
            string copy = Path.Combine(Path.GetTempPath(), "leave-read-" + Guid.NewGuid().ToString("N") + ".mpp");
            try
            {
                File.Copy(file, copy);
                File.SetAttributes(copy, FileAttributes.Normal);
                RunHidden(copy, false, delegate(object app) { ReadLeaves(app, Get(app, "ActiveProject"), list); }, started);
            }
            finally { if (File.Exists(copy)) File.Delete(copy); }
        }

        private static void RunHidden(string file, bool macros, Action<object> work, Action<int> started)
        {
            Type type = Type.GetTypeFromProgID("MSProject.Application");
            if (type == null) throw new InvalidOperationException("MS Project is not installed on this PC.");

            WaitForHidden();
            int[] before = RunningIds("WINPROJ");
            if (before.Length > 0) throw new InvalidOperationException(OpenMessage);
            object app = Activator.CreateInstance(type);
            bool ours = false;
            try
            {
                // Windows may hand back an MS Project the user opened a moment ago. Leave that one alone.
                if ((bool)Get(app, "Visible") || Count(Get(app, "Projects")) > 0) throw new InvalidOperationException(OpenMessage);
                ours = true;
                hidden = RunningIds("WINPROJ").Except(before).FirstOrDefault();
                started(hidden);

                Set(app, "DisplayAlerts", false);
                Set(app, "AutomationSecurity", macros ? 2 : 3); // 2 = follow the user's macro settings, 3 = macros off
                object none = Type.Missing;
                // Read-only. The 7th value stops Project_Open, or the file's own leave window would open and wait.
                // The last 1 = open the resource pool read-only without asking.
                if (!(bool)Call(app, "FileOpenEx", file, true, none, none, none, none, true, none, none, none, none, 1))
                    throw new InvalidOperationException("MS Project could not open the resource file.");
                work(app);
            }
            finally
            {
                if (ours) CloseHidden(app, Path.GetFileName(file));
                Marshal.FinalReleaseComObject(app);
                app = null;
                GC.Collect(); // Lets go of the resources and calendars, so MS Project can end.
                GC.WaitForPendingFinalizers();
            }
        }

        private static void CloseHidden(object app, string fileName)
        {
            // Normally only our file is open. If the user opened a file during the read, it may have
            // landed in this MS Project: then close ours, show the program and leave it to the user.
            object projects = Get(app, "Projects");
            if (Count(projects) <= 1)
            {
                Call(app, "Quit", 0); // 0 = do not save
                return;
            }
            for (int i = 1; i <= Count(projects); i++)
            {
                object project = Get(projects, "Item", i);
                if (!string.Equals((string)Get(project, "Name"), fileName, StringComparison.OrdinalIgnoreCase)) continue;
                Call(project, "Activate");
                Call(app, "FileCloseEx", 0);
                break;
            }
            hidden = 0; // It is the user's from here on.
            Set(app, "AutomationSecurity", 2); // Back to the user's own macro settings.
            Set(app, "DisplayAlerts", true);
            Set(app, "Visible", true);
            Set(app, "UserControl", true);
        }

        private static void ReadLeaves(object app, object project, LeaveList list)
        {
            DateTime today = DateTime.Today;
            object resources = Get(project, "Resources");
            for (int r = 1; r <= Count(resources); r++)
            {
                object resource = Get(resources, "Item", r);
                if (resource == null || Convert.ToInt32(Get(resource, "Type")) != 0) continue; // 0 = work, blank rows are null
                list.Engineers++;
                string engineer = (string)Get(resource, "Name");
                object own = Get(resource, "Calendar");
                // The base calendar holds weekends and public holidays, but not this person's leave.
                object calendar = Get(own, "BaseCalendar");
                object exceptions = Get(own, "Exceptions");
                for (int i = 1; i <= Count(exceptions); i++)
                {
                    object exception = Get(exceptions, "Item", i);
                    var leave = new Leave
                    {
                        Engineer = engineer,
                        Name = (string)Get(exception, "Name"),
                        Start = ((DateTime)Get(exception, "Start")).Date,
                        Finish = ((DateTime)Get(exception, "Finish")).Date
                    };
                    if (leave.Finish >= today) leave.BackOn = NextWorkingDay(app, calendar, leave.Finish);
                    list.Leaves.Add(leave);
                }
            }

            object projectCalendar = Get(project, "Calendar");
            for (int i = 0; i < LeaveList.CalendarDays; i++)
                if (!IsWorkingDay(app, projectCalendar, today.AddDays(i))) list.DaysOff.Add(today.AddDays(i));
        }

        private static bool IsWorkingDay(object app, object calendar, DateTime day)
        {
            return Convert.ToDouble(Call(app, "DateDifference", day, day.AddDays(1), calendar)) > 0;
        }

        // Same rule as NextWorkingDay in the MS Project macro: looks up to 60 days ahead.
        private static DateTime? NextWorkingDay(object app, object calendar, DateTime after)
        {
            for (int i = 1; i <= 60; i++)
            {
                DateTime day = after.AddDays(i);
                if (IsWorkingDay(app, calendar, day)) return day;
            }
            return null;
        }

        // MS Project is called by name. C#'s "dynamic" cannot be used: it asks for type information
        // that MS Project does not give ("not implemented").
        private static object Get(object target, string name, params object[] args)
        {
            return Invoke(target, name, BindingFlags.GetProperty, args);
        }

        private static object Call(object target, string name, params object[] args)
        {
            return Invoke(target, name, BindingFlags.InvokeMethod, args);
        }

        private static void Set(object target, string name, object value) { Invoke(target, name, BindingFlags.SetProperty, value); }

        private static int Count(object collection) { return Convert.ToInt32(Get(collection, "Count")); }

        private static object Invoke(object target, string name, BindingFlags kind, params object[] args)
        {
            try { return target.GetType().InvokeMember(name, kind, null, target, args, CultureInfo.InvariantCulture); }
            catch (TargetInvocationException error)
            {
                throw new InvalidOperationException("MS Project: " + name + " failed. " + error.GetBaseException().Message, error);
            }
        }
    }
}
