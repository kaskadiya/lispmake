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

(defgeneric emit (generator graph stream)
  (:documentation
   "Write GRAPH to STREAM in the syntax of GENERATOR, and return nothing."))

(defgeneric emit-rule (generator rule stream)
  (:documentation
   "Declare RULE, a rule name of the graph, in the syntax of GENERATOR."))

(defgeneric emit-edge (generator edge stream)
  (:documentation
   "Write EDGE, one node of the graph, in the syntax of GENERATOR."))
