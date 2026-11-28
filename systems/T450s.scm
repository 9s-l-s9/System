(define-module (T450s)
  #:use-module (guix utils)
  #:use-module (base-system)
  #:use-module (privileged-scripts)
  #:use-module (gnu packages video)
  #:use-module (gnu bootloader)
  #:use-module (gnu bootloader grub)
  #:use-module (gnu services)
  #:use-module (gnu system)
  #:use-module (gnu system pam)
  #:use-module (gnu system file-systems)
  #:use-module (gnu system keyboard)
  #:use-module (guix gexp))

;; The shared selector uses the verified GitHub binary pinned in System.
;; Run make minde-install before reconfiguring on a new PC.
;; MINDE_BUILD_LOCAL=1 explicitly opts into compiling the working checkout.
(define minde
  (primitive-load (string-append (dirname (current-source-directory))
                                 "/minde-package.scm")))

(operating-system
  (inherit base-system)
  (keyboard-layout (keyboard-layout "de" "bone"))
  (host-name "T450s")

  ;; Suspend/resume reliability on the T450s (Broadwell + i915).
  ;; mem_sleep_default=deep forces real S3 suspend (not the lighter s2idle
  ;; that leaves the machine warm), and i915.enable_psr=0 disables panel
  ;; self-refresh, which is the usual cause of the display wedging on resume.
  ;; T450s-specific: leave X1 on the default kernel arguments.
  ;;
  ;; i915.enable_fbc=1 turns on framebuffer compression (supported on
  ;; Broadwell) to cut memory bandwidth and idle power. Added 2026-09-18;
  ;; if the panel flickers or tears, drop it the way PSR was dropped.
  (kernel-arguments (append '("mem_sleep_default=deep" "i915.enable_psr=0"
                              "i915.enable_fbc=1")
                            %default-kernel-arguments))

  ;; Add minde system-wide so SDDM finds its wayland-session entry in
  ;; /run/current-system/profile/share/wayland-sessions.
  ;;
  ;; intel-vaapi-driver (i965) is the VA-API backend for the Broadwell
  ;; HD 5500.  The Zen launcher (home/packages/zen.scm) turns on hardware
  ;; video decoding only when this driver is present in
  ;; /run/current-system/profile, so the shared home configuration stays
  ;; untouched and X1 is unaffected.
  (packages (cons* minde intel-vaapi-driver
                   (operating-system-packages base-system)))

  ;; Print L runs an immutable system copy, never the writable checkout.
  ;; Session keyboard layout groups, read by minde from XKB_DEFAULT_*
  ;; (/etc/environment via pam_env at SDDM login; Print X switches).
  ;; de(bone) first for the built-in keyboard; us second for the Corne.
  (services (append (list (simple-service 'keyboard-layout session-environment-service-type
                                            '(("XKB_DEFAULT_LAYOUT" . "de,us")
                                              ("XKB_DEFAULT_VARIANT" . "bone,"))))
                          (privileged-script-services)
                    (operating-system-user-services base-system)))
  (sudoers-file (privileged-sudoers "samuel"))

  (file-systems
   (append
    (list (file-system
           (device (uuid "bbd2fd05-4888-45bc-bc6f-714b4245289c"))
           (mount-point "/")
           (type "ext4")
           ;; no-atime: skip the access-time write on every file read (SSD).
           ;; This is a mount flag, not a driver option: the initrd passes
           ;; the options string raw to mount(2), ext4 rejects "noatime"
           ;; there, the root mount fails and the kernel panics (gen 101).
           (flags '(no-atime))))
    %base-file-systems))

  ;; /dev/sda2, re-initialised with mkswap 2026-07-08 (it used to carry a
  ;; stale swsuspend signature that made shepherd fail to swapon during
  ;; reconfigure). Priority 10 keeps it strictly a spill-over behind the
  ;; zram device (priority 100, base-system.scm): pages land here only when
  ;; compressed RAM is exhausted, instead of waking the OOM killer.
  (swap-devices (list (swap-space
                       (target (uuid "7f8c9350-eb0c-4ee4-9249-033923569373"))
                       (priority 10)
                       (discard? #t))))

  (bootloader
   (bootloader-configuration
    (bootloader grub-bootloader)
    (targets (list "/dev/sda")))))
