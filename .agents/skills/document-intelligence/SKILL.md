---
name: document-intelligence
description: Extract structured Markdown, JSON or retrieval chunks with Docling when reading order, table structure or page provenance matters.
---

# Document extraction

Use Docling for structured extraction. A quick text lookup in an already searchable document can use the installed text tools. Preserve the source and identify the parser used when the choice affects the result.

The [launcher](scripts/docling-parse) exports Markdown, document JSON, JSONL chunks and a manifest identifying the outputs. Run it from the project directory, for example:

```sh
~/.agents/skills/document-intelligence/scripts/docling-parse input.pdf --page-range 2:4 -o build/documents
```

Page numbers start at one. Use `--page-range` to select pages; `--max-pages` rejects oversized input. One-page batches limit memory use on Samuel’s laptop. Use `--help` for export options and [backend settings](backends.md) for Guix, containers and cached models. Large image builds, installations and model downloads require Samuel’s approval before enabling `DOCLING_ALLOW_DOWNLOADS=1`.

Keep the manifest with the requested exports. For scans, multi-column pages or tables, compare the affected material with the corresponding page before citing it. Flag lost cells, uncertain OCR or reading-order errors where they affect the answer. Preserve captions and source order in material prepared for retrieval.
