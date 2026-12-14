#!/usr/bin/env -S guile -s
!#
;;; Process selection and CPU cap used by agenten-drosseln.scm.
(add-to-load-path (dirname (or (current-filename) "scripts/test-agenten-cgroup.scm")))
(use-modules (lib agenten-cgroup) (srfi srfi-64))

(test-begin "agenten-cgroup")
(for-each (lambda (command) (test-assert command (agent-command? command)))
          '("/home/u/.local/share/agent-tools/claude/bin/claude --resume"
            "codex app-server" "/opt/antigravity/agy" "/gnu/store/x/bin/pi"
            "/usr/bin/pi --rpc" "node /x/pi-coding-agent/cli.js"))
(for-each (lambda (command) (test-assert command (not (agent-command? command))))
          '("" "/usr/bin/pipewire" "/bin/ping host" "emacs --fg-daemon"))
(test-equal "children at any depth are included, siblings are not"
  '(2 3 4 5)
  (sort (with-descendants '(2) '((1 . 0) (2 . 1) (5 . 4) (4 . 3) (3 . 2) (6 . 1))) <))
(test-equal "no agents, no processes" '() (with-descendants '() '((1 . 0) (2 . 1))))
(test-equal "cores" '(200000 150000 150000 50000) (map cpu-quota '("2" "1.5" "1,5" "0.5")))
(test-equal "invalid cores" '(#f #f #f #f #f) (map cpu-quota '("0" "-1" "zwei" "" "1e3")))
(test-equal "process names may contain spaces and parentheses" 42
  (parent-pid "7 (a) b (c)) S 42 7 7 0 -1"))
(let ((runner (test-runner-current)))
  (test-end "agenten-cgroup")
  (exit (zero? (test-runner-fail-count runner))))
