;;;; The values exchanged between the stages and the layers.
;;;;
;;;; A project is what describing produces. A resolved graph is what resolving
;;;; produces. Everything between them is passed as an argument, never held in
;;;; a special variable.

(in-package #:lispmake.model)

(defstruct project
  "A project as its build description declared it. TOOLCHAINS are the
designations of the compiler families the project permits, one family each; a
language present in the project is served by exactly one of them."
  name
  version
  toolchains
  build-targets)

(defstruct build-target
  "One declared unit of production. DEPENDENCIES are the names of the build
targets this one links against, resolved by name so that declaration order does
not matter. ENTRY-POINT is the name a language that needs one starts a program
at, and nil everywhere else."
  name
  kind
  language
  sources
  include-directories
  definitions
  dependencies
  entry-point)

(defstruct compile-step
  "One source to be translated into one object, in one language."
  source
  output
  language
  include-directories
  definitions
  depfile)

(defstruct packaging-step
  "Every source of one build target, to be translated in one pass, passed
through a class root that is not itself an artifact, and packaged as one."
  sources
  class-root
  output
  entry-point)

(defstruct image-step
  "Every source of one build target, to be translated, then loaded, then
written as one executable image. INTERMEDIATES are the files the sources are
translated to, in the order the sources are given."
  sources
  intermediates
  output
  entry-point)

(defstruct archive-step
  "Objects to be collected into one static library."
  objects
  output)

(defstruct link-step
  "Objects and libraries to be joined into one artifact, for one language. An
import library is named only where the platform distinguishes it from the
shared library itself."
  objects
  libraries
  output
  language
  kind
  import-library)

(defstruct environment
  "The facts a resolution needs that the project does not declare. TOOLCHAINS
are designations rather than interrogated values, because a project whose
languages do not translate its sources needs none."
  project-root
  build-directory
  platform
  toolchain-designations)

(defstruct edge
  "One node of the resolved graph: outputs from inputs, by one rule, with the
complete commands that produce them, each a list of words. An aggregate edge
has no command. A compile edge may name the dependency file its compiler
writes."
  rule
  outputs
  inputs
  commands
  depfile)

(defstruct resolved-graph
  "Everything an emitter needs, and nothing an emitter must decide."
  rules
  edges
  default-outputs
  toolchain-identifications)
