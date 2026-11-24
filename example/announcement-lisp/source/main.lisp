;;;; The program's entry point, named by the build description. It travels with
;;;; the image, so the image needs no interpreter to find it.
;;;;
;;;; The rendering library is depended upon by name, and its fasls are loaded
;;;; before this source is read, which is why the package it defines is already
;;;; there.

(in-package #:announcement)

(defun main ()
  (let ((subject (or (second sb-ext:*posix-argv*) "the build is complete")))
    (format t "~A~%" (rendering:of subject))
    (format t "Built by lispmake.~%")))
