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

(defgeneric dependency-strategy (language)
  (:documentation
   "How dependencies between sources are discovered for LANGUAGE.
:compiler-depfile when the compiler writes a dependency file beside the object
it produces, :none when the language offers no such means.")
  (:method ((language language))
    :none))

(defgeneric production-form (language kind)
  (:documentation
   "What LANGUAGE does with the sources of a build target of KIND. A language
states this per kind, because one language may produce one kind of build target
one way and another kind another way:

  :staging             each source is placed beneath the build directory as it
                       stands; no toolchain is involved
  :compile-and-archive each source becomes an object, and the objects become
                       an archive
  :compile-and-link    each source becomes an object, and the objects are
                       linked into an artifact
  :compile-files       each source becomes a file of its own, and nothing
                       collects them
  :compile-and-package every source is translated in one pass, passed through a
                       class root, and packaged as one artifact
  :compile-and-image   every source is translated, then loaded, then written as
                       one executable image

The distinction is the point of this layer: a language is not necessarily a
compiler, and a compiler is not necessarily a per-file one.")
  (:method ((language language) kind)
    (error "The language ~S produces a build target of the kind ~S by no means it knows."
           (language-designation language) kind)))

(defgeneric translation-suffix (language platform)
  (:documentation
   "The suffix LANGUAGE gives to one translated source on PLATFORM. The object
suffix of a system belongs to the platform layer, and a language whose
translation product is named by its own implementation says so here."))

(defgeneric artifact-file-name (language platform name kind)
  (:documentation
   "The file name LANGUAGE gives, on PLATFORM, to the artifact of the build
target called NAME of kind KIND. Resolution asks this and never assembles a
name of its own."))

(defgeneric entry-point-policy (language)
  (:documentation
   "Whether LANGUAGE takes an entry point. :forbidden when the language's
artifacts start wherever the system starts them, :required-of-programs when a
program must name where it starts and a library must not.")
  (:method ((language language))
    :forbidden))

(defgeneric accepts-include-directories-p (language)
  (:documentation
   "Whether LANGUAGE reads a declaration of include directories. The key belongs
to the languages of the C tradition; a language that reads none refuses it
rather than accepting it in silence.")
  (:method ((language language))
    nil))

(defgeneric accepts-definitions-p (language)
  (:documentation
   "Whether LANGUAGE reads a declaration of compiler definitions. A language
without a preprocessor refuses the key rather than accepting it in silence.")
  (:method ((language language))
    nil))

(defgeneric dependency-form (language)
  (:documentation
   "How LANGUAGE consumes a dependency. :link when an artifact of the dependency
is named on the command line that collects it; :search-path when the dependency's
artifacts form a path that the compiler or the loader is given; :none when the
language takes no dependency at all. A dependency is refused, not ignored, where
the answer is :none.")
  (:method ((language language))
    :none))

(defgeneric accepts-request-p (language request)
  (:documentation
   "Whether LANGUAGE reads the neutral compiler request REQUEST: one of
:optimisation, :warnings, or :standard. A language that reads none refuses the
request rather than accepting it in silence, and the value of a request it does
read is the toolchain's to validate and to spell.")
  (:method ((language language) request)
    (declare (ignore request))
    nil))

(defgeneric make-language (designation)
  (:documentation
   "Return the language module that DESIGNATION names.")
  (:method (designation)
    (error "No language module recognises the designation ~S." designation)))
