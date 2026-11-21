;;;; The module the library build target compiles. Nothing consumes it yet: a
;;;; Lisp dependency is a load path, which waits for a ruling of its own.

(defpackage #:rendering
  (:use #:common-lisp)
  (:export #:of))

(in-package #:rendering)

(defun of (subject)
  (format nil "Announcement: ~A" subject))
