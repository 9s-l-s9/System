## Motion

Keep motion minimal. Acceptable: hover underlines, focus rings, smooth in-page anchor scrolling.

Avoid: blinking dots, pulsing accents, bounce, parallax, ambient animation, decorative microinteractions.

Respect `prefers-reduced-motion`.

## Copywriting style

Use captions to identify the subject and units of a figure. Put comparable quantities in a table. Omit a label or sentence if removing it leaves the reader with exactly the same information.

## Accessibility and usability

The aesthetic must never make the artifact hard to use.

Checklist:

- Maintain strong contrast.
- Keep body text readable. Use the body font and minimum readable size for the chosen output.
- Use real headings.
- Use visible focus states.
- Avoid tiny essential text.
- Avoid color-only meaning.
- Preserve keyboard navigation.
- Add ARIA labels only when semantic HTML is not enough.
- Make dense layouts responsive rather than cramped.
- Use `prefers-reduced-motion` for animated effects.
- Provide `alt` text for halftone and blueprint imagery describing the subject (e.g. `alt="Halftone rendering of a Doric column"`).
