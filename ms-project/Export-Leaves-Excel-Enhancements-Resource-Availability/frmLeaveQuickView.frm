VERSION 5.00
Begin {C62A69F0-16DC-11CE-9E98-00AA00574A4F} frmLeaveQuickView 
   Caption         =   "Who is on leave"
   ClientHeight    =   9210.001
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

Public ExportChosen As Boolean

' Fills the window. tRows / wRows are 0-based 2D arrays (Engineer, Leave, From, To,
' Back on) or Empty when nobody is listed.
Public Sub Fill(ByVal title As String, ByVal subTitle As String, ByVal todayHdr As String, _
        tRows As Variant, ByVal weekHdr As String, wRows As Variant, ByVal nextText As String)
    ExportChosen = False
    Me.Caption = "Who is on leave"
    lblTitle.Caption = title
    lblSub.Caption = subTitle
    lblTodayHdr.Caption = "  " & todayHdr
    lblWeekHdr.Caption = "  " & weekHdr
    lblNext.Caption = nextText
    FillList lstToday, tRows
    FillList lstWeek, wRows
End Sub

Private Sub FillList(lst As Object, rows As Variant)
    lst.Clear
    If IsArray(rows) Then
        lst.List = rows
    Else
        lst.AddItem "Nobody"
    End If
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


