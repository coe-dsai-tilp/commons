# UI Conduct

How we sketch, prototype and review UI. Draft for review, not yet decided.
Companion to [conduct.md](conduct.md).

## Context

We looked for a way to produce wireframes from code embedded in markdown.
Findings (2026-12-09):

| Tool | Verdict |
|---|---|
| ASCII in fenced blocks | Cheapest, diffs well, renders anywhere. No widget semantics. |
| PlantUML Salt | Real wireframe syntax (~8 lines for a login widget). Needs a render step. Grey look only. |
| D2 | Nicer look, but boxes only. Grid layout fights alignment. ~45 lines for the same widget, ~35 with `classes`. Better suited to flows and architecture. |
| Mermaid | Renders natively on GitHub. Good for screen flows, poor for layouts. |
| Excalidraw, Penpot | GUI tools. Source is verbose JSON, but nobody reads it. Cost is manual clicking and a later re-implementation. |
| HTML page from Claude | No shorter than a Svelte component. Disposable. |

None of the code-based wireframe formats is meaningfully shorter than the real
component. A wireframe that costs as much as the implementation is a second
copy to maintain. Neither GitHub nor a plain markdown viewer renders Salt or
D2, so every option except ASCII and Mermaid needs a committed SVG/PNG.

## Decision (proposed)

1. **Default: SvelteKit + Tailwind.** Prototype every screen directly in code.
   No separate wireframe stage.
2. **Fallback: wireframes, only when the user asks.** Priority order:
   1. ASCII in a fenced block.
   2. PlantUML Salt (rendered SVG/PNG committed).
   Do not reach for D2, Mermaid layouts, Excalidraw, Penpot or an HTML page
   for wireframes unless explicitly requested.

## Defaults

### What to use when

- **Any UI screen or widget:** build it in Svelte + Tailwind.
- **Wireframe explicitly requested:** ASCII first. Use Salt only if ASCII cannot
  express it (form widgets, dense alignment).
- **Flows between screens or endpoints (not layout):** Mermaid (renders on
  GitHub) or D2.

### Prototype rules

- Stack: SvelteKit, Tailwind. Keep PWA mode off until we ship. It does not
  matter for prototyping.
- Wireframe fidelity until the layout is agreed: grey boxes, system fonts,
  stub data, no brand colours, no custom CSS beyond Tailwind utilities.
- One component per file. Reusable pieces (input, button, link) live in a
  shared components folder from the start, so the prototype becomes the product.
- Stub data lives beside the component, not in the API client. Swap it when the
  real API in [api.md](api.md) is ready.

### Sharing and review

- No public hosting for now. Preview docs locally with `make docs`
  (target `docs-md-preview`, pandoc to `build/docs/*.html`).
- UI previews in markdown are **snapshots**: embedded images, shrunk to fit
  (the preview CSS caps width at 100%). Store them in `docs/img/` and
  reference them from the `.md`.
- The user who prompts also provides the snapshots. We do not generate them
  (no Playwright script).
- Rendered images (SVG/PNG) from any diagram tool are committed next to the
  `.md` that references them.

### Scope and ownership

- The Svelte app lives in a **separate repo**, built from scratch. Another
  session owns UI development.
- This repo only provides the overview and these conduct principles.
  Cross-session messaging carries the rest.
- Stub data and component layout rules apply in that repo, not here.

### Wireframe fallback defaults

- ASCII: fenced block, fixed width of at most 80 columns, no tabs.
- Salt: `plantuml -tsvg in.puml`. Use `[ ]` for unchecked boxes and avoid
  `====` for headings (it renders as a separator, not a title).
- Flow diagrams only: D2 with styles under `classes`, rendered by
  `d2 --sketch --layout=elk in.d2 out.svg`, version pinned.

## Resolved questions

1. Preview provider: none for now. Local `make docs`; snapshots as images.
2. Svelte app location: separate repo, separate session.
3. Playwright screenshot script: no. The prompting user supplies snapshots.
4. ASCII sketches: keep, for historical significance.
