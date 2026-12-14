---
name: blog-bug-writeup
description: Draft a local Skribe guide after resolving an investigation with an evidence-backed cause, failed attempts, or a regression worth documenting. Skip routine fixes.
license: CC0-1.0
---

# Blog bug writeup

Draft the guide while the logs and failed attempts are still available. A useful post explains what observation distinguished the cause from a plausible alternative. For a borderline case Samuel prefers a reversible draft and a note explaining the choice.

## Paths

- Blog repo: `~/Projects/CyberspaceSource`
- Posts live under `skeleton/`, read by two Haunt readers registered in
  `haunt.scm`: `sls/skribe-reader` (`.skr` files, this skill's format) and
  `commonmark-reader` (`.md`, not used by this skill).
- Bug/investigation posts specifically go in `skeleton/guides/`, one file per
  post: `skeleton/guides/<kebab-case-topic>.skr`. (`skeleton/logs/` exists
  too, for informal running logs rather than a single resolved
  investigation — don't use it for this.)
- When available, the `sls/bug` macro and its child forms are defined in
  `src/reader/skribe/bug.scm`; shared helpers (`date-line`, `tag-list`,
  `status-badge`, `refs-footer`) are in `src/reader/skribe/common.scm`. Read
  both before writing a post. If this checkout lacks them, follow an existing
  guide's `(document ...)` format instead; the checked-out source is authoritative.
- An existing post to pattern-match against:
  `skeleton/guides/wacom-tablet-orientation-guix.skr` (short, single-attempt)
  and `skeleton/guides/guix-ci-speedup.skr` (long, multi-attempt with
  regressions) if present.

## Format

```scheme
(document
 :title "Human-readable post title"
 :css "/assets/css/bug.css"

 (sls/bug
  :title "The problem, stated as it first appeared"
  :date "YYYY-MM-DD"
  :tags '(relevant symbols here)
  :status 'solved                 ; or 'partial / 'open — becomes a CSS class
  :refs '("https://...")          ; external sources actually consulted

  (bug-problem [What was actually broken, and what it looked like at first.])

  (bug-attempt :outcome 'failed
               [What was tried, what happened, and — critically — *why* it
                didn't work, if that's known. A failed attempt with no
                explained reason isn't worth including.])

  (bug-attempt :outcome 'solved
               [The attempt that actually fixed it, same level of detail.])

  (bug-win [The confirmed result: real numbers, a before/after, a log
            excerpt showing it actually worked — not "should be faster now."])

  (bug-section "Optional named section"
    (bug-note [A note that doesn't fit the problem/attempt/win shape —
               e.g. "what I deliberately didn't do and why," or a
               takeaway.])
    (bug-command [literal shell/code to run]))))
```

Notes on the format itself:
- `[...]` is Skribe's bracket-quoted prose; write plain text/backticked
  `code` inside it, not Markdown syntax.
- `bug-attempt`'s `:outcome` becomes a CSS modifier class
  (`sls-bug-attempt--failed` etc.) — use `'failed`, `'partial`, or `'solved`
  consistently with what actually happened, not just `'solved` for
  everything.
- `refs` is a flat list of URL strings, not `(label . url)` pairs — they
  render as the literal URL as link text.
- Prefer real numbers and short log excerpts over prose summaries wherever
  they're available — this blog's own existing bug posts lean on concrete
  detail (commands, exact tool output) over narrated generalities.

## Verify the draft

Run `./verify.sh <topic>` from this skill directory. It runs the blog's own checks, then tests that the new guide has a title in the generated site and is linked from the guides index.

## After verifying

Report what was written and that it builds; do not `git add`/commit, and
never run `make publish` (rsync + git push to a separate, public pages
repo) without the user explicitly asking for that specific action. Drafting
and verifying is this skill's job; publishing is the user's call.
