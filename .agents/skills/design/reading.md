# Two ways to set a page in Computer Modern

[μ(π)](https://mu-of-pi.github.io/) is the typographic source for [Cyberspace](https://s-l-s.one/). Samuel’s intermediate template documents the connection in `~/Projects/webseite-vorlage/web/src/site.css`. Compare the two examples at the same width. Cyberspace enlarges the type on desktop while keeping lines short. The research page gives comparisons more room than paragraphs.

Both use a centered column, black type on white, regular-weight titles, modest bold headings and fine underlines. Set the document language. Justify continuous prose only where hyphenation and word spacing work. Indent consecutive paragraphs by 1.5em without adding a blank line. Keep instructions, labels and short lines flush left. Use monospace for code and paths.

## μ(π) · a research result

[Open the worked example](assets/mu-of-pi.html) or inspect the original [page](https://mu-of-pi.github.io/) and [final theme](https://mu-of-pi.github.io/assets/theme.css). The last rules in the theme override the older glass surfaces and bracketed links.

- Center the opening question in italics, a balanced title (23–31px) and any real author, affiliation and date. Give the main resource a dark button and secondary resources light outlines. Reserve system sans for controls.
- Let readers compare results across one band up to 920px wide. Give each a heading, a prominent expression or value and a short interpretation. Use stronger outer rules and a lighter rule below the headings. Stack complete groups on small screens. A single result can stand on its own.
- Return to a 700px text column at 18px/1.5 (17px on phones). Inset the 16px abstract by 2.5em, reduced to 1em on phones. Leave the abstract unnumbered. Number the sections readers will refer to.
- Keep a formula with the sentence that explains it. Allow a wide plot to extend symmetrically beyond the prose. Frame the experiment with a thin square border and put its caption below. Show a meaningful initial state and let the reader vary one quantity. Pair color with a label, value or shape.

## Cyberspace · a personal site and its guides

[Open the guide example](assets/cyberspace.html). For the actual site, work from `~/Projects/CyberspaceSource/assets/css/site.scm` and `font.scm`. The built pages are previews. The sample measurements come from `skeleton/guides/guix-ci-speedup.skr`.

- Keep the text at most 29rem wide. Start at 17px/1.5 with 16px gutters. Above 640px scale to 18–22px/1.55 with 24px gutters. The italic site name and wrapping text links share a baseline above one thin rule. Align the regular 1.6rem title left.
- For a home page, a captioned monochrome photograph can introduce the site. Show selected work as three unboxed 16:10 images, each with a linked title and one line of context. Stack them below 761px. Keep titles usable independently of any color reveal. For a longer index, align italic dates or status against linked titles between two rules.
- For a guide, follow a short italic finding with a remedy and an observable check. Set code between horizontal rules. Keep failed attempts and logs in native disclosure elements. Give figures, tables and listings their own linked captions. In the CI example coral marks the earlier run and teal the later ones. Print the numerical ranges alongside the bars.
- For dark mode use warm white on charcoal and adjust figure colors. Keep links underlined and focus visible in either theme.

## Reuse

[reading.css](assets/reading.css) supplies both examples. Use the matching root class. Its font URLs reach the neighboring Cyberspace checkout when opened locally from this repository. For a separate deliverable, use the destination’s own font assets or local fallbacks and remove checkout-relative URLs. Check German diacritics, quotation marks, formula symbols and italic text. Keep the manual’s global styles separate.
