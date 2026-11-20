;;;; The toolchain layer: the GNU family.
;;;;
;;;; The GNU Compiler Collection and LLVM clang accept the same option words
;;;; for the purposes of the current milestone, so one class serves both. The
;;;; designation selects the family, and the language selects the driver within
;;;; it, which is why a C++ build asks for g++ and not gcc.

(in-package #:lispmake.toolchain.gnu)

(defclass gnu-toolchain (toolchain)
  ((designation :initarg :designation :reader toolchain-designation)
   (drivers :initarg :drivers :reader toolchain-drivers)
   (identifications :initarg :identifications
                    :reader toolchain-identifications))
  (:documentation
   "One interrogated family of the GNU tradition."))

(defmethod discover-toolchain ((designation (eql :gcc)))
  (interrogate :gcc))

(defmethod discover-toolchain ((designation (eql :clang)))
  (interrogate :clang))

(defun drivers-of-designation (designation)
  "Return the driver program of each language for DESIGNATION."
  (case designation
    (:gcc '((:c . "gcc") (:cxx . "g++")))
    (:clang '((:c . "clang") (:cxx . "clang++")))
    (t nil)))

(defun interrogate (designation)
  "Run every driver DESIGNATION may call once, and record what each said."
  (let ((drivers (drivers-of-designation designation)))
    (unless drivers
      (error "The toolchain ~S names no driver." designation))
    (make-instance 'gnu-toolchain
                   :designation designation
                   :drivers drivers
                   :identifications
                   (loop for (language . driver) in drivers
                         collect (cons language (version-line driver))))))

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

(defmethod compile-driver ((toolchain gnu-toolchain) language)
  (or (cdr (assoc language (toolchain-drivers toolchain)))
      (error "The toolchain ~S compiles no language ~S."
             (toolchain-designation toolchain) language)))

(defmethod link-driver ((toolchain gnu-toolchain) language)
  (compile-driver toolchain language))

(defmethod render-compile-step ((toolchain gnu-toolchain) (step compile-step))
  (append (list (compile-driver toolchain (compile-step-language step))
                "-c"
                (compile-step-source step))
          (include-directory-words (compile-step-include-directories step))
          (definition-words (compile-step-definitions step))
          (dependency-words (compile-step-depfile step))
          (list "-o" (compile-step-output step))))

(defmethod render-link-step ((toolchain gnu-toolchain) (step link-step))
  (append (list (link-driver toolchain (link-step-language step)))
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

(defun dependency-words (depfile)
  "Ask the compiler for a dependency file, written to DEPFILE."
  (when depfile
    (list "-MMD" "-MF" depfile)))
