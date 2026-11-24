;;;; The language layer: the C language module.

(in-package #:lispmake.language.c)

(defclass c-language (language)
  ()
  (:documentation "The C language."))

(defmethod make-language ((designation (eql :c)))
  (make-instance 'c-language))

(defmethod language-designation ((language c-language))
  :c)

(defmethod source-extensions ((language c-language))
  '("c"))

(defmethod header-extensions ((language c-language))
  '("h"))

(defmethod dependency-strategy ((language c-language))
  :compiler-depfile)

(defmethod production-form ((language c-language) kind)
  (case kind
    (:static-library :compile-and-archive)
    ((:executable :shared-library) :compile-and-link)))

(defmethod translation-suffix ((language c-language) platform)
  (object-suffix platform))

(defmethod artifact-file-name ((language c-language) platform name kind)
  (case kind
    (:executable (executable-file-name platform name))
    (:static-library (static-library-file-name platform name))
    (:shared-library (shared-library-file-name platform name))))

(defmethod dependency-form ((language c-language))
  :link)

(defmethod accepts-request-p ((language c-language) request)
  (member request '(:optimisation :warnings :standard)))

(defmethod accepts-include-directories-p ((language c-language))
  t)

(defmethod accepts-definitions-p ((language c-language))
  t)
