;;;; The platform layer: AIX 4.3.

(in-package #:lispmake.platform.aix)

(defclass aix-platform (posix-platform)
  ()
  (:documentation "The conventions of AIX 4.3."))

(defmethod platform-designation ((platform aix-platform))
  :aix)

(defmethod make-platform ((designation (eql :aix)))
  (make-instance 'aix-platform))

(defmethod position-independent-code-required-p ((platform aix-platform))
  "AIX PowerPC XCOFF code is position-independent by default and requires no
separate position-independent compilation option."
  nil)

(defmethod shared-library-soname ((platform aix-platform) name version)
  "AIX 4.3 uses XCOFF rather than ELF and records no ELF soname."
  (declare (ignore name version))
  nil)

(defmethod shared-library-rpath ((platform aix-platform))
  "AIX 4.3 does not support ELF $ORIGIN rpath entries."
  nil)
