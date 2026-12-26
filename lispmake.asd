;;;; System definition for lispmake.

(defsystem "lispmake"
  :description "A metabuild system whose build description language is Common Lisp."
  :version "0.1.0"
  :license "BSD-3-Clause"
  :serial t
  :components
  ((:module "source"
    :serial t
    :components
    ((:file "package")
     (:file "model")
     (:file "platform/platform")
     (:file "platform/windows")
     (:file "platform/posix")
     (:file "platform/linux")
     (:file "platform/netbsd")
     (:file "platform/aix")
     (:file "platform/solaris")
     (:file "toolchain/toolchain")
     (:file "toolchain/gnu")
     (:file "toolchain/msvc")
     (:file "toolchain/xlc")
     (:file "toolchain/jdk")
     (:file "toolchain/sbcl")
     (:file "language/language")
     (:file "language/c")
     (:file "language/cxx")
     (:file "language/perl")
     (:file "language/java")
     (:file "language/lisp")
     (:file "resolution")
     (:file "generator/generator")
     (:file "generator/ninja")
     (:file "generator/make")
     (:file "description")
     (:file "command-line")))))
