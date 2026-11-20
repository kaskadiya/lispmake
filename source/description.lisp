;;;; The describing stage: the vocabulary of a build description, and the
;;;; reading of that description into a project value.

(in-package #:lispmake.description)

(defun declare-project (name &key (version "") (toolchain :gcc) build-targets)
  "Return the project value that NAME describes."
  (check-type name string)
  (check-type version string)
  (check-type build-targets list)
  (make-project :name name
                :version version
                :toolchain toolchain
                :build-targets build-targets))

(defun declare-executable (name &key (language :c) sources include-directories
                                     definitions)
  "Return an executable build target, to be listed among a project's build
targets. SOURCES are paths relative to the project root."
  (check-type name string)
  (check-type sources list)
  (make-build-target :name name
                     :kind :executable
                     :language language
                     :sources sources
                     :include-directories include-directories
                     :definitions definitions))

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
