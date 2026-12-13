#!/usr/bin/env -S guile -s
!#
;;; Agenten-Sessions (Claude Code, Codex, Antigravity, Pi) samt allen
;;; Kindprozessen in die cgroup /sys/fs/cgroup/agenten schieben: CPU-Deckel
;;; statt Abbruch.  Kindprozesse erben die cgroup, neue Werkzeugaufrufe
;;; bleiben also gedeckelt.
;;;
;;;   agenten-drosseln.scm          Deckel 2 Kerne (Standard)
;;;   agenten-drosseln.scm 1.5      Deckel 1,5 Kerne
;;;   agenten-drosseln.scm aus      Deckel aufheben (Gruppe bleibt, cpu.max = max)
;;;   agenten-drosseln.scm status   Deckel, Prozesszahl, Verbrauch
;;;
;;; Voraussetzung: Mitglied der Gruppe "cgroup" (Schreibrecht auf
;;; /sys/fs/cgroup).

(add-to-load-path (dirname (or (current-filename) "scripts/agenten-drosseln.scm")))
(use-modules (lib agenten-cgroup)
             (ice-9 format)
             (ice-9 ftw)
             (ice-9 textual-ports)
             (srfi srfi-1))

(define group "/sys/fs/cgroup/agenten")
(define (group-file name) (string-append group "/" name))

(define (read-file path)
  (call-with-input-file path get-string-all))

(define (read-setting name)
  (string-trim-right (read-file (group-file name))))

(define (write-setting! name value)
  (call-with-output-file (group-file name)
    (lambda (port) (display value port))))

(define (count-processes)
  (length (string-tokenize (read-setting "cgroup.procs"))))

(define (if-alive thunk)
  "The result of THUNK, or #f if the process it reads has ended."
  (catch 'system-error thunk (const #f)))

(define (processes)
  "All processes as (PID PARENT COMMAND)."
  (filter-map
   (lambda (name)
     (let ((dir (string-append "/proc/" name)))
       (if-alive
        (lambda ()
          (list (string->number name)
                (parent-pid (read-file (string-append dir "/stat")))
                (string-trim-right
                 (string-map (lambda (c) (if (char=? c #\nul) #\space c))
                             (read-file (string-append dir "/cmdline")))))))))
   (scandir "/proc" string->number)))

(define (agent-processes)
  (let ((all (processes)))
    (with-descendants
     (filter-map (lambda (p) (and (agent-command? (third p)) (first p))) all)
     (map (lambda (p) (cons (first p) (second p))) all))))

(define (move! pid)
  "Move the whole process PID into the group; #f if it has ended meanwhile
or belongs to someone else."
  (if-alive (lambda () (write-setting! "cgroup.procs" pid) #t)))

(define (show-status)
  (format #t "cpu.max: ~a  weight: ~a~%Prozesse: ~a~%"
          (read-setting "cpu.max") (read-setting "cpu.weight") (count-processes))
  (for-each (lambda (line)
              (when (or (string-prefix? "usage_usec" line)
                        (string-prefix? "nr_throttled" line))
                (format #t "~a~%" line)))
            (string-split (read-setting "cpu.stat") #\newline)))

(define (throttle! quota)
  (write-setting! "cpu.max" (format #f "~a 100000" quota))
  (write-setting! "cpu.weight" 20)
  (let ((moved (count move! (agent-processes))))
    (format #t "Deckel ~a; ~a Prozesse in ~a.~%" (read-setting "cpu.max") moved group)))

(define (die status fmt . args)
  (format (current-error-port) "agenten-drosseln: ~?~%" fmt args)
  (exit status))

(define (main args)
  (let* ((command (if (null? args) "2" (car args)))
         (quota (cpu-quota command)))
    (unless (and (or quota (member command '("status" "aus")))
                 (or (null? args) (null? (cdr args))))
      (die 2 "Aufruf: agenten-drosseln.scm [KERNE|aus|status]"))
    (catch 'system-error
      (lambda ()
        (unless (file-exists? group) (mkdir group))
        (cond (quota (throttle! quota))
              ((string=? command "status") (show-status))
              (else (write-setting! "cpu.max" "max 100000")
                    (format #t "Deckel aufgehoben.~%"))))
      (lambda args
        (die 1 "~a: ~a (Mitglied der Gruppe cgroup?)" group
             (strerror (system-error-errno args)))))))

(main (cdr (command-line)))
