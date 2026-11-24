;;;; The describing stage: the vocabulary of a build description, and the
;;;; reading of that description into a project value.

(in-package #:lispmake.description)

(defun declare-project (name &key (version "") platform toolchains build-targets)
  "Return the project value that NAME describes. PLATFORM names the destination
platform, and is required only when artifacts are built for a system other than
the one lispmake runs on. TOOLCHAINS names the compiler families the project
permits, one family each, and is required only when some build target translates
its sources."
  (check-type name string)
  (check-type version string)
  (check-type platform (or null keyword))
  (check-type toolchains list)
  (check-type build-targets list)
  (make-project :name name
                :version version
                :platform platform
                :toolchains toolchains
                :build-targets build-targets))

(defun declare-executable (name &key (language :c) sources include-directories
                                     definitions dependencies entry-point
                                     optimisation warnings standard)
  "Return an executable build target. DEPENDENCIES are the names of the library
build targets it consumes. ENTRY-POINT names where the program starts, for a
language that requires one and refuses to guess."
  (declare-build-target name :executable language sources include-directories
                        nil definitions nil dependencies entry-point nil
                        optimisation warnings standard))

(defun declare-static-library (name &key (language :c) sources include-directories
                                     public-include-directories
                                     definitions public-definitions
                                     dependencies optimisation warnings standard)
  "Return a static library build target, produced by collecting or translating
its sources. The public keys state what anything depending on this library must
be given, and they travel no further than the dependency reaches."
  (declare-build-target name :static-library language sources include-directories
                        public-include-directories definitions public-definitions
                        dependencies nil nil optimisation warnings standard))

(defun declare-shared-library (name &key (language :c) sources include-directories
                                     public-include-directories
                                     definitions public-definitions
                                     dependencies version
                                     optimisation warnings standard)
  "Return a shared library build target, produced by linking its objects.
VERSION is shown in the artifact's name where the platform has a way to show
one, and consumers still link the unversioned name."
  (declare-build-target name :shared-library language sources include-directories
                        public-include-directories definitions public-definitions
                        dependencies nil version optimisation warnings standard))

(defun declare-staged-target (name &key (language :perl) sources)
  "Return a build target whose product is its sources, copied beneath the build
directory at the paths they carry. This is what a language without a compiler
produces, and it takes no dependency."
  (declare-build-target name :staged language sources nil nil nil nil nil nil nil
                        nil nil nil))

(defun declare-build-target (name kind language sources include-directories
                                  public-include-directories definitions
                                  public-definitions dependencies entry-point
                                  version optimisation warnings standard)
  "Return a build target of KIND. SOURCES are paths relative to the project
root; DEPENDENCIES are names of library build targets of the same project."
  (check-type name string)
  (check-type sources list)
  (check-type dependencies list)
  (check-type entry-point (or null string))
  (check-type version (or null string))
  (make-build-target :name name
                     :kind kind
                     :language language
                     :sources sources
                     :include-directories include-directories
                     :public-include-directories public-include-directories
                     :definitions definitions
                     :public-definitions public-definitions
                     :dependencies dependencies
                     :entry-point entry-point
                     :version version
                     :requests (requests-of optimisation warnings standard)))

(defun requests-of (optimisation warnings standard)
  "Return the neutral compiler requests a declaration names, in a fixed order so
that two equivalent descriptions produce the same words."
  (remove nil
          (list (when optimisation (cons :optimisation optimisation))
                (when warnings (cons :warnings warnings))
                (when standard (cons :standard standard)))))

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
