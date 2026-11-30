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
