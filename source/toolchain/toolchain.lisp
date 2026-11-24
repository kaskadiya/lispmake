;;;; The toolchain layer: compiler families and the words they accept.

(in-package #:lispmake.toolchain)

(defclass toolchain ()
  ()
  (:documentation
   "One compiler family, interrogated. One subclass per family."))

(defgeneric toolchain-designation (toolchain)
  (:documentation
   "The keyword naming TOOLCHAIN, as a project names it."))

(defgeneric toolchain-identifications (toolchain)
  (:documentation
   "The self-description of every program TOOLCHAIN may call, as an association
list of language designation, and :archive for the archiver, to string."))

(defgeneric toolchain-languages (toolchain)
  (:documentation
   "The languages TOOLCHAIN compiles. A project declares the families it
permits, and resolution asks each family whether it serves a language, so that
no language module need name a family and no family need know a project."))

(defgeneric compile-driver (toolchain language)
  (:documentation
   "The program TOOLCHAIN compiles sources of LANGUAGE with. Which program a
language requires is a fact about the toolchain, not about the language."))

(defgeneric link-driver (toolchain language)
  (:documentation
   "The program TOOLCHAIN links artifacts of LANGUAGE with."))

(defgeneric archive-driver (toolchain)
  (:documentation
   "The program TOOLCHAIN collects static libraries with."))

(defgeneric object-suffix (toolchain platform)
  (:documentation
   "The file name suffix TOOLCHAIN gives to an object file on PLATFORM. A family
whose tradition names objects differently from the system's own says so here; the
answer PLATFORM gives in its own tradition is the default, and a family that
follows that tradition inherits it unchanged.")
  (:method ((toolchain toolchain) (platform platform))
    (conventional-object-suffix platform)))

(defgeneric static-library-file-name (toolchain platform name)
  (:documentation
   "The file name TOOLCHAIN gives to the static library called NAME on PLATFORM,
defaulting to the convention of the system.")
  (:method ((toolchain toolchain) (platform platform) name)
    (conventional-static-library-file-name platform name)))

(defgeneric shared-library-file-name (toolchain platform name)
  (:documentation
   "The file name TOOLCHAIN gives to the shared library called NAME on PLATFORM,
defaulting to the convention of the system.")
  (:method ((toolchain toolchain) (platform platform) name)
    (conventional-shared-library-file-name platform name)))

(defgeneric versioned-shared-library-file-name (toolchain platform name version)
  (:documentation
   "The file name TOOLCHAIN gives to the shared library called NAME at VERSION on
PLATFORM, defaulting to the convention of the system.")
  (:method ((toolchain toolchain) (platform platform) name version)
    (conventional-versioned-shared-library-file-name platform name version)))

(defgeneric import-library-file-name (toolchain platform name)
  (:documentation
   "The file name TOOLCHAIN gives to the library an executable links against in
order to use the shared library called NAME, defaulting to the convention of the
system.")
  (:method ((toolchain toolchain) (platform platform) name)
    (conventional-import-library-file-name platform name)))

(defgeneric dependency-strategy (toolchain language)
  (:documentation
   "How TOOLCHAIN discovers the files a source of LANGUAGE includes, named by the
designation a build target gives its language:
  :makefile-depfile  the compiler writes a dependency file in make syntax, which
                     the edge names and the executor reads
  :include-notes     the compiler reports each included file on its standard
                     output, and an executor that understands the report reads it
  :none              the compiler reports nothing, and no dependency is recorded

Which of the three a family offers is a fact about the family, not about the
language: one system may host two families that discover dependencies by
different means, and a language knows only that it has headers.")
  (:method ((toolchain toolchain) language)
    (declare (ignore language))
    :none))

;;;; The Microsoft tradition, stated once because two families follow it: the
;;;; Microsoft compiler itself, and a compiler of another family that targets the
;;;; Microsoft ABI on the same system. Naming is the tradition's; the option words
;;;; that realise it stay with each family, because their drivers spell it
;;;; differently.

(defun microsoft-object-suffix ()
  ".obj")

(defun microsoft-static-library-file-name (name)
  (concatenate 'string name ".lib"))

(defun microsoft-shared-library-file-name (name)
  (concatenate 'string name ".dll"))

(defun microsoft-versioned-shared-library-file-name (name version)
  "This tradition records no soname, and adds no prefix, so a version is shown in
the file name alone."
  (concatenate 'string name "-" version ".dll"))

(defun microsoft-import-library-file-name (name)
  "The library a consumer links against carries the artifact's own name with the
suffix of a static library, because the linker produces both. A project that
declared a static library and a shared library of one name would therefore have
two products of one name; it cannot, because two build targets of one name are
refused when the description is read."
  (concatenate 'string name ".lib"))

(defgeneric discover-toolchain (designation)
  (:documentation
   "Return the interrogated toolchain that DESIGNATION names. A designation
names one family exactly; there is no search order among candidates.")
  (:method (designation)
    (error "No toolchain module recognises the designation ~S." designation)))

(defgeneric render-compile-step (toolchain step)
  (:documentation
   "Return the commands that perform STEP with TOOLCHAIN, each a list of
unquoted words. A step is usually one command; a step that runs two programs in
order says so here, and the emitter joins them with the separator its platform
supplies."))

(defgeneric render-archive-step (toolchain step)
  (:documentation
   "Return the commands that perform STEP, an archiving, with TOOLCHAIN, each a
list of unquoted words."))

(defgeneric render-link-step (toolchain step)
  (:documentation
   "Return the commands that perform STEP, a linking, with TOOLCHAIN, each a
list of unquoted words."))

(defgeneric render-packaging-step (toolchain step)
  (:documentation
   "Return the commands that perform STEP, a whole-target translation and
packaging, with TOOLCHAIN, each a list of unquoted words."))

(defgeneric render-image-step (toolchain step)
  (:documentation
   "Return the commands that perform STEP, a whole-target translation ending in
an executable image, with TOOLCHAIN, each a list of unquoted words."))

(defgeneric packaging-support-files (toolchain step)
  (:documentation
   "Return the files STEP needs before it runs, as support-file values whose
content this layer alone knows how to write. The command line writes them, and
the emitter lists them among the edge's inputs, so a step never invents a file
its executor cannot see.")
  (:method ((toolchain toolchain) step)
    (declare (ignore step))
    nil))
