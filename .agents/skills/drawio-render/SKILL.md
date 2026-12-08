---
name: drawio-render
description: Export draw.io or diagrams.net XML diagrams with the official desktop renderer, including headless and batch exports.
---

# Draw.io render

Use [the exporter](scripts/drawio-render) for diagrams that need to retain draw.io shapes, fonts and page layout. From the directory containing the input, for example:

```sh
~/.agents/skills/drawio-render/scripts/drawio-render -f pdf diagram.drawio -o diagram.pdf
```

SVG suits scalable figures. PNG and SVG support `--embed-diagram` when the exported file must remain editable. The exporter's `--help` lists page selection, scaling, batch output and backend overrides.

On Guix, the official renderer can run natively, through Flatpak, or in the bundled Docker/Podman backend under Xvfb. Container paths are relative to the mounted working directory. When the container image is missing, automatic builds can be disabled with `DRAWIO_CONTAINER_BUILD=0`. If no official renderer is available, report that dependency before proposing a lower-fidelity conversion.
