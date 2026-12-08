<#
.SYNOPSIS
  End-to-end tests for ExportResourceLeavesToExcel.bas (cases TC01-TC34 in TEST-CASES.md).

.DESCRIPTION
  Builds a throwaway MS Project plan with known holidays, engineers and leaves, imports
  the macro FROM THIS REPO (not the copy in Global.MPT) under a test name, runs it,
  then reads the Excel workbook it produces and checks every expected answer.
  Nothing is saved: the test plans and workbooks are closed without saving.

  Run in Windows PowerShell 5.1 (powershell.exe), NOT PowerShell 7 (pwsh):
    powershell -ExecutionPolicy Bypass -File .\Run-LeaveExportTests.ps1

  Before running:
    1. Close MS Project and Excel (the script stops if either is open).
    2. In MS Project: File > Options > Trust Center > Trust Center Settings >
       Macro Settings: tick "Trust access to the VBA project object model", and allow
       macros to run (the script imports and runs the macro in a new, unsaved plan).
    3. Excel must be Microsoft 365 (the Monthly View needs LET/LAMBDA/VSTACK).

  Exit code 0 = all passed, 1 = something failed, 2 = could not start.
#>
param(
    [string]$BasPath = (Join-Path $PSScriptRoot '..\ExportResourceLeavesToExcel.bas')
)

$ErrorActionPreference = 'Stop'
$en = [Globalization.CultureInfo]::GetCultureInfo('en-US')
$Missing = [System.Reflection.Missing]::Value

# Colours as Excel stores them (R + G*256 + B*65536)
$RED    = 13551615   # RGB(255,199,206) this week
$ORANGE = 11723007   # RGB(255,224,178) next week
$BLUE   = 16247773   # RGB(221,235,247) engineer rows
$GREY   = 14277081   # RGB(217,217,217) header row
$WHITE  = 16777215   # no fill

$results = New-Object System.Collections.Generic.List[object]
function Check([string]$case, [bool]$ok, [string]$detail = '') {
    $results.Add([pscustomobject]@{ Case = $case; Pass = $ok; Detail = $detail })
    $tag = if ($ok) { 'PASS' } else { 'FAIL' }
    $line = "$tag  $case"
    if (-not $ok -and $detail) { $line += "  -> $detail" }
    if ($ok) { Write-Host $line -ForegroundColor Green } else { Write-Host $line -ForegroundColor Red }
}
function D([string]$iso) { [datetime]::ParseExact($iso, 'yyyy-MM-dd', $en) }
function OA([datetime]$d) { [int][math]::Floor($d.ToOADate()) }

# ---------- Preconditions ----------
if ($PSVersionTable.PSEdition -eq 'Core') {
    Write-Host 'Please run this in Windows PowerShell 5.1 (powershell.exe), not pwsh.' -ForegroundColor Yellow; exit 2
}
if (Get-Process -Name EXCEL, WINPROJ -ErrorAction SilentlyContinue) {
    Write-Host 'Please close MS Project and Excel first, then run again.' -ForegroundColor Yellow; exit 2
}
if (-not (Test-Path $BasPath)) { Write-Host "Macro file not found: $BasPath" -ForegroundColor Yellow; exit 2 }

# ---------- Prepare a uniquely named copy of the macro ----------
$TEST_MACRO = 'TEST_ExportResourceLeavesToExcel'
$body = (Get-Content -Raw -Path $BasPath) -replace "`r`n", "`n"
$body = ($body -split "`n" | Where-Object { $_ -notmatch '^Attribute VB_Name' }) -join "`r`n"
$body = $body -replace 'Sub ExportResourceLeavesToExcel\(', "Sub $TEST_MACRO("
$body = "Attribute VB_Name = `"LeaveExportUnderTest`"`r`n" + $body
$tmpBas = Join-Path $env:TEMP 'LeaveExportUnderTest.bas'
[IO.File]::WriteAllText($tmpBas, $body, [Text.Encoding]::Default)

# ---------- Dates ----------
$today = (Get-Date).Date
$mon = $today.AddDays(-(([int]$today.DayOfWeek + 6) % 7))   # Monday of this week
$holidays = @((D '2030-12-25'), (D '2031-01-01'))

$fixed = @(
    @{ Res = 'Charlie Engineer'; Name = 'Second leave';  S = '2030-12-16'; F = '2030-12-17'; Days = 2 },
    @{ Res = 'Charlie Engineer'; Name = 'First leave';   S = '2030-12-02'; F = '2030-12-03'; Days = 2 },
    @{ Res = 'Charlie Engineer'; Name = 'Over weekend';  S = '2030-12-20'; F = '2030-12-23'; Days = 2 },
    @{ Res = 'Alpha Engineer';   Name = 'Holiday week';  S = '2030-12-23'; F = '2030-12-27'; Days = 4 },
    @{ Res = 'Alpha Engineer';   Name = 'New year';      S = '2030-12-30'; F = '2031-01-03'; Days = 4 },
    @{ Res = 'Bravo Engineer';   Name = 'Saturday only'; S = '2030-12-07'; F = '2030-12-07'; Days = 0 },
    @{ Res = 'Bravo Engineer';   Name = 'One day';       S = '2030-12-10'; F = '2030-12-10'; Days = 1 },
    @{ Res = 'Bravo Engineer';   Name = 'Holiday only';  S = '2030-12-25'; F = '2030-12-25'; Days = 0 }
)
$week = @(
    @{ Name = 'W inside this week'; S = 1;  F = 2;  Colour = $RED },
    @{ Name = 'W spans both weeks'; S = -3; F = 9;  Colour = $RED },
    @{ Name = 'W this Sunday';      S = 6;  F = 6;  Colour = $RED },
    @{ Name = 'W last Sunday';      S = -1; F = -1; Colour = $WHITE },
    @{ Name = 'W next Monday';      S = 7;  F = 7;  Colour = $ORANGE },
    @{ Name = 'W inside next week'; S = 8;  F = 9;  Colour = $ORANGE },
    @{ Name = 'W next Sunday';      S = 13; F = 13; Colour = $ORANGE },
    @{ Name = 'W after next week';  S = 14; F = 15; Colour = $WHITE }
)
foreach ($w in $week) {
    $w.SD = $mon.AddDays($w.S); $w.FD = $mon.AddDays($w.F)
    $n = 0; for ($d = $w.SD; $d -le $w.FD; $d = $d.AddDays(1)) {
        if ($d.DayOfWeek -ne 'Saturday' -and $d.DayOfWeek -ne 'Sunday' -and $holidays -notcontains $d) { $n++ }
    }
    $w.Days = $n
}

$pj = $null; $xl = $null
function Close-AllExcel {
    try {
        $x = [Runtime.InteropServices.Marshal]::GetActiveObject('Excel.Application')
        foreach ($b in @($x.Workbooks)) { $b.Close($false) }
        $x.Quit(); [void][Runtime.InteropServices.Marshal]::ReleaseComObject($x)
    } catch { }
    [GC]::Collect(); [GC]::WaitForPendingFinalizers()
    for ($i = 0; $i -lt 20 -and (Get-Process EXCEL -ErrorAction SilentlyContinue); $i++) { Start-Sleep -Milliseconds 500 }
}
function Run-MacroInNewPlan([scriptblock]$build) {
    [void]$pj.FileNew()
    $proj = $pj.ActiveProject
    & $build $proj
    try { [void]$proj.VBProject.VBComponents.Import($tmpBas) }
    catch { throw "Could not import the macro. Tick 'Trust access to the VBA project object model' in Project's Trust Center. ($($_.Exception.Message))" }
    $pj.Macro($TEST_MACRO)
    Start-Sleep -Seconds 2
    return [Runtime.InteropServices.Marshal]::GetActiveObject('Excel.Application')
}

try {
    Write-Host "Week under test: Monday $($mon.ToString('dd-MMM-yyyy', $en))`n"
    $pj = New-Object -ComObject MSProject.Application
    $pj.Visible = $true
    $pj.DisplayAlerts = $false

    # ================= Run 1: full test plan =================
    $xl = Run-MacroInNewPlan {
        param($proj)
        $std = $proj.BaseCalendars.Item('Standard')
        [void]$std.Exceptions.Add(1, (D '2030-12-25'), (D '2030-12-25'), $Missing, 'Christmas 2030')
        [void]$std.Exceptions.Add(1, (D '2031-01-01'), (D '2031-01-01'), $Missing, 'New Year 2031')
        $res = @{}
        foreach ($name in 'Charlie Engineer', 'Alpha Engineer', 'Bravo Engineer', 'Delta Engineer') {
            $res[$name] = $proj.Resources.Add($name)
        }
        $steel = $proj.Resources.Add('Steel');  $steel.Type = 1    # pjResourceTypeMaterial
        $travel = $proj.Resources.Add('Travel'); $travel.Type = 2  # pjResourceTypeCost
        foreach ($l in $fixed) {
            [void]$res[$l.Res].Calendar.Exceptions.Add(1, (D $l.S), (D $l.F), $Missing, $l.Name)
        }
        $z = $proj.Resources.Add('Zulu Week Tester')
        foreach ($w in $week) { [void]$z.Calendar.Exceptions.Add(1, $w.SD, $w.FD, $Missing, $w.Name) }
    }
    $wb = $xl.ActiveWorkbook
    $ls = $wb.Worksheets.Item('Leaves')
    $mv = $wb.Worksheets.Item('Monthly View')
    $lists = $wb.Worksheets.Item('Lists')
    $ld = $wb.Worksheets.Item('LeaveDays')

    # ---------- Leaves sheet ----------
    $rows = @{}; $r = 2
    while ($ls.Cells.Item($r, 1).Text -ne '') {
        $rows[$ls.Cells.Item($r, 2).Text] = @{ Row = $r; Res = $ls.Cells.Item($r, 1).Text; Days = $ls.Cells.Item($r, 5).Value2 }
        $r++
    }
    $resNames = @($rows.Values | ForEach-Object { $_.Res } | Sort-Object -Unique)
    Check 'TC01 16 leave rows; Delta, Steel, Travel absent' (($r - 2) -eq 16 -and $resNames -notcontains 'Delta Engineer' -and $resNames -notcontains 'Steel' -and $resNames -notcontains 'Travel') "rows=$($r - 2) resources=$($resNames -join ', ')"

    $hdr = 1..5 | ForEach-Object { $ls.Cells.Item(1, $_).Text }
    Check 'TC02 Leaves headers and bold' ((($hdr -join '|') -eq 'Resource Name|Leave / Exception Name|Start Date|Finish Date|Working Days Lost') -and $ls.Range('A1:E1').Font.Bold -eq $true) ($hdr -join '|')
    Check 'TC03 Date format dd-mmm-yyyy ddd' ($ls.Range('C2').NumberFormat -eq 'dd-mmm-yyyy ddd' -and $ls.Range('D2').NumberFormat -eq 'dd-mmm-yyyy ddd') $ls.Range('C2').NumberFormat
    Check 'TC04 AutoFilter on' ($ls.AutoFilterMode -eq $true)

    function DaysOf($n) { if ($rows.ContainsKey($n)) { [int]$rows[$n].Days } else { -99 } }
    Check 'TC05 Holiday week = 4' ((DaysOf 'Holiday week') -eq 4) "got $(DaysOf 'Holiday week')"
    Check 'TC06 New year = 4' ((DaysOf 'New year') -eq 4) "got $(DaysOf 'New year')"
    Check 'TC07 Over weekend = 2' ((DaysOf 'Over weekend') -eq 2) "got $(DaysOf 'Over weekend')"
    Check 'TC08 Saturday only 0, One day 1, Holiday only 0' ((DaysOf 'Saturday only') -eq 0 -and (DaysOf 'One day') -eq 1 -and (DaysOf 'Holiday only') -eq 0) "got $(DaysOf 'Saturday only'), $(DaysOf 'One day'), $(DaysOf 'Holiday only')"
    Check 'TC09 First leave 2, Second leave 2' ((DaysOf 'First leave') -eq 2 -and (DaysOf 'Second leave') -eq 2)

    # TC10: LeaveDays consistency + no weekend/holiday dates + week leaves = weekday count
    $byRow = @{}; $badDates = @(); $r = 2
    while ($ld.Cells.Item($r, 1).Text -ne '') {
        $k = [int]$ld.Cells.Item($r, 1).Value2
        $byRow[$k] = 1 + [int]$byRow[$k]
        $dt = [datetime]::FromOADate($ld.Cells.Item($r, 4).Value2).Date
        if ($dt.DayOfWeek -eq 'Saturday' -or $dt.DayOfWeek -eq 'Sunday' -or $holidays -contains $dt) { $badDates += $dt.ToString('dd-MMM-yyyy', $en) }
        $r++
    }
    $mismatch = @()
    foreach ($n in $rows.Keys) { $e = [int]$rows[$n].Days; $g = [int]$byRow[$rows[$n].Row]; if ($e -ne $g) { $mismatch += "$n (E=$e, LeaveDays=$g)" } }
    foreach ($w in $week) { if ((DaysOf $w.Name) -ne $w.Days) { $mismatch += "$($w.Name) expected $($w.Days) got $(DaysOf $w.Name)" } }
    Check 'TC10 LeaveDays join matches; no weekend/holiday dates' ($mismatch.Count -eq 0 -and $badDates.Count -eq 0) (($mismatch + $badDates) -join '; ')
    Check 'TC11 Base calendar used (Holiday week not 0)' ((DaysOf 'Holiday week') -gt 0)

    # ---------- Monthly View set-up ----------
    $curMonth = New-Object datetime $today.Year, $today.Month, 1
    $vType = try { $mv.Range('B1').Validation.Type } catch { -1 }
    Check 'TC12 B1/B2 dropdown, default = current month' ($vType -eq 3 -and [int]$mv.Range('B1').Value2 -eq (OA $curMonth) -and [int]$mv.Range('B2').Value2 -eq (OA $curMonth)) "type=$vType B1=$($mv.Range('B1').Text) B2=$($mv.Range('B2').Text)"

    $minStart = ($week | ForEach-Object { $_.SD } | Measure-Object -Minimum).Minimum
    $expect = New-Object datetime $minStart.Year, $minStart.Month, 1
    $listOk = $true; $i = 1; $lastList = $null
    while ($lists.Cells.Item($i, 1).Text -ne '') {
        $v = [datetime]::FromOADate($lists.Cells.Item($i, 1).Value2).Date
        if ($v -ne $expect) { $listOk = $false }
        $lastList = $v; $expect = $expect.AddMonths(1); $i++
    }
    $firstList = [datetime]::FromOADate($lists.Cells.Item(1, 1).Value2).Date
    Check 'TC13 Month list continuous to Jan-2031' ($listOk -and $lastList -eq (D '2031-01-01')) "first=$($firstList.ToString('MMM-yyyy',$en)) last=$($lastList.ToString('MMM-yyyy',$en))"

    $f2 = $mv.Range('A4').Formula2
    Check 'TC14 A4 is a spilling LET formula' ($f2.StartsWith('=LET(') -and $mv.Range('A4').HasSpill) "starts: $($f2.Substring(0, [math]::Min(20, $f2.Length)))"
    Check 'TC15 No pivot tables' ($mv.PivotTables().Count -eq 0)

    # ---------- Monthly View results for set periods ----------
    function Set-Period([datetime]$from, [datetime]$to) {
        $mv.Range('B1').Value2 = $from.ToOADate(); $mv.Range('B2').Value2 = $to.ToOADate(); $xl.Calculate()
    }
    function Read-Spill {
        $out = @()
        if (-not $mv.Range('A4').HasSpill) { return ,@(,@($mv.Range('A4').Text)) }
        $sp = $mv.Range('A4').SpillingToRange
        for ($i = 2; $i -le $sp.Rows.Count; $i++) {
            $out += ,@(1..5 | ForEach-Object { $sp.Cells.Item($i, $_).Value2 })
        }
        return ,$out
    }
    function Same-Table($got, $exp) {
        if ($got.Count -ne $exp.Count) { return "rows: got $($got.Count), expected $($exp.Count)" }
        for ($i = 0; $i -lt $exp.Count; $i++) {
            for ($c = 0; $c -lt 5; $c++) {
                $e = $exp[$i][$c]; $g = $got[$i][$c]
                if ($c -in 2, 3 -and $e -ne '') { if ([int]$g -ne (OA (D $e))) { return "row $($i+1) col $($c+1): got $g expected $e" } }
                elseif ($c -eq 4) { if ([double]$g -ne [double]$e) { return "row $($i+1) days: got $g expected $e" } }
                elseif ("$g" -ne "$e") { return "row $($i+1) col $($c+1): got '$g' expected '$e'" }
            }
        }
        return ''
    }

    Set-Period (D '2030-12-01') (D '2030-12-01')
    $exp16 = @(
        @('Alpha Engineer', '', '', '', 6),
        @('', 'Holiday week', '2030-12-23', '2030-12-27', 4),
        @('', 'New year', '2030-12-30', '2031-01-03', 2),
        @('Bravo Engineer', '', '', '', 1),
        @('', 'Saturday only', '2030-12-07', '2030-12-07', 0),
        @('', 'One day', '2030-12-10', '2030-12-10', 1),
        @('', 'Holiday only', '2030-12-25', '2030-12-25', 0),
        @('Charlie Engineer', '', '', '', 6),
        @('', 'First leave', '2030-12-02', '2030-12-03', 2),
        @('', 'Second leave', '2030-12-16', '2030-12-17', 2),
        @('', 'Over weekend', '2030-12-20', '2030-12-23', 2)
    )
    $diff = Same-Table (Read-Spill) $exp16
    Check 'TC16 Dec-2030 view matches hand-worked table' ($diff -eq '') $diff

    Set-Period (D '2031-01-01') (D '2031-01-01')
    $diff = Same-Table (Read-Spill) @(@('Alpha Engineer', '', '', '', 2), @('', 'New year', '2030-12-30', '2031-01-03', 2))
    Check 'TC17 Jan-2031 view: Alpha 2, New year 2' ($diff -eq '') $diff

    Set-Period (D '2030-12-01') (D '2031-01-01')
    $exp18 = @(
        @('Alpha Engineer', '', '', '', 8),
        @('', 'Holiday week', '2030-12-23', '2030-12-27', 4),
        @('', 'New year', '2030-12-30', '2031-01-03', 4),
        @('Bravo Engineer', '', '', '', 1),
        @('', 'Saturday only', '2030-12-07', '2030-12-07', 0),
        @('', 'One day', '2030-12-10', '2030-12-10', 1),
        @('', 'Holiday only', '2030-12-25', '2030-12-25', 0),
        @('Charlie Engineer', '', '', '', 6),
        @('', 'First leave', '2030-12-02', '2030-12-03', 2),
        @('', 'Second leave', '2030-12-16', '2030-12-17', 2),
        @('', 'Over weekend', '2030-12-20', '2030-12-23', 2)
    )
    $diff = Same-Table (Read-Spill) $exp18
    Check 'TC18 Dec-2030 to Jan-2031: Alpha 8, New year once' ($diff -eq '') $diff

    Set-Period (D '2028-06-01') (D '2028-06-01')
    Check 'TC19 Empty month message' ($mv.Range('A4').Text -eq 'No leaves in this period' -and -not $mv.Range('A4').HasSpill) "A4='$($mv.Range('A4').Text)'"

    Set-Period (D '2031-01-01') (D '2030-12-01')
    Check 'TC20 To before From message' ($mv.Range('A4').Text -eq 'To month is before From month - pick again') "A4='$($mv.Range('A4').Text)'"

    # ---------- Week colours ----------
    Set-Period $firstList $lastList
    $sp = $mv.Range('A4').SpillingToRange
    $rowOf = @{}; $engRows = @()
    for ($i = 2; $i -le $sp.Rows.Count; $i++) {
        $rr = $sp.Row + $i - 1
        $b = $mv.Cells.Item($rr, 2).Text
        if ($b -ne '') { $rowOf[$b] = $rr } else { $engRows += $rr }
    }
    function RowColour($rr) {
        $cs = 1..5 | ForEach-Object { [int]$mv.Cells.Item($rr, $_).DisplayFormat.Interior.Color } | Sort-Object -Unique
        if (@($cs).Count -eq 1) { return $cs } else { return -1 }
    }
    $tcMap = [ordered]@{
        'TC21' = 'W inside this week'; 'TC22' = 'W spans both weeks'; 'TC23' = 'W this Sunday'; 'TC24' = 'W last Sunday'
        'TC25' = 'W next Monday'; 'TC26' = 'W inside next week'; 'TC27' = 'W next Sunday'; 'TC28' = 'W after next week'
    }
    $names = @{ $RED = 'light red'; $ORANGE = 'light orange'; $WHITE = 'no fill'; $BLUE = 'blue'; -1 = 'mixed' }
    foreach ($tc in $tcMap.Keys) {
        $w = $week | Where-Object { $_.Name -eq $tcMap[$tc] }
        $got = if ($rowOf.ContainsKey($w.Name)) { RowColour $rowOf[$w.Name] } else { -2 }
        Check "$tc $($w.Name) is $($names[$w.Colour])" ($got -eq $w.Colour) "got $(if ($names.ContainsKey($got)) { $names[$got] } else { $got })"
    }
    $badFixed = @($fixed | Where-Object { -not $rowOf.ContainsKey($_.Name) -or (RowColour $rowOf[$_.Name]) -ne $WHITE } | ForEach-Object { $_.Name })
    Check 'TC29 Far-future leaves have no week colour' ($badFixed.Count -eq 0) ($badFixed -join ', ')
    $badEng = @($engRows | Where-Object { (RowColour $_) -ne $BLUE -or -not $mv.Cells.Item($_, 1).DisplayFormat.Font.Bold })
    Check 'TC30 Engineer rows blue and bold' ($badEng.Count -eq 0 -and $engRows.Count -eq 4) "engineer rows=$($engRows.Count) bad=$($badEng -join ',')"
    Check 'TC31 Header row grey' ((RowColour 4) -eq $GREY)

    $expD1 = "This week: $($mon.ToString('dd-MMM', $en)) to $($mon.AddDays(6).ToString('dd-MMM', $en))"
    $expD2 = "Next week: $($mon.AddDays(7).ToString('dd-MMM', $en)) to $($mon.AddDays(13).ToString('dd-MMM', $en))"
    $legOk = $mv.Range('D1').Text -eq $expD1 -and $mv.Range('D2').Text -eq $expD2 -and
        [int]$mv.Range('D1').DisplayFormat.Interior.Color -eq $RED -and [int]$mv.Range('E1').DisplayFormat.Interior.Color -eq $RED -and
        [int]$mv.Range('D2').DisplayFormat.Interior.Color -eq $ORANGE -and [int]$mv.Range('E2').DisplayFormat.Interior.Color -eq $ORANGE
    Check 'TC32 Legend text and colours' $legOk "D1='$($mv.Range('D1').Text)' D2='$($mv.Range('D2').Text)'"

    $mv.Activate(); [void]$mv.Range('A5').Select()
    $fcs = $mv.Range('A5').FormatConditions
    $ok33 = $fcs.Count -eq 3 -and
        $fcs.Item(1).Formula1 -match 'TODAY\(\)' -and $fcs.Item(1).Formula1 -match '\+7' -and $fcs.Item(1).StopIfTrue -and
        $fcs.Item(2).Formula1 -match 'TODAY\(\)' -and $fcs.Item(2).Formula1 -match '\+14' -and $fcs.Item(2).StopIfTrue -and
        $fcs.Item(3).Formula1 -match '\$B5=""'
    Check 'TC33 Rule order: this week, next week, engineer' $ok33 "count=$($fcs.Count)"

    Close-AllExcel
    try { $pj.FileCloseEx(0) } catch { $pj.FileClose(0) }   # 0 = pjDoNotSave

    # ================= Run 2: plan with no leaves =================
    $xl = Run-MacroInNewPlan { param($proj) [void]$proj.Resources.Add('Echo Engineer') }
    $wb2 = $xl.ActiveWorkbook
    $sheetNames = @($wb2.Worksheets | ForEach-Object { $_.Name })
    $a2 = $wb2.Worksheets.Item('Leaves').Range('A2').Text
    Check 'TC34 Empty plan: message, no Monthly View' ($a2 -eq 'No leaves found on work resources.' -and $sheetNames -notcontains 'Monthly View') "A2='$a2' sheets=$($sheetNames -join ',')"
    Close-AllExcel
    try { $pj.FileCloseEx(0) } catch { $pj.FileClose(0) }
}
catch {
    Check 'RUN  Test run finished without a script error' $false $_.Exception.Message
}
finally {
    Close-AllExcel
    if ($pj) { try { $pj.Quit(0) } catch { }; [void][Runtime.InteropServices.Marshal]::ReleaseComObject($pj) }
    Remove-Item $tmpBas -ErrorAction SilentlyContinue
}

$fails = @($results | Where-Object { -not $_.Pass }).Count
Write-Host "`n$($results.Count - $fails) of $($results.Count) end-to-end checks passed."
$log = Join-Path $PSScriptRoot 'last-run.txt'
$results | ForEach-Object { "{0}  {1}  {2}" -f $(if ($_.Pass) { 'PASS' } else { 'FAIL' }), $_.Case, $_.Detail } | Set-Content -Path $log -Encoding UTF8
Write-Host "Results saved to $log"
if ($fails) { exit 1 } else { exit 0 }
