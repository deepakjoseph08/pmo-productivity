---
name: show-me
description: Help the user understand the current topic visually with concise diagrams, code-shape sketches, and focused HTML artifacts. Use when the user types /show-me.
---

<!-- Adapted from humanlayer/skills (show-me), Copyright (c) 2026 HumanLayer, MIT License. See LICENSE in this folder. -->

Help the user understand the current topic of conversation visually. Skip the preamble and keep prose brief. Pick the smallest view that makes the key point clear.

Why the rules below: the PM reads on mobile as well as a laptop. Mermaid shown as code is unreadable there, left-to-right diagrams get cut off, and a Mac `open` command does nothing in a cloud session. So every diagram is drawn as a picture, top to bottom, in plain words, and every page is published as a link. Under each visual, add 2-4 plain sentences walking through it. Plain, simple English; spell out short forms the first time; hyphens, never em dashes.

- Show logic or an algorithm as pseudocode:

```text
on(save)
  if content is unchanged
    return cached result
  write new content
  return fresh result
```

- Show runtime control flow as a call tree:

```text
submitForm
  createSession
    persistPrompt
    launchAgent
  navigateToSession
```

- Show UI structure as a component tree, including state and module boundaries that matter:

```tsx
<SessionPage> (apps/example/src/routes/session.tsx)
  useSessionEvents()
  <SessionToolbar>
    <RunSkillButton> (packages/ui)
```

- Show file responsibility or a broad refactor as a shallow file tree:

```text
src/
├── commands/       # parses user actions
├── sessions/       # owns session state
└── transport/      # sends API requests
```

- Show component interaction, control flow, data flow, steps, options, dates or dependencies with a Mermaid diagram, drawn as a picture, never shown as code:
  1. Always `flowchart TD` (top to bottom), never left to right. Draw a sequence as a TD flowchart with numbered steps instead of `sequenceDiagram`.
  2. Boxes carry explanatory words: a short label in capitals, then one plain sentence saying what happens and why. IDs or code names go in brackets at the end, never alone.
  3. Modern colours: navy `#0F172A` title (white bold text); indigo `#6366F1` for the main path or what changed; light slate `#F1F5F9` with grey border `#94A3B8` for supporting steps; amber `#FEF3C7` with border `#F59E0B` for waiting or uncertain; red `#EF4444` for anything that blocks or touches a date.
  4. Init line: `%%{init: {'theme':'base','themeVariables':{'fontFamily':'Segoe UI, Arial','fontSize':'16px','lineColor':'#64748B'},'flowchart':{'nodeSpacing':30,'rankSpacing':45,'wrappingWidth':420}}}%%`
  5. Render to PNG: `mmdc -i x.mmd -o x.png -s 2 -b white` (in the cloud add `-p pp.json` with `{"args":["--no-sandbox"]}`; install with `npm i -g @mermaid-js/mermaid-cli` if missing).
  6. Open the PNG and look at it. If it is wider than about 1.3 times its height, or text is cramped, regroup (stack side groups with invisible links `A ~~~ B`) and render again.
  7. Attach the PNG to the reply. Never paste the Mermaid code in the reply.

Example source (this is what gets rendered, not what is shown):

```mermaid
flowchart TD
    A["1. YOU CHOOSE A COMMAND<br/>You type /show-me in the chat."]
    B["2. THE APP SENDS IT ON<br/>The app expands it into a full prompt and sends it to the agent."]
    C["3. THE RESULT COMES BACK<br/>The agent streams its answer back to the screen."]
    A --> B --> C
```

- Code-shape sketches (pseudocode, call trees, component trees, file trees, diffs) stay as short text blocks, because they wrap on mobile and read better as text. Use them only when the topic is code.

- Use `diff` when the point is what changes and the surrounding shape already exists. Match the diff shape to the topic.

For a component change:

```diff
 <SessionPage>
   useSessionEvents()
   <SessionToolbar>
+    <RunSkillButton />
   <SessionTimeline>
+    <SkillResultCard />
```

For a file-layout change:

```diff
 src/
 ├── commands/
+│   └── show-me.ts       # expands the slash command
 ├── sessions/
-└── transport.ts
+└── transport/
+    ├── client.ts
+    └── stream.ts
```

For a call-tree or call-stack change:

```diff
 submitForm
   createSession
     persistPrompt
+    expandSkillMention
     launchAgent
-  navigateToSession
+  navigateToSession
+    subscribeToEvents
```

For a state or control-flow change:

```diff
 on(save)
-  write content
+  if content is unchanged
+    return cached result
+  write new content
+  invalidate cache
```

- Show the whole block when most of it is new, when omitted context would hide ownership or order, or when the user needs a copyable target shape:

```ts
function expandSkill(command: string): string {
  const skillName = command.slice(1)
  return `use the ${skillName} skill`
}
```

- For a visual UI, layout, state comparison, or concept too dense for Mermaid, write one focused HTML file - a diagram, an infographic, or a short slide deck, whichever fits the point. Match the product's colors, type, spacing, and components; use real labels and data; support desktop and mobile. Use plain words and the colours above. Publish it as an artifact and give the link in one line. Never use `open`; it does nothing in a cloud session.

### guidance

Place each visual next to the short text it supports. Keep only the calls, files, props, states, and boundaries needed to answer the user's current question or the options to resolve the current discussion point.

You may use one of these, you may use several, it is unlikely you will use all of them. Use your judgement and don't overwhelm the user.
