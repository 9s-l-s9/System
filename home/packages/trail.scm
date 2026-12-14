(define-module (packages trail)
  #:use-module (packages trail-lock)
  #:use-module (guix packages)
  #:use-module (guix git-download)
  #:use-module (guix gexp)
  #:use-module (guix build-system gnu)
  #:use-module ((guix licenses) #:prefix license:)
  #:use-module (gnu packages emacs)
  #:use-module (gnu packages gtk)
  #:use-module (gnu packages freedesktop)
  #:use-module (gnu packages pkg-config))

;; Use the same Emacs headers and executable as the Home daemon.
(define-public emacs-trail
  (package
    (name "emacs-trail")
    (version (git-version "0.1" "0" trail-commit))
    (source
     (origin
       (method git-fetch)
       (uri (git-reference
             (url "https://github.com/9s-l-s9/trailing-cursor-emacs")
             (commit trail-commit)))
       (file-name (git-file-name name version))
       (sha256 (base32 trail-hash))))
    (build-system gnu-build-system)
    (native-inputs (list pkg-config emacs-next-pgtk))
    (inputs (list gtk+ wayland cairo))
    (arguments
     (list
      #:parallel-build? #f
      #:phases
      #~(modify-phases %standard-phases
          (delete 'configure)
          (add-before 'build 'setup
            (lambda args (setenv "HOME" (getcwd))))
          (replace 'install
            (lambda args
              (let ((lisp (string-append #$output "/share/emacs/site-lisp"))
                    (doc (string-append #$output "/share/doc/emacs-trail")))
                (for-each (lambda (file) (install-file file lisp))
                          '("trail.el" "trail.elc" "trail-native.so"))
                (install-file "prototype/trail/LICENSE.neovide" doc)))))))
    (home-page "https://github.com/9s-l-s9/trailing-cursor-emacs")
    (synopsis "Animated cursor trails for PGTK Emacs on Wayland")
    (description "Trail draws cursor motion on a transparent Wayland surface
  and leaves editing and cursor placement to Emacs.")
    (license license:gpl3+)))
