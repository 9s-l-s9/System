# Docling backends on Guix

Controls:

- `DOCLING_CONTAINER=0` disables the container backend and uses local Python/Guix fallback.
- `DOCLING_CONTAINER_ENGINE=auto` is the default (Docker, then Podman).
- `DOCLING_CONTAINER_ENGINE=podman` selects Podman only when the host is configured for rootless image builds.
- `DOCLING_CONTAINER_ENGINE=docker` explicitly selects Docker.
- `DOCLING_CONTAINER_IMAGE=...` selects another image tag.
- `DOCLING_ALLOW_DOWNLOADS=1` explicitly permits installation and model downloads; default is `0`.
- `DOCLING_CONTAINER_BUILD=0` keeps image builds disabled even when downloads were allowed.
- `DOCLING_CONTAINER_REQUIRED=1` fails immediately if the selected container engine is unavailable.
- `DOCLING_DEFAULT_BATCH_PAGES=1` is the default low-memory batch size. Set `DOCLING_DEFAULT_BATCH_PAGES=0` to attempt full-document conversion.
- `DOCLING_REQUIRE_LOCAL_ARTIFACTS=1` fails if cached layout artifacts cannot be found instead of allowing Docling to download them.
- `DOCLING_LAYOUT_ARTIFACTS=/path/to/docling-layout-heron/snapshot` pins the local layout model directory. By default the launcher first checks the known cached snapshot, then searches `docling-layout-heron` snapshots under the local Hugging Face cache.
- `DOCLING_LAYOUT_ARTIFACT_CACHE=/path/to/cache` selects the dereferenced layout-artifact directory mounted into Docker. By default it uses `$XDG_CACHE_HOME/codex-document-intelligence/docling-layout-heron-artifacts`.
- `DOCLING_LAYOUT_ARTIFACT_FALLBACK_CACHE=/path/to/cache` selects the fallback cache used when the normal cache is not writable. By default it uses `/tmp/codex-document-intelligence-<uid>/docling-layout-heron-artifacts`.
- `DOCLING_LAYOUT_HF_ROOT=/path/to/models--docling-project--docling-layout-heron` selects the Hugging Face cache root to search.
- Podman uses the host’s configured image policy and storage driver for builds and runs.

The launcher is standalone: it tries the configured container backend first, then falls back to an existing `python3`/`python` with Docling, a cached virtual environment under `$XDG_CACHE_HOME/codex-document-intelligence`, and finally the skill-local Guix manifest when Guix is available. Without explicit download approval it stops if none is installed; it does not create a venv or fetch a Guix environment.

On Linux, the launcher installs Docling with the official CPU-only PyTorch index to avoid accidentally downloading GPU/CUDA wheels:

```sh
python3 -m pip install --extra-index-url https://download.pytorch.org/whl/cpu docling==2.150.0
```

Controls:

- `DOCLING_PARSE_VENV=/path/to/venv` selects the cached venv path.
- `DOCLING_PARSE_PACKAGE=docling==...` pins or changes the Docling package spec.
- `DOCLING_PARSE_TORCH_INDEX=...` changes the extra PyTorch package index.

For low-RAM machines, keep the default one-page batching. Docker exit status `137` means the container was killed, usually by memory pressure.

The skill includes `manifest.scm` so Guix-based harnesses can load a minimal Python environment:

```sh
guix shell -m .agents/skills/document-intelligence/manifest.scm -- \
  .agents/skills/document-intelligence/scripts/docling-parse input.pdf
```
