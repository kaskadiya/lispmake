;;;; The language layer: how sources of one language become objects and
;;;; artifacts.

(in-package #:lispmake.language)

(defclass language ()
  ()
  (:documentation
   "One language. One subclass per language, in one file each."))

(defgeneric language-designation (language)
  (:documentation
   "The keyword naming LANGUAGE, as a build target names it."))

(defgeneric source-extensions (language)
  (:documentation
   "The file name extensions LANGUAGE accepts as sources, without the dot."))

(defgeneric header-extensions (language)
  (:documentation
   "The file name extensions LANGUAGE treats as headers, without the dot."))

(defgeneric source-kind (language path)
  (:documentation
   "Classify PATH for LANGUAGE as :source, :header, or :unrecognised.")
  (:method ((language language) path)
    (let ((extension (pathname-type path)))
      (cond ((null extension) :unrecognised)
            ((member extension (source-extensions language) :test #'string-equal)
             :source)
            ((member extension (header-extensions language) :test #'string-equal)
             :header)
            (t :unrecognised)))))

(defgeneric production-kind (language)
  (:documentation
   "What LANGUAGE does with its sources. :translation when a source becomes an
object and objects become an artifact; :staging when a source is placed beneath
the build directory as it stands. The distinction is the point of this layer: a
language is not necessarily a compiler."))

(defgeneric dependency-strategy (language)
  (:documentation
   "How header dependencies are discovered for LANGUAGE. :compiler-depfile when
the compiler writes a dependency file beside the object it produces."))

(defgeneric make-language (designation)
  (:documentation
   "Return the language module that DESIGNATION names.")
  (:method (designation)
    (error "No language module recognises the designation ~S." designation)))
