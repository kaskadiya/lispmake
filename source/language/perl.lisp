;;;; The language layer: the Perl language module.
;;;;
;;;; Nothing here is a compiler. A Perl source is staged beneath the build
;;;; directory at the path it already carries, so a project arranges its sources
;;;; as Perl wants to find them: modules under lib/, programs under bin/.

(in-package #:lispmake.language.perl)

(defclass perl-language (language)
  ()
  (:documentation "The Perl language."))

(defmethod make-language ((designation (eql :perl)))
  (make-instance 'perl-language))

(defmethod language-designation ((language perl-language))
  :perl)

(defmethod source-extensions ((language perl-language))
  '("pm" "pl"))

(defmethod header-extensions ((language perl-language))
  '())

(defmethod production-form ((language perl-language) kind)
  (case kind
    (:staged :staging)))
