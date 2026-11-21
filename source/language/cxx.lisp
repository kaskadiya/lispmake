;;;; The language layer: the C++ language module.

(in-package #:lispmake.language.cxx)

(defclass cxx-language (language)
  ()
  (:documentation "The C++ language."))

(defmethod make-language ((designation (eql :cxx)))
  (make-instance 'cxx-language))

(defmethod language-designation ((language cxx-language))
  :cxx)

(defmethod source-extensions ((language cxx-language))
  '("cpp" "cxx" "cc"))

(defmethod header-extensions ((language cxx-language))
  '("hpp" "hxx" "hh"))

(defmethod dependency-strategy ((language cxx-language))
  :compiler-depfile)

(defmethod production-kind ((language cxx-language))
  :translation)
