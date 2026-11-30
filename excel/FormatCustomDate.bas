Sub FormatCustomDate()
    On Error Resume Next
    
    ' 1. Apply custom date format (e.g., 30-Nov-2026 Mon) to selected cells
    Selection.NumberFormat = "dd-mmm-yyyy ddd"
    
    ' 2. Enable AutoFilter on the contiguous data table if not already active
    If Not ActiveSheet.AutoFilterMode Then
        Selection.CurrentRegion.AutoFilter
    End If
End Sub
