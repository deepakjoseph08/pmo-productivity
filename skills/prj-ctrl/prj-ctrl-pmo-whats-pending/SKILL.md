---
name: "prj-ctrl-pmo-whats-pending"
description: "Use when the PM asks what is pending, open, overdue, who owes what, or what to chase on a PMO project (today the PartnerApp-OurProduct integration), across its register and shared list (PartnerApp: PartnerCo Open Points). Read-only, grouped by who must act. Not for changing rows, the weekly risk review or the executive risk summary."
---

# What's pending - PartnerApp integration (read-only)

The PM needs one view of everything still waiting on someone, across both files, so he knows whom to chase. This skill only reads. It never writes, never proposes wording for a cell, and never asks the PM to clear anything.

Why "No date set" matters: on 27 Nov 2026 a pending list sorted by overdue dates left out the sign-off, vendor and milestone items, because they had no due date. An item with no date is the easiest one to forget.

## Shared rules - read before Step 1

**Which project (always first):** take it from the claude.ai Project's instructions ("PMO project: <name>"); else from the message when exactly one project key or alias in `PMO_Trackers\PMO_CLAUDE\PROJECTS.json` matches; else ask the PM in the question card, listing the projects. Never guess. Say "Project: <name>" in one line at the top, then open only the files its settings name. "Open Points" below means the project's shared list.

Read, on the PM's computer (device shell: find `PMO_Trackers` under `$HOME/mnt/`):

- `PMO_Trackers\PMO_CLAUDE\rules\01_live_files_and_reading.md` and the project's settings file - where both files are, the live-file guardrail, columns by header name.
- `PMO_Trackers\PMO_CLAUDE\rules\03_short_forms.md` - plain names, "Open Points item N", no bare IDs.

Scripts are in `PMO_Trackers\PMO_CLAUDE\scripts\`, always run as `PMO_PROJECT=<key> python3 <script>`. If the core folder or the project's settings cannot be reached, stop and say so.

## Rules that never bend

- Read-only. No file is written, no change file is built, `register_write.py` is never run.
- Every item, status, owner and date comes from the live files read in this run. If one file cannot be read, say so in one line and show only the other, labelled as half the picture. Never fill the gap from an archive copy, an earlier chat or memory.
- Find every column by its header name, never by position. The answer to an Open Point is in "Answer / decision".
- Owners and dates are shown as the files hold them. A blank owner is "No owner in the file", never a guess.
- Plain name first, ID in brackets. Open Points items as "Open Points item 14". Plain hyphens.

## Step 1 - Read both live files

- Name each file read (path and last-modified time) in one line at the top.
- Open Points: every row whose Status is Open or Answered.
- Register: Tasks not Done, Deferred or Superseded; Risks that are Open, Mitigated or Escalated; Assumptions not Confirmed, Confirmed with changes or Not possible; Decisions that are Pending Confirmation, Approach TBD or Under Review.
- Run `PMO_PROJECT=<key> python3 register_check.py` and note the red and amber counts.

## Step 2 - Cross-file checks

- Run `PMO_PROJECT=<key> python3 cross_file_check.py`. It reads both live files, never writes to them, and saves `Register\Cross_File_Report.md`.
- Use its hits as they come; never re-check them by hand or add hits of your own. Its eight checks: overdue; no register row; register closed while Open Points is still Open; Topic missing or not one of the six; Answered more than 7 days; may ask the same thing; register writes OP or OP#; no due date or no one to answer.
- If it prints STOPPED, the Open Points file could not be found: say so in one line and show only the register side, labelled as half the picture.

## Step 3 - Group by who must act

- One heading per person who must act (Who answers on Open Points; Owner or Follow-up Owner or Waiting On in the register), PartnerCo side first, then OurCo. Within a person: overdue first (oldest first), then dated (nearest first), then **No date set**.
- One line per item: plain name (ID or Open Points item N) - what is waiting, in a few plain words - due date as dd-mmm-yyyy or "no date" - "overdue by N days" where it applies.
- Items with no owner in the file go under a final heading **No owner in the file**.
- Open Points items and register rows about the same thing are shown once, under the person, with both references in brackets.

## Step 4 - Close

- A short line of totals: open items per person, overdue count, no-date count, no-owner count, red and amber now.
- The cross-file check counts as one short table (check, hits), then the hits that need someone to act, max 5 bullets ("show all" for the rest).
- If the PM wants to act on any of it, offer one line: "Say `Register:` with the change and I will propose it." Nothing is changed from this skill.

## Changing this skill

The change log is in `PMO_Trackers\PMO_CLAUDE\CHANGE_LOG.md`, with the rules for adding an entry. Add an entry there for every change; never edit an older one.