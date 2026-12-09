# visual - Claude skills for explaining things with pictures

| Skill | Say this | What it does |
| :--- | :--- | :--- |
| [`show-me`](show-me/SKILL.md) | `/show-me` | Explains the current topic with the smallest visual that makes the point: a drawn top-to-bottom diagram, a short code sketch, or a published one-page HTML view |

Diagrams are rendered as pictures (never shown as Mermaid code), always top to bottom, with a plain sentence in every box, so they read well on a phone.

## Credit and licence

`show-me` is adapted from the show-me skill in [humanlayer/skills](https://github.com/humanlayer/skills/tree/main/plugins), Copyright (c) 2026 HumanLayer, released under the MIT License. The original licence text is kept next to the skill in [`show-me/LICENSE`](show-me/LICENSE). Changes here: diagrams are rendered as top-to-bottom pictures instead of shown as Mermaid code, a plain walkthrough goes under each visual, and HTML pages are published as a link instead of opened with `open`.
