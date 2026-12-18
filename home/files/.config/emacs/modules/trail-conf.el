;;; trail-conf.el --- Cursor animation on Wayland -*- lexical-binding: t -*-
;;; Code:

;; Shepherd starts the daemon before Wayland is available.
(defun sls-trail-enable (frame)
  "Enable Trail once the first graphical PGTK FRAME opens."
  (when (and (eq (window-system frame) 'pgtk)
             (getenv "WAYLAND_DISPLAY")
             (fboundp 'window-cursor-info)
             module-file-suffix
             (require 'trail nil t))
    (remove-hook 'after-make-frame-functions #'sls-trail-enable)
    (setq trail-style 'kitty
          ;; Terminal programs move the cursor on every echo.  Animating
          ;; it held back Eat frames and added 20-30 ms spikes while
          ;; typing into Pi.
          trail-excluded-modes '(eat-mode))
    (trail-mode 1)))

(unless noninteractive
  (add-hook 'after-make-frame-functions #'sls-trail-enable)
  (sls-trail-enable (selected-frame)))

(provide 'trail-conf)
;;; trail-conf.el ends here
