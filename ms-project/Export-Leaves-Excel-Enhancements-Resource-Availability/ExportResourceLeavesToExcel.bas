Attribute VB_Name = "ResourceLeavesExport"
Option Explicit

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

Sub ExportResourceLeavesToExcel()
    Dim xlApp As Object, xlBook As Object
    Dim xlSheet As Object, xlMonth As Object, xlLists As Object, xlDays As Object
    Dim r As Resource, ex As Exception, baseCal As Calendar
    Dim rowNum As Long, lastRow As Long, monthCount As Long
    Dim dayRow As Long, lastDayRow As Long, d As Long, leaveDays As Long
    Dim minDate As Date, maxDate As Date, m As Date
    Dim daysExpr As String, f As String

    On Error GoTo Fail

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

    For Each r In ActiveProject.Resources
        If Not r Is Nothing Then
            If r.Type = pjResourceTypeWork Then
                Set baseCal = GetBaseCalendar(r)
                For Each ex In r.Calendar.Exceptions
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
    xlApp.Visible = True
    Exit Sub

Fail:
    MsgBox "Leave export failed: " & Err.Description, vbExclamation, "Export Resource Leaves"
    If Not xlApp Is Nothing Then xlApp.Visible = True
End Sub

' The resource calendar already marks leave days as non-working, so it can't
' tell us what the day "would have been". Its base calendar (e.g. "Standard")
' holds the weekends and public holidays, so that is the one to check.
Private Function GetBaseCalendar(r As Resource) As Calendar
    On Error Resume Next
    Set GetBaseCalendar = r.Calendar.BaseCalendar
    On Error GoTo 0
    If GetBaseCalendar Is Nothing Then Set GetBaseCalendar = ActiveProject.Calendar
End Function

' True if the calendar has any working time on that date.
' DateDifference returns the working minutes between two dates on a calendar.
Private Function IsBaseWorkingDay(cal As Calendar, dayDate As Date) As Boolean
    IsBaseWorkingDay = (Application.DateDifference(dayDate, dayDate + 1, cal) > 0)
End Function
