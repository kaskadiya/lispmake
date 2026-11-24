;;;; The language layer: the Java language module.
;;;;
;;;; The compiler translates a whole build target in one pass, because the class
;;;; files it writes are named by the packages its sources declare and not by
;;;; the sources themselves: one source may yield classes no source names. So
;;;; the unit of production is the build target, and its artifact is one
;;;; package. A library is that package; a program is the same package carrying
;;;; the name of the class it starts at.

(in-package #:lispmake.language.java)

(defclass java-language (language)
  ()
  (:documentation "The Java language."))

(defmethod make-language ((designation (eql :java)))
  (make-instance 'java-language))

(defmethod language-designation ((language java-language))
  :java)

(defmethod source-extensions ((language java-language))
  '("java"))

(defmethod header-extensions ((language java-language))
  '())

(defmethod production-form ((language java-language) kind)
  (case kind
    ((:executable :static-library) :compile-and-package)))

(defmethod artifact-file-name ((language java-language) toolchain platform name kind)
  "A packaged Java artifact is named by the Java platform, not by the operating
system and not by a compiler family, so the suffix is the same everywhere."
  (declare (ignore toolchain platform))
  (case kind
    ((:executable :static-library) (concatenate 'string name ".jar"))))

(defmethod entry-point-policy ((language java-language))
  :required-of-programs)

(defmethod dependency-form ((language java-language))
  "A Java dependency is a class path: the compiler is told where the jars are,
and nothing is joined."
  :search-path)

(defmethod accepts-request-p ((language java-language) request)
  "The kit optimises without being asked, so there is no request for it."
  (member request '(:warnings :standard)))
