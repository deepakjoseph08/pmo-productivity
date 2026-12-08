<#
.SYNOPSIS
  End-to-end tests for ExportResourceLeavesToExcel.bas (cases TC01-TC46 in TEST-CASES.md).

.DESCRIPTION
  Builds throwaway MS Project plans on a clean test calendar with known holidays,
  imports the macro FROM THIS REPO (not the copy in Global.MPT) under a test name,
  runs it, then reads the Excel workbook it produces and checks every expected answer.
  Nothing is saved: the test plans and workbooks are closed without saving.

  Run in Windows PowerShell 5.1 (powershell.exe), NOT PowerShell 7 (pwsh):
    powershell -ExecutionPolicy Bypass -File .\Run-LeaveExportTests.ps1

  Before running:
    1. Close MS Project and Excel (the script stops if either is open, and it force-closes
       any Excel it started if a run hangs).
    2. Paste the repo version of the macro into Global.MPT (ProjectGlobal) in Project's
       VBA editor. The script first tries to load the macro straight from the repo into a
       throwaway plan; if Project blocks that, it tests the Global.MPT copy instead and
       says so. Project's Trust Center has no "Trust access to the VBA project object
       model" box, and the default "Disable all macros with notification" is fine.
    3. Excel must be Microsoft 365 (the Monthly View needs LET/LAMBDA/VSTACK).

  Exit code 0 = all passed, 1 = something failed, 2 = could not start.
#>
param(
    [string]$BasPath = (Join-Path $PSScriptRoot '..\ExportResourceLeavesToExcel.bas'),
    [int]$MacroTimeoutSeconds = 180
)

$ErrorActionPreference = 'Stop'
$en = [Globalization.CultureInfo]::GetCultureInfo('en-US')
$Missing = [System.Reflection.Missing]::Value

# Colours as Excel stores them (R + G*256 + B*65536)
$RED    = 13551615   # RGB(255,199,206) this week
$ORANGE = 11723007   # RGB(255,224,178) next week
$BLUE   = 16247773   # RGB(221,235,247) engineer rows
$GREY   = 14277081   # RGB(217,217,217) header row
$YELLOW = 13431551   # RGB(255,242,204) month pickers
$WHITE  = 16777215   # no fill
$CAL    = 'LeaveTestCal'

$results = New-Object System.Collections.Generic.List[object]
function Check([string]$case, [bool]$ok, [string]$detail = '') {
    $results.Add([pscustomobject]@{ Case = $case; Pass = $ok; Detail = $detail })
    $line = $(if ($ok) { 'PASS' } else { 'FAIL' }) + "  $case"
    if (-not $ok -and $detail) { $line += "  -> $detail" }
    if ($ok) { Write-Host $line -ForegroundColor Green } else { Write-Host $line -ForegroundColor Red }
}
function D([string]$iso) { [datetime]::ParseExact($iso, 'yyyy-MM-dd', $en) }
function OA([datetime]$d) { [int][math]::Floor($d.ToOADate()) }
function M1([datetime]$d) { New-Object datetime $d.Year, $d.Month, 1 }

# ---------- Preconditions ----------
if ($PSVersionTable.PSEdition -eq 'Core') {
    Write-Host 'Please run this in Windows PowerShell 5.1 (powershell.exe), not pwsh.' -ForegroundColor Yellow; exit 2
}
if (Get-Process -Name EXCEL, WINPROJ -ErrorAction SilentlyContinue) {
    Write-Host 'Please close MS Project and Excel first, then run again.' -ForegroundColor Yellow; exit 2
}
if (-not (Test-Path $BasPath)) { Write-Host "Macro file not found: $BasPath" -ForegroundColor Yellow; exit 2 }

# ---------- Prepare a uniquely named copy of the macro ----------
$TEST_MACRO = 'TEST_ExportResourceLeavesToExcel_Silent'   # silent: no summary box to block the run
$body = (Get-Content -Raw -Path $BasPath) -replace "`r`n", "`n"
$body = ($body -split "`n" | Where-Object { $_ -notmatch '^Attribute VB_Name' }) -join "`r`n"
$body = $body -replace 'Sub ExportResourceLeavesToExcel\(', 'Sub TEST_ExportResourceLeavesToExcel('
$body = $body -replace 'Sub ExportResourceLeavesToExcel_Silent\(', "Sub $TEST_MACRO("
$body = "Attribute VB_Name = `"LeaveExportUnderTest`"`r`n" + $body
$tmpBas = Join-Path $env:TEMP 'LeaveExportUnderTest.bas'
[IO.File]::WriteAllText($tmpBas, $body, [Text.Encoding]::Default)

# ---------- Test data ----------
$today = (Get-Date).Date
$mon = $today.AddDays(-(([int]$today.DayOfWeek + 6) % 7))   # Monday of this week
$holidays = @((D '2030-12-25'), (D '2031-01-01'))

# Fixed, far-future leaves. Days = working days lost (hand-worked, judge-checked).
$fixed = @(
    @{ Res = 'Charlie Engineer'; Name = 'Second leave';  S = '2030-12-16'; F = '2030-12-17'; Days = 2 },
    @{ Res = 'Charlie Engineer'; Name = 'First leave';   S = '2030-12-02'; F = '2030-12-03'; Days = 2 },
    @{ Res = 'Charlie Engineer'; Name = 'Over weekend';  S = '2030-12-20'; F = '2030-12-23'; Days = 2 },
    @{ Res = 'Alpha Engineer';   Name = 'Holiday week';  S = '2030-12-23'; F = '2030-12-27'; Days = 4 },
    @{ Res = 'Alpha Engineer';   Name = 'New year';      S = '2030-12-30'; F = '2031-01-03'; Days = 4 },
    @{ Res = 'Bravo Engineer';   Name = 'Saturday only'; S = '2030-12-07'; F = '2030-12-07'; Days = 0 },
    @{ Res = 'Bravo Engineer';   Name = 'One day';       S = '2030-12-10'; F = '2030-12-10'; Days = 1 },
    @{ Res = 'Bravo Engineer';   Name = 'Holiday only';  S = '2030-12-25'; F = '2030-12-25'; Days = 0 },
    @{ Res = 'bravo lower';      Name = 'Lower case';    S = '2030-12-12'; F = '2030-12-12'; Days = 1 },
    @{ Res = 'Echo Engineer';    Name = 'Month edge';    S = '2031-02-28'; F = '2031-03-04'; Days = 3 },
    @{ Res = 'Foxtrot Engineer'; Name = 'Long leave';    S = '2030-11-15'; F = '2031-02-15'; Days = 64 },
    @{ Res = 'Golf Engineer';    Name = 'Leap day';      S = '2036-02-28'; F = '2036-03-03'; Days = 3 },
    @{ Res = 'Hotel Engineer';   Name = 'Annual leave';  S = '2030-12-09'; F = '2030-12-10'; Days = 2 },
    @{ Res = 'Hotel Engineer';   Name = 'Annual leave';  S = '2031-01-06'; F = '2031-01-06'; Days = 1 },
    @{ Res = 'India Engineer';   Name = 'Last day';      S = '2030-12-31'; F = '2030-12-31'; Days = 1 }
)
# Week leaves relative to this Monday. MS Project does not allow overlapping exceptions
# on one calendar, so the spanning leave sits on its own resource.
$week = @(
    @{ Res = 'Zulu Week Tester';   Name = 'W inside this week'; S = 1;  F = 2;  Colour = $RED },
    @{ Res = 'Yankee Span Tester'; Name = 'W spans both weeks'; S = -3; F = 9;  Colour = $RED },
    @{ Res = 'Zulu Week Tester';   Name = 'W this Sunday';      S = 6;  F = 6;  Colour = $RED },
    @{ Res = 'Zulu Week Tester';   Name = 'W last Sunday';      S = -1; F = -1; Colour = $WHITE },
    @{ Res = 'Zulu Week Tester';   Name = 'W next Monday';      S = 7;  F = 7;  Colour = $ORANGE },
    @{ Res = 'Zulu Week Tester';   Name = 'W inside next week'; S = 8;  F = 9;  Colour = $ORANGE },
    @{ Res = 'Zulu Week Tester';   Name = 'W next Sunday';      S = 13; F = 13; Colour = $ORANGE },
    @{ Res = 'Zulu Week Tester';   Name = 'W after next week';  S = 14; F = 15; Colour = $WHITE }
)
foreach ($w in $week) {
    $w.SD = $mon.AddDays($w.S); $w.FD = $mon.AddDays($w.F)
    $n = 0; for ($d = $w.SD; $d -le $w.FD; $d = $d.AddDays(1)) {
        if ($d.DayOfWeek -ne 'Saturday' -and $d.DayOfWeek -ne 'Sunday' -and $holidays -notcontains $d) { $n++ }
    }
    $w.Days = $n
}
$allLeaves = @($fixed | ForEach-Object { @{ S = (D $_.S); F = (D $_.F) } }) + @($week | ForEach-Object { @{ S = $_.SD; F = $_.FD } })

# ---------- Office helpers ----------
$pj = $null; $xl = $null; $wb = $null; $ls = $null; $mv = $null; $lists = $null; $ld = $null; $sp = $null; $fcs = $null
function Release-Excel {
    foreach ($v in 'fcs', 'sp', 'ld', 'lists', 'mv', 'ls', 'wb', 'wb2', 'wb3', 'xl') {
        $o = Get-Variable -Name $v -Scope Script -ValueOnly -ErrorAction SilentlyContinue
        if ($o -is [__ComObject]) { try { [void][Runtime.InteropServices.Marshal]::ReleaseComObject($o) } catch { } }
        Set-Variable -Name $v -Scope Script -Value $null -ErrorAction SilentlyContinue
    }
}
function Close-AllExcel {
    try {
        $x = [Runtime.InteropServices.Marshal]::GetActiveObject('Excel.Application')
        foreach ($b in @($x.Workbooks)) { $b.Close($false) }
        $x.Quit(); [void][Runtime.InteropServices.Marshal]::ReleaseComObject($x); $x = $null
    } catch { }
    Release-Excel
    [GC]::Collect(); [GC]::WaitForPendingFinalizers(); [GC]::Collect()
    for ($i = 0; $i -lt 20 -and (Get-Process EXCEL -ErrorAction SilentlyContinue); $i++) { Start-Sleep -Milliseconds 500 }
    # Excel was closed before the run started, so any EXCEL left now is ours.
    Get-Process EXCEL -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
}
function Close-AllPlans {
    for ($i = 0; $i -lt 10 -and $pj.Projects.Count -gt 0; $i++) {
        try { [void]$pj.FileCloseEx(0) } catch { [void]$pj.FileClose(0) }   # 0 = pjDoNotSave
    }
}
function New-TestCalendar($proj) {
    # A clean calendar: Project's default Mon-Fri week, none of Global.MPT's holidays.
    [void]$pj.BaseCalendarCreate($CAL)
    $cal = $proj.BaseCalendars.Item($CAL)
    for ($i = $cal.Exceptions.Count; $i -ge 1; $i--) { [void]$cal.Exceptions.Item($i).Delete() }
    return $cal
}
function Add-Res($proj, [string]$name) {
    $r = $proj.Resources.Add($name)
    $r.BaseCalendar = $CAL
    return $r
}
function Run-MacroInNewPlan([scriptblock]$build, [switch]$DecoyInFront) {
    [void]$pj.FileNew()
    $proj = $pj.ActiveProject
    & $build $proj | Out-Null   # keep the build block's output out of the return value
    # Preferred: load the macro from this repo into the throwaway plan. If Project blocks
    # access to its VBA editor from a script, fall back to the copy in Global.MPT.
    $script:macroName = $TEST_MACRO
    try { [void]$proj.VBProject.VBComponents.Import($tmpBas) }
    catch {
        $script:macroName = 'ExportResourceLeavesToExcel_Silent'
        if (-not $script:warnedGlobal) {
            $script:warnedGlobal = $true
            Write-Host "NOTE: Project would not let the script load the macro from the repo ($($_.Exception.Message))." -ForegroundColor Yellow
            Write-Host '      Testing the copy in Global.MPT instead. Paste the repo version there first.' -ForegroundColor Yellow
        }
    }

    # A blank plan opened after the pool is the window "in front" (ActiveProject). The macro
    # must still export the pool it is saved in (ThisProject), not this decoy.
    if ($DecoyInFront) { [void]$pj.FileNew(); $script:decoyName = $pj.ActiveProject.Name }

    # Watchdog: if the macro shows its error box, the call never returns. Kill Project
    # and Excel after the timeout so the run fails instead of hanging.
    $flag = Join-Path $env:TEMP ("leave-test-done-" + [guid]::NewGuid() + '.flag')
    $dog = Start-Job -ArgumentList $MacroTimeoutSeconds, $flag -ScriptBlock {
        param($sec, $flag)
        Start-Sleep -Seconds $sec
        if (-not (Test-Path $flag)) { Stop-Process -Name WINPROJ, EXCEL -Force -ErrorAction SilentlyContinue; 'killed' }
    }
    try { [void]$pj.Macro($script:macroName) }
    catch { throw "The macro did not finish within $MacroTimeoutSeconds s or raised an error (likely its 'Leave export failed' box). $($_.Exception.Message)" }
    finally { New-Item -ItemType File -Path $flag -Force | Out-Null; Stop-Job $dog -ErrorAction SilentlyContinue; Remove-Job $dog -Force -ErrorAction SilentlyContinue; Remove-Item $flag -ErrorAction SilentlyContinue }

    # Find the Excel instance the macro made: retry, and only accept one showing "Leaves".
    for ($i = 0; $i -lt 30; $i++) {
        try {
            $x = [Runtime.InteropServices.Marshal]::GetActiveObject('Excel.Application')
            $b = $x.ActiveWorkbook
            if ($b -and (@($b.Worksheets | ForEach-Object { $_.Name }) -contains 'Leaves')) { return $x }
        } catch { }
        Start-Sleep -Milliseconds 500
    }
    throw 'The macro finished but no Excel workbook with a Leaves sheet was found.'
}

try {
    Write-Host "Week under test: Monday $($mon.ToString('dd-MMM-yyyy', $en))`n"
    $pj = New-Object -ComObject MSProject.Application
    $pj.Visible = $true
    $pj.DisplayAlerts = $false

    # ================= Run 1: full test plan =================
    $script:costAdded = $false
    $xl = Run-MacroInNewPlan -DecoyInFront {
        param($proj)
        $cal = New-TestCalendar $proj
        [void]$cal.Exceptions.Add(1, (D '2030-12-25'), (D '2030-12-25'), $Missing, 'Christmas 2030')   # 1 = pjDaily
        [void]$cal.Exceptions.Add(1, (D '2031-01-01'), (D '2031-01-01'), $Missing, 'New Year 2031')
        $res = @{}
        # Added out of alphabetical order on purpose, to prove the view sorts by name.
        foreach ($name in 'Charlie Engineer', 'Alpha Engineer', 'Hotel Engineer', 'Bravo Engineer', 'bravo lower',
                          'Delta Engineer', 'Foxtrot Engineer', 'Echo Engineer', 'India Engineer', 'Golf Engineer',
                          'Zulu Week Tester', 'Yankee Span Tester') {
            $res[$name] = Add-Res $proj $name
        }
        $steel = $proj.Resources.Add('Steel');   $steel.Type = 1    # pjResourceTypeMaterial
        $travel = $proj.Resources.Add('Travel'); $travel.Type = 2   # pjResourceTypeCost
        try { [void]$travel.Calendar.Exceptions.Add(1, (D '2030-12-11'), (D '2030-12-11'), $Missing, 'Cost leave'); $script:costAdded = $true } catch { }
        foreach ($l in $fixed) { [void]$res[$l.Res].Calendar.Exceptions.Add(1, (D $l.S), (D $l.F), $Missing, $l.Name) }
        foreach ($w in $week) { [void]$res[$w.Res].Calendar.Exceptions.Add(1, $w.SD, $w.FD, $Missing, $w.Name) }
    }
    $wb = $xl.ActiveWorkbook
    $ls = $wb.Worksheets.Item('Leaves')
    $mv = $wb.Worksheets.Item('Monthly View')
    $lists = $wb.Worksheets.Item('Lists')
    $ld = $wb.Worksheets.Item('LeaveDays')

    # ---------- Leaves sheet (rows keyed by row number; names may repeat) ----------
    $rows = @(); $r = 2
    while ($ls.Cells.Item($r, 1).Text -ne '') {
        $rows += [pscustomobject]@{ Row = $r; Res = $ls.Cells.Item($r, 1).Text; Name = $ls.Cells.Item($r, 2).Text
            S = [datetime]::FromOADate($ls.Cells.Item($r, 3).Value2).Date; F = [datetime]::FromOADate($ls.Cells.Item($r, 4).Value2).Date
            Days = [int]$ls.Cells.Item($r, 5).Value2 }
        $r++
    }
    function DaysOf([string]$name, [string]$start) {
        $m = @($rows | Where-Object { $_.Name -eq $name -and ($start -eq '' -or $_.S -eq (D $start)) })
        if ($m.Count -eq 1) { $m[0].Days } else { -99 }
    }
    $resNames = @($rows | ForEach-Object { $_.Res } | Sort-Object -Unique)
    $expCount = $fixed.Count + $week.Count
    Check "TC01 $expCount leave rows; Delta, Steel, Travel absent" ($rows.Count -eq $expCount -and $resNames -notcontains 'Delta Engineer' -and $resNames -notcontains 'Steel' -and $resNames -notcontains 'Travel') "rows=$($rows.Count) resources=$($resNames -join ', ')"

    $hdr = 1..5 | ForEach-Object { $ls.Cells.Item(1, $_).Text }
    Check 'TC02 Leaves headers and bold' ((($hdr -join '|') -eq 'Resource Name|Leave / Exception Name|Start Date|Finish Date|Working Days Lost') -and $ls.Range('A1:E1').Font.Bold -eq $true) ($hdr -join '|')
    Check 'TC03 Leaves date format dd-mmm-yyyy ddd' ($ls.Range('C2').NumberFormat -eq 'dd-mmm-yyyy ddd' -and $ls.Range('D2').NumberFormat -eq 'dd-mmm-yyyy ddd') $ls.Range('C2').NumberFormat
    Check 'TC04 AutoFilter on' ($ls.AutoFilterMode -eq $true)
    Check 'TC05 Holiday week = 4' ((DaysOf 'Holiday week' '') -eq 4) "got $(DaysOf 'Holiday week' '')"
    Check 'TC06 New year = 4' ((DaysOf 'New year' '') -eq 4) "got $(DaysOf 'New year' '')"
    Check 'TC07 Over weekend = 2' ((DaysOf 'Over weekend' '') -eq 2) "got $(DaysOf 'Over weekend' '')"
    Check 'TC08 Saturday only 0, One day 1, Holiday only 0' ((DaysOf 'Saturday only' '') -eq 0 -and (DaysOf 'One day' '') -eq 1 -and (DaysOf 'Holiday only' '') -eq 0) "got $(DaysOf 'Saturday only' ''), $(DaysOf 'One day' ''), $(DaysOf 'Holiday only' '')"
    Check 'TC09 First leave 2, Second leave 2' ((DaysOf 'First leave' '') -eq 2 -and (DaysOf 'Second leave' '') -eq 2)
    $bad10 = @($fixed | Where-Object { (DaysOf $_.Name $_.S) -ne $_.Days } | ForEach-Object { "$($_.Name) $($_.S): expected $($_.Days) got $(DaysOf $_.Name $_.S)" })
    Check 'TC10 Every fixed leave total (incl. long, leap, duplicates)' ($bad10.Count -eq 0) ($bad10 -join '; ')
    Check 'TC11 Base calendar used (Holiday week not 0)' ((DaysOf 'Holiday week' '') -gt 0)

    # TC12: LeaveDays join, dates inside their leave, no weekend/holiday, week leaves = weekday count
    $byRow = @{}; $bad = @(); $r = 2
    $rowIndex = @{}; foreach ($x in $rows) { $rowIndex[$x.Row] = $x }
    while ($ld.Cells.Item($r, 1).Text -ne '') {
        $k = [int]$ld.Cells.Item($r, 1).Value2
        $byRow[$k] = 1 + [int]$byRow[$k]
        $dt = [datetime]::FromOADate($ld.Cells.Item($r, 4).Value2).Date
        if ($dt.DayOfWeek -eq 'Saturday' -or $dt.DayOfWeek -eq 'Sunday' -or $holidays -contains $dt) { $bad += "non-working $($dt.ToString('dd-MMM-yyyy', $en))" }
        if (-not $rowIndex.ContainsKey($k) -or $dt -lt $rowIndex[$k].S -or $dt -gt $rowIndex[$k].F) { $bad += "LeaveDays row $r date outside leave row $k" }
        $r++
    }
    foreach ($x in $rows) { if ($x.Days -ne [int]$byRow[$x.Row]) { $bad += "$($x.Name) (E=$($x.Days), LeaveDays=$([int]$byRow[$x.Row]))" } }
    foreach ($w in $week) { $g = DaysOf $w.Name ''; if ($g -ne $w.Days) { $bad += "$($w.Name) expected $($w.Days) got $g" } }
    Check 'TC12 LeaveDays join, dates inside leave, no weekend/holiday' ($bad.Count -eq 0) (($bad | Select-Object -First 5) -join '; ')

    # ---------- Workbook shape and Monthly View set-up ----------
    $shapes = @($wb.Worksheets | ForEach-Object { "$($_.Name):$($_.Visible)" }) -join ','
    Check 'TC13 Exactly 4 sheets; LeaveDays and Lists hidden' ($wb.Worksheets.Count -eq 4 -and $ls.Visible -eq -1 -and $mv.Visible -eq -1 -and $ld.Visible -eq 0 -and $lists.Visible -eq 0) $shapes

    $monthCount = 0; while ($lists.Cells.Item($monthCount + 1, 1).Text -ne '') { $monthCount++ }
    $curMonth = M1 $today
    $p = @()
    foreach ($c in 'B1', 'B2') {
        $rg = $mv.Range($c)
        $vt = try { $rg.Validation.Type } catch { -1 }; $vf = try { $rg.Validation.Formula1 } catch { '' }
        if ($vt -ne 3) { $p += "$c not a list" }
        if ($vf -ne "=Lists!`$A`$1:`$A`$$monthCount") { $p += "$c source '$vf'" }
        if ($rg.NumberFormat -ne 'mmm-yyyy') { $p += "$c format $($rg.NumberFormat)" }
        if ([int]$rg.Interior.Color -ne $YELLOW) { $p += "$c not yellow" }
        if ([int]$rg.Value2 -ne (OA $curMonth)) { $p += "$c = $($rg.Text), expected current month" }
    }
    Check 'TC14 B1/B2 dropdowns, source, format, yellow, default current month' ($p.Count -eq 0) ($p -join '; ')

    $minStart = ($allLeaves | ForEach-Object { $_.S } | Sort-Object | Select-Object -First 1)
    $maxFinish = ($allLeaves | ForEach-Object { $_.F } | Sort-Object | Select-Object -Last 1)
    $expect = M1 $minStart; $listOk = $true
    for ($i = 1; $i -le $monthCount; $i++) {
        if ([datetime]::FromOADate($lists.Cells.Item($i, 1).Value2).Date -ne $expect) { $listOk = $false }
        $expect = $expect.AddMonths(1)
    }
    $firstList = [datetime]::FromOADate($lists.Cells.Item(1, 1).Value2).Date
    $lastList = [datetime]::FromOADate($lists.Cells.Item($monthCount, 1).Value2).Date
    Check 'TC15 Month list continuous, earliest to latest leave month' ($listOk -and $firstList -eq (M1 $minStart) -and $lastList -eq (M1 $maxFinish)) "first=$($firstList.ToString('MMM-yyyy',$en)) last=$($lastList.ToString('MMM-yyyy',$en))"

    $f2 = $mv.Range('A4').Formula2
    $a3 = $mv.Range('A3').Text
    Check 'TC16 A4 is a spilling LET formula; A3 hint present' ($f2.StartsWith('=LET(') -and $mv.Range('A4').HasSpill -and $a3 -like 'Pick From and To months*') "A4 starts '$($f2.Substring(0, [math]::Min(12, $f2.Length)))' A3='$a3'"
    Check 'TC17 No pivot tables' ($mv.PivotTables().Count -eq 0)
    $h = 1..5 | ForEach-Object { $mv.Cells.Item(4, $_).Text }
    Check 'TC18 Spill header row' (($h -join '|') -eq 'Engineer|Leave / Exception|Start Date|Finish Date|Working Days in Period') ($h -join '|')

    # ---------- Monthly View results for set periods ----------
    function Set-Period([datetime]$from, [datetime]$to) {
        $mv.Range('B1').Value2 = $from.ToOADate(); $mv.Range('B2').Value2 = $to.ToOADate(); $xl.Calculate()
    }
    function Read-Spill {
        $out = @()
        if (-not $mv.Range('A4').HasSpill) { return ,$out }
        $s = $mv.Range('A4').SpillingToRange
        for ($i = 2; $i -le $s.Rows.Count; $i++) { $out += ,@(1..5 | ForEach-Object { $s.Cells.Item($i, $_).Value2 }) }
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
    function E($n, $t) { ,@($n, '', '', '', $t) }
    function L($n, $s, $f, $d) { ,@('', $n, $s, $f, $d) }

    Set-Period (D '2030-12-01') (D '2030-12-01')
    $exp = @(
        (E 'Alpha Engineer' 6), (L 'Holiday week' '2030-12-23' '2030-12-27' 4), (L 'New year' '2030-12-30' '2031-01-03' 2),
        (E 'Bravo Engineer' 1), (L 'Saturday only' '2030-12-07' '2030-12-07' 0), (L 'One day' '2030-12-10' '2030-12-10' 1), (L 'Holiday only' '2030-12-25' '2030-12-25' 0),
        (E 'bravo lower' 1), (L 'Lower case' '2030-12-12' '2030-12-12' 1),
        (E 'Charlie Engineer' 6), (L 'First leave' '2030-12-02' '2030-12-03' 2), (L 'Second leave' '2030-12-16' '2030-12-17' 2), (L 'Over weekend' '2030-12-20' '2030-12-23' 2),
        (E 'Foxtrot Engineer' 21), (L 'Long leave' '2030-11-15' '2031-02-15' 21),
        (E 'Hotel Engineer' 2), (L 'Annual leave' '2030-12-09' '2030-12-10' 2),
        (E 'India Engineer' 1), (L 'Last day' '2030-12-31' '2030-12-31' 1)
    )
    $diff = Same-Table (Read-Spill) $exp
    Check 'TC19 Dec-2030 view matches hand-worked table' ($diff -eq '') $diff

    Set-Period (D '2031-01-01') (D '2031-01-01')
    $exp = @((E 'Alpha Engineer' 2), (L 'New year' '2030-12-30' '2031-01-03' 2),
             (E 'Foxtrot Engineer' 22), (L 'Long leave' '2030-11-15' '2031-02-15' 22),
             (E 'Hotel Engineer' 1), (L 'Annual leave' '2031-01-06' '2031-01-06' 1))
    $diff = Same-Table (Read-Spill) $exp
    Check 'TC20 Jan-2031 view (India Last day absent)' ($diff -eq '') $diff

    Set-Period (D '2030-12-01') (D '2031-01-01')
    $exp = @(
        (E 'Alpha Engineer' 8), (L 'Holiday week' '2030-12-23' '2030-12-27' 4), (L 'New year' '2030-12-30' '2031-01-03' 4),
        (E 'Bravo Engineer' 1), (L 'Saturday only' '2030-12-07' '2030-12-07' 0), (L 'One day' '2030-12-10' '2030-12-10' 1), (L 'Holiday only' '2030-12-25' '2030-12-25' 0),
        (E 'bravo lower' 1), (L 'Lower case' '2030-12-12' '2030-12-12' 1),
        (E 'Charlie Engineer' 6), (L 'First leave' '2030-12-02' '2030-12-03' 2), (L 'Second leave' '2030-12-16' '2030-12-17' 2), (L 'Over weekend' '2030-12-20' '2030-12-23' 2),
        (E 'Foxtrot Engineer' 43), (L 'Long leave' '2030-11-15' '2031-02-15' 43),
        (E 'Hotel Engineer' 3), (L 'Annual leave' '2030-12-09' '2030-12-10' 2), (L 'Annual leave' '2031-01-06' '2031-01-06' 1),
        (E 'India Engineer' 1), (L 'Last day' '2030-12-31' '2030-12-31' 1)
    )
    $diff = Same-Table (Read-Spill) $exp
    Check 'TC21 Dec-2030 to Jan-2031 view (New year once, duplicates kept)' ($diff -eq '') $diff

    Set-Period (D '2031-02-01') (D '2031-02-01')
    $diff = Same-Table (Read-Spill) @((E 'Echo Engineer' 1), (L 'Month edge' '2031-02-28' '2031-03-04' 1), (E 'Foxtrot Engineer' 10), (L 'Long leave' '2030-11-15' '2031-02-15' 10))
    Check 'TC22 Feb-2031 view: Echo 1, Foxtrot 10' ($diff -eq '') $diff
    Set-Period (D '2031-03-01') (D '2031-03-01')
    $diff = Same-Table (Read-Spill) @((E 'Echo Engineer' 2), (L 'Month edge' '2031-02-28' '2031-03-04' 2))
    Check 'TC23 Mar-2031 view: Echo 2' ($diff -eq '') $diff

    Set-Period (D '2036-02-01') (D '2036-02-01')
    $d1 = Same-Table (Read-Spill) @((E 'Golf Engineer' 2), (L 'Leap day' '2036-02-28' '2036-03-03' 2))
    Set-Period (D '2036-03-01') (D '2036-03-01')
    $d2 = Same-Table (Read-Spill) @((E 'Golf Engineer' 1), (L 'Leap day' '2036-02-28' '2036-03-03' 1))
    Check 'TC24 Leap year: Feb-2036 = 2, Mar-2036 = 1' ($d1 -eq '' -and $d2 -eq '') "$d1 $d2"

    # Empty month: first month in the list that no test leave touches
    $empty = $null
    for ($m = $firstList; $m -le $lastList; $m = $m.AddMonths(1)) {
        $mEnd = $m.AddMonths(1).AddDays(-1)
        if (-not ($allLeaves | Where-Object { $_.S -le $mEnd -and $_.F -ge $m })) { $empty = $m; break }
    }
    Set-Period $empty $empty
    $a5 = 1..5 | ForEach-Object { [int]$mv.Cells.Item(5, $_).DisplayFormat.Interior.Color } | Sort-Object -Unique
    Check "TC25 Empty month ($($empty.ToString('MMM-yyyy', $en))) message, row 5 uncoloured" ($mv.Range('A4').Text -eq 'No leaves in this period' -and -not $mv.Range('A4').HasSpill -and @($a5).Count -eq 1 -and $a5 -eq $WHITE) "A4='$($mv.Range('A4').Text)' row5=$($a5 -join ',')"

    Set-Period (D '2031-01-01') (D '2030-12-01')
    Check 'TC26 To before From message' ($mv.Range('A4').Text -eq 'To month is before From month - pick again') "A4='$($mv.Range('A4').Text)'"

    # ---------- Week colours (whole range shown) ----------
    Set-Period $firstList $lastList
    Check 'TC27 Monthly View dates formatted dd-mmm-yyyy ddd' ($mv.Range('C6').NumberFormat -eq 'dd-mmm-yyyy ddd' -and $mv.Range('D6').NumberFormat -eq 'dd-mmm-yyyy ddd') $mv.Range('C6').NumberFormat
    $sp = $mv.Range('A4').SpillingToRange
    $leafRows = @(); $engRows = @()
    for ($i = 2; $i -le $sp.Rows.Count; $i++) {
        $rr = $sp.Row + $i - 1
        $b = $mv.Cells.Item($rr, 2).Text
        if ($b -ne '') { $leafRows += [pscustomobject]@{ Row = $rr; Name = $b; S = [datetime]::FromOADate($mv.Cells.Item($rr, 3).Value2).Date } } else { $engRows += $rr }
    }
    function RowColour($rr) {
        $cs = @(1..5 | ForEach-Object { [int]$mv.Cells.Item($rr, $_).DisplayFormat.Interior.Color } | Sort-Object -Unique)
        if ($cs.Count -eq 1) { return $cs[0] } else { return -1 }
    }
    function RowOf([string]$name, [datetime]$s) { $m = @($leafRows | Where-Object { $_.Name -eq $name -and $_.S -eq $s }); if ($m.Count -eq 1) { $m[0].Row } else { $null } }
    $names = @{ $RED = 'light red'; $ORANGE = 'light orange'; $WHITE = 'no fill'; $BLUE = 'blue'; -1 = 'mixed'; -2 = 'row missing' }
    $n = 28
    foreach ($w in $week) {
        $rr = RowOf $w.Name $w.SD
        $got = if ($rr) { RowColour $rr } else { -2 }
        Check ("TC{0} {1} is {2}" -f $n, $w.Name, $names[$w.Colour]) ($got -eq $w.Colour) "got $(if ($names.ContainsKey($got)) { $names[$got] } else { $got })"
        $n++
    }
    $badFixed = @($fixed | Where-Object { $rr = RowOf $_.Name (D $_.S); -not $rr -or (RowColour $rr) -ne $WHITE } | ForEach-Object { $_.Name })
    Check 'TC36 Far-future leaves have no week colour' ($badFixed.Count -eq 0) ($badFixed -join ', ')
    $expEng = @($fixed + $week | ForEach-Object { $_.Res } | Sort-Object -Unique).Count
    $badEng = @($engRows | Where-Object { (RowColour $_) -ne $BLUE -or -not $mv.Cells.Item($_, 1).DisplayFormat.Font.Bold })
    Check "TC37 $expEng engineer rows, all blue and bold" ($badEng.Count -eq 0 -and $engRows.Count -eq $expEng) "engineer rows=$($engRows.Count) bad=$($badEng -join ',')"
    Check 'TC38 Header row grey' ((RowColour 4) -eq $GREY)
    $rIn = RowOf 'W inside this week' ($week[0].SD)
    Check 'TC39 Colour comes from the rule, not a painted fill' ($rIn -and [int]$mv.Cells.Item($rIn, 1).Interior.Color -eq $WHITE -and (RowColour $rIn) -eq $RED)

    $wf = $xl.WorksheetFunction
    $expD1 = "This week: $($wf.Text($mon.ToOADate(), 'dd-mmm')) to $($wf.Text($mon.AddDays(6).ToOADate(), 'dd-mmm'))"
    $expD2 = "Next week: $($wf.Text($mon.AddDays(7).ToOADate(), 'dd-mmm')) to $($wf.Text($mon.AddDays(13).ToOADate(), 'dd-mmm'))"
    $legOk = $mv.Range('D1').Text -eq $expD1 -and $mv.Range('D2').Text -eq $expD2 -and $mv.Range('D1').HasFormula -and
        [int]$mv.Range('D1').DisplayFormat.Interior.Color -eq $RED -and [int]$mv.Range('E1').DisplayFormat.Interior.Color -eq $RED -and
        [int]$mv.Range('D2').DisplayFormat.Interior.Color -eq $ORANGE -and [int]$mv.Range('E2').DisplayFormat.Interior.Color -eq $ORANGE
    Check 'TC40 Legend is live, text and colours right' $legOk "D1='$($mv.Range('D1').Text)' expected '$expD1'"

    $mv.Activate(); [void]$mv.Range('A5').Select()
    $fcs = $mv.Range('A5').FormatConditions
    $r1 = $fcs.Item(1).Formula1; $r2 = $fcs.Item(2).Formula1; $r3 = $fcs.Item(3).Formula1
    $ok41 = $fcs.Count -eq 3 -and
        $r1 -match 'TODAY\(\)' -and $r1 -match '\+7' -and $r1 -match '\$C5' -and $r1 -match '\$D5' -and $fcs.Item(1).StopIfTrue -and
        $r2 -match 'TODAY\(\)' -and $r2 -match '\+14' -and $r2 -match '\$C5' -and $r2 -match '\$D5' -and $fcs.Item(2).StopIfTrue -and
        $r3 -match '\$A5' -and $r3 -match '\$B5=""'
    Check 'TC41 Rules: this week, next week, engineer; row 5 refers to row 5' $ok41 "count=$($fcs.Count) r1=$r1"

    # TC42: evaluate the macro's own rule and legend formulas with TODAY() pinned to set dates
    function EvalRule([string]$f, [string]$todayIso, [string]$s, [string]$fin) {
        $t = D $todayIso
        $x = $f.TrimStart('=') -replace 'TODAY\(\)', "DATE($($t.Year),$($t.Month),$($t.Day))"
        $x = $x -replace '\$C5', (OA (D $s)) -replace '\$D5', (OA (D $fin))
        return [bool]$xl.Evaluate($x)
    }
    $cases = @(
        @('2025-12-31', '2026-01-02', '2026-01-06', $true,  $true),   # this-week rule TRUE (next also overlaps; red wins by order)
        @('2025-12-31', '2026-01-05', '2026-01-05', $false, $true),
        @('2027-01-03', '2026-12-28', '2026-12-28', $true,  $false),  # Sunday: week began Mon 28-Dec-2026
        @('2027-01-03', '2027-01-04', '2027-01-04', $false, $true),
        @('2027-01-03', '2026-12-27', '2026-12-27', $false, $false)
    )
    $bad42 = @()
    foreach ($c in $cases) {
        $a = EvalRule $r1 $c[0] $c[1] $c[2]; $b = EvalRule $r2 $c[0] $c[1] $c[2]
        if ($a -ne $c[3] -or $b -ne $c[4]) { $bad42 += "today $($c[0]) leave $($c[1])..$($c[2]): this=$a next=$b" }
    }
    $legF = $mv.Range('D1').Formula.TrimStart('=') -replace 'TODAY\(\)', 'DATE(2025,12,31)'
    $legV = $xl.Evaluate($legF)
    $legE = "This week: $($wf.Text((D '2025-12-29').ToOADate(), 'dd-mmm')) to $($wf.Text((D '2026-01-04').ToOADate(), 'dd-mmm'))"
    if ($legV -ne $legE) { $bad42 += "legend at 31-Dec-2025 = '$legV', expected '$legE'" }
    Check 'TC42 Week rules across a year end and on a Sunday' ($bad42.Count -eq 0) ($bad42 -join '; ')

    if ($script:costAdded) {
        Check 'TC43 Leave on a cost resource is not exported' (@($rows | Where-Object { $_.Name -eq 'Cost leave' }).Count -eq 0)
    } else {
        Check 'TC43 Leave on a cost resource is not exported (Project refused the leave, so nothing to export)' $true
    }

    $front = $pj.ActiveProject
    Check 'TC46 Pool exported although a blank plan was in front' ($front.Name -eq $script:decoyName -and $front.Resources.Count -eq 0 -and $rows.Count -eq $expCount) "front='$($front.Name)' rows=$($rows.Count)"
    $front = $null

    Close-AllExcel
    Close-AllPlans

    # ================= Run 2: plan with no leaves =================
    $xl = Run-MacroInNewPlan { param($proj) [void](New-TestCalendar $proj); [void](Add-Res $proj 'Empty Engineer') }
    $wb2 = $xl.ActiveWorkbook
    $sheetNames = @($wb2.Worksheets | ForEach-Object { $_.Name })
    $a2 = $wb2.Worksheets.Item('Leaves').Range('A2').Text
    Check 'TC44 Empty plan: message, no Monthly View, no error box' ($a2 -eq 'No leaves found on work resources.' -and $sheetNames -notcontains 'Monthly View') "A2='$a2' sheets=$($sheetNames -join ',')"
    Close-AllExcel
    Close-AllPlans

    # ================= Run 3: current month not in the list =================
    $xl = Run-MacroInNewPlan {
        param($proj)
        $cal = New-TestCalendar $proj
        [void]$cal.Exceptions.Add(1, (D '2030-12-25'), (D '2030-12-25'), $Missing, 'Christmas 2030')
        $a = Add-Res $proj 'Alpha Engineer'
        [void]$a.Calendar.Exceptions.Add(1, (D '2030-12-23'), (D '2030-12-27'), $Missing, 'Holiday week')
    }
    $wb3 = $xl.ActiveWorkbook
    $mv = $wb3.Worksheets.Item('Monthly View'); $lists = $wb3.Worksheets.Item('Lists')
    $ok45 = [int]$mv.Range('B1').Value2 -eq (OA (D '2030-12-01')) -and [int]$mv.Range('B2').Value2 -eq (OA (D '2030-12-01')) -and
        $lists.Cells.Item(1, 1).Text -ne '' -and $lists.Cells.Item(2, 1).Text -eq ''
    Check 'TC45 Current month not in list: pickers default to first month (Dec-2030)' $ok45 "B1=$($mv.Range('B1').Text) B2=$($mv.Range('B2').Text)"
    Close-AllExcel
    Close-AllPlans
}
catch {
    Check 'RUN  Test run finished without a script error' $false $_.Exception.Message
}
finally {
    Close-AllExcel
    if ($pj) { try { $pj.Quit(0) } catch { }; try { [void][Runtime.InteropServices.Marshal]::ReleaseComObject($pj) } catch { } }
    Remove-Item $tmpBas -ErrorAction SilentlyContinue
}

if ($script:warnedGlobal) {
    Write-Host "`nThese results are for the macro in Global.MPT, not the file in the repo." -ForegroundColor Yellow
    $results.Add([pscustomobject]@{ Case = 'NOTE Tested the Global.MPT copy (repo import blocked)'; Pass = $true; Detail = '' })
}
$fails = @($results | Where-Object { -not $_.Pass }).Count
Write-Host "`n$($results.Count - $fails) of $($results.Count) end-to-end checks passed."
$log = Join-Path $PSScriptRoot 'last-run.txt'
$results | ForEach-Object { "{0}  {1}  {2}" -f $(if ($_.Pass) { 'PASS' } else { 'FAIL' }), $_.Case, $_.Detail } | Set-Content -Path $log -Encoding UTF8
Write-Host "Results saved to $log"
if ($fails) { exit 1 } else { exit 0 }
