# prj-ctrl - Claude skills for running a PMO project

Six Claude skills that keep a delivery project's paperwork honest. Every line in the minutes, the register or a summary must trace back to a word-for-word quote, a file read in the same run, or the PM's own words. Nothing is written to a file until the PM clears it.

| Skill | Say this | What it does | Writes? |
| :--- | :--- | :--- | :--- |
| [`prj-ctrl-pmo-new-project`](prj-ctrl-pmo-new-project/SKILL.md) | `New PMO project:` + name | Sets up a new project's settings, register and shared list from templates, by script | Yes, after ok |
| [`prj-ctrl-pmo-mom-post`](prj-ctrl-pmo-mom-post/SKILL.md) | `MoM:` + transcript link or .docx | Meeting transcript -> quote-checked claims ledger -> minutes the PM approves in two gates | No (post is pasted by the PM) |
| [`prj-ctrl-pmo-register-note`](prj-ctrl-pmo-register-note/SKILL.md) | `Register:` + chat, email or thought | Proposes changes to the shared Open Points list and the internal register | Yes, after clearance |
| [`prj-ctrl-pmo-weekly-risk-review`](prj-ctrl-pmo-weekly-risk-review/SKILL.md) | "weekly risk review" | Re-checks every active risk, re-scores with evidence, gives the top 3 to 5 for the weekly catch-up | Yes, after clearance |
| [`prj-ctrl-pmo-whats-pending`](prj-ctrl-pmo-whats-pending/SKILL.md) | "what's pending" | Everything waiting on someone, grouped by who must act | Never |
| [`prj-ctrl-pmo-risk-summary`](prj-ctrl-pmo-risk-summary/SKILL.md) | "risk summary" or "meeting prep" | A 2-3 minute executive summary with an overall call (Safe, Conditional or Slipping) and a drawn diagram | Never (saves a dated report only) |

```mermaid
flowchart TD
    N[prj-ctrl-pmo-new-project<br/>once per project] --> M[prj-ctrl-pmo-mom-post<br/>after each meeting]
    M -- approved ledger --> R[prj-ctrl-pmo-register-note<br/>update Open Points and register]
    C[Chat, email or own thought] --> R
    R --> W[prj-ctrl-pmo-weekly-risk-review<br/>every Monday]
    R --> P[prj-ctrl-pmo-whats-pending<br/>any time]
    R --> S[prj-ctrl-pmo-risk-summary<br/>before a meeting]
    classDef setup fill:#E0E7FF,stroke:#6366F1,color:#1E1B4B
    classDef write fill:#FEF3C7,stroke:#D97706,color:#78350F
    classDef read fill:#DCFCE7,stroke:#16A34A,color:#14532D
    class N setup
    class M,R,W write
    class P,S read
```

Setup runs once per project. Minutes feed the register. The weekly review changes the register, while the pending list and the risk summary only read it (green boxes).

## Two files, two audiences

- **Open Points** - a short list shared with the partner and read out in joint meetings.
- **The register** - internal only: assumptions, tasks, risks, decisions and a change log, including judgements the partner should not read.

The skills never copy anything from the register into Open Points unless the PM clears that exact row.

## What is not in this repo

These skills call a local `PMO_CLAUDE` folder that holds the rules files (`rules/01` to `08`), the scripts (`check_quotes.py`, `register_write.py`, `register_check.py`, `cross_file_check.py`, `register_summary_data.py`, `review_page_build.py`, `new_project.py` and others), the templates and `PROJECTS.json`. That folder is not published, so the skills are here as a reference design, not a ready-to-run kit.

## Names in these files

Real names were swapped out by [`tools/skill-publisher`](../../tools/skill-publisher/): `OurCo` is the delivery company, `PartnerCo` the partner, `PartnerApp` and `PartnerAPI` the partner's system, `OurProduct` the product, `EndCustomer` the customer, and people carry made-up first names. Worked examples (quotes, dates, task names) are invented.
