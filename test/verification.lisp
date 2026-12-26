;;;; Verification suite for lispmake.
;;;;
;;;; Written in portable ANSI Common Lisp (no implementation-specific
;;;; extensions, no :local-nicknames) so that it runs on SBCL, ECL, and CLISP.
;;;;
;;;; Invoke from the repository root:
;;;;   sbcl --noinform --no-userinit --script test/verification.lisp

(require :asdf)

(let* ((script (or *load-truename* *compile-file-truename*))
       (script-directory (make-pathname :name nil :type nil :defaults script))
       (root (truename (merge-pathnames "../" script-directory))))
  (let ((*standard-output* (make-broadcast-stream)))
    (asdf:load-asd (merge-pathnames "lispmake.asd" root))
    (asdf:load-system :lispmake)))

(defpackage #:lispmake.verification
  (:use #:common-lisp))

(in-package #:lispmake.verification)

(defvar *passed* 0)
(defvar *failed* 0)

(defmacro assert-equal (expected actual description)
  `(let ((expected-value ,expected)
         (actual-value ,actual))
     (if (equal expected-value actual-value)
         (incf *passed*)
         (progn
           (incf *failed*)
           (format *error-output* "FAIL: ~A~%  expected: ~S~%  actual:   ~S~%"
                   ,description expected-value actual-value)))))

(defmacro assert-true (form description)
  `(if ,form
       (incf *passed*)
       (progn
         (incf *failed*)
         (format *error-output* "FAIL: ~A~%" ,description))))

(defmacro assert-error (form description)
  `(let ((signaled nil))
     (handler-case
         (progn ,form)
       (error () (setf signaled t)))
     (if signaled
         (incf *passed*)
         (progn
           (incf *failed*)
           (format *error-output* "FAIL: ~A (expected an error, none signaled)~%"
                   ,description)))))

;;; 1. Ninja generator: rule descriptions keep Ninja variables unescaped.

(defun verify-ninja-rule-descriptions ()
  (let* ((plat (lispmake.platform:make-platform :windows))
         (gen (lispmake.generator:generator-for :ninja plat))
         (output (with-output-to-string (stream)
                   (lispmake.generator:emit-rule gen :compile stream)
                   (lispmake.generator:emit-rule gen :image stream))))
    (assert-true (search "  description = Compiling $in" output)
                 "ninja compile rule description preserves $in")
    (assert-true (null (search "$$in" output))
                 "ninja compile rule description does not double-escape $in")
    (assert-true (search "  description = Writing $out" output)
                 "ninja image rule description preserves $out")))

;;; 2. Make generator: dollar signs in paths are escaped.

(defun verify-make-path-escaping ()
  (let* ((plat (lispmake.platform:make-platform :windows))
         (gen (lispmake.generator:generator-for :make plat))
         (edge (lispmake.model:make-edge :rule :compile
                                         :outputs (list "obj/a$b.o")
                                         :inputs (list "../src/a$b.c")
                                         :commands (list (list "gcc" "-c" "../src/a$b.c"
                                                               "-o" "obj/a$b.o"))
                                         :depfile "obj/a$b.d"
                                         :dependency-strategy :makefile-depfile))
         (graph (lispmake.model:make-resolved-graph :rules (list :compile)
                                                    :edges (list edge)
                                                    :default-outputs (list "obj/a$b.o")
                                                    :toolchain-identifications nil))
         (output (with-output-to-string (stream)
                   (lispmake.generator:emit gen graph stream))))
    (assert-true (search "obj/a$$b.o: ../src/a$$b.c" output)
                 "make escapes dollar signs in outputs and inputs")
    (assert-true (search "-include obj/a$$b.d" output)
                 "make escapes dollar signs in depfiles")))

;;; 3. Windows command quoting and chaining.

(defun verify-windows-quoting ()
  (let ((plat (lispmake.platform:make-platform :windows)))
    (assert-equal "plain" (lispmake.platform:quote-command-word plat "plain")
                  "ordinary word is unquoted")
    (assert-equal "\"\"" (lispmake.platform:quote-command-word plat "")
                  "empty word is quoted")
    (assert-equal "\"a b\"" (lispmake.platform:quote-command-word plat "a b")
                  "word with space is quoted")
    (assert-equal "\"C:\\Program Files\\\\\""
                  (lispmake.platform:quote-command-word plat "C:\\Program Files\\")
                  "trailing backslash before closing quote is doubled")
    (assert-equal "\"a\\\\\\\"b\""
                  (lispmake.platform:quote-command-word plat "a\\\"b")
                  "backslash before embedded quote is doubled")
    (assert-equal "cmd /c \"\"C:/Program Files/javac.exe\" a && \"C:/Program Files/jar.exe\" \"out b.jar\"\""
                  (lispmake.platform:chain-command
                   plat
                   (list (list "C:/Program Files/javac.exe" "a")
                         (list "C:/Program Files/jar.exe" "out b.jar"))
                   :through-interpreter t)
                  "chained Windows commands wrap in outer quotes for cmd /c")
    (assert-equal "\"C:/Program Files/javac.exe\" a"
                  (lispmake.platform:chain-command
                   plat
                   (list (list "C:/Program Files/javac.exe" "a"))
                   :through-interpreter t)
                  "single Windows command does not wrap in cmd /c")))

;;; 4. Resolution: search-path post-order, link-libraries reverse post-order,
;;;    multi-file Lisp libraries, include-directory validation, POSIX link-file-name.

(defclass stub-toolchain (lispmake.toolchain:toolchain)
  ((languages :initarg :languages :reader lispmake.toolchain:toolchain-languages)
   (has-import-lib :initarg :has-import-lib :initform t :reader has-import-lib-p)))

(defmethod lispmake.toolchain:toolchain-designation ((tc stub-toolchain)) :stub)
(defmethod lispmake.toolchain:toolchain-identifications ((tc stub-toolchain)) nil)
(defmethod lispmake.toolchain:import-library-file-name ((tc stub-toolchain) plat name)
  (when (has-import-lib-p tc)
    (lispmake.platform:conventional-import-library-file-name plat name)))
(defmethod lispmake.toolchain:render-compile-step ((tc stub-toolchain) step)
  (list (append (list "stub-compile" (lispmake.model:compile-step-source step)
                      (lispmake.model:compile-step-output step))
                (lispmake.model:compile-step-search-path step))))

(defun verify-resolution-ordering ()
  (let* ((plat (lispmake.platform:make-platform :windows))
         (tc (make-instance 'stub-toolchain :languages '(:c :lisp)))
         (d (lispmake.description:declare-static-library "d" :language :c :sources '("d.c")))
         (b (lispmake.description:declare-static-library "b" :language :c :sources '("b.c")
                                                         :dependencies '("d")))
         (c (lispmake.description:declare-static-library "c" :language :c :sources '("c.c")
                                                         :dependencies '("d")))
         (app (lispmake.description:declare-executable "app" :language :c :sources '("app.c")
                                                       :dependencies '("b" "c")))
         (table (lispmake.resolution::target-table (list d b c app)))
         (produced (make-hash-table :test #'equal)))
    (setf (gethash "d" produced) '("d.fasl")
          (gethash "b" produced) '("b.fasl")
          (gethash "c" produced) '("c.fasl"))
    (assert-equal '("libb.a" "libc.a" "libd.a")
                  (lispmake.resolution::link-libraries app plat (list tc) table)
                  "diamond link-libraries places both B and C before D")
    (assert-equal '("d.fasl" "b.fasl" "c.fasl")
                  (lispmake.resolution::search-path app table produced)
                  "diamond search-path places D before both B and C")
    (let* ((lisp-lib (lispmake.description:declare-static-library
                      "mylib" :language :lisp
                      :sources '("src/pkg.lisp" "src/impl.lisp")))
           (lisp-table (lispmake.resolution::target-table (list lisp-lib)))
           (lisp-lang (lispmake.language:make-language :lisp))
           (edges (lispmake.resolution::compiled-file-edges
                   lisp-lib lisp-lang plat tc "../" lisp-table produced)))
      (assert-equal 2 (length edges) "multi-file Lisp library emits two edges")
      (assert-equal '("../src/pkg.lisp")
                    (lispmake.model:edge-inputs (first edges))
                    "first Lisp source has no intra-target fasl input")
      (assert-equal '("../src/impl.lisp" "obj/src/pkg.fasl")
                    (lispmake.model:edge-inputs (second edges))
                    "second Lisp source depends on first source's fasl"))
    (let* ((posix-tc (make-instance 'stub-toolchain :languages '(:c)
                                    :has-import-lib nil))
           (shlib (lispmake.description:declare-shared-library "foo" :language :c
                                                               :sources '("foo.c"))))
      (assert-equal "libfoo.dll"
                    (lispmake.resolution::link-file-name shlib posix-tc plat)
                    "link-file-name falls back to shared library when import library is nil"))))

(defun verify-include-directory-validation ()
  (let* ((plat (lispmake.platform:make-platform :windows))
         (env (lispmake.model:make-environment
               :project-root (truename ".")
               :build-directory "build"
               :platform plat
               :toolchain-designations '(:gcc)))
         (target (lispmake.description:declare-executable
                  "bad" :language :c
                  :sources '("example/announcement/source/main.c")
                  :include-directories '("../outside")))
         (table (lispmake.resolution::target-table (list target)))
         (produced (make-hash-table :test #'equal)))
    (assert-error
     (lispmake.resolution::resolve-build-target
      target env plat nil "../" table produced)
     "climbing include directory is rejected")))

;;; 5. JDK manifest 72-character line wrapping.

(defun verify-jdk-manifest-wrapping ()
  (let* ((step (lispmake.model:make-packaging-step
                :sources '("A.java")
                :class-root "classes/app"
                :output "app.jar"
                :entry-point "example.Main"
                :search-path (list "very-long-library-name-one.jar"
                                   "very-long-library-name-two.jar"
                                   "very-long-library-name-three.jar")))
         (content (lispmake.toolchain.jdk::manifest-content step))
         (lines (uiop:split-string content :separator '(#\Newline))))
    (assert-true (every (lambda (line)
                          (<= (length (string-right-trim '(#\Return) line)) 72))
                        lines)
                 "every manifest line is at most 72 characters")
    (assert-true (search (format nil "~C~C " #\Return #\Newline) content)
                 "long Class-Path line wraps with CRLF + space continuation")))

;;; 6. Command-line argument parsing.

(defun verify-cli-parsing ()
  (multiple-value-bind (print-graph build-dir project-dir gen show-usage)
      (lispmake.command-line::parse-arguments '("--usage"))
    (declare (ignore print-graph build-dir project-dir gen))
    (assert-true show-usage "--usage sets show-usage without exiting"))
  (assert-error
   (lispmake.command-line::parse-arguments '("dir-one" "dir-two"))
   "second positional directory argument is rejected"))

;;; 7. POSIX platform modules, quoting, and ELF shared library support.

(defun verify-posix-platforms ()
  (let ((linux (lispmake.platform:make-platform :linux))
        (netbsd (lispmake.platform:make-platform :netbsd))
        (solaris (lispmake.platform:make-platform :solaris))
        (aix (lispmake.platform:make-platform :aix)))
    (assert-equal :linux (lispmake.platform:platform-designation linux) "linux designation")
    (assert-equal :netbsd (lispmake.platform:platform-designation netbsd) "netbsd designation")
    (assert-equal :solaris (lispmake.platform:platform-designation solaris) "solaris designation")
    (assert-equal :aix (lispmake.platform:platform-designation aix) "aix designation")
    (assert-equal "hello" (lispmake.platform:executable-file-name linux "hello")
                  "POSIX executable has no suffix")
    (assert-equal "libfoo.a" (lispmake.platform:conventional-static-library-file-name linux "foo")
                  "POSIX static library name")
    (assert-equal "libfoo.so" (lispmake.platform:conventional-shared-library-file-name linux "foo")
                  "POSIX shared library name")
    (assert-equal "libfoo.so.1"
                  (lispmake.platform:conventional-versioned-shared-library-file-name linux "foo" "1")
                  "POSIX versioned shared library name")
    (assert-equal nil (lispmake.platform:conventional-import-library-file-name linux "foo")
                  "POSIX has no separate import library")
    (assert-equal ":" (lispmake.platform:path-separator linux) "POSIX path separator")
    (assert-equal '("cp" "a" "b") (lispmake.platform:copy-command-words linux "a" "b")
                  "POSIX copy command")
    (assert-true (lispmake.platform:position-independent-code-required-p linux)
                 "POSIX requires PIC for shared libraries")
    (assert-equal "libfoo.so.1" (lispmake.platform:shared-library-soname linux "foo" "1")
                  "Linux versioned soname")
    (assert-equal "$ORIGIN" (lispmake.platform:shared-library-rpath linux)
                  "Linux rpath is $ORIGIN")
    (assert-equal nil (lispmake.platform:position-independent-code-required-p aix)
                  "AIX XCOFF requires no -fPIC option")
    (assert-equal nil (lispmake.platform:shared-library-soname aix "foo" "1")
                  "AIX records no ELF soname")
    (assert-equal nil (lispmake.platform:shared-library-rpath aix)
                  "AIX records no ELF rpath")))

(defun verify-posix-quoting-and-rpath ()
  (let* ((linux (lispmake.platform:make-platform :linux))
         (ninja-gen (lispmake.generator:generator-for :ninja linux))
         (make-gen (lispmake.generator:generator-for :make linux)))
    (assert-equal "plain" (lispmake.platform:quote-command-word linux "plain")
                  "POSIX ordinary word is unquoted")
    (assert-equal "''" (lispmake.platform:quote-command-word linux "")
                  "POSIX empty word is single-quoted")
    (assert-equal "'-Wl,-rpath,$ORIGIN'"
                  (lispmake.platform:quote-command-word linux "-Wl,-rpath,$ORIGIN")
                  "POSIX quotes $ORIGIN in single quotes")
    (assert-equal "'it'\\''s'" (lispmake.platform:quote-command-word linux "it's")
                  "POSIX escapes embedded single quote")
    (assert-equal "javac a && jar b"
                  (lispmake.platform:chain-command linux '(("javac" "a") ("jar" "b"))
                                                   :through-interpreter t)
                  "POSIX chain-command joins with && without cmd /c")
    (let* ((edge (lispmake.model:make-edge :rule :link
                                           :outputs '("depart")
                                           :inputs '("obj/main.o" "libfarewell.so.1")
                                           :commands '(("g++" "obj/main.o" "libfarewell.so.1"
                                                        "-Wl,-rpath,$ORIGIN" "-o" "depart"))))
           (ninja-out (with-output-to-string (s)
                        (lispmake.generator:emit-edge ninja-gen edge s)))
           (make-out (with-output-to-string (s)
                       (lispmake.generator:emit-edge make-gen edge s))))
      (assert-true (search "'-Wl,-rpath,$$ORIGIN'" ninja-out)
                   "Ninja escapes $ORIGIN inside POSIX single quotes")
      (assert-true (search "'-Wl,-rpath,$$ORIGIN'" make-out)
                   "Make escapes $ORIGIN inside POSIX single quotes"))))

(defun verify-posix-gnu-flags ()
  (let* ((gnu (make-instance 'lispmake.toolchain.gnu:gnu-toolchain
                             :designation :gcc
                             :drivers '((:c . "gcc") (:cxx . "g++"))
                             :archiver "ar"
                             :triple "x86_64-pc-linux-gnu"
                             :abi :gnu
                             :identifications nil))
         (cstep (lispmake.model:make-compile-step
                 :source "../src/lib.c"
                 :output "obj/src/lib.o"
                 :language :c
                 :position-independent t))
         (lstep (lispmake.model:make-link-step
                 :objects '("obj/src/lib.o")
                 :libraries nil
                 :output "libfoo.so.1"
                 :language :c
                 :kind :shared-library
                 :soname "libfoo.so.1"
                 :rpath "$ORIGIN"))
         (compile-cmd (first (lispmake.toolchain:render-compile-step gnu cstep)))
         (link-cmd (first (lispmake.toolchain:render-link-step gnu lstep))))
    (assert-true (member "-fPIC" compile-cmd :test #'string=)
                 "GNU compile step includes -fPIC when position-independent is true")
    (assert-true (member "-Wl,-soname,libfoo.so.1" link-cmd :test #'string=)
                 "GNU link step includes -Wl,-soname")
    (assert-true (member "-Wl,-rpath,$ORIGIN" link-cmd :test #'string=)
                 "GNU link step includes -Wl,-rpath,$ORIGIN")))

;;; 8. IBM XL C/C++ (:xlc) toolchain and AIX 4.3 Makefile emission.

(defun verify-xlc-toolchain ()
  (let* ((aix (lispmake.platform:make-platform :aix))
         (xlc (make-instance 'lispmake.toolchain.xlc:xlc-toolchain
                             :drivers '((:c . "xlc") (:cxx . "xlC"))
                             :archiver "ar"
                             :identifications '((:c . "IBM XL C 4.4")
                                                (:cxx . "VisualAge C++ 4.0")
                                                (:archive . "ar"))))
         (c-step (lispmake.model:make-compile-step
                  :source "../src/main.c"
                  :output "obj/src/main.o"
                  :language :c
                  :include-directories '("../include")
                  :definitions '(("AIX_BUILD" . "1"))
                  :requests '((:optimisation . :size)
                              (:warnings . :errors)
                              (:standard . :c89))))
         (c-shlib-step (lispmake.model:make-link-step
                        :objects '("obj/src/msg.o")
                        :libraries nil
                        :output "libmsg.so"
                        :language :c
                        :kind :shared-library))
         (cxx-shlib-step (lispmake.model:make-link-step
                          :objects '("obj/src/lib.o")
                          :libraries '("libbase.a")
                          :output "libfarewell.so.1"
                          :language :cxx
                          :kind :shared-library))
         (exe-step (lispmake.model:make-link-step
                    :objects '("obj/src/main.o")
                    :libraries '("libfarewell.so.1")
                    :output "depart"
                    :language :cxx
                    :kind :executable))
         (archive-step (lispmake.model:make-archive-step
                        :objects '("obj/src/a.o")
                        :output "libbase.a"))
         (c-cmd (first (lispmake.toolchain:render-compile-step xlc c-step)))
         (c-shlib-cmd (first (lispmake.toolchain:render-link-step xlc c-shlib-step)))
         (link-cmd (first (lispmake.toolchain:render-link-step xlc cxx-shlib-step)))
         (exe-cmd (first (lispmake.toolchain:render-link-step xlc exe-step)))
         (ar-cmd (first (lispmake.toolchain:render-archive-step xlc archive-step))))
    (assert-equal :xlc (lispmake.toolchain:toolchain-designation xlc) "xlc designation")
    (assert-equal :none (lispmake.toolchain:dependency-strategy xlc :c)
                  "xlc on AIX 4.3 reports :none dependency strategy")
    (assert-equal '("xlc" "-O2" "-qcompact" "-qinfo=all" "-qhalt=w"
                    "-qlanglvl=ansi" "-c" "../src/main.c" "-I../include"
                    "-DAIX_BUILD=1" "-o" "obj/src/main.o")
                  c-cmd
                  "xlc renders C compile step with IBM XL C options")
    (assert-equal '("ld" "-G" "-bexpall" "-bnoentry" "-lc"
                    "-o" "libmsg.so" "obj/src/msg.o")
                  c-shlib-cmd
                  "xlc renders C shared library link step with ld -G -bexpall -bnoentry -lc")
    (assert-equal '("makeC++SharedLib" "-p" "0" "-o" "libfarewell.so.1"
                    "obj/src/lib.o" "libbase.a")
                  link-cmd
                  "xlc renders C++ shared library link step with makeC++SharedLib -p 0")
    (assert-equal '("xlC" "-brtl" "-blibpath:.:/usr/ibmcxx/lib:/usr/lib:/lib"
                    "obj/src/main.o" "libfarewell.so.1" "-o" "depart")
                  exe-cmd
                  "xlc renders executable link step with -brtl and -blibpath")
    (assert-equal '("ar" "rcs" "libbase.a" "obj/src/a.o")
                  ar-cmd
                  "xlc renders archive step with ar rcs")
    (assert-error
     (lispmake.toolchain:render-compile-step
      xlc (lispmake.model:make-compile-step :source "x.c" :output "x.o" :language :c
                                            :requests '((:standard . :c17))))
     "xlc refuses C17 on AIX 4.3")
    (assert-error
     (lispmake.toolchain:render-compile-step
      xlc (lispmake.model:make-compile-step :source "x.cpp" :output "x.o" :language :cxx
                                            :requests '((:standard . :cxx17))))
     "xlc refuses C++17 on AIX 4.3")
    ;; Verify POSIX Makefile emission for AIX 4.3 announcement-aix project.
    (let* ((project (lispmake.description:describe-project
                     (truename "example/announcement-aix/")))
           (env (lispmake.model:make-environment
                 :project-root (truename "example/announcement-aix/")
                 :build-directory "build"
                 :platform aix
                 :toolchain-designations '(:xlc)))
           (targets (lispmake.model:project-build-targets project))
           (table (lispmake.resolution::target-table targets))
           (ordered (lispmake.resolution::order-build-targets targets table))
           (produced (make-hash-table :test #'equal))
           (edges '()))
      (dolist (bt ordered)
        (let ((bt-edges (lispmake.resolution::resolve-build-target
                         bt env aix (list xlc) "../" table produced)))
          (setf (gethash (lispmake.model:build-target-name bt) produced)
                (loop for edge in bt-edges
                      append (lispmake.model:edge-outputs edge)))
          (setf edges (append edges bt-edges))))
      (let* ((graph (lispmake.model:make-resolved-graph
                     :rules (lispmake.resolution::rule-names edges)
                     :edges (append edges (list (lispmake.resolution::aggregate-edge edges)))
                     :default-outputs '("all")
                     :toolchain-identifications (lispmake.toolchain:toolchain-identifications xlc)))
             (makefile (with-output-to-string (s)
                         (lispmake.generator:emit
                          (lispmake.generator:generator-for :make aix) graph s))))
        (assert-true (search "libfarewell.so.1: obj/source/farewell.o" makefile)
                     "AIX Makefile emits versioned shared library target")
        (assert-true (search "makeC++SharedLib -p 0 -o libfarewell.so.1 obj/source/farewell.o" makefile)
                     "AIX Makefile links C++ shared library with makeC++SharedLib -p 0")
        (assert-true (search "xlC -brtl -blibpath:.:/usr/ibmcxx/lib:/usr/lib:/lib obj/source/farewell_main.o libfarewell.so.1 -o depart" makefile)
                     "AIX Makefile links executable with xlC -brtl and -blibpath")
        (assert-true (null (search "-fPIC" makefile))
                     "AIX Makefile omits -fPIC")
        (assert-true (null (search "-include" makefile))
                     "AIX Makefile omits -include when dependency strategy is :none")))))

;;; Run all checks.

(verify-ninja-rule-descriptions)
(verify-make-path-escaping)
(verify-windows-quoting)
(verify-resolution-ordering)
(verify-include-directory-validation)
(verify-jdk-manifest-wrapping)
(verify-cli-parsing)
(verify-posix-platforms)
(verify-posix-quoting-and-rpath)
(verify-posix-gnu-flags)
(verify-xlc-toolchain)

(format t "~&Verification complete: ~D passed, ~D failed.~%" *passed* *failed*)
(uiop:quit (if (zerop *failed*) 0 1))
