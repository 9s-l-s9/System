---
name: design
description: Offer Samuel’s technical-manual style for websites, HTML reports, diagrams and other designed documents. Ask before using it on a particular artifact unless he already chose it. Follow an explicitly requested visual direction.
license: CC0-1.0
---

# Technical-manual design

Once this style is chosen, use a compact, typeset engineering manual as the visual reference. The reference image is [inspo.jpg](inspo.jpg). A white page, near-black ink and hairline rules carry the structure. IBM Plex Mono is the body face and Space Mono the display face. Keep the page measure centered with symmetric margins. Use labels, identifiers and cross-references where they identify real content.

For standalone HTML, [the skeleton](assets/html-skeleton.html) includes the typography, responsive measure and print styles. For existing pages, [the CSS tokens and components](assets/style-tokens.css) can be used independently. Use local font fallbacks when external dependencies have not been requested.

- [Layout](layout.md) covers the three ink modes, dense two-column prose, tables, component classes, title pages and dark plates. Use the lowest ink mode that communicates the data. In dual-ink figures red marks the primary signal and blue its context.
- [Figures and imagery](figures.md) covers plot selection, diagram notation, label placement and print treatments. Working examples are in [accent-test.html](assets/accent-test.html), with [figure CSS](assets/data-viz.css) and [SVG definitions](assets/data-viz-defs.svg). Use imagery to explain the subject.
- [Editorial and accessibility details](editorial.md) cover captions, motion, reading order, small screens and print.
