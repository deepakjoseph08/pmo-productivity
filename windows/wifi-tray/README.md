# WiFi Tray

A small Windows tray app that turns Wi-Fi off when a countdown ends, and back on with one click.

## The problem

My kid watches videos on my laptop, and I am not always in the room when time is up. I wanted the internet to stop
at a set time while the laptop itself stayed on.

I had four PowerShell commands for this: three that turned Wi-Fi off after a delay (`swi`, `sw60`, `sw <minutes>`)
and one that turned it back on (`ew`). Each needed PowerShell running as administrator, and the timer lived in that
window: close it, and the countdown was gone.

## Use

- **Hover** over the tray icon to see the time left.
- **Click** it to open the panel. Drag the outer ring for minutes and the inner ring for seconds
  (or scroll over a ring, or use the arrow keys), then choose **Start timer**. The maximum is 59:59.
  Both rings turn either way and stop at 0 and 59. They lock while the timer runs.
- **Enable Wi-Fi** cancels this app's countdown, then turns Wi-Fi on.
  It cannot cancel a countdown running in a PowerShell window.
- **Right-click** for Open, Enable Wi-Fi and Exit. Exiting drops the countdown and leaves Wi-Fi as it is.

Icon colours: green = no timer, amber = counting down, grey = Wi-Fi is off.

If the PC sleeps through zero, Wi-Fi turns off as soon as it wakes.

Windows 11 may put new icons behind the `^` arrow. Drag the icon onto the taskbar to keep it visible.

## Build and install

Needs 64-bit Windows with .NET Framework 4.8, which Windows 11 includes. There is nothing else to download:
the build uses the C# compiler that comes with Windows. Run these from this folder, one at a time.

```powershell
powershell -ExecutionPolicy Bypass -File .\build.ps1
```
```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

- `build.ps1` also runs 45 checks. They never change the real Wi-Fi, but one reads it, so Wi-Fi must be on.
- `install.ps1` asks for administrator approval once. After that, the app starts at every sign-in without a prompt.
- To remove the app: `powershell -ExecutionPolicy Bypass -File .\install.ps1 -Uninstall`

## Files

| File | What it is |
|---|---|
| `src/Core.cs` | Finds and switches the Wi-Fi adapter; the countdown |
| `src/Dial.cs` | The two-ring dial, and all colours in one list (`Theme`) |
| `src/App.cs` | The panel, the tray icon and start-up |
| `tests/Tests.cs` | The checks, run against a simulated adapter |
| `build.ps1`, `install.ps1` | Build and test; install, update or uninstall |

## Rules to keep

- Keep the installed EXE in `C:\Program Files\WiFiTray`. The sign-in task runs it as administrator,
  so a copy in a normal folder would let any program replace it and gain administrator rights.
- `EnableWifi()` must cancel the countdown before it turns Wi-Fi on.
- The code must stay C# 5, the newest version the compiler included with Windows supports.

## Manual check after changes

1. Set 10 seconds, start, and confirm Wi-Fi turns off at zero.
2. Choose **Enable Wi-Fi** and confirm it reconnects.
3. Sign out and in, and confirm the icon returns without a prompt.

## Changelog

- **1.0.1 (29-Dec-2026):** Both rings stop at 0 and 59. Before, dragging minutes back past 0 jumped to 59.
- **1.0.0 (28-Dec-2026):** First version.
