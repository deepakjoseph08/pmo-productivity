# Leave export macro - test cases and expected answers

Status: DRAFT - expected answers worked out by hand, not yet reviewed by the judge
agent or signed off by Deepak. Each case names the requirements (R#) it proves; see
`REQUIREMENTS.md`.

Two scripts run these cases:

- `static_checks.py` - reads the macro text only. Runs on GitHub for every pull request
  and on any PC with Python. Cases SC01-SC10.
- `Run-LeaveExportTests.ps1` - runs on a Windows PC with MS Project desktop and Excel 365.
  Builds a throwaway plan, runs the real macro from this repo, reads the Excel it makes,
  and checks every case below. Cases TC01-TC40.

## Test plan the PowerShell script builds (fixed part, far-future dates)

Far-future dates (2030-2031) are used so the fixed cases never collide with "this week"
or "next week" whenever the suite runs.

Base calendar "Standard" (Mon-Fri working) with two public holidays added:
**Wed 25-Dec-2030** and **Wed 01-Jan-2031**.

Resources are added in this order (not alphabetical, to prove sorting):

| Resource | Type | Leave name | Start | Finish | Working days lost | Why |
|---|---|---|---|---|---|---|
| Charlie Engineer | Work | Second leave | Mon 16-Dec-2030 | Tue 17-Dec-2030 | 2 | sort by start |
| Charlie Engineer | Work | First leave | Mon 02-Dec-2030 | Tue 03-Dec-2030 | 2 | sort by start |
| Charlie Engineer | Work | Over weekend | Fri 20-Dec-2030 | Mon 23-Dec-2030 | 2 | weekend skipped |
| Alpha Engineer | Work | Holiday week | Mon 23-Dec-2030 | Fri 27-Dec-2030 | 4 | 25-Dec holiday skipped |
| Alpha Engineer | Work | New year | Mon 30-Dec-2030 | Fri 03-Jan-2031 | 4 | cross-month + 01-Jan holiday |
| Bravo Engineer | Work | Saturday only | Sat 07-Dec-2030 | Sat 07-Dec-2030 | 0 | weekend single day |
| Bravo Engineer | Work | One day | Tue 10-Dec-2030 | Tue 10-Dec-2030 | 1 | single working day |
| Bravo Engineer | Work | Holiday only | Wed 25-Dec-2030 | Wed 25-Dec-2030 | 0 | holiday single day |
| Delta Engineer | Work | (none) | | | | work resource, no leave |
| Steel | Material | (none - material has no calendar) | | | | skipped |
| Travel | Cost | (none) | | | | skipped |

## Test plan, week part (dates relative to the run day)

`Mon` = Monday of the week the suite runs in. Resource **Zulu Week Tester** (Work), so it
sorts last. No public holidays are added near these dates.

| Leave name | Start | Finish | Expected colour | Why |
|---|---|---|---|---|
| W inside this week | Mon+1 | Mon+2 | light red | R22 |
| W spans both weeks | Mon-3 | Mon+9 | light red | R24, R25 |
| W this Sunday | Mon+6 | Mon+6 | light red | boundary, end of this week |
| W last Sunday | Mon-1 | Mon-1 | none | boundary, before this week |
| W next Monday | Mon+7 | Mon+7 | light orange | boundary, start of next week |
| W inside next week | Mon+8 | Mon+9 | light orange | R23 |
| W next Sunday | Mon+13 | Mon+13 | light orange | boundary, end of next week |
| W after next week | Mon+14 | Mon+15 | none | R26 |

## Cases checked by `Run-LeaveExportTests.ps1`

### Leaves sheet

- **TC01** (R1, R2) Leaves has exactly 16 data rows (8 fixed + 8 week); no row for Delta,
  Steel or Travel.
- **TC02** (R3) A1:E1 = Resource Name, Leave / Exception Name, Start Date, Finish Date,
  Working Days Lost; A1:E1 bold.
- **TC03** (R4) C2 and D2 number format = `dd-mmm-yyyy ddd`.
- **TC04** (R5) AutoFilter is on for Leaves.
- **TC05** (R7, R9) Holiday week = 4.
- **TC06** (R7, R9, R16) New year = 4.
- **TC07** (R7) Over weekend = 2.
- **TC08** (R10) Saturday only = 0, One day = 1, Holiday only = 0.
- **TC09** (R7) First leave = 2, Second leave = 2.
- **TC10** (R12) For every Leaves row, the number of LeaveDays rows whose col A = that row
  number equals its Working Days Lost; every LeaveDays date is a weekday and is not
  25-Dec-2030 or 01-Jan-2031.
- **TC11** (R8) Holiday week is 4 (not 0), which proves the base calendar was used, not
  the resource calendar.

### Monthly View - set-up and month pickers

- **TC12** (R13) B1 and B2 have a list dropdown; B1 = B2 = 1st of the current month
  (the current month is in the list because of the week leaves).
- **TC13** (R13) Hidden Lists sheet runs month by month from the earliest leave month to
  Jan-2031 with no gaps.
- **TC14** (R20) A4 holds a formula starting `=LET(` and it spills (A4.HasSpill = True).
- **TC15** (R34) Monthly View has no pivot tables.

### Monthly View - results for set periods (script sets B1/B2, recalculates)

- **TC16** (R14, R15, R16, R17, R21) From = To = Dec-2030. Expected spill, top to bottom:

  | Engineer | Leave | Start | Finish | Days |
  |---|---|---|---|---|
  | Alpha Engineer | | | | 6 |
  | | Holiday week | 23-Dec-2030 | 27-Dec-2030 | 4 |
  | | New year | 30-Dec-2030 | 03-Jan-2031 | 2 |
  | Bravo Engineer | | | | 1 |
  | | Saturday only | 07-Dec-2030 | 07-Dec-2030 | 0 |
  | | One day | 10-Dec-2030 | 10-Dec-2030 | 1 |
  | | Holiday only | 25-Dec-2030 | 25-Dec-2030 | 0 |
  | Charlie Engineer | | | | 6 |
  | | First leave | 02-Dec-2030 | 03-Dec-2030 | 2 |
  | | Second leave | 16-Dec-2030 | 17-Dec-2030 | 2 |
  | | Over weekend | 20-Dec-2030 | 23-Dec-2030 | 2 |

- **TC17** (R16) From = To = Jan-2031: Alpha Engineer total 2; one row New year, 2.
- **TC18** (R16, R17) From Dec-2030 to Jan-2031: Alpha total 8 (Holiday week 4,
  New year 4); Bravo 1; Charlie 6; New year appears once, not twice.
- **TC19** (R18) From = To = a month with no leaves (Jun-2028): A4 shows
  "No leaves in this period" and nothing else spills.
- **TC20** (R19) From Jan-2031, To Dec-2030: A4 shows
  "To month is before From month - pick again".

### Monthly View - week colours (script sets From = first list month, To = last)

- **TC21** (R22) "W inside this week" row A:E is light red (RGB 255,199,206).
- **TC22** (R24, R25) "W spans both weeks" row is light red.
- **TC23** (R22) "W this Sunday" row is light red.
- **TC24** (R26) "W last Sunday" row has no week colour.
- **TC25** (R23) "W next Monday" row is light orange (RGB 255,224,178).
- **TC26** (R23) "W inside next week" row is light orange.
- **TC27** (R23) "W next Sunday" row is light orange.
- **TC28** (R26) "W after next week" row has no week colour.
- **TC29** (R26) All 8 fixed 2030-2031 leave rows have no week colour.
- **TC30** (R27) Every engineer row is blue (RGB 221,235,247) and bold, never red/orange.
- **TC31** (R27) Header row A4:E4 stays grey (RGB 217,217,217).
- **TC32** (R29) D1 = "This week: <Mon dd-mmm> to <Mon+6 dd-mmm>", D2 = "Next week:
  <Mon+7> to <Mon+13>"; D1:E1 light red, D2:E2 light orange.
- **TC33** (R28) Rule check: the two week rules on A5:E2000 use TODAY() and come before
  the engineer-row rule, both with Stop If True.

### Empty plan (second run)

- **TC34** (R6) A plan with one work resource and no leaves: macro finishes without an
  error box; Leaves A2 = "No leaves found on work resources."; no Monthly View sheet.

## Cases checked by `static_checks.py` (no Office needed)

- **SC01** (R30) No `New Excel.` and no early-bound `As Excel.` types; Excel made with
  `CreateObject("Excel.Application")`.
- **SC02** (R31) `On Error Resume Next` appears exactly twice: once before `.Formula2`,
  once inside `GetBaseCalendar`.
- **SC03** (R20) The Monthly View formula is written with `.Formula2`, never `.Formula =`
  on A4.
- **SC04** (R32) The built formula string (rebuilt from the VBA lines) has balanced
  brackets, never closes more than it opened, and quotes are balanced.
- **SC05** (R32) The closing comment lists as many functions as there are `)` in the
  final closing line.
- **SC06** (R33) No `.Sort` call on the Leaves sheet.
- **SC07** (R34) No `InputBox`, no `PivotTable`, no `PivotCaches`.
- **SC08** (R22, R23) Week rule colours are RGB(255, 199, 206) and RGB(255, 224, 178).
- **SC09** (R24, R33) Week rules are added before the engineer-row rule, each with
  `.StopIfTrue = True`.
- **SC10** (R22, R23) Week rules use `TODAY()-WEEKDAY(TODAY(),2)` with offsets
  +1/+7 (this week) and +8/+14 (next week).
