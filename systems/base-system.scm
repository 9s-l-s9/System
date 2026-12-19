(define-module (base-system)
  #:use-module (guix utils)
  #:use-module (gnu)
  #:use-module (gnu system accounts)
  #:use-module (gnu services pm)
  #:use-module (gnu services xorg)
  #:use-module (gnu services sddm)
  #:use-module (gnu services desktop)
  #:use-module (gnu services containers)
  #:use-module (gnu services sysctl)
  #:use-module (gnu services sound)
  #:use-module (gnu services linux)
  #:use-module (gnu services mcron)
  #:use-module (gnu services cups)
  #:use-module (gnu services ssh)
  #:use-module (gnu packages android)
  #:use-module (gnu packages wm)
  #:use-module (gnu packages cups)
  #:use-module (gnu packages display-managers)
  #:use-module (gnu packages imagemagick)
  #:use-module (guix gexp)
  #:use-module ((gnu packages xdisorg) #:select (xf86-input-wacom))
  #:use-module (gnu packages file-systems)
  #:use-module (gnu packages gnome)
  #:use-module (gnu packages linux)
  #:use-module (gnu packages version-control)
  #:use-module (nongnu packages linux)
  #:use-module (nongnu system linux-initrd)
  #:duplicates (merge-generics replace last)

  #:export (base-system))

;; Shared Xorg configuration (Wacom tablet support), used by the display
;; manager so the greeter's X server matches the session's.
;; NOTE: do not put keyboard-layout de/bone here — tried 2026-07-07, it broke
;; password entry at the greeter and the dead-keyboard bug turned out to be
;; key-event *delivery* (grab-shaped), not layout.
(define %xorg-wacom-configuration
  (xorg-configuration
   (modules (cons* xf86-input-wacom
                   %default-xorg-modules))
   (extra-config '("Section \"InputClass\"
                           Identifier \"Wacom Tablet\"
                           MatchDevicePath \"/dev/input/event*\"
                           MatchIsTablet \"on\"
                           Driver \"wacom\"
                         EndSection"))))

;; Optional sibling wallpaper collection; a fresh clone uses SDDM's stock
;; background. Copy the selected image into the store for the greeter.
(define %sddm-background
  (let ((image (string-append (dirname (dirname (current-source-directory)))
                              "/images/Bentheim_Forest.png")))
    (if (file-exists? image)
        (local-file image "sddm-background.png")
        (file-append sddm "/share/sddm/themes/maldives/background.jpg"))))

;; SDDM has no standalone background setting; the background belongs to the
;; theme. This takes the bundled "maldives" theme and swaps its background
;; for %sddm-background. Three Qt6-SDDM quirks: relative paths in theme.conf
;; resolve against SddmComponents (not the theme dir), so the path must be
;; absolute; the greeter has no WebP plugin, so convert to real PNG (some
;; files in ~/Projects/images are WebP despite their extension); and themes
;; must declare QtVersion=6 in metadata.desktop or the daemon demands the
;; Qt5 sddm-greeter binary, which Guix's Qt6-only build lacks, and silently
;; falls back to the embedded default theme (bug shared by all bundled
;; themes on Guix).
(define %sddm-custom-theme
  (computed-file
   "sddm-custom-themes"
   (with-imported-modules '((guix build utils))
     #~(begin
         (use-modules (guix build utils))
         (let* ((theme (string-append #$output "/custom"))
                (bg (string-append theme "/sddm-background.png")))
           (mkdir-p #$output)
           (copy-recursively #$(file-append sddm "/share/sddm/themes/maldives")
                             theme)
           (for-each make-file-writable (find-files theme))
           (invoke #$(file-append imagemagick "/bin/convert")
                   #$%sddm-background bg)
           (substitute* (string-append theme "/theme.conf")
             (("^background=.*")
              (string-append "background=" bg "\n")))
           (substitute* (string-append theme "/metadata.desktop")
             (("^\\[SddmGreeterTheme\\]")
              "[SddmGreeterTheme]\nQtVersion=6")))))))

(define-public base-system
  (operating-system
   (host-name "base")
   (timezone "Europe/Berlin")
    (locale "en_US.utf8")

    ;; Use non-free Linux and firmware
    (kernel linux)
    ;; Virtual webcam for cameras without UVC (see scripts/kamera-webcam.scm).
    (kernel-loadable-modules (list v4l2loopback-linux-module))
    (firmware (list linux-firmware))
    (initrd microcode-initrd)

    ;; Special german keyboard layout
    ;; No longer really needed because of external corne keyboard
    ;;(keyboard-layout (keyboard-layout "de" "bone"))

    ;; Guix doesn't like it when there isn't a file-systems/bootloader
    ;; entry, so add one that is meant to be overridden
     (bootloader (bootloader-configuration
              (bootloader grub-efi-bootloader)
              (targets '("/boot/efi"))
	      ))

    ;; Left empty deliberately: T450s.scm and X1.scm each build their own
    ;; file-systems from %base-file-systems, so anything defined here would
    ;; be dead. (An earlier tmpfs /tmp block here was never actually
    ;; mounted on either host; on an 8 GB machine running guix builds,
    ;; tmpfs /tmp would also be an OOM risk.)
    (file-systems '())

    (users (cons (user-account
                  (name "samuel")
                  (comment "Samuel")
                  (group "users")
                  (home-directory "/home/samuel")
                  (supplementary-groups '(
                                          "wheel"     ;; sudo
                                          "netdev"    ;; network devices
                                          "adbusers"  ;; Android devices over USB
                                          "kvm"
                                          "tty"
                                          "input"
                                          "cgroup"   ;; rootless podman: cgroup-v2 delegation
                                          "realtime"  ;; Enable realtime scheduling
                                          "lp"        ;; control printing devices
                                          "audio"     ;; control audio devices
                                          "video")))  ;; control video devices

                 %base-user-accounts))

    ;; Add the 'realtime' group
    (groups (cons (user-group (system? #t) (name "realtime"))
                  %base-groups))


    ;; Install bare-minimum system packages
    (packages (append (list
                        git
                        ntfs-3g
                        exfat-utils
                        fuse-exfat
			
                        swaylock       ;; Wayland locker for minde
                                       ;; (lock-screen!/suspend!); PAM entry
                                       ;; comes from the screen-locker service
                                       ;; below.

                        bluez          ;; bluetoothctl; the daemon comes from
                                       ;; bluetooth-service-type below. Audio
                                       ;; routing is PipeWire's job (Guix Home
                                       ;; home-pipewire-service-type), so no
                                       ;; bluez-alsa here.
                        gvfs)         ;; for user mounts
                      %base-packages))

    (services
     (append
      (list
       (udev-rules-service 'android android-udev-rules
                           #:groups '("adbusers"))
       ;; FHS loader path for foreign prebuilt binaries (Claude Code's native
       ;; Bun executable, uv-downloaded CPython, ...). Lets claude-guix --host
       ;; run them in a plain `guix shell` with no FHS container, i.e. with
       ;; sudo, /sys, herd and the real system. Guix's ld.so knows its own
       ;; glibc lib dir, so libc/libm/libpthread resolve without LD_LIBRARY_PATH.
       (extra-special-file "/lib64/ld-linux-x86-64.so.2"
                           (file-append glibc "/lib/ld-linux-x86-64.so.2"))
       ;; swaylock is Minde's ext-session-lock-v1 locker. Install its PAM
       ;; entry for password verification; no setuid program is needed.
       (service screen-locker-service-type
                (screen-locker-configuration
                 (name "swaylock")
                 (program (file-append swaylock "/bin/swaylock"))
                 (using-pam? #t)
                 (using-setuid? #f)))
       ;; Compressed swap in RAM, preferred over disk swap. The T450s uses
       ;; its priority-10 disk partition as spill-over behind this device.
       ;; zram cannot back hibernation; that needs real disk swap.
       (service zram-device-service-type
                (zram-device-configuration
                 (size "4G")
                 (compression-algorithm 'zstd)
                 (priority 100)))

       ;; /dev/video10 "Lumix S5II": the Lumix S5II has no UVC mode, so
       ;; scripts/kamera-webcam.scm pipes its gphoto2 live view in here.
       ;; exclusive_caps=1 makes browsers list it as a capture device.
       (service kernel-module-loader-service-type '("v4l2loopback"))
       (simple-service 'v4l2loopback-options etc-service-type
                       (list `("modprobe.d/v4l2loopback.conf"
                               ,(plain-file "v4l2loopback.conf"
                                            "options v4l2loopback video_nr=10 card_label=\"Lumix S5II\" exclusive_caps=1\n"))))

       ;; Daily afternoon TRIM: laptops usually sleep through Sunday 04:00.
       ;; Re-trimming is cheap; include all mounted supported file systems.
       (service mcron-service-type
                (mcron-configuration
                 (jobs (list #~(job "0 14 * * *"
                                    (string-append
                                     #$(file-append util-linux "/sbin/fstrim")
                                     " --all --quiet-unsupported"))))))

       ;; Rootless Podman instead of Docker (2026-07): dockerd + containerd
       ;; sat resident on an 8 GB machine and slowed boot for a tool used
       ;; occasionally; podman is daemonless so its idle cost is zero. Needs
       ;; the "cgroup" group membership above plus subuid/subgid ranges.
       ;; Old /var/lib/docker state is orphaned by the switch -- delete it
       ;; to reclaim disk once nothing in it is still wanted.
       (service rootless-podman-service-type
                (rootless-podman-configuration
                 (subgids (list (subid-range (name "samuel"))))
                 (subuids (list (subid-range (name "samuel"))))))

       ;; TLP applies the CPU and device policy. schedutil scales frequency
       ;; with demand; turbo stays enabled and battery mode favors performance.
       ;; Avoid defaults that add latency to storage, audio or input devices.
       (service tlp-service-type
                (tlp-configuration
                 ;; intel_pstate runs in passive mode here (no HWP), so the
                 ;; governors are the generic cpufreq ones and "powersave"
                 ;; pins the minimum frequency (~800 MHz: sluggish typing).
                 ;; schedutil scales with load and ramps up instantly.
                 (cpu-scaling-governor-on-ac (list "schedutil"))
                 (cpu-scaling-governor-on-bat (list "schedutil"))
                 (cpu-boost-on-ac? #t)
                 (cpu-boost-on-bat? #t)
                 (sched-powersave-on-bat? #f)   ;; default #t parks cores on battery
                 (cpu-energy-perf-policy-on-ac "balance_performance")
                 (cpu-energy-perf-policy-on-bat "performance")
                 (sata-linkpwr-on-bat "med_power_with_dipm") ;; default min_power adds I/O latency
                 (disk-apm-level-on-bat (list "254" "254"))  ;; default 128; moot on SSDs but explicit
                 (wifi-pwr-on-bat? #f)          ;; default #t causes wifi latency spikes
                 (sound-power-save-on-bat 0)    ;; default 1s HDA suspend pops/delays audio
                 (runtime-pm-on-bat "on")       ;; default "auto" adds PCIe wake latency
                 (usb-autosuspend? #f)))        ;; external keyboard/BT must never sleep
       ;; The 15 W Broadwell/Skylake CPUs in these thin chassis thermal-throttle
       ;; under sustained load; thermald manages the envelope proactively so
       ;; turbo degrades gradually instead of collapsing at the trip point.
       (service thermald-service-type)
       (service bluetooth-service-type
		(bluetooth-configuration
		 (auto-enable? #t)))

       (service cups-service-type
         (cups-configuration
           (web-interface? #t)
           (extensions
             (list cups-filters epson-inkjet-printer-escpr hplip-minimal))))
       (service plasma-desktop-service-type)

       ;; SSH server on both hosts, so each can reach the other in either
       ;; direction (ssh/TRAMP to X1.local or T450s.local via mDNS, see
       ;; name-service-switch below).  Key-only login: no password guessing
       ;; over the network, no root login.  Keys come from
       ;; ~/.ssh/authorized_keys until they are declared here via
       ;; `authorized-keys'.
       (service openssh-service-type
                (openssh-configuration
                 (password-authentication? #f)
                 (permit-root-login #f)))

       ;; SDDM instead of GDM (removed from %desktop-services below):
       ;; themeable login manager; "custom" is maldives with our wallpaper.
       (service sddm-service-type
                (sddm-configuration
                 (theme "custom")
                 (themes-directory %sddm-custom-theme)
                 ;; Guix defaults Numlock=on (upstream default is none).
                 ;; Leave the lock state unchanged at login; forcing NumLock
                 ;; previously broke key matching in X11 sessions.
                 (numlock "none")
                 (xorg-configuration %xorg-wacom-configuration)))

       )
      (modify-services %desktop-services
      (delete gdm-service-type)

      ;; VM tuning for the zram-swap setup; the kernel defaults assume disk
      ;; swap. page-cluster 0 drops the 8-page swap-in readahead that only
      ;; amortises seeks on rotating disks; swappiness 150 (>100) tells the
      ;; kernel zram I/O is cheaper than dropping file cache. dirty_bytes
      ;; caps write-back buffering at 256 MB (default is 20% of RAM ~1.6 GB)
      ;; so bulk writes (guix gc, image pulls) stop stalling the desktop
      ;; behind a SATA flush.
      (sysctl-service-type config =>
                           (sysctl-configuration
                            (inherit config)
                            (settings (append
                                       '(("vm.swappiness" . "150")
                                         ("vm.page-cluster" . "0")
                                         ("vm.dirty_bytes" . "268435456")
                                         ("vm.dirty_background_bytes" . "67108864"))
                                       %default-sysctl-settings))))

      ;; PipeWire (via home-pipewire-service-type in base-home.scm) owns
      ;; audio, including Bluetooth. Keep pulseaudio-service-type for the
      ;; ALSA glue it sets up, but stop the real PulseAudio daemon from
      ;; autospawning and stealing devices from pipewire-pulse.
      (pulseaudio-service-type config =>
                               (pulseaudio-configuration
                                (inherit config)
                                (client-conf '((autospawn . no)))))

      (elogind-service-type config =>
                            (elogind-configuration
                             (inherit config)
                             ;; Keep long-running jobs alive even when the lid
                             ;; closes. Manual suspend remains available, but
                             ;; elogind no longer initiates it implicitly.
                             (handle-lid-switch 'ignore)
                             (handle-lid-switch-external-power 'ignore)
                             (handle-lid-switch-docked 'ignore)))

      ;; Power off at 5 % instead of the default hybrid sleep at 2 %. Hybrid
      ;; sleep needs a hibernation image, but the disk swap is smaller than RAM
      ;; and there is no resume= target, so it never happened: the battery ran
      ;; flat, and with a worn CMOS cell (X1 Yoga 1st) the RTC reset to 2001.
      ;; That forced setting the clock in the firmware setup by hand and made
      ;; shepherd's timers spin after the NTP jump (mail/calendar sync, TLS
      ;; "certificate not yet valid"). A clean power-off keeps enough charge
      ;; in the main battery to hold the RTC for days.
      (upower-service-type config =>
                           (upower-configuration
                            (inherit config)
                            ;; UPower requires low > critical > action.
                            (percentage-critical 8)
                            (percentage-action 5)
                            (critical-power-action 'power-off)))

      (guix-service-type config => (guix-configuration
                                                     (inherit config)
                                                     ;; The daemon fetches each item from the first
                                                     ;; URL that has it, and nonguix also serves
                                                     ;; plain Guix packages.  Listed first, it
                                                     ;; delivered almost everything at ~0.3 MB/s
                                                     ;; versus ~1.3 MB/s from bordeaux on the same
                                                     ;; line (2026-11-15), so it goes last: it then
                                                     ;; only supplies what the Guix servers lack.
                                                     (substitute-urls
                                                      (append %default-substitute-urls
                                                              (list "https://substitutes.nonguix.org")))
                                                     ;; The daemon counts substitute downloads as
                                                     ;; build jobs and defaults to one, so it
                                                     ;; fetched one item at a time.  On this line a
                                                     ;; single connection tops out at ~1.3 MB/s while
                                                     ;; four parallel ones reach ~5 MB/s (measured
                                                     ;; 2026-11-15).  Builds use all cores each, so
                                                     ;; four large local builds at once could strain
                                                     ;; 8 GB; almost everything here is substituted.
                                                     (extra-options '("--max-jobs=4"))
                                                     (authorized-keys
                                                      (append (list (plain-file "non-guix.pub"
										"(public-key (ecc (curve Ed25519) (q #C1FD53E5D4CE971933EC50C9F307AE2171A2D3B52C804642A7A35F84F3A4EA98#)))"))
                                                              %default-authorized-guix-keys)))))

      ))

    ;; Allow resolution of '.local' host names with mDNS
    (name-service-switch %mdns-host-lookup-nss)))
