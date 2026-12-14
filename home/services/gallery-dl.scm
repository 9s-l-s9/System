;;; gallery-dl.scm --- Back up saved images (Pinterest boards etc.) with gallery-dl
;;;
;;; gallery-dl downloads the original files behind gallery pages (Pinterest,
;;; Instagram, X, Tumblr, ...).  Every URL in
;;; ~/.local/share/gallery-dl/backup-urls (one per line, `#' starts a
;;; comment) is mirrored below ~/Pictures/images/; the list is local because
;;; it names private accounts, and this repository is public.  An archive
;;; remembers what was fetched, so a run only downloads what is new.
;;;
;;; The login comes from the Zen browser's cookies (the profile whose
;;; cookies.sqlite changed last), so private boards work as long as the
;;; browser is signed in; no password is stored.  Sites signed in via Google
;;; are fine: the site's own session cookie is what counts.
;;;
;;; The timer checks daily and runs once the last good run is a week old,
;;; so a laptop that was off on the day catches up.  Log:
;;; ~/.local/state/gallery-dl/backup.log.
;;;
;;; Paths avoid the characters Windows and exFAT forbid (`:' becomes `_'),
;;; so the tree can be copied to the exFAT backup disk as it is.

(define-module (services gallery-dl)
  #:use-module (gnu home services)
  #:use-module (gnu home services shepherd)
  #:use-module (gnu packages video)
  #:use-module (gnu services)
  #:use-module (guix gexp)
  #:export (gallery-dl-services))

;; $XDG_CONFIG_HOME/gallery-dl/config.json, also used by manual runs.
(define gallery-dl-config
  (plain-file
   "gallery-dl-config.json"
   "{
  \"extractor\": {
    \"base-directory\": \"~/Pictures/images\",
    \"archive\": \"~/Pictures/images/.gallery-dl-archive.sqlite3\",
    \"sleep-request\": 0.5,
    \"path-restrict\": \"windows\",
    \"pinterest\": {
      \"directory\": [\"pinterest\", \"{board[name]|'_ohne-board'}\"],
      \"filename\": \"{id}_{num}.{extension}\",
      \"archive\": \"~/Pictures/images/pinterest/.archive.sqlite3\",
      \"archive-format\": \"{id}_{num}\",
      \"sections\": true,
      \"videos\": true
    },
    \"twitter\": {
      \"directory\": [\"x\", \"{subcategory}\"],
      \"filename\": \"{date:%Y-%m-%d}_{author[name]}_{tweet_id}_{num}.{extension}\",
      \"text-tweets\": true,
      \"videos\": true,
      \"postprocessors\": [{
        \"name\": \"metadata\",
        \"event\": \"post\",
        \"mode\": \"custom\",
        \"skip\": true,
        \"filename\": \"{date:%Y-%m-%d}_{author[name]}_{tweet_id}.txt\",
        \"content-format\": \"@{author[name]} ({author[nick]}), {date:%Y-%m-%d %H:%M}\\nhttps://x.com/{author[name]}/status/{tweet_id}\\n\\n{content}\\n\"
      }]
    }
  },
  \"output\": {\"mode\": \"null\", \"log\": \"[{name}][{levelname}] {message}\"}
}
"))

(define gallery-dl-backup-program
  (program-file
   "gallery-dl-backup"
   (with-imported-modules '((guix build utils))
     #~(begin
         (use-modules ((guix build utils) #:select (mkdir-p find-files))
                      (ice-9 rdelim)
                      (srfi srfi-1)
                      (srfi srfi-13))
         (define home (getenv "HOME"))
         (define urls-file (string-append home "/.local/share/gallery-dl/backup-urls"))
         (define state (string-append home "/.local/state/gallery-dl"))
         (define stamp (string-append state "/last-backup"))
         (define week (* 7 24 60 60))

         (define (urls)
           (call-with-input-file urls-file
             (lambda (port)
               (let loop ((acc '()))
                 (let ((line (read-line port)))
                   (if (eof-object? line)
                       (reverse acc)
                       (let ((url (string-trim-both
                                   (car (string-split line #\#)))))
                         (loop (if (string-null? url) acc (cons url acc))))))))))

         ;; The Zen profile in use is the one whose cookies changed last.
         (define (zen-profile)
           (let ((dir (string-append home "/.zen")))
             (and (file-exists? dir)
                  (let ((dbs (find-files dir "^cookies\\.sqlite$")))
                    (and (pair? dbs)
                         (dirname
                          (car (sort dbs (lambda (a b)
                                           (> (stat:mtime (stat a))
                                              (stat:mtime (stat b))))))))))))

         (define (due?)
           (or (not (file-exists? stamp))
               (> (- (current-time) (stat:mtime (stat stamp))) week)))

         (when (and (file-exists? urls-file) (due?) (pair? (urls)))
           (mkdir-p state)
           (setenv "PATH" (string-append #$(file-append gallery-dl "/bin") ":"
                                         #$(file-append yt-dlp "/bin") ":"
                                         #$(file-append ffmpeg "/bin") ":"
                                         (or (getenv "PATH") "")))
           (let* ((profile (zen-profile))
                  (log (open-file (string-append state "/backup.log") "a"))
                  (code (begin
                          (format log "~%=== ~a~%" (strftime "%F %T" (localtime (current-time))))
                          (force-output log)
                          ;; Guile 3 hands file ports to the child as
                          ;; its stdout and stderr.
                          (status:exit-val
                           (with-output-to-port log
                             (lambda ()
                               (with-error-to-port log
                                 (lambda ()
                                   ;; Only this config: without it gallery-dl
                                   ;; would fall back to ./gallery-dl/ and no
                                   ;; archive, fetching everything again.
                                   (apply system* "gallery-dl"
                                          "--config-ignore" "-c" #$gallery-dl-config
                                          (append
                                           (if profile
                                               (list "--cookies-from-browser"
                                                     (string-append "firefox:" profile))
                                               '())
                                           (urls)))))))))))
             (format log "=== exit ~a~%" code)
             (close-port log)
             ;; 0: all fine; 4: single files failed (e.g. a deleted original).
             ;; Anything else (network, login) retries tomorrow.
             (when (memv code '(0 4))
               (call-with-output-file stamp
                 (lambda (port) (display (current-time) port))))))))))

(define (gallery-dl-timer _config)
  (list (shepherd-timer '(gallery-dl-backup)
                        "30 12 * * *"
                        #~(#$gallery-dl-backup-program)
                        #:documentation
                        "Weekly gallery-dl backup of the URLs in ~/.local/share/gallery-dl/backup-urls.")))

(define (gallery-dl-packages _config)
  (list gallery-dl yt-dlp))

(define (gallery-dl-xdg-files _config)
  `(("gallery-dl/config.json" ,gallery-dl-config)))

(define gallery-dl-service-type
  (service-type
   (name 'gallery-dl)
   (extensions
    (list
     (service-extension home-profile-service-type gallery-dl-packages)
     (service-extension home-xdg-configuration-files-service-type gallery-dl-xdg-files)
     (service-extension home-shepherd-service-type gallery-dl-timer)))
   (default-value #f)
   (description "Back up image collections with gallery-dl.")))

(define (gallery-dl-services)
  (list (service gallery-dl-service-type)))
