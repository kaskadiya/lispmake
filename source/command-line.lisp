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
  (multiple-value-bind (print-graph build-directory project-directory)
      (parse-arguments arguments)
    (let* ((root (project-root project-directory))
           (project (describe-project root))
           (environment (make-environment
                         :project-root root
                         :build-directory build-directory
                         :platform (host-platform)
                         :toolchain (discover-toolchain (project-toolchain project))))
           (graph (resolve project environment)))
      (if print-graph
          (progn
            (write-resolved-graph graph *standard-output*)
            0)
          (emit-build-file graph environment)))))

(defun emit-build-file (graph environment)
  "Write the build file of GRAPH into the build directory, and return an exit
code."
  (let* ((directory (merge-pathnames
                     (concatenate 'string
                                  (environment-build-directory environment)
                                  "/")
                     (environment-project-root environment)))
         (file (merge-pathnames "build.ninja" directory))
         (generator (make-instance 'ninja-generator
                                   :platform (environment-platform environment))))
    (ensure-directories-exist directory)
    (with-open-file (stream file
                            :direction :output
                            :if-exists :supersede
                            :if-does-not-exist :create)
      (emit generator graph stream))
    (format t "~&Wrote ~A~%" (namestring file))
    0))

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
  "Return three values: whether the resolved graph is to be printed, the build
directory, and the project directory."
  (let ((print-graph nil)
        (build-directory "build")
        (project-directory "."))
    (loop while arguments
          do (let ((argument (pop arguments)))
               (cond ((string= argument "--print-resolved-graph")
                      (setf print-graph t))
                     ((string= argument "--build-directory")
                      (unless arguments
                        (error "The option --build-directory requires a directory."))
                      (setf build-directory (pop arguments)))
                     ((string= argument "--usage")
                      (print-usage)
                      (sb-ext:exit :code 0))
                     ((and (> (length argument) 1)
                           (char= (char argument 0) #\-))
                      (error "Unknown option ~A." argument))
                     (t
                      (setf project-directory argument)))))
    (values print-graph build-directory project-directory)))

(defun print-usage ()
  (format t "~&Usage: lispmake [OPTION]... [DIRECTORY]~%")
  (format t "~%")
  (format t "Read the build description in DIRECTORY (default: the current directory)~%")
  (format t "and write a Ninja build file.~%")
  (format t "~%")
  (format t "  --print-resolved-graph  write the resolved graph to standard output only~%")
  (format t "  --build-directory DIR   write the build file here, relative to the~%")
  (format t "                          project root (default: build)~%")
  (format t "  --usage                 write this message~%"))
