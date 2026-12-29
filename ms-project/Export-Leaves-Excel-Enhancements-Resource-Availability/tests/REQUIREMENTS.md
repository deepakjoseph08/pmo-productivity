# Leave export macro - requirements to test against

Source: the handoff header in `ExportResourceLeavesToExcel.bas` (03-Dec-2026) and
Deepak's decisions on 08-Dec-2026 (week highlights). Every test case must name the
requirement IDs it covers. A requirement with no test is a gap.

Status: GOLD STANDARD - reviewed by the judge agent and signed off by Deepak, 08-Dec-2026.

## A. What gets exported (Leaves sheet)

- **R1** Every calendar exception of every WORK resource is exported, one row each.
- **R2** Material and cost resources are skipped (if Project lets a cost resource hold an
  exception, it is still not exported).
- **R3** Columns are Resource Name, Leave / Exception Name, Start Date, Finish Date,
  Working Days Lost, with a bold header row.
- **R4** Start and Finish are formatted `dd-mmm-yyyy ddd` (for example 28-Dec-2026 Mon).
- **R5** AutoFilter is on for the Leaves table.
- **R6** A plan with no leaves on work resources shows "No leaves found on work
  resources." and the macro ends without error.

## B. Working days (the number that matters)

- **R7** Working Days Lost counts only days the resource's BASE calendar says are
  working days: weekends and base-calendar public holidays are excluded.
- **R8** The resource's own calendar is NOT used for the count (it would always be 0).
- **R9** A leave that crosses a public holiday loses one day less than its weekday count.
- **R10** A single-day leave on a working day counts 1; on a weekend or holiday counts 0.
- **R11** Time portions on Start/Finish do not change the count (dates are whole days).
  Code-review only: Project exceptions cannot be given a time, so no run can test it.
- **R12** Hidden LeaveDays sheet has one row per lost working day, with col A = the
  leave's row number on Leaves and col D = the date. Count of LeaveDays rows for a leave
  = that leave's Working Days Lost.

## C. Monthly View (live spill formula, Excel 365)

- **R13** B1 (From) and B2 (To) are dropdowns fed from a hidden month list covering the
  earliest to the latest leave month; both default to the current month if it is in
  the list, else the first month.
- **R14** A leave is shown if ANY of its days overlaps From-month 1st to To-month end.
- **R15** Layout: header row, then per engineer one bold row (name + total days) with
  that engineer's leave rows under it, name column blank; engineers sorted by name,
  leaves by start date.
- **R16** Working Days in Period counts only the leave's working days inside the period
  (so a 28-Dec to 03-Jan leave splits between December and January).
- **R17** Engineer total = sum of their leave rows' days in the period.
- **R18** Empty period shows "No leaves in this period".
- **R19** To before From shows "To month is before From month - pick again".
- **R20** The formula is written with `.Formula2` (no implicit `@`) and spills; on
  non-365 Excel A4 shows a friendly "needs Excel 365" message instead of crashing.
- **R21** Changing B1/B2 recalculates the view without rerunning the Project macro.

## D. Week highlights (added 08-Dec-2026)

- **R22** A leave row is filled light red (RGB 255,199,206) if any day of the leave
  overlaps the current week, Monday to Sunday.
- **R23** A leave row is filled light orange (RGB 255,224,178) if it overlaps next week
  (next Monday to Sunday) and not the current week.
- **R24** A leave that overlaps both weeks is light red (this week wins).
- **R25** A leave that starts before the current week and ends after it is light red.
- **R26** Leaves entirely outside both weeks get no week colour.
- **R27** Engineer rows keep their blue bold style; header, message and blank rows get
  no week colour.
- **R28** Colours follow TODAY(): no rerun needed when the week changes.
- **R29** A live legend (a TODAY() formula, not typed text) in D1:E2 shows "This week: dd-mmm to dd-mmm" (light red) and
  "Next week: dd-mmm to dd-mmm" (light orange).

## E. Code rules from the handoff (checked without running)

- **R30** Excel is late-bound (CreateObject, no Excel reference needed).
- **R31** No blanket `On Error Resume Next`: only around `.Formula2` and inside
  `GetBaseCalendar`.
- **R32** The spill formula's brackets balance, and the closing comment matches.
- **R33** Leaves is never sorted or reordered in VBA after the day loop (join safety).
- **R34** No VBA loop, InputBox or pivot table replaces the Monthly View formula.

## F. Added after the judge review (08-Dec-2026)

- **R35** Monthly View dates (C5:D2000) are formatted `dd-mmm-yyyy ddd`.
- **R36** B1:B2 are light yellow (RGB 255,242,204), formatted `mmm-yyyy`, and their
  dropdown source is `=Lists!$A$1:$A$<number of months>`.
- **R37** A3 shows the italic hint "Pick From and To months (same month = one month)...".
- **R38** The workbook has exactly four sheets: Leaves and Monthly View visible, LeaveDays
  and Lists hidden (never one sheet per month).
- **R39** Known limitations are expected behaviour, not bugs: duplicate leave names are
  allowed and kept as separate rows; recurring exceptions count every day Start..Finish;
  a partial working day counts as 1; formatting covers rows 5-2000.
- **R40** If a resource has no base calendar, the project calendar is used (code-review
  only: every Project resource has one).
- **R41** Two leaves of the same engineer with the same start date: their order is not
  defined. No test relies on it.
- **R42** The conditional format rules are anchored so that row 5's rule reads row 5
  (A5 is the active cell when the rules are added).
- **R43** The export always reads the resource pool file the macro is saved in
  (`ThisProject`), never whichever plan window is in front (`ActiveProject`). The macro
  lives in Resources_File.mpp, not Global.MPT (Deepak, 08-Dec-2026).
- **R44** While running, Project's status bar shows live progress ("reading engineer i of n
  (name)...", "building the Monthly View..."), and is handed back to Project on every exit,
  including errors.
- **R45** (replaced 08-Dec-2026 by R46-R50) The earlier end-of-run summary box.
- **R46** ExportResourceLeavesToExcel first reads every leave into memory, then shows a
  "Who is on leave" window before any Excel is started.
- **R47** The window has an ON LEAVE TODAY table (red heading; leaves covering today,
  sorted by engineer) and below it one coming-up table with 3 tabs (changed 10-Dec-2026):
  "Next 7 days (n)" = today+1 to +7, "Week after (n)" = +8 to +14, "Rest of <month> (n)" =
  +15 to month end; if fewer than 15 days are left in the month, the third tab runs to the
  end of next month. Each leave is listed once, in the tab its start date falls in, sorted
  by start date; the orange heading shows the tab's dates and count. Leaves that have
  already ended are never shown (replaces the Monday-Sunday "ALSO OUT THIS WEEK" table,
  which listed finished leaves). Look (10-Dec-2026): the tabs are 3 button-style labels
  (chosen = solid navy, white bold text; others white with a light blue outline); both
  tables have a header row with a navy line under it, rows alternating white / lightest
  blue and thin grid lines. House palette (29-Dec-2026, replaces navy and gold): navy
  18,38,79; grey blue 93,106,134; pale blue 227,232,242 headings; lightest blue
  244,246,250 stripes; red 211,32,47 only as the Today marker. Columns: Engineer, Leave, From, To, Back on
  (first base-calendar working day after the leave). Empty table shows "Nobody". A line
  says ended leaves are not shown; a subtitle gives file name, engineers checked, leaves,
  working days lost and read time.
- **R48** "Export to Excel" (Enter) builds the same Excel report as before; "Close" (Esc,
  or the window's X) ends with no Excel started.
- **R49** If the form file is not imported, the same content appears in a Yes/No text box
  (Yes = export), so the macro never breaks. The form is reached late-bound.
- **R50** ExportResourceLeavesToExcel_Silent shows no window and always builds Excel;
  the Excel output is identical to before (Leaves/LeaveDays now written in one block each).
- **R51** (10-Dec-2026, user's choice) Opening Resources_File.mpp shows the "Who is on leave"
  window on its own, every time it opens (read-only or read-write), through Project_Open in
  ThisProject (ThisProject-AutoOpen.vba). It calls ExportResourceLeavesToExcel, never the
  _Silent variant. Chosen over a desktop launcher script and a toolbar button.
