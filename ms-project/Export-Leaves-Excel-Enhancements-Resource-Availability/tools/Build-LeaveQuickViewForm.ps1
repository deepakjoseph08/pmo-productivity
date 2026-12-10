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
# Navy palette (user's choice, 10-Dec-2026). These colours only make the form look right in
# the VBA designer: at run time the window repaints itself from the COLOURS list at the top
# of frmLeaveQuickView.code.vba (LoadColours / ApplyColours). Change colours THERE.
$NAVY   = RGBc 31 58 95      # main colour: title, chosen tab, tab line, Export button
$SLATE  = RGBc 74 106 138    # neighbour: column names, other tabs' text
$MIST   = RGBc 228 235 242   # section headings
$GOLD   = RGBc 201 151 59    # opposite colour: Today marker only
$TABOFF = RGBc 184 199 214   # other tabs' outline
$GRIDB  = RGBc 220 226 233   # table lines
$GREYT  = RGBc 107 119 133   # subtitle and bottom line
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
        try { $c.FontName = 'Segoe UI' } catch { }   # FontName/FontSize/FontBold: the .Font object fails via COM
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
    $colNames = @('Engineer', 'Leave', 'From', 'To', 'Back on')

    [void](Add-Label 'lblTitle' 'Who is on leave' $L 10 $W 24 14 $true $NAVY $null)
    [void](Add-Label 'lblSub' '' $L 36 $W 16 8 $false $GREYT $null)

    $y = 60
    foreach ($sec in @(@{ Hdr = 'lblTodayHdr'; Col = 'lblTodayCol'; Fra = 'fraToday'; Mark = $GOLD; H = 106 },
                       @{ Hdr = 'lblWeekHdr';  Col = 'lblWeekCol';  Fra = 'fraWeek';  Mark = $NAVY; H = 121; Tabs = $true })) {
        if ($sec.Tabs) {
            # Coming-up tabs as 3 labels (a TabStrip cannot be styled). Captions with counts
            # and the chosen/other colours are set at run time by SelectTab in the form code.
            $tx = $L
            foreach ($t in @(@{ N = 'lblTab1'; C = 'Next 7 days' }, @{ N = 'lblTab2'; C = 'Week after' }, @{ N = 'lblTab3'; C = 'Rest of month' })) {
                $tl = Add-Label $t.N $t.C $tx $y 150 22 10 $false $SLATE $WHITE
                $tl.BorderStyle = 1; $tl.BorderColor = $TABOFF; $tl.TextAlign = 2   # 2 = centre
                $tx += 156
            }
            $y += 22
            [void](Add-Label 'lblTabLine' '' $L $y $W 3 2 $false $NAVY $NAVY)
            $y += 3
        }
        # Heading on mist, with a 4 pt marker on the left (gold = today, navy = coming up)
        [void](Add-Label ($sec.Hdr + 'Mark') '' $L $y 4 20 2 $false $sec.Mark $sec.Mark)
        [void](Add-Label $sec.Hdr '' ($L + 4) $y ($W - 4) 20 10 $true $NAVY $MIST)
        $y += 22
        # Header row: white, slate bold names, navy line under it; cells overlap by 1 pt
        $x = $L
        for ($i = 0; $i -lt 5; $i++) {
            $h = Add-Label ("{0}{1}" -f $sec.Col, ($i + 1)) (' ' + $colNames[$i]) $x $y ($colW[$i] + 1) 17 9 $true $SLATE $WHITE
            $h.BorderStyle = 1; $h.BorderColor = $GRIDB
            $x += $colW[$i]
        }
        $y += 16
        [void](Add-Label ($sec.Col + 'Line') '' $L $y ([int]($colW | Measure-Object -Sum).Sum) 2 2 $false $NAVY $NAVY)
        $y += 2
        # Rows are drawn at run time as striped label cells inside this scrolling frame
        $fra = Add-Ctl 'Forms.Frame.1' $sec.Fra $L $y $W $sec.H
        $fra.Caption = ''
        $fra.SpecialEffect = 0   # flat
        $fra.BorderStyle = 1
        $fra.BorderColor = $GRIDB
        $fra.BackColor = $WHITE
        $y += $sec.H + 10
    }
    [void](Add-Label 'lblNext' '' $L $y $W 16 9 $false $GREYT $null)
    $y += 26

    $b1 = Add-Ctl 'Forms.CommandButton.1' 'btnExport' ($L + $W - 250) $y 150 30
    $b1.Caption = 'Export to Excel'; $b1.FontSize = 10; $b1.FontBold = $true; $b1.Default = $true
    $b1.BackColor = $NAVY; $b1.ForeColor = $WHITE
    $b2 = Add-Ctl 'Forms.CommandButton.1' 'btnClose' ($L + $W - 90) $y 90 30
    $b2.Caption = 'Close'; $b2.FontSize = 10; $b2.Cancel = $true; $b2.ForeColor = $NAVY; $b2.BackColor = $WHITE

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
