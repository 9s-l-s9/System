#!/usr/bin/env -S guile -s
!#
;;; WiZ-Lampe lokal schalten (UDP 38899, ohne Cloud).
;;;
;;; Die Lampe wird über ihre MAC per Broadcast im Heimnetz gefunden; die
;;; letzte IP liegt in $XDG_CACHE_HOME/wiz-licht-ip.  Die MAC steht als zwölf
;;; Hexziffern ohne Trennzeichen in $XDG_CONFIG_HOME/licht/mac und gehört
;;; nicht in dieses öffentliche Repository.  Voraussetzung in der
;;; WiZ-App: Sicherheitseinstellungen -> „Lokale Erlauben“ und „Alle
;;; Steuerelemente zulassen“, sonst lehnt die Lampe Setzbefehle ab.
;;; Lichtwecker und Abendlicht laufen auf dem Raspberry Pi
;;; (~/wiz-licht auf raspberrypi4, systemd-User-Timer wiz-*).
;;;
;;; Aufruf: licht.scm [umschalten|an|aus|hell|warm|dunkel|status]
;;;   hell    6500 K, 100 %   (Tageslicht, hemmt Melatonin)
;;;   warm    2700 K, 100 %
;;;   dunkel  2200 K, 20 %
;;; Ohne Argument: umschalten.  Gebunden an Print W (minde) und im
;;; Eww-Aktionsfeld (Print a).

(use-modules (ice-9 format)
             (ice-9 rdelim)
             (ice-9 regex)
             (rnrs bytevectors))

(define port 38899)
(define broadcast "192.168.178.255")

(define cache-datei
  (string-append (or (getenv "XDG_CACHE_HOME")
                     (string-append (getenv "HOME") "/.cache"))
                 "/wiz-licht-ip"))

(define (notify text)
  (system* "notify-send" "-t" "1500" "Licht" text)
  (format #t "~a~%" text))

(define mac-datei
  (string-append (or (getenv "XDG_CONFIG_HOME")
                     (string-append (getenv "HOME") "/.config"))
                 "/licht/mac"))

(define (lampen-mac)
  "MAC der Lampe aus der privaten Datei; ohne gültige MAC abbrechen."
  (let ((mac (and (file-exists? mac-datei)
                  (call-with-input-file mac-datei read-line))))
    (if (and (string? mac) (string-match "^[0-9a-f]{12}$" mac))
        mac
        (begin (notify (format #f "MAC der Lampe fehlt: ~a" mac-datei))
               (exit 1)))))

(define (neuer-socket)
  (let ((s (socket PF_INET SOCK_DGRAM 0)))
    (setsockopt s SOL_SOCKET SO_BROADCAST 1)
    s))

(define (empfangen s sekunden)
  "Eine Antwort als String oder #f nach SEKUNDEN."
  (let ((bereit (car (select (list s) '() '() sekunden 0))))
    (and (pair? bereit)
         (let* ((puffer (make-bytevector 4096))
                (n (car (recvfrom! s puffer))))
           (utf8->string (bytevector-slice puffer n))))))

(define (bytevector-slice bv n)
  (let ((neu (make-bytevector n)))
    (bytevector-copy! bv 0 neu 0 n)
    neu))

(define (senden-an s ip text)
  (sendto s (string->utf8 text) AF_INET (inet-pton AF_INET ip) port))

(define (anfrage ip methode params)
  "JSON-Antwort der Lampe als String oder #f (drei Versuche)."
  (let ((s (neuer-socket))
        (text (format #f "{\"id\":1,\"method\":\"~a\",\"params\":~a}" methode params)))
    (let loop ((versuch 0))
      (if (= versuch 3)
          (begin (close s) #f)
          (begin
            (senden-an s ip text)
            (let ((antwort (empfangen s 1)))
              (if antwort
                  (begin (close s) antwort)
                  (loop (+ versuch 1)))))))))

(define (gespeicherte-ip)
  (and (file-exists? cache-datei)
       (call-with-input-file cache-datei read-line)))

(define (ip-speichern ip)
  (call-with-output-file cache-datei (lambda (p) (display ip p))))

(define (finden)
  "IP der Lampe per Broadcast oder #f."
  (let ((mac (lampen-mac))
        (s (neuer-socket)))
    (let loop ((versuch 0))
      (if (= versuch 3)
          (begin (close s) #f)
          (begin
            (senden-an s broadcast "{\"method\":\"getPilot\",\"params\":{}}")
            (let warten ()
              (let ((bereit (car (select (list s) '() '() 1 500000))))
                (if (null? bereit)
                    (loop (+ versuch 1))
                    (let* ((puffer (make-bytevector 4096))
                           (r (recvfrom! s puffer))
                           (text (utf8->string (bytevector-slice puffer (car r))))
                           (ip (inet-ntop AF_INET (sockaddr:addr (cdr r)))))
                      (if (string-contains text mac)
                          (begin (close s) (ip-speichern ip) ip)
                          (warten)))))))))))

(define (lampe)
  (let ((ip (gespeicherte-ip)))
    (if (and ip (anfrage ip "getPilot" "{}"))
        ip
        (or (finden)
            (begin (notify "Lampe nicht erreichbar (Wandschalter aus?)")
                   (exit 1))))))

(define (feld antwort name)
  (let ((m (string-match (string-append "\"" name "\":([^,}]+)") antwort)))
    (and m (match:substring m 1))))

(define (setzen ip params)
  (let ((antwort (anfrage ip "setPilot" params)))
    (unless (and antwort (string-contains antwort "\"success\":true"))
      (notify (format #f "Lampe lehnt ab: ~a" (or antwort "keine Antwort")))
      (exit 1))))

(define (status ip)
  (let ((a (anfrage ip "getPilot" "{}")))
    (if (equal? (feld a "state") "true")
        (format #f "an, ~a %~a" (feld a "dimming")
                (let ((k (feld a "temp")))
                  (if (and k (not (equal? k "0"))) (format #f ", ~a K" k) "")))
        "aus")))

(define (main args)
  (let* ((befehl (if (pair? args) (car args) "umschalten"))
         (ip (lampe)))
    (cond
     ((equal? befehl "status") (format #t "~a~%" (status ip)))
     ((equal? befehl "an") (setzen ip "{\"state\":true}") (notify "an"))
     ((equal? befehl "aus") (setzen ip "{\"state\":false}") (notify "aus"))
     ((equal? befehl "umschalten")
      (let ((an? (equal? (feld (anfrage ip "getPilot" "{}") "state") "true")))
        (setzen ip (if an? "{\"state\":false}" "{\"state\":true}"))
        (notify (if an? "aus" "an"))))
     ((equal? befehl "hell")
      (setzen ip "{\"state\":true,\"temp\":6500,\"dimming\":100}") (notify "hell, 6500 K"))
     ((equal? befehl "warm")
      (setzen ip "{\"state\":true,\"temp\":2700,\"dimming\":100}") (notify "warm, 2700 K"))
     ((equal? befehl "dunkel")
      (setzen ip "{\"state\":true,\"temp\":2200,\"dimming\":20}") (notify "dunkel, 20 %"))
     (else
      (format (current-error-port)
              "Aufruf: licht.scm [umschalten|an|aus|hell|warm|dunkel|status]~%")
      (exit 2)))))

(main (cdr (command-line)))
