using System;
using System.Management;
using System.Threading;

namespace WiFiTray
{
    internal enum WifiState { Unknown, On, Off }

    internal interface IWifi
    {
        WifiState GetState();
        void SetEnabled(bool enable);
    }

    // Same Windows class that Enable-NetAdapter / Disable-NetAdapter use.
    internal sealed class WmiWifi : IWifi
    {
        private const string Namespace = @"\\.\root\StandardCimv2";
        private const uint Native80211 = 9;
        private const uint AdminDown = 2;

        public WifiState GetState()
        {
            using (ManagementObject adapter = FindAdapter())
            {
                return ReadState(adapter);
            }
        }

        public void SetEnabled(bool enable)
        {
            string method = enable ? "Enable" : "Disable";
            using (ManagementObject adapter = FindAdapter())
            using (ManagementBaseObject result = adapter.InvokeMethod(method, null, null))
            {
                uint code = Convert.ToUInt32(result["ReturnValue"]);
                if (code != 0)
                {
                    throw new InvalidOperationException(
                        method + " failed for " + adapter["Name"] + " (Windows code " + code + ").");
                }
            }

            // Do not trust the return code alone: wait until Windows reports the new state.
            WifiState wanted = enable ? WifiState.On : WifiState.Off;
            for (int i = 0; i < 20; i++)
            {
                if (GetState() == wanted) return;
                Thread.Sleep(500);
            }
            throw new InvalidOperationException(
                "Windows accepted the request, but Wi-Fi is still not " + (enable ? "on." : "off."));
        }

        private static WifiState ReadState(ManagementObject adapter)
        {
            object status = adapter["InterfaceAdminStatus"];
            if (status == null) return WifiState.Unknown;
            return Convert.ToUInt32(status) == AdminDown ? WifiState.Off : WifiState.On;
        }

        // Same matching rule as Start-WifiKillTimer (sw) in the PowerShell profile.
        private static ManagementObject FindAdapter()
        {
            using (var searcher = new ManagementObjectSearcher(
                Namespace, "SELECT * FROM MSFT_NetAdapter WHERE Hidden = FALSE"))
            using (ManagementObjectCollection adapters = searcher.Get())
            {
                foreach (ManagementObject adapter in adapters)
                {
                    if (IsWifi(adapter["NdisPhysicalMedium"], adapter["Name"] as string)) return adapter;
                    adapter.Dispose();
                }
            }
            throw new InvalidOperationException("No Wi-Fi adapter found.");
        }

        internal static bool IsWifi(object medium, string name)
        {
            if (medium != null && Convert.ToUInt32(medium) == Native80211) return true;
            if (name == null) return false;
            return Contains(name, "Wi-Fi") || Contains(name, "WiFi") || Contains(name, "Wireless");
        }

        private static bool Contains(string text, string part)
        {
            return text.IndexOf(part, StringComparison.OrdinalIgnoreCase) >= 0;
        }
    }

    // Used by --simulate and by the tests. Never touches the real adapter.
    internal sealed class SimulatedWifi : IWifi
    {
        private volatile bool on = true;

        public WifiState GetState() { return on ? WifiState.On : WifiState.Off; }

        public void SetEnabled(bool enable)
        {
            Thread.Sleep(300);
            on = enable;
        }
    }

    // Tracks an end time, like sw does, so slow timer ticks never make it drift.
    internal sealed class Countdown
    {
        private DateTime? endUtc;

        public bool Running { get { return endUtc.HasValue; } }

        public void Start(TimeSpan duration, DateTime nowUtc) { endUtc = nowUtc + duration; }

        public void Cancel() { endUtc = null; }

        public int SecondsLeft(DateTime nowUtc)
        {
            if (!endUtc.HasValue) return 0;
            return (int)Math.Max(0, Math.Ceiling((endUtc.Value - nowUtc).TotalSeconds));
        }

        // Returns how late we noticed the end, or null if the countdown is not finished.
        // Finishing also stops the countdown, so it can only fire once.
        public TimeSpan? TryFinish(DateTime nowUtc)
        {
            if (!endUtc.HasValue || nowUtc < endUtc.Value) return null;
            TimeSpan late = nowUtc - endUtc.Value;
            endUtc = null;
            return late;
        }

        // 'late' is normally under a second. It is large only when the PC slept through zero.
        internal static bool ShouldDisableWhenLate(TimeSpan late)
        {
            // Matches sw: always turn Wi-Fi off, however late it is. Return false for a large
            // 'late' to leave Wi-Fi on instead; the app then shows a notification.
            return true;
        }

        public static string Format(int seconds)
        {
            return string.Format("{0:00}:{1:00}", seconds / 60, seconds % 60);
        }
    }
}
