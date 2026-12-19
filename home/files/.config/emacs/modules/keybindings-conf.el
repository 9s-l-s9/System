;;; keybindings-conf.el --- Meow modal keybindings -*- lexical-binding: t -*-
;;; Code:

;; Leader keys meow's keypad reserves and never passes through:
;;   m -> M-   g -> C-M-   SPC -> literal   c/h/x -> C-c/C-h/C-x prefixes
;; So SPC m / SPC c never reach a leader command.  SPC c c is C-c C-c
;; (send mail, org confirm), so the C-c prefix stays as it is.

;; App launcher: SPC o <key>.  Apps live only here, not on the leader.
(defvar-keymap sls-apps-map
  :doc "Start an app (SPC o)."
  "m" #'notmuch                 ; mail
  "c" #'sls-config-jump         ; any file in ~/Projects/System
  "v" #'magit-status
  "t" #'eat
  "d" #'dired
  "i" #'ibuffer
  "a" #'gptel
  "e" #'eca
  "k" #'sls-anki                ; flashcards (Karten): review, add, edit
  "n" #'valsi
  "g" #'valsi-agents)           ; agents of all projects
(fset 'sls-apps-map sls-apps-map)

(defvar-keymap sls-panels-map
  :doc "Manage the shared sidebar (SPC v)."
  "b" #'sls-side-panel-select-buffer
  "p" #'sls-side-panel-pin
  "o" #'sls-side-panel-pop-out
  "f" #'sls-side-panel-focus
  "q" #'sls-side-panel-hide
  "t" #'window-toggle-side-windows
  "u" #'winner-undo
  "r" #'winner-redo)
(fset 'sls-panels-map sls-panels-map)

(defun meow-setup ()
  (setq meow-cheatsheet-layout meow-cheatsheet-layout-qwerty)
  (setf (alist-get 'valsi meow-replace-state-name-list) "BROWSE")
  ;; Read-only applications keep their native maps underneath Meow motion.
  ;; Editable buffers (including message composition and chats) use normal.
  (dolist (mode '(special-mode help-mode helpful-mode Info-mode
                  dired-mode ibuffer-mode bookmark-bmenu-mode
                  notmuch-hello-mode notmuch-search-mode notmuch-show-mode
                  notmuch-tree-mode magit-mode pdf-view-mode compilation-mode
                  sls-anki-decks-mode sls-anki-review-mode sls-anki-notes-mode))
    (setf (alist-get mode meow-mode-state-list) 'motion))
  (dolist (mode '(message-mode notmuch-message-mode eca-chat-mode eat-mode ghostel-mode))
    (setf (alist-get mode meow-mode-state-list) 'normal))
  (meow-motion-overwrite-define-key
   '("j" . sls-ui-previous)
   '("k" . sls-ui-next)
   '("l" . meow-left)
   '("r" . meow-right)
   '("RET" . sls-ui-open)
   '("q" . sls-ui-quit)
   '("<escape>" . ignore))
  (meow-leader-define-key
   '("o" . sls-apps-map)       ; apps: SPC o m mail, SPC o v magit, SPC o c config ...
   '("." . sls-ui-actions)
   '("\\" . sls-ui-native-key)
   '("RET" . sls-ui-open)
   '("e" . sls-ui-refresh)
   '("q" . sls-ui-quit)
   '("v" . sls-panels-map)
   ;; Navigation panels (all open in right side window)
   '("d" . sls-dired-sidebar-toggle)
   '("s" . sls-imenu-toggle)
   '("r" . sls-recentf-open)
   '("b" . sls-bookmarks-open)
   ;; Actions
   '("p" . sls-new-entry-pkb)
   '("E" . sls-export-org-to-html-and-pdf)
   '("t" . sls-typst-preview)     ; toggle the Typst browser preview
   '("n" . sls-typst-note)        ; visible note in a Typst draft
   '("T" . sls-capture-todo)       ; quick-capture to the shared wm.org inbox
   '("y" . sls-copy-file-path)
   '("R" . sls-reload-init-file) ; reload config in place (no daemon restart)
   '("u" . vundo)              ; visual undo tree
   '("f" . sls-window-focus)
   ;; AI (the gptel chat itself is SPC o a)
   '("A" . gptel-menu)
   '("w" . whisper-run))       ; voice to text (dictation)

  (meow-normal-define-key
   '("0" . meow-expand-0)
   '("9" . meow-expand-9)
   '("8" . meow-expand-8)
   '("7" . meow-expand-7)
   '("6" . meow-expand-6)
   '("5" . meow-expand-5)
   '("4" . meow-expand-4)
   '("3" . meow-expand-3)
   '("2" . meow-expand-2)
   '("1" . meow-expand-1)
   '("-" . negative-argument)
   '(";" . meow-reverse)
   '("," . meow-inner-of-thing)
   '("." . meow-bounds-of-thing)
   '("[" . meow-beginning-of-thing)
   '("]" . meow-end-of-thing)
   '("a" . avy-goto-char-2)
   '("A" . meow-open-below)
   '("b" . meow-back-word)
   '("B" . meow-back-symbol)
   '("c" . copy-region-as-kill)
   '("d" . meow-delete)
   '("D" . meow-backward-delete)
   '("e" . meow-next-word)
   '("E" . meow-next-symbol)
   '("f" . sudo-edit-find-file)
   '("F" . meow-find)
   '("G" . meow-cancel-selection)
   '("g" . meow-grab)
   '("i" . meow-insert)
   '("I" . meow-open-above)
   '("j" . meow-prev)
   '("J" . meow-prev-expand)
   '("k" . meow-next)
   '("K" . meow-next-expand)
   '("l" . meow-left)
   '("L" . meow-left-expand)
   '("r" . meow-right)
   '("R" . meow-right-expand)
   '("m" . execute-extended-command)
   '("o" . meow-block)
   '("O" . meow-to-block)
   '("p" . meow-yank)
   '("q" . meow-quit)
   '("Q" . meow-goto-line)
   '("s" . meow-kill)
   '("t" . meow-till)
   '("u" . meow-undo)
   '("U" . meow-undo-in-selection)
   '("v" . meow-visit)
   '("w" . meow-mark-word)
   '("W" . meow-mark-symbol)
   '("x" . meow-line)
   '("X" . meow-goto-line)
   '("y" . meow-save)
   '("Y" . meow-sync-grab)
   '("z" . meow-pop-selection)
   '("ß" . comment-or-uncomment-region)
   '("'" . repeat)
   '("<escape>" . ignore)))

;; Defer activation: even if `meow' is loaded later, bindings install once
;; it appears, so we don't depend on `init.el' load order.
(with-eval-after-load 'meow
  (meow-setup)
  (meow-global-mode 1))
(require 'meow)

;; VALSI's Browse state uses its semantic movement but the same directions
;; and leader as every other application.  `?' still opens its native menu.
(with-eval-after-load 'valsi
  (define-key valsi-browse-mode-map (kbd "SPC") #'meow-keypad)
  (define-key valsi-browse-mode-map (kbd "j") #'valsi-previous)
  (define-key valsi-browse-mode-map (kbd "k") #'valsi-next)
  (define-key valsi-browse-mode-map (kbd "l") #'meow-left)
  (define-key valsi-browse-mode-map (kbd "r") #'meow-right))

;; The agents panel outranks Meow and puts stopping an agent on k and the
;; preview on SPC.  Keep the shared directions and leader there as well.
(with-eval-after-load 'valsi-agents
  (define-key valsi-agents-mode-map (kbd "SPC") #'meow-keypad)
  (define-key valsi-agents-mode-map (kbd "j") #'valsi-agents-previous)
  (define-key valsi-agents-mode-map (kbd "k") #'valsi-agents-next)
  (define-key valsi-agents-mode-map (kbd "K") #'valsi-agents-stop)
  (define-key valsi-agents-mode-map (kbd "i") #'valsi-agents-preview))

;; notmuch views run in MOTION, whose l/r (left/right) mean nothing in a mail
;; list but hide notmuch's r (reply to sender) and l (filter results).  Hand
;; those back, and put notmuch's j (jump to saved search) and k (tag menu)
;; on J and K because j/k stay the shared up/down.  SPC remains the leader,
;; q/RET the shared ones.
(define-minor-mode sls-notmuch-keys-mode
  "Give notmuch's own r, l and J precedence over Meow MOTION.")

(defun sls-native-key-pass-through ()
  "Run the application's own command for this key, bypassing Meow MOTION."
  (interactive)
  (let* ((keys (this-command-keys-vector))
         (native (let ((sls-notmuch-keys-mode nil))
                   (sls-ui-native-command keys))))
    (call-interactively
     (if (and (commandp native) (not (eq native #'sls-native-key-pass-through)))
         native
       (let ((sls-notmuch-keys-mode nil)) (key-binding keys t))))))

(defvar-keymap sls-notmuch-keys-map
  :doc "Keys that take precedence over Meow MOTION in notmuch views."
  "r" #'sls-native-key-pass-through   ; reply to sender (R: reply to all)
  "l" #'sls-native-key-pass-through   ; filter / limit the current results
  "J" #'notmuch-jump-search           ; J i inbox, J u unread, ...
  "K" #'notmuch-tag-jump)             ; K t todo, K a archive, ...; C-u K reverses

;; Meow's state maps sit in `emulation-mode-map-alists'; an ordered entry
;; sorts ahead of them.  Keypad (SPC) uses `overriding-local-map' and wins.
(defvar sls-notmuch-keys-alist `((sls-notmuch-keys-mode . ,sls-notmuch-keys-map)))
(add-to-ordered-list 'emulation-mode-map-alists 'sls-notmuch-keys-alist 0)
(dolist (hook '(notmuch-hello-mode-hook notmuch-search-mode-hook
                notmuch-show-mode-hook notmuch-tree-mode-hook))
  (add-hook hook #'sls-notmuch-keys-mode))

;; Enter activates the same action with or without Meow.  Keep these keys
;; here, including table rows whose text has no button/keymap property.
(dolist (entry '((sls-recentf-mode-map . sls-recentf-open-file)
                 (sls-imenu-mode-map . sls-imenu-open-item)))
  (when (boundp (car entry))
    (define-key (symbol-value (car entry)) (kbd "RET") (cdr entry))))

(with-eval-after-load 'helpful
  (define-key helpful-mode-map [remap revert-buffer] #'helpful-update))

(define-key minibuffer-local-map (kbd "M-A") #'marginalia-cycle)

;; `which-key' is part of Emacs 30+; it documents the existing leader maps.
(defun sls-which-key-margins ()
  "Indent the key list, which otherwise starts at the window edge."
  (setq left-margin-width 1
        right-margin-width 1))

(defun sls-which-key-pad (&rest _)
  "Add half a line above and below the key list before its window is fitted.
Fitting ignores trailing whitespace, hence the zero-width space."
  (with-current-buffer which-key--buffer
    (goto-char (point-max))
    (insert "\n" (propertize "\u200b" 'face '(:height 0.5)))
    (goto-char (point-min))
    (insert (propertize "\n" 'face '(:height 0.5)))
    (goto-char (point-min))))

(when (require 'which-key nil t)
  (setq which-key-add-column-padding 3
        which-key-side-window-max-height 0.4
        ;; The default is decided at startup, when the daemon has no display,
        ;; and then guesses the height from the number of lines.
        which-key-allow-imprecise-window-fit nil)
  (add-hook 'which-key-init-buffer-hook #'sls-which-key-margins)
  (advice-add 'which-key--show-popup :before #'sls-which-key-pad)
  (which-key-mode 1))

;; ── python: REPL & pytest ───────────────────────────────────────────────────
(with-eval-after-load 'python
  (dolist (map (list python-mode-map
                     (and (boundp 'python-ts-mode-map) python-ts-mode-map)))
    (when (keymapp map)
      (define-key map (kbd "C-c C-p") #'sls-python-repl)
      (define-key map (kbd "C-c t t") #'sls-pytest-project)
      (define-key map (kbd "C-c t f") #'sls-pytest-file)
      (define-key map (kbd "C-c t l") #'sls-pytest-last-failed))))

;; ── gptel: chat / rewrite ───────────────────────────────────────────────────
;; Chat is SPC o a, the menu SPC A (meow leader); `C-c a' / `C-c A' are
;; intentionally not bound here to avoid duplicating those.
(global-set-key (kbd "C-c RET") #'gptel-send)
(global-set-key (kbd "C-c C-a") #'gptel-add)
(global-set-key (kbd "C-c C-r") #'gptel-rewrite)

;; ── helpful: better describe-* commands ──────────────────────────────────────
(global-set-key [remap describe-command] #'helpful-command)
(global-set-key [remap describe-function] #'helpful-callable)
(global-set-key [remap describe-key] #'helpful-key)
(global-set-key [remap describe-symbol] #'helpful-symbol)
(global-set-key [remap describe-variable] #'helpful-variable)
(global-set-key (kbd "C-h F") #'helpful-function)

;; ── window-conf: winner-mode (undo/redo window layouts) ─────────────────────
(global-set-key (kbd "C-c <left>")  #'winner-undo)
(global-set-key (kbd "C-c <right>") #'winner-redo)

(provide 'keybindings-conf)
;;; keybindings-conf.el ends here
