---
name: guix-packaging
description: Write or repair GNU Guix package definitions for software missing from the selected channels. Includes importers, source hashes and local packaging on Guix.
---

# Guix packages

Check the selected channels for the package under its upstream and Guix names (`guix show`, `guix search`). Start with a packaged analogue or `guix import` for the upstream ecosystem. Review the license, inputs and source revision. A loose definition can be built with `guix build -f file.scm` and tried with `guix shell -f file.scm -- COMMAND`. Install or integrate it into a profile when that is part of the task.

For packages written by hand use [the Scheme templates](references/templates.scm) and [the command reference](references/cheatsheet.md). For hashes, hash the upstream archive for `url-fetch` and the checked-out tree at the chosen revision for `git-fetch`. On a mismatch compare the reported actual hash with the intended source before recording it.

The System repo keeps package modules in `home/packages/`. A Guix shell can be a host shell or a container. If the daemon, certificates or packaging tools are unavailable, check the selected launch mode; `GUIX_ENVIRONMENT` alone does not distinguish them. The [manifest](manifest.scm) supplies packaging tools. Preserve the chosen mode when adding it.
