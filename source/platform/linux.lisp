;;;; The platform layer: Linux.

(in-package #:lispmake.platform.linux)

(defclass linux-platform (posix-platform)
  ()
  (:documentation "The conventions of Linux systems."))

(defmethod platform-designation ((platform linux-platform))
  :linux)

(defmethod make-platform ((designation (eql :linux)))
  (make-instance 'linux-platform))
