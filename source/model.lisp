;;;; The values exchanged between the stages and the layers.
;;;;
;;;; A project is what describing produces. A resolved graph is what resolving
;;;; produces. Everything between them is passed as an argument, never held in
;;;; a special variable.

(in-package #:lispmake.model)

(defstruct project
  "A project as its build description declared it. TOOLCHAINS are the
designations of the compiler families the project permits, one family each; a
language present in the project is served by exactly one of them. PLATFORM is
the destination platform the project names, or nil where the artifacts are built
for the system lispmake itself runs on."
  name
  version
  platform
  toolchains
  build-targets)

(defstruct build-target
  "One declared unit of production. DEPENDENCIES are the names of the build
targets this one depends on, resolved by name so that declaration order carries
no meaning. ENTRY-POINT is the name a language that needs one starts a program
at. PUBLIC-INCLUDE-DIRECTORIES and PUBLIC-DEFINITIONS are the requirements the
build target imposes on whatever depends on it, and they travel no further than
a library reaches. REQUESTS are the neutral compiler requests, an association
list of request to value. VERSION is the version of a shared library, or nil."
  name
  kind
  language
  sources
  include-directories
  public-include-directories
  definitions
  public-definitions
  dependencies
  entry-point
  requests
  version)

(defstruct compile-step
  "One source to be translated into one object, in one language. SEARCH-PATH
names the files of the build targets this one depends on, where the language
consumes a dependency as a path rather than as something to link.
POSITION-INDEPENDENT is true where the object belongs to a shared library on a
platform that requires position-independent code."
  source
  output
  language
  include-directories
  definitions
  depfile
  requests
  search-path
  position-independent)

(defstruct packaging-step
  "Every source of one build target, to be translated in one pass, passed
through a class root that is not itself an artifact, and packaged as one. The
class path is the search path already joined into the one word the compiler
takes, because the separator is the platform's to state."
  sources
  class-root
  output
  entry-point
  requests
  search-path
  class-path)

(defstruct image-step
  "Every source of one build target, to be translated, then loaded, then
written as one executable image. INTERMEDIATES are the files the sources are
translated to, in the order the sources are given."
  sources
  intermediates
  output
  entry-point
  requests
  search-path)

(defstruct archive-step
  "Objects to be collected into one static library."
  objects
  output)

(defstruct link-step
  "Objects and libraries to be joined into one artifact, for one language. An
import library is named only where the platform distinguishes it from the
shared library itself. SONAME is the shared object name recorded inside a
shared library where the platform uses one. RPATH is the runtime search path
recorded in an artifact that links against a shared library."
  objects
  libraries
  output
  language
  kind
  import-library
  soname
  rpath)

(defstruct environment
  "The facts a resolution needs that the project does not declare. TOOLCHAINS
are designations rather than interrogated values, because a project whose
languages do not translate its sources needs none."
  project-root
  build-directory
  platform
  toolchain-designations)

(defstruct support-file
  "A file a step needs before it runs, whose content resolution decided. Lispmake
writes it when it writes the build file, so no command has to invent it and no
emitter has to know its format."
  path
  content)

(defstruct edge
  "One node of the resolved graph: outputs from inputs, by one rule, with the
complete commands that produce them, each a list of words. An aggregate edge
has no command. A compile edge may name the dependency file its compiler writes,
and always states how its compiler discovers the headers a source includes, in
the toolchain's own words, because an executor must know which mechanism it is
being asked to read. SUPPORT-FILES are files written before the build begins,
which the edge reads and so depends on."
  rule
  outputs
  inputs
  commands
  depfile
  dependency-strategy
  support-files)

(defstruct resolved-graph
  "Everything an emitter needs, and nothing an emitter must decide."
  rules
  edges
  default-outputs
  toolchain-identifications)
