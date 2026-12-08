Attribute VB_Name = "ResourceLeavesExport"
Option Explicit

'==========================================================================================
' AGENT / DEVELOPER HANDOFF - READ BEFORE CHANGING ANYTHING IN THIS MODULE
' Written: 03-Dec-2026. Runs inside MS Project, outputs to Excel.
'==========================================================================================
'
' PURPOSE
'   Export every leave (calendar exception) of every WORK resource in the active MS Project
'   plan to a new Excel workbook, so a PMO can see who is on leave, when, and how many
'   WORKING days each leave costs. Public holidays live only in MS Project's base calendar,
'   so the working-day count MUST come from Project, not from Excel.
'
' WHAT THE USER ASKED FOR (decisions were made with the user - do not "fix" them)
'   1. Date columns formatted "dd-mmm-yyyy ddd" (e.g. 28-Dec-2026 Mon) + AutoFilter on.
'      This replaces a separate FormatCustomDate macro the user used to run by hand.
'   2. A "Monthly View" sheet where the user picks a FROM month (B1) and TO month (B2)
'      from dropdowns and instantly sees engineers on leave in that period.
'      - Month picking is a live Excel dropdown, NOT an InputBox, and NOT one sheet per
'        month. Chosen so the Project macro never needs rerunning to change month.
'      - A leave is included if ANY day of it overlaps the period.
'        A 28-Dec..03-Jan leave appears in both December and January.
'      - Layout: one bold engineer row (name + total days), with that engineer's
'        leave rows underneath (name column blank).
'      - Days column = WORKING days inside the period (weekends + Project holidays excluded).
'        Calendar days were rejected.
'      - Multi-month = consecutive From/To range only. Non-consecutive month picking
'        (checkboxes) and a month-by-month grid were offered and NOT chosen.
'   3. Target Excel = Microsoft 365. This is a confirmed requirement, not an assumption.
'
' WORKBOOK THE MACRO PRODUCES
'   Leaves        visible  1 row per leave: Resource, Leave name, Start, Finish,
'                          Working Days Lost. Filters on.
'   Monthly View  visible  B1 = From month, B2 = To month (dropdowns, yellow cells).
'                          A4 = ONE spill formula that builds the whole grouped table.
'   Lists         hidden   Month list (1st of each month, earliest leave to latest) feeding
'                          the B1/B2 dropdowns.
'   LeaveDays     hidden   1 row per WORKING day lost: col A = row number of the leave on
'                          "Leaves", col D = the date. THIS IS THE JOIN KEY. Do not delete,
'                          sort, or move columns - the A4 formula reads it live via COUNTIFS.
'
' WHY IT IS BUILT THIS WAY (intentional - not mistakes)
'   * Working-day check uses the resource's BASE calendar (r.Calendar.BaseCalendar), NOT
'     the resource calendar. The leave itself makes those days non-working on the resource
'     calendar, so asking it would always return 0. The base calendar holds weekends +
'     public holidays but not personal leave = "would this person have worked that day?".
'     Fallback: ThisProject.Calendar if BaseCalendar is unavailable.
'   * IsBaseWorkingDay uses Application.DateDifference(day, day+1, cal) > 0
'     (= working minutes in that day). Any working time counts as 1 full day.
'   * Days are pre-expanded into the hidden LeaveDays sheet (one row per day) BECAUSE the
'     From/To range is chosen later in Excel. Excel cannot see Project's holiday calendar,
'     so Project must write the day list once; Excel then counts any range from it.
'   * Monthly View is a single dynamic-array formula (LET / FILTER / SORT / UNIQUE /
'     REDUCE / LAMBDA / VSTACK / HSTACK) so it recalculates when B1/B2 change. A VBA loop
'     would need rerunning on every month change - that was explicitly rejected.
'   * The formula is built as a VBA string (f = f & "...") and written with .Formula2,
'     NOT .Formula. .Formula adds an implicit "@" and breaks spilling.
'     Inside the VBA string, "" = one literal " in the Excel formula.
'   * The trailing "))))))))" closes 8 open calls in this exact order:
'     VSTACK, LET(g), LAMBDA, REDUCE, LET(rows), IF(SUM), IF(mEnd), outer LET.
'     If you add/remove a wrapping function, recount and update that comment.
'   * Overlap test: hit = (st<=mEnd)*(fn>=mStart). Multiplying = AND on TRUE/FALSE arrays.
'   * MIN/MAX must NOT be used row-by-row inside the formula - they collapse an array to
'     one value. Use IF(a<b,a,b) style or COUNTIFS with array criteria (as done).
'   * Engineer-row styling is a Conditional Format rule (A filled AND B empty) on
'     A5:E2000, because spilled ranges cannot carry their own formatting.
'   * Week highlights (user's choice, 08-Dec-2026): leave rows that OVERLAP this week
'     (Mon-Sun) are light red, next week light orange; this week wins if both. Also Conditional
'     Format rules on A5:E2000 using TODAY(), added BEFORE the engineer-row rule with
'     StopIfTrue. Legend in D1:E2 is a live TODAY() formula. Overlap (not "date falls
'     in week") was chosen so a long leave spanning the week is not missed.
'     FormatConditions Formula1 is read in the Excel UI language - English assumed.
'   * Progress + summary (user's choice, 08-Dec-2026): ExportResourceLeavesToExcel shows
'     live progress on Project's status bar and a summary MsgBox at the end (engineers,
'     leaves, working days lost, engineers on leave this/next week). The body lives in
'     RunLeaveExport(showSummary). ExportResourceLeavesToExcel_Silent skips the MsgBox
'     and is what the automated tests run - a modal box would hang them. The status bar
'     is reset ("") on every exit path, including Fail.
'   * Before adding ANY conditional format, Monthly View A5 is selected: Excel resolves
'     relative refs in Formula1 against the active cell. Found by the judge review on
'     08-Dec-2026; without it rows can be coloured from the row 4 below them.
'   * Dates are wrapped in INT() / CLng(Int()) everywhere to strip time portions that
'     Project may return on Start/Finish.
'   * Excel is late-bound (CreateObject, As Object) so no Excel reference is needed in
'     the Project VBA editor. Named args (Type:=3, Formula1:=...) work with late binding.
'     Constants are written as numbers with comments (3 = xlValidateList,
'     2 = xlExpression, 0 = xlSheetHidden) because Excel constants are not available.
'   * On Error Resume Next is used ONLY around .Formula2 (to show a friendly message in
'     A4 on non-365 Excel), inside GetBaseCalendar and inside ShowProgress (status-bar
'     text must never stop the export). Everything else goes to Fail:.
'     Do not add blanket On Error Resume Next.
'
' TESTED vs NOT TESTED (as of 03-Dec-2026)
'   TESTED in real Excel 365 (via PowerShell COM, with sample data, holidays 25-Dec, 1-Jan):
'     the A4 formula - single month, Dec->Jan cross-month split, Jan->Mar, empty period,
'     and To-before-From message. All results matched hand-calculated expectations.
'   NOT TESTED by the assistant (no MS Project available): r.Calendar.BaseCalendar,
'     Application.DateDifference, iterating Calendar.Exceptions. An earlier version ran
'     successfully in Project, but the working-day logic was added after that and must
'     be spot-checked against a leave spanning a public holiday.
'   08-Dec-2026: FULL END-TO-END SUITE PASSED 46/46 in real MS Project + Excel 365 on the
'     owner's PC (tests/Run-LeaveExportTests.ps1, macro at commit 65c4be5). This covers
'     BaseCalendar, DateDifference and Exceptions (holidays, weekends, cross-month, leap
'     day, duplicates), the Monthly View formula and the week highlights. The NOT TESTED
'     note above is now closed. Rerun tests/ after ANY change (see tests/TEST-CASES.md).
'
' KNOWN LIMITATIONS (accepted, not bugs - ask the user before "fixing")
'   - Recurring exceptions (e.g. every Friday) are treated as every day Start..Finish.
'   - Partial working days on the base calendar count as 1 full day.
'   - Engineers with a personal non-standard work week are judged by the base calendar.
'   - Excel 2021 perpetual / 2019 lack VSTACK/REDUCE -> A4 shows an error message.
'   - Formatting/conditional format covers rows 5..2000 of Monthly View.
'   - Same leave name appearing in "Leaves" is fine; join is by row number, not name.
'
' RULES FOR THE NEXT AGENT
'   1. Do not change the user's choices listed above without asking the user first.
'   2. Do not replace the spill formula with a VBA loop, an InputBox, or pivot tables.
'   3. Keep LeaveDays.col A = Leaves row number. Anything that reorders Leaves after the
'      day loop breaks the join (e.g. sorting Leaves in VBA). AutoFilter is safe.
'   4. When editing the formula string, test it in Excel 365 before claiming it works.
'      Paste the built string into a cell, or rebuild it via COM, and check each case:
'      one month, cross-month, empty period, To < From.
'   5. When pasting this module into the VBA editor, skip the first line
'      "Attribute VB_Name = ..." (only valid when using File > Import File).
'   6. Store in the shared resource pool file (Resources_File.mpp > ThisProject), NOT in
'      Global.MPT. User's choice, 08-Dec-2026: the export must only ever run on the pool,
'      which holds every engineer's calendar. The code uses ThisProject (the file the code
'      is saved in), never ActiveProject, so it exports the pool even when another plan
'      window is in front.
'==========================================================================================

' Exports work-resource calendar exceptions (leaves) from the active MS Project
' plan into a new Excel workbook:
'   "Leaves"       - every leave; dates formatted dd-mmm-yyyy ddd; filters on;
'                    plus the working days each leave actually costs
'   "Monthly View" - pick a From month (B1) and To month (B2); shows engineers
'                    on leave in that range, one bold row per engineer with
'                    their leave rows under it
'   "Lists"        - hidden; feeds the month dropdowns
'   "LeaveDays"    - hidden; one row per working day lost to a leave
' Working days come from MS Project: a leave day counts only if the resource's
' BASE calendar (weekends + public holidays) says that day is a working day.
' The Monthly View uses a live formula, so it needs Excel 365
' (LET, FILTER, SORT, UNIQUE, REDUCE, LAMBDA, VSTACK, HSTACK).

Private Const DATE_FMT As String = "dd-mmm-yyyy ddd"
Private Const MONTH_FMT As String = "mmm-yyyy"

' Run this one (Alt+F8): live progress on Project's status bar, then a summary box.
Sub ExportResourceLeavesToExcel()
    RunLeaveExport True
End Sub

' Same export with no summary box. Used by tests/Run-LeaveExportTests.ps1, because a
' message box would stop the automated run until someone clicks OK.
Sub ExportResourceLeavesToExcel_Silent()
    RunLeaveExport False
End Sub

Private Sub RunLeaveExport(ByVal showSummary As Boolean)
    Dim xlApp As Object, xlBook As Object
    Dim xlSheet As Object, xlMonth As Object, xlLists As Object, xlDays As Object
    Dim r As Resource, ex As Exception, baseCal As Calendar
    Dim rowNum As Long, lastRow As Long, monthCount As Long
    Dim dayRow As Long, lastDayRow As Long, d As Long, leaveDays As Long
    Dim minDate As Date, maxDate As Date, m As Date
    Dim daysExpr As String, f As String
    ' Progress + summary (added 08-Dec-2026)
    Dim t0 As Single, nWork As Long, iWork As Long, nEng As Long, nThis As Long, nNext As Long
    Dim hasLeave As Boolean, inThis As Boolean, inNext As Boolean
    Dim wkStart As Date, msg As String

    On Error GoTo Fail
    t0 = Timer
    wkStart = Date - Weekday(Date, vbMonday) + 1   ' Monday of this week
    For Each r In ThisProject.Resources
        If Not r Is Nothing Then
            If r.Type = pjResourceTypeWork Then nWork = nWork + 1
        End If
    Next r
    ShowProgress "Leave export: starting..."

    Set xlApp = CreateObject("Excel.Application")
    Set xlBook = xlApp.Workbooks.Add
    Set xlSheet = xlBook.Sheets(1)
    xlSheet.Name = "Leaves"

    ' ---------- Sheet 1: all leaves ----------
    xlSheet.Cells(1, 1).Value = "Resource Name"
    xlSheet.Cells(1, 2).Value = "Leave / Exception Name"
    xlSheet.Cells(1, 3).Value = "Start Date"
    xlSheet.Cells(1, 4).Value = "Finish Date"
    xlSheet.Cells(1, 5).Value = "Working Days Lost"
    rowNum = 2

    ' Hidden day-by-day list: links each lost working day back to its row on "Leaves"
    Set xlDays = xlBook.Sheets.Add(After:=xlSheet)
    xlDays.Name = "LeaveDays"
    xlDays.Cells(1, 1).Value = "Leaves Row"
    xlDays.Cells(1, 2).Value = "Resource Name"
    xlDays.Cells(1, 3).Value = "Leave / Exception Name"
    xlDays.Cells(1, 4).Value = "Working Day"
    dayRow = 2

    For Each r In ThisProject.Resources   ' the pool file this code lives in, not the front window
        If Not r Is Nothing Then
            If r.Type = pjResourceTypeWork Then
                iWork = iWork + 1
                ShowProgress "Leave export: reading engineer " & iWork & " of " & nWork & " (" & r.Name & ")..."
                hasLeave = False: inThis = False: inNext = False
                Set baseCal = GetBaseCalendar(r)
                For Each ex In r.Calendar.Exceptions
                    hasLeave = True
                    If Int(ex.Start) <= wkStart + 6 And Int(ex.Finish) >= wkStart Then inThis = True
                    If Int(ex.Start) <= wkStart + 13 And Int(ex.Finish) >= wkStart + 7 Then inNext = True
                    xlSheet.Cells(rowNum, 1).Value = r.Name
                    xlSheet.Cells(rowNum, 2).Value = ex.Name
                    xlSheet.Cells(rowNum, 3).Value = ex.Start
                    xlSheet.Cells(rowNum, 4).Value = ex.Finish

                    ' Walk each day of the leave; keep only days the base calendar
                    ' says would have been working (skips weekends + public holidays)
                    leaveDays = 0
                    For d = CLng(Int(ex.Start)) To CLng(Int(ex.Finish))
                        If IsBaseWorkingDay(baseCal, CDate(d)) Then
                            xlDays.Cells(dayRow, 1).Value = rowNum
                            xlDays.Cells(dayRow, 2).Value = r.Name
                            xlDays.Cells(dayRow, 3).Value = ex.Name
                            xlDays.Cells(dayRow, 4).Value = CDate(d)
                            dayRow = dayRow + 1
                            leaveDays = leaveDays + 1
                        End If
                    Next d
                    xlSheet.Cells(rowNum, 5).Value = leaveDays

                    ' Track the overall date span for the month dropdown
                    If rowNum = 2 Or ex.Start < minDate Then minDate = ex.Start
                    If rowNum = 2 Or ex.Finish > maxDate Then maxDate = ex.Finish

                    rowNum = rowNum + 1
                Next ex
                If hasLeave Then nEng = nEng + 1
                If inThis Then nThis = nThis + 1
                If inNext Then nNext = nNext + 1
            End If
        End If
    Next r

    lastRow = rowNum - 1
    lastDayRow = dayRow - 1
    If lastDayRow < 2 Then lastDayRow = 2   ' keep formula ranges valid when no days were lost
    xlSheet.Range("A1:E1").Font.Bold = True
    xlDays.Range("D2:D" & lastDayRow).NumberFormat = DATE_FMT
    xlDays.Visible = 0   ' xlSheetHidden

    If lastRow < 2 Then
        xlSheet.Cells(2, 1).Value = "No leaves found on work resources."
        xlSheet.Columns("A:E").AutoFit
        ShowProgress ""
        If showSummary Then MsgBox "No leaves found on work resources in " & ThisProject.Name & ".", _
            vbInformation, "Export Resource Leaves"
        xlApp.Visible = True
        Exit Sub
    End If

    ' Same effect as FormatCustomDate, applied to the date columns only
    xlSheet.Range("C2:D" & lastRow).NumberFormat = DATE_FMT
    xlSheet.Range("A1:E" & lastRow).AutoFilter
    xlSheet.Columns("A:E").AutoFit

    ' ---------- Hidden list of months for the dropdown ----------
    Set xlMonth = xlBook.Sheets.Add(After:=xlSheet)
    xlMonth.Name = "Monthly View"
    Set xlLists = xlBook.Sheets.Add(After:=xlMonth)
    xlLists.Name = "Lists"

    m = DateSerial(Year(minDate), Month(minDate), 1)
    monthCount = 0
    Do While m <= maxDate
        monthCount = monthCount + 1
        xlLists.Cells(monthCount, 1).Value = m
        m = DateAdd("m", 1, m)
    Loop
    xlLists.Range("A1:A" & monthCount).NumberFormat = MONTH_FMT
    xlLists.Visible = 0   ' xlSheetHidden

    ShowProgress "Leave export: building the Monthly View..."
    ' ---------- Sheet 2: Monthly View ----------
    xlMonth.Range("A1").Value = "From month:"
    xlMonth.Range("A2").Value = "To month:"
    xlMonth.Range("A1:A2").Font.Bold = True

    ' Both start on the current month if it is in range, else the first month
    m = DateSerial(Year(Date), Month(Date), 1)
    If m < xlLists.Cells(1, 1).Value Or m > xlLists.Cells(monthCount, 1).Value Then
        m = xlLists.Cells(1, 1).Value
    End If
    With xlMonth.Range("B1:B2")
        .Value = m
        .NumberFormat = MONTH_FMT
        .Interior.Color = RGB(255, 242, 204)
        .Validation.Add Type:=3, AlertStyle:=1, _
            Formula1:="=Lists!$A$1:$A$" & monthCount   ' 3 = xlValidateList
    End With
    xlMonth.Range("A3").Value = "Pick From and To months (same month = one month). " & _
        "Shows every leave that overlaps the range."
    xlMonth.Range("A3").Font.Italic = True

    ' Days = working days on the hidden LeaveDays sheet that belong to this
    ' leave row (matched by its row number on "Leaves") and fall in the range.
    ' COUNTIFS with an array as the criteria returns one count per leave row.
    daysExpr = "COUNTIFS(LeaveDays!$A$2:$A$" & lastDayRow & ", ROW(Leaves!$A$2:$A$" & lastRow & ")," & _
               "LeaveDays!$D$2:$D$" & lastDayRow & ", "">=""&mStart," & _
               "LeaveDays!$D$2:$D$" & lastDayRow & ", ""<=""&mEnd)"

    ' Build the spill formula: header row, then per engineer a total row
    ' followed by that engineer's leave rows (name column left blank).
    f = "=LET(mStart, $B$1, mEnd, EOMONTH($B$2,0),"
    f = f & "data, Leaves!$A$2:$D$" & lastRow & ","
    f = f & "nm, INDEX(data,,1), lv, INDEX(data,,2),"
    f = f & "st, INT(INDEX(data,,3)), fn, INT(INDEX(data,,4)),"
    f = f & "days, " & daysExpr & ","
    f = f & "hit, (st<=mEnd)*(fn>=mStart),"
    f = f & "IF(mEnd<mStart, ""To month is before From month - pick again"","
    f = f & "IF(SUM(hit)=0, ""No leaves in this period"","
    f = f & "LET(rows, SORT(FILTER(HSTACK(nm,lv,st,fn,days),hit),{1,3}),"
    f = f & "names, UNIQUE(INDEX(rows,,1)),"
    f = f & "REDUCE({""Engineer"",""Leave / Exception"",""Start Date"",""Finish Date"",""Working Days in Period""}, names,"
    f = f & "LAMBDA(acc,n, LET(g, FILTER(rows, INDEX(rows,,1)=n),"
    f = f & "VSTACK(acc,"
    f = f & "HSTACK(n,"""","""","""",SUM(INDEX(g,,5))),"
    f = f & "HSTACK(IF(SEQUENCE(ROWS(g)),""""), DROP(g,,1))"
    ' Close: VSTACK, LET(g), LAMBDA, REDUCE, LET(rows), IF(SUM), IF(mEnd), outer LET
    f = f & "))))))))"

    On Error Resume Next
    xlMonth.Range("A4").Formula2 = f
    If Err.Number <> 0 Then
        xlMonth.Range("A4").Value = "Could not create the monthly formula (" & Err.Description & _
            "). This sheet needs Excel 365."
    End If
    On Error GoTo Fail

    ' Formatting for the spilled result
    xlMonth.Range("A4:E4").Font.Bold = True
    xlMonth.Range("A4:E4").Interior.Color = RGB(217, 217, 217)
    xlMonth.Range("C5:D2000").NumberFormat = DATE_FMT

    ' Week highlights (added 08-Dec-2026). A leave row turns light red if ANY day of it
    ' overlaps this week (Mon-Sun), light orange if it overlaps next week only. Uses TODAY(),
    ' so the colours move on their own each Monday with no rerun. Weeks start Monday:
    ' TODAY()-WEEKDAY(TODAY(),2)+1. ISNUMBER($C5) skips engineer/header/message rows.
    ' Rules are added in priority order: this week first with StopIfTrue, so a leave
    ' that touches both weeks stays light red.
    ' Excel reads relative refs ($C5, $D5, $A5, $B5) in a conditional format relative to
    ' the ACTIVE CELL, not the range's top-left. Select A5 first so row 5 means row 5.
    xlMonth.Activate
    xlMonth.Range("A5").Select
    With xlMonth.Range("A5:E2000").FormatConditions.Add(Type:=2, _
            Formula1:="=AND(ISNUMBER($C5),$C5<=TODAY()-WEEKDAY(TODAY(),2)+7," & _
                      "$D5>=TODAY()-WEEKDAY(TODAY(),2)+1)")   ' 2 = xlExpression: this week
        .Interior.Color = RGB(255, 199, 206)
        .StopIfTrue = True
    End With
    With xlMonth.Range("A5:E2000").FormatConditions.Add(Type:=2, _
            Formula1:="=AND(ISNUMBER($C5),$C5<=TODAY()-WEEKDAY(TODAY(),2)+14," & _
                      "$D5>=TODAY()-WEEKDAY(TODAY(),2)+8)")   ' 2 = xlExpression: next week
        .Interior.Color = RGB(255, 224, 178)
        .StopIfTrue = True
    End With
    ' Live legend for the two colours (top right, beside the month pickers)
    xlMonth.Range("D1").Formula = "=""This week: ""&TEXT(TODAY()-WEEKDAY(TODAY(),2)+1,""dd-mmm"")" & _
        "&"" to ""&TEXT(TODAY()-WEEKDAY(TODAY(),2)+7,""dd-mmm"")"
    xlMonth.Range("D2").Formula = "=""Next week: ""&TEXT(TODAY()-WEEKDAY(TODAY(),2)+8,""dd-mmm"")" & _
        "&"" to ""&TEXT(TODAY()-WEEKDAY(TODAY(),2)+14,""dd-mmm"")"
    xlMonth.Range("D1:E1").Interior.Color = RGB(255, 199, 206)
    xlMonth.Range("D2:E2").Interior.Color = RGB(255, 224, 178)

    With xlMonth.Range("A5:E2000").FormatConditions.Add(Type:=2, _
            Formula1:="=AND($A5<>"""",$B5="""")")   ' 2 = xlExpression: engineer rows
        .Font.Bold = True
        .Interior.Color = RGB(221, 235, 247)
    End With
    xlMonth.Columns("A").ColumnWidth = 28
    xlMonth.Columns("B").ColumnWidth = 30
    xlMonth.Columns("C:D").ColumnWidth = 18
    xlMonth.Columns("E").ColumnWidth = 22

    xlSheet.Activate
    ShowProgress ""
    If showSummary Then
        msg = "Leave export done in " & Format(Timer - t0, "0.0") & " seconds." & vbCrLf & vbCrLf & _
              "Engineers with leave:  " & nEng & vbCrLf & _
              "Leaves exported:  " & (lastRow - 1) & vbCrLf & _
              "Working days lost:  " & (dayRow - 2) & vbCrLf & vbCrLf & _
              "On leave this week (" & Format(wkStart, "dd-mmm") & " to " & Format(wkStart + 6, "dd-mmm") & "):  " & _
                  nThis & " engineer" & IIf(nThis = 1, "", "s") & vbCrLf & _
              "On leave next week (" & Format(wkStart + 7, "dd-mmm") & " to " & Format(wkStart + 13, "dd-mmm") & "):  " & _
                  nNext & " engineer" & IIf(nNext = 1, "", "s") & vbCrLf & vbCrLf & _
              "Click OK to open the report in Excel."
        MsgBox msg, vbInformation, "Export Resource Leaves"
    End If
    xlApp.Visible = True
    Exit Sub

Fail:
    msg = Err.Description   ' capture first: ShowProgress's On Error statement clears Err
    ShowProgress ""
    MsgBox "Leave export failed: " & msg, vbExclamation, "Export Resource Leaves"
    If Not xlApp Is Nothing Then xlApp.Visible = True
End Sub

' Live progress text in MS Project's status bar (bottom left). "" gives it back to Project.
' DoEvents lets Project repaint so the text actually shows while the macro is busy.
' Errors are ignored here on purpose: progress text must never stop the export, and this
' is also called from the Fail handler. False hands the status bar back to Project; if
' this Project version refuses False, an empty string is used instead.
Private Sub ShowProgress(ByVal text As String)
    On Error Resume Next
    If Len(text) = 0 Then
        Application.StatusBar = False
        If Err.Number <> 0 Then Err.Clear: Application.StatusBar = ""
    Else
        Application.StatusBar = text
    End If
    On Error GoTo 0
    DoEvents
End Sub

' The resource calendar already marks leave days as non-working, so it can't
' tell us what the day "would have been". Its base calendar (e.g. "Standard")
' holds the weekends and public holidays, so that is the one to check.
Private Function GetBaseCalendar(r As Resource) As Calendar
    On Error Resume Next
    Set GetBaseCalendar = r.Calendar.BaseCalendar
    On Error GoTo 0
    If GetBaseCalendar Is Nothing Then Set GetBaseCalendar = ThisProject.Calendar
End Function

' True if the calendar has any working time on that date.
' DateDifference returns the working minutes between two dates on a calendar.
Private Function IsBaseWorkingDay(cal As Calendar, dayDate As Date) As Boolean
    IsBaseWorkingDay = (Application.DateDifference(dayDate, dayDate + 1, cal) > 0)
End Function
