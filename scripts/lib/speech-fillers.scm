(define-module (lib speech-fillers)
  #:use-module (ice-9 format)
  #:use-module (ice-9 rdelim)
  #:use-module (srfi srfi-1)
  #:use-module (srfi srfi-13)
  #:export (speech-tokens
            filler-hits
            filler-total
            word-count
            target-word
            target-count
            filler-summary
            json-escape
            voice-data-dir
            log-transcript!))

;;; Counts German filler words in dictated text, for the speech feedback in
;;; the global agent instructions (.agents/AGENTS.md, "Sprechfeedback").
;;; voice-dictate.scm shows the counts right after transcription and logs
;;; every transcript; speech-practice-hook.scm reads that log.  The lexicon
;;; follows Bewerbungen/interview-training/sprachanalyse/analyse.py, but
;;; counts on tokens without sentence boundaries, so "also" and "ja" are
;;; counted everywhere.  No dependencies beyond Guile: dictation must never
;;; fail because a library is missing.

(define (voice-data-dir)
  (string-append (or (getenv "XDG_DATA_HOME")
                     (string-append (getenv "HOME") "/.local/share"))
                 "/voice-dictate"))

(define single
  '("ja" "halt" "schon" "eigentlich" "einfach" "wirklich" "total" "echt"
    "krass" "quasi" "sozusagen" "bisschen" "eher" "ziemlich" "vielleicht"
    "wahrscheinlich" "relativ" "tatsächlich" "natürlich" "letztendlich"
    "grundsätzlich" "also" "okay" "naja" "sowas" "irgendwie" "irgendwas"
    "irgendein" "irgendeine" "irgendeinen" "irgendeinem" "irgendwo"
    "irgendwelche" "irgendwann"))

;; Phrases as token lists; counted as one filler each.
(define phrases
  '(("das" "heißt") ("ich" "meine") ("ich" "mein") ("wie" "gesagt")
    ("oder" "so") ("und" "so") ("so" "ein") ("so" "eine") ("so" "einen")
    ("so" "was") ("keine" "ahnung") ("im" "endeffekt")
    ("auf" "jeden" "fall") ("auf" "alle" "fälle")))

(define (speech-tokens text)
  "Lower-case words of TEXT (letters only, umlauts included)."
  (let loop ((cs (string->list (string-downcase text))) (cur '()) (acc '()))
    (define (flush) (if (null? cur) acc (cons (list->string (reverse cur)) acc)))
    (cond ((null? cs) (reverse (flush)))
          ((char-alphabetic? (car cs)) (loop (cdr cs) (cons (car cs) cur) acc))
          (else (loop (cdr cs) '() (flush))))))

(define (word-count text) (length (speech-tokens text)))

(define (prefix? pat toks)
  (and (>= (length toks) (length pat))
       (every string=? pat (take toks (length pat)))))

(define (filler-hits text)
  "Alist (filler . count), most frequent first."
  (let loop ((toks (speech-tokens text)) (prev #f) (acc '()))
    (define (bump key)
      (let ((cell (assoc key acc)))
        (if cell
            (begin (set-cdr! cell (1+ (cdr cell))) acc)
            (cons (cons key 1) acc))))
    (if (null? toks)
        (sort (reverse acc) (lambda (a b) (> (cdr a) (cdr b))))
        (let* ((tok (car toks))
               (pat (find (lambda (p) (prefix? p toks)) phrases)))
          (cond
           (pat (loop (drop toks (length pat)) (last pat) (bump (string-join pat " "))))
           ((member tok single) (loop (cdr toks) tok (bump tok)))
           ;; "noch mal" means "again", "gerade eben" "just now".
           ((and (string=? tok "mal") (not (equal? prev "noch"))) (loop (cdr toks) tok (bump tok)))
           ((and (string=? tok "eben") (not (equal? prev "gerade"))) (loop (cdr toks) tok (bump tok)))
           (else (loop (cdr toks) tok acc)))))))

(define (filler-total text) (fold + 0 (map cdr (filler-hits text))))

(define (target-word)
  "The weekly target word from <voice-data-dir>/zielwort, default \"ja\"."
  (let ((f (string-append (voice-data-dir) "/zielwort")))
    (or (false-if-exception
         (let ((w (string-trim-both (call-with-input-file f read-line))))
           (and (not (string-null? w)) (string-downcase w))))
        "ja")))

(define (target-count text word)
  (or (assoc-ref (filler-hits text) word)
      (count (lambda (t) (string=? t word)) (speech-tokens text))))

(define (filler-summary text)
  "One line: words, fillers per 100 words, target word count, top three."
  (let* ((n (word-count text))
         (f (filler-total text))
         (w (target-word))
         (top (take (filler-hits text) (min 3 (length (filler-hits text))))))
    (format #f "~a Wörter, ~a Füllwörter (~a je 100), Zielwort „~a“ ~a×~a"
            n f (string-map (lambda (c) (if (char=? c #\.) #\, c))
                            (format #f "~,1f" (if (zero? n) 0 (/ (* 100.0 f) n))))
            w (target-count text w)
            (if (null? top) ""
                (string-append "; am häufigsten "
                               (string-join (map (lambda (c) (format #f "~a ~a" (car c) (cdr c))) top)
                                            ", "))))))

(define (json-escape s)
  "S as a JSON string literal."
  (string-append
   "\""
   (string-concatenate
    (map (lambda (c)
           (case c
             ((#\") "\\\"") ((#\\) "\\\\") ((#\newline) "\\n") ((#\return) "\\r") ((#\tab) "\\t")
             (else (if (< (char->integer c) 32)
                       (format #f "\\u~4,'0x" (char->integer c))
                       (string c)))))
         (string->list s)))
   "\""))

(define (log-transcript! text)
  "Append TEXT with its filler counts to the transcript log."
  (let ((dir (voice-data-dir)))
    (unless (file-exists? dir) (mkdir dir #o700))
    (let ((port (open-file (string-append dir "/transcripts.jsonl") "a")))
      (chmod port #o600)
      (format port "{\"epoch\": ~a, \"ts\": ~a, \"words\": ~a, \"fillers\": ~a, \"target\": ~a, \"target_count\": ~a, \"text\": ~a}~%"
              (current-time)
              (json-escape (strftime "%Y-%m-%dT%H:%M:%S" (localtime (current-time))))
              (word-count text) (filler-total text)
              (json-escape (target-word)) (target-count text (target-word))
              (json-escape text))
      (close-port port))))
