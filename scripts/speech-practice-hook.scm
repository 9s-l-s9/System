#!/usr/bin/env -S guile --no-auto-compile -s
!#
;;; speech-practice-hook.scm --- Claude Code UserPromptSubmit hook
;;;
;;; Speech feedback for dictated prompts (rule "Sprechfeedback" in
;;; .agents/AGENTS.md).  A prompt counts as dictated when a transcript that
;;; voice-dictate.scm logged in the last 30 minutes is (almost) contained in
;;; it.  For such a prompt the hook hands the model the exact filler counts
;;; and, by chance, a practice round: Samuel is asked to say the thought
;;; again, structured.  Chance rather than a schedule, because unpredictable
;;; prompts keep the attention up (variable-ratio schedule).
;;;
;;; Reads the hook JSON on stdin, prints hookSpecificOutput JSON or nothing.
;;; Never fails a prompt: every error ends silently with exit 0.
;;;
;;; Tuning via environment (tests): SPEECH_PRACTICE_P (default 0.2).

(add-to-load-path
 (dirname (or (current-filename)
              (string-append (getenv "HOME") "/Projects/System/scripts/speech-practice-hook.scm"))))

(use-modules (ice-9 rdelim)
             (ice-9 textual-ports)
             (json)
             (srfi srfi-1)
             (srfi srfi-13)
             (lib speech-fillers))

(define probability
  (or (false-if-exception (string->number (getenv "SPEECH_PRACTICE_P"))) 0.2))
(define min-words 40)          ; shorter prompts are instructions, not speech
(define cooldown (* 30 60))    ; at most one practice round per half hour
(define window (* 30 60))      ; transcripts older than this are not matched

(define (data-file name) (string-append (voice-data-dir) "/" name))

(define (recent-transcripts now)
  "Logged transcripts of the last WINDOW seconds, oldest first."
  (let ((f (data-file "transcripts.jsonl")))
    (if (not (file-exists? f))
        '()
        (call-with-input-file f
          (lambda (port)
            ;; Only the tail matters; the log grows forever.
            (let ((size (stat:size (stat f))))
              (when (> size 200000)
                (seek port (- size 200000) SEEK_SET)
                (read-line port)))
            (let loop ((acc '()))
              (let ((line (read-line port)))
                (if (eof-object? line)
                    (reverse acc)
                    (let ((e (false-if-exception (json-string->scm line))))
                      (loop (if (and e (> (or (assoc-ref e "epoch") 0) (- now window)))
                                (cons e acc)
                                acc)))))))))))

(define (contained? transcript prompt-tokens)
  "At least 90 % of TRANSCRIPT's tokens occur in PROMPT-TOKENS; tolerates
small edits before sending."
  (let ((toks (speech-tokens transcript)))
    (and (pair? toks)
         (>= (count (lambda (t) (member t prompt-tokens)) toks)
             (* 0.9 (length toks))))))

(define (read-epoch name)
  (or (false-if-exception
       (string->number (string-trim-both (call-with-input-file (data-file name) get-string-all))))
      0))

(define (append-line name line)
  (let ((port (open-file (data-file name) "a")))
    (chmod port #o600)
    (display line port)
    (newline port)
    (close-port port)))

(define (main)
  (let* ((input (json-string->scm (get-string-all (current-input-port))))
         (prompt (or (assoc-ref input "prompt") ""))
         (now (current-time))
         (ptoks (speech-tokens prompt))
         (matched (filter (lambda (e) (contained? (or (assoc-ref e "text") "") ptoks))
                          (recent-transcripts now))))
    (unless (null? matched)
      (let* ((spoken (string-join (map (lambda (e) (assoc-ref e "text")) matched) " "))
             (words (word-count spoken))
             (draw (random 1.0 (random-state-from-platform)))
             (practice (and (>= words min-words)
                            (> (- now (read-epoch "practice-last")) cooldown)
                            (< draw probability))))
        (when practice
          (call-with-output-file (data-file "practice-last")
            (lambda (p) (display now p))))
        (append-line "practice.jsonl"
                     (format #f "{\"epoch\": ~a, \"words\": ~a, \"fillers\": ~a, \"practice\": ~a}"
                             now words (filler-total spoken) (if practice "true" "false")))
        (display
         (scm->json-string
          `(("hookSpecificOutput"
             . (("hookEventName" . "UserPromptSubmit")
                ("additionalContext"
                 . ,(string-append
                     "Sprechfeedback (voice-dictate): Diese Nachricht ist diktiert. "
                     (filler-summary spoken) "."
                     (if practice
                         " Sprechübung ausgelost (Zufall): Nach der Regel „Sprechfeedback“ statt zu antworten um die strukturierte Neufassung bitten, außer bei Zeitdruck oder Stress."
                         "")))))))))
      (newline))))

(catch #t main (lambda _ #t))
(exit 0)
