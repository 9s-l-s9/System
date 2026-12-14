(define-module (lib attachment-check)
  #:use-module (ice-9 popen)
  #:use-module (ice-9 regex)
  #:use-module (ice-9 textual-ports)
  #:use-module (srfi srfi-1)
  #:use-module (srfi srfi-13)
  #:export (title-page?
            title-lines
            named-institutions
            recipient-domains
            title-mismatches
            pdf-first-page-text))

;;; Application bundles from the Bewerbungen templates start with a title
;;; page ("BEWERBUNGSUNTERLAGEN" / "APPLICATION DOCUMENTS") that names the
;;; recipient.  A bundle built for one university and attached to a mail to
;;; another one is a silent, embarrassing mistake, so mail-draft refuses it.

;; (POSIX extended regex . mail domain).  Universities only: a title page may
;; name a partner company ("Industriepromotion mit Mercedes-Benz") on purpose.
(define institutions
  '(("ETH Z(ü|u)rich|(^|[^A-Za-z])ETH([^A-Za-z]|$)" . "ethz.ch")
    ("EPFL|cole polytechnique f(é|e)d(é|e)rale de Lausanne" . "epfl.ch")
    ("Technische Universit(ä|a)t M(ü|u)nchen|Technical University of Munich|(^|[^A-Za-z])TUM([^A-Za-z]|$)" . "tum.de")
    ("Ludwig-Maximilians-Universit|(^|[^A-Za-z])LMU([^A-Za-z]|$)" . "lmu.de")
    ("Karlsruher Institut f(ü|u)r Technologie|Karlsruhe Institute of Technology|(^|[^A-Za-z])KIT([^A-Za-z]|$)" . "kit.edu")
    ("Universit(ä|a)t Stuttgart|University of Stuttgart" . "uni-stuttgart.de")
    ("Universit(ä|a)t Heidelberg|Heidelberg University" . "uni-heidelberg.de")
    ("Universit(ä|a)t T(ü|u)bingen|University of T(ü|u)bingen" . "uni-tuebingen.de")
    ("Universit(ä|a)t Freiburg|University of Freiburg" . "uni-freiburg.de")
    ("TU Delft|Delft University of Technology" . "tudelft.nl")
    ("Universit(ä|a)t St\\. ?Gallen|University of St\\. ?Gallen|(^|[^A-Za-z])HSG([^A-Za-z]|$)" . "unisg.ch")
    ("Technical University of Denmark|(^|[^A-Za-z])DTU([^A-Za-z]|$)" . "dtu.dk")
    ("Universit(ä|a)t Z(ü|u)rich|University of Zurich|(^|[^A-Za-z])UZH([^A-Za-z]|$)" . "uzh.ch")
    ("RWTH Aachen" . "rwth-aachen.de")
    ("TU Berlin|Technische Universit(ä|a)t Berlin" . "tu-berlin.de")
    ("TU Darmstadt|Technische Universit(ä|a)t Darmstadt" . "tu-darmstadt.de")
    ("TU Dresden|Technische Universit(ä|a)t Dresden" . "tu-dresden.de")
    ("Universit(ä|a)t Mannheim|University of Mannheim" . "uni-mannheim.de")))

(define (squeeze s)
  (string-upcase (string-filter (lambda (c) (not (char-whitespace? c))) s)))

(define (title-page? text)
  "True when TEXT (page 1 of a PDF) is a Bewerbungen title page."
  (let ((s (squeeze text)))
    (or (string-contains s "BEWERBUNGSUNTERLAGEN")
        (string-contains s "APPLICATIONDOCUMENTS"))))

(define (title-lines text)
  "The non-empty lines of TEXT after the marker line, at most five."
  (let* ((lines (remove string-null? (map string-trim-both (string-split text #\newline))))
         (marker? (lambda (l) (or (string-contains (squeeze l) "BEWERBUNGSUNTERLAGEN")
                                   (string-contains (squeeze l) "APPLICATIONDOCUMENTS"))))
         (rest (let ((tail (drop-while (negate marker?) lines)))
                 (if (null? tail) lines (cdr tail)))))
    (take rest (min 5 (length rest)))))

(define (named-institutions text)
  "Mail domains of the universities that TEXT names."
  (delete-duplicates
   (filter-map (lambda (entry) (and (string-match (car entry) text) (cdr entry)))
               institutions)))

(define (recipient-domains addresses)
  "Lower-case domains of all mail addresses in the header string ADDRESSES."
  (map (lambda (m) (string-downcase (match:substring m 1)))
       (list-matches "[^<>@ ,;\"]+@([^<>@ ,;\"]+)" addresses)))

(define (domain-matches? domain institution)
  (or (string=? domain institution)
      (string-suffix? (string-append "." institution) domain)))

(define (title-mismatches text addresses)
  "Universities named on title page TEXT that no recipient in ADDRESSES belongs to.
Empty when TEXT is no title page."
  (if (title-page? text)
      (let ((domains (recipient-domains addresses)))
        (remove (lambda (inst) (any (lambda (d) (domain-matches? d inst)) domains))
                (named-institutions (string-join (title-lines text) "\n"))))
      '()))

(define (run program . args)
  (let* ((port (apply open-pipe* OPEN_READ program args))
         (out (get-string-all port))
         (status (close-pipe port)))
    (and (zero? (status:exit-val status)) out)))

(define (pdf-first-page-text file)
  "Text of page 1 of FILE via pdftotext; through `guix shell poppler' when
pdftotext is not on PATH.  #f when neither works."
  (let ((args (list "-l" "1" "-layout" file "-")))
    (if (search-path (string-split (or (getenv "PATH") "") #\:) "pdftotext")
        (apply run "pdftotext" args)
        (apply run "guix" "shell" "poppler" "--" "pdftotext" args))))
