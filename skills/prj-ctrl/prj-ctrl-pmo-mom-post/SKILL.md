---
name: "prj-ctrl-pmo-mom-post"
description: "Use when the PM types /prj-ctrl-pmo-mom-post or starts a message with \"MoM:\" plus a meeting transcript link or .docx. Turns the transcript into minutes he approves before posting. Not for \"Register:\" notes, register fixes, the weekly risk review or a pending list - those have their own prj-ctrl skills."
---

# MoM post from a meeting transcript

The PM is the delivery manager. After each project meeting he posts the minutes in the meeting's Teams chat and the common meeting mail. This skill turns a transcript (a Word document on SharePoint or Teams, or an attached .docx) into minutes the attendees can scan in under a minute. One job only: transcript to an approved post.

Shared rules for every PMO project live on the PM's computer in `PMO_Trackers\PMO_CLAUDE\` (device shell: find `PMO_Trackers` under `$HOME/mnt/`; core rules in `PMO_CLAUDE/rules/`, scripts in `PMO_CLAUDE/scripts/`, the project list in `PMO_CLAUDE/PROJECTS.json`). Each project's own settings (files, glossary, short forms to keep, customer-safe names, dates) are in the settings folder that PROJECTS.json names.

**Which project (always first):** take it from the claude.ai Project's instructions ("PMO project: <name>"); else from the meeting title or transcript when exactly one project key or alias in PROJECTS.json matches; else ask the PM in the setup question card. Never guess. Say "Project: <name>" in one line. A meeting that matches no project still gets minutes, with no glossary auto-applied and no register hand-off. If the core folder cannot be reached, say so in one line, carry on, and put every doubtful term in the "may be wrong" list.

## The non-negotiable rule - no manufactured facts

The post is often shared with the customer. A wrong "agreed" or a made-up owner damages trust in every other line.

- Every claim (a bullet, a status, an owner, a due date, a risk) is backed by a word-for-word quote from the transcript, with speaker and timestamp.
- A claim says only what the quote says. "I'm okay with that, but can't you..." is NOT agreement. "I need to confirm" is NOT alignment. "I think the PM got access" is NOT "the PM has access". Agreement to one example is NOT agreement to the general rule.
- Never describe a discussion in the wording of an assumption, slide or register row. Use the speaker's words.
- Pronouns and vague words ("this", "them", "the team") are not resolved by Claude. If the meaning matters, ask the PM and record "clarified by the PM, <date>".
- What cannot be backed is left out, written as "Not stated in meeting", or asked. Never guessed.
- Claude's own opinions and risk judgements never go into the post. They go below the divider line.

## Scope

- Do not load any other transcript, meeting-notes or communication skill (for example transcript-analysis, meeting-notes, comms-os). Browser and file-reading helpers are fine. The only other skill this one hands to is prj-ctrl-pmo-register-note (Step 7).
- If a step cannot be done, stop and say exactly what is blocked. Never fall back to another skill or format.
- Do not post, send or share anything. The PM pastes the minutes himself.
- This skill never opens or writes the register or Open Points.

## Checklist (copy into the reply and tick as you go)

- [ ] 1 Transcript read end to end (last speaker turn confirmed)
- [ ] 2 Setup questions answered (audience, focus, meeting type, register)
- [ ] 3 Ledger built for in-scope topics; quote check 0 failures
- [ ] 4 Unclear points asked, answers recorded
- [ ] 5 Gate 1: ledger approved (and gist line given or skipped)
- [ ] 6 Gate 2: post approved bullet by bullet
- [ ] 7 Post delivered inline, saved; register hand-off offered if the flag is on

## Step 1 - Get and read the transcript, read-only

- The source comes with the command: a link or an attached .docx. If neither is there, ask and wait.
- Attached file: convert to text (`pandoc -t plain --wrap=none`) and keep the text file as `transcript.txt`.
- Link: open it in Claude in Chrome, read-only. Word Online may open in editing mode: never click into the text or type. Read with page-reading tools only and save the text to `transcript.txt`.
- Read the whole transcript, start to end. Confirm the last speaker turn has been read before drafting.
- Sign-in needed: ask the PM to sign in or attach the file. Text unreadable: ask before downloading the .docx (name the file and source; a download needs his yes every time). Never guess at content that could not be read.

## Step 2 - Check the recording, then ask the setup questions

Why: the PM used to cut 35-55% of drafted lines because they were out of scope, and one recording turned out to be a short internal debrief, not the customer meeting its title named.

1. Note: length and meeting date/time from the header (this date turns relative dates into real ones); whether the first turn starts mid-sentence; who speaks, and whether anyone from the customer or partner side speaks; the main topics with time ranges; whether the meeting is about the PartnerApp integration.
2. Read the project's settings file (glossary and short forms to keep) and `rules/03_short_forms.md`. Glossary rows belong to that project only; never apply one project's glossary to another project's meeting.
3. Ask ONE question card (up to 4 questions):
   - **Audience**: internal team / partner / customer.
   - **Focus**: all topics, or only some (multi-select, max 4 options; group small topics).
   - **Meeting type** (only when the recording is short, starts mid-sentence, or has no customer speaker but a customer-facing title): full meeting, or internal follow-up after it?
   - **Register** (only when a topic touches the PartnerApp integration and the command had no `+register`): also update Open Points and the register after the post? Options: Yes / No. Default No.
4. Use the answers: build the ledger only for in-scope topics; name an internal follow-up or a partial focus in the title; for an outside audience, internal-only items (capacity, internal tooling, Claude commentary) stay out unless the PM asks. Register flag is ON only when the command carries `+register` or the PM said Yes, and the meeting is about the PartnerApp integration; if `+register` came with a non-PartnerApp meeting, say so in one line.

## Step 3 - Build the claims ledger and run the quote check

Save every in-scope claim as one entry in `ledger.json`:

`{"id": "N3", "section": "Next steps", "claim": "Alex: share the sample file", "speaker": "Alex Lee", "timestamp": "9:20", "quote": "I'll send you the sample file by Friday", "clarified_by": null}`

- `section` is the post group (Step 6). `quote` is word for word; `...` joins two pieces of one passage. Apply the glossary and short forms in `claim`, never in `quote`.
- Owners and due dates only if someone was given it or took it on, quoted; otherwise "Not stated in meeting".
- Decisions only when settled. Disagreement or "I need to confirm" is an open item.
- Risks only when people raised them. Claude adds none of its own.
- A register ID (A12, R009 ...) is named only when the speaker named that topic; otherwise ask.
- Relative dates become real dates from the meeting date, written as "yesterday (22 Oct)". The quote keeps the original word. No meeting date in the header or title: ask first. A recurring slot the PM names ("the Monday partner catch-up") stays a slot.
- Run `python3 check_quotes.py transcript.txt ledger.json` from `PMO_Trackers\PMO_CLAUDE\scripts\` (this one script needs no project name). Repeat until 0 failures: fix the quote from the transcript, drop the claim, or ask. The script proves the words were said, not that the claim matches them; re-read each claim against its quote after it passes.

## Step 4 - Ask, do not assume

- Collect every unclear point: a garbled line, a pronoun, a one-word answer with an unclear target, a status that could go two ways, a term not in the glossary.
- Every question shows the exact quote, timestamp and 2-3 options, recommended first. Up to 4 independent questions per question card; one whose options depend on an earlier answer waits. Decision-critical first; mangled terms can wait for Gate 1.
- Record answers as `clarified_by: "the PM, <date>"`. A short or unclear answer gets the narrowest reading that fits, flagged in one line ("assumption i'm making: 'Drop' = drop the whole item"). Never widen it. The PM unreachable: leave the item out or mark it "unclear in transcript".

## Step 5 - Gate 1: the PM approves the ledger

- Show the ledger grouped by post group, every line: ID, claim, quote with timestamp.
- List unstated fields (owner, due date) as numbered questions.
- Ask the gist, labelled G: "In one line, what does this meeting mean for the program?" His answer becomes the Direction group, in his words; recorded `clarified_by: "the PM, <date> (gist)"`. Skipped = no Direction group. Claude never writes its own "so what".
- Show the out-of-scope topics line ("Left out per your focus: ...") and the "may be wrong" terms.
- Reply format, one line: `approved` | `keep D1 O6` | `drop N1` | `fix C3: <text>` | `move D2 to open items` | `Q1: Morgan` | `G: <one line>`. "Ignore" or "Drop" before a pasted line drops that whole item; "Keep only X, Y" under a group drops the rest.
- Answers with no `approved` and no drops count as approval; say so in one line at Gate 2. An unanswered question takes "Not stated in meeting", said below the post.
- Corrections update the ledger; re-run the quote check.

## Step 6 - Gate 2: the grouped-bullet post

Why: the grouped bullets ARE the post (the PM, 26 Oct 2026); a paragraph summary plus separate sections repeated itself. And compression loses context: "proposed so the report works for every region" once became "a quick fix so the team can close the ticket".

Groups, in this order, leaving out empty ones: **Direction** (G only) | **Progress** | **What <party> told us** (or **Key findings**) | **Decision** (label **Decision (in principle)** when said so; when one of several options was picked, add one bullet with the other option and the speaker's reason against it) | **Still open** | **Next steps** ("Name: action (due)") | **Risks raised**.

- Every approved item lands in exactly one group. One idea per bullet; merge two only if no qualifier is lost.
- Every bullet keeps all its qualifiers: status ("proposed", "in principle", "to be confirmed by X"), the speaker's own reason, conditions ("if", "subject to", "may"), owner and date or "date not stated in meeting".
- Linking words ("so", "because") only when a speaker said that link. No filler ("productive", "aligned", "good progress") unless quoted.
- Show the draft exactly as it will be delivered, then a short map: one line per group with its ledger IDs and the qualifiers kept, and any qualifier dropped on purpose.
- Reply format: `approved` | `fix Next steps 2: <text>` | `drop Risks 3` | `move <ID> to <group>`. A bullet the PM rewrites is used as he wrote it, recorded `clarified_by: "the PM, <date> (post)"`.
- If the PM is not reachable, the post is not final; tell him it is waiting on Gate 2.

## Step 7 - Deliver

Why inline: on 26 Oct 2026 text copied from a code block showed `**` as stars in Teams; the rendered post pasted cleanly.

1. Post inline, rendered markdown, no code or quote block, nothing between the title and the last bullet:
   - **MoM: <meeting name> (<date>)** in bold (name and date from the transcript or file title; ask if neither has them).
   - "Attendees: " with first names on one line; only people who speak in the transcript.
   - The approved groups as bold headings with "-" bullets. No summary paragraph, no tables.
   - Third person only, everyone by name, the PM included. Plain hyphens, never em dashes. Each bullet one continuous line.
2. Then `---` and below it: the Gate 2 map; "Auto-corrected: ..."; terms changed without glossary confirmation; terms that may still be wrong; skipped questions and the default applied; "Glossary additions to save".
3. Save as `MoM_<YYYY-MM-DD>_<meeting name>.md` in the project's working folder named in its settings (for PartnerApp: `PartnerApp OurProduct Integration\PMO_CLAUDE`), or the working directory and send it, if the folder is not connected. Say where.
4. Register flag ON: say in one line "Next: Open Points and register update from this meeting", and when the PM agrees, load prj-ctrl-pmo-register-note with the approved `ledger.json` and `transcript.txt` as its source.

## Final check before delivering

- The post is word for word the version approved at Gate 2; every bullet traces to an approved ledger entry that passed the quote check.
- Every item appears once; Decision holds only settled things; every name appears in the transcript; every relative date is a real date or a named slot.
- No internal short form, symbol shorthand or bare register ID in Claude's wording; no em dashes.

## Worked example of the failure this skill prevents

Transcript (Alex, 10:15): "...if we send the start dates by hand for now, that works. I can live with that, but can we not, as another option, [read them from the plan]?"

- WRONG: "Alex said sending dates by hand and re-sending them every week is acceptable" - "every week" was never said, one example became a rule, and the "as another option" was dropped. The quote check fails on it.
- RIGHT: "Alex: sending start dates by hand 'works, I can live with that', but asked whether the dates could be read from the plan (10:15-10:40). Status: Open question."

## Changing this skill

The change log is in `PMO_Trackers\PMO_CLAUDE\CHANGE_LOG.md`, with the rules for adding an entry (requested at, proposed at, time spent). Add an entry there for every change; never edit an older one.