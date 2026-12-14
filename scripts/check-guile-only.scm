#!/usr/bin/env -S guile -s
!#

(use-modules (ice-9 format)
             (ice-9 popen)
             (ice-9 rdelim)
             (srfi srfi-1)
             (srfi srfi-13))

(define allowed-suffixes
  '(".scm" ".org"))

(define (git-script-files)
  "Tracked and non-ignored untracked paths, exactly as they appear on disk."
  (let* ((port (open-pipe* OPEN_READ "git" "ls-files" "-z" "--cached" "--others"
                          "--exclude-standard" "--" "scripts"))
         (paths (read-string port))
         (status (close-pipe port)))
    (unless (zero? status)
      (error "check-guile-only: git ls-files failed" status))
    (delete "" (string-split paths #\nul))))

(define (allowed-script-file? path)
  (any (lambda (suffix) (string-suffix? suffix path))
       allowed-suffixes))

(define (main)
  (let ((violations (filter (lambda (path)
                              (not (allowed-script-file? path)))
                            (git-script-files))))
    (if (null? violations)
        (begin
          (format #t "Guile-only script policy check passed.~%")
          (exit 0))
        (begin
          (format (current-error-port)
                  "Guile-only script policy violation(s):~%")
          (for-each (lambda (path)
                      (format (current-error-port) "  ~a~%" path))
                    violations)
          (exit 1)))))

(main)
