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
