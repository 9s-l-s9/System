;;; Which processes belong to an agent session, and what CPU cap to set.
;;; Pure functions for agenten-drosseln.scm.

(define-module (lib agenten-cgroup)
  #:use-module (ice-9 regex)
  #:use-module (srfi srfi-1)
  #:export (agent-command? with-descendants cpu-quota parent-pid))

(define %agent-command
  (make-regexp
   (string-append "/agent-tools/claude/bin/claude|codex app-server"
                  "|antigravity/agy|/bin/pi( |$)|/pi-coding-agent")))

(define (agent-command? command)
  "Whether COMMAND, a command line joined by spaces, starts an agent."
  (->bool (regexp-exec %agent-command command)))

(define (with-descendants roots parents)
  "ROOTS and every process below them.  PARENTS maps each PID to its parent."
  (let loop ((keep roots))
    (let ((new (filter-map (lambda (entry)
                             (and (memv (cdr entry) keep)
                                  (not (memv (car entry) keep))
                                  (car entry)))
                           parents)))
      (if (null? new) keep (loop (append new keep))))))

(define (cpu-quota cores)
  "CORES as microseconds per 100 ms period, or #f unless it is a positive
decimal number.  Accept a decimal comma."
  (let ((m (string-match "^[0-9]+([.,][0-9]+)?$" cores)))
    (and m
         (let* ((n (string->number (string-map (lambda (c) (if (char=? c #\,) #\. c))
                                               cores)))
                (quota (inexact->exact (truncate (* n 100000)))))
           ;; The kernel rejects quotas below 1 ms.
           (and (>= quota 1000) quota)))))

(define (parent-pid stat)
  "The parent PID in STAT, the contents of /proc/PID/stat.  The process name
before it may itself contain spaces and parentheses."
  (string->number
   (third (string-tokenize (substring stat (string-rindex stat #\)))))))
