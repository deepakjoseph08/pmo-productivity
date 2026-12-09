# Claude skills

Skills are folders of instructions that Claude loads for a particular job. Each series lives in its own folder, and every skill is one folder holding a `SKILL.md`.

```
skills/
  README.md                    <- this page
  prj-ctrl/                    <- series: running a PMO project
  visual/                      <- series: explaining things with pictures
    README.md                  <- what the series does, in what order
    prj-ctrl-pmo-<name>/
      SKILL.md                 <- one skill
```

| Series | Skills | What it is for |
| :--- | :--- | :--- |
| [`prj-ctrl`](prj-ctrl/) | 6 | Meeting minutes, register updates, weekly risk review, pending list, risk summary and new-project setup for a delivery project with a partner |
| [`visual`](visual/) | 1 | `/show-me`: explain the current topic with a drawn diagram, a short code sketch or a one-page HTML view |

## How skills get here

No skill is copied in by hand. Each one goes through [`tools/skill-publisher`](../tools/skill-publisher/), which swaps real names for neutral ones (`OurCo`, `PartnerCo`, `PartnerApp`, `OurProduct`, made-up first names) and refuses to write if anything sensitive is left. A pre-commit hook runs the same check on every commit.

## Using a skill yourself

Copy a skill folder into your own Claude skills (for example `~/.claude/skills/` for Claude Code), or upload the folder as a skill in Claude. Read the series README first: some series depend on local scripts that are not in this repo.
