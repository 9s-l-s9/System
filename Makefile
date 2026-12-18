.PHONY: qa qa-ci qa-all qa-guile-only qa-scripts qa-minde-binary qa-git-hooks qa-privileged-scripts qa-mail qa-emacs \
	qa-home-samuel qa-home-samuel-wsl2 qa-system-x1 qa-system-t450s \
	reconfigure pull reconfigure-system reconfigure-home minde-install minde-ensure minde-update \
	minde-commit-lock trail-update trail-commit-lock sudo-warm

# Update each pin immediately before its consumer.  The Home step also
# runs on its own.  Only the full run publishes locks after both succeed.
reconfigure:
	$(MAKE) sudo-warm
	$(MAKE) pull
	$(MAKE) sudo-warm minde-update
	$(MAKE) reconfigure-system
	$(MAKE) reconfigure-home
	$(MAKE) minde-commit-lock
ifneq ($(TRAIL_UPDATE),0)
	$(MAKE) trail-commit-lock
endif

# Each lock gets a separate commit.  Leave staged work alone and only
# push when this lock is the sole commit ahead of the upstream branch.
minde-commit-lock: lock = minde-binary.lock.scm
minde-commit-lock: revision = guix repl -q -- scripts/minde-binary.scm commit
minde-commit-lock: project = minde
minde-commit-lock: entry = commit
trail-commit-lock: lock = home/packages/trail-lock.scm
trail-commit-lock: revision = guile --no-auto-compile -L home -c '(display (@ (packages trail-lock) trail-commit))'
trail-commit-lock: project = emacs-trail
trail-commit-lock: entry = trail-commit, trail-hash
minde-commit-lock trail-commit-lock:
	@set -e; \
	if git diff --quiet -- $(lock); then exit 0; fi; \
	git diff --cached --quiet -- $(lock) || { echo "Leaving staged $(lock) untouched."; exit 0; }; \
	sha=$$($(revision)); \
	git commit -q --only -m "$(project): Update to $$(echo "$$sha" | cut -c1-8)." \
	  -m "* $(lock) ($(entry)): Pin the verified build of $$sha." -- $(lock); \
	echo "Committed $(lock) ($$sha)."; \
	branch=$$(git symbolic-ref --quiet --short HEAD || :); \
	if [ "$$(git rev-parse --abbrev-ref '@{u}' 2>/dev/null || :)" = "origin/$$branch" ] && \
	   git fetch -q --no-prune --no-tags origin "$$branch" && \
	   [ "$$(git rev-parse HEAD^)" = "$$(git rev-parse FETCH_HEAD)" ]; then \
	  git push -q --no-follow-tags origin "HEAD:refs/heads/$$branch" || echo "Push failed. Kept $(lock) locally."; \
	else echo "Upstream differs or is unavailable. Kept $(lock) locally."; fi

# Refresh the sudo timestamp (also after a long pull, where it may expire).
sudo-warm:
	sudo -v

trail-update:
	TRAIL_UPDATE=$(TRAIL_UPDATE) guix repl -q -- scripts/trail-update.scm

# Newest successful guix-binary run on main, imported when ahead of the lock.
minde-update:
	MINDE_UPDATE=$(MINDE_UPDATE) guix repl -q -- scripts/minde-binary.scm update

# Reconfigure and QA run through time-machine so evaluation always uses the
# pinned channels, never whatever `guix pull` generation happens to be
# current (a stale or rolled-back one silently swaps package versions, and
# a plain pull profile may lack nonguix etc.).
MINDE_UPDATE ?= 1
TRAIL_UPDATE ?= 1

GUIX_TM = guix time-machine -C channels.scm --

# Download options for the commands that fetch many substitutes.  The
# daemon fetches each item from the first server that has it and counts
# downloads as jobs (default: one at a time); nonguix also mirrors plain
# Guix packages but is the slowest server.  systems/base-system.scm sets the
# same for the daemon; passing them here also covers a daemon that still
# runs an older configuration (first reconfigure, a fresh install).
SUBSTITUTE_URLS = https://bordeaux.guix.gnu.org https://ci.guix.gnu.org https://substitutes.nonguix.org
GUIX_FETCH = --max-jobs=4 --substitute-urls="$(SUBSTITUTE_URLS)"

pull:
	guix pull --channels=channels.scm $(GUIX_FETCH)

# Import the pinned GitHub build on a new PC, or pin an explicitly selected
# build with `make minde-install COMMIT=<full commit>`. Never compiles Minde.
minde-install:
	guix repl -q -- scripts/minde-binary.scm install $(COMMIT)

# Import the pinned build when this store lacks it (one sudo prompt). Runs as
# the user first: root evaluation in reconfigure-system cannot download it.
minde-ensure:
	guix repl -q -- scripts/minde-binary.scm ensure

reconfigure-system: minde-ensure
	sudo $(GUIX_TM) system --load-path=systems reconfigure $(GUIX_FETCH) systems/$$HOSTNAME.scm

# Guix reports the failed builder's log before activation.  Match that
# path, since the prose is localized and the build plan lists other hooks.
# Retry just the failed man-page index with a single worker, then resume.
reconfigure-home: SHELL := bash
reconfigure-home: apply_home = $(GUIX_TM) home --load-path=home reconfigure $(GUIX_FETCH) home/$$USER-home-configuration.scm
reconfigure-home: minde-ensure trail-update
	@set -e -o pipefail; \
	log=$$(mktemp); trap 'rm -- "$$log"' EXIT; \
	if $(apply_home) 2>&1 | tee "$$log"; then exit 0; else status=$$?; fi; \
	drv=$$(sed -nE 's|.*/var/log/guix/drvs/([0-9a-z]{2})/([0-9a-z]{30})-manual-database\.drv.*|/gnu/store/\1\2-manual-database.drv|p' "$$log" | tail -n 1); \
	[ "$$status" = 1 ] && [ -f "$$drv" ] || exit "$$status"; \
	echo "Retrying the manual database once with one worker."; \
	$(GUIX_TM) build --cores=1 "$$drv"; \
	$(apply_home)

qa-ci: qa-guile-only qa-scripts
	guile --no-auto-compile scripts/test-minde-bindings.scm
	guile --no-auto-compile scripts/test-speech-fillers.scm
	guile --no-auto-compile scripts/test-agenten-cgroup.scm

qa: qa-ci qa-minde-binary qa-git-hooks qa-privileged-scripts qa-mail qa-emacs

qa-all: qa qa-home-samuel qa-home-samuel-wsl2 qa-system-x1 qa-system-t450s

qa-guile-only:
	guile scripts/check-guile-only.scm

qa-scripts:
	guile scripts/check-scripts-compile.scm

qa-minde-binary:
	guix repl -q -- scripts/test-minde-binary.scm

qa-git-hooks:
	$(GUIX_TM) repl -q -- scripts/test-git-hooks.scm

qa-privileged-scripts:
	$(GUIX_TM) repl -q -- scripts/test-privileged-scripts.scm

qa-mail:
	guile --no-auto-compile scripts/test-mail-workflows.scm
	guile --no-auto-compile scripts/test-attachment-check.scm

qa-emacs:
	emacs --batch -l home/files/.config/emacs/tests/config-tests.el
	emacs --batch -l home/files/.config/emacs/tests/ui-tests.el -f ert-run-tests-batch-and-exit

qa-home-samuel:
	$(GUIX_TM) home build --dry-run --load-path=home home/samuel-home-configuration.scm

qa-home-samuel-wsl2:
	$(GUIX_TM) home build --dry-run --load-path=home home/samuel-wsl2-home-configuration.scm

qa-system-x1:
	$(GUIX_TM) system build --dry-run --load-path=systems systems/X1.scm

qa-system-t450s:
	$(GUIX_TM) system build --dry-run --load-path=systems systems/T450s.scm
