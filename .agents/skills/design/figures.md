## Imagery

Imagery in this system is **never decorative**. The *default* is no imagery beyond the figures and tables the content demands — a clean typographic title block with abstract, metadata, and contents is sufficient for most documents. Only add an image if it carries meaning: a real diagram, a real specifications data plate, a real photograph that documents the subject.

**Procedural halftones, dot-matrix renderings, or ASCII illustrations generated inline in SVG almost always look amateurish in practice.** Iteration after iteration tends to confirm this. Use a pre-rendered raster asset, or skip the treatment. The intent behind the inspirational halftone references is achievable with prepared assets, not by hand-coding patterns and masks.

When imagery is genuinely warranted, four primary treatments:

### Blueprint / technical illustration (white-on-black)

Treatment intent: an engine cross-section or similar technical plate.

- Pure black background.
- Hairline white linework (subject and outlines).
- **Monospace annotations**: dimension callouts, part numbers, measurement values.
- Measurement bars with arrowheads on both ends, dimension numbers offset.
- Optional column of catalog identifiers / part references stacked alongside the drawing.
- No fills, no color, no shading — line only.
- Caption underneath as `Fig. N — description.`

Use for: mechanical, architectural, electrical, or system illustrations where structural detail matters. SVG with `stroke: #ededed; fill: none; stroke-width: 1; vector-effect: non-scaling-stroke`.

### Dot-matrix / one-bit halftone (monochrome)

Treatment intent: a Doric column, statue, or other subject rendered as one-bit dots.

- Subject rendered as a field of single-color dots whose density encodes value.
- Monochrome: white dots on black, or black dots on white.
- Pure one-bit: no anti-aliasing, no intermediate gray.
- Subjects favor classical, architectural, or figurative reference (columns, statues, busts, anatomy, foliage).
- Image fills its container edge-to-edge; no inner border.

Use for: hero imagery on archive nodes, cover images on dossiers, accompanying imagery on knowledge-base index pages. For production, prefer a pre-rendered one-bit asset over CSS approximation.

### Duotone halftone (orange/red on dark)

Treatment intent: a figurative subject rendered as a warm duotone halftone.

- Two-color halftone: warm orange/red dot field on a near-black background, sometimes a yellow highlight as third color.
- Used at large scale — a full image field, not an icon.
- Pairs computational treatment with figurative or classical subjects (an eye, a statue, an X glyph).
- Within the image: no labels, no chrome.
- Outside the image: standard typography, no orange paint anywhere else.

```css
.duotone {
  background: var(--duotone-bg);
  /* image rendered with two-tone halftone in --duotone-fg and --duotone-hi */
}
```

The orange/red is **only** allowed inside imagery treatments. Never as button paint, link color, stripe, or background.

### Monochrome photography

Treatment intent: documentary monochrome photography; this informs image treatment, not layout.

- Grayscale photography, regular continuous tone (not halftoned).
- Cropped tight, no caption overlay, optional small caption text below.
- Framed by a hairline border when sitting on the white page.

### SVG flow diagrams (when the artifact is structural)

For data flows, dependency surfaces, architecture diagrams: clean SVG line drawings — rectangles, labels, arrows, hairline strokes (1px solid `#0a0a0a`), monospace labels, no fills. Caption `Fig. N — description.` at the bottom. White-background variant of the blueprint style.

This is the *diagram* pattern — structural, not data-bearing. When a figure carries actual data (a scatter, a stratigraphic section, a topographic plot), use one of the [data visualisation patterns](#data-visualisation-patterns) below instead.

### Subjects to favor

When choosing or generating imagery subjects, prefer:

- Classical architecture: Doric/Ionic/Corinthian columns, archways, façades, ruins.
- Sculptural figures: busts, statues, anatomical drawings, drapery studies.
- Mechanical: engines, sections, exploded views, instrument panels.
- Botanical: pressed-leaf style, dot-matrix foliage.
- Astronomical or topographic: star maps, contour lines, isobars.
- Pure geometry: glyphs, lattices, symbols.

The signature move is **pairing anachronistic or classical subjects with computational treatment** (dot-matrix Doric columns, halftone statues).

### What to avoid

- Photographic stock imagery in color.
- Glossy product renders.
- Flat / "Corporate Memphis" illustration.
- 3D mockups.
- Emoji or icon-as-illustration.
- Gradient fills, decorative geometric backgrounds, abstract waves.

## Data visualisation patterns

When the artifact includes charts, diagrams carrying data, or quantitative figures, use these named patterns. Each is *decidedly not* modern dashboard data viz — each has a print-shop, drafting, or mathematical-paper register that the colour modes above build on. Working CSS and SVG defs live as standalone assets in this skill's `assets/` directory.

### Patterns

| Pattern          | Treatment                                                                                                                              | When to use                                                       | Mode |
|------------------|----------------------------------------------------------------------------------------------------------------------------------------|-------------------------------------------------------------------|------|
| `.scatter`       | Whole-cloud data marks (Tufte-style attractor). Italic serif x/y labels. Frame + ticks in black, dots in ink.                          | Mathematical or statistical figures.                              | 2    |
| `.contour`       | Hairline isolines, *no fills*. Cartographic chrome — frame ticks, coordinate labels, north arrow, scale bar.                            | Topographic, density, or zone-density figures.                    | 2    |
| `.strat`         | Field-scale hatched fills using USGS rock-unit notation (fine diagonal, stipple, dense diagonal, horizontal, cross-hatch). Stratum names sit outside the plotted strata, usually in a right-side label column with leader ticks. Optional left-side ink bracket annotation. | Stratigraphic, layered, or banded-structure data.                  | 2    |
| `.anno`          | Monochrome base figure + ink overlay (brackets, dashed boxes, callouts, small mono labels).                                            | Annotation, revision marks, sample identification (Risograph).    | 2    |
| `.bars`          | Solid black bars + one diagonal-hatch ink bar for the focus value. Category labels and numeric values sit outside the bars, never embedded in the filled bar shapes. | Categorical comparisons with a single focus.                       | 2    |
| `.strat-dual`    | Blue substrate (hatched layers) + red overprint annotation block (bracket, ringed × marker, callout, right-side detail).                | Mode 3 dense substrate with analytical overlay.                    | 3    |
| `.contour-dual`  | Blue contour isolines as substrate + red dashed route, red waypoint markers, red landmark labels.                                       | Mode 3 topographic with an active layer (route, intervention).     | 3    |
| `.blockdiag`     | Hand-authored systems schematic: typed blocks with ports, labelled directed edges, orthogonal routing, an explicit feedback path. Black chrome; the feedback / active edge may carry the accent ink (dashed). | Cybernetic / control-system / signal-flow / dependency topology.   | 1–2  |

### Cybernetic block diagrams (`.blockdiag`)

The signature figure of the manual aesthetic. A control-system / signal-flow schematic, drawn by hand — *not* an auto-layout graph. This is the one place the node-and-edge form is encouraged, because it is deliberate, not generated.

- **Typed blocks.** Hairline rectangles, each with a `--display` block label (`C(s)`, `G(s)`), a small descriptive label (`controller`), and an `.lbl-id` carrying the node ID and ports (`N-02 :err→:u`). A summing junction is a circle with `+`/`−` signs.
- **Directed edges.** Solid hairline forward paths with small triangular arrowheads; orthogonal (right-angle) routing, never curved or diagonal. Edge labels in italic mono outside the line (`error e`, `drive u`).
- **Explicit feedback.** The feedback / active path is the one diagram element that may carry the accent ink — a **dashed** edge (`.edge-fb`) routing back to the junction, labelled (`b = H·y (negative)`). In Mode 1 keep it black-dashed; in Mode 2 it may be the single ink.
- **No fills, no shadows, no gradients.** Line and label only. Node IDs key to a node-register table (§ Addressability).

CSS ships in `assets/style-tokens.css` (`figure.blockdiag` / `.node` / `.edge` / `.edge-fb` / `.lbl-*`). Lay the diagram out by hand in SVG; do not reach for a graphing library.

### What data viz *may not* do

- Soft-alpha translucent zone fills — reads as dashboard infographic.
- Node-and-edge graphs with dotted secondary lines — reads as d3 / Mermaid / graphviz default.
- Concentric circles with soft fills — reads as audience-target marketing slide.
- Text embedded inside bars, filled strata, shaded regions, nodes, or other plotted shapes. Labels belong outside the marks: on axes, in margin columns, in captions, or connected by leader ticks/callouts.
- Procedural halftone or dot-matrix generated inline in SVG — almost always amateurish; use a prepared raster if treated imagery is required.
- Three or more data-ink colours.
- Symmetric two-colour data series — see Mode 3 rules.
- Pie charts or donut charts — not in this register, ever.

### Assets

These are the canonical, copy-pasteable implementations:

- `assets/data-viz.css` — every chart class above, plus `.ink-red` / `.ink-blue` helpers for wrapping `<g>` elements in dual-ink figures.
- `assets/data-viz-defs.svg` — shared SVG `<defs>` containing the five stratigraphic hatch patterns and a 260-point Clifford attractor cloud. Patterns and cloud use `currentColor` so they inherit the using element's ink.

To use in any document:

```html
<head>
  <link rel="stylesheet" href="assets/style-tokens.css">
  <link rel="stylesheet" href="assets/data-viz.css">
</head>
<body>
  <!-- inline the defs once near the top of <body> so figures can reference them -->
  <!-- contents of assets/data-viz-defs.svg here -->
  …
</body>
```

For single-file standalone artifacts, paste the relevant CSS and `<defs>` directly into the document. The patterns are designed to inline cleanly.

### Ink binding inside a figure

In Mode 2 the figure's parent class (`.contour`, `.strat`, etc.) sets `color: var(--accent)` and the inks resolve via `currentColor`. In Mode 3, wrap the relevant SVG fragments in `<g class="ink-red">` or `<g class="ink-blue">` to bind each ink to its role:

```html
<figure class="strat-dual">
  <svg viewBox="…">
    <g class="ink-blue">
      <!-- hatched substrate rects referencing hatch-strat-* patterns -->
    </g>
    <g class="ink-red">
      <!-- annotation bracket, callout, labels -->
    </g>
    <!-- black chrome: frame, ticks, labels -->
  </svg>
</figure>
```
