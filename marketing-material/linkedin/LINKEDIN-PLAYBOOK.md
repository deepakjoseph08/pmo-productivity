# LinkedIn playbook for #QuickPMO posts

How every LinkedIn post about a tool in this repo is written, designed, approved and filed.
Learned from the first post, "Who is on leave today?" (08-Dec-2026). Follow this for every new post.

## 1. What a #QuickPMO post is

- One real PMO pain from Deepak's own work, and the small tool that fixed it.
- Written in first person, in Deepak's voice: plain, honest, and specific.
- Every post points to working, open-source code in this repo (MIT licence).

## 2. Shape of the post: pain, then action, then solution

| Part | What goes in it |
|---|---|
| Hook (1 to 2 lines) | A real moment under pressure, e.g. "Stand-up starts in 30 seconds. Someone asks..." |
| 😩 THE PAIN | How it was done before, step by step, and what it cost (time, mistakes). Use real numbers, e.g. "nearly 2 minutes". |
| 🎯 THE ACTION | The one question that changed the approach, e.g. "What do I actually open this report for?" |
| ✅ THE SOLUTION | What the tool does now, in 3 short emoji bullets, and what the person does with it day to day. |
| 🧪 Proof | How it was tested, e.g. "55 automated checks on my own machine". |
| 💡 Lesson | One line that applies beyond this tool. |
| 🔓 Code link | "It's open source (MIT licence)..." plus one link to the code folder on main. |
| 💬 Question | One question that invites readers to reply. |
| Hashtags | #QuickPMO first, then #ProjectManagement #PMO #MSProject #Productivity #OpenSource (adjust to the tool). |

## 3. Writing rules

- Use emojis as section markers and bullet markers, about one per paragraph. Don't scatter them mid-sentence.
- Short paragraphs, 1 to 3 lines each. Plain Indian English.
- Use hyphens, never em dashes.
- Every claim must be true and checked. Don't claim a speed or a number that nobody has measured (e.g. "under 1 second") until it has been timed on the real file.
- Link to the code only. Do NOT link to the pull request: readers want the tool, not how it was reviewed.
- Never name colleagues, the company or the HR system's data. Use made-up names (Amy, Bob, Cat, Zed) in examples.

## 4. The image

- Size: 1080 x 1350 (tall, so it fills more of the mobile feed). Render at 2x.
- Layout, top to bottom:
  1. #QuickPMO tag.
  2. The question as a headline, plus a one-line subtitle.
  3. BEFORE: the old steps as boxes with arrows, and the time it took, in red.
  4. AFTER: a clean mock-up of the tool, with made-up names.
  5. A one-line payoff in green.
  6. A dark strip: "MIT open source" badge + github.com/deepakjoseph08/pmo-productivity.
  7. Footer: what it's built with, and "Deepak Joseph".
- Colours: light red for "today/now" (#FFC7CE), light orange for "later" (#FFE0B2), indigo tag, green for the result.
- Build it as HTML and screenshot it, and keep the HTML as the source so the image can be edited later.

## 5. Process: from idea to posted

```mermaid
flowchart TB
  A["Tool change merged and tested"] --> B["Draft post: pain, action, solution"]
  B --> C["Build image from the HTML template"]
  C --> D{"Deepak reviews"}
  D -->|"Edits"| B
  D -->|"Approved"| E["File in marketing-material/linkedin/content-name/"]
  E --> F["Pull request, normal merge commit (not squash)"]
  F --> G["Deepak deletes the branch on GitHub and posts on LinkedIn"]
```

- Nothing goes into GitHub before Deepak says "approved".
- Post on LinkedIn only after the code it links to is merged on main.

## 6. Where files go

```
marketing-material/
  linkedin/
    LINKEDIN-PLAYBOOK.md          (this file)
    <content-name>/               e.g. who-is-on-leave-today
      README.md                   what it is, which script it promotes, approval date
      linkedin-post.md            the post text, ready to paste
      linkedin-image.png          1080 x 1350
      linkedin-image-source.html  edit this, then screenshot at 1080 x 1350
```

Use `who-is-on-leave-today/` as the reference example.

## 7. Checklist before asking for approval

- [ ] The hook is a real moment, not a generic statement.
- [ ] Pain, action, solution, proof, lesson, code link and question are all there.
- [ ] Every number has been checked, and there are no untimed speed claims.
- [ ] Only the code link is included, with no pull request link.
- [ ] No real names or company data, in the text or in the image.
- [ ] The image is 1080 x 1350, nothing wraps or overflows, and the repo address is readable.
- [ ] There are no em dashes.
