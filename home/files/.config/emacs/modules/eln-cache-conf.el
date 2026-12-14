;;; eln-cache-conf.el --- Drop native code of updated packages -*- lexical-binding: t -*-
;;; Commentary:

;; Guix names the native code of a store file after the file alone
;; (valsi-app.eln), without Emacs' usual hash of its contents.  Emacs then
;; only compares dates, and everything in the store dates from 1970, so code
;; compiled for an old package version would be used forever.  Remember which
;; store item each package came from and delete its native code when that
;; changes; Emacs compiles it again on first use.

;;; Code:

(defun sls-eln-cache-packages (site-lisp)
  "Map each package entry in SITE-LISP to its store path."
  (mapcar (lambda (file) (cons (file-name-nondirectory file) (file-truename file)))
          (directory-files site-lisp t "\\(?:\\.el\\|-[0-9][^/]*\\)\\'")))

(defun sls-eln-cache-prune (cache site-lisp)
  "Delete native code in CACHE for packages in SITE-LISP that changed.
CACHE is the directory for this Emacs build.  Return the deleted files."
  (when (and (file-directory-p cache) (file-directory-p site-lisp))
    (let* ((stamp (expand-file-name "guix-packages.eld" cache))
           (old (ignore-errors
                  (with-temp-buffer
                    (insert-file-contents stamp)
                    (read (current-buffer)))))
           (new (sls-eln-cache-packages site-lisp))
           deleted)
      (unless (equal old new)
        (pcase-dolist (`(,name . ,path) new)
          (unless (equal path (cdr (assoc name old)))
            (dolist (source (if (file-directory-p path)
                                (directory-files-recursively path "\\.el\\'")
                              (list path)))
              (let ((eln (expand-file-name
                          (concat (file-name-base source) ".eln") cache)))
                (when (file-exists-p eln)
                  (delete-file eln)
                  (push eln deleted))))))
        (with-temp-file stamp
          (let (print-length print-level)
            (prin1 new (current-buffer)))))
      deleted)))

(provide 'eln-cache-conf)
;;; eln-cache-conf.el ends here
