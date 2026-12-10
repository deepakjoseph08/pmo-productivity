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
'   * Quick view (user's choice, 08-Dec-2026): on a busy day the user mainly wants "who
'     is on leave today / this week". ExportResourceLeavesToExcel reads every leave into
'     memory first (phase 1, progress on Project's status bar), then shows the
'     frmLeaveQuickView window: ON LEAVE TODAY (red) table and, below it, one orange
'     table with 3 tabs (see the 10-Dec-2026 notes) - Engineer | Leave | From | To |
'     Back on - with
'     "Export to Excel" and "Close". Excel is only started (phase 2) on Export; Close
'     ends with no Excel. If the form file is not imported, a Yes/No text box is shown
'     instead. The form is reached late-bound (UserForms.Add) so this module compiles
'     without it. ExportResourceLeavesToExcel_Silent skips the window and always builds
'     Excel - the automated tests use it. Status bar is reset on every exit, incl. Fail.
'   * Quick view looks ahead from TODAY, not Mon-Sun (user's choice, 10-Dec-2026). On a
'     Thursday the old ALSO OUT THIS WEEK table listed leaves that had ended Mon-Wed, which
'     confused the user. Finished leaves are never shown; the next-week count line was
'     removed. The Excel week highlights (Mon-Sun, this/next week) are NOT changed.
'   * Coming-up tabs (user's choice, 10-Dec-2026, same day): Today stays on top; below
'     it ONE table with 3 tabs whose captions carry counts: "Next 7 days (n)" = today+1
'     to +7, "Week after (n)" = +8 to +14, "Rest of Dec (n)" = +15 to month end. Rejected:
'     four stacked tables (too tall for a laptop) and one list with a When column. A leave
'     is listed once, in the tab its START date falls in. When fewer than 15 days are left
'     in the month, tab 3 runs to the end of NEXT month ("Rest of Jan") so it is never
'     empty by design. Rules live in QuickTabStart / QuickTabEnd / QuickTabName.
'   * Window look (user's choice, 10-Dec-2026): tabs are 3 labels styled as buttons, and
'     both tables are grids of label cells drawn by the form (striped rows, grid lines),
'     because a ListBox or TabStrip cannot be styled. See tools/frmLeaveQuickView.code.vba.
'     ALL window colours live in ONE list (COLOURS / LoadColours) at the top of the form's
'     code and are applied every time it opens, so the user can recolour in the VBA editor
'     with no rebuild (user's choice, 10-Dec-2026).
'   * Auto-open (user's choice, 10-Dec-2026): ThisProject-AutoOpen.vba is pasted into
'     Resources_File.mpp > ThisProject. Its Project_Open calls ExportResourceLeavesToExcel,
'     so the window shows every time the pool is opened (read-only or read-write). Rejected:
'     a desktop launcher script and a toolbar button. The pool prompt cannot be skipped.
'     Phase 2 writes Leaves and LeaveDays as one block each (Range.Value = array); the
'     row-number join (LeaveDays col A = Leaves row) is unchanged.
'   * Before adding ANY conditional format, Monthly View A5 is selected: Excel resolves
'     relative refs in Formula1 against the active cell. Found by the judge review on
'     08-Dec-2026; without it rows can be coloured from the row 4 below them.
'   * Dates are wrapped in INT() / CLng(Int()) everywhere to strip time portions that
'     Project may return on Start/Finish.
'   * Excel is late-bound (CreateObject, As Object) so no Excel reference is needed in
'     the Project VBA editor. Named args (Type:=3, Formula1:=...) work with late binding.
'     Constants are written as numbers with comments (3 = xlValidateList,
'     2 = xlExpression, 0 = xlSheetHidden) because Excel constants are not available.
'   * Form files: frmLeaveQuickView.frm + .frx in this folder, generated by
'     tools/Build-LeaveQuickViewForm.ps1. Import both via File > Import File.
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

' Run this one (Alt+F8): reads every leave with live progress on Project's status bar,
' shows "Who is on leave" (today + this week) and builds the Excel report only if you
' press Export to Excel.
Sub ExportResourceLeavesToExcel()
    RunLeaveExport True
End Sub

' Same export with no window: always builds the Excel report. Used by
' tests/Run-LeaveExportTests.ps1, because a window would stop the automated run.
Sub ExportResourceLeavesToExcel_Silent()
    RunLeaveExport False
End Sub

Private Sub RunLeaveExport(ByVal showSummary As Boolean)
    Dim xlApp As Object, xlBook As Object
    Dim xlSheet As Object, xlMonth As Object, xlLists As Object, xlDays As Object
    Dim r As Resource, ex As Exception, baseCal As Calendar
    Dim lastRow As Long, monthCount As Long
    Dim lastDayRow As Long, d As Long, leaveDays As Long, i As Long
    Dim minDate As Date, maxDate As Date, m As Date
    Dim daysExpr As String, f As String
    ' Progress + quick view (added 08-Dec-2026)
    Dim t0 As Single, nWork As Long, iWork As Long, nEng As Long
    Dim hasLeave As Boolean
    Dim msg As String
    ' Phase 1 keeps every leave in memory, so Excel is only started if it is needed.
    ' Leave i is written to row i + 1 of "Leaves"; LeaveDays col A stores that row number.
    Dim nLv As Long, lvRes() As String, lvName() As String, lvStart() As Variant
    Dim lvFinish() As Variant, lvDays() As Long, lvBack() As Variant
    Dim nDy As Long, dyLeave() As Long, dyDate() As Date
    Dim outL() As Variant, outD() As Variant

    On Error GoTo Fail
    t0 = Timer
    For Each r In ThisProject.Resources
        If Not r Is Nothing Then
            If r.Type = pjResourceTypeWork Then nWork = nWork + 1
        End If
    Next r
    ShowProgress "Leave export: starting..."
    ReDim lvRes(1 To 64): ReDim lvName(1 To 64): ReDim lvStart(1 To 64)
    ReDim lvFinish(1 To 64): ReDim lvDays(1 To 64): ReDim lvBack(1 To 64)
    ReDim dyLeave(1 To 256): ReDim dyDate(1 To 256)

    ' ---------- Phase 1: read every leave from Project (no Excel yet) ----------
    For Each r In ThisProject.Resources   ' the pool file this code lives in, not the front window
        If Not r Is Nothing Then
            If r.Type = pjResourceTypeWork Then
                iWork = iWork + 1
                ShowProgress "Leave export: reading engineer " & iWork & " of " & nWork & " (" & r.Name & ")..."
                hasLeave = False
                Set baseCal = GetBaseCalendar(r)
                For Each ex In r.Calendar.Exceptions
                    hasLeave = True
                    nLv = nLv + 1
                    If nLv > UBound(lvRes) Then
                        ReDim Preserve lvRes(1 To 2 * nLv): ReDim Preserve lvName(1 To 2 * nLv)
                        ReDim Preserve lvStart(1 To 2 * nLv): ReDim Preserve lvFinish(1 To 2 * nLv)
                        ReDim Preserve lvDays(1 To 2 * nLv): ReDim Preserve lvBack(1 To 2 * nLv)
                    End If
                    lvRes(nLv) = r.Name
                    lvName(nLv) = ex.Name
                    lvStart(nLv) = ex.Start
                    lvFinish(nLv) = ex.Finish

                    ' Walk each day of the leave; keep only days the base calendar
                    ' says would have been working (skips weekends + public holidays)
                    leaveDays = 0
                    For d = CLng(Int(ex.Start)) To CLng(Int(ex.Finish))
                        If IsBaseWorkingDay(baseCal, CDate(d)) Then
                            nDy = nDy + 1
                            If nDy > UBound(dyLeave) Then
                                ReDim Preserve dyLeave(1 To 2 * nDy): ReDim Preserve dyDate(1 To 2 * nDy)
                            End If
                            dyLeave(nDy) = nLv
                            dyDate(nDy) = CDate(d)
                            leaveDays = leaveDays + 1
                        End If
                    Next d
                    lvDays(nLv) = leaveDays
                    ' "Back on" = first base-calendar working day after the leave; only
                    ' needed for leaves the quick view can show (today to the end of its last tab)
                    If showSummary And Int(ex.Start) <= QuickTabEnd(Date, 3) And Int(ex.Finish) >= Date Then
                        lvBack(nLv) = NextWorkingDay(baseCal, CDate(Int(ex.Finish)))
                    End If

                    ' Track the overall date span for the month dropdown
                    If nLv = 1 Or ex.Start < minDate Then minDate = ex.Start
                    If nLv = 1 Or ex.Finish > maxDate Then maxDate = ex.Finish
                Next ex
                If hasLeave Then nEng = nEng + 1
            End If
        End If
    Next r

    ' ---------- Quick view: who is on leave today / this week ----------
    If showSummary Then
        ShowProgress ""
        If nLv = 0 Then
            MsgBox "No leaves found on work resources in " & ThisProject.Name & ".", _
                vbInformation, "Who is on leave"
            Exit Sub
        End If
        If Not AskQuickView(nLv, lvRes, lvName, lvStart, lvFinish, lvBack, _
                nWork, nEng, nDy, Timer - t0) Then Exit Sub   ' Close = no Excel at all
    End If

    ' ---------- Phase 2: build the Excel report ----------
    ShowProgress "Leave export: building the Excel report..."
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

    ' Hidden day-by-day list: links each lost working day back to its row on "Leaves"
    Set xlDays = xlBook.Sheets.Add(After:=xlSheet)
    xlDays.Name = "LeaveDays"
    xlDays.Cells(1, 1).Value = "Leaves Row"
    xlDays.Cells(1, 2).Value = "Resource Name"
    xlDays.Cells(1, 3).Value = "Leave / Exception Name"
    xlDays.Cells(1, 4).Value = "Working Day"

    ' Written in one block each (much faster than cell by cell)
    If nLv > 0 Then
        ReDim outL(1 To nLv, 1 To 5)
        For i = 1 To nLv
            outL(i, 1) = lvRes(i): outL(i, 2) = lvName(i)
            outL(i, 3) = lvStart(i): outL(i, 4) = lvFinish(i): outL(i, 5) = lvDays(i)
        Next i
        xlSheet.Range("A2:E" & (nLv + 1)).Value = outL
    End If
    If nDy > 0 Then
        ReDim outD(1 To nDy, 1 To 4)
        For i = 1 To nDy
            outD(i, 1) = dyLeave(i) + 1   ' row number of the leave on "Leaves" = join key
            outD(i, 2) = lvRes(dyLeave(i)): outD(i, 3) = lvName(dyLeave(i)): outD(i, 4) = dyDate(i)
        Next i
        xlDays.Range("A2:D" & (nDy + 1)).Value = outD
    End If

    lastRow = nLv + 1
    lastDayRow = nDy + 1
    If lastDayRow < 2 Then lastDayRow = 2   ' keep formula ranges valid when no days were lost
    xlSheet.Range("A1:E1").Font.Bold = True
    xlDays.Range("D2:D" & lastDayRow).NumberFormat = DATE_FMT
    xlDays.Visible = 0   ' xlSheetHidden

    If lastRow < 2 Then
        xlSheet.Cells(2, 1).Value = "No leaves found on work resources."
        xlSheet.Columns("A:E").AutoFit
        ShowProgress ""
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

' First day after afterDate that the base calendar says is a working day (max 60 days on).
Private Function NextWorkingDay(cal As Calendar, ByVal afterDate As Date) As Variant
    Dim k As Long
    For k = 1 To 60
        If IsBaseWorkingDay(cal, afterDate + k) Then NextWorkingDay = afterDate + k: Exit Function
    Next k
    NextWorkingDay = Empty
End Function

' Shows "Who is on leave" (today + 3 coming-up tabs, see QuickTabStart) and returns True if the user wants
' the Excel report. Uses the frmLeaveQuickView window when it has been imported into this
' file; if it has not, falls back to a plain Yes/No message box so the macro still works.
' The form is reached late-bound (UserForms.Add) so this module compiles without it.
Private Function AskQuickView(ByVal nLv As Long, lvRes() As String, lvName() As String, _
        lvStart() As Variant, lvFinish() As Variant, lvBack() As Variant, _
        ByVal nWork As Long, ByVal nEng As Long, ByVal nDy As Long, _
        ByVal secs As Single) As Boolean
    Dim nT As Long, bN As Variant, k As Long
    Dim tRows As Variant, bRows As Variant, qv As Object
    Dim title As String, subTitle As String, tHdr As String, nextTxt As String
    Dim bHdr(1 To 3) As String, bTab(1 To 3) As String
    Dim txt As String

    QuickViewLists nLv, lvRes, lvName, lvStart, lvFinish, lvBack, Date, tRows, bRows, nT, bN

    title = "Who is on leave  -  " & Format(Date, "dddd dd-mmm-yyyy")
    subTitle = ThisProject.Name & "  |  " & nWork & " engineers checked  |  " & nLv & " leaves  |  " & _
               nDy & " working days lost  |  read in " & Format(secs, "0.0") & " s"
    tHdr = "ON LEAVE TODAY  (" & nT & ")"
    For k = 1 To 3
        bTab(k) = QuickTabName(Date, k) & "  (" & bN(k) & ")"
        bHdr(k) = "STARTING " & UCase$(QuickTabName(Date, k)) & ",  " & Format(QuickTabStart(Date, k), "ddd dd-mmm") & _
                  " to " & Format(QuickTabEnd(Date, k), "ddd dd-mmm") & "  (" & bN(k) & ")"
    Next k
    nextTxt = "Each leave is listed once, by its start date. Leaves that have ended are not shown."

    On Error GoTo NoForm
    Set qv = VBA.UserForms.Add("frmLeaveQuickView")
    On Error GoTo 0
    qv.Fill title, subTitle, tHdr, tRows, bTab, bHdr, bRows, nextTxt
    qv.Show                        ' modal: waits for Export to Excel or Close
    AskQuickView = qv.ExportChosen
    Unload qv
    Exit Function

NoForm:
    ' frmLeaveQuickView not imported: same content as text, Yes = export
    txt = title & vbCrLf & vbCrLf & tHdr & vbCrLf & QuickText(tRows) & vbCrLf
    For k = 1 To 3
        txt = txt & bHdr(k) & vbCrLf & QuickText(bRows(k)) & vbCrLf
    Next k
    txt = txt & nextTxt & vbCrLf & vbCrLf & "Open the detailed Excel report?"
    AskQuickView = (MsgBox(txt, vbYesNo + vbQuestion, "Who is on leave") = vbYes)
End Function

' The three coming-up tabs, counted from todayDate (user's choice, 10-Dec-2026):
'   1 = next 7 days (today+1 .. today+7), 2 = week after (today+8 .. today+14),
'   3 = rest of the month (today+15 .. month end). If fewer than 15 days are left in the
'   month, tab 3 covers to the end of NEXT month, so it is never empty by design.
Public Function QuickTabStart(ByVal todayDate As Date, ByVal k As Long) As Date
    QuickTabStart = todayDate + 1 + 7 * (k - 1)
End Function

Public Function QuickTabEnd(ByVal todayDate As Date, ByVal k As Long) As Date
    Dim monthEnd As Date
    If k < 3 Then QuickTabEnd = todayDate + 7 * k: Exit Function
    monthEnd = DateSerial(Year(todayDate), Month(todayDate) + 1, 0)
    If monthEnd < todayDate + 15 Then monthEnd = DateSerial(Year(todayDate), Month(todayDate) + 2, 0)
    QuickTabEnd = monthEnd
End Function

Public Function QuickTabName(ByVal todayDate As Date, ByVal k As Long) As String
    Select Case k
        Case 1: QuickTabName = "Next 7 days"
        Case 2: QuickTabName = "Week after"
        Case Else: QuickTabName = "Rest of " & Format(QuickTabEnd(todayDate, 3), "mmm")
    End Select
End Function

' Splits leaves into "covers todayDate" (tRows, sorted by engineer) and the three
' coming-up tabs (bRows(1..3), sorted by start date): a leave goes in the tab its START
' date falls in. Leaves that ended before todayDate, or start after the last tab, are in
' no list. bN(1..3) = rows per tab. Public only so tests/QuickViewSelfTest.bas can call it
' with a pinned date; it has arguments, so it does not appear in the Alt+F8 list.
Public Sub QuickViewLists(ByVal nLv As Long, lvRes() As String, lvName() As String, _
        lvStart() As Variant, lvFinish() As Variant, lvBack() As Variant, _
        ByVal todayDate As Date, tRows As Variant, bRows As Variant, nT As Long, bN As Variant)
    Dim tIdx() As Long, bIdx() As Long, cnt(1 To 3) As Long, i As Long, k As Long, j As Long
    Dim one() As Long, outRows(1 To 3) As Variant, outN(1 To 3) As Variant
    nT = 0
    ReDim tIdx(1 To nLv): ReDim bIdx(1 To 3, 1 To nLv)
    For i = 1 To nLv
        If Int(lvStart(i)) <= todayDate And Int(lvFinish(i)) >= todayDate Then
            nT = nT + 1: tIdx(nT) = i                           ' covers today
        Else
            For k = 1 To 3
                If Int(lvStart(i)) >= QuickTabStart(todayDate, k) And Int(lvStart(i)) <= QuickTabEnd(todayDate, k) Then
                    cnt(k) = cnt(k) + 1: bIdx(k, cnt(k)) = i: Exit For
                End If
            Next k
        End If
    Next i
    SortIdx tIdx, nT, lvRes, lvStart, True     ' today: by engineer name
    tRows = QuickRows(tIdx, nT, lvRes, lvName, lvStart, lvFinish, lvBack)
    ReDim one(1 To nLv)
    For k = 1 To 3
        For j = 1 To cnt(k): one(j) = bIdx(k, j): Next j
        SortIdx one, cnt(k), lvRes, lvStart, False   ' each tab: by start date
        outRows(k) = QuickRows(one, cnt(k), lvRes, lvName, lvStart, lvFinish, lvBack)
        outN(k) = cnt(k)
    Next k
    bRows = outRows
    bN = outN
End Sub

' Rows for one quick-view table: Engineer | Leave | From | To | Back on (0-based 2D array),
' or Empty when there is nobody to list.
Private Function QuickRows(idx() As Long, ByVal n As Long, lvRes() As String, lvName() As String, _
        lvStart() As Variant, lvFinish() As Variant, lvBack() As Variant) As Variant
    Dim out() As Variant, k As Long, i As Long
    If n = 0 Then QuickRows = Empty: Exit Function
    ReDim out(0 To n - 1, 0 To 4)
    For k = 1 To n
        i = idx(k)
        out(k - 1, 0) = lvRes(i)
        out(k - 1, 1) = lvName(i)
        out(k - 1, 2) = Format(lvStart(i), "ddd dd-mmm")
        out(k - 1, 3) = Format(lvFinish(i), "ddd dd-mmm")
        If IsEmpty(lvBack(i)) Then out(k - 1, 4) = "" Else out(k - 1, 4) = Format(lvBack(i), "ddd dd-mmm")
    Next k
    QuickRows = out
End Function

' Plain-text version of a quick-view table for the fallback box (first 15 rows).
Private Function QuickText(rows As Variant) As String
    Dim k As Long, s As String
    If IsEmpty(rows) Then QuickText = "   nobody" & vbCrLf: Exit Function
    For k = 0 To UBound(rows, 1)
        If k = 15 Then s = s & "   ...and " & (UBound(rows, 1) - 14) & " more" & vbCrLf: Exit For
        s = s & "   " & rows(k, 0) & "  -  " & rows(k, 1) & "  (" & rows(k, 2) & " to " & rows(k, 3) & _
            IIf(rows(k, 4) = "", "", ", back " & rows(k, 4)) & ")" & vbCrLf
    Next k
    QuickText = s
End Function

' Insertion sort of leave indexes: by engineer name then start (byName), or by start then name.
Private Sub SortIdx(idx() As Long, ByVal n As Long, lvRes() As String, lvStart() As Variant, _
        ByVal byName As Boolean)
    Dim a As Long, b As Long, v As Long
    For a = 2 To n
        v = idx(a): b = a - 1
        Do While b >= 1
            If Not IdxBefore(v, idx(b), lvRes, lvStart, byName) Then Exit Do
            idx(b + 1) = idx(b): b = b - 1
        Loop
        idx(b + 1) = v
    Next a
End Sub

Private Function IdxBefore(ByVal x As Long, ByVal y As Long, lvRes() As String, lvStart() As Variant, _
        ByVal byName As Boolean) As Boolean
    Dim c As Long
    c = StrComp(lvRes(x), lvRes(y), vbTextCompare)
    If byName Then
        IdxBefore = (c < 0) Or (c = 0 And lvStart(x) < lvStart(y))
    Else
        IdxBefore = (Int(lvStart(x)) < Int(lvStart(y))) Or (Int(lvStart(x)) = Int(lvStart(y)) And c < 0)
    End If
End Function
