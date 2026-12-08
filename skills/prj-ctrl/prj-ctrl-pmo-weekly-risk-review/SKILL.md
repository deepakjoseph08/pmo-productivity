---
name: "prj-ctrl-pmo-weekly-risk-review"
description: "Use when the PM asks for the weekly risk review, the Monday risk review, or to go through a PMO project's risks (today the PartnerApp-OurProduct integration) before its weekly catch-up. Not for a single new note (prj-ctrl-pmo-register-note), a read-only pending list (prj-ctrl-pmo-whats-pending) or the executive risk summary."
---

# Weekly risk review - PartnerApp integration register

Why: the PM asked (2 Nov 2026) for a routine so the risk register is not "an endless, open-ended thing". The full sheet keeps growing as history; the working list (Open, Mitigated, Escalated) should stay short because risks keep leaving it. The natural slot is just before the Monday partner catch-up.

Outcome: every active risk is still true, scored with evidence, owned and dated, and the PM walks into Monday with the top 3 to 5.

## Shared rules - read before Step 1

**Which project (always first):** take it from the claude.ai Project's instructions ("PMO project: <name>"); else from the message when exactly one project key or alias in `PMO_Trackers\PMO_CLAUDE\PROJECTS.json` matches; else ask the PM in the question card, listing the projects. Never guess. Say "Project: <name>" in one line at the top. Then read that project's settings folder and open only the files it names.

Core rules are in `PMO_Trackers\PMO_CLAUDE\rules\` (device shell: find `PMO_Trackers` under `$HOME/mnt/`); scripts in `PMO_Trackers\PMO_CLAUDE\scripts\`, always run as `PMO_PROJECT=<key> python3 <script>`. Read the files below in this run; never work from memory of them.

| Read | Why |
|---|---|
| `rules/01_live_files_and_reading.md` and the project's settings file | Where the files are, the live-file guardrail, columns by header name |
| `04_status_rules.md` | What each risk status means, closure rules, closure cascade |
| `05_risk_scoring.md` | Scales, Severity bands, Score rationale |
| `03_short_forms.md`, `06_wording_and_customer_safe.md` | How every cell is worded |
| `07_batch_layout.md` | The fixed batch shape, card shape, clearance rule |
| `08_write_and_verify.md` | How a cleared batch is written and checked |

All numbered files above are in `rules/`. If the core folder or the project's settings cannot be reached, stop and say so.

## Rules that never bend

- Every value shown comes from the live files read in this run (guardrail in 01). If a file cannot be read, stop work on that file and ask.
- A proposal says only what the backing says: a register row, an Open Point, a meeting record in the project's working folder, or the PM's words. Claude may propose; nothing is written until the PM clears it.
- Likelihood and Impact are the PM's call. Claude proposes with a Score rationale (05).
- Every register change goes through `register_write.py`. Never edit the register another way.
- Nothing from this review reaches Open Points except a new or changed Open Points row the PM clears in an Open Points batch.
- One project per run, the one named in the first step.

## Checklist (copy into the reply and tick as you go)

- [ ] W1 Health check run; red and amber counts noted (start)
- [ ] W2 Risks sheet and Open Points read live (path and last-modified time named)
- [ ] W3 Alert list shown
- [ ] W4 Every batch cleared, written, linked rows answered
- [ ] W5 Summary and top risks for Monday given
- [ ] W6 Health check run again; red and amber before and after given

## Step 1 - Start from the health check

- Run `PMO_PROJECT=<key> python3 register_check.py` from `PMO_Trackers\PMO_CLAUDE\scripts\` (report also saved as `Register\Health_Report.md`). Red rows are dealt with first, then amber.
- Read the Risks sheet and Open Points live (01), by header name.
- Work only on active risks: Open, Mitigated, Escalated. Accepted risks only when their Review by date has passed.

## Step 2 - Sort and show the alert list

- Sort by Severity (highest first), then by nearest Review by date. Unscored risks go after scored ones, but are scored in the same review.
- Show a short alert list first, one line each, plain name then ID: rows flagged "Re-check: linked item changed" (any sheet); rows never reviewed; risks with no owner; Critical risks (15-25); Review by date passed; mitigation action overdue; Escalated with no answer; risks with no score or no Score rationale.

## Step 3 - Go through the risks in batches (layout in 07)

For each risk, answer these and propose the change:

- **Still real?** If not, propose Closed with Outcome / How closed and Date Closed.
- **Review by date passed? Did it happen?** Propose Closed or Closed - occurred (with Linked IDs).
- **Is the owner doing the Mitigation action?** Action done -> Mitigated. Only a plan -> stays Open.
- **Bigger or smaller?** Propose a new score with a Score rationale; the Change Log records old and new score.
- **Missing fields?** Propose a Trigger, a Review by date (labelled as a suggestion, for example the next Monday partner catch-up) and Linked IDs.
- **Needs an answer from PartnerCo?** Check a matching Open Point exists (search the live file); if not, propose one in an Open Points batch.
- **Duplicate?** When two risks describe the same danger, recommend closing one and pointing it to the other.

How the batches are shown (decided by the PM, 07-Dec-2026): every batch is a clickable review page, the same one the register-note skill uses. Write one JSON file of cards and run `python3 review_page_build.py <cards.json> <out.html>` (script and template in `/mnt/project-files/register-review/review_page/`; copy on the PM's computer in `PMO_CLAUDE\scripts\review_page\`). Needs your input first (Q1..Qn: red DANGER line largest, each option with its consequence, recommended option marked); Routine below with Yes to all. Publish with a `Versions:` switcher row. The PM pastes a numbered answer list: that list is the go. Run the dry run, write straight away, then report what was written as a short numbered list, never a table. Ask first only when an answer is unclear or adds new facts. A screenshot is layout feedback, never clearance.

How the batches run:

- Clarity over length: no word limits. Each card says enough for the PM to decide it without opening a file, including why any score changed.
- Max 4 cards needing judgement, closing or new per batch; rows the PM keeps as they are, and housekeeping (link fixes, a missing score reason), go on the Routine line and get `review: true`, so Last reviewed moves and they stop showing as stale. A risk named on any card is never Routine.
- Ranking check (05): if most risks land in the same score, or the PM rates everything high, show them side by side and ask him to rank before writing.
- Before asking anything, search both live files for the answer by header name. Questions only in the question card.
- Write each batch after the PM clears it (08), one Change Log row per batch, with source `Review by the PM, <dd-Mon>`. Rows the script lists for re-check go into the next batch as ↳ Linked lines (04).

## Step 4 - Close the review

1. One summary table: counts by status, Critical risks, active risks still unscored.
2. Top 3 to 5 risks for the Monday catch-up, plain name first, each with its score in words and the next action.
3. If the active list grew since the last review, say so in one line: risks are being added but not closed.
4. Run `register_check.py` again; give red and amber before and after.
5. Run the 08 end-of-run check. Name any batch or linked row still waiting on the PM.

## Changing this skill

The change log is in `PMO_Trackers\PMO_CLAUDE\CHANGE_LOG.md`, with the rules for adding an entry. Add an entry there for every change; never edit an older one.

Where scripts go (rule 6 in CHANGE_LOG.md, 07 Dec 2026): a script used by one skill goes in `PMO_CLAUDE\scripts\<skill-name>\`; a script shared by several skills goes in `PMO_CLAUDE\scripts\<function>\`, with file names starting with that function name. Scripts that existed before 07 Dec stay where they are.