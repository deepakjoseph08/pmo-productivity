VERSION 5.00
Begin {C62A69F0-16DC-11CE-9E98-00AA00574A4F} frmLeaveQuickView 
   Caption         =   "Who is on leave"
   ClientHeight    =   9570.001
   ClientLeft      =   120
   ClientTop       =   465
   ClientWidth     =   11760
   OleObjectBlob   =   "frmLeaveQuickView.frx":0000
   StartUpPosition =   1  'CenterOwner
End
Attribute VB_Name = "frmLeaveQuickView"
Attribute VB_GlobalNameSpace = False
Attribute VB_Creatable = False
Attribute VB_PredeclaredId = True
Attribute VB_Exposed = False
Option Explicit

' "Who is on leave" window for ExportResourceLeavesToExcel (see that module's notes).
' Built by tools/Build-LeaveQuickViewForm.ps1 - change this file and rebuild, do not edit
' the form by hand, so the repo copy stays the source of truth.
'
' Look (user's choices, 10-Dec-2026; colours 29-Dec-2026): the navy and red house palette, the
' same values as windows/wifi-tray/settings.ini. Red means one thing: today. The two tables are grids of Label cells
' drawn at run time inside the scrolling frames fraToday / fraWeek, because a ListBox
' cannot do shaded rows or grid lines. Blank striped rows fill the rest of each frame. The
' 3 coming-up tabs are the labels lblTab1..lblTab3. Column widths in DrawRows must match
' $colW in the build script.

Public ExportChosen As Boolean

'==========================================================================================
' COLOURS - change them here, in the VBA editor of Resources_File.mpp. No rebuild needed:
' the window paints itself from this list every time it opens (ApplyColours). Each value
' is RGB(red, green, blue), 0-255. Colours set by the build script are overwritten.
'==========================================================================================
Public ColMain As Long        ' title, chosen tab, line under tabs and column names, Export button
Public ColNeighbour As Long   ' column names, other tabs' text
Public ColHeading As Long     ' background of the two section headings
Public ColStripe As Long      ' every other table row
Public ColGrid As Long        ' table lines, other tabs' outline
Public ColToday As Long       ' small marker left of "On leave today"
Public ColCellText As Long    ' text in the table rows
Public ColQuiet As Long       ' subtitle and the line at the bottom

'==========================================================================================

Private Const ROW_H As Single = 15

Private mHdr As Variant, mRows As Variant, mCap As Variant   ' per-tab heading, rows, caption (1..3)
Private mTab As Long
Private mCount(1 To 2) As Long                  ' data rows shown: 1 = today, 2 = coming-up tab
Private mText(1 To 2) As Variant                ' what each table shows (for the self-test)

' Sets the COLOURS list above. All module-level declarations must stay above this, the
' first procedure, or VBA will not compile the form.
Private Sub LoadColours()
    ColMain = RGB(18, 38, 79)          ' navy
    ColNeighbour = RGB(93, 106, 134)   ' grey blue
    ColHeading = RGB(227, 232, 242)    ' pale blue
    ColStripe = RGB(244, 246, 250)     ' lightest blue
    ColGrid = RGB(227, 232, 242)       ' pale blue
    ColToday = RGB(211, 32, 47)        ' red = today, nothing else
    ColCellText = RGB(18, 38, 79)      ' navy
    ColQuiet = RGB(93, 106, 134)       ' grey blue
End Sub

' Fills the window. tRows and each bRows(k) are 0-based 2D arrays (Engineer, Leave, From,
' To, Back on) or Empty when nobody is listed. bTab / bHdr / bRows are 1..3, one per tab
' of the coming-up table (Next 7 days, Week after, Rest of month).
Public Sub Fill(ByVal title As String, ByVal subTitle As String, ByVal todayHdr As String, _
        tRows As Variant, bTab As Variant, bHdr As Variant, bRows As Variant, ByVal nextText As String)
    ExportChosen = False
    LoadColours
    ApplyColours
    Me.Caption = "Who is on leave"
    lblTitle.Caption = title
    lblSub.Caption = subTitle
    lblTodayHdr.Caption = "  " & todayHdr
    lblNext.Caption = nextText
    DrawRows 1, fraToday, tRows
    mHdr = bHdr: mRows = bRows: mCap = bTab
    SelectTab 1
End Sub

' Paints the fixed parts of the window from the COLOURS list. Public so the self-test
' can change a colour and repaint.
Public Sub ApplyColours()
    Dim i As Long, sec As Variant
    lblTitle.ForeColor = ColMain
    lblSub.ForeColor = ColQuiet
    lblNext.ForeColor = ColQuiet
    lblTodayHdrMark.BackColor = ColToday
    lblWeekHdrMark.BackColor = ColMain
    lblTabLine.BackColor = ColMain
    For Each sec In Array("Today", "Week")
        Me.Controls("lbl" & sec & "Hdr").BackColor = ColHeading
        Me.Controls("lbl" & sec & "Hdr").ForeColor = ColMain
        Me.Controls("lbl" & sec & "ColLine").BackColor = ColMain
        Me.Controls("fra" & sec).BorderColor = ColGrid
        For i = 1 To 5
            Me.Controls("lbl" & sec & "Col" & i).ForeColor = ColNeighbour
            Me.Controls("lbl" & sec & "Col" & i).BorderColor = ColGrid
        Next i
    Next sec
    btnExport.BackColor = ColMain: btnExport.ForeColor = vbWhite
    btnClose.ForeColor = ColMain
    If Not IsEmpty(mCap) Then SelectTab mTab
End Sub

' Shows coming-up tab k (1..3): styles the three tab labels, sets the heading, draws rows.
Public Sub SelectTab(ByVal k As Long)
    Dim i As Long, t As Object
    mTab = k
    For i = 1 To 3
        Set t = Me.Controls("lblTab" & i)
        t.Caption = mCap(i)
        If i = k Then
            t.BackColor = ColMain: t.ForeColor = vbWhite: t.BorderColor = ColMain: t.Font.Bold = True
        Else
            t.BackColor = vbWhite: t.ForeColor = ColNeighbour: t.BorderColor = ColGrid: t.Font.Bold = False
        End If
    Next i
    lblWeekHdr.Caption = "  " & mHdr(k)
    DrawRows 2, fraWeek, mRows(k)
End Sub

Private Sub lblTab1_Click(): SelectTab 1: End Sub
Private Sub lblTab2_Click(): SelectTab 2: End Sub
Private Sub lblTab3_Click(): SelectTab 3: End Sub

' --- read-only helpers for tests/QuickViewSelfTest.bas (which = 1 today, 2 coming up) ---
Public Function RowCount(ByVal which As Long) As Long
    RowCount = mCount(which)
End Function

Public Function CellText(ByVal which As Long, ByVal r As Long, ByVal c As Long) As String
    CellText = mText(which)(r, c)
End Function

Public Function CellBack(ByVal which As Long, ByVal r As Long, ByVal c As Long) As Long
    Dim fra As Object
    If which = 1 Then Set fra = fraToday Else Set fra = fraWeek
    CellBack = fra.Controls("c" & r & "_" & c).BackColor
End Function

Public Function TabCaption(ByVal k As Long) As String
    TabCaption = Me.Controls("lblTab" & k).Caption
End Function

Public Function ChosenTab() As Long
    ChosenTab = mTab
End Function

' Draws one table as a grid of label cells: data rows (or "Nobody"), then blank striped
' rows down to the bottom of the frame. Cells overlap by 1 pt so lines are single.
Private Sub DrawRows(ByVal which As Long, fra As Object, rows As Variant)
    Dim colW As Variant, n As Long, nShow As Long, r As Long, c As Long
    Dim x As Single, cell As Object, txt() As String

    colW = Array(150, 130, 90, 90, 90)
    Do While fra.Controls.Count > 0
        fra.Controls.Remove fra.Controls(0).Name
    Loop
    If IsArray(rows) Then n = UBound(rows, 1) + 1 Else n = 1
    nShow = Int((fra.InsideHeight - 1) / ROW_H)
    If nShow < n Then nShow = n
    ReDim txt(0 To nShow - 1, 0 To 4)
    If IsArray(rows) Then
        For r = 0 To n - 1
            For c = 0 To 4: txt(r, c) = CStr(rows(r, c)): Next c
        Next r
    Else
        txt(0, 0) = "Nobody"
    End If
    mCount(which) = n
    mText(which) = txt

    For r = 0 To nShow - 1
        x = 0
        For c = 0 To 4
            Set cell = fra.Controls.Add("Forms.Label.1", "c" & r & "_" & c, True)
            cell.Left = x: cell.Top = r * ROW_H
            cell.Width = colW(c) + 1: cell.Height = ROW_H + 1
            cell.Caption = " " & txt(r, c)
            cell.BackStyle = 1
            If r Mod 2 = 1 Then cell.BackColor = ColStripe Else cell.BackColor = vbWhite
            cell.BorderStyle = 1: cell.BorderColor = ColGrid
            cell.Font.Name = "Segoe UI": cell.Font.Size = 9
            cell.ForeColor = ColCellText
            cell.WordWrap = False
            x = x + colW(c)
        Next c
    Next r
    fra.ScrollTop = 0
    fra.ScrollHeight = nShow * ROW_H + 1
    If nShow * ROW_H + 1 > fra.InsideHeight Then fra.ScrollBars = 2 Else fra.ScrollBars = 0   ' 2 = vertical
End Sub

Private Sub btnExport_Click()
    ExportChosen = True
    Me.Hide
End Sub

Private Sub btnClose_Click()
    ExportChosen = False
    Me.Hide
End Sub

' The window's X button behaves like Close (no Excel).
Private Sub UserForm_QueryClose(Cancel As Integer, CloseMode As Integer)
    If CloseMode = 0 Then   ' 0 = vbFormControlMenu
        Cancel = True
        ExportChosen = False
        Me.Hide
    End If
End Sub


