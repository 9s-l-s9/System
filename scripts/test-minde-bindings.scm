#!/usr/bin/env -S guile -s
!#
;;; Check the personal configuration shipped by Guix without starting the WM.
(use-modules (ice-9 match) (srfi srfi-1) (srfi srfi-13))

(define (forms port)
  (let loop ((result '()))
    (let ((form (read port)))
      (if (eof-object? form) (reverse result) (loop (cons form result))))))

(define (config-body definitions name)
  (or (any (match-lambda
             (('define id ('plain-file _ (? string? body)))
              (and (eq? id name) (call-with-input-string body forms)))
             (_ #f))
           definitions)
      (error "Missing personal minde config" name)))

(define (documented? value)
  (and (string? value) (not (string-null? (string-trim-both value)))))

(define media-keys
  '("XF86MonBrightnessUp" "XF86MonBrightnessDown" "XF86AudioRaiseVolume"
    "XF86AudioLowerVolume" "XF86AudioMute"))

(define (check-prefix-key key)
  (unless (and (documented? key)
               (let ((name (if (string-prefix? "S-" key)
                               (substring key 2) key)))
                 (and (not (string-null? name))
                      (or (= (string-length name) 1)
                          (not (string-index name #\-))))))
    (error "Expected a plain or Shift key under Print" key)))

(define (check-submap entries documented)
  (unless (null? entries)
    (let ((width (if documented 3 2)))
      (when (< (length entries) width) (error "Incomplete submap entry" entries))
      (check-prefix-key (car entries))
      (check-call (cadr entries))
      (when (and documented (not (documented? (caddr entries))))
        (error "Missing submap description" (car entries)))
      (check-submap (drop entries width) documented))))

(define (check-call form)
  (match form
    (('quote _) #t)
    (('bind-key! mods key _ doc)
     (unless (and (equal? mods '(quote ())) (member key media-keys)
                  (documented? doc))
       (error "Personal shortcuts belong under Print; reserved hardware keys need descriptions" key)))
    (('bind-prefix-key! key action doc)
     (check-prefix-key key)
     (check-call action)
     (unless (documented? doc) (error "Missing Print menu description" form)))
    (('make-keymap . entries) (check-submap entries #f))
    (('make-documented-keymap . entries) (check-submap entries #t))
    (('set-prefix-key! mods key)
     (unless (and (equal? mods '(quote ())) (equal? key "Print"))
       (error "Unexpected personal prefix" form)))
    (((or 'bind-key! 'bind-prefix-key! 'set-prefix-key!) . _)
     (error "Malformed personal keybinding or missing description" form))
    ((head . tail) (check-call head) (for-each check-call tail))
    (_ #t)))

(define settings
  (call-with-input-file
      (or (and (pair? (cdr (command-line))) (cadr (command-line)))
          "home/services/minde.scm")
    forms))
(define init (config-body settings 'personal-init))
(unless (member '(set-prefix-key! '() "Print") init)
  (error "Personal init must select the Print prefix"))
(for-each check-call init)
(match (config-body settings 'personal-config)
  ((('minde-config options ...))
   (when (any (match-lambda
                (((or 'bindings 'global-bindings) _ . _) #t)
                (_ #f))
              options)
     (error "Define personal bindings in personal-init"))
   (unless (equal? (filter (lambda (item) (eq? (car item) 'prefix)) options)
                   '((prefix () "Print")))
     (error "The declarative prefix must agree with personal-init")))
  (_ (error "Missing declarative minde-config")))
(display "Personal minde bindings OK.\n")
