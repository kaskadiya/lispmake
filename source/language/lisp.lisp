;;;; The language layer: the Lisp language module.
;;;;
;;;; A Lisp source is compiled one file at a time, as a C source is, but what a
;;;; build target then is depends on its kind. A library is the set of fasls, and
;;;; nothing collects them. A program is those fasls loaded into an image, and
;;;; that image is written out as the artifact. So the language states two forms,
;;;; and the stage that resolves asks for one by kind.
;;;;
;;;; The entry point is a function designator, package and all, because the image
;;;; must know where the program starts once no interpreter stands in front of it.

(in-package #:lispmake.language.lisp)

(defclass lisp-language (language)
  ()
  (:documentation "The Lisp language."))

(defmethod make-language ((designation (eql :lisp)))
  (make-instance 'lisp-language))

(defmethod language-designation ((language lisp-language))
  :lisp)

(defmethod source-extensions ((language lisp-language))
  '("lisp"))

(defmethod header-extensions ((language lisp-language))
  '())

(defmethod production-form ((language lisp-language) kind)
  (case kind
    (:static-library :compile-files)
    (:executable :compile-and-image)))

(defmethod translation-suffix ((language lisp-language) toolchain platform)
  "A compiled Lisp source is named by the implementation that reads it, not by
the system it runs on nor by a compiler family."
  (declare (ignore toolchain platform))
  ".fasl")

(defmethod artifact-file-name ((language lisp-language) toolchain platform name kind)
  "A saved image is a program, and carries the system's own name for one."
  (declare (ignore toolchain))
  (case kind
    (:executable (executable-file-name platform name))))

(defmethod entry-point-policy ((language lisp-language))
  :required-of-programs)

(defmethod dependency-form ((language lisp-language))
  "A Lisp dependency is a load path: the fasls of what a build target depends on
are loaded before its own sources are read."
  :search-path)
