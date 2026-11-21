;;;; The program's entry point, named by the build description. It travels with
;;;; the image, so the image needs no interpreter to find it.

(in-package #:announcement)

(defun main ()
  (let ((subject (or (second sb-ext:*posix-argv*) "the build is complete")))
    (format t "Announcement: ~A~%" subject)
    (format t "Built by lispmake.~%")))
