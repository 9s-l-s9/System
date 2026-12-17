(define-module (packages base-packages)
  #:use-module (gnu packages)
  #:use-module (packages emacs-build)
  #:use-module (guix packages)
  #:use-module (guix gexp)
  #:use-module (guix utils)
  #:use-module (packages anki)
  #:use-module (packages eca)
  #:use-module (packages font-ia-writer)
  #:use-module (packages font-space-mono)
  #:use-module (packages modus-buffer-theme)
  #:use-module (packages portal-wlr)
  #:use-module (packages trail)
  #:use-module (packages typst-preview)
  #:use-module (packages whisper)
  #:use-module (packages zen)
  #:export (all-packages)
  #:export (wsl2-packages)
  #:export (programming-packages)
  #:export (utilities-packages)
  #:export (emacs-packages)
  #:export (for-emacs-next)
  #:export (fonts-packages))

;; Development

(define programming-packages
  (list "python"
        "guile-ts"
        "guile-lsp-server"
        "make"
        "python-lsp-server"    ; pylsp LSP backend for eglot
        "ruff"                 ; fast linter + formatter
        "python-pytest"        ; test runner
        "python-mypy"          ; static type checker
        "tree-sitter-python"   ; grammar for python-ts-mode
        "tree-sitter-typst"    ; grammar for typst-ts-mode
        "openjdk"              ; ECA server runtime (JVM)
        "parinfer-rust"        ; helix.scm formatter for scheme files
        ;"r"
        ;"sqlite"
        ;"duckdb"
        ;; Emacs native compilation needs a C driver for libgccjit.  Without
        ;; it `native-comp-available-p' still reports #t, but every
        ;; compilation fails and Emacs silently runs byte-code only.
        "gcc-toolchain"
        ))

;; CLI utilities (portable: work everywhere)

(define cli-utilities-packages
  (list "tree" "curl"
        "rsync" "zip" "unzip"
        "glibc-locales" "mpv" "ripgrep" "git-lfs" "yt-dlp" "d2"
        "file"
        "guile-json"                 ; scripts/mail-export.scm
        "whisper-cpp" "ffmpeg"       ; local speech-to-text (whisper.el)
        "github-cli"))               ; `gh`, used as services/git.scm's credential helper

;; System utilities (hardware / desktop daemons)

(define system-utilities-packages
  (list "android-platform-tools-bin" ; adb/fastboot >= 30 with `adb pair' (binary-guix)
        "hostapd"         ; wireplumber comes from home-pipewire-service-type
        "gphoto2"           ; Lumix live view, scripts/kamera-webcam.scm
        "alsa-utils"        ; alsamixer/amixer for the hardware (card-level)
                            ; HDA controls PipeWire doesn't manage (Speaker,
                            ; PCM, Headphone); use `alsamixer -c 0`
                            ; dnsmasq intentionally omitted: NetworkManager manages
                            ; its own internal dnsmasq instance for split DNS; a
                            ; second dnsmasq binary in PATH causes version conflicts
                            ; and DNS failures after channel updates.
        "ark" "flatpak"))

(define utilities-packages
  (append cli-utilities-packages
          system-utilities-packages))

;; Fonts (portable). font-nerd-symbols supplies the glyphs for Emacs nerd-icons.

(define fonts-packages
  (list "font-ipa-ex" "font-fira-code" "font-jetbrains-mono" "font-iosevka"
        "font-google-roboto" "font-lato" "font-inconsolata" "font-victor-mono"
        "font-fantasque-sans"
        "font-anonymous-pro"
        "font-ipa-mj-mincho"          ; Mincho companion to font-ipa-ex
        "font-nerd-symbols"           ; icon glyphs for emacs-nerd-icons
        "font-google-noto-emoji"      ; graphical frames, including the daemon
        ;; design-skill manual aesthetic: Plex Mono body; Space Mono is custom.
        "font-ibm-plex"))

;; Emacs packages (portable: identical on all machines)

(define emacs-packages
  (list
   "emacs-avy"
   "emacs-cape"
   "emacs-consult"
   "emacs-corfu"
   ;;"emacs-dashboard"
   ;;"emacs-dired-preview"
   "emacs-diredfl"
   ;"emacs-doom-themes"
   "emacs-eat"
   ;"emacs-ebib"
   ;"emacs-ef-themes"
   ;"emacs-elisp-demos"
   ;;"emacs-eshell-did-you-mean"
   ;;"emacs-eshell-prompt-extras"
   ;;"emacs-eshell-syntax-highlighting"
   "emacs-focus"
   "emacs-gptel"
   "emacs-helpful"
   "emacs-highlight-indent-guides"
   ;"emacs-htmlize"
   "emacs-magit"
   "emacs-marginalia"
   ;"emacs-markdown-preview-mode"
   "emacs-meow"
   "emacs-notmuch"
   "emacs-nerd-icons"
   "emacs-nerd-icons-completion"
   "emacs-nerd-icons-dired"

   ;; "emacs-nano-modeline"
   "emacs-orderless"
   ;;"emacs-org-modern"
   ;;"emacs-org-present"
   ;;"emacs-org-transclusion"
   "emacs-pdf-tools"
   "emacs-rg"
   "emacs-sudo-edit"
   "emacs-typst-ts-mode"
   ;;"emacs-telega"
   "emacs-vertico"
   "emacs-vundo"))

;; Build every Emacs Lisp package with the Emacs that actually runs it.
;;
;; Guix compiles Emacs packages with `emacs-minimal' (stable, 30.x) while
;; this configuration runs `emacs-next-pgtk' (31.x).  The mismatch has two
;; costs.  Correctness: macros whose expansion changed between releases --
;; `define-globalized-minor-mode' is one -- leave the .elc and the runtime
;; disagreeing (seen as "Symbol's value as variable is void:
;; diredfl-mode--set-explicitly").  Speed: the .eln files Guix ships in
;; lib/emacs/native-site-lisp carry Emacs 30's ABI hash, so Emacs 31 ignores
;; them and recompiles everything into ~/.config/emacs/eln-cache on first
;; load.  Rewriting the build-system input to the very `emacs-next-pgtk' we
;; run makes the store .eln match ahead of time (`emacs-next-minimal' would
;; fix the macros but is built without native compilation).  `#:deep? #t'
;; reaches the implicit build-system input.  Cost: no substitutes for the
;; rewritten packages; they are built locally and rebuilt whenever emacs-next
;; moves in the channel.

;; Packages whose *test suites* do not pass under Emacs 31 although the
;; packages themselves work.  Only their tests are switched off; the code is
;; still built with the rewritten Emacs.  Re-check each entry when the
;; package or emacs-next is updated.
;;
;; - emacs-eat: eat-test-character-sets stores a non-byte value into a
;;   unibyte string, which Emacs 31 rejects (one of 57 tests).
(define %tests-broken-on-emacs-next
  '("emacs-eat"))

(define (without-tests pkg)
  (package
    (inherit pkg)
    (arguments
     (substitute-keyword-arguments (package-arguments pkg)
       ((#:tests? _ #f) #f)))))

;; Emacsen the build system may be handed: the default `emacs-minimal' and
;; the full `emacs' some packages request via `#:emacs' (emacs-sudo-edit).
(define %build-emacs-names
  '("emacs-minimal" "emacs"))

(define (emacs-next-mapping pkg)
  (cond ((member (package-name pkg) %build-emacs-names)
         emacs-next-pgtk-for-build)
        ((member (package-name pkg) %tests-broken-on-emacs-next)
         (without-tests pkg))
        (else pkg)))

;; `package-mapping' rather than `package-input-rewriting/spec' so the test
;; exceptions above apply to every occurrence in the graph, including a
;; package pulled in as somebody else's dependency.  The cut stops the walk
;; at the build Emacs itself; its own graph has nothing to rewrite.
(define for-emacs-next
  (package-mapping emacs-next-mapping
                   (lambda (pkg) (member (package-name pkg) %build-emacs-names))
                   #:deep? #t))

;; Name used at the call sites below.
(define emacs-package-for-next for-emacs-next)

;; Custom packages missing from upstream Guix (package objects, not specs).
;; The optional modus-buffer-theme checkout yields #f
;; when missing. Trail already builds against the runtime emacs-next-pgtk.
(define custom-home-packages
  (filter identity
          (list anki-bin
                (for-emacs-next emacs-eca)
                (and emacs-modus-buffer-theme
                     (for-emacs-next emacs-modus-buffer-theme))
                emacs-trail
                (for-emacs-next emacs-typst-preview)
                (for-emacs-next emacs-whisper)
                font-ia-writer
                font-space-mono)))

;; Editors

(define editors-packages
  (list "emacs-next-pgtk"
        "helix"))

;; Shell

(define shell-packages
  (list "fish"))

;; Typesetting

(define typesetting-packages
  (list "typst-bin"
        "tinymist-bin"   ; preview server for typst-preview.el (typst-conf.el)
        "haunt"))

;; Wayland desktop

(define wayland-packages
  (list "gammastep" "mako" "fuzzel" "swaybg"
        "foot"                        ; terminal
        "wtype" "libnotify"           ; scripts/voice-dictate.scm on Wayland: typing + notify-send
        "grim" "slurp"                ; Wayland screenshots (grim + region select)
        "eww"                         ; Minde bar and sysinfo widgets
        "brightnessctl"
        "wayland-utils"              ; wayland-info for mindectl doctor screencast
        "xdg-utils"))

;; KDE desktop

(define kde-packages
  (list "dolphin" "kmix" "konsole"
        ;; Phone<->PC file transfer (also works without a Plasma session):
        ;; provides the kdeconnectd daemon, `kdeconnect-cli`, and the
        ;; `kdeconnect-indicator` tray app. Uses ports 1714-1764 TCP/UDP,
        ;; which are already reachable (no firewall service on this system).
        "kdeconnect"
        ;; Dolphin KIO workers for remote/device protocols. Without this the
        ;; mtp:// worker is missing and browsing a USB-connected phone errors
        ;; out. Pulls in libmtp for the actual MTP transport.
        "kio-extras"))

;; GUI theming

(define gui-theming-packages
  (list "breeze-icons" "oxygen-icons" "gtk+"))

;; GUI apps (desktop only)

(define gui-app-packages
  (list "inkscape" "gimp" "libreoffice"))

;; Browser / passwords

(define (chromium-with-pipewire)
  ;; WebRTC dlopens libpipewire-0.3.so.0 at runtime. Restrict its library
  ;; path to Chromium and retain Guix's desktop entry and chromedriver.
  (let ((browser (specification->package "ungoogled-chromium-wayland"))
        (pipewire (specification->package "pipewire")))
    (package
      (inherit browser)
      ;; This launcher uses the prebuilt browser input. The inherited
      ;; Chromium source archive is unused by its trivial builder.
      (source #f)
      (arguments
       (substitute-keyword-arguments (package-arguments browser)
         ((#:builder builder)
          #~(begin
              #$builder
              (let ((exe (string-append #$output "/bin/chromium")))
                (substitute* exe
                  (("^exec ")
                   (string-append "export LD_LIBRARY_PATH=" #$pipewire
                                  "/lib${LD_LIBRARY_PATH:+:}$LD_LIBRARY_PATH\nexec "))
                  (("\\$@") "\"$@\""))
                (chmod exe #o555)))))))))

(define browser-packages
  (list "bitwarden-desktop"))

;; Network

(define network-packages
  (list "openssh"
        "network-manager"
        "network-manager-openvpn"))

;; Assemblers

;; Full desktop configuration
(define (all-packages)
  (append
   (specifications->packages
    (append programming-packages
            cli-utilities-packages
            system-utilities-packages
            wayland-packages
            kde-packages
            gui-theming-packages
            browser-packages
            network-packages
            fonts-packages
            editors-packages
            shell-packages
            gui-app-packages
            typesetting-packages))
   (map (compose emacs-package-for-next specification->package) emacs-packages)
   ;; Resolve this package explicitly: another active channel also exports a
   ;; package named wl-clipboard, making a string specification ambiguous.
   (cons zen-browser-bin
         (append (list (chromium-with-pipewire) portal-wlr-for-minde
                       (@ (gnu packages xdisorg) wl-clipboard))
                 custom-home-packages))))

;; WSL2: portable development environment (no X11, no desktop, no browsers)
(define (wsl2-packages)
  (append
   (specifications->packages
    (append programming-packages
            cli-utilities-packages
            fonts-packages
            editors-packages
            shell-packages
            typesetting-packages))
   (map (compose emacs-package-for-next specification->package) emacs-packages)
   custom-home-packages))
