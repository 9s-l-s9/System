#!/usr/bin/env guile
!#
;;; eco-toggle.scm --- Toggle eco mode while agents keep running
;;;
;;; First invocation enters eco mode, second one restores everything:
;;;   - screen backlight to 0% (previous level is remembered)
;;;   - Bluetooth rfkill-blocked
;;;   - Zen and Bitwarden quit (SIGTERM: Zen saves its session, no dialog);
;;;     Zen is restarted on leave if it was running, Bitwarden is not
;;;   - adb server stopped (it polls USB while e-readers are attached)
;;;   - KDE Connect (kdeconnectd + indicator) stopped; restarted on leave
;;; Wi-Fi and CPU performance stay untouched: never trade performance for
;;; battery, on battery or not (see tlp-configuration in base-system.scm).
;;; Not scriptable without root: the ThinkPad lid logo LED
;;; (/sys/class/leds/tpacpi::lid_logo_dot); e-readers or phones on USB
;;; charge from the battery, so entering eco mode warns about them.
;;; Bound to the minde prefix key "h" (services/minde.scm, "eco mode").
;;;
;;; Usage: eco-toggle.scm [on|off]   (no argument toggles)
;;;
;;; The minde autostart runs `eco-toggle.scm off` at every login.  The
;;; ThinkPad firmware remembers the Bluetooth kill switch across reboots,
;;; so an eco session ended by a reboot would otherwise leave Bluetooth
;;; silently blocked (the autostart restores brightness, so nothing looks
;;; like eco mode), and the state file would then invert the toggle.
;;; KDE Connect is only restarted when the state file says eco mode was on,
;;; so the login run does not start a second daemon next to the autostart.
;;; Zen is only restarted by the toggle itself, never by `off`: a browser
;;; popping up at login after an eco session ended by reboot is a surprise.
;;;
;;; State file: line 1 the saved brightness, line 2 "zen" if Zen was
;;; running when eco mode started.

(use-modules (ice-9 popen)
             (ice-9 rdelim)
             (ice-9 format))

(define state-file
  (string-append (or (getenv "XDG_CACHE_HOME")
                     (string-append (getenv "HOME") "/.cache"))
                 "/eco-mode-state"))

(define (system-output cmd)
  (let* ((port (open-input-pipe cmd))
         (output (read-line port)))
    (close-pipe port)
    (if (eof-object? output) "" (string-trim-both output))))

(define (try cmd)
  "Run CMD, return #t on success; never throw."
  (zero? (status:exit-val (system cmd))))

;; USB vendor IDs of devices that charge from the laptop: Google/Android
;; (Boox, Fairphone in adb/MTP mode), Rakuten Kobo (Tolino).
(define charging-usb-pattern "ID (18d1|4173):")

(define (zen-running?)
  (try "pgrep -x zen >/dev/null 2>&1"))

(define (restart-zen!)
  "Start Zen detached, after any instance still saving its session exits."
  ;; Starting while the old process is still shutting down would hit
  ;; Firefox's "already running" dialog; wait up to 10 s.
  (let wait ((tries 20))
    (when (and (> tries 0) (zen-running?))
      (usleep 500000)
      (wait (- tries 1))))
  (unless (zen-running?)
    (try "setsid zen >/dev/null 2>&1 &")))

(define (enter-eco!)
  (let ((brightness (system-output "brightnessctl get"))
        (zen? (zen-running?)))
    (call-with-output-file state-file
      (lambda (port)
        (display brightness port)
        (newline port)
        (when zen? (display "zen" port) (newline port)))))
  (try "brightnessctl set 0%")
  (try "rfkill block bluetooth 2>/dev/null")
  ;; Guix wraps binaries, so process names are .foo-real: match full lines.
  (try "pkill -TERM -x zen 2>/dev/null")
  (try "pkill -TERM -f '[b]itwarden' 2>/dev/null")
  (try "adb kill-server >/dev/null 2>&1")
  (try "pkill -TERM -f '[k]deconnect-indicator' 2>/dev/null")
  (try "pkill -TERM -f '[k]deconnectd' 2>/dev/null")
  (let ((usb (system-output
              (format #f "lsusb | grep -E '~a' | cut -d' ' -f7- | paste -sd ';'"
                      charging-usb-pattern))))
    (unless (string-null? usb)
      (format #t "eco: still charging over USB, unplug: ~a~%" usb)))
  (format #t "eco: on~%"))

(define (read-state)
  "Return (BRIGHTNESS . ZEN?) from the state file, or #f if absent."
  (false-if-exception
   (call-with-input-file state-file
     (lambda (port)
       (let* ((brightness (read-line port))
              (zen (read-line port)))
         (cons brightness
               (and (string? zen) (string=? (string-trim-both zen) "zen"))))))))

(define* (leave-eco! #:key restart-zen?)
  "Restore everything.  Idempotent: safe to run when eco mode is not on.
With RESTART-ZEN?, also reopen Zen if eco mode had closed it."
  (let* ((state (read-state))
         (brightness (and state (car state)))
         (zen? (and state (cdr state))))
    (when (file-exists? state-file)
      (try (format #f "brightnessctl set ~a"
                   (if (and (string? brightness)
                            (not (string-null? brightness)))
                       brightness
                       "60%")))
      (unless (try "pgrep -f '[k]deconnectd' >/dev/null")
        (try "setsid kdeconnectd >/dev/null 2>&1 &")
        (try "setsid kdeconnect-indicator >/dev/null 2>&1 &"))
      (delete-file state-file)
      (when (and restart-zen? zen?)
        (restart-zen!)))
    ;; Always unblock: the block may have outlived the state file (reboot).
    (try "rfkill unblock bluetooth 2>/dev/null"))
  (format #t "eco: off~%"))

(define eco-on? (file-exists? state-file))

(let ((args (cdr (command-line))))
  (cond ((null? args) (if eco-on? (leave-eco! #:restart-zen? #t) (enter-eco!)))
        ((string=? (car args) "off") (leave-eco!))
        ((string=? (car args) "on") (unless eco-on? (enter-eco!)))
        (else (format (current-error-port) "usage: eco-toggle.scm [on|off]~%")
              (exit 2))))
