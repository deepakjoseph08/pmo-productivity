# WiFi Tray

A small Windows tray app that turns Wi-Fi off when a countdown ends, and back on with one click.
It also shows who is on leave, read from an MS Project resource file.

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
- **Right-click** for Open, Enable Wi-Fi, Who is on leave and Exit. Exiting drops the countdown and leaves Wi-Fi as it is.

Icon colours: navy = no timer, red = counting down, grey = Wi-Fi is off.

If the PC sleeps through zero, Wi-Fi turns off as soon as it wakes.

Windows 11 may put new icons behind the `^` arrow. Drag the icon onto the taskbar to keep it visible.

## Who is on leave

Hover over the icon and choose **Who is on leave**. The first time, choose your MS Project resource file.
The app remembers it, and **Change file** picks another one.

- The window shows who is out today, their dates and when they are back, then the leave coming up on a timeline.
  Red means today. Faint lines mark where each day starts and ends. A bar with a flat end goes on outside the window.
- Switch between **2 weeks** and the longer view, which is named after its last day, for example **To 31 Jan**.
- **People out each day** counts everyone on leave on each working day.
- Weekends and public holidays are shaded. They come from the project's calendar in the file. Someone on a different
  base calendar still gets their own return date, but their holidays are not shaded.
- Keyboard: Tab reaches the list, the arrow keys move between people, F5 refreshes and Esc closes.
- Left open, the window moves to the new day at midnight.
- It opens at once with the last list. If the file was saved since then, a hidden MS Project reads it again,
  which takes a few seconds. It reads a temporary copy, so your file is never changed.
- **Export to Excel** builds the same report as the button inside MS Project, by running the
  `ExportResourceLeavesToExcel_Silent` macro saved in your resource file. The file is opened read-only.
  Its folder must be a Trusted Location in MS Project, or MS Project asks before it runs the macro.
- While MS Project is open, it shows the last list, and **Refresh** and **Export to Excel** are switched off.
  They come back when you close MS Project, and a changed file is then read by itself.
- Return dates come from the base calendar in the file. A public holiday missing there gives a wrong date.

It needs the MS Project desktop app. The list and the file's location stay on your PC, in `%LOCALAPPDATA%\WiFiTray`.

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

- `build.ps1` also runs 115 checks. They never change the real Wi-Fi, but one reads it, so Wi-Fi must be on.
- `install.ps1` asks for administrator approval once. After that, the app starts at every sign-in without a prompt.
- To remove the app: `powershell -ExecutionPolicy Bypass -File .\install.ps1 -Uninstall`.
  Your saved leave list stays in `%LOCALAPPDATA%\WiFiTray`; delete that folder too if you no longer want it.

## Files

| File | What it is |
|---|---|
| `src/Core.cs` | Finds and switches the Wi-Fi adapter; the countdown |
| `src/Dial.cs` | The clock face |
| `src/Windows.cs` | The click window, the hover menu and their buttons |
| `src/App.cs` | The tray icon, hovering and start-up |
| `src/Leaves.cs` | The leave list: who is out, what is coming up, saving and loading |
| `src/ProjectReader.cs` | Reads the resource file, and runs its Excel export, with a hidden MS Project |
| `src/LeaveWindow.cs` | The leave window, built as its own program, `LeaveWindow.exe` |
| `src/Settings.cs`, `settings.ini` | Colours and preset times |
| `tests/Tests.cs` | The checks, run against a simulated adapter |
| `build.ps1`, `install.ps1` | Build and test; install, update or uninstall |

## Rules to keep

- Keep the installed EXE in `C:\Program Files\WiFiTray`. The sign-in task runs it as administrator,
  so a copy in a normal folder would let any program replace it and gain administrator rights.
- `EnableWifi()` must cancel the countdown before it turns Wi-Fi on.
- `LeaveWindow.exe` runs with normal rights, through its own task. Never start MS Project from the tray app,
  because it would then run as administrator.
- `ProjectReader.cs` must never save the resource file, use an MS Project the user has open, or leave one running.
  Reading uses a copy with macros off. The export uses the original, read-only, under the user's own macro settings:
  a copy sits outside the Trusted Location, so MS Project would stop and ask. Never turn that question off in code.
  It calls MS Project by name, because C#'s `dynamic` fails with it.
- The code must stay C# 5, the newest version the compiler included with Windows supports.

## Manual check after changes

1. Hover over the icon, move into the menu, and confirm it stays open. Move away and confirm it closes.
2. Click the icon, set 10 seconds, start, and confirm Wi-Fi turns off at zero.
3. Choose **Enable Wi-Fi** and confirm it reconnects.
4. Sign out and in, and confirm the icon returns without a prompt.
5. With MS Project closed, choose **Who is on leave**, press **Refresh**, and compare the list with the window in MS Project.
6. Open MS Project, and confirm **Refresh** and **Export to Excel** switch off within a few seconds and your work is left
   alone. Close it, and confirm they come back.
7. With MS Project closed, choose **Export to Excel** and compare the number of leaves with the window.

## Changelog

- **1.4.0 (30-Dec-2026):** Clearer leave window: dates away in every row, month names, faint day lines, people out each
  day, shaded public holidays and full leave names. Bars show when leave started earlier or goes on later. Keyboard and
  screen reader support. Follows midnight, and MS Project opening and closing, by itself.
- **1.3.0 (29-Dec-2026):** Export to Excel and Change file in the leave window. The file name is shown at the top.
- **1.2.0 (29-Dec-2026):** Who is on leave: a new button in the hover menu opens a timeline of leave read from the
  MS Project resource file.
- **1.1.0 (29-Dec-2026):** Hover menu with preset times. The dial is now a clock face you click instead of drag, in a
  window 75% smaller. Navy and red theme. Presets and colours can be changed in `settings.ini`.
- **1.0.1 (29-Dec-2026):** Both rings stop at 0 and 59. Before, dragging minutes back past 0 jumped to 59.
- **1.0.0 (28-Dec-2026):** First version.
