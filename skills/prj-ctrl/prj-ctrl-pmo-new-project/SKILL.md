---
name: "prj-ctrl-pmo-new-project"
description: "Use only when the PM's message starts with \"New PMO project:\" followed by a project name. Sets up a new PMO project's settings, register and shared list from the PMO templates by script, so the four prj-ctrl-pmo skills can run on it. Not for changing an existing project."
---

# prj-ctrl-pmo-new-project

Sets up a new PMO project the same way every time. Scripts do every step that must be identical. Claude only asks the fixed questions, saves the answers word for word, runs the scripts and shows the result. Nothing goes live until the PM says ok.

Why: the PM, 27-Nov-2026: "The output must be deterministic and predictable: scripts do every step that must be identical each time, you only collect my answers, a checker script verifies the result, and a separate blind judge checks that nothing in the settings was made up."

## House rules for this skill

- Plain, simple Indian English, full sentences, hyphens, never em dashes. Tag judgement calls [Certain], [Likely] or [Guessing].
- Keep a checklist in the chat (steps 0 to 7 below) and tick it as you go.
- Questions only in the question card (AskUserQuestion), at most 4 per card, recommended option first. Never ask what a file already holds.
- Never write, move or rename another project's files. Never delete anything: retire files into a `_to_delete` folder and say so.
- Work on the PM's laptop through the device shell. Core folder: `PMO_Trackers\PMO_CLAUDE` (find it under `$HOME/mnt/`). If it is not connected, ask the PM to connect `<your synced PMO folder>` and stop.
- Run scripts from `PMO_CLAUDE/scripts` with `python3`. Never edit a register, settings file or PROJECTS.json by hand; only the scripts write them.
- If a script refuses, show its lines word for word and fix only the answer it names, by asking that one question again.

## Step 0 - Read the live files

Read, in this run: `PROJECTS.json` (keys and aliases in use), the folder names directly under `PMO_Trackers` that start with `R_` (newest first), and check that `templates\` holds `Register_Template.xlsx`, `SharedList_Template.xlsx`, `SharedList_Template.json`, `settings_template.json`, `settings_template.md` and `judge_brief.md`. If any is missing, say which and stop.

## Step 1 - Fixed question cards (the same every time)

`<name>` is the text after "New PMO project:". `<KEY?>` is the suggested key: the first letter of each word of `<name>` in capitals, at most 6 letters (fixed rule). The release options are the 3 newest `R_` folders, newest first.

**Card 1 - The project**
1. "Project name: '<name>' - is that the full name to use?" - `Use '<name>' as typed (Recommended)` / `I'll type the full name`
2. "Short key for this project (capital letters, 2 to 12)?" - `<KEY?> (Recommended)` / `I'll type the key`
3. "Which release folder does it sit in?" - the 3 newest `R_` folders / `I'll type the folder name`
4. "Folder name for the project inside that release folder?" - `Same as the project name (Recommended)` / `I'll type the folder name`

**Card 2 - Partner and shared list**
1. "Who is the partner (the side you share a list with)?" - `I'll type the partner name` / `Not known yet`
2. "Who is the customer, if different?" - `Same as the partner (Recommended)` / `No separate customer` / `I'll type the customer name`
3. "Is there a shared list with the partner (like PartnerApp's Open Points)?" - `Yes (Recommended)` / `No`
4. "What is the shared list called?" - `Open Points (Recommended)` / `I'll type the name` (ask only if 3 is Yes; otherwise leave it out)

**Card 3 - Shared list file** (only if Card 2 question 3 is Yes)
1. "File name of the shared list (ending .xlsx)?" - `<KEY>_Open_Points.xlsx (Recommended)` / `I'll type the file name`
2. "Full Windows folder where the partner will see it?" - `I'll type the folder` / `Not decided yet - keep it in staging`

**Card 4 - Rules and dates**
1. "Customer-safe rules for the shared list?" - `Standard: nothing internal and no register IDs in the shared list (Recommended)` / `I'll type the rules`
2. "Dev-complete date?" - `I'll type the date` / `Not known yet`
3. "Is there a buffer in the schedule?" - `No buffer` / `Has a buffer` / `Not known yet`
4. "Go-live date?" - `I'll type the date` / `Not agreed yet`

**Card 5 - Words**
1. "Short forms to keep as they are (comma list)?" - `None yet (Recommended)` / `I'll type them`
2. "Glossary terms you already know (transcript says -> write; ...)?" - `None yet (Recommended)` / `I'll type them`
3. "Other names people use for this project (comma list)?" - `None (Recommended)` / `I'll type them`

The answer is the text the PM typed, or the chosen option's label with " (Recommended)" taken off. "Not known yet", "Not agreed yet" and "None yet" are answers and are saved as such. If the folder answer was "Not decided yet - keep it in staging", the project is built with the shared list in staging only; before publishing in step 6, ask for the folder (Card 3 question 2 again) and save it in answers.json.

## Step 2 - Save the answers word for word, and show them back

Write `answers.json` (all strings) with these keys and nothing else: `project_name, key, release_folder, project_folder, partner, customer, shared_list_exists, shared_list_label, shared_list_file, shared_list_folder, customer_safe, dev_complete, buffer, go_live, short_forms_keep, glossary, aliases`. "Same as the project name" saves the project name; "Same as the partner" saves the partner's name; a question not asked saves "". Do not correct spelling, add words or reformat dates.

Save it to `PMO_CLAUDE\_runs\<KEY>\answers.json`. Show it back as a two-column table (question, answer), then one card: "Are these answers right?" - `Yes, go on (Recommended)` / `Change one` (then ask only that question again and save again).

## Step 3 - Dry run, then the real run

1. `python3 new_project.py ../_runs/<KEY>/answers.json --dry-run` - show the list of files it would create, or its refusals.
2. If it refused, fix that answer (step 2) and dry-run again. Only when the dry run is clean: `python3 new_project.py ../_runs/<KEY>/answers.json`.

The real run creates, under `PMO_Trackers\<release>\<project folder>\`: `PMO_CLAUDE\project_settings\settings.json` and `<KEY>_settings.md`, `Register\PMO_Register_<KEY>_OurCo.xlsx` and `Register\Archive\`, `Shared_list_staging\<file>` (if any), and `PMO_CLAUDE\project_settings\_setup\` (answers copy, draft PROJECTS.json entry, baseline of every other project's files). It does not touch PROJECTS.json or the partner's folder.

## Step 4 - Check

`python3 check_project.py --settings "<project_settings>/settings.json"`. Every line must be PASS. On any FAIL, show the FAIL lines word for word and stop; do not work around it. If check 7 says another project's file changed, ask the PM whether he edited it himself before going on.

## Step 5 - Blind judge

1. `python3 judge_prep.py "<project_settings>"` - lists every line that is not fixed template text into `_setup/judge_lines.json`.
2. Bring into the cloud workspace only these four files: `_setup/answers.json`, `<KEY>_settings.md`, `settings.json`, `_setup/judge_lines.json`, plus `templates/judge_brief.md`.
3. Start a fresh agent (Agent tool, general-purpose). Its prompt is the text of `judge_brief.md` plus the four file paths, and nothing else: no chat, no summary, no hint of what Claude expects. It returns the verdict JSON.
4. Save the verdict on the laptop as `_setup/judge_verdict_in.json` and run `python3 apply_judge.py "<project_settings>" "<project_settings>/_setup/judge_verdict_in.json"`. The script, not Claude, turns every "not backed" line into "Not set - ask the PM" (or removes a glossary row).
5. Run step 4 again. It must pass. If it fails because the judge blanked a fact the register also uses (for example the partner), show the FAIL line and the judge's reason, ask the PM for the right answer, save it in answers.json, move the project folder into `PMO_Trackers\_to_delete\`, and start again at step 3.

## Step 6 - Show the result, then wait for ok

Show, in plain words: the files created (paths), the check result (counts of PASS), the judge result (how many backed, every line changed and why, every HELD line), and every fact that still reads "Not set - ask the PM". Then one card:

"Make <name> live now? This adds <KEY> to PROJECTS.json" (+ "and copies the shared list to <folder>" if there is one) - `Yes, make it live (Recommended)` / `Not yet - leave it as a draft`.

Only on yes:
1. If there is a shared list: `python3 new_project.py ../_runs/<KEY>/answers.json --publish`. It copies the list to the partner's folder, writes that folder into settings.json, and moves the staging copy to `_to_delete`. If the partner's folder is not connected, ask the PM to connect it (the desktop app's + menu, Add folder) and run it again; do not go to the next step until it works. This is the only write into a partner's folder, and it happens only after the ok.
2. `python3 new_project.py ../_runs/<KEY>/answers.json --register`
3. `python3 check_project.py --key <KEY>` - every line must be PASS.

On "not yet", nothing is changed and the draft stays where it is. If the PM later says "New PMO project: <name>" again and a `PMO_CLAUDE\_runs\*\answers.json` has that project_name, do not ask the cards again and do not run new_project.py again (it would refuse): run step 4, show step 6 again and wait for ok.

## Step 7 - The line for the claude.ai Project

Tell the PM the one line to put in that claude.ai Project's instructions, exactly:

`PMO project: <name>`

Say that the full name and the key `<KEY>` both work in that line, because both are aliases in PROJECTS.json.