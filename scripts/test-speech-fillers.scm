#!/usr/bin/env -S guile -s
!#
;;; Filler counting used by voice-dictate.scm and speech-practice-hook.scm.
(add-to-load-path (dirname (or (current-filename) "scripts/test-speech-fillers.scm")))
(use-modules (lib speech-fillers) (srfi srfi-64))

(test-begin "speech-fillers")
(test-equal "umlauts stay inside words" '("für" "größere" "äh")
  (speech-tokens "Für größere, äh."))
(test-equal "single words and phrases"
  '(("ja" . 2) ("das heißt" . 1) ("eigentlich" . 1))
  (filler-hits "Ja, das heißt, das ist ja eigentlich klar."))
(test-equal "\"noch mal\" and \"gerade eben\" are content" 0
  (filler-total "Sag das noch mal, gerade eben ging es."))
(test-equal "\"mal\" and \"eben\" alone are fillers" 2
  (filler-total "Schau mal, das ist eben so."))
(test-equal "\"auf jeden Fall\" counts once" '(("auf jeden fall" . 1))
  (filler-hits "Das machen wir auf jeden Fall."))
(test-equal "target word counted without being a filler" 2
  (target-count "Kontext, Kontext und Inhalt." "kontext"))
(test-equal "json escaping" "\"a\\\"b\\\\c\\nd\""
  (json-escape "a\"b\\c\nd"))
(test-equal "summary line with German decimal comma"
  "9 Wörter, 4 Füllwörter (44,4 je 100), Zielwort „ja“ 2×; am häufigsten ja 2, also 1, schon 1"
  (filler-summary "Ja, also ich glaube, das ist ja schon gut."))
(let ((runner (test-runner-current)))
  (test-end "speech-fillers")
  (exit (zero? (test-runner-fail-count runner))))
