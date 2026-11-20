;;;; The toolchain layer: compiler drivers and the words they accept.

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
   "The self-description of every driver TOOLCHAIN may call, as an association
list of language designation to string."))

(defgeneric compile-driver (toolchain language)
  (:documentation
   "The program TOOLCHAIN compiles sources of LANGUAGE with. Which program a
language requires is a fact about the toolchain, not about the language."))

(defgeneric link-driver (toolchain language)
  (:documentation
   "The program TOOLCHAIN links artifacts of LANGUAGE with."))

(defgeneric discover-toolchain (designation)
  (:documentation
   "Return the interrogated toolchain that DESIGNATION names. A designation
names one family exactly; there is no search order among candidates.")
  (:method (designation)
    (error "No toolchain module recognises the designation ~S." designation)))

(defgeneric render-compile-step (toolchain step)
  (:documentation
   "Return the command words that perform STEP with TOOLCHAIN. The words are
unquoted; quoting belongs to the emitter that composes a command line."))

(defgeneric render-link-step (toolchain step)
  (:documentation
   "Return the command words that perform STEP with TOOLCHAIN, unquoted."))
