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
    Dim lvRes(1 To 8) As String, lvName(1 To 8) As String
    Dim lvStart(1 To 8) As Variant, lvFinish(1 To 8) As Variant, lvBack(1 To 8) As Variant
    Dim tRows As Variant, wRows As Variant, nT As Long, nW As Long
    Dim today As Date, qv As Object, f As Integer

    On Error GoTo Crash
    results = ""
    today = DateSerial(2025, 12, 10)  ' Wed 10-Dec-2025

    Add6 lvRes, lvName, lvStart, lvFinish, lvBack, 1, "Zed", "Annual", DateSerial(2025, 12, 8), DateSerial(2025, 12, 12), DateSerial(2025, 12, 15)
    Add6 lvRes, lvName, lvStart, lvFinish, lvBack, 2, "Amy", "Sick", DateSerial(2025, 12, 10), DateSerial(2025, 12, 10), DateSerial(2025, 12, 11)
    Add6 lvRes, lvName, lvStart, lvFinish, lvBack, 3, "Bob", "Training", DateSerial(2025, 12, 11), DateSerial(2025, 12, 12), DateSerial(2025, 12, 15)
    Add6 lvRes, lvName, lvStart, lvFinish, lvBack, 4, "Cat", "Trip", DateSerial(2025, 12, 5), DateSerial(2025, 12, 9), DateSerial(2025, 12, 10)
    Add6 lvRes, lvName, lvStart, lvFinish, lvBack, 5, "Dan", "Later", DateSerial(2025, 12, 15), DateSerial(2025, 12, 16), Empty
    Add6 lvRes, lvName, lvStart, lvFinish, lvBack, 6, "Eve", "Past", DateSerial(2025, 12, 1), DateSerial(2025, 12, 5), Empty
    ' Coming-up edges for today Wed 10-Dec: Fay starts today + 7 (in), Gus today + 8 (out)
    Add6 lvRes, lvName, lvStart, lvFinish, lvBack, 7, "Fay", "Edge in", DateSerial(2025, 12, 17), DateSerial(2025, 12, 19), Empty
    Add6 lvRes, lvName, lvStart, lvFinish, lvBack, 8, "Gus", "Edge out", DateSerial(2025, 12, 18), DateSerial(2025, 12, 18), Empty

    ' ---- QV01-QV04: who goes where, and in what order ----
    QuickViewLists 8, lvRes, lvName, lvStart, lvFinish, lvBack, today, tRows, wRows, nT, nW
    Check "QV01 Today list = Amy, Zed (covers today, sorted by name)", _
        nT = 2 And tRows(0, 0) = "Amy" And tRows(1, 0) = "Zed", "nT=" & nT & " first=" & SafeCell(tRows, 0, 0)
    Check "QV02 Coming up = Bob, Dan, Fay (sorted by start; ended Cat, Eve and too-late Gus excluded)", _
        nW = 3 And wRows(0, 0) = "Bob" And wRows(1, 0) = "Dan" And wRows(2, 0) = "Fay", _
        "nW=" & nW & " first=" & SafeCell(wRows, 0, 0)
    Check "QV03 Row columns: leave, From, To, Back on", _
        tRows(0, 1) = "Sick" And tRows(0, 2) = Format(DateSerial(2025, 12, 10), "ddd dd-mmm") And _
        tRows(0, 3) = Format(DateSerial(2025, 12, 10), "ddd dd-mmm") And tRows(0, 4) = Format(DateSerial(2025, 12, 11), "ddd dd-mmm"), _
        SafeCell(tRows, 0, 1) & "|" & SafeCell(tRows, 0, 2) & "|" & SafeCell(tRows, 0, 4)

    QuickViewLists 8, lvRes, lvName, lvStart, lvFinish, lvBack, DateSerial(2025, 12, 13), tRows, wRows, nT, nW
    Check "QV04 Saturday 13-Dec: nobody today; coming up = Dan, Fay, Gus (14-Dec to 20-Dec)", _
        nT = 0 And IsEmpty(tRows) And nW = 3 And wRows(0, 0) = "Dan" And wRows(2, 0) = "Gus", "nT=" & nT & " nW=" & nW

    ' ---- QV05-QV08: the window itself (needs frmLeaveQuickView imported) ----
    QuickViewLists 8, lvRes, lvName, lvStart, lvFinish, lvBack, today, tRows, wRows, nT, nW
    Set qv = VBA.UserForms.Add("frmLeaveQuickView")
    qv.Fill "T", "S", "ON LEAVE TODAY  (2)", tRows, "COMING UP  (3)", wRows, "N"
    Check "QV05 Window lists 2 today and 3 coming up, 5 columns", _
        qv.Controls("lstToday").ListCount = 2 And qv.Controls("lstWeek").ListCount = 3 And _
        qv.Controls("lstToday").ColumnCount = 5 And qv.Controls("lstToday").List(0, 0) = "Amy", _
        qv.Controls("lstToday").ListCount & "/" & qv.Controls("lstWeek").ListCount
    Check "QV06 Headings and text filled", _
        InStr(qv.Controls("lblTodayHdr").Caption, "ON LEAVE TODAY") > 0 And qv.Controls("lblTitle").Caption = "T" And _
        qv.Controls("lblNext").Caption = "N", qv.Controls("lblTodayHdr").Caption
    Check "QV07 Export not chosen until the button is pressed; Export is Enter, Close is Esc", _
        qv.ExportChosen = False And qv.Controls("btnExport").Default And qv.Controls("btnClose").Cancel, ""
    qv.Fill "T", "S", "H", Empty, "W", Empty, "N"
    Check "QV08 Empty lists show 'Nobody'", _
        qv.Controls("lstToday").ListCount = 1 And qv.Controls("lstToday").List(0, 0) = "Nobody", ""
    Unload qv

    ' ---- QV09: a leave that ended yesterday is never shown (the 10-Dec-2026 confusion) ----
    QuickViewLists 8, lvRes, lvName, lvStart, lvFinish, lvBack, DateSerial(2025, 12, 11), tRows, wRows, nT, nW
    Check "QV09 Thursday 11-Dec: Amy (ended 10-Dec) and Cat not listed; today = Bob, Zed", _
        nT = 2 And tRows(0, 0) = "Bob" And tRows(1, 0) = "Zed" And nW = 3 And wRows(0, 0) = "Dan", _
        "nT=" & nT & " nW=" & nW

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
