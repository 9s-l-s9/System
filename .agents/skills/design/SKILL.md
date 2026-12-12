---
name: design
description: Offer Samuel’s Cyberspace, μ(π) (mu-of-pi) and technical-manual styles for websites, HTML reports, diagrams and designed documents. Ask before applying a style unless Samuel already chose it. Follow an explicitly requested visual direction.
license: CC0-1.0
---

# Design references

Use the requested reference or continue the style of the page being edited. For an open brief, suggest the closest fit and ask before applying it. A technical subject alone does not imply a monospace page.

## Choose by what the reader will do

- **Read a guide or browse a personal site — [Cyberspace](assets/cyberspace.html).** A narrow column of Computer Modern serif text grows with the screen. Keep the site name, navigation and article on the same measure. Lead with the finding, then show the change and how to check it. Keep supporting logs available on demand.
- **Understand a result — [μ(π)](assets/mu-of-pi.html).** Start with a question and a centered paper title. Bring the result forward in a ruled comparison, then use an inset abstract and numbered sections. Put controls, values and a caption beside the figure they explain.
- **Look up parts, identifiers or cross-references — [technical manual](inspo.jpg).** Use compact IBM Plex Mono body text, Space Mono headings, near-black ink and fine rules on a centered white page.

For the first two, read [the source notes and layout guidance](reading.md) and use [the shared serif CSS](assets/reading.css). Across all three, use [the editorial and accessibility guidance](editorial.md). Keep links, figures and tables legible at phone width and in print.

## Technical manual resources

Use these defaults only for the manual. [The HTML skeleton](assets/html-skeleton.html) includes typography, responsive sizing and print styles. [The CSS components](assets/style-tokens.css) also work independently. Use local fallbacks unless external dependencies were requested.

- [Layout](layout.md) covers dense two-column prose, tables, title pages and dark plates. Use the lowest ink mode that communicates the data. In dual-ink figures red marks the primary signal and blue its context.
- [Figures and imagery](figures.md) covers plot selection, diagram notation, label placement and print treatments. See [the examples](assets/accent-test.html), [figure CSS](assets/data-viz.css) and [SVG definitions](assets/data-viz-defs.svg).
