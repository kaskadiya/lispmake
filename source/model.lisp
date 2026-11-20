;;;; The values exchanged between the stages and the layers.
;;;;
;;;; A project is what describing produces. A resolved graph is what resolving
;;;; produces. Everything between them is passed as an argument, never held in
;;;; a special variable.

(in-package #:lispmake.model)

(defstruct project
  "A project as its build description declared it."
  name
  version
  toolchain
  build-targets)

(defstruct build-target
  "One declared unit of production."
  name
  kind
  language
  sources
  include-directories
  definitions)

(defstruct compile-step
  "One source to be translated into one object."
  source
  output
  include-directories
  definitions)

(defstruct link-step
  "Objects to be joined into one artifact."
  objects
  output)

(defstruct environment
  "The facts a resolution needs that the project does not declare."
  project-root
  build-directory
  platform
  toolchain)

(defstruct edge
  "One node of the resolved graph: outputs from inputs, by one rule, with the
complete command that produces them. An aggregate edge has no command."
  rule
  outputs
  inputs
  command)

(defstruct resolved-graph
  "Everything an emitter needs, and nothing an emitter must decide."
  rules
  edges
  default-outputs)
