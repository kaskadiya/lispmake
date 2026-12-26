;;;; The platform layer: NetBSD.

(in-package #:lispmake.platform.netbsd)

(defclass netbsd-platform (posix-platform)
  ()
  (:documentation "The conventions of NetBSD."))

(defmethod platform-designation ((platform netbsd-platform))
  :netbsd)

(defmethod make-platform ((designation (eql :netbsd)))
  (make-instance 'netbsd-platform))
