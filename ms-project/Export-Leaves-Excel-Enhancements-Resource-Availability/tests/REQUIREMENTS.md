# Leave export macro - requirements to test against

Source: the handoff header in `ExportResourceLeavesToExcel.bas` (03-Dec-2026) and
Deepak's decisions on 08-Dec-2026 (week highlights). Every test case must name the
requirement IDs it covers. A requirement with no test is a gap.

Status: DRAFT - not yet reviewed by the judge agent or signed off by Deepak.

## A. What gets exported (Leaves sheet)

- **R1** Every calendar exception of every WORK resource is exported, one row each.
- **R2** Material and cost resources are skipped, even if they have exceptions.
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
- **R25** A leave that only starts before and ends after the current week (spans it)
  is still light red.
- **R26** Leaves entirely outside both weeks get no week colour.
- **R27** Engineer rows keep their blue bold style; header, message and blank rows get
  no week colour.
- **R28** Colours follow TODAY(): no rerun needed when the week changes.
- **R29** A live legend in D1:E2 shows "This week: dd-mmm to dd-mmm" (light red) and
  "Next week: dd-mmm to dd-mmm" (light orange).

## E. Code rules from the handoff (checked without running)

- **R30** Excel is late-bound (CreateObject, no Excel reference needed).
- **R31** No blanket `On Error Resume Next`: only around `.Formula2` and inside
  `GetBaseCalendar`.
- **R32** The spill formula's brackets balance, and the closing comment matches.
- **R33** Leaves is never sorted or reordered in VBA after the day loop (join safety).
- **R34** No VBA loop, InputBox or pivot table replaces the Monthly View formula.
