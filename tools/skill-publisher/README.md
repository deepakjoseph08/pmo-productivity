# Skill Publisher - move Claude skills into this repo with nothing sensitive in them

## The bottleneck

My Claude skills are written for real work, so they hold real names: the company, the customer, the partner's system, the product, team members, and folder paths on my laptop. Copying a skill into a public repo by hand means reading every line and hoping nothing slips through. One missed name stays in git history for good.

## The leverage

One script does three things, in a fixed order, every time:

1. **Replace** - swaps every sensitive term for a neutral one (company -> `OurCo`, partner -> `PartnerCo`, people -> made-up first names, laptop path -> `<your synced PMO folder>`), fixing "a/an" and sentence-start capitals as it goes.
2. **Gate** - scans the result again. If any sensitive term is still there, or the text holds an email address, a Windows user folder, a network share, a web link, a ticket key, a GUID, a phone number or a token, it **writes nothing** and lists file and line.
3. **Write** - only after a clean gate, writes the skill into `skills/<series>/<new-name>/`.

A pre-commit hook runs the same gate on every staged file, so nothing gets past by a manual edit either.

```mermaid
flowchart TD
    A[Skill folder<br/>with real names] --> B[Replace terms<br/>from the private map]
    B --> C{Leak gate:<br/>any leftover term<br/>or leak pattern?}
    C -- Yes --> D[BLOCKED<br/>nothing written<br/>file and line listed]
    D --> E[Add a rule to the map<br/>or reword the skill]
    E --> B
    C -- No --> F[Write to skills/series/new-name/]
    F --> G[Human read of every changed line]
    G --> H{Pre-commit hook:<br/>gate again on staged files}
    H -- Hit --> D
    H -- Clean --> I[Commit and push]
    classDef bad fill:#FDE2E1,stroke:#E5484D,color:#641723
    classDef good fill:#DCFCE7,stroke:#16A34A,color:#14532D
    classDef step fill:#E0E7FF,stroke:#6366F1,color:#1E1B4B
    class D,E bad
    class F,I good
    class A,B,G step
```

The gate is checked twice, once by the script and once at commit, because a skill can be edited by hand after it is published.

## The private map - the one rule that matters

The list of sensitive words is itself sensitive: it names the customer, the partner and the team. So it **never** goes in this repo.

- Keep it outside the repo, for example next to your own PMO files, as `redaction_map.private.json`.
- `.gitignore` already refuses any `*.private.json` and `redaction_map*.json` file, except the made-up example.
- Start from [`redaction_map.example.json`](redaction_map.example.json). Every name in it is made up.
- Hits on map terms print as `(hidden)`, so a terminal screenshot or a CI log never shows the real word.

Map fields:

| Field | What it does |
| :--- | :--- |
| `rename_skills` | Text swap on skill folder names and every mention of them, for example `prj-ctrl-acme-pmo` -> `prj-ctrl-pmo` |
| `replace` | `find` -> `with`. Options: `ignore_case` (default true), `whole_word` (default true), `gate` (default true; set false for a term you swap for reuse but which is not secret, like your own public name). Longest `find` runs first |
| `block` | Terms with no safe swap. Any hit stops the publish so you decide by hand |
| `allow` | Exact strings the generic checks may let through, for example `UTF-8` |
| `allow_link_prefixes` | Web links that are fine to publish, for example `https://github.com/` |

## Setup (once per machine)

```bash
# 1. Turn on the commit guard in this repo
git config core.hooksPath .githooks
git config pmo.redactionMap "/full/path/to/redaction_map.private.json"

# 2. Check the guard works: this must print PASS
python3 tools/skill-publisher/publish_skills.py scan --map "/full/path/to/redaction_map.private.json" .
```

On Windows, use Git Bash for the hook, and `python` if `python3` is not on the path.

## Daily use

Each skill series has its own folder under `skills/`, for example `skills/prj-ctrl/`. Publish a series into its folder with `--only <series prefix>`.

```bash
MAP=/full/path/to/redaction_map.private.json

# Try first - shows the swaps per rule and the gate result, writes nothing
python3 tools/skill-publisher/publish_skills.py publish --map $MAP \
    --src <folder holding your skills> --only prj-ctrl- --dest skills/prj-ctrl --dry-run

# See every changed line, before and after (prints real names, so only on your machine)
python3 tools/skill-publisher/publish_skills.py diff --map $MAP --src <folder> --only prj-ctrl-

# Publish for real, then commit (the hook runs the gate again)
python3 tools/skill-publisher/publish_skills.py publish --map $MAP --src <folder> --only prj-ctrl- --dest skills/prj-ctrl
git add skills && git commit -m "Publish prj-ctrl skills"
```

Where `--src` points:

| The skill lives in | Point `--src` at |
| :--- | :--- |
| A plain skills folder | The folder that holds the skill folders |
| A plugin | The plugin's `skills/` folder (the one next to `.claude-plugin/`) |
| One skill only | That skill's own folder (the one holding `SKILL.md`) |

A new skill follows the same path: write it in your own skills folder, then publish it with `--only <its name>`. A new series gets a new folder, for example `--dest skills/<new-series>`, and a line in `skills/README.md`.

### Worked examples and real events

Word swaps hide names, not stories. A worked example copied from a real meeting still tells the story with new names on it. For those, add a passage rule to the private map: the exact sentence as `find` (with `"whole_word": false, "ignore_case": false`) and an invented sentence as `with`. Long rules run first, so the passage is replaced before its names are. Then add the real fact itself (a date, a code name) to `block`, so a reworded copy cannot slip through later.

## What the gate cannot do

The gate catches **known words and known shapes**. It cannot catch a sensitive fact written in plain words, for example "the customer cut the budget in March", or a new person's name that is not in the map yet. So the human read of the `diff` output is part of the process, not an extra. When it finds something, add a rule to the map, so the next run catches it on its own.

## The takeaway

Clean a skill with a script and a list of words. Make it safe with a gate that refuses to write, and keep the list of words out of the place you are protecting.
