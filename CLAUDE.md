# Notes for Claude Code in this repository

Read `playbooks/agent-working-agreement/README.md` before starting work. Section 5, "How coding work is done", holds the owner's standing rules. The short version:

- Brainstorm options with pros and cons and let the owner choose before building.
- Show a mock-up image before any window, form or page change. Use the navy and red house colours in `windows/wifi-tray/settings.ini`; red has one meaning per window.
- Keep settings such as colours in one editable place, with no rebuild.
- Open every reply with "what you need to do now", or "nothing needed from you".
- "push", "merge", "ok" and "try again" are approvals of the step just proposed.
- Download steps: a new, empty folder, with exact file sizes.
- Office macro tests run on the owner's PC through Remote Control before merge. Remind the owner to close MS Project and Excel first.
- Add an automatic check for every bug that slipped through. After any macro change, rerun `tests/static_checks.py` and `tests/Run-LeaveExportTests.ps1`.
- Normal merge commits, not squash. The owner deletes merged branches.
- Never put API keys or passwords in this public repository.
