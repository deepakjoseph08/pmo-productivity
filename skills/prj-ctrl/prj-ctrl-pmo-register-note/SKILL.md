---
name: "prj-ctrl-pmo-register-note"
description: "Use when the PM starts a message with \"Register:\" plus a chat, email or thought about a PMO project (today the PartnerApp integration), when prj-ctrl-pmo-mom-post hands over an approved meeting ledger, or when he asks to add, fix or update rows in a project register or its shared list (PartnerApp: PartnerCo Open Points). Not for the weekly risk review or a pending list."
---

# Register note - update Open Points and the register

The PM keeps two layers for the OurProduct - PartnerApp / PartnerAPI integration (chosen 2 Nov 2026):

- **Open Points** - a short list shared with PartnerCo and read out in joint meetings.
- **The full register** - OurCo-only: assumptions, tasks, risks, decisions, change log. It also holds internal judgements that must not be in a file PartnerCo reads.

This skill takes one source, works out what it changes in the two files, shows the proposal in the fixed batch layout, and writes only the wording the PM cleared. The PM does not type into these files himself.

## Shared rules - read before Step 3

**Which project (always first):** take it from the claude.ai Project's instructions ("PMO project: <name>"); else from the note when exactly one project key or alias in `PMO_Trackers\PMO_CLAUDE\PROJECTS.json` matches; else ask the PM in the question card, listing the projects. Never guess. Say "Project: <name>" in one line at the top. Then read that project's settings folder (settings.json and <project>_settings.md) and open only the files it names. "Open Points" below means the project's shared list; its name is in the settings.

Core rules are in `PMO_Trackers\PMO_CLAUDE\rules\` (device shell: find `PMO_Trackers` under `$HOME/mnt/`). Scripts are in `PMO_Trackers\PMO_CLAUDE\scripts\`; run every one with the project named: `PMO_PROJECT=<key> python3 <script>`. Read the files below in this run; never work from memory of them.

| Read | When |
|---|---|
| `rules/01_live_files_and_reading.md` and the project's settings file | Always, before opening either file |
| `03_short_forms.md`, `06_wording_and_customer_safe.md` | Always, before drafting any cell |
| `04_status_rules.md` | Always (statuses, links, closure cascade) |
| `05_risk_scoring.md` | When a risk is added or re-scored |
| `07_batch_layout.md` | Before showing the first batch |
| `08_write_and_verify.md` | Before the first write |
| The glossary in the project's settings file | When the source is a transcript or ledger |

All numbered files above are in `rules/`. If the core folder or the project's settings cannot be reached, stop and say so; this skill cannot run without them.

## The non-negotiable rule - no manufactured facts

- Every change is backed by the source: a quote from the pasted chat or email, an approved ledger entry, or the PM's own words.
- A claim says only what the backing says. A chat is not an agreement. A thought is not a PartnerCo answer.
- Pronouns and vague words are not resolved by Claude; ask, and record "clarified by the PM, <date>".
- A claim about what a file holds (a cell, a status, an ID, the highest ID) comes from the live file read in this run (guardrail in 01).
- Claude's opinions go to the PM in the chat, never into a cell.

## Scope

- Only projects in the PMO project list. If the source matches none, say in one line "Not about a project in the PMO list, so no register was touched." and stop. If unsure which project, ask. One run touches one project's files only.
- Open only the two known files in their known folders (01). Never look for another register, never create one.
- The register never goes into the PartnerCo-shared folder; nothing from it reaches Open Points except rows the PM clears there.
- If a step cannot be done, stop and say exactly what is blocked.

## Checklist (copy into the reply and tick as you go)

- [ ] N1 Project named; source type and sender named
- [ ] N2 Source saved; quote check 0 failures (chat, email or transcript)
- [ ] N3 Both live files read (path and last-modified time named)
- [ ] N4 Batches cleared by the PM: Open Points first, then the register
- [ ] N5 Written through the scripts; closure cascade answered
- [ ] N6 Health check run; red and amber before and after given

## Step 1 - Name the source

Say in one line at the top how Claude read it:

- **Meeting ledger** (handed over by prj-ctrl-pmo-mom-post): the approved `ledger.json` and `transcript.txt`. Use only approved entries.
- **Chat or email** (Teams, WhatsApp, mail pasted in): the sender's words. Take sender and date from the paste; if either is missing, ask. Save it as `note.txt`.
- **The PM's own thought** (dictated, no other speaker): his view, not a fact anyone confirmed. Save as `note.txt`. Backed as "Raised by the PM, <dd-Mon>".
- **Mixed**: say which lines are which.
- **Fix to existing rows** (no new source, for example a wrong status): backed by the meeting record already in the register, the MoM files in the project's working folder, or the PM's words ("clarified by the PM, <date>").

For a chat or email, every claim taken from it is quoted and passes `python3 check_quotes.py note.txt claims.json` (in `PMO_Trackers\PMO_CLAUDE\scripts\`), repeated until 0 failures.

## Step 2 - What each source can become

| Source | Can become | Never becomes |
|---|---|---|
| Meeting ledger | Any change below, from its approved group | Anything not in an approved entry |
| Chat or email from a PartnerCo person | An answer on the matching Open Point (Answered) only if it really answers it; a new Open Point if they asked something; evidence on a register row | Closed, unless both sides confirmed |
| Chat or email from an OurCo person | A risk, task or assumption; a new Open Point question for PartnerCo; a decision only if it settles it and the sender owns that decision | A PartnerCo answer |
| The PM's own thought | A risk, task or assumption; a new Open Point question (Open) | An answer in Open Points; Answered or Closed; a Decision, unless he says it is decided |

## Step 3 - Read both live files, then map the source to rows

Read both files per 01 (every sheet, by header name). Then:

- Needs an answer from PartnerCo, or PartnerCo answered -> Open Points first: new question -> new row, Open, named person who answers; answer given -> dated line in Answer / decision, Answered; both sides confirm final -> Closed.
- Then the register:
  - Settled decision -> new Decisions row, or a status change on an existing one.
  - Finding from PartnerCo -> status or evidence update on the matching Assumption, or a new Decision when it settles something.
  - Still open -> evidence on the matching Assumption, or a Task when someone has to act.
  - Next step -> new Task ("Name: action", owner, start date = source date, due date only if said).
  - Risk raised -> new Risk. Raised By = the speaker or sender (the PM for a thought), Date Raised = the source date. Score per 05.
- OurCo-internal items go to the register only (06).
- Before any new Open Points row, search the live file for an item that already asks the same thing.
- Before any question to the PM, search both live files for the answer by header name. If a file holds it, it is not a question.
- Items the PM keeps out of both files are written nowhere; if he asks, give them as a separate chat note.
- **Nothing new**: if the source changes nothing (it repeats an existing row, or nothing belongs in either file), say so in one line, name the matching row, and stop. Never create a row just because a note arrived.

## Step 4 - Show the batches as a review page (decided by the PM, 07-Dec-2026)

Every batch is shown as a clickable artifact page, never as chat text. Build it with the script, never by hand: write one JSON file of cards (Q for questions, R for routine cards, plus title and h1), then run `python3 review_page_build.py <cards.json> <out.html>`. Script and template: `/mnt/project-files/register-review/review_page/` (copy on the PM's computer: `PMO_CLAUDE\scripts\review_page\`). The template (v8, design frozen at v7) fixes the look; only the card words change. Publish each page with a `Versions:` switcher row at the top.

- Top: one short title line ("Batch n of N: <file section>" + small version label) and one hint line.
- "Needs your input" section first: one card per fact only the PM has, ID Q1, Q2 ... plus what it touches ("Q1 · Open Points item 24"), yellow edge, 2-3 options each with its consequence in one line, recommended option green-bordered, plus "Other".
- "Routine" section below with "Yes to all": one card per cleared-by-default change, ID = plain name of the row ("Open Points item 8"), tag UPDATE / CLOSE / NEW, Yes / Drop / Edit.
- Every card: ID chip, then red DANGER label with the danger line as the largest text, then the question or change, then options, then "Source and exact text" folded on its own line under the options.
- Both sections and every card fold; a card folds itself once answered. Keep it compact (3-4 cards per screen).
- One-line bottom bar: progress, "Show answer", "Copy my answers" (locked until all answered).
- Versioning: any change to the page design is a new vN with a "Versions:" switcher row at the top; numbered files kept in `/mnt/project-files/register-review/`.
- "Copy my answers" gives a numbered list, one item per line, with NOT ANSWERED for any gap (built into the template).
- Clearance is ONLY the numbered answer list the PM pastes into chat. A screenshot of the page is layout feedback, never clearance.
- His pasted numbered answer list is the go: run the dry run and write straight away, then report what was written as a short numbered list (item, his answer, what was written), never a table. Do not ask for a separate "go". Ask first only when an answer is unclear or brings new facts that change the wording.

The batch content rules in 07 (max 4 judgement cards, plain name first, no bare IDs, scores in words) still apply to what goes on the cards.

- One batch per file section, in order: Open Points, then Assumptions, Risks, Tasks, Decisions. Max 4 cards per batch.
- Clarity over length: no word limits. Each card says enough for the PM to decide it without opening a file.
- Every batch follows the five-part shape and passes the 07 self-check before it is sent.
- Questions go only in the question card, recommended option first.
- Apply the clearance rule in 07: `ok` clears all; any other reply clears what it does not object to; never ask for the same card twice; facts in a reply clear that card once its wording is updated.

## Step 5 - Write, then verify (08)

- Write each cleared batch before showing the next: register through `register_write.py` (dry run first); Open Points in place with a copy and `register_check.py --diff`; Open Points changes logged in the register's Change Log via a `note`.
- Rows the script lists for re-check go into the next batch as ↳ Linked lines; the run is not finished until each has an answer or is named as still open (04).
- Change Log source formats are in 06.
- At the end: run `register_check.py`, give red and amber before and after, run the 08 end-of-run check, and say in one line which rows (if any) are still waiting on the PM.

## Example

`Register: Sam told me on Teams today that the PartnerApp export drops the unit field on very large batches. Not sure if PartnerCo knows.`

This is the PM's report of an OurCo chat. It can become a new risk (Raised By the PM, source "Note by the PM, reporting Sam on Teams") and, if the PM wants, a new Open Point question asking PartnerCo whether large exports should keep the unit field. It cannot become a PartnerCo answer.

WRONG: the PM dictates "I think Alex will say yes to the new field" and Claude writes "Answered: yes to the new field" on the Open Point. A thought is never a PartnerCo answer; at most the point stays Open and the register notes the PM's expectation.

## Changing this skill

The change log is in `PMO_Trackers\PMO_CLAUDE\CHANGE_LOG.md`, with the rules for adding an entry. Add an entry there for every change; never edit an older one.

Where scripts go (rule 6 in CHANGE_LOG.md, 07 Dec 2026): a script used by one skill goes in `PMO_CLAUDE\scripts\<skill-name>\`; a script shared by several skills goes in `PMO_CLAUDE\scripts\<function>\`, with file names starting with that function name. Scripts that existed before 07 Dec stay where they are.