(define-module (packages portal-wlr)
  #:use-module (gnu packages freedesktop)
  #:use-module (guix packages)
  #:export (portal-wlr-for-minde))

;; Keep Guix's patches and helper paths. Recheck the frame timer and buffer
;; lifetime before carrying this patch to another backend version.
(define portal-wlr-for-minde
  (if (string=? (package-version xdg-desktop-portal-wlr) "0.8.2")
      (package-with-extra-patches
       xdg-desktop-portal-wlr
       (list (canonicalize-path
              (search-path %load-path "packages/xdg-desktop-portal-wlr-resize.patch"))))
      xdg-desktop-portal-wlr))
