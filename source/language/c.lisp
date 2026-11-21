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

(defmethod production-kind ((language c-language))
  :translation)
