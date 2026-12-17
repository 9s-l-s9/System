#!/usr/bin/env -S guile -s
!#
;;; Lumix S5II als Webcam unter Linux.
;;;
;;; Die S5II kann kein UVC; Panasonics Webcam-Software gibt es nur für
;;; Windows und macOS.  Hier holt gphoto2 die Live-Ansicht per PTP und
;;; ffmpeg schreibt sie in das v4l2loopback-Gerät /dev/video10 („Lumix
;;; S5II“, systems/base-system.scm).  Browser und Videokonferenzen sehen es
;;; als normale Kamera.  Bildqualität: Live-Ansicht, nicht 4K.
;;;
;;; Kamera: Einrichtung -> USB-Modus „PC (Tether)“ oder „Bei Verbindung
;;; wählen“, dann einschalten und per USB-C anstecken.  Für lange Sitzungen
;;; Netzteil oder USB-Stromversorgung nutzen und die automatische
;;; Abschaltung (Energiesparmodus) verlängern.
;;;
;;; Aufruf: kamera-webcam.scm [start|pruefen]
;;;   start    Live-Ansicht nach /dev/video10 leiten (Strg+C beendet)
;;;   pruefen  Kamera, Firmware, Akku und Loopback-Gerät anzeigen

(use-modules (ice-9 format)
             (ice-9 popen)
             (ice-9 rdelim))

(define geraet "/dev/video10")

(define (befehl-ausgabe . args)
  (let* ((port (apply open-pipe* OPEN_READ args))
         (text (read-string port)))
    (close-pipe port)
    text))

(define (gvfs-freigeben)
  ;; gvfs belegt PTP-Kameras beim Anstecken; dann meldet gphoto2
  ;; „Could not claim the USB device“.
  (system* "pkill" "-f" "gvfsd-gphoto2")
  (system* "pkill" "-f" "gvfs-gphoto2-volume-monitor"))

(define (pruefen)
  (gvfs-freigeben)
  (format #t "Loopback-Gerät ~a: ~a~%" geraet
          (if (file-exists? geraet) "vorhanden" "fehlt (System neu konfigurieren)"))
  (display (befehl-ausgabe "gphoto2" "--auto-detect"))
  (for-each
   (lambda (schluessel)
     (let ((text (befehl-ausgabe "gphoto2" "--get-config" schluessel)))
       (unless (string-null? text)
         (format #t "~a~%" text))))
   '("serialnumber" "deviceversion" "batterylevel")))

(define (start)
  (unless (file-exists? geraet)
    (format (current-error-port)
            "~a fehlt: v4l2loopback ist nicht geladen.  System neu konfigurieren
und neu starten (make reconfigure-system im System-Repo).~%" geraet)
    (exit 1))
  (gvfs-freigeben)
  (format #t "Live-Ansicht -> ~a (Strg+C beendet)~%" geraet)
  (exit
   (status:exit-val
    (system* "sh" "-c"
             (string-append
              "gphoto2 --stdout --capture-movie"
              " | ffmpeg -hide_banner -loglevel warning -i -"
              " -vcodec rawvideo -pix_fmt yuv420p -f v4l2 " geraet)))))

(let ((args (cdr (command-line))))
  (cond ((or (null? args) (string=? (car args) "start")) (start))
        ((string=? (car args) "pruefen") (pruefen))
        (else
         (format (current-error-port)
                 "Aufruf: kamera-webcam.scm [start|pruefen]~%")
         (exit 2))))
