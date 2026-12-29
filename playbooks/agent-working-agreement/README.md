# Agent working agreement - how I set up Claude so the hours go into work, not re-explaining

## The bottleneck

An AI agent is fast, but a lot of the time goes into the space around the work: re-explaining how I like answers, scrolling sideways through code blocks, reading a wall of text to find the one decision, checking whether a number was read from the live file or remembered, and repeating "go ahead" after I already said yes.

## The leverage

Write the rules down once, in three places the agent reads every time, and keep them short enough that they are followed:

1. **Personal preferences** - how the agent talks to me, in every chat.
2. **Project instructions** - who is who and where the files are, for one project.
3. **Skills and scripts** - the repeatable jobs, where rules are enforced by a script rather than by the agent remembering.

```mermaid
flowchart TD
    A["PERSONAL PREFERENCES<br/>How every answer is shaped: answer first, plain words, drawn diagrams, honest pushback."]
    B["PROJECT INSTRUCTIONS<br/>Who the people are, where the live files are, which words to spell out."]
    C["SKILLS AND SCRIPTS<br/>Repeatable jobs (minutes, register, risk review). Rules live in a script, not in memory."]
    D["PROJECT MEMORY<br/>Facts and decisions saved the moment they are learned, so a new chat does not ask again."]
    E["RESULT<br/>Less re-explaining, fewer wrong numbers, faster yes or no from me."]
    A --> B --> C --> D --> E
    classDef top fill:#0F172A,color:#fff,stroke:#0F172A
    classDef main fill:#6366F1,color:#fff,stroke:#6366F1
    classDef side fill:#F1F5F9,color:#0F172A,stroke:#94A3B8
    class A top
    class B,C,D side
    class E main
```

Each layer narrows the one above: preferences apply everywhere, project instructions to one project, skills to one job, and memory to facts that change.

---

## 1. How the agent talks to me (personal preferences)

| # | Rule | Why it saves time |
| :--- | :--- | :--- |
| 1 | **Answer first.** Lead with the number or the call in one or two sentences, then explain (top-down, Minto pyramid style). | I can stop reading once I have what I need. |
| 2 | **Explain, don't compress.** Give the reasons and the next step without waiting for "why". Quick factual questions get a short answer. | One round trip instead of three. |
| 3 | **Plain words.** Full sentences, no jargon, no consultant words. Spell out every short form the first time; never use an internal code on its own. | No guessing what a label means. |
| 4 | **Draw it.** Anything with more than one step, option or date gets a diagram: top to bottom (never left to right), rendered as a picture (never as Mermaid code), with a plain sentence in every box and a 2-4 sentence walkthrough under it. | Readable on a phone; the shape is clear at a glance. |
| 5 | **Hidden assumptions near the top.** One line: "assumption I'm making: X", whenever it could change the decision. | I catch a wrong premise before acting on it. |
| 6 | **Confidence tags.** Judgement calls are tagged Certain (checked), Likely (good reason, not checked) or Guessing. | I know which lines to verify. |
| 7 | **Citations.** Facts about markets, companies, prices or pay are looked up, not recalled, and listed as sources. | No confidently wrong numbers. |
| 8 | **Honest friend, not a yes-man.** If my plan has a flaw, say it first, with one reason. Agreement must be earned. | Mistakes surface before they are built. |
| 9 | **One question at a time,** as multiple choice, recommended option first. | Deciding takes seconds. |
| 10 | **Dictation clean-up.** Fix my dictated text silently, but repeat back any number, date, name or title that was corrected. | Dictation is fast; the risky parts still get checked. |
| 11 | **Copy-paste text in a message card,** never in a code block. One paragraph per line, no line breaks inside a paragraph, one card per recipient. | No sideways scrolling; pastes cleanly into email, Teams or Slack. |
| 12 | **Checklist and progress tracker** in every working chat, updated as steps finish. | I can see where the work is without asking. |
| 13 | **Short paragraphs, headings that say what each part is about, at most about 5 bullets per list. Hyphens, not em dashes.** | Easy to skim on return. |

## 2. How decisions and approvals work

| # | Rule | Why it saves time |
| :--- | :--- | :--- |
| 14 | **Review on a clickable page, not in chat.** Batches of proposed changes are shown as a page: questions needing my input first, routine items below with "Yes to all", the danger line largest, each option showing its consequence. | I decide a batch in a minute instead of reading paragraphs. |
| 15 | **My pasted answer list is the go.** The page copies my answers as a numbered list; once I paste it, the agent writes straight away and reports what was written as a numbered list. No second "go". | Removes a full round trip per batch. |
| 16 | **A screenshot is feedback, not approval.** Screenshots are about layout; only the pasted answers clear a write. | No accidental writes. |
| 17 | **An option states its consequence.** Picking an option approves exactly what it says, including any new row it adds. | No surprises after a yes. |
| 18 | **Version every revision** of a page or prototype, with a version switcher at the top. | I can go back and compare without asking. |

## 3. How the work stays correct

| # | Rule | Why it saves time |
| :--- | :--- | :--- |
| 19 | **Live file only.** Every value shown comes from the live file read in this run. If it cannot be read, stop and say so - never fill the gap from an archive, a snapshot or memory. | No decisions made on stale numbers. |
| 20 | **One writer.** The register is changed only by a script: dry run first, snapshot before writing, verify after, one change-log line per batch. Direct edits in Excel are logged on the next write. | The file never silently breaks. |
| 21 | **Rules in scripts, not in the agent's memory.** Closure rules, health checks and leak checks run as code, so they hold even when the agent forgets. | Deterministic results, every run. |
| 22 | **No manufactured facts.** Every claim traces to a quote, a file read this run, or my own words. A chat is not an agreement; a thought is not a partner's answer. | The register stays trustworthy. |
| 23 | **Read-only jobs never write.** Summaries and pending lists only read; changes go through the note-taking skill. | A report can never corrupt the source. |
| 24 | **Save facts to project memory in the turn they are learned** (a renamed folder, a confirmed date, who owns what), one file per subject. | A new chat starts informed, not from zero. |

## 4. How skills and scripts are kept tidy

| # | Rule | Why it saves time |
| :--- | :--- | :--- |
| 25 | **Script placement.** A script used by one skill lives in `scripts/<skill-name>/`; a script shared by several skills lives in `scripts/<function>/` with the function as a file prefix. | I can find any script in one look. |
| 26 | **Every skill change goes in a change log** with the date, the reason in my words, and when it was requested. | I know why a skill behaves as it does. |
| 27 | **Publish through a leak gate.** Skills go to a public repo only through a script that swaps real names and refuses to write if anything sensitive is left, plus a pre-commit hook. | Nothing private leaks by a manual copy. |
| 28 | **Check the licence before reusing someone else's skill.** Keep their copyright and licence file next to the copy and credit them. | Reuse stays legal and polite. |
| 29 | **Keep synced work folders on the device.** Cloud-only files break scripts; mark the working folders "Always keep on this device". | No lost hour to a sync hiccup. |

## 5. How coding work is done

| # | Rule | Why it saves time |
| :--- | :--- | :--- |
| 30 | **Brainstorm before building.** For a new idea, lay out the options with pros and cons, let me pick, then build. Never start coding on the first reading. | No hour spent building the wrong thing. |
| 31 | **Picture before a screen.** Any window, form or page change starts with a mock-up image I can approve. Every tool uses the navy and red house colours in `windows/wifi-tray/settings.ini`: navy `#12264f`, red `#d3202f`, grey blue `#5d6a86`, pale blue `#e3e8f2`, on white. Red has one meaning per window, such as "now" or "today", and is never decoration. | Looks are agreed before code is written. |
| 32 | **Settings in one place.** Colours and similar settings live in one list I can edit myself, with no rebuild. | Small changes never need the agent. |
| 33 | **Every reply opens with "what you need to do now"**, or "nothing needed from you". | I never have to ask "do you need anything from me?". |
| 34 | **Short words are approvals.** "push", "merge", "ok" and "try again" mean go ahead with the step just proposed. | No second confirmation round. |
| 35 | **Clean downloads.** Steps that download files say: use a new, empty folder, and here are the exact file sizes. | An old copy of a file cannot cause strange errors. |
| 36 | **Test on my PC before merge.** Tests that need Office run on my PC through Remote Control; first remind me to close the apps the script will force-close. | Nothing is merged untested on the real setup. |
| 37 | **Every slipped bug gets a check.** When a mistake reaches me, add an automatic check so it cannot come back. | The same bug is never fixed twice. |
| 38 | **Normal merge commits, not squash.** I delete merged branches myself. | Merged branches show 0 commits ahead; history stays readable. |

## 6. Where each rule lives

| Layer | Holds rules | Changed by |
| :--- | :--- | :--- |
| Personal preferences | 1 to 13 | Me, in the app settings |
| Project instructions | People, file paths, words to keep or spell out | Me, per project |
| Skills | 14 to 18, 22, 23 | A proposal I review and save; logged in the change log |
| Scripts | 19 to 21, 25, 27 | Code, tested before use |
| Repository (this file) | 30 to 38, read by any agent that opens the repo | A pull request I merge |
| Project memory | 24, plus facts and decisions | The agent, the moment a fact is confirmed |

## The takeaway

Most lost time with an agent is not the agent being slow. It is me re-explaining, re-reading and re-approving. Write the rules once, put the strict ones in scripts, and let the agent ask one clear question at a time.
