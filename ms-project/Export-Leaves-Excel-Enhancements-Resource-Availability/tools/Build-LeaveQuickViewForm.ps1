<#
.SYNOPSIS
  Builds the "Who is on leave" window (frmLeaveQuickView.frm + .frx) for the leave export.

.DESCRIPTION
  A UserForm's layout lives in a binary .frx file, so it cannot be written by hand. This
  script builds the form in a throwaway, unsaved MS Project plan through the VBA editor's
  object model, adds the code from frmLeaveQuickView.code.vba, and exports the two files.
  Import both into Resources_File.mpp with File > Import File (pick the .frm).

  Run in Windows PowerShell 5.1 with MS Project closed:
    powershell -ExecutionPolicy Bypass -File .\Build-LeaveQuickViewForm.ps1
#>
param(
    [string]$OutDir = (Join-Path $PSScriptRoot '..'),
    [string]$CodePath = (Join-Path $PSScriptRoot 'frmLeaveQuickView.code.vba')
)
$ErrorActionPreference = 'Stop'

if (Get-Process -Name WINPROJ -ErrorAction SilentlyContinue) {
    Write-Host 'Please close MS Project first.' -ForegroundColor Yellow; exit 2
}
$OutDir = (Resolve-Path $OutDir).Path
$code = Get-Content -Raw -Path $CodePath

# Colours as Office stores them (R + G*256 + B*65536)
function RGBc($r, $g, $b) { $r + 256 * $g + 65536 * $b }
$RED    = RGBc 255 199 206
$ORANGE = RGBc 255 224 178
$DARK   = RGBc 64 64 64
$GREYT  = RGBc 110 110 110
$BLUE   = RGBc 47 84 150
$WHITE  = RGBc 255 255 255

$pj = New-Object -ComObject MSProject.Application
try {
    [void]$pj.FileNew()
    $vbp = $pj.ActiveProject.VBProject
    $comp = $vbp.VBComponents.Add(3)          # 3 = vbext_ct_MSForm
    $comp.Name = 'frmLeaveQuickView'
    $comp.Properties.Item('Caption').Value = 'Who is on leave'
    $comp.Properties.Item('Width').Value = 600
    $comp.Properties.Item('Height').Value = 470
    $comp.Properties.Item('BackColor').Value = $WHITE
    $des = $comp.Designer

    function Add-Ctl($progId, $name, $left, $top, $width, $height) {
        $c = $des.Controls.Add($progId, $name, $true)
        $c.Left = $left; $c.Top = $top; $c.Width = $width; $c.Height = $height
        $c.FontName = 'Segoe UI'   # FontName/FontSize/FontBold: the .Font object fails via COM
        return $c
    }
    function Add-Label($name, $caption, $left, $top, $width, $height, $size, $bold, $fore, $back) {
        $l = Add-Ctl 'Forms.Label.1' $name $left $top $width $height
        $l.Caption = $caption; $l.FontSize = $size; $l.FontBold = $bold; $l.ForeColor = $fore
        if ($null -ne $back) { $l.BackStyle = 1; $l.BackColor = $back } else { $l.BackStyle = 0 }
        $l.WordWrap = $false
        return $l
    }

    $W = 570; $L = 12
    # Column layout shared by the header labels and the two tables
    $colW = @(150, 130, 90, 90, 90)
    $colWidths = ($colW | ForEach-Object { "$_ pt" }) -join ';'
    $colNames = @('Engineer', 'Leave', 'From', 'To', 'Back on')

    [void](Add-Label 'lblTitle' 'Who is on leave' $L 10 $W 24 14 $true $DARK $null)
    [void](Add-Label 'lblSub' '' $L 36 $W 16 8 $false $GREYT $null)

    $y = 60
    foreach ($sec in @(@{ Hdr = 'lblTodayHdr'; Col = 'lblTodayCol'; Lst = 'lstToday'; Back = $RED; H = 110 },
                       @{ Hdr = 'lblWeekHdr';  Col = 'lblWeekCol';  Lst = 'lstWeek';  Back = $ORANGE; H = 130; Tabs = $true })) {
        if ($sec.Tabs) {
            # Coming-up tabs: Next 7 days / Week after / Rest of month. Captions (with counts)
            # are set at run time by Fill; the tab strip only switches what lstWeek shows.
            $ts = Add-Ctl 'Forms.TabStrip.1' 'tabWhen' $L $y $W 22
            $ts.FontSize = 9; $ts.FontBold = $true
            $ts.Tabs.Clear()
            foreach ($t in @('Next 7 days', 'Week after', 'Rest of month')) { [void]$ts.Tabs.Add() ; $ts.Tabs.Item($ts.Tabs.Count - 1).Caption = $t }
            $y += 24
        }
        [void](Add-Label $sec.Hdr '' $L $y $W 20 10 $true $DARK $sec.Back)
        $y += 24
        $x = $L + 4
        for ($i = 0; $i -lt 5; $i++) {
            [void](Add-Label ("{0}{1}" -f $sec.Col, ($i + 1)) $colNames[$i] $x $y $colW[$i] 14 8 $true $GREYT $null)
            $x += $colW[$i]
        }
        $y += 15
        $lst = Add-Ctl 'Forms.ListBox.1' $sec.Lst $L $y $W $sec.H
        $lst.ColumnCount = 5
        $lst.ColumnWidths = $colWidths
        $lst.FontSize = 9
        $lst.SpecialEffect = 0   # flat
        $lst.BorderStyle = 1
        $y += $sec.H + 8
    }
    [void](Add-Label 'lblNext' '' $L $y $W 16 9 $false $DARK $null)
    $y += 26

    $b1 = Add-Ctl 'Forms.CommandButton.1' 'btnExport' ($L + $W - 250) $y 150 30
    $b1.Caption = 'Export to Excel'; $b1.FontSize = 10; $b1.FontBold = $true; $b1.Default = $true
    $b1.BackColor = $BLUE; $b1.ForeColor = $WHITE
    $b2 = Add-Ctl 'Forms.CommandButton.1' 'btnClose' ($L + $W - 90) $y 90 30
    $b2.Caption = 'Close'; $b2.FontSize = 10; $b2.Cancel = $true

    $comp.Properties.Item('Height').Value = $y + 30 + 40

    $cm = $comp.CodeModule
    if ($cm.CountOfLines -gt 0) { $cm.DeleteLines(1, $cm.CountOfLines) }
    $cm.AddFromString($code)

    $frm = Join-Path $OutDir 'frmLeaveQuickView.frm'
    Remove-Item (Join-Path $OutDir 'frmLeaveQuickView.frm'), (Join-Path $OutDir 'frmLeaveQuickView.frx') -ErrorAction SilentlyContinue
    $comp.Export($frm)
    Write-Host "Built $frm and frmLeaveQuickView.frx" -ForegroundColor Green
}
finally {
    try { for ($i = 0; $i -lt 5 -and $pj.Projects.Count -gt 0; $i++) { [void]$pj.FileCloseEx(0) } } catch { }
    try { $pj.Quit(0) } catch { }
    [void][Runtime.InteropServices.Marshal]::ReleaseComObject($pj)
}
