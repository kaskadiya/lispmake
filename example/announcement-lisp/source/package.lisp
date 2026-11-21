;;;; The package the program's own sources share. It must be loaded before they
;;;; are read, which is why the build description lists this source first.

(defpackage #:announcement
  (:use #:common-lisp)
  (:export #:main))
