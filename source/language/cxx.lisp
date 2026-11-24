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

(defmethod production-form ((language cxx-language) kind)
  (case kind
    (:static-library :compile-and-archive)
    ((:executable :shared-library) :compile-and-link)))

(defmethod translation-suffix ((language cxx-language) toolchain platform)
  (object-suffix toolchain platform))

(defmethod artifact-file-name ((language cxx-language) toolchain platform name kind)
  (case kind
    (:executable (executable-file-name platform name))
    (:static-library (static-library-file-name toolchain platform name))
    (:shared-library (shared-library-file-name toolchain platform name))))

(defmethod dependency-form ((language cxx-language))
  :link)

(defmethod accepts-request-p ((language cxx-language) request)
  (member request '(:optimisation :warnings :standard)))

(defmethod accepts-include-directories-p ((language cxx-language))
  t)

(defmethod accepts-definitions-p ((language cxx-language))
  t)
