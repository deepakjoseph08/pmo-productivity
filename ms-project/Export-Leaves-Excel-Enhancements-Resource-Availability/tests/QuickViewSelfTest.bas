Attribute VB_Name = "QuickViewSelfTest"
Option Explicit

' Test-only module: Run-LeaveExportTests.ps1 imports it next to the macro and the
' frmLeaveQuickView form in a throwaway plan, runs TEST_QuickViewSelfTest, and reads the
' result file. Never paste this into Resources_File.mpp.
' Writes one line per check to %TEMP%\leave-quickview-selftest.txt:
'   PASS|FAIL <tab> case <tab> detail
' It never raises an error (an error dialog would hang the automated run).

Private results As String

Public Sub TEST_QuickViewSelfTest()
    Const N As Long = 12
    Dim lvRes(1 To N) As String, lvName(1 To N) As String
    Dim lvStart(1 To N) As Variant, lvFinish(1 To N) As Variant, lvBack(1 To N) As Variant
    Dim tRows As Variant, bRows As Variant, nT As Long, bN As Variant
    Dim today As Date, qv As Object, f As Integer, k As Long
    Dim bTab(1 To 3) As String, bHdr(1 To 3) As String, noRows(1 To 3) As Variant
    Dim lookOk As Boolean, lookDetail As String, colOk As Boolean, colDetail As String

    On Error GoTo Crash
    results = ""
    today = DateSerial(2025, 12, 10)  ' Wed 10-Dec-2025. Tabs: 11-17 Dec, 18-24 Dec, 25-31 Dec

    Add6 lvRes, lvName, lvStart, lvFinish, lvBack, 1, "Zed", "Annual", DateSerial(2025, 12, 8), DateSerial(2025, 12, 12), DateSerial(2025, 12, 15)
    Add6 lvRes, lvName, lvStart, lvFinish, lvBack, 2, "Amy", "Sick", DateSerial(2025, 12, 10), DateSerial(2025, 12, 10), DateSerial(2025, 12, 11)
    Add6 lvRes, lvName, lvStart, lvFinish, lvBack, 3, "Bob", "Training", DateSerial(2025, 12, 11), DateSerial(2025, 12, 12), DateSerial(2025, 12, 15)
    Add6 lvRes, lvName, lvStart, lvFinish, lvBack, 4, "Cat", "Trip", DateSerial(2025, 12, 5), DateSerial(2025, 12, 9), DateSerial(2025, 12, 10)
    Add6 lvRes, lvName, lvStart, lvFinish, lvBack, 5, "Dan", "Later", DateSerial(2025, 12, 15), DateSerial(2025, 12, 16), Empty
    Add6 lvRes, lvName, lvStart, lvFinish, lvBack, 6, "Eve", "Past", DateSerial(2025, 12, 1), DateSerial(2025, 12, 5), Empty
    ' Tab edges for today Wed 10-Dec
    Add6 lvRes, lvName, lvStart, lvFinish, lvBack, 7, "Fay", "Tab1 last day", DateSerial(2025, 12, 17), DateSerial(2025, 12, 19), Empty
    Add6 lvRes, lvName, lvStart, lvFinish, lvBack, 8, "Gus", "Tab2 first day", DateSerial(2025, 12, 18), DateSerial(2025, 12, 18), Empty
    Add6 lvRes, lvName, lvStart, lvFinish, lvBack, 9, "Hal", "Tab2 last day", DateSerial(2025, 12, 24), DateSerial(2025, 12, 26), Empty
    Add6 lvRes, lvName, lvStart, lvFinish, lvBack, 10, "Ivy", "Tab3 first day", DateSerial(2025, 12, 25), DateSerial(2025, 12, 25), Empty
    Add6 lvRes, lvName, lvStart, lvFinish, lvBack, 11, "Jon", "Tab3 last day", DateSerial(2025, 12, 31), DateSerial(2026, 1, 2), Empty
    Add6 lvRes, lvName, lvStart, lvFinish, lvBack, 12, "Kim", "Next month", DateSerial(2026, 1, 1), DateSerial(2026, 1, 1), Empty

    ' ---- QV01-QV04: who goes where, and in what order ----
    QuickViewLists N, lvRes, lvName, lvStart, lvFinish, lvBack, today, tRows, bRows, nT, bN
    Check "QV01 Today list = Amy, Zed (covers today, sorted by name)", _
        nT = 2 And tRows(0, 0) = "Amy" And tRows(1, 0) = "Zed", "nT=" & nT & " first=" & SafeCell(tRows, 0, 0)
    Check "QV02 Next 7 days (11-17 Dec) = Bob, Dan, Fay (by start; ended Cat, Eve not listed)", _
        bN(1) = 3 And bRows(1)(0, 0) = "Bob" And bRows(1)(1, 0) = "Dan" And bRows(1)(2, 0) = "Fay", _
        "n=" & bN(1) & " first=" & SafeCell(bRows(1), 0, 0)
    Check "QV03 Row columns: leave, From, To, Back on", _
        tRows(0, 1) = "Sick" And tRows(0, 2) = Format(DateSerial(2025, 12, 10), "ddd dd-mmm") And _
        tRows(0, 3) = Format(DateSerial(2025, 12, 10), "ddd dd-mmm") And tRows(0, 4) = Format(DateSerial(2025, 12, 11), "ddd dd-mmm"), _
        SafeCell(tRows, 0, 1) & "|" & SafeCell(tRows, 0, 2) & "|" & SafeCell(tRows, 0, 4)

    QuickViewLists N, lvRes, lvName, lvStart, lvFinish, lvBack, DateSerial(2025, 12, 13), tRows, bRows, nT, bN
    Check "QV04 Saturday 13-Dec: nobody today; tabs = Dan, Fay, Gus | Hal, Ivy | Jon", _
        nT = 0 And IsEmpty(tRows) And bN(1) = 3 And bRows(1)(2, 0) = "Gus" And bN(2) = 2 And _
        bRows(2)(0, 0) = "Hal" And bN(3) = 1 And bRows(3)(0, 0) = "Jon", _
        "nT=" & nT & " n=" & bN(1) & "/" & bN(2) & "/" & bN(3)

    ' ---- QV05-QV08: the window itself (needs frmLeaveQuickView imported) ----
    QuickViewLists N, lvRes, lvName, lvStart, lvFinish, lvBack, today, tRows, bRows, nT, bN
    For k = 1 To 3
        bTab(k) = QuickTabName(today, k) & "  (" & bN(k) & ")"
        bHdr(k) = "STARTING " & UCase$(QuickTabName(today, k))
    Next k
    Set qv = VBA.UserForms.Add("frmLeaveQuickView")
    qv.Fill "T", "S", "ON LEAVE TODAY  (2)", tRows, bTab, bHdr, bRows, "N"
    Check "QV05 Window lists 2 today and 3 on the first tab, 5 columns", _
        qv.RowCount(1) = 2 And qv.RowCount(2) = 3 And qv.CellText(1, 0, 0) = "Amy" And _
        qv.CellText(1, 0, 4) = Format(DateSerial(2025, 12, 11), "ddd dd-mmm"), _
        qv.RowCount(1) & "/" & qv.RowCount(2)
    Check "QV06 Headings, text and tab captions filled", _
        InStr(qv.Controls("lblTodayHdr").Caption, "ON LEAVE TODAY") > 0 And qv.Controls("lblTitle").Caption = "T" And _
        qv.Controls("lblNext").Caption = "N" And qv.TabCaption(1) = "Next 7 days  (3)" And _
        qv.TabCaption(2) = "Week after  (2)" And qv.TabCaption(3) = "Rest of " & Format(DateSerial(2025, 12, 1), "mmm") & "  (2)", _
        qv.TabCaption(1) & " | " & qv.TabCaption(3)
    Check "QV07 Export not chosen until the button is pressed; Export is Enter, Close is Esc", _
        qv.ExportChosen = False And qv.Controls("btnExport").Default And qv.Controls("btnClose").Cancel, ""
    ' QV13 is measured here (first tab chosen) but reported last, so TC48-TC59 keep their numbers
    lookOk = qv.CellBack(2, 0, 0) = RGB(255, 255, 255) And qv.CellBack(2, 1, 0) = RGB(240, 238, 233) And _
        qv.CellBack(2, 2, 3) = RGB(255, 255, 255) And qv.Controls("lblTab1").BackColor = RGB(31, 58, 95) And _
        qv.Controls("lblTab2").BackColor = RGB(255, 255, 255) And qv.Controls("lblTab3").BackColor = RGB(255, 255, 255)
    lookDetail = qv.CellBack(2, 1, 0) & " / " & qv.Controls("lblTab1").BackColor
    qv.SelectTab 2
    Check "QV08 Clicking the Week after tab shows Gus, Hal and its heading", _
        qv.RowCount(2) = 2 And qv.CellText(2, 0, 0) = "Gus" And qv.CellText(2, 1, 0) = "Hal" And qv.ChosenTab = 2 And _
        qv.Controls("lblTab2").BackColor = RGB(31, 58, 95) And qv.Controls("lblTab1").BackColor = RGB(255, 255, 255) And _
        InStr(qv.Controls("lblWeekHdr").Caption, "WEEK AFTER") > 0, qv.Controls("lblWeekHdr").Caption
    qv.Fill "T", "S", "H", Empty, bTab, bHdr, noRows, "N"
    Check "QV09 Empty lists show 'Nobody'", _
        qv.RowCount(1) = 1 And qv.CellText(1, 0, 0) = "Nobody" And qv.CellText(2, 0, 0) = "Nobody" And qv.ChosenTab = 1, ""
    ' QV14 (reported last): one colour changed in the COLOURS list repaints every part using it
    colOk = qv.Controls("lblTitle").ForeColor = RGB(31, 58, 95) And qv.Controls("lblTodayHdrMark").BackColor = RGB(201, 151, 59)
    qv.ColMain = RGB(10, 120, 30)
    qv.ApplyColours
    colOk = colOk And qv.Controls("lblTitle").ForeColor = RGB(10, 120, 30) And qv.Controls("btnExport").BackColor = RGB(10, 120, 30) And _
        qv.Controls("lblTab1").BackColor = RGB(10, 120, 30) And qv.Controls("lblWeekColLine").BackColor = RGB(10, 120, 30) And _
        qv.Controls("lblTodayHdrMark").BackColor = RGB(201, 151, 59)
    colDetail = qv.Controls("lblTitle").ForeColor & " / " & qv.Controls("lblTab1").BackColor
    Unload qv

    ' ---- QV10-QV12: tab edges, ended leaves, month-end rollover ----
    QuickViewLists N, lvRes, lvName, lvStart, lvFinish, lvBack, today, tRows, bRows, nT, bN
    Check "QV10 On 10-Dec: Week after = Gus, Hal; Rest of month = Ivy, Jon; Kim (1-Jan) not listed", _
        bN(2) = 2 And bRows(2)(0, 0) = "Gus" And bRows(2)(1, 0) = "Hal" And bN(3) = 2 And _
        bRows(3)(0, 0) = "Ivy" And bRows(3)(1, 0) = "Jon", "n=" & bN(2) & "/" & bN(3)
    QuickViewLists N, lvRes, lvName, lvStart, lvFinish, lvBack, DateSerial(2025, 12, 11), tRows, bRows, nT, bN
    Check "QV11 Thursday 11-Dec: Amy (ended 10-Dec) and Cat not listed; today = Bob, Zed", _
        nT = 2 And tRows(0, 0) = "Bob" And tRows(1, 0) = "Zed" And bN(1) = 3 And bRows(1)(0, 0) = "Dan", _
        "nT=" & nT & " n1=" & bN(1)
    Check "QV12 Month end: on 16-Dec tab 3 ends 31-Dec; on 17-Dec and 20-Dec it runs to 31-Jan", _
        QuickTabEnd(DateSerial(2025, 12, 16), 3) = DateSerial(2025, 12, 31) And _
        QuickTabEnd(DateSerial(2025, 12, 17), 3) = DateSerial(2026, 1, 31) And _
        QuickTabStart(DateSerial(2025, 12, 20), 3) = DateSerial(2026, 1, 4) And _
        QuickTabName(DateSerial(2025, 12, 20), 3) = "Rest of " & Format(DateSerial(2026, 1, 1), "mmm"), _
        Format(QuickTabEnd(DateSerial(2025, 12, 17), 3), "dd-mmm-yyyy")
    Check "QV13 Look: rows striped white / Cloud Dancer, chosen tab solid navy, others white", lookOk, lookDetail
    Check "QV14 Colours come from the one COLOURS list: changing the main colour repaints title, tab, line, Export", colOk, colDetail

Finish:
    f = FreeFile
    Open Environ$("TEMP") & "\leave-quickview-selftest.txt" For Output As #f
    Print #f, results;
    Close #f
    Exit Sub

Crash:
    results = results & "FAIL" & vbTab & "QV99 Self-test ran without an error" & vbTab & Err.Number & " " & Err.Description & vbCrLf
    On Error Resume Next
    If Not qv Is Nothing Then Unload qv
    Resume Finish
End Sub

Private Sub Add6(lvRes() As String, lvName() As String, lvStart() As Variant, lvFinish() As Variant, _
        lvBack() As Variant, ByVal i As Long, ByVal nm As String, ByVal lv As String, _
        ByVal s As Date, ByVal fn As Date, ByVal back As Variant)
    lvRes(i) = nm: lvName(i) = lv: lvStart(i) = s: lvFinish(i) = fn: lvBack(i) = back
End Sub

Private Sub Check(ByVal caseName As String, ByVal ok As Boolean, ByVal detail As String)
    results = results & IIf(ok, "PASS", "FAIL") & vbTab & caseName & vbTab & detail & vbCrLf
End Sub

Private Function SafeCell(rows As Variant, ByVal r As Long, ByVal c As Long) As String
    On Error Resume Next
    SafeCell = CStr(rows(r, c))
End Function
