#!/usr/bin/env -S guile -s
!#
;;; Title-page check used by mail-draft.scm (pure functions, no PDFs needed).
(add-to-load-path (dirname (or (current-filename) "scripts/test-attachment-check.scm")))
(use-modules (lib attachment-check) (srfi srfi-64))

(define (title . lines)
  (string-append "B E W E R B U N G S U N T E R L AG E N\n" (string-join lines "\n") "\nKON TAKT\n"))
(define eth (string-append "A P P L I C AT I O N D O C U M E N T S\nSamuel Levi Schmidt\n"
                           "Transcripts of Records, Certificates, and References\nETH Zürich, Zurich\nCON TACT\n"))

(test-begin "attachment-check")
(test-equal "ETH bundle to a TUM address is a mismatch" '("ethz.ch")
  (title-mismatches eth "Prof. Dr. Luise Pufahl <luise.pufahl@tum.de>"))
(test-equal "ETH bundle to an ETH subdomain passes" '()
  (title-mismatches eth "Francesco Corman <francesco.corman@ivt.baug.ethz.ch>"))
(test-equal "neutral partner-company title passes" '()
  (title-mismatches (title "Samuel Levi Schmidt" "Zeugnisse und Nachweise"
                           "Industriepromotion mit Mercedes-Benz, Sindelfingen")
                    "a@tum.de"))
(test-equal "matching university passes, also via subdomain" '()
  (title-mismatches (title "Samuel Levi Schmidt" "Industriepromotion mit Körber"
                           "Technische Universität München" "Prof. Dr. Alexander Pretschner · Garching")
                    "Office <logistics.log@mgt.tum.de>"))
(test-equal "company title to a university passes" '()
  (title-mismatches (title "Samuel Levi Schmidt" "Doktorand Conversational Banking mit Agentic AI (m/w/d)"
                           "Kennziffer 2426" "Atruvia AG · Karlsruhe")
                    "alexander.maedche@kit.edu"))
(test-equal "page without title marker is not checked" '()
  (title-mismatches "Samuel Levi Schmidt\nETH Zürich, Zurich\n" "a@tum.de"))
(test-equal "ETH inside a word does not count" '()
  (title-mismatches (title "Samuel Levi Schmidt" "Research ETHICS statement") "a@tum.de"))
(test-equal "Cc recipients count" '()
  (title-mismatches eth "a@tum.de, Netland <tnetland@ethz.ch>"))
(test-assert "title page detected" (title-page? eth))
(test-equal "recipient domains" '("tum.de" "ethz.ch")
  (recipient-domains "Prof. X <x@TUM.de>, y@ethz.ch"))
(define failures (test-runner-fail-count (test-runner-current)))
(test-end "attachment-check")
(exit (if (zero? failures) 0 1))
