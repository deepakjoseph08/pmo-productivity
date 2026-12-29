# Leave export macro - test cases and expected answers

Status: **GOLD STANDARD** for TC01-TC56 / SC01-SC16 (TC48-TC59 rewritten 10-Dec-2026 for the 3 coming-up tabs, see below) (TC01-TC46 / SC01-SC14 signed off by Deepak
on 08-Dec-2026; TC47-TC55 / SC15-SC16 for the quick view signed off by him the same evening). Expected answers were
worked by hand, recomputed independently by a judge agent, and matched by real MS Project +
Excel 365 on Deepak's PC (last run 08-Dec-2026 at commit 6155a8e with the built window:
55 of 55, exit code 0; quick checks 16 of 16). 10-Dec-2026: quick view changed to "today + coming
up 7 days" at Deepak's request; TC49, TC51-TC53 updated and TC56 added; PC run 10-Dec-2026 at commit a8966cd: 56 of 56, exit code 0. Later 10-Dec-2026: coming-up table split into 3 tabs (Next 7 days, Week after, Rest of month) at Deepak's request; quick-view cases now TC48-TC59, so the full run is 59 checks; PC run 10-Dec-2026 at commit 468b867 with the rebuilt window: 59 of 59, exit code 0. Later 10-Dec-2026: cleaner look at Deepak's request (button-style tabs, striped rows with grid lines, navy palette); TC52/TC55/TC56 now read the drawn cells and TC60 checks the look, so the full run is 60 checks; PC run 10-Dec-2026 at commit 28f3331 (+ build fix) with the rebuilt navy window: 60 of 60, exit code 0. Then all colours moved to one COLOURS list in the window code (no rebuild to recolour); TC61 and quick check SC17 added, so the full run is 61 checks and 17 quick checks; PC run 10-Dec-2026 at commit 9fedc0c with the rebuilt window: 61 of 61, exit code 0. Rerun both scripts after ANY change to the macro; change an expected answer only
with Deepak's agreement.

Each case names the requirements (R#) it proves; see `REQUIREMENTS.md`.

| Script | Where it runs | Cases |
|---|---|---|
| `static_checks.py` | GitHub, on every pull request; any PC with Python | SC01-SC16 |
| `Run-LeaveExportTests.ps1` | Windows PC with MS Project desktop + Excel 365 | TC01-TC55 |

## Test plan the PowerShell script builds (fixed part, far-future dates)

Far-future dates are used so these leaves never fall in "this week" or "next week".

A clean test calendar **LeaveTestCal** (Project's default Mon-Fri week, none of Global.MPT's
company holidays) with two public holidays: **Wed 25-Dec-2030** and **Wed 01-Jan-2031**.
Every test resource uses it.

| Resource | Leave name | Start | Finish | Working days lost | Proves |
|---|---|---|---|---|---|
| Charlie Engineer | Second leave | Mon 16-Dec-2030 | Tue 17-Dec-2030 | 2 | sort by start |
| Charlie Engineer | First leave | Mon 02-Dec-2030 | Tue 03-Dec-2030 | 2 | sort by start |
| Charlie Engineer | Over weekend | Fri 20-Dec-2030 | Mon 23-Dec-2030 | 2 | weekend skipped |
| Alpha Engineer | Holiday week | Mon 23-Dec-2030 | Fri 27-Dec-2030 | 4 | holiday skipped |
| Alpha Engineer | New year | Mon 30-Dec-2030 | Fri 03-Jan-2031 | 4 (Dec 2, Jan 2) | cross-month + holiday |
| Bravo Engineer | Saturday only | Sat 07-Dec-2030 | Sat 07-Dec-2030 | 0 | weekend day |
| Bravo Engineer | One day | Tue 10-Dec-2030 | Tue 10-Dec-2030 | 1 | single day |
| Bravo Engineer | Holiday only | Wed 25-Dec-2030 | Wed 25-Dec-2030 | 0 | holiday day |
| bravo lower | Lower case | Thu 12-Dec-2030 | Thu 12-Dec-2030 | 1 | case-insensitive name sort |
| Echo Engineer | Month edge | Fri 28-Feb-2031 | Tue 04-Mar-2031 | 3 (Feb 1, Mar 2) | split into otherwise empty months |
| Foxtrot Engineer | Long leave | Fri 15-Nov-2030 | Sat 15-Feb-2031 | 64 (Nov 11, Dec 21, Jan 22, Feb 10) | multi-month |
| Golf Engineer | Leap day | Thu 28-Feb-2036 | Mon 03-Mar-2036 | 3 (Feb 2, Mar 1) | 29-Feb counted |
| Hotel Engineer | Annual leave | Mon 09-Dec-2030 | Tue 10-Dec-2030 | 2 | duplicate names |
| Hotel Engineer | Annual leave | Mon 06-Jan-2031 | Mon 06-Jan-2031 | 1 | duplicate names |
| India Engineer | Last day | Tue 31-Dec-2030 | Tue 31-Dec-2030 | 1 | month's last day only |
| Delta Engineer | (none) | | | | work resource, no leave |
| Steel (Material) | (none) | | | | skipped |
| Travel (Cost) | Cost leave, 11-Dec-2030, if Project allows | | | | skipped |

Resources are added out of alphabetical order on purpose.

## Test plan, week part (dates relative to the run day)

`Mon` = Monday of the week the suite runs in. No holidays near these dates. MS Project does
not allow overlapping exceptions on one calendar, so the spanning leave has its own resource.

| Resource | Leave name | Start | Finish | Expected colour |
|---|---|---|---|---|
| Zulu Week Tester | W inside this week | Mon+1 | Mon+2 | light red |
| Yankee Span Tester | W spans both weeks | Mon-3 | Mon+9 | light red |
| Zulu Week Tester | W this Sunday | Mon+6 | Mon+6 | light red |
| Zulu Week Tester | W last Sunday | Mon-1 | Mon-1 | none |
| Zulu Week Tester | W next Monday | Mon+7 | Mon+7 | light orange |
| Zulu Week Tester | W inside next week | Mon+8 | Mon+9 | light orange |
| Zulu Week Tester | W next Sunday | Mon+13 | Mon+13 | light orange |
| Zulu Week Tester | W after next week | Mon+14 | Mon+15 | none |

## Run 1 - full plan

### Leaves sheet
- **TC01** (R1, R2) 23 rows (15 fixed + 8 week); Delta, Steel, Travel absent.
- **TC02** (R3) Headers Resource Name, Leave / Exception Name, Start Date, Finish Date, Working Days Lost; bold.
- **TC03** (R4) C2, D2 formatted `dd-mmm-yyyy ddd`.
- **TC04** (R5) AutoFilter on.
- **TC05** (R7, R9) Holiday week = 4.
- **TC06** (R7, R9) New year = 4.
- **TC07** (R7) Over weekend = 2.
- **TC08** (R10) Saturday only 0, One day 1, Holiday only 0.
- **TC09** (R7) First leave 2, Second leave 2.
- **TC10** (R7, R39) Every fixed leave matches the table above (includes 64, leap day 3, both Annual leave rows).
- **TC11** (R8) Holiday week is not 0 (base calendar used, not the resource calendar).
- **TC12** (R12) LeaveDays: count per Leaves row = its days; every date is a weekday, not a holiday, and inside its own leave's Start..Finish; week leaves = their weekday count.

### Workbook shape and Monthly View set-up
- **TC13** (R38) Exactly 4 sheets; LeaveDays and Lists hidden.
- **TC14** (R13, R36) B1 and B2: list dropdown, source `=Lists!$A$1:$A$<n>`, `mmm-yyyy`, light yellow, both = current month.
- **TC15** (R13) Lists runs month by month from the earliest to the latest leave month (Mar-2036) with no gaps.
- **TC16** (R20, R37) A4 is a `=LET(` formula that spills; A3 hint present.
- **TC17** (R34) No pivot tables.
- **TC18** (R15) Spill header: Engineer | Leave / Exception | Start Date | Finish Date | Working Days in Period.

### Monthly View results (script sets B1/B2 and recalculates; R14-R17, R21)
- **TC19** Dec-2030: Alpha 6 (Holiday week 4, New year 2); Bravo Engineer 1 (Saturday only 0, One day 1, Holiday only 0); bravo lower 1; Charlie 6 (First 2, Second 2, Over weekend 2); Foxtrot 21; Hotel 2 (Annual leave 09-Dec, 2); India 1. In that order.
- **TC20** Jan-2031: Alpha 2 (New year 2); Foxtrot 22; Hotel 1 (Annual leave 06-Jan, 1). India absent.
- **TC21** Dec-2030 to Jan-2031: Alpha 8 (4, 4); Bravo 1; bravo lower 1; Charlie 6; Foxtrot 43; Hotel 3 (two Annual leave rows, 2 and 1); India 1. New year shown once.
- **TC22** Feb-2031: Echo 1 (Month edge 1); Foxtrot 10.
- **TC23** Mar-2031: Echo 2.
- **TC24** Feb-2036: Golf 2; Mar-2036: Golf 1.
- **TC25** (R18, R27) First list month with no test leave: "No leaves in this period", nothing spills, row 5 has no colour.
- **TC26** (R19) From Jan-2031, To Dec-2030: "To month is before From month - pick again".

### Week colours (script shows the whole range; R22-R29, R35, R42)
- **TC27** (R35) Monthly View C6:D6 formatted `dd-mmm-yyyy ddd`.
- **TC28-TC35** One case per week leave in the table above, in that order; the whole row A:E must show the expected colour.
- **TC36** (R26) All 15 far-future leave rows have no week colour.
- **TC37** (R27) 11 engineer rows, all blue (RGB 221,235,247) and bold.
- **TC38** (R27) Header row A4:E4 grey.
- **TC39** (R28) "W inside this week" shows light red but its own fill is white, so the colour comes from the rule.
- **TC40** (R29) D1/D2 legend is a formula, its text matches Excel's own `TEXT(...,"dd-mmm")` for this and next week, D1:E1 light red, D2:E2 light orange.
- **TC41** (R24, R42) Rule order: this week (TODAY, +7, $C5, $D5, Stop If True), next week (+14, Stop If True), engineer ($A5, $B5="").
- **TC42** (R22-R24, R28) The macro's own rule and legend formulas, with TODAY() pinned:
  - today Wed 31-Dec-2025: leave 02-Jan to 06-Jan-2026 -> this-week rule TRUE (next also TRUE; red wins by order); leave 05-Jan-2026 -> this FALSE, next TRUE; legend "This week: 29-Dec to 04-Jan".
  - today Sun 03-Jan-2027: leave 28-Dec-2026 -> this TRUE, next FALSE; leave 04-Jan-2027 -> this FALSE, next TRUE; leave 27-Dec-2026 -> both FALSE.
- **TC46** (R43) Run 1 opens a blank plan AFTER the test pool, so the blank one is in front when the macro runs. The export must still come from the pool (23 rows), proving `ThisProject` is used.
- **TC43** (R2) If Project accepted "Cost leave" on the cost resource, it is not exported.

### Quick-view window (R46-R49), via `tests/QuickViewSelfTest.bas` imported with the form
Today Wed 10-Dec-2025, so the tabs are 11-17 Dec, 18-24 Dec and 25-31 Dec. Leaves: Zed 08-12 Dec
(back 15-Dec), Amy 10-10 Dec (back 11-Dec), Bob 11-12 Dec, Cat 05-09 Dec, Dan 15-16 Dec, Eve 01-05 Dec,
Fay 17-19 Dec, Gus 18 Dec, Hal 24-26 Dec, Ivy 25 Dec, Jon 31 Dec-02 Jan, Kim 01 Jan 2026.
- **TC47** Form files frmLeaveQuickView.frm + .frx are in the repo next to the macro.
- **TC48 (QV01)** Today = Amy, Zed (sorted by name).
- **TC49 (QV02)** Next 7 days = Bob, Dan, Fay (sorted by start); Cat and Eve (ended) not listed.
- **TC50 (QV03)** Amy's row: Sick | Wed 10-Dec | Wed 10-Dec | Thu 11-Dec.
- **TC51 (QV04)** On Saturday 13-Dec: nobody today; tabs = Dan, Fay, Gus | Hal, Ivy | Jon.
- **TC52 (QV05)** Window shows 2 today + 3 on the first tab, 5 columns, Amy first.
- **TC53 (QV06)** Headings, title, bottom line and tab captions "Next 7 days  (3)", "Week after  (2)", "Rest of Dec  (2)".
- **TC54 (QV07)** Export not chosen until pressed; Export = Enter, Close = Esc.
- **TC55 (QV08)** Clicking the Week after tab shows Gus, Hal and a WEEK AFTER heading.
- **TC56 (QV09)** An empty table shows "Nobody" (today and the tab).
- **TC57 (QV10)** On 10-Dec: Week after = Gus, Hal; Rest of Dec = Ivy, Jon; Kim (01-Jan) not listed.
- **TC58 (QV11)** On Thursday 11-Dec: Amy (one-day leave on 10-Dec) and Cat not listed anywhere; today = Bob, Zed; Next 7 days starts with Dan.
- **TC59 (QV12)** Month end: on 16-Dec tab 3 ends 31-Dec; on 17-Dec it runs to 31-Jan; on 20-Dec it is 04-Jan to 31-Jan, named "Rest of Jan".
- **TC60 (QV13)** Look (navy and red house palette, 29-Dec-2026): coming-up rows alternate white / lightest blue (244,246,250); chosen tab solid navy (18,38,79), the other two white.
- **TC61 (QV14)** Colours come from one COLOURS list at the top of the window code: title is navy and the Today marker red; after setting ColMain to another colour and repainting, the title, chosen tab, line under the column names and Export button all take it, and the gold marker does not change.

## Run 2 - plan with no leaves
- **TC44** (R6) One work resource, no leaves: macro finishes (no error box within the time limit); Leaves A2 = "No leaves found on work resources."; no Monthly View.

## Run 3 - current month not in the month list
- **TC45** (R13) Only Alpha's Holiday week (Dec-2030): B1 = B2 = Dec-2030; Lists holds one month.

## Quick checks in `static_checks.py` (no Office needed)

Each was proven by deliberately breaking a copy of the macro and watching the check fail.

- **SC01** (R30) Excel late-bound.
- **SC02** (R31) `On Error Resume Next` only around `.Formula2`, inside `GetBaseCalendar` and inside `ShowProgress`.
- **SC03** (R20) A4 written with `.Formula2`; no `.Formula = f` anywhere.
- **SC04** (R32) Rebuilt formula: brackets of each type match, quotes balance.
- **SC05** (R32) Closing comment lists as many functions as the closing line has `)`.
- **SC06** (R33) No `.Sort` / `.SortFields` anywhere.
- **SC07** (R34) No InputBox or pivot tables.
- **SC08** (R22, R23) Colours inside the week rules (not the legend) are light red / light orange.
- **SC09** (R24, R27) Rule order this, next, engineer; each week rule has its own Stop If True.
- **SC10** (R22, R23) Week rules compare $C5/$D5 with Monday-based TODAY() offsets +1/+7 and +8/+14.
- **SC11** (R42) Monthly View is activated and A5 selected before any conditional format is added.
- **SC12** (R2) The exceptions loop sits inside the work-resource filter.
- **SC13** (R43) The code uses `ThisProject` and never `ActiveProject`.
- **SC14** (R44, R50) Main macro shows the quick view, Silent does not; status bar reset on all three exits; the error text is kept before the reset.
- **SC15** (R46, R48) Excel is only started after the quick view, and Close exits before it.
- **SC16** (R49) The form is reached late-bound (UserForms.Add) with a Yes/No text fallback.
- **SC17** VBA compile rule: every module-level declaration (Public/Private/Dim/Const) comes before the first procedure, in the macro and in tools/frmLeaveQuickView.code.vba. Added 10-Dec-2026 after a declaration placed after LoadColours stopped the window compiling ("Variable not defined").
- **SC18** (R51) ThisProject-AutoOpen.vba has Project_Open that calls ExportResourceLeavesToExcel (not the _Silent variant) and nothing else that builds Excel.

## Checked by hand (a modal box would stop the automated run)
- **MC02** (R51) With ThisProject-AutoOpen.vba pasted into ThisProject and saved: close Project, double-click Resources_File.mpp, answer the pool prompt; the window appears on its own (both for Read-only and Read-write). Also open a plan that SHARES the pool: note whether the window pops up then too (expected: it may, because the pool opens in the background; report it). Result 10-Dec-2026: PASS on Deepak's PC for the direct double-click, after adding his PMO_WORKSPACE folder as a Project Trusted Location (otherwise a Security Notice blocks macros first). Sharer case not yet checked.
- **MC01** (R44, R46-R48) Run ExportResourceLeavesToExcel on Resources_File.mpp: the status bar shows progress; the window lists the right people for today and on each of the 3 tabs, with no leave that has already ended; Close ends with no Excel; running again and pressing Export opens the report; the status bar is back to normal.

## Not testable by running (code review only)
- R11 time portions (Project exceptions carry no time), R20 fallback message on non-365
  Excel, R40 project-calendar fallback, R41 tie order. Known limitation: run-date
  sensitive only if the suite is run in Nov-2030 or later (week leaves would meet the
  fixed ones) or across midnight from Sunday into Monday.
