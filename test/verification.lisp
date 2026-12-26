;;;; Verification suite for lispmake.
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
  (:use #:common-lisp)
  (:local-nicknames (#:model #:lispmake.model)
                    (#:platform #:lispmake.platform)
                    (#:windows #:lispmake.platform.windows)
                    (#:toolchain #:lispmake.toolchain)
                    (#:jdk #:lispmake.toolchain.jdk)
                    (#:language #:lispmake.language)
                    (#:resolution #:lispmake.resolution)
                    (#:generator #:lispmake.generator)
                    (#:ninja #:lispmake.generator.ninja)
                    (#:make-gen #:lispmake.generator.make)
                    (#:description #:lispmake.description)
                    (#:cli #:lispmake.command-line)))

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
  (let* ((plat (platform:make-platform :windows))
         (gen (generator:generator-for :ninja plat))
         (output (with-output-to-string (stream)
                   (generator:emit-rule gen :compile stream)
                   (generator:emit-rule gen :image stream))))
    (assert-true (search "  description = Compiling $in" output)
                 "ninja compile rule description preserves $in")
    (assert-true (null (search "$$in" output))
                 "ninja compile rule description does not double-escape $in")
    (assert-true (search "  description = Writing $out" output)
                 "ninja image rule description preserves $out")))

;;; 2. Make generator: dollar signs in paths are escaped.

(defun verify-make-path-escaping ()
  (let* ((plat (platform:make-platform :windows))
         (gen (generator:generator-for :make plat))
         (edge (model:make-edge :rule :compile
                                :outputs (list "obj/a$b.o")
                                :inputs (list "../src/a$b.c")
                                :commands (list (list "gcc" "-c" "../src/a$b.c"
                                                      "-o" "obj/a$b.o"))
                                :depfile "obj/a$b.d"
                                :dependency-strategy :makefile-depfile))
         (graph (model:make-resolved-graph :rules (list :compile)
                                           :edges (list edge)
                                           :default-outputs (list "obj/a$b.o")
                                           :toolchain-identifications nil))
         (output (with-output-to-string (stream)
                   (generator:emit gen graph stream))))
    (assert-true (search "obj/a$$b.o: ../src/a$$b.c" output)
                 "make escapes dollar signs in outputs and inputs")
    (assert-true (search "-include obj/a$$b.d" output)
                 "make escapes dollar signs in depfiles")))

;;; 3. Windows command quoting and chaining.

(defun verify-windows-quoting ()
  (let ((plat (platform:make-platform :windows)))
    (assert-equal "plain" (platform:quote-command-word plat "plain")
                  "ordinary word is unquoted")
    (assert-equal "\"\"" (platform:quote-command-word plat "")
                  "empty word is quoted")
    (assert-equal "\"a b\"" (platform:quote-command-word plat "a b")
                  "word with space is quoted")
    (assert-equal "\"C:\\Program Files\\\\\""
                  (platform:quote-command-word plat "C:\\Program Files\\")
                  "trailing backslash before closing quote is doubled")
    (assert-equal "\"a\\\\\\\"b\""
                  (platform:quote-command-word plat "a\\\"b")
                  "backslash before embedded quote is doubled")
    (assert-equal "cmd /c \"\"C:/Program Files/javac.exe\" a && \"C:/Program Files/jar.exe\" \"out b.jar\"\""
                  (platform:chain-command
                   plat
                   (list (list "C:/Program Files/javac.exe" "a")
                         (list "C:/Program Files/jar.exe" "out b.jar"))
                   :through-interpreter t)
                  "chained Windows commands wrap in outer quotes for cmd /c")
    (assert-equal "\"C:/Program Files/javac.exe\" a"
                  (platform:chain-command
                   plat
                   (list (list "C:/Program Files/javac.exe" "a"))
                   :through-interpreter t)
                  "single Windows command does not wrap in cmd /c")))

;;; 4. Resolution: search-path post-order, link-libraries reverse post-order,
;;;    multi-file Lisp libraries, include-directory validation, POSIX link-file-name.

(defclass stub-toolchain (toolchain:toolchain)
  ((languages :initarg :languages :reader toolchain:toolchain-languages)
   (has-import-lib :initarg :has-import-lib :initform t :reader has-import-lib-p)))

(defmethod toolchain:toolchain-designation ((tc stub-toolchain)) :stub)
(defmethod toolchain:toolchain-identifications ((tc stub-toolchain)) nil)
(defmethod toolchain:import-library-file-name ((tc stub-toolchain) plat name)
  (when (has-import-lib-p tc)
    (platform:conventional-import-library-file-name plat name)))
(defmethod toolchain:render-compile-step ((tc stub-toolchain) step)
  (list (append (list "stub-compile" (model:compile-step-source step)
                      (model:compile-step-output step))
                (model:compile-step-search-path step))))

(defun verify-resolution-ordering ()
  (let* ((plat (platform:make-platform :windows))
         (tc (make-instance 'stub-toolchain :languages '(:c :lisp)))
         ;; Diamond: app -> (b, c), b -> d, c -> d.
         (d (description:declare-static-library "d" :language :c :sources '("d.c")))
         (b (description:declare-static-library "b" :language :c :sources '("b.c")
                                                :dependencies '("d")))
         (c (description:declare-static-library "c" :language :c :sources '("c.c")
                                                :dependencies '("d")))
         (app (description:declare-executable "app" :language :c :sources '("app.c")
                                              :dependencies '("b" "c")))
         (table (lispmake.resolution::target-table (list d b c app)))
         (produced (make-hash-table :test #'equal)))
    (setf (gethash "d" produced) '("d.fasl")
          (gethash "b" produced) '("b.fasl")
          (gethash "c" produced) '("c.fasl"))
    ;; Reverse post-order for C/C++ link libraries: dependents before dependencies.
    (assert-equal '("libb.a" "libc.a" "libd.a")
                  (lispmake.resolution::link-libraries app plat (list tc) table)
                  "diamond link-libraries places both B and C before D")
    ;; Post-order for search-path: dependencies before dependents.
    (assert-equal '("d.fasl" "b.fasl" "c.fasl")
                  (lispmake.resolution::search-path app table produced)
                  "diamond search-path places D before both B and C")
    ;; Multi-file Lisp library sequential fasl dependencies.
    (let* ((lisp-lib (description:declare-static-library
                      "mylib" :language :lisp
                      :sources '("src/pkg.lisp" "src/impl.lisp")))
           (lisp-table (lispmake.resolution::target-table (list lisp-lib)))
           (lisp-lang (language:make-language :lisp))
           (edges (lispmake.resolution::compiled-file-edges
                   lisp-lib lisp-lang plat tc "../" lisp-table produced)))
      (assert-equal 2 (length edges) "multi-file Lisp library emits two edges")
      (assert-equal '("../src/pkg.lisp")
                    (model:edge-inputs (first edges))
                    "first Lisp source has no intra-target fasl input")
      (assert-equal '("../src/impl.lisp" "obj/src/pkg.fasl")
                    (model:edge-inputs (second edges))
                    "second Lisp source depends on first source's fasl"))
    ;; POSIX shared library without separate import library.
    (let* ((posix-tc (make-instance 'stub-toolchain :languages '(:c)
                                    :has-import-lib nil))
           (shlib (description:declare-shared-library "foo" :language :c
                                                      :sources '("foo.c"))))
      (assert-equal "libfoo.dll"
                    (lispmake.resolution::link-file-name shlib posix-tc plat)
                    "link-file-name falls back to shared library when import library is nil"))))

(defun verify-include-directory-validation ()
  (let* ((plat (platform:make-platform :windows))
         (env (model:make-environment
               :project-root (truename ".")
               :build-directory "build"
               :platform plat
               :toolchain-designations '(:gcc)))
         (target (description:declare-executable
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
  (let* ((step (model:make-packaging-step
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
      (cli::parse-arguments '("--usage"))
    (declare (ignore print-graph build-dir project-dir gen))
    (assert-true show-usage "--usage sets show-usage without exiting"))
  (assert-error
   (cli::parse-arguments '("dir-one" "dir-two"))
   "second positional directory argument is rejected"))

;;; Run all checks.

(verify-ninja-rule-descriptions)
(verify-make-path-escaping)
(verify-windows-quoting)
(verify-resolution-ordering)
(verify-include-directory-validation)
(verify-jdk-manifest-wrapping)
(verify-cli-parsing)

(format t "~&Verification complete: ~D passed, ~D failed.~%" *passed* *failed*)
(sb-ext:exit :code (if (zerop *failed*) 0 1))
