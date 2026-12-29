# WiFi Tray

A small Windows tray app that turns Wi-Fi off when a countdown ends, and back on with one click.

## The problem

My kid watches videos on my laptop, and I am not always in the room when time is up. I wanted the internet to stop
at a set time while the laptop itself stayed on.

I had four PowerShell commands for this: three that turned Wi-Fi off after a delay (`swi`, `sw60`, `sw <minutes>`)
and one that turned it back on (`ew`). Each needed PowerShell running as administrator, and the timer lived in that
window: close it, and the countdown was gone.

## Use

- **Hover** over the tray icon for quick choices: 5, 10, 15, 30 or 45 minutes, **Now**, and **Enable Wi-Fi**.
  One click starts the timer. While it runs, the same menu shows the time left, with **Cancel timer**.
- **Click** the icon to set any time up to 59:59. Click a number on the clock face, and use - and + to change it by 1.
  Click the seconds in the middle to set those instead; the red part is the one you are setting.
  Scrolling and the arrow keys work too. The dial locks while the timer runs.
- **Enable Wi-Fi** cancels this app's countdown, then turns Wi-Fi on.
  It cannot cancel a countdown running in a PowerShell window.
- **Right-click** for Open, Enable Wi-Fi and Exit. Exiting drops the countdown and leaves Wi-Fi as it is.

Icon colours: navy = no timer, red = counting down, grey = Wi-Fi is off.

If the PC sleeps through zero, Wi-Fi turns off as soon as it wakes.

Windows 11 may put new icons behind the `^` arrow. Drag the icon onto the taskbar to keep it visible.

## Change the preset times and colours

Edit `C:\Program Files\WiFiTray\settings.ini`. Open Notepad with **Run as administrator** first, because Windows
protects that folder. The change shows the next time you sign in, or straight away if you run `install.ps1` again.
Updates keep your settings. If a line has a mistake, the app uses the built-in value and tells you which line to check.

## Build and install

Needs 64-bit Windows with .NET Framework 4.8, which Windows 11 includes. There is nothing else to download:
the build uses the C# compiler that comes with Windows. Run these from this folder, one at a time.

```powershell
powershell -ExecutionPolicy Bypass -File .\build.ps1
```
```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

- `build.ps1` also runs 69 checks. They never change the real Wi-Fi, but one reads it, so Wi-Fi must be on.
- `install.ps1` asks for administrator approval once. After that, the app starts at every sign-in without a prompt.
- To remove the app: `powershell -ExecutionPolicy Bypass -File .\install.ps1 -Uninstall`

## Files

| File | What it is |
|---|---|
| `src/Core.cs` | Finds and switches the Wi-Fi adapter; the countdown |
| `src/Dial.cs` | The clock face |
| `src/Windows.cs` | The click window, the hover menu and their buttons |
| `src/App.cs` | The tray icon, hovering and start-up |
| `src/Settings.cs`, `settings.ini` | Colours and preset times |
| `tests/Tests.cs` | The checks, run against a simulated adapter |
| `build.ps1`, `install.ps1` | Build and test; install, update or uninstall |

## Rules to keep

- Keep the installed EXE in `C:\Program Files\WiFiTray`. The sign-in task runs it as administrator,
  so a copy in a normal folder would let any program replace it and gain administrator rights.
- `EnableWifi()` must cancel the countdown before it turns Wi-Fi on.
- The code must stay C# 5, the newest version the compiler included with Windows supports.

## Manual check after changes

1. Hover over the icon, move into the menu, and confirm it stays open. Move away and confirm it closes.
2. Click the icon, set 10 seconds, start, and confirm Wi-Fi turns off at zero.
3. Choose **Enable Wi-Fi** and confirm it reconnects.
4. Sign out and in, and confirm the icon returns without a prompt.

## Changelog

- **1.1.0 (29-Dec-2026):** Hover menu with preset times. The dial is now a clock face you click instead of drag, in a
  window 75% smaller. Navy and red theme. Presets and colours can be changed in `settings.ini`.
- **1.0.1 (29-Dec-2026):** Both rings stop at 0 and 59. Before, dragging minutes back past 0 jumped to 59.
- **1.0.0 (28-Dec-2026):** First version.
