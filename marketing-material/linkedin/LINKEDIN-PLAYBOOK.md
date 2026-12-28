# LinkedIn playbook for #QuickPMO posts

How every LinkedIn post about a tool in this repo is written, designed, approved and filed.
Learned from the first post, "Who is on leave today?" (08-Dec-2026). The navy and red carousel and the plain-English voice
came with "Who stops the kid's video?" (approved 29-Dec-2026). Version 2 of that carousel is the house style. Follow this for every new post.

## 1. What a #QuickPMO post is

- One real PMO pain from Deepak's own work, and the small tool that fixed it.
- Written in first person, in Deepak's voice: plain, honest, and specific.
- Every post points to working, open-source code in this repo (MIT licence).

## 2. Shape of the post: pain, then action, then solution

Tell it as a story, in this order. The labels below are for planning only: don't print them in the post.

| Part | What goes in it |
|---|---|
| Hook (1 to 2 lines) | A real moment, e.g. "My kid watches videos on my laptop, and I'm not always in the room when it's time to stop." |
| Pain | How it was done before and what it cost. Use real details, e.g. "sw60 waits 100 seconds". |
| Action | What was actually needed. |
| Solution | What the tool does now, and what the person does with it day to day. |
| Proof | How it was tested, e.g. "It passed 32 automated checks on my laptop". |
| The catch | What it doesn't do, said plainly. |
| Code link | "The code is free to use (MIT licence)" plus one link to the code folder on main. |
| Question | One question that invites readers to reply. |
| Hashtags | #QuickPMO first, then about five that fit the tool. |

## 3. Writing rules

- Write human English, not AI English. Read it aloud: if Deepak wouldn't say it to a friend, rewrite it.
- No emoji headings or emoji bullets. One emoji in the whole post is plenty.
- Avoid the usual AI habits: "not X, only Y" lines, everything in threes, "the lesson for me", and slogans at the end.
- Admit the odd or imperfect bits. They make it sound like a person.
- Short paragraphs, 1 to 3 lines each. Plain Indian English.
- Use hyphens, never em dashes.
- Every claim must be true and checked. Don't claim a speed or a number that nobody has measured (e.g. "under 1 second") until it has been timed on the real file.
- Link to the code only. Do NOT link to the pull request: readers want the tool, not how it was reviewed.
- Never name colleagues, the company or the HR system's data. Use made-up names (Amy, Bob, Cat, Zed) in examples.

## 4. The carousel (house theme: navy, red and white space)

- Format: a PDF of about 7 slides, 1080 x 1350 each, uploaded on LinkedIn with "Add a document".
- One message per slide, in big type. Skip the small supporting text: if a slide needs explaining, put it in the caption.
- White background with 80 px side margins and plenty of empty space. Only the last slide is solid navy.
- Change the scale from slide to slide: a drawing, then plain type, then one giant word, then a cropped photo. Don't repeat the same layout.
- Pick one memorable idea from the tool itself and let it run through the slides. For WiFi Tray, the app's dial replaces the page number and drains to 00:00. Keep everything else quiet.

| Colour | Code | Use |
|---|---|---|
| Navy | `#12264f` | Headlines, drawings, last slide background |
| Red | `#d3202f` | One meaning per carousel, never decoration. For WiFi Tray, red means time |
| Grey blue | `#5d6a86` | Name in the footer |
| Pale blue | `#e3e8f2` | Empty part of a dial or bar |

- Don't colour one phrase of a headline. It is a common sign of an AI-made design.
- Font: Barlow (free, in `wifi-tray/v2/fonts/`). Headlines 96 to 164 px, short lead-in lines 70 px, one giant word up to 424 px, name 34 px. Nothing under 34 px, so it can be read on a phone.
- Footer: "Deepak Joseph" on the left. #QuickPMO goes on the last slide.
- The pictures must match the product: no MacBook for a Windows app. Say on the tool slide what it runs on.
- Photos: royalty-free only, and CC0 (public domain) by choice, because this repo is public. Tint them navy so they look like a set. No children's faces. List every source in the README. If no photo fits, draw it.
- The cover shows the problem itself, not a mood picture.
- The last slide asks one question and nothing else. The link goes in the caption, because links inside the PDF can't be clicked.
- Usual order: question, what I wanted, what I tried, what I needed, the tool, what happens now, question.
- Don't leave one short word alone on a headline's last line, unless the type is poster size.
- The colours sit at the top of the HTML. Drawings and dials carry their own copies, so replace the code everywhere when changing one.

To make a new one, copy `wifi-tray/v2/` (without the PDF), change the words and pictures, then run this from `marketing-material/linkedin/`:

```
python build_carousel.py <content-name>/linkedin-carousel-source.html
```

## 5. Process: from idea to posted

```mermaid
flowchart TB
  A["Tool change merged and tested"] --> B["Draft post: pain, action, solution"]
  B --> C["Build carousel from the HTML template"]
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
    build_carousel.py             turns the HTML into the PDF
    <content-name>/               e.g. wifi-tray
      README.md                   what it is, which script it promotes, approval date
      linkedin-post.md            the post text, ready to paste
      linkedin-carousel.pdf       the slides, ready to upload
      linkedin-carousel-source.html  edit this, then run build_carousel.py
      photos/                     the tinted photos
      fonts/                      the font files and their licence
```

Use `wifi-tray/v2/` as the reference design. `wifi-tray/` also keeps version 1, for comparison. `who-is-on-leave-today/` is the older single-image style.

## 7. Checklist before asking for approval

- [ ] The hook is a real moment, not a generic statement.
- [ ] Pain, action, solution, proof, the catch, code link and question are all there, without printed labels.
- [ ] Read aloud, it sounds like Deepak talking.
- [ ] Every number has been checked, and there are no untimed speed claims.
- [ ] Only the code link is included, with no pull request link.
- [ ] No real names or company data, in the text or on the slides.
- [ ] Slides are 1080 x 1350 in navy, red and white, and nothing overflows or overlaps.
- [ ] Every slide can be read at phone size, and red has only one meaning.
- [ ] The pictures match the product, and the tool slide says what it runs on.
- [ ] Every photo is royalty-free and its source is in the README.
- [ ] There are no em dashes.
