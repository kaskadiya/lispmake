;;;; The toolchain layer: compiler drivers and the words they accept.

(in-package #:lispmake.toolchain)

(defclass toolchain ()
  ()
  (:documentation
   "One compiler driver, interrogated. One subclass per driver family."))

(defgeneric toolchain-driver (toolchain)
  (:documentation
   "The program name of the driver, as it must appear on a command line."))

(defgeneric toolchain-identification (toolchain)
  (:documentation
   "The driver's self-description, as recorded during interrogation."))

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
