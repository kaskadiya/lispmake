;;;; The generator layer: the protocol every backend implements.
;;;;
;;;; A backend is constructed for one platform, because it must quote command
;;;; words for that platform's command parser in addition to escaping its own
;;;; syntax.

(in-package #:lispmake.generator)

(defclass generator ()
  ((platform :initarg :platform :reader generator-platform))
  (:documentation
   "One build executor's syntax. One subclass per executor, in one file each."))

(defgeneric generator-designation (generator)
  (:documentation
   "The keyword naming GENERATOR, as the command line names it."))

(defgeneric generator-file-name (generator)
  (:documentation
   "The name of the file GENERATOR writes inside the build directory."))

(defgeneric generator-for (designation platform)
  (:documentation
   "Return the backend that DESIGNATION names, constructed for PLATFORM.")
  (:method (designation platform)
    (declare (ignore platform))
    (error "No generator module recognises the designation ~S." designation)))

(defgeneric emit (generator graph stream)
  (:documentation
   "Write GRAPH to STREAM in the syntax of GENERATOR, and return nothing."))

(defgeneric emit-rule (generator rule stream)
  (:documentation
   "Declare RULE, a rule name of the graph, in the syntax of GENERATOR."))

(defgeneric emit-edge (generator edge stream)
  (:documentation
   "Write EDGE, one node of the graph, in the syntax of GENERATOR."))
