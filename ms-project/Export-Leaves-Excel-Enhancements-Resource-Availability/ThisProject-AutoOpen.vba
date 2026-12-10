' ===========================================================================================
' PASTE INTO: Resources_File.mpp > VBA editor (Alt+F11) > double-click "ThisProject" > paste.
' Do NOT import this as a module: Project_Open only works inside ThisProject.
'
' What it does (user's choice, 10-Dec-2026): every time Resources_File.mpp is opened, the
' "Who is on leave" window appears on its own. Double-click the file, answer the pool prompt
' (read-only or read-write), and the window shows. Press Close to carry on editing.
' Needs the module ResourceLeavesExport (ExportResourceLeavesToExcel.bas) and the form
' frmLeaveQuickView in the same file. If macros are blocked when the file opens, add the
' folder as a Trusted Location in Project > File > Options > Trust Center.
' To switch it off: delete these lines and save.
' ===========================================================================================
Private Sub Project_Open(ByVal pj As Project)
    DoEvents                      ' let Project finish drawing the file first
    ExportResourceLeavesToExcel   ' same as Alt+F8 > ExportResourceLeavesToExcel
End Sub
