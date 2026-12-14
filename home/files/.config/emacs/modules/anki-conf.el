;;; anki-conf.el --- Review and edit Anki cards in Emacs -*- lexical-binding: t -*-
;;; Commentary:
;; Use the local Anki collection from Emacs, without the desktop app:
;; `sls-anki' lists the decks, RET reviews one, `a' adds a note, `f' searches
;; notes for editing, `s' syncs with AnkiWeb.
;;
;; Emacs talks to anki/anki-bridge.py, which runs on the Python bundled with
;; Guix's anki-bin and uses Anki's own library.  Scheduling, undo and sync are
;; therefore Anki's, and the phone stays in step through AnkiWeb.  The desktop
;; app must be closed while a session is open; the bridge releases the
;; collection after ten idle minutes and when the deck list is quit.
;;
;; Keys live in keybindings-conf.el (SPC o k); the maps below are the
;; application's own, used underneath Meow motion.
;;; Code:
(require 'cl-lib)
(require 'subr-x)
(require 'shr)
(require 'dom)
(require 'color)

(defvar sls-config-directory)
(defvar sls-ui-title)
(defvar sls-ui-actions)
(defvar sls-ui-refresh-function)
(defvar sls-native-header-line)

(defgroup sls-anki nil "Anki in Emacs." :group 'applications)

(defcustom sls-anki-auto-sync t
  "Sync with AnkiWeb at the natural stops, in the background.
That is when the deck list is opened, when a review is left and when the
deck list is quit.  Single answers are not synced one by one.  The bridge
also syncs before it releases the collection after ten idle minutes."
  :type 'boolean)

(defcustom sls-anki-text-width 84
  "Maximum width of card text in columns."
  :type 'integer)

(defcustom sls-anki-center-cards t
  "Centre cards in the window, as the Anki app does."
  :type 'boolean)

(defcustom sls-anki-math 'mixed
  "How formulas are shown.
Emacs has no formula layout, so a formula is either text or an image.
`mixed': formulas inside a sentence are text (Unicode, raised and lowered
scripts), display formulas are typeset as images, prepared ahead of time.
`text': every formula is one line of text; fractions read a/b.
`image': every formula is typeset as an image.
A formula that cannot be written in one line is always an image."
  :type '(choice (const mixed) (const text) (const image)))

(defcustom sls-anki-math-scale 1.4
  "Size of typeset formulas relative to the default font.
Above 1 because the formula font has a smaller x-height than a UI sans."
  :type 'number)

(defvar sls-anki-bridge-script
  (expand-file-name "anki/anki-bridge.py"
                    (if (boundp 'sls-config-directory) sls-config-directory user-emacs-directory))
  "The bridge between Emacs and the Anki collection.")

(defvar sls-anki-bridge-environment nil
  "Extra environment for the bridge, e.g. ANKI_COLLECTION for tests.")

(defmacro sls-anki--define-keymap (name parent doc &rest bindings)
  "Define keymap NAME with PARENT, DOC and BINDINGS, also when reloading.
A plain `defvar-keymap' keeps the old keys when the configuration is
reloaded in a running session; this replaces the contents in place."
  (declare (indent 2) (doc-string 3))
  `(progn
     (defvar ,name (make-sparse-keymap) ,doc)
     (setcdr ,name (cdr (define-keymap :parent ,parent ,@bindings)))))

;; ── Bridge process ───────────────────────────────────────────────────────────
(defvar sls-anki--process nil)
(defvar sls-anki--reply nil
  "Reply line of the request Emacs is waiting for.")
(defvar sls-anki--pending nil
  "Function awaiting the reply of a background request, or nil.
The bridge answers one request at a time, so at most one is pending; any
further request first waits for it.")

(defvar sls-anki--syncing nil "Non-nil while a background sync is running.")
(defvar sls-anki--sync-waiters nil "Functions to call when that sync is over.")

(defun sls-anki--bundle ()
  "Directory of the Anki bundle that carries Python and the anki library."
  (let ((exe (executable-find "anki")))
    (unless exe (user-error "Anki is not installed (no `anki' in PATH)"))
    (let ((dir (file-name-directory (file-truename exe))))
      (unless (file-executable-p (expand-file-name "python/bin/python3" dir))
        (user-error "No bundled Python next to %s" exe))
      dir)))

(defun sls-anki--filter (process output)
  (when (buffer-live-p (process-buffer process))
    (let (line)
      (with-current-buffer (process-buffer process)
        (goto-char (point-max))
        (insert output)
        (goto-char (point-min))
        (when (search-forward "\n" nil t)
          (setq line (buffer-substring-no-properties (point-min) (1- (point))))
          (delete-region (point-min) (point))))
      (when line
        (if sls-anki--pending
            (let ((callback sls-anki--pending))
              (setq sls-anki--pending nil)
              (funcall callback line))
          (setq sls-anki--reply line))))))

(defun sls-anki--sentinel (process _event)
  (unless (process-live-p process)
    (setq sls-anki--pending nil
          sls-anki--syncing nil
          sls-anki--sync-waiters nil)))

(defun sls-anki--start ()
  (unless (process-live-p sls-anki--process)
    (let* ((bundle (sls-anki--bundle))
           (process-environment
            (append (list (concat "PYTHONPATH=" (expand-file-name "app_packages" bundle))
                          "PYTHONUNBUFFERED=1"
                          ;; No __pycache__ next to the scripts (repo, store).
                          "PYTHONDONTWRITEBYTECODE=1")
                    sls-anki-bridge-environment
                    process-environment)))
      (setq sls-anki--pending nil
            sls-anki--process
            (make-process
             :name "anki-bridge"
             :buffer (generate-new-buffer " *anki-bridge*")
             :stderr (get-buffer-create " *anki-bridge-errors*")
             :command (list (expand-file-name "python/bin/python3" bundle)
                            sls-anki-bridge-script)
             :connection-type 'pipe
             :coding 'utf-8-unix
             :noquery t
             :filter #'sls-anki--filter
             :sentinel #'sls-anki--sentinel))))
  sls-anki--process)

(defun sls-anki--parse (line)
  (json-parse-string line :object-type 'alist :array-type 'list
                     :null-object nil :false-object nil))

(defun sls-anki--send (process command arguments)
  (process-send-string
   process (concat (json-serialize (append (list :cmd command) arguments)) "\n")))

(defun sls-anki--await-pending ()
  "Wait until a background request, typically a sync, has been answered."
  (when (and sls-anki--pending (process-live-p sls-anki--process))
    (message "Anki: finishing the sync…")
    (with-timeout (300 (error "Anki bridge did not finish the background request"))
      (while (and sls-anki--pending (process-live-p sls-anki--process))
        (accept-process-output sls-anki--process 0.1)))))

(defun sls-anki--request (command &rest arguments)
  "Send COMMAND with ARGUMENTS (a plist) to the bridge and return its reply."
  (let ((process (sls-anki--start))
        (timeout (if (equal command "sync") 300 60)))
    (sls-anki--await-pending)
    (setq sls-anki--reply nil)
    (sls-anki--send process command arguments)
    (with-timeout (timeout (error "Anki bridge did not answer"))
      (while (and (null sls-anki--reply) (process-live-p process))
        (accept-process-output process 0.1)))
    (unless sls-anki--reply
      (error "Anki bridge exited: %s"
             (with-current-buffer " *anki-bridge-errors*"
               (string-trim (buffer-string)))))
    (let ((reply (sls-anki--parse sls-anki--reply)))
      (unless (alist-get 'ok reply)
        (user-error "Anki: %s" (alist-get 'error reply)))
      reply)))

(defun sls-anki--request-background (command callback &rest arguments)
  "Send COMMAND with ARGUMENTS and return at once.
CALLBACK is called with the reply (an alist) from the event loop, not from
the process filter, so it may talk to the bridge itself."
  (let ((process (sls-anki--start)))
    (sls-anki--await-pending)
    (setq sls-anki--pending
          (lambda (line)
            (run-at-time 0 nil callback (sls-anki--parse line))))
    (sls-anki--send process command arguments)))

(defun sls-anki--stop ()
  (when (process-live-p sls-anki--process)
    (ignore-errors (sls-anki--request "close"))
    (let ((buffer (process-buffer sls-anki--process)))
      (delete-process sls-anki--process)
      (when (buffer-live-p buffer) (kill-buffer buffer))))
  (setq sls-anki--process nil
        sls-anki--pending nil
        sls-anki--syncing nil
        sls-anki--sync-waiters nil))

(defun sls-anki--shutdown ()
  "Let a running sync finish and release the collection before Emacs exits."
  (when (process-live-p sls-anki--process)
    (ignore-errors (sls-anki--stop))))
(add-hook 'kill-emacs-hook #'sls-anki--shutdown)

(defun sls-anki--sync-background (&optional without-media then)
  "Sync with AnkiWeb without blocking Emacs.
WITHOUT-MEDIA skips images and audio, which answers never change.  THEN is
called once the sync is over, whether it worked or not.  While a sync is
running, a further call only adds its THEN to it instead of queueing a
second sync.  The deck list, if open, is redrawn with the new counts."
  (if sls-anki--syncing
      (when then (push then sls-anki--sync-waiters))
    (setq sls-anki--syncing t
          sls-anki--sync-waiters (and then (list then)))
    (message "Anki: syncing in the background…")
    (sls-anki--request-background
     "sync"
     (lambda (reply)
       (let ((waiters (nreverse sls-anki--sync-waiters)))
         (setq sls-anki--syncing nil
               sls-anki--sync-waiters nil)
         (message "Anki: %s"
                  (if (alist-get 'ok reply)
                      (alist-get 'message reply)
                    (format "not synced (%s)" (alist-get 'error reply))))
         (when-let* ((buffer (get-buffer "*Anki*"))
                     ((process-live-p sls-anki--process))
                     ((alist-get 'ok reply)))
           (with-current-buffer buffer
             (ignore-errors (sls-anki-decks-refresh))))
         (mapc #'funcall waiters)))
     :media (if without-media :false t))))

(defun sls-anki-sync ()
  "Sync the collection and its media with AnkiWeb, in the background."
  (interactive)
  (sls-anki--sync-background))

;; ── Rendering ────────────────────────────────────────────────────────────────
(defun sls-anki--foreground ()
  "Text colour as #rrggbb, so formulas match the theme."
  (let ((rgb (ignore-errors (color-name-to-rgb (face-foreground 'default nil t)))))
    (if rgb (apply #'color-rgb-to-hex (append rgb '(2))) "#000000")))

(defun sls-anki--font-size ()
  "Formula size in pt such that the SVG, drawn 1:1, matches the text."
  (let ((pixels (or (ignore-errors (aref (font-info (face-font 'default)) 2)) 16)))
    (* sls-anki-math-scale pixels 0.75)))

(defun sls-anki--tag-img (dom)
  "Insert local images directly; formulas sit on the text line."
  (let ((src (dom-attr dom 'src)))
    (if (and src (string-prefix-p "file://" src))
        (let ((file (substring src 7)))
          (if (not (file-readable-p file))
              (insert (format "[image missing: %s]" (file-name-nondirectory file)))
            (insert-image
             (if (equal (dom-attr dom 'class) "math")
                 (create-image file 'svg nil :scale 1.0
                               :ascent (if-let* ((ascent (dom-attr dom 'data-ascent)))
                                           (string-to-number ascent)
                                         'center))
               (create-image file nil nil
                             :max-width (max 200 (- (window-body-width nil t) 40))))
             (or (dom-attr dom 'alt) "image"))))
      (shr-tag-img dom))))

(defun sls-anki--toggle-details (button)
  "Show or hide the folded content behind BUTTON."
  (let ((inhibit-read-only t)
        (overlay (button-get button 'sls-anki-shown)))
    (save-excursion
      (if overlay
          (progn (delete-region (overlay-start overlay) (overlay-end overlay))
                 (delete-overlay overlay)
                 (button-put button 'sls-anki-shown nil))
        (goto-char (button-end button))
        (let ((start (point)))
          (insert "\n")
          (sls-anki--insert-dom (button-get button 'sls-anki-dom))
          (let ((new (make-overlay start (point))))
            (button-put button 'sls-anki-shown new)))))
    (sls-anki-center)))

(defun sls-anki--tag-details (dom)
  "Fold <details>: a button that reveals the content on RET."
  (let* ((summary (car (dom-by-tag dom 'summary)))
         (label (string-trim (if summary (dom-inner-text summary) "Details")))
         (body (cons 'div (cons nil (remq summary (dom-children dom))))))
    (shr-ensure-newline)
    (insert-text-button (concat "▸ " label)
                        'action #'sls-anki--toggle-details
                        'follow-link t
                        'sls-anki-dom body
                        'help-echo "RET: show or hide")
    (insert "\n")))

(defun sls-anki--classes (dom)
  (split-string (or (dom-attr dom 'class) "")))

(defvar-local sls-anki--blocks nil
  "Marker pairs of `formal' blocks: left-aligned text centred as a whole.")
(defvar-local sls-anki--singles nil
  "Marker pairs of display formulas inside blocks, centred on their own.")

(defun sls-anki--tag-div (dom)
  "Render <div>; remember a `formal' block for `sls-anki-center'."
  (let ((start (copy-marker (point))))
    (shr-tag-div dom)
    (when (member "formal" (sls-anki--classes dom))
      (push (cons start (copy-marker (point))) sls-anki--blocks))))

(defun sls-anki--tag-p (dom)
  "Render <p>; remember a display formula for `sls-anki-center'."
  (let ((start (copy-marker (point))))
    (shr-tag-p dom)
    (when (member "math" (sls-anki--classes dom))
      (push (cons start (copy-marker (point))) sls-anki--singles))))

(defun sls-anki--tag-span (dom)
  "Render <span>; a formula written as text (class `tm') stays on one line.
The bridge sends its spaces as the private characters U+E000 (space) and
U+E001 (thin space), because shr turns no-break spaces into plain ones and
would break the line there.  Here they become word joiners shown as spaces."
  (let ((start (point)))
    (shr-tag-span dom)
    (when (member "tm" (sls-anki--classes dom))
      (let ((end (copy-marker (point))))
        (save-excursion
          (goto-char start)
          (while (re-search-forward "[\ue000\ue001]" end t)
            (let ((thin (eq (char-before) #xe001))
                  (properties (text-properties-at (1- (point)))))
              (replace-match
               (apply #'propertize "\u2060"
                      (append (list 'display (if thin '(space :width 0.3) " "))
                              properties))
               t t))))
        (set-marker end nil)))))

(defun sls-anki--within (position ranges)
  "Return the range of RANGES that contains POSITION."
  (cl-find-if (lambda (range) (and (>= position (car range)) (< position (cdr range))))
              ranges))

(defun sls-anki--insert-dom (dom)
  (let ((shr-width (min sls-anki-text-width (max 30 (- (window-width) 4))))
        (shr-external-rendering-functions
         '((img . sls-anki--tag-img) (details . sls-anki--tag-details)
           (div . sls-anki--tag-div) (p . sls-anki--tag-p)
           (span . sls-anki--tag-span))))
    (shr-insert-document dom)))

(defun sls-anki--center-line (pixels)
  "Centre the current line, taking its content to be PIXELS wide.
The prefix is aligned relative to the centre of the window, so the line
stays centred when the window changes size."
  (let ((prefix (propertize " " 'display
                            `(space :align-to (- center (,(/ pixels 2)))))))
    (add-text-properties (line-beginning-position)
                         (min (point-max) (1+ (line-end-position)))
                         (list 'line-prefix prefix 'wrap-prefix prefix))))

(defun sls-anki-center (&optional window)
  "Centre the card as Anki does, measuring in WINDOW.
Each line is centred on its own; a `formal' block (a definition) keeps its
left edge and is centred as a whole, with its display formulas centred."
  (let ((window (or window (get-buffer-window (current-buffer)))))
    (when (and sls-anki-center-cards (window-live-p window))
      (let ((line-width (lambda ()
                          (car (window-text-pixel-size
                                window (line-beginning-position) (line-end-position))))))
        (with-silent-modifications
          (remove-text-properties (point-min) (point-max) '(line-prefix nil wrap-prefix nil))
          (save-excursion
            (goto-char (point-min))
            (while (not (eobp))
              (let ((block (sls-anki--within (point) sls-anki--blocks)))
                (if (not block)
                    (progn
                      (unless (eolp) (sls-anki--center-line (funcall line-width)))
                      (forward-line 1))
                  (let ((start (point))
                        (end (marker-position (cdr block)))
                        (widest 0))
                    (while (< (point) end)
                      (unless (or (eolp) (sls-anki--within (point) sls-anki--singles))
                        (setq widest (max widest (funcall line-width))))
                      (forward-line 1))
                    (goto-char start)
                    (while (< (point) end)
                      (unless (eolp)
                        (sls-anki--center-line
                         (if (sls-anki--within (point) sls-anki--singles)
                             (funcall line-width)
                           widest)))
                      (forward-line 1))))))))))))

(defun sls-anki--insert-html (html)
  (sls-anki--insert-dom
   (with-temp-buffer
     (insert html)
     (libxml-parse-html-region (point-min) (point-max)))))

;; ── Deck list ────────────────────────────────────────────────────────────────
(sls-anki--define-keymap sls-anki-decks-mode-map special-mode-map
  "Keys of the Anki deck list."
  "RET" #'sls-anki-review
  "a" #'sls-anki-add
  "f" #'sls-anki-search
  "/" #'sls-anki-search
  "s" #'sls-anki-sync
  "g" #'sls-anki-decks-refresh
  "n" #'next-line
  "p" #'previous-line
  "q" #'sls-anki-quit)

(defun sls-anki--ui-setup (title refresh actions)
  (setq-local sls-ui-title title
              sls-ui-refresh-function refresh
              sls-ui-actions actions))

(define-derived-mode sls-anki-decks-mode special-mode "Anki"
  "Deck list of the local Anki collection."
  (setq truncate-lines t)
  (sls-anki--ui-setup "Anki" #'sls-anki-decks-refresh
                      '(("Review deck" . sls-anki-review)
                        ("Add note" . sls-anki-add)
                        ("Search notes" . sls-anki-search)
                        ("Sync" . sls-anki-sync))))

(defun sls-anki--count (number face)
  (propertize (format "%5d" number) 'face (if (> number 0) face 'shadow)))

(defun sls-anki--decks-insert (decks)
  "Draw DECKS, the bridge's deck tree, in the current buffer."
  (let ((inhibit-read-only t)
        (line (line-number-at-pos)))
    (erase-buffer)
    (insert (propertize "  New Learn   Due  Deck\n" 'face 'bold))
    (dolist (deck decks)
      (let-alist deck
        (let ((start (point))
              (due (+ .new .learn .review)))
          (insert (sls-anki--count .new 'font-lock-keyword-face)
                  (sls-anki--count .learn 'font-lock-warning-face)
                  (sls-anki--count .review 'font-lock-string-face)
                  "  "
                  (make-string (* 2 (1- .level)) ?\s)
                  (propertize (car (last (split-string .name "::")))
                              'face (if (> due 0) 'default 'shadow))
                  "\n")
          (put-text-property start (point) 'sls-anki-deck .id)
          (put-text-property start (point) 'sls-anki-deck-name .name))))
    (goto-char (point-min))
    (forward-line (max 1 (1- line)))))

(defun sls-anki-decks-refresh ()
  "Redraw the deck list with current counts."
  (interactive)
  (sls-anki--decks-insert (alist-get 'decks (sls-anki--request "decks"))))

(defun sls-anki-quit ()
  "Close the Anki buffers; sync and release the collection in the background."
  (interactive)
  (dolist (name '("*Anki review*" "*Anki notes*"))
    (when (get-buffer name) (kill-buffer name)))
  (quit-window t)
  (if sls-anki-auto-sync
      ;; Release the collection once the sync is over, unless Anki was
      ;; opened again in the meantime.
      (sls-anki--sync-background
       nil (lambda () (unless (get-buffer "*Anki*") (sls-anki--stop))))
    (sls-anki--stop)))

;;;###autoload
(defun sls-anki ()
  "Open the Anki deck list."
  (interactive)
  (let ((fresh (not (process-live-p sls-anki--process))))
    (pop-to-buffer-same-window (get-buffer-create "*Anki*"))
    (unless (derived-mode-p 'sls-anki-decks-mode) (sls-anki-decks-mode))
    (if (not fresh)
        (sls-anki-decks-refresh)
      ;; Starting the bridge and opening the collection takes a moment.  Do
      ;; it in the background: the list appears when the collection is
      ;; open, then the sync redraws it with the counts from AnkiWeb.
      (let ((inhibit-read-only t))
        (erase-buffer)
        (insert (propertize "Opening the collection…\n" 'face 'shadow)))
      (sls-anki--request-background
       "decks"
       (lambda (reply)
         (if (not (alist-get 'ok reply))
             (message "Anki: %s" (alist-get 'error reply))
           (when-let* ((buffer (get-buffer "*Anki*")))
             (with-current-buffer buffer
               (sls-anki--decks-insert (alist-get 'decks reply))))
           (when sls-anki-auto-sync (sls-anki--sync-background))))))))

;; ── Review ───────────────────────────────────────────────────────────────────
(defvar-local sls-anki--card nil "Reply of the bridge for the card on screen.")
(defvar-local sls-anki--answer-shown nil)
(defvar-local sls-anki--deck nil)

;; Ratings sit on the home row of Neo/Bone, where digits need a layer, and
;; carry Anki's German button names: Nochmal, Schwer, Gut, Einfach.  The
;; digits stay bound as Anki's own keys.  j k l r q belong to Meow motion.
(sls-anki--define-keymap sls-anki-review-mode-map special-mode-map
  "Keys while reviewing."
  "RET" #'sls-anki-review-advance
  "n" #'sls-anki-review-again
  "s" #'sls-anki-review-hard
  "g" #'sls-anki-review-good
  "e" #'sls-anki-review-easy
  "1" #'sls-anki-review-again
  "2" #'sls-anki-review-hard
  "3" #'sls-anki-review-good
  "4" #'sls-anki-review-easy
  "TAB" #'forward-button
  "<backtab>" #'backward-button
  "c" #'sls-anki-review-edit
  "u" #'sls-anki-review-undo
  "b" #'sls-anki-review-bury
  "x" #'sls-anki-review-suspend
  "-" #'sls-anki-review-bury
  "@" #'sls-anki-review-suspend
  "a" #'sls-anki-review-flag-red
  "o" #'sls-anki-review-flag-orange
  "w" #'sls-anki-review-flag-clear
  "q" #'sls-anki-review-quit)

(define-derived-mode sls-anki-review-mode special-mode "Anki-Review"
  "Review cards of one Anki deck."
  ;; Lines with a formula are taller than plain ones; some leading evens it out.
  (setq-local line-spacing 0.2)
  (sls-anki--ui-setup "Anki review" #'sls-anki-review-next
                      '(("Edit note" . sls-anki-review-edit)
                        ("Undo" . sls-anki-review-undo)
                        ("Bury card" . sls-anki-review-bury)
                        ("Suspend card" . sls-anki-review-suspend))))

(defun sls-anki--header (counts queue)
  "Deck name and Anki's three counters: new, learning, due.
The counter of the queue the current card comes from is bold."
  (let-alist counts
    (let ((counter (lambda (number index face)
                     (propertize (number-to-string number)
                                 'face (if (eql queue index) (list face 'bold) face))))
          (deck (car (last (split-string (or (alist-get 'deck sls-anki--card) "") "::")))))
      (concat (propertize (string-replace "%" "%%" deck) 'face 'mode-line-buffer-id)
              "   "
              (funcall counter .new 0 'font-lock-keyword-face)
              " + "
              (funcall counter .learn 1 'font-lock-warning-face)
              " + "
              (funcall counter .review 2 'font-lock-string-face)))))

(defun sls-anki--set-header (text)
  "Show TEXT in the header; inside the shared header when that is in use."
  (if (boundp 'sls-native-header-line)
      (setq-local sls-native-header-line text)
    (setq header-line-format text))
  (force-mode-line-update))

(defun sls-anki--clean (label)
  (replace-regexp-in-string "[⁦-⁩]" "" label))

(defun sls-anki--draw ()
  (let ((inhibit-read-only t)
        (card sls-anki--card))
    (erase-buffer)
    (setq sls-anki--blocks nil sls-anki--singles nil)
    (sls-anki--set-header
     (sls-anki--header (alist-get 'counts card) (alist-get 'queue card)))
    (if (alist-get 'done card)
        (insert "\nNothing left to review in this deck for now.\n\nq: back to the decks")
      (insert "\n")
      (sls-anki--insert-html
       (alist-get (if sls-anki--answer-shown 'answer 'question) card))
      (goto-char (point-max))
      (insert "\n\n")
      (insert
       (propertize
        (if sls-anki--answer-shown
            (cl-loop for name in '("Nochmal" "Schwer" "Gut" "Einfach")
                     for label in (alist-get 'buttons card)
                     concat (format "%s %s %s    " (downcase (substring name 0 1)) name
                                    (sls-anki--clean label)))
          "RET: Antwort zeigen")
        'face 'shadow)))
    (sls-anki-center)
    (goto-char (point-min))))

(defun sls-anki-review-next ()
  "Fetch and show the next card of the deck."
  (interactive)
  (setq sls-anki--card
        (sls-anki--request "next" :deck sls-anki--deck
                           :color (sls-anki--foreground)
                           :size (sls-anki--font-size)
                           :math (symbol-name sls-anki-math))
        sls-anki--answer-shown nil)
  (sls-anki--draw))

(defun sls-anki-review ()
  "Review the deck at point."
  (interactive)
  (let ((deck (get-text-property (point) 'sls-anki-deck)))
    (unless deck (user-error "No deck on this line"))
    (pop-to-buffer-same-window (get-buffer-create "*Anki review*"))
    (unless (derived-mode-p 'sls-anki-review-mode) (sls-anki-review-mode))
    (setq sls-anki--deck deck)
    (sls-anki-review-next)))

(defun sls-anki--answer (ease)
  (unless (alist-get 'card sls-anki--card) (user-error "No card to answer"))
  (unless sls-anki--answer-shown (user-error "Show the answer first (RET)"))
  (sls-anki--request "answer" :card (alist-get 'card sls-anki--card) :ease ease)
  (sls-anki-review-next))

(defun sls-anki-review-advance ()
  "Show the answer; with the answer on screen, rate the card Good."
  (interactive)
  (cond ((alist-get 'done sls-anki--card) (sls-anki-review-quit))
        (sls-anki--answer-shown (sls-anki--answer 3))
        (t (setq sls-anki--answer-shown t) (sls-anki--draw))))

(defun sls-anki-review-again () "Rate Again." (interactive) (sls-anki--answer 1))
(defun sls-anki-review-hard () "Rate Hard." (interactive) (sls-anki--answer 2))
(defun sls-anki-review-good () "Rate Good." (interactive) (sls-anki--answer 3))
(defun sls-anki-review-easy () "Rate Easy." (interactive) (sls-anki--answer 4))

(defun sls-anki-review-undo ()
  "Undo the last answer or edit, as Anki does."
  (interactive)
  (message "Anki: undid %s" (alist-get 'undone (sls-anki--request "undo")))
  (sls-anki-review-next))

(defun sls-anki--card-action (action)
  (unless (alist-get 'card sls-anki--card) (user-error "No card"))
  (sls-anki--request "card_action" :card (alist-get 'card sls-anki--card) :action action)
  (sls-anki-review-next))

(defun sls-anki-review-bury ()
  "Bury the card until tomorrow."
  (interactive)
  (sls-anki--card-action "bury"))

(defun sls-anki-review-suspend ()
  "Suspend the card."
  (interactive)
  (sls-anki--card-action "suspend"))

(defun sls-anki--flag (flag label)
  "Set FLAG on the card on screen without leaving it.
The Zettelkasten reads the flags as verdicts about a question."
  (unless (alist-get 'card sls-anki--card) (user-error "No card"))
  (sls-anki--request "flag" :card (alist-get 'card sls-anki--card) :flag flag)
  (message "Anki: %s" label))

(defun sls-anki-review-flag-red ()
  "Flag the card red: the question should be dropped."
  (interactive)
  (sls-anki--flag 1 "rote Flagge, aussortieren"))

(defun sls-anki-review-flag-orange ()
  "Flag the card orange: the question should be reworded."
  (interactive)
  (sls-anki--flag 2 "orange Flagge, umformulieren"))

(defun sls-anki-review-flag-clear ()
  "Remove the flag of the card."
  (interactive)
  (sls-anki--flag 0 "Flagge entfernt"))

(defun sls-anki-review-edit ()
  "Edit the note of the card on screen."
  (interactive)
  (unless (alist-get 'card sls-anki--card) (user-error "No card"))
  (sls-anki-edit-note (alist-get 'note sls-anki--card)))

(defun sls-anki-review-quit ()
  "Sync the answers given and return to the deck list."
  (interactive)
  (quit-window t)
  (sls-anki)
  (when sls-anki-auto-sync (sls-anki--sync-background t)))

;; ── Editing and adding notes ─────────────────────────────────────────────────
;; A note is edited as plain text: one "== Field ==" section per field, then
;; "== Tags ==".  Field content is Anki's HTML.  A line break in the buffer
;; is a <br> in the field, unless the field already contains literal newlines
;; (generated HTML); such a field is marked "(HTML)" and saved verbatim.
(defvar-local sls-anki--note nil "Id of the note being edited, nil for a new note.")
(defvar-local sls-anki--note-model nil)
(defvar-local sls-anki--note-deck nil)

(sls-anki--define-keymap sls-anki-note-mode-map text-mode-map
  "Keys of the note editor."
  "C-c C-c" #'sls-anki-note-save
  "C-c C-k" #'sls-anki-note-abort)

(define-derived-mode sls-anki-note-mode text-mode "Anki-Note"
  "Edit the fields of an Anki note."
  (setq-local header-line-format
              " C-c C-c save   C-c C-k discard   line break = <br>")
  (visual-line-mode 1))

(defun sls-anki--field-to-buffer (value)
  "Return (TEXT . RAW) for field VALUE."
  (if (string-search "\n" value)
      (cons value t)
    (cons (replace-regexp-in-string "<br ?/?>" "\n" value) nil)))

(defun sls-anki--buffer-to-field (text raw)
  (let ((text (string-trim text "\n+" "\n+")))
    (if raw text (string-replace "\n" "<br>" text))))

(defun sls-anki--note-insert (fields tags)
  (erase-buffer)
  (dolist (field fields)
    (pcase-let ((`(,text . ,raw) (sls-anki--field-to-buffer (cadr field))))
      (insert (format "== %s%s ==\n" (car field) (if raw " (HTML)" "")) text "\n\n")))
  (insert "== Tags ==\n" (string-join tags " ") "\n")
  (goto-char (point-min))
  (forward-line 1)
  (set-buffer-modified-p nil))

(defun sls-anki--note-parse ()
  "Return (FIELDS . TAGS) from the editor buffer."
  (let (sections)
    (save-excursion
      (goto-char (point-min))
      (while (re-search-forward "^== \\(.+?\\)\\( (HTML)\\)? ==$" nil t)
        (let ((name (match-string-no-properties 1))
              (raw (and (match-string 2) t))
              (start (min (point-max) (1+ (point))))
              (end (save-excursion
                     (if (re-search-forward "^== .+ ==$" nil t)
                         (match-beginning 0)
                       (point-max)))))
          (push (list name (buffer-substring-no-properties start end) raw) sections))))
    (setq sections (nreverse sections))
    (let ((tags (assoc "Tags" sections)))
      (cons (mapcar (lambda (s) (list (car s) (sls-anki--buffer-to-field (cadr s) (caddr s))))
                    (remq tags sections))
            (split-string (or (cadr tags) "") "[ \n]+" t)))))

(defun sls-anki-edit-note (note)
  "Open NOTE (an id) in the note editor."
  (let ((reply (sls-anki--request "note" :note note)))
    (pop-to-buffer (get-buffer-create "*Anki note*"))
    (sls-anki-note-mode)
    (setq sls-anki--note note
          sls-anki--note-model (alist-get 'model reply)
          sls-anki--note-deck (alist-get 'deck reply)
          mode-name (format "Anki-Note[%s]" (alist-get 'model reply)))
    (sls-anki--note-insert (alist-get 'fields reply) (alist-get 'tags reply))))

(defun sls-anki-add (&optional deck)
  "Add notes to DECK (default: the deck at point)."
  (interactive)
  (let* ((info (sls-anki--request "models"))
         (default (or deck (get-text-property (point) 'sls-anki-deck-name)))
         (deck (completing-read "Deck: " (alist-get 'decks info) nil t nil nil default))
         (models (alist-get 'models info))
         (names (mapcar (lambda (m) (alist-get 'name m)) models))
         (model (completing-read "Note type: " names nil t nil nil
                                 (car (member "Basic" names))))
         (fields (alist-get 'fields
                            (cl-find model models
                                     :key (lambda (m) (alist-get 'name m))
                                     :test #'equal))))
    (pop-to-buffer (get-buffer-create "*Anki note*"))
    (sls-anki-note-mode)
    (setq sls-anki--note nil
          sls-anki--note-model model
          sls-anki--note-deck deck
          mode-name (format "Anki-Add[%s → %s]" model deck))
    (sls-anki--note-insert (mapcar (lambda (f) (list f "")) fields) nil)))

(defun sls-anki-note-save ()
  "Save the edited note, or add the new one and offer the next."
  (interactive)
  (pcase-let ((`(,fields . ,tags) (sls-anki--note-parse)))
    (let ((fields (vconcat (mapcar #'vconcat fields)))
          (tags (vconcat tags)))
      (if sls-anki--note
          (progn
            (sls-anki--request "update_note" :note sls-anki--note :fields fields :tags tags)
            (set-buffer-modified-p nil)
            (quit-window t)
            (message "Anki: note saved")
            (with-current-buffer (window-buffer)
              (when (derived-mode-p 'sls-anki-review-mode) (sls-anki-review-next))))
        (sls-anki--request "add_note" :model sls-anki--note-model
                           :deck sls-anki--note-deck :fields fields :tags tags)
        (message "Anki: note added to %s; next note, or C-c C-k to finish"
                 sls-anki--note-deck)
        (let ((names (mapcar (lambda (f) (list (aref f 0) "")) fields)))
          (sls-anki--note-insert names (append tags nil)))))))

(defun sls-anki-note-abort ()
  "Close the note editor without saving."
  (interactive)
  (set-buffer-modified-p nil)
  (quit-window t))

;; ── Search ───────────────────────────────────────────────────────────────────
(sls-anki--define-keymap sls-anki-notes-mode-map special-mode-map
  "Keys of the note search result."
  "RET" #'sls-anki-notes-edit
  "f" #'sls-anki-search
  "/" #'sls-anki-search
  "n" #'next-line
  "p" #'previous-line)

(define-derived-mode sls-anki-notes-mode special-mode "Anki-Notes"
  "Notes found by an Anki search."
  (setq truncate-lines t)
  (sls-anki--ui-setup "Anki notes" nil '(("Search again" . sls-anki-search))))

(defun sls-anki-notes-edit ()
  "Edit the note at point."
  (interactive)
  (let ((note (get-text-property (point) 'sls-anki-note)))
    (unless note (user-error "No note on this line"))
    (sls-anki-edit-note note)))

(defun sls-anki-search (query)
  "List notes matching QUERY, in Anki's search syntax."
  (interactive (list (read-string "Anki search: " nil 'sls-anki-search-history)))
  (let ((reply (sls-anki--request "search" :query query)))
    (pop-to-buffer-same-window (get-buffer-create "*Anki notes*"))
    (sls-anki-notes-mode)
    (let ((inhibit-read-only t))
      (erase-buffer)
      (insert (propertize (format "%d notes for: %s%s\n"
                                  (alist-get 'total reply) query
                                  (if (> (alist-get 'total reply) (length (alist-get 'notes reply)))
                                      (format " (first %d shown)" (length (alist-get 'notes reply)))
                                    ""))
                          'face 'bold))
      (dolist (note (alist-get 'notes reply))
        (let ((start (point)))
          (insert (propertize (format "%-22s " (truncate-string-to-width (alist-get 'model note) 22))
                              'face 'shadow)
                  (alist-get 'first note) "\n")
          (put-text-property start (point) 'sls-anki-note (alist-get 'note note)))))
    (goto-char (point-min))
    (forward-line 1)))

(provide 'anki-conf)
;;; anki-conf.el ends here
