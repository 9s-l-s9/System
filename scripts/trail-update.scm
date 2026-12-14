;;; Run from the System root. Keep the existing pin on network failures.
(use-modules (ice-9 popen)
             (ice-9 regex)
             (ice-9 textual-ports)
             (json)
             (guix build utils)
             ((guix build syscalls) #:select (mkdtemp!)))

(define repo "9s-l-s9/trailing-cursor-emacs")
(define lock "home/packages/trail-lock.scm")
(define pinned (caddr (call-with-input-file lock
                        (lambda (p) (read p) (read p)))))

(define (output . command)
  (let* ((port (apply open-pipe* OPEN_READ command))
         (text (get-string-all port)))
    (unless (zero? (close-pipe port)) (error "command failed" command))
    (string-trim-both text)))

(define (latest)
  (let* ((url (string-append "https://api.github.com/repos/" repo
                             "/actions/workflows/check.yml/runs"
                             "?branch=main&event=push&status=success&per_page=1"))
         (data (json-string->scm (output "curl" "-fsS" "--max-time" "20" url)))
         (run (vector-ref (assoc-ref data "workflow_runs") 0))
         (sha (assoc-ref run "head_sha")))
    (and (equal? (assoc-ref run "path") ".github/workflows/check.yml")
         (equal? (assoc-ref run "head_branch") "main")
         (equal? (assoc-ref run "conclusion") "success")
         (string-match "^[0-9a-f]{40}$" sha)
         sha)))

(define (update sha dir)
  (let ((tree (string-append dir "/source"))
        (candidate (string-append dir "/packages/trail-lock.scm")))
    (invoke "git" "clone" "--quiet" "--single-branch" "--branch" "main"
            (string-append "https://github.com/" repo ".git") tree)
    (invoke "git" "-C" tree "merge-base" "--is-ancestor" pinned sha)
    (invoke "git" "-C" tree "merge-base" "--is-ancestor" sha "origin/main")
    (invoke "git" "-C" tree "checkout" "--quiet" "--detach" sha)
    (delete-file-recursively (string-append tree "/.git"))
    (mkdir-p (dirname candidate))
    (copy-file "home/packages/trail.scm" (string-append dir "/packages/trail.scm"))
    (let ((hash (output "guix" "hash" "-rx" tree)))
      (call-with-output-file candidate
        (lambda (port)
          (format port "(define-module (packages trail-lock))~%~%")
          (format port "(define-public trail-commit ~s)~%" sha)
          (format port "(define-public trail-hash ~s)~%" hash))))
    ;; Test the new source with the same channels as Home before replacing the pin.
    (invoke "guix" "time-machine" "-C" "channels.scm" "--" "build"
            "-L" dir "-e" "(@ (packages trail) emacs-trail)")
    (rename-file candidate lock)
    (format #t "Updated Trail to ~a.~%" sha)))

(unless (equal? (getenv "TRAIL_UPDATE") "0")
  (catch #t
    (lambda ()
      (let ((sha (latest)))
        (cond
         ((not sha) (error "No verified Trail run"))
         ((equal? sha pinned) (format #t "Trail is up to date (~a).~%" sha))
         (else
          (let ((dir (mkdtemp! "home/packages/.trail.XXXXXX")))
            (dynamic-wind
              (const #t)
              (lambda () (update sha (canonicalize-path dir)))
              (lambda () (delete-file-recursively dir))))))))
    (lambda (key . args)
      (format (current-error-port) "Keeping Trail at ~a (~s ~s).~%" pinned key args))))
