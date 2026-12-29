# Office VBA Utilities (Excel & MS Project)

A collection of lightweight, practical VBA macros designed to eliminate repetitive formatting and reporting tasks across **Microsoft Excel** and **Microsoft Project**.

## Repository Contents

| App | Macro / File | Purpose |
| :--- | :--- | :--- |
| **Excel** | [`excel/FormatCustomDate.bas`](excel/FormatCustomDate.bas) | Applies `dd-mmm-yyyy ddd` date formatting to selected cells and enables AutoFilter on the active table. Packaged as a global `.xlam` add-in. |
| **MS Project** | [`ms-project/ExportResourceLeaves.bas`](ms-project/ExportResourceLeaves.bas) | Extracts resource calendar leave exceptions from MS Project into a clean Excel report (with options for all leaves or specific year/month filters). |
| **MS Project** | [`ms-project/Export-Leaves-Excel-Enhancements-Resource-Availability/`](ms-project/Export-Leaves-Excel-Enhancements-Resource-Availability/) | Enhanced leave export: working days lost per leave (respects the base calendar's weekends and public holidays) and a live **From / To month** resource-availability view in Excel 365. |
| **Windows** | [`windows/wifi-tray/`](windows/wifi-tray/) | A tray app that turns Wi-Fi off when a countdown ends: hover for preset times and the time left, or click to set your own on a dial. It also shows who is on leave, read from an MS Project resource file. |
| **Claude skills** | [`skills/prj-ctrl/`](skills/prj-ctrl/) | The prj-ctrl series: six Claude skills for running a PMO project (meeting minutes, register notes, weekly risk review, pending list, risk summary, new-project setup). Real names swapped out. |
| **Python** | [`tools/skill-publisher/`](tools/skill-publisher/) | Copies Claude skills into this repo with every sensitive name swapped out, and blocks the write and the commit if anything is left. |
| **Playbook** | [`playbooks/agent-working-agreement/`](playbooks/agent-working-agreement/) | The 29 rules I give Claude (preferences, approvals, live-file checks, script placement) so agent hours go into work instead of re-explaining. |

---

## 1. Excel: Global Custom Date Format & AutoFilter (`.xlam` Add-in)

### The Problem
* **Custom formats aren't global:** Excel stores custom number formats per workbook, forcing you to re-type `dd-mmm-yyyy ddd` on every fresh export or shared sheet.
* **Restricted `PERSONAL.XLSB`:** In corporate or OneDrive-synced environments, Excel's startup folder (`XLSTART`) frequently blocks or locks `PERSONAL.XLSB`.
* **Extra clicks for filtering:** Formatting date columns and turning on table filters usually requires multiple manual steps.

### The Solution
Store the macro inside a standalone **Excel Add-in (`.xlam`)** and pin it to the **Quick Access Toolbar (QAT)** so it stays available across every new and existing workbook.

### VBA Code (`excel/FormatCustomDate.bas`)
```vba
Sub FormatCustomDate()
    On Error Resume Next

    ' 1. Apply custom date format (e.g., 30-Nov-2026 Mon) to selected cells
    Selection.NumberFormat = "dd-mmm-yyyy ddd"

    ' 2. Enable AutoFilter on the contiguous data table if not already active
    If Not ActiveSheet.AutoFilterMode Then
        Selection.CurrentRegion.AutoFilter
    End If
End Sub
```

### Setup Instructions
1. **Create the `.xlam` Add-in:**
   * Open a blank workbook in Excel and press **`Alt + F11`**.
   * Go to **Insert > Module**, paste the code above, and close the VBA Editor.
   * Press **`F12`** (Save As), choose **Excel Add-in (`*.xlam`)**, and save it (e.g., `MyUtilities.xlam`).
2. **Activate Globally:**
   * Go to **File > Options > Add-ins** > **Manage: Excel Add-ins** > **Go...**
   * Check your add-in (or click **Browse...** to locate it) and click **OK**.
3. **Pin to Quick Access Toolbar:**
   * Go to **File > Options > Quick Access Toolbar**.
   * Set **Choose commands from** to **Macros** *(note: Excel hides `.xlam` macros from `Alt + F8`, so they must be mapped here)*.
   * Select **`FormatCustomDate`**, click **Add >>**, and click **OK**.

> **Scaling Tip:** To add more global Excel macros later, open **`VBAProject (MyUtilities.xlam)`** in `Alt + F11`, paste new `Sub` routines into your module, save (`Ctrl + S`), and pin them to your Quick Access Toolbar.

---

## 2. MS Project: Export Resource Leaves to Excel

### The Problem
MS Project Desktop has no built-in one-click export to dump non-working leave exceptions from individual **Resource Calendars** into a clean spreadsheet for team confirmation.

### The Solution
A VBA macro that loops through all work resources (`pjResourceTypeWork`), reads their `Calendar.Exceptions`, and exports **Resource Name**, **Leave Name**, **Start Date**, and **Finish Date** directly into a formatted Excel sheet—with a prompt to export **all leaves** or filter by **a specific year and one or more months**.

### VBA Code (`ms-project/ExportResourceLeaves.bas`)
```vba
Sub ExportResourceLeavesToExcel()
    Dim xlApp As Object, xlBook As Object, xlSheet As Object
    Dim r As Resource, ex As Exception
    Dim rowNum As Long
    Dim choice As String, yrInput As String, moInput As String
    Dim targetYear As Integer
    Dim targetMonths() As String
    Dim includeLeave As Boolean
    Dim i As Integer, m As Integer
    Dim mStart As Date, mEnd As Date

    choice = InputBox("Enter 1 to export ALL leaves." & vbCrLf & _
                      "Enter 2 to filter by a specific Year and Month(s).", _
                      "Select Export Option", "1")
    If choice = "" Then Exit Sub
    If choice <> "1" And choice <> "2" Then
        MsgBox "Invalid choice. Please enter 1 or 2.", vbExclamation
        Exit Sub
    End If

    If choice = "2" Then
        yrInput = InputBox("Enter the 4-digit Year (e.g., 2026):", "Select Year", Year(Date))
        If yrInput = "" Or Not IsNumeric(yrInput) Then Exit Sub
        targetYear = CInt(yrInput)

        moInput = InputBox("Enter Month number(s) separated by commas (e.g., 11,12):", _
                           "Select Month(s)", Month(Date))
        If moInput = "" Then Exit Sub
        targetMonths = Split(moInput, ",")
    End If

    Set xlApp = CreateObject("Excel.Application")
    xlApp.Visible = True
    Set xlBook = xlApp.Workbooks.Add
    Set xlSheet = xlBook.Sheets(1)

    xlSheet.Cells(1, 1).Value = "Resource Name"
    xlSheet.Cells(1, 2).Value = "Leave / Exception Name"
    xlSheet.Cells(1, 3).Value = "Start Date"
    xlSheet.Cells(1, 4).Value = "Finish Date"
    xlSheet.Range("A1:D1").Font.Bold = True
    rowNum = 2

    For Each r In ActiveProject.Resources
        If Not r Is Nothing Then
            If r.Type = pjResourceTypeWork Then
                For Each ex In r.Calendar.Exceptions
                    includeLeave = False
                    If choice = "1" Then
                        includeLeave = True
                    Else
                        For i = LBound(targetMonths) To UBound(targetMonths)
                            If IsNumeric(Trim(targetMonths(i))) Then
                                m = CInt(Trim(targetMonths(i)))
                                If m >= 1 And m <= 12 Then
                                    mStart = DateSerial(targetYear, m, 1)
                                    mEnd = DateSerial(targetYear, m + 1, 0)
                                    If Int(ex.Start) <= mEnd And Int(ex.Finish) >= mStart Then
                                        includeLeave = True
                                        Exit For
                                    End If
                                End If
                            End If
                        Next i
                    End If

                    If includeLeave Then
                        xlSheet.Cells(rowNum, 1).Value = r.Name
                        xlSheet.Cells(rowNum, 2).Value = ex.Name
                        xlSheet.Cells(rowNum, 3).Value = Int(ex.Start)
                        xlSheet.Cells(rowNum, 4).Value = Int(ex.Finish)
                        rowNum = rowNum + 1
                    End If
                Next ex
            End If
        End If
    Next r

    xlSheet.Columns("C:D").NumberFormat = "dd-mmm-yyyy ddd"
    xlSheet.Columns("A:D").AutoFit
    MsgBox "Export complete! " & (rowNum - 2) & " leave entries exported.", vbInformation
End Sub
```

### Setup Instructions
1. Open your schedule in **MS Project Desktop** and press **`Alt + F11`**.
2. Click **Insert > Module** and paste the code above.
3. Press **`F5`** (or run via **View > Macros**) to generate the Excel report.

---

## 3. MS Project: Export Leaves with Excel Enhancements & Resource Availability

Folder: [`ms-project/Export-Leaves-Excel-Enhancements-Resource-Availability/`](ms-project/Export-Leaves-Excel-Enhancements-Resource-Availability/)

An enhanced version of the export above. One run in MS Project builds a workbook you can keep re-using:

| Sheet | What it shows |
| :--- | :--- |
| **Leaves** | Every leave with `dd-mmm-yyyy ddd` dates, AutoFilter, and **Working Days Lost** (weekends and public holidays from the resource's *base calendar* are excluded). |
| **Monthly View** | Pick a **From** month (B1) and **To** month (B2) from dropdowns. A single live formula lists every engineer on leave in that period, grouped by engineer, with working days in the period. No need to rerun the macro. |
| *Lists*, *LeaveDays* | Hidden helper sheets that feed the dropdowns and the day counts. Don't delete them. |

**Files**
* [`ExportResourceLeavesToExcel.bas`](ms-project/Export-Leaves-Excel-Enhancements-Resource-Availability/ExportResourceLeavesToExcel.bas): the macro.
* [`leave-export-explained.html`](ms-project/Export-Leaves-Excel-Enhancements-Resource-Availability/leave-export-explained.html): a visual walk-through of how the code works, with an interactive From/To explorer. **[Open it in your browser](https://deepakjoseph08.github.io/pmo-productivity/ms-project/Export-Leaves-Excel-Enhancements-Resource-Availability/leave-export-explained.html)** (uses example names only).

**Requirements:** MS Project Desktop, and **Excel for Microsoft 365** (the Monthly View uses `LET`, `FILTER`, `REDUCE`, `LAMBDA`, `VSTACK`, `HSTACK`).

**Setup:** in MS Project press **`Alt + F11`**, then either **File > Import File...** and pick the `.bas`, or **Insert > Module** and paste the code *without* the first `Attribute VB_Name` line. Put it in **ProjectGlobal (Global.MPT)** to use it in every plan.

**Known limitations:** recurring exceptions are treated as every day between Start and Finish; a partial working day counts as one day; engineers with a non-standard personal work week are measured against the base calendar.

## 4. Claude skills: the prj-ctrl series

Folder: [`skills/prj-ctrl/`](skills/prj-ctrl/)

Six Claude skills that keep a delivery project's minutes, register and shared open-points list honest: every line must trace back to a word-for-word quote, a file read in the same run, or the PM's own words, and nothing is written until the PM clears it. See the [series README](skills/prj-ctrl/README.md) for the order they run in. They rely on a local folder of rules and scripts that is not published, so treat them as a reference design.

## 5. Python: Skill Publisher

Folder: [`tools/skill-publisher/`](tools/skill-publisher/)

Copies a Claude skill into this repo with real company, partner, product and people names swapped for neutral ones, then scans the result again and **refuses to write** if any sensitive term, email, user folder, link or ticket key is left. A pre-commit hook runs the same check on every commit. The list of sensitive words stays outside the repo. Setup and daily use are in its [README](tools/skill-publisher/README.md).

## 6. Windows: WiFi Tray

Folder: [`windows/wifi-tray/`](windows/wifi-tray/)

A small tray app that turns Wi-Fi off when a countdown ends. Hover over the icon to pick a preset time or see the time left, click it to set your own time on a dial, and choose **Enable Wi-Fi** to cancel the countdown and reconnect. **Who is on leave** opens a timeline of leave from your MS Project resource file. It starts at sign-in and builds with the C# compiler that comes with Windows. Setup is in its [README](windows/wifi-tray/README.md).

## Licence

Open source under the [MIT License](LICENSE). You are free to use, copy and adapt these macros. They come with no warranty.
