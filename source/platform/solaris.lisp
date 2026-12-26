;;;; The platform layer: Solaris 2.6.

(in-package #:lispmake.platform.solaris)

(defclass solaris-platform (posix-platform)
  ()
  (:documentation "The conventions of Solaris 2.6."))

(defmethod platform-designation ((platform solaris-platform))
  :solaris)

(defmethod make-platform ((designation (eql :solaris)))
  (make-instance 'solaris-platform))
