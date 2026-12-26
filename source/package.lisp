;;;; Package definitions for lispmake.
;;;;
;;;; One package per module, listed in dependency order: a package below may
;;;; use only the packages above it. A module implemented in more than one file
;;;; keeps one package for the module, and a file per platform, toolchain
;;;; family, language, or executor subclasses in it.

(defpackage #:lispmake.model
  (:use #:common-lisp)
  (:documentation
   "The values exchanged between the stages and the layers. This package
depends on nothing.")
  (:export
   #:project #:make-project #:project-p
   #:project-name #:project-version #:project-platform #:project-toolchains
   #:project-build-targets
   #:build-target #:make-build-target
   #:build-target-name #:build-target-kind #:build-target-language
   #:build-target-sources #:build-target-include-directories
   #:build-target-public-include-directories
   #:build-target-definitions #:build-target-public-definitions
   #:build-target-dependencies #:build-target-entry-point
   #:build-target-requests #:build-target-version
   #:compile-step #:make-compile-step
   #:compile-step-source #:compile-step-output #:compile-step-language
   #:compile-step-include-directories #:compile-step-definitions
   #:compile-step-depfile #:compile-step-requests #:compile-step-search-path
   #:compile-step-position-independent
   #:packaging-step #:make-packaging-step
   #:packaging-step-sources #:packaging-step-class-root
   #:packaging-step-output #:packaging-step-entry-point
   #:packaging-step-requests #:packaging-step-search-path
   #:packaging-step-class-path
   #:image-step #:make-image-step
   #:image-step-sources #:image-step-intermediates
   #:image-step-output #:image-step-entry-point
   #:image-step-requests #:image-step-search-path
   #:archive-step #:make-archive-step
   #:archive-step-objects #:archive-step-output
   #:link-step #:make-link-step
   #:link-step-objects #:link-step-output #:link-step-language
   #:link-step-libraries #:link-step-kind #:link-step-import-library
   #:link-step-soname #:link-step-rpath
   #:environment #:make-environment
   #:environment-project-root #:environment-build-directory
   #:environment-platform #:environment-toolchain-designations
   #:edge #:make-edge
   #:edge-rule #:edge-outputs #:edge-inputs #:edge-commands #:edge-depfile
   #:edge-dependency-strategy #:edge-support-files
   #:support-file #:make-support-file
   #:support-file-path #:support-file-content
   #:resolved-graph #:make-resolved-graph
   #:resolved-graph-rules #:resolved-graph-edges
   #:resolved-graph-default-outputs #:resolved-graph-toolchain-identifications))

(defpackage #:lispmake.platform
  (:use #:common-lisp)
  (:documentation
   "The conventions of one operating system: the file names it gives to
artifacts, the quoting its command parser requires, and the word that separates
one command from the next. This package knows nothing of compilers or of build
executors.")
  (:export #:platform #:platform-designation #:executable-file-name
           #:conventional-object-suffix
           #:conventional-static-library-file-name
           #:conventional-shared-library-file-name
           #:conventional-versioned-shared-library-file-name
           #:conventional-import-library-file-name
           #:position-independent-code-required-p
           #:shared-library-soname #:shared-library-rpath
           #:quote-command-word #:path-separator
           #:command-separator #:chain-command
           #:copy-command-words #:host-platform #:make-platform))

(defpackage #:lispmake.platform.windows
  (:use #:common-lisp #:lispmake.platform)
  (:documentation "The conventions of Microsoft Windows.")
  (:export #:windows-platform))

(defpackage #:lispmake.platform.posix
  (:use #:common-lisp #:lispmake.platform)
  (:documentation "The conventions common to POSIX operating systems.")
  (:export #:posix-platform))

(defpackage #:lispmake.platform.linux
  (:use #:common-lisp #:lispmake.platform #:lispmake.platform.posix)
  (:documentation "The conventions of Linux systems.")
  (:export #:linux-platform))

(defpackage #:lispmake.platform.netbsd
  (:use #:common-lisp #:lispmake.platform #:lispmake.platform.posix)
  (:documentation "The conventions of NetBSD.")
  (:export #:netbsd-platform))

(defpackage #:lispmake.platform.aix
  (:use #:common-lisp #:lispmake.platform #:lispmake.platform.posix)
  (:documentation "The conventions of AIX 4.3.")
  (:export #:aix-platform))

(defpackage #:lispmake.platform.solaris
  (:use #:common-lisp #:lispmake.platform #:lispmake.platform.posix)
  (:documentation "The conventions of Solaris 2.6.")
  (:export #:solaris-platform))

(defpackage #:lispmake.toolchain
  (:use #:common-lisp #:lispmake.model #:lispmake.platform)
  (:documentation
   "Compiler families, their interrogation, and the option words that realise
an abstract request. This package alone knows how an option is spelled, which
driver program a language requires, and what its tradition calls a file; the
conventions of the system it runs on are the answers it inherits.")
  (:export #:toolchain #:toolchain-designation #:toolchain-identifications
           #:toolchain-languages
           #:object-suffix #:static-library-file-name
           #:shared-library-file-name #:versioned-shared-library-file-name
           #:import-library-file-name #:dependency-strategy
           #:microsoft-object-suffix #:microsoft-static-library-file-name
           #:microsoft-shared-library-file-name
           #:microsoft-versioned-shared-library-file-name
           #:microsoft-import-library-file-name
           #:compile-driver #:link-driver #:archive-driver
           #:discover-toolchain #:render-compile-step #:render-archive-step
           #:render-link-step #:render-packaging-step #:render-image-step
           #:packaging-support-files))

(defpackage #:lispmake.toolchain.gnu
  (:use #:common-lisp #:lispmake.model #:lispmake.platform #:lispmake.toolchain)
  (:documentation
   "The GNU family: the GNU Compiler Collection and LLVM clang, which accept
the same option words for the purposes of this milestone.")
  (:export #:gnu-toolchain))

(defpackage #:lispmake.toolchain.msvc
  (:use #:common-lisp #:lispmake.model #:lispmake.platform #:lispmake.toolchain)
  (:documentation
   "The Microsoft family: the compiler, the linker, the librarian, and the
directories of the installation and the Windows kit that they require from the
system rather than infer.")
  (:export #:msvc-toolchain))

(defpackage #:lispmake.toolchain.xlc
  (:use #:common-lisp #:lispmake.model #:lispmake.platform #:lispmake.toolchain)
  (:documentation
   "The IBM XL C and VisualAge C++ family on AIX: xlc, xlC, and ar.")
  (:export #:xlc-toolchain))

(defpackage #:lispmake.toolchain.jdk
  (:use #:common-lisp #:lispmake.model #:lispmake.toolchain)
  (:documentation
   "The Java Development Kit: its compiler, its archive tool, and the words
that turn a class root into a packaged artifact.")
  (:export #:jdk-toolchain))

(defpackage #:lispmake.toolchain.sbcl
  (:use #:common-lisp #:lispmake.model #:lispmake.toolchain)
  (:documentation
   "Steel Bank Common Lisp: one program that compiles a source, loads what it
compiled, and writes out the image it is running in.")
  (:export #:sbcl-toolchain))

(defpackage #:lispmake.language
  (:use #:common-lisp #:lispmake.model #:lispmake.platform #:lispmake.toolchain)
  (:documentation
   "How sources of one language become objects and artifacts. A language states
which product it produces, and asks the compiler family for a name only where a
family's tradition differs from the system's own; a product the language's own
implementation names, such as the package of a Java build target or the fasl of
a Lisp source, it names itself. It knows nothing of build executors.")
  (:export #:language #:language-designation
           #:source-extensions #:header-extensions #:source-kind
           #:production-form #:translation-suffix
           #:artifact-file-name #:entry-point-policy
           #:accepts-include-directories-p #:accepts-definitions-p
           #:accepts-request-p #:dependency-form
           #:make-language))

(defpackage #:lispmake.language.c
  (:use #:common-lisp #:lispmake.language #:lispmake.platform
        #:lispmake.toolchain)
  (:documentation "The C language module.")
  (:export #:c-language))

(defpackage #:lispmake.language.perl
  (:use #:common-lisp #:lispmake.language #:lispmake.platform)
  (:documentation
   "The Perl language module, whose production step stages rather than
translates.")
  (:export #:perl-language))

(defpackage #:lispmake.language.cxx
  (:use #:common-lisp #:lispmake.language #:lispmake.platform
        #:lispmake.toolchain)
  (:documentation "The C++ language module.")
  (:export #:cxx-language))

(defpackage #:lispmake.language.java
  (:use #:common-lisp #:lispmake.language #:lispmake.platform)
  (:documentation
   "The Java language module, whose production step translates a whole build
target in one pass and packages it.")
  (:export #:java-language))

(defpackage #:lispmake.language.lisp
  (:use #:common-lisp #:lispmake.language #:lispmake.platform
        #:lispmake.toolchain)
  (:documentation
   "The Lisp language module, whose product is a fasl for a library and a saved
image for a program.")
  (:export #:lisp-language))

(defpackage #:lispmake.resolution
  (:use #:common-lisp #:lispmake.model #:lispmake.platform
        #:lispmake.toolchain #:lispmake.language)
  (:documentation
   "Turning a project and an environment into a resolved graph, and writing
that graph for inspection. The only stage that inspects the machine.")
  (:export #:resolve #:write-resolved-graph))

(defpackage #:lispmake.generator
  (:use #:common-lisp)
  (:documentation
   "The protocol every build executor's backend implements. This package knows
nothing of how the graph was derived.")
  (:export #:generator #:generator-platform
           #:generator-designation #:generator-file-name #:generator-for
           #:emit #:emit-rule #:emit-edge))

(defpackage #:lispmake.generator.ninja
  (:use #:common-lisp #:lispmake.model #:lispmake.platform #:lispmake.generator)
  (:documentation "The Ninja backend.")
  (:export #:ninja-generator))

(defpackage #:lispmake.generator.make
  (:use #:common-lisp #:lispmake.model #:lispmake.platform #:lispmake.generator)
  (:documentation "The GNU Make backend.")
  (:export #:make-generator))

(defpackage #:lispmake.description
  (:use #:common-lisp #:lispmake.model)
  (:documentation
   "The vocabulary in which a project writes lispmake.lisp, and the reading of
that file into a project value.")
  (:export #:declare-project #:declare-executable
           #:declare-static-library #:declare-shared-library
           #:declare-staged-target #:definition #:describe-project))

(defpackage #:lispmake-user
  (:use #:common-lisp #:lispmake.description)
  (:documentation
   "The package in which a project's build description is evaluated."))

(defpackage #:lispmake.command-line
  (:use #:common-lisp #:lispmake.model #:lispmake.platform
        #:lispmake.toolchain #:lispmake.language #:lispmake.description
        #:lispmake.resolution #:lispmake.generator #:lispmake.generator.ninja)
  (:documentation
   "The command line interface: options, and the orchestration of the three
stages.")
  (:export #:main #:start-executable))
