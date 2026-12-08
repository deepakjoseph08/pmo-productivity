---
name: "prj-ctrl-pmo-risk-summary"
description: "Use when the PM asks for the risk summary, the executive summary, meeting prep, or what to tell the CTO about a PMO project (today the PartnerApp-OurProduct integration). Read-only, fresh data, a 2-3 minute summary he can say out loud, with the overall call. Not for changing rows (prj-ctrl-pmo-register-note), the Monday clean-up of risks (prj-ctrl-pmo-weekly-risk-review) or a list of whom to chase (prj-ctrl-pmo-whats-pending)."
---

# Risk summary for a meeting (read-only)

The PM calls this when he is preparing for a meeting (for example the Monday catch-up, or an update to the CTO). It reads the live register and the project's shared list (PartnerApp: PartnerCo Open Points), and gives him an executive summary he can say out loud in 2-3 minutes, plus the detail underneath.

Outcome: the PM walks into the meeting knowing (1) the overall call, (2) what changed, (3) the 3-5 risks that matter, (4) what he needs from whom, and (5) how far he can trust the data.

He calls it when he wants it. Never schedule it, and never run it on your own.

Why: the PM, 3 Nov 2026: "an executive summary that I can communicate in 2-3 mins" and "I will call it at will while I prepare for my meetings, but let it be my call."

## Shared rules - read before Step 1

**Which project (always first):** take it from the claude.ai Project's instructions ("PMO project: <name>"); else from the message when exactly one project key or alias in `PMO_Trackers\PMO_CLAUDE\PROJECTS.json` matches; else ask the PM in the question card, listing the projects. Never guess. Say "Project: <name>" in one line at the top. Then read that project's settings folder (settings.json and <project>_settings.md) and open only the files it names. "Open Points" below means the project's shared list; its name is in the settings.

Core rules are in `PMO_Trackers\PMO_CLAUDE\rules\` (device shell: find `PMO_Trackers` under `$HOME/mnt/`). Scripts are in `PMO_Trackers\PMO_CLAUDE\scripts\`; run every one with the project named: `PMO_PROJECT=<key> python3 <script>`. Read the files below in this run; never work from memory of them.

| Read | Why |
|---|---|
| `rules/01_live_files_and_reading.md` and the project's settings file | Where the files are, the live-file guardrail, columns by header name |
| The "Key facts" in the project's settings file | Dev-complete date, buffer, go-live, partner, customer-safe rules. The call in Step 2 is made against these dates and no others. |
| `rules/03_short_forms.md` | Plain names, "Open Points item N", no bare IDs |
| `rules/05_risk_scoring.md` | Severity bands, so "Critical" means the same here as in the register |

If the core folder or the project's settings cannot be reached, stop and say so. Never work from an old copy in the cloud workspace or from memory.

The project's working folder is the parent of its settings folder (PartnerApp: `PartnerApp OurProduct Integration\PMO_CLAUDE`). Reports go in its `PMO-output\` folder.

## Rules that never bend

1. **Read-only.** This skill never writes to the register or to Open Points, and never runs `register_write.py` or `register_setup.py`. If something needs changing (a stale row, a wrong status), list it under "Needs a register update" and tell the PM to say `Register:` with the change, so `prj-ctrl-pmo-register-note` proposes it. Why: the PM wants one writer to the register, the script, so the summary can never be the thing that corrupts it.
2. **Facts only from the script output.** Every number, row, owner and date in the summary comes from `register_summary_data.py` output (saved as `summary_data.json`), or from the Key facts in the project's settings file. Claude chooses words and order, not facts. If the summary needs a fact neither has, say "not in the register" instead of filling it in.
3. **Dates only from the settings file.** The dev-complete date, QA end, go-live and buffer come from the Key facts read in this run. Never from an earlier summary, a skill file or memory. If a date is not in the settings file, write "not recorded in the settings" and do not use it for the call. Why: once a summary used an old dev-complete date after the PM had already corrected it in the settings.
4. **Judgement is labelled.** The overall call and any "why it matters" sentence are Claude's judgement: tag them [Certain] / [Likely] / [Guessing], and the PM confirms or changes the overall call before using it.
5. **Plain words.** Simple Indian English, one idea per sentence, no consultant words, hyphens not em dashes. Register IDs always carry a short name ("R014 (upload design rework)"). Open Points items as "Open Points item 14". "On track" is a banned phrase; the call is Safe, Conditional or Slipping.
6. **Internal by default.** The summary is for OurCo. If the PM says the audience is the partner, follow the customer-safe rules in the project's settings file: leave out internal risks about the partner's people or capacity, scores, register IDs and Claude commentary, and use Open Points wording instead.
7. **Diagrams are drawn, never shown as code.** The PM must see a picture, top to bottom, in plain words. Mermaid code is only the source for the picture; it never appears in the reply or the saved report. Step 4 says how.

## Checklist (copy into the reply and tick as you go)

- [ ] S1 Project named; settings and Key facts read (dates named)
- [ ] S2 Summary script run; freshness checks acted on
- [ ] S3 Overall call proposed and the PM asked to confirm
- [ ] S4 Executive summary given, rendered and as a copy-paste block
- [ ] S5 Detail and diagram given
- [ ] S6 Report saved; final check done

## Step 1 - Make sure the data is the latest

Work on the PM's computer through the device shell. If the linked folder is empty or has no `PMO_Trackers`, do not stop at "folder empty": request access to your synced PMO folder and carry on. If that also fails, ask the PM to connect it.

1. From `PMO_Trackers\PMO_CLAUDE\scripts\`, run `PMO_PROJECT=<key> python3 register_summary_data.py > ../_runs/<YYYY-MM-DD>_risk_summary/summary_data.json` (make the folder first). Default: changes in the last 7 days; add `--since YYYY-MM-DD` if the PM names a date, for example the last catch-up. Never write output or error files into the scripts folder.
2. If the script prints STOPPED, the project name did not match; show the line word for word and ask the PM. Never guess another key.
3. Read the `freshness` block and act on it before writing anything:
   - `stray_register_copies` not empty: stop and tell the PM; something saved a dated copy outside the scripts, so the live file may not be the latest.
   - `mom_files_newer_than_last_register_change` not empty: tell the PM which meeting has minutes but is not yet in the register, and ask: go ahead anyway (the summary will say so), or update the register first with `Register:`.
   - `days_since_last_change` more than 7: say in the data line that the register has not been updated for that many days.
4. Read the `open_points` block:
   - A dict with `file`: name that file and its saved time in the data line.
   - "not found": the shared list is not in a linked folder. Carry on with the register, mark the Open Points parts "not read today", and name the folder from the settings file that the PM needs to link.
   - "read refused: headers missing": a column was renamed in the live file. Show the line word for word, mark the Open Points parts "not read today", and tell the PM so the settings can be updated. Never read the columns by position instead.
5. Ask once, in one line: "Anything from chats, mails or meetings since <last change date> that is not in the register yet?" If the PM gives something, list it in the summary as "Reported by the PM, not yet in the register", never as a register fact.
6. The register being open in Excel does not block reading. OneDrive cloud-only files that fail to read: stage them through the file bridge, then re-run.

## Step 2 - Decide the overall call (proposal for the PM)

Propose one word, with one reason, from the data:

- **Slipping** - an active Critical risk (severity 15-25) has already happened or its Review by date has passed with no progress line, or a task on the critical path is past its due date.
- **Conditional** - Critical risks are active but have an owner, a current mitigation line and a Review by date that has not passed; the dates hold if those actions land.
- **Safe** - no active Critical risk, no red rows on risks or tasks.

Make the call against the dev-complete date and buffer in the settings file's Key facts, and name that date in the call's reason. If the settings say the schedule has no buffer, any Critical schedule risk without a landed action leans to Slipping. If the call depends on whether a task is on the critical path, say that near the top as "assumption I'm making: X". Tag the call and ask the PM to confirm it in the same reply ("confirm or change the call"), as a multiple choice with the recommended option first.

## Step 3 - Write the executive summary (the part he says out loud)

About 300-400 words, which is 2-3 minutes spoken. Exactly these parts, in this order, each short:

1. **The call** - one sentence: Safe / Conditional / Slipping, the date it is measured against, and the one reason.
2. **What changed since <date>** - 2-4 bullets from `changes_since`, merged into plain events ("the partner cannot reach our test server, so the old upload design is dropped"), not a list of Change Log rows. Skip pure register housekeeping (new columns, renumbering, links filled).
3. **Top risks** - 3 to 5 from `risks.top`, each one line: what could happen, what it moves, who owns it, what happens next and by when. Lead with Critical ones.
4. **What we need, from whom** - decisions waiting (`decisions_open`) and partner answers waiting (`open_points.open_by_who_answers`), grouped by person, with the count and the one most important point each.
5. **What I am doing about it** - the PM's next 2-3 actions, taken from mitigation lines and overdue or due-soon tasks (`tasks_attention`). Owner names as recorded.

Then one line: "Data: register saved <time>, last change <date>, Open Points saved <time>; dates from <settings file name>." plus any freshness warning from Step 1.

Give the executive summary twice:

- rendered, for the PM to read;
- as a copy-paste block of plain text (no markdown bold, so it pastes cleanly into Teams), each paragraph one continuous line, line breaks only between paragraphs and list items.

## Step 4 - The detail underneath (for him, not to read out)

After a divider line:

1. **One drawn diagram** of `health.red_by_cause` - see "How to draw the diagram" below. Under it, 2-3 plain sentences walking through it: left column first (the chain to the date), then the right column.
2. **Register health**: red and amber counts; red rows grouped by cause, plus `red_other`; amber counts by type (never reviewed, no named owner).
3. **Risks by status** and **assumptions by status** - one small table each (side by side is fine).
4. **Open Points**: counts by status; Answered points waiting for confirmation.
5. **Needs a register update** - rows the summary found stale or wrong. Do not fix them here; the PM says `Register:` to change them.
6. **Hidden assumption**, if one decides the call: one line near the top, "assumption I'm making: X".

### How to draw the diagram

The test: the PM can read the picture on a laptop without zooming and understand it without knowing any register ID.

Why (07 Dec 2026): the PM found a diagram of bare rows "very abstract and difficult to understand". He confirmed the grouped two-column layout below as the standard.

**Layout - group by what the rows hold up, in two columns**
- `flowchart TD` (top to bottom). Never left to right.
- Title box at the top: "WHY <N> ROWS IN THE REGISTER ARE RED (<dd-Mon>)" (N = unique rows, not flag count), then one line with the count by cause (for example "6 tasks are past their due date and 2 need a re-check"), then how many groups and which group threatens the date.
- Group the red rows by what they hold up, not one box per row. Usual groups: BLOCKS THE BUILD (on the critical path), a partner or customer dependency (for example CUSTOMER SIGN-OFF), PLANS AND SPECS (late but not moving the date yet), RE-CHECK. If a WHAT CHANGED event caused rows to turn red, give it its own indigo box above the rows it touched.
- Left column = the chain to the date: the blocking group (or the Critical schedule risk), then `WHAT THIS MEANS FOR THE DATE` (dev-complete date from the settings, buffer, how late the blockers are, the call), then `NEXT STEP` (numbered, owner and date). Join them with arrows so the chain to the date is visible.
- Right column = the other groups, stacked under each other with invisible links (`B ~~~ C ~~~ D`), so the picture stays taller than it is wide.

**What each group box says**
- Label in capitals with the task count and owner(s): "GROUP 1 - BLOCKS THE BUILD (2 tasks, owner Alex)".
- Every task in plain words with its due date and the ID in brackets at the end: "test environment access, due 14-Mar (T012)". Say what the row means, not its register name.
- One line on why it matters, in everyday terms: "without it we cannot test against the real system, only against our mock server".
- In a box with many owners, group the tasks by owner: "Morgan: development testing plan (T008), ...".
- The last line of a group that is not blocking says plainly whether it moves the date: "These do not move the date today, but they pile up."
- Topic tags like [UPLOAD], [PLAN] never appear. Short forms that are not everyday words get a few plain words (WebSocket becomes "live updates approach, WebSocket").

**Colours** (modern, consistent)
- Title: dark navy `#0F172A`, white bold text.
- What changed: indigo `#6366F1`, white text.
- Plans and specs, rows to re-check: light slate `#F1F5F9`, dark text, grey border `#94A3B8`.
- Waiting on a partner or customer: amber `#FEF3C7`, dark text, border `#F59E0B`.
- Anything that touches the dates (the blocking group or Critical schedule risk, WHAT THIS MEANS FOR THE DATE, NEXT STEP): red `#EF4444`, white text.
- Init line: `%%{init: {'theme':'base','themeVariables':{'fontFamily':'Segoe UI, Arial','fontSize':'16px','lineColor':'#64748B'},'flowchart':{'nodeSpacing':30,'rankSpacing':45,'wrappingWidth':420}}}%%` (`wrappingWidth` keeps the longer box text from being squeezed).

**Render, check, deliver**
1. Write the `.mmd` file in the cloud workspace under `/mnt/user-data/outputs/` and render: `mmdc -i red.mmd -o <KEY>_Red_Rows_<YYYY-MM-DD>.png -s 2 -b white`. In the cloud workspace add `-p pp.json`, where pp.json is `{"args":["--no-sandbox"]}`; if mmdc is missing, install it with `npm i -g @mermaid-js/mermaid-cli`.
2. Open the PNG with Read and look at it. If it is wider than it is tall by more than about 1.3:1, or any box text is cramped, move groups into the right column and render again. The 07-Dec standard came out at 1568x1438.
3. Send it with SendUserFile (display: render), and copy it into the project's `PMO-output\` folder with device_commit_files.
4. In the saved report, show it as `![Why <N> rows in the register are red](<KEY>_Red_Rows_<YYYY-MM-DD>.png)` followed by the walkthrough. No mermaid code in the report or the reply.

## Step 5 - Save

Save the summary (both parts) as `PMO-output\<KEY>_Risk_Summary_<YYYY-MM-DD>.md` in the project's working folder, with the diagram PNG next to it, and say where. This is a new file each time; it is a dated report, not the register. The first lines of the report name the files read (path and saved time) and the dates used for the call, with the settings file they came from.

## Final check before handing over

- No register or Open Points file was written, and nothing was written into the scripts folder.
- Every number and row in the summary appears in `summary_data.json`; every date used for the call appears in the settings file read in this run.
- The executive summary is 400 words or fewer and in the five parts above.
- The call is tagged, names the date it is measured against, and the PM was asked to confirm it.
- Freshness warnings, if any, are stated, not hidden.
- The diagram was sent as a picture, top to bottom, in two columns with the chain to the date on the left; rows grouped, and each group says who owns it and why it matters; plain words, IDs only in brackets; no mermaid code shown.
- No em dashes; no bare register IDs; no "on track".

## Changing this skill

The change log is in `PMO_Trackers\PMO_CLAUDE\CHANGE_LOG.md`, with the rules for adding an entry. Add an entry there for every change; never edit an older one. Older history, from before this skill joined the prj-ctrl family, is copied there too.
