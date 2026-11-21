;;;; The describing stage: the vocabulary of a build description, and the
;;;; reading of that description into a project value.

(in-package #:lispmake.description)

(defun declare-project (name &key (version "") (toolchain nil) build-targets)
  "Return the project value that NAME describes. TOOLCHAIN names the compiler
family, and is required only when some build target translates its sources."
  (check-type name string)
  (check-type version string)
  (check-type toolchain (or null keyword))
  (check-type build-targets list)
  (make-project :name name
                :version version
                :toolchain toolchain
                :build-targets build-targets))

(defun declare-executable (name &key (language :c) sources include-directories
                                     definitions dependencies)
  "Return an executable build target. DEPENDENCIES are the names of the library
build targets it links against."
  (declare-build-target name :executable language sources include-directories
                        definitions dependencies))

(defun declare-static-library (name &key (language :c) sources include-directories
                                     definitions dependencies)
  "Return a static library build target, produced by archiving its objects."
  (declare-build-target name :static-library language sources include-directories
                        definitions dependencies))

(defun declare-shared-library (name &key (language :c) sources include-directories
                                     definitions dependencies)
  "Return a shared library build target, produced by linking its objects."
  (declare-build-target name :shared-library language sources include-directories
                        definitions dependencies))

(defun declare-staged-target (name &key (language :perl) sources)
  "Return a build target whose product is its sources, copied beneath the build
directory at the paths they carry. This is what a language without a compiler
produces, and it takes no dependency."
  (declare-build-target name :staged language sources nil nil nil))

(defun declare-build-target (name kind language sources include-directories
                                  definitions dependencies)
  "Return a build target of KIND. SOURCES are paths relative to the project
root; DEPENDENCIES are names of library build targets of the same project."
  (check-type name string)
  (check-type sources list)
  (check-type dependencies list)
  (make-build-target :name name
                     :kind kind
                     :language language
                     :sources sources
                     :include-directories include-directories
                     :definitions definitions
                     :dependencies dependencies))

(defun definition (name &optional value)
  "Return a compiler definition: NAME, with an optional VALUE."
  (check-type name string)
  (when value
    (check-type value string))
  (cons name value))

(defun describe-project (directory)
  "Read and evaluate the build description in DIRECTORY, and return the project
value it evaluates to. The last form of the file supplies that value."
  (let ((file (merge-pathnames "lispmake.lisp" directory)))
    (unless (probe-file file)
      (error "No build description at ~A." (namestring file)))
    (let ((value nil)
          (*package* (find-package '#:lispmake-user))
          (*read-eval* nil))
      (with-open-file (stream file :direction :input)
        (loop for form = (read stream nil :eof)
              until (eq form :eof)
              do (setf value (eval form))))
      (unless (project-p value)
        (error "The build description at ~A does not evaluate to a project."
               (namestring file)))
      value)))
