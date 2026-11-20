;;;; The toolchain layer: the GNU family.
;;;;
;;;; The GNU Compiler Collection and LLVM clang accept the same option words
;;;; for the purposes of this milestone, so one class serves both and the
;;;; designation selects the driver.

(in-package #:lispmake.toolchain.gnu)

(defclass gnu-toolchain (toolchain)
  ((driver :initarg :driver :reader toolchain-driver)
   (identification :initarg :identification :reader toolchain-identification))
  (:documentation
   "One interrogated driver of the GNU family."))

(defmethod discover-toolchain ((designation (eql :gcc)))
  (interrogate "gcc"))

(defmethod discover-toolchain ((designation (eql :clang)))
  (interrogate "clang"))

(defun interrogate (driver)
  "Run DRIVER once, record its self-description, and return the toolchain."
  (make-instance 'gnu-toolchain
                 :driver driver
                 :identification (version-line driver)))

(defun version-line (driver)
  "Return the first line of DRIVER's self-description."
  (let ((output
          (handler-case
              (uiop:run-program (list driver "--version")
                                :output :string
                                :error-output :string
                                :ignore-error-status t)
            (error (condition)
              (error "The toolchain driver ~S could not be run: ~A"
                     driver condition)))))
    (first-line output)))

(defun first-line (text)
  (let ((end (or (position #\Newline text) (length text))))
    (string-trim '(#\Return #\Space)
                 (subseq text 0 end))))

(defmethod render-compile-step ((toolchain gnu-toolchain) (step compile-step))
  (append (list (toolchain-driver toolchain) "-c" (compile-step-source step))
          (include-directory-words (compile-step-include-directories step))
          (definition-words (compile-step-definitions step))
          (list "-o" (compile-step-output step))))

(defmethod render-link-step ((toolchain gnu-toolchain) (step link-step))
  (append (list (toolchain-driver toolchain))
          (link-step-objects step)
          (list "-o" (link-step-output step))))

(defun include-directory-words (directories)
  (mapcar (lambda (directory)
            (concatenate 'string "-I" directory))
          directories))

(defun definition-words (definitions)
  (mapcar (lambda (definition)
            (if (cdr definition)
                (format nil "-D~A=~A" (car definition) (cdr definition))
                (format nil "-D~A" (car definition))))
          definitions))
