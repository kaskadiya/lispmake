;;;; The toolchain layer: Steel Bank Common Lisp.
;;;;
;;;; This family is not a compiler driver in the C sense. One program compiles a
;;;; source to a fasl, loads fasls, and writes an executable image from the image
;;;; it is itself running in; so a program is produced by loading what was
;;;; compiled and dumping the result, and the runner is the compiler.
;;;;
;;;; Each step is one invocation whose forms run in order, because a Lisp source
;;;; that defines a package must be loaded before a later source can be read in
;;;; that package. Nothing is deferred to a script file: the words are the whole
;;;; command.

(in-package #:lispmake.toolchain.sbcl)

(defclass sbcl-toolchain (toolchain)
  ((program :initarg :program :reader sbcl-program)
   (identifications :initarg :identifications
                    :reader toolchain-identifications))
  (:documentation
   "One interrogated SBCL: the compiler, the loader, and the dumper of images."))

(defmethod discover-toolchain ((designation (eql :sbcl)))
  (interrogate))

(defmethod toolchain-designation ((toolchain sbcl-toolchain))
  :sbcl)

(defmethod toolchain-languages ((toolchain sbcl-toolchain))
  '(:lisp))

(defmethod compile-driver ((toolchain sbcl-toolchain) language)
  (if (eq language :lisp)
      (sbcl-program toolchain)
      (error "The toolchain ~S compiles no language ~S."
             (toolchain-designation toolchain) language)))

(defun interrogate ()
  (let* ((program "sbcl")
         (line (self-description program)))
    (make-instance 'sbcl-toolchain
                   :program program
                   :identifications (list (cons :lisp line)))))

(defun self-description (program)
  (let ((output (handler-case
                    (uiop:run-program (list program "--version")
                                      :output :string
                                      :error-output :output
                                      :ignore-error-status t)
                  (error (condition)
                    (error "The Lisp implementation ~S could not be run: ~A"
                           program condition)))))
    (first-line output)))

(defun first-line (text)
  (let ((end (or (position #\Newline text) (length text))))
    (string-trim '(#\Return #\Space)
                 (subseq text 0 end))))

(defmethod render-compile-step ((toolchain sbcl-toolchain) (step compile-step))
  "Load what the source depends on before compiling it, since a source that uses
another package must be able to read it."
  (list
   (append (invocation-words toolchain)
           (loading-forms (compile-step-search-path step))
           (list "--eval"
                 (compilation-form (compile-step-source step)
                                   (compile-step-output step))))))

(defmethod render-image-step ((toolchain sbcl-toolchain) (step image-step))
  "Load what the program depends on, then compile each of its own sources and
load it at once, in the order the sources are given, and write the image the
loaded forms now inhabit."
  (list
   (append (invocation-words toolchain)
           (loading-forms (image-step-search-path step))
           (loop for source in (image-step-sources step)
                 for intermediate in (image-step-intermediates step)
                 append (list "--eval" (compilation-form source intermediate)
                              "--eval" (loading-form intermediate)))
           (list "--eval"
                 (image-form (image-step-output step)
                             (image-step-entry-point step))))))

(defun loading-forms (files)
  (loop for file in files
        append (list "--eval" (loading-form file))))

(defun invocation-words (toolchain)
  "The words that start a Lisp that reads no user's initialisation file, asks no
question, and ends when its forms are done."
  (list (sbcl-program toolchain)
        "--noinform"
        "--non-interactive"
        "--no-userinit"))

(defun compilation-form (source output)
  "A file that fails to compile stops the invocation, rather than leaving the
step to be judged by an older fasl."
  (format nil "(unless (compile-file ~S :output-file ~S) (sb-ext:exit :code 1))"
          source output))

(defun loading-form (intermediate)
  (format nil "(load ~S)" intermediate))

(defun image-form (output entry-point)
  (format nil "(sb-ext:save-lisp-and-die ~S :executable t~@[ :toplevel ~A~])"
          output (entry-point-form entry-point)))

(defun entry-point-form (entry-point)
  "Name the function the image starts at. The symbol is read when the image is
written, and the function it names travels with the image."
  (when entry-point
    (format nil "(symbol-function (read-from-string ~S))" entry-point)))
