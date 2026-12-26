;;;; The command line interface, and the orchestration of the three stages.

(in-package #:lispmake.command-line)

(defun main (arguments)
  "Run the interface over ARGUMENTS, a list of strings, and return an exit code."
  (handler-case
      (run arguments)
    (error (condition)
      (format *error-output* "lispmake: ~A~%" condition)
      1)))

(defun start-executable ()
  "Entry point of a saved image. The first element of the command line is the
program itself, so the interface receives what follows it."
  (sb-ext:exit :code (main (rest sb-ext:*posix-argv*))))

(defun run (arguments)
  (multiple-value-bind (print-graph build-directory project-directory
                        generator-designation show-usage)
      (parse-arguments arguments)
    (when show-usage
      (print-usage)
      (return-from run 0))
    (let* ((root (project-root project-directory))
           (project (describe-project root))
           (platform (destination-platform (project-platform project)))
           (environment (make-environment
                         :project-root root
                         :build-directory build-directory
                         :platform platform
                         :toolchain-designations (project-toolchains project)))
           (graph (resolve project environment)))
      (if print-graph
          (progn
            (write-resolved-graph graph *standard-output*)
            0)
          (emit-build-file graph environment
                           (generator-for generator-designation platform))))))

(defun destination-platform (designation)
  "Return the platform the artifacts are built for: the one the project names,
or the one the running image belongs to where the project names none. A
destination other than the host is refused until cross toolchains are supported."
  (let ((host (host-platform)))
    (if designation
        (let ((target (make-platform designation)))
          (unless (eq (platform-designation target) (platform-designation host))
            (error "The project names destination platform ~S, which differs from the host platform ~S; cross-platform builds are not yet supported."
                   (platform-designation target)
                   (platform-designation host)))
          target)
        host)))

(defun emit-build-file (graph environment generator)
  "Write the build file of GRAPH with GENERATOR, and return an exit code."
  (let* ((directory (merge-pathnames
                     (concatenate 'string
                                  (environment-build-directory environment)
                                  "/")
                     (environment-project-root environment)))
         (file (merge-pathnames (generator-file-name generator) directory)))
    (ensure-directories-exist directory)
    (ensure-output-directories graph directory)
    (write-support-files graph directory)
    (with-open-file (stream file
                            :direction :output
                            :if-exists :supersede
                            :if-does-not-exist :create)
      (emit generator graph stream))
    (format t "~&Wrote ~A~%" (namestring file))
    0))

(defun write-support-files (graph directory)
  "Write the files the graph decided on, so that every edge finds what it reads
already in place. A file is written only when its content would change: an
unchanged manifest must not make its artifact stale at every invocation."
  (dolist (edge (resolved-graph-edges graph))
    (dolist (file (edge-support-files edge))
      (write-support-file file directory))))

(defun write-support-file (file directory)
  (let* ((path (merge-pathnames (support-file-path file) directory))
         (content (support-file-content file)))
    (ensure-directories-exist path)
    (unless (and (probe-file path)
                 (string= (uiop:read-file-string path) content))
      (with-open-file (stream path
                              :direction :output
                              :if-exists :supersede
                              :if-does-not-exist :create)
        (write-string content stream)))))

(defun ensure-output-directories (graph directory)
  "Create the directories that hold the outputs of GRAPH. Ninja makes them
itself; Make does not, so the graph's own outputs say where they must exist."
  (dolist (edge (resolved-graph-edges graph))
    (dolist (output (edge-outputs edge))
      (let ((slash (position #\/ output :from-end t)))
        (when slash
          (ensure-directories-exist
           (merge-pathnames (subseq output 0 (1+ slash)) directory)))))))

(defun project-root (directory)
  "Return DIRECTORY as a directory pathname with its components resolved."
  (truename (concatenate 'string
                         directory
                         (if (and (plusp (length directory))
                                  (member (char directory (1- (length directory)))
                                          '(#\/ #\\)))
                             ""
                             "/"))))

(defun parse-arguments (arguments)
  "Return five values: whether the resolved graph is to be printed, the build
directory, the project directory, the generator designation, and whether the
usage message was requested."
  (let ((print-graph nil)
        (build-directory "build")
        (project-directory ".")
        (project-directory-given nil)
        (generator-designation :ninja)
        (show-usage nil))
    (loop while arguments
          do (let ((argument (pop arguments)))
               (cond ((string= argument "--print-resolved-graph")
                      (setf print-graph t))
                     ((string= argument "--build-directory")
                      (unless arguments
                        (error "The option --build-directory requires a directory."))
                      (setf build-directory (pop arguments)))
                     ((string= argument "--generator")
                      (unless arguments
                        (error "The option --generator requires a designation."))
                      (setf generator-designation
                            (intern (string-upcase (pop arguments)) :keyword)))
                     ((string= argument "--usage")
                      (setf show-usage t))
                     ((and (> (length argument) 1)
                           (char= (char argument 0) #\-))
                      (error "Unknown option ~A." argument))
                     (project-directory-given
                      (error "Unexpected argument ~A; only one project directory may be named."
                             argument))
                     (t
                      (setf project-directory argument
                            project-directory-given t)))))
    (values print-graph build-directory project-directory generator-designation
            show-usage)))

(defun version ()
  "The version of this tool, which must agree with the system definition."
  "0.1.0")

(defun print-usage ()
  (format t "~&lispmake ~A~%" (version))
  (format t "Usage: lispmake [OPTION]... [DIRECTORY]~%")
  (format t "~%")
  (format t "Read the build description in DIRECTORY (default: the current directory)~%")
  (format t "and write a build file for one executor.~%")
  (format t "~%")
  (format t "  --print-resolved-graph  write the resolved graph to standard output only~%")
  (format t "  --build-directory DIR   write the build file here, relative to the~%")
  (format t "                          project root (default: build)~%")
  (format t "  --generator NAME        write for the executor NAME: ninja (default),~%")
  (format t "                          or make~%")
  (format t "  --usage                 write this message~%"))
