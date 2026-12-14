#!/usr/bin/env -S guile -s
!#
;;; mail-draft --- turn a plain-text file into a Mailfence draft
;;;
;;; Input: a text file with a few header lines, a blank line, then the body:
;;;
;;;   To: Matthias Wegerle <matthias.wegerle@docmorris.de>
;;;   Subject: Re: Kennenlernen mit Gowan
;;;   In-Reply-To: <CAxyz@mail.gmail.com>
;;;
;;;   Hallo Matthias,
;;;   ...
;;;
;;; Only In-Reply-To is needed for a reply: To and Subject then default to
;;; the original's Reply-To/From and "Re: <subject>", and References is
;;; rebuilt from the original so the reply threads correctly; the
;;; original's text (from its export in ~/Mail/text) is quoted with "> "
;;; below the reply, as a mail client would.  Cc is
;;; optional.  Attach: takes one or more comma-separated file paths
;;; (relative to the current directory or absolute); the draft then becomes
;;; multipart/mixed with each file as a base64 attachment.
;;;
;;; The draft is written into ~/Mail/mailfence/Drafts and uploaded with
;;; `mbsync mailfence-drafts'.  It is never sent: review and send it in
;;; the Mailfence web UI or Emacs.  Not in the Mailfence app: it sends a
;;; draft without In-Reply-To and References (X-Mailer "Mailfence Mail"),
;;; so the reply leaves its thread at the recipient; the web UI keeps them.
;;;
;;; PDF attachments that start with a Bewerbungen title page are checked
;;; before the draft is written: a title page that names a university none
;;; of the recipients belongs to (e.g. an "ETH Zürich" bundle in a mail to
;;; tum.de) stops the script.  A header line "Attach-Title-Check: off"
;;; skips the check for one file.
;;;
;;; Usage: mail-draft.scm [--no-sync] FILE

(use-modules (ice-9 binary-ports)
             (ice-9 popen)
             (ice-9 rdelim)
             (ice-9 regex)
             (ice-9 textual-ports)
             (rnrs bytevectors)
             (srfi srfi-1)
             (srfi srfi-13))
(add-to-load-path (dirname (or (current-filename) "scripts/mail-draft.scm")))
(use-modules (lib attachment-check))

(fluid-set! %default-port-encoding "UTF-8")
(unless (string-contains-ci (or (false-if-exception (setlocale LC_ALL "")) "") "UTF-8")
  (false-if-exception (setlocale LC_ALL "C.UTF-8")))

(define drafts-dir
  (string-append (getenv "HOME") "/Mail/mailfence/Drafts"))
(define identity-file
  (string-append (getenv "HOME") "/.local/share/mailfence/identity.scm"))

(define (die fmt . args)
  (apply format (current-error-port) (string-append "mail-draft: " fmt "~%") args)
  (exit 1))

;; Address from the private identity file (see home/lib/mail-identity.scm).
(define (from-address)
  (unless (file-exists? identity-file)
    (die "~a missing (see home/lib/mail-identity.scm)" identity-file))
  (let ((addr (assq-ref (call-with-input-file identity-file read) 'address)))
    (unless (and (string? addr) (string-index addr #\@))
      (die "no valid 'address in ~a" identity-file))
    (string-append "Samuel Levi Schmidt <" addr ">")))

(define (command-output program . args)
  (let* ((port (apply open-pipe* OPEN_READ program args))
         (out (get-string-all port)))
    (close-pipe port)
    out))

;;; Parsing

(define (split-header-block text)
  "Return (headers . body); headers is an alist with downcased keys."
  (let* ((end (or (string-contains text "\n\n") (string-length text)))
         (head (substring text 0 end))
         (body (if (< end (string-length text)) (substring text (+ end 2)) "")))
    (cons (filter-map
           (lambda (line)
             (let ((colon (string-index line #\:)))
               (and colon
                    (cons (string-downcase (string-trim-both (substring line 0 colon)))
                          (string-trim-both (substring line (+ colon 1)))))))
           (string-split head #\newline))
          body)))

(define (header alist key)
  (let ((cell (assoc key alist)))
    (and cell (not (string-null? (cdr cell))) (cdr cell))))

(define (original-header msg-id name)
  "Header NAME of the message MSG-ID from the notmuch database, or #f."
  (let* ((raw (command-output "notmuch" "show" "--format=raw"
                              (string-append "id:" msg-id)))
         (end (or (string-contains raw "\n\n") (string-length raw)))
         (head (regexp-substitute/global #f "\r?\n[ \t]+" (substring raw 0 end)
                                         'pre " " 'post))
         (m (regexp-exec (make-regexp (string-append "(^|\n)" name ":[ \t]*([^\n]*)")
                                      regexp/icase)
                         head)))
    (and m (string-trim-both (match:substring m 2)))))

(define (bare-id id)
  (string-trim-both id (char-set #\< #\> #\space)))

(define (original-text-body msg-id)
  "Body of MSG-ID from its text export in ~/Mail/text, or #f.  Not `notmuch
reply': it quotes only text/plain parts, and many recruiting mails are HTML-only."
  (let* ((hit (command-output "grep" "-rlxF" "--include=*.txt"
                              (string-append "Message-ID: <" msg-id ">")
                              (string-append (getenv "HOME") "/Mail/text")))
         (file (and (not (string-null? hit)) (car (string-split hit #\newline)))))
    (and file
         (let* ((text (call-with-input-file file get-string-all))
                (end (string-contains text "\n\n")))
           (and end (substring text (+ end 2)))))))

(define (quoted-original msg-id)
  "\"Am <Datum> um <Zeit>, <Absender> schrieb:\" plus the original body quoted
with \"> \", as mail clients do on reply; empty if the original is unknown."
  (let ((body (original-text-body msg-id))
        (from (original-header msg-id "From"))
        (date (original-header msg-id "Date")))
    (cond
     ((not body)
      ;; Not exported yet (export runs after each sync): notmuch's own quote
      ;; still works for text/plain mails.
      (let* ((raw (command-output "notmuch" "reply" (string-append "id:" msg-id)))
             (end (string-contains raw "\n\n"))
             (lines (if end (string-split (substring raw (+ end 2)) #\newline) '()))
             ;; "Non-text part: …" marks skipped HTML/attachment parts.
             (kept (remove (lambda (l) (string-prefix? "Non-text part:" l)) lines)))
        (if (any (lambda (l) (and (string-prefix? "> " l)
                                  (not (string-null? (string-trim-both (substring l 2))))))
                 kept)
            (string-append "\n\n" (string-trim-right (string-join kept "\n")))
            (begin
              (format (current-error-port)
                      "mail-draft: WARNUNG: Ursprungsmail ~a weder in ~~/Mail/text noch als Text in notmuch; Entwurf ohne Zitat~%"
                      msg-id)
              ""))))
     (else
        (string-append
         "\n\n"
         (if date
             (string-append "Am " (string-trim-both
                                   (command-output "date" "-d" date "+%d.%m.%Y um %H:%M"))
                            ", ")
             "")
         (or from "") " schrieb:\n"
         (string-join
          (map (lambda (line) (if (string-null? line) ">" (string-append "> " line)))
               (string-split (string-trim-right body) #\newline))
          "\n"))))))

;;; RFC 2047 encoding for non-ASCII header text

(define base64-chars
  "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/")

(define (base64 bv)
  (let ((len (bytevector-length bv)))
    (let loop ((i 0) (acc '()))
      (if (>= i len)
          (string-concatenate-reverse acc)
          (let* ((b0 (bytevector-u8-ref bv i))
                 (b1 (if (< (+ i 1) len) (bytevector-u8-ref bv (+ i 1)) 0))
                 (b2 (if (< (+ i 2) len) (bytevector-u8-ref bv (+ i 2)) 0))
                 (n (+ (ash b0 16) (ash b1 8) b2))
                 (c (lambda (shift) (string (string-ref base64-chars
                                                        (logand (ash n (- shift)) 63)))))
                 (chunk (string-append (c 18) (c 12)
                                       (if (< (+ i 1) len) (c 6) "=")
                                       (if (< (+ i 2) len) (c 0) "="))))
            (loop (+ i 3) (cons chunk acc)))))))

(define (ascii? s)
  (string-every (lambda (ch) (< (char->integer ch) 128)) s))

(define (encode-word s)
  (if (ascii? s)
      s
      (string-append "=?UTF-8?B?" (base64 (string->utf8 s)) "?=")))

(define (encode-addresses s)
  "Encode non-ASCII display names in a comma-separated address list."
  (string-join
   (map (lambda (addr)
          (let ((m (string-match "^[ \t]*\"?([^<\"]*)\"?[ \t]*<([^>]+)>" addr)))
            (if (and m (not (ascii? (match:substring m 1))))
                (string-append (encode-word (string-trim-both (match:substring m 1)))
                               " <" (match:substring m 2) ">")
                (string-trim-both addr))))
        (string-split s #\,))
   ", "))

;;; Attachments

(define (wrap-76 s)
  "Split S into CRLF-free lines of at most 76 characters (RFC 2045)."
  (let loop ((i 0) (acc '()))
    (if (>= i (string-length s))
        (string-join (reverse acc) "\n")
        (loop (+ i 76)
              (cons (substring s i (min (string-length s) (+ i 76))) acc)))))

(define (mime-type file)
  (cond ((string-suffix-ci? ".pdf" file) "application/pdf")
        ((string-suffix-ci? ".png" file) "image/png")
        ((or (string-suffix-ci? ".jpg" file) (string-suffix-ci? ".jpeg" file)) "image/jpeg")
        ((string-suffix-ci? ".txt" file) "text/plain; charset=utf-8")
        ((string-suffix-ci? ".md" file) "text/markdown; charset=utf-8")
        (else "application/octet-stream")))

(define (attachment-paths headers)
  (let ((v (header headers "attach")))
    (if v
        (map (lambda (p)
               (let ((p (string-trim-both p)))
                 (unless (file-exists? p) (die "attachment not found: ~a" p))
                 p))
             (remove string-null? (string-split v #\,)))
        '())))

(define (check-attachment-titles headers recipients attachments)
  "Stop when a PDF title page names a university none of RECIPIENTS belongs to."
  (let ((off (header headers "attach-title-check")))
    (unless (and off (string-ci=? (string-trim-both off) "off"))
      (for-each
       (lambda (path)
         (when (string-suffix-ci? ".pdf" path)
           (let ((text (pdf-first-page-text path)))
             (unless text
               (die "cannot read page 1 of ~a (pdftotext); fix that or add \"Attach-Title-Check: off\"" path))
             (when (title-page? text)
               (format #t "Titelblatt ~a: ~a~%" (basename path) (string-join (title-lines text) " / "))
               (let ((bad (title-mismatches text recipients)))
                 (unless (null? bad)
                   (die "~a: title page names ~a, but no recipient is at that domain (~a). Wrong bundle?"
                        (basename path) (string-join bad ", ") recipients)))))))
       attachments))))

(define (attachment-part boundary path)
  (let* ((name (encode-word (basename path)))
         (data (call-with-input-file path get-bytevector-all #:binary #t)))
    (string-append
     "--" boundary "\n"
     "Content-Type: " (mime-type path) "; name=\"" name "\"\n"
     "Content-Disposition: attachment; filename=\"" name "\"\n"
     "Content-Transfer-Encoding: base64\n"
     "\n"
     (wrap-76 (base64 data)) "\n")))

;;; Building the message

(define (rfc2822-date)
  (setlocale LC_TIME "C")
  (strftime "%a, %d %b %Y %H:%M:%S %z" (localtime (current-time))))

(define (unique-name)
  (format #f "~a.~a_~a.~a" (current-time) (getpid) (random 1000000 (random-state-from-platform))
          (gethostname)))

(define (build-message headers body)
  (let* ((reply-to (let ((v (header headers "in-reply-to"))) (and v (bare-id v))))
         (to (or (header headers "to")
                 (and reply-to (or (original-header reply-to "Reply-To")
                                   (original-header reply-to "From")))
                 (die "no To: and no In-Reply-To: to take it from")))
         (subject (or (header headers "subject")
                      (and reply-to
                           (let ((s (or (original-header reply-to "Subject") "")))
                             ;; The raw header may be an RFC 2047 encoded word
                             ;; ("=?iso-8859-1?Q?Re:_R=FCck...?="), so also look
                             ;; for "Re:" at the start of its Q or B payload.
                             (if (or (string-prefix-ci? "re:" s)
                                     (string-match
                                      "^=\\?[^?]+\\?([Qq]\\?[Rr][Ee](:|=3[Aa])|[Bb]\\?(UmU6|UkU6|cmU6))"
                                      s))
                                 s
                                 (string-append "Re: " s))))
                      (die "no Subject:")))
         (references (and reply-to
                          (string-trim-both
                           (string-append (or (original-header reply-to "References") "")
                                          " <" reply-to ">"))))
         (cc (header headers "cc"))
         (body (if reply-to
                   (string-append (string-trim-right body) (quoted-original reply-to))
                   body))
         (attachments (let ((paths (attachment-paths headers)))
                        (check-attachment-titles headers (string-append to " " (or cc "")) paths)
                        paths))
         (boundary (string-append "=_" (unique-name)))
         (from (from-address))
         (domain (let ((at (string-index from #\@)))
                   (string-trim-right (substring from (+ at 1)) #\>))))
    (string-append
     "Date: " (rfc2822-date) "\n"
     "From: " from "\n"
     "To: " (encode-addresses to) "\n"
     (if cc (string-append "Cc: " (encode-addresses cc) "\n") "")
     "Subject: " (encode-word subject) "\n"
     "Message-ID: <" (unique-name) "@" domain ">\n"
     (if reply-to (string-append "In-Reply-To: <" reply-to ">\n") "")
     (if references (string-append "References: " references "\n") "")
     "MIME-Version: 1.0\n"
     (if (null? attachments)
         (string-append
          "Content-Type: text/plain; charset=utf-8\n"
          "Content-Transfer-Encoding: 8bit\n"
          "\n"
          (string-trim-right body) "\n")
         (string-append
          "Content-Type: multipart/mixed; boundary=\"" boundary "\"\n"
          "\n"
          "--" boundary "\n"
          "Content-Type: text/plain; charset=utf-8\n"
          "Content-Transfer-Encoding: 8bit\n"
          "\n"
          (string-trim-right body) "\n"
          (string-concatenate
           (map (lambda (p) (attachment-part boundary p)) attachments))
          "--" boundary "--\n")))))

(define (write-draft message)
  ;; Maildir flags D (draft) and S (seen); mbsync uploads unnumbered files.
  (let ((file (string-append drafts-dir "/cur/" (unique-name) ":2,DS")))
    (unless (file-exists? (string-append drafts-dir "/cur"))
      (die "~a missing; run mbsync once first" drafts-dir))
    (call-with-output-file file (lambda (p) (put-string p message)))
    file))

(define (main args)
  (let* ((no-sync? (member "--no-sync" args))
         (files (remove (lambda (a) (string-prefix? "--" a)) (cdr args))))
    (unless (= (length files) 1)
      (die "usage: mail-draft.scm [--no-sync] FILE"))
    (let* ((parsed (split-header-block
                    (call-with-input-file (car files) get-string-all)))
           (file (write-draft (build-message (car parsed) (cdr parsed)))))
      (format #t "Entwurf: ~a~%" file)
      (unless no-sync?
        (system* "mbsync" "mailfence-drafts")
        (system* "notmuch" "new" "--quiet")
        (format #t "In Mailfence unter Drafts.~%"))
      (when (header (car parsed) "in-reply-to")
        ;; The Mailfence app drops In-Reply-To/References on send.
        (format #t "Im Mailfence-Web (Browser) senden, nicht in der App: die App entfernt In-Reply-To/References, die Antwort landet beim Empfaenger nicht im Thread.~%")))))

(main (command-line))
