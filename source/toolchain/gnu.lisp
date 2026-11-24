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
   (archiver :initarg :archiver :reader archiver-program)
   (identifications :initarg :identifications
                    :reader toolchain-identifications))
  (:documentation
   "One interrogated family of the GNU tradition."))

(defmethod discover-toolchain ((designation (eql :gcc)))
  (interrogate :gcc))

(defmethod discover-toolchain ((designation (eql :clang)))
  (interrogate :clang))

(defun drivers-of-designation (designation)
  "Return the compiler and linker program of each language for DESIGNATION."
  (case designation
    (:gcc '((:c . "gcc") (:cxx . "g++")))
    (:clang '((:c . "clang") (:cxx . "clang++")))
    (t nil)))

(defun archiver-of-designation (designation)
  "Return the archiver of DESIGNATION. The LLVM family keeps its own."
  (case designation
    (:gcc "ar")
    (:clang "llvm-ar")
    (t nil)))

(defun interrogate (designation)
  "Run every program DESIGNATION may call once, and record what each said."
  (let ((drivers (drivers-of-designation designation))
        (archiver (archiver-of-designation designation)))
    (unless drivers
      (error "The toolchain ~S names no driver." designation))
    (make-instance 'gnu-toolchain
                   :designation designation
                   :drivers drivers
                   :archiver archiver
                   :identifications
                   (append
                    (loop for (language . driver) in drivers
                          collect (cons language (version-line driver)))
                    (list (cons :archive (version-line archiver)))))))

(defun version-line (driver)
  "Return the first line of DRIVER's self-description."
  (let ((output
          (handler-case
              (uiop:run-program (list driver "--version")
                                :output :string
                                :error-output :output
                                :ignore-error-status t)
            (error (condition)
              (error "The toolchain driver ~S could not be run: ~A"
                     driver condition)))))
    (first-line output)))

(defun first-line (text)
  (let ((end (or (position #\Newline text) (length text))))
    (string-trim '(#\Return #\Space)
                 (subseq text 0 end))))

(defmethod toolchain-languages ((toolchain gnu-toolchain))
  (mapcar #'car (toolchain-drivers toolchain)))

(defmethod dependency-strategy ((toolchain gnu-toolchain) language)
  "The family writes a dependency file in make syntax, which is the form every
executor this system emits for can read. The family states the mechanism for the
languages it compiles and nothing else, because a designation it does not serve
never reaches it."
  (case language
    ((:c :cxx) :makefile-depfile)
    (t (call-next-method))))

(defmethod compile-driver ((toolchain gnu-toolchain) language)
  (or (cdr (assoc language (toolchain-drivers toolchain)))
      (error "The toolchain ~S compiles no language ~S."
             (toolchain-designation toolchain) language)))

(defmethod link-driver ((toolchain gnu-toolchain) language)
  (compile-driver toolchain language))

(defmethod archive-driver ((toolchain gnu-toolchain))
  (archiver-program toolchain))

(defmethod render-compile-step ((toolchain gnu-toolchain) (step compile-step))
  (list
   (append (list (compile-driver toolchain (compile-step-language step)))
           (request-words toolchain (compile-step-language step)
                          (compile-step-requests step))
           (list "-c"
                 (compile-step-source step))
           (include-directory-words (compile-step-include-directories step))
           (definition-words (compile-step-definitions step))
           (dependency-words (compile-step-depfile step))
           (list "-o" (compile-step-output step)))))

(defmethod render-archive-step ((toolchain gnu-toolchain) (step archive-step))
  (list
   (append (list (archive-driver toolchain)
                 "rcs"
                 (archive-step-output step))
           (archive-step-objects step))))

(defmethod render-link-step ((toolchain gnu-toolchain) (step link-step))
  (list
   (append (list (link-driver toolchain (link-step-language step)))
           (link-step-objects step)
           (link-step-libraries step)
           (shared-library-words step)
           (import-library-words step)
           (list "-o" (link-step-output step)))))

(defun include-directory-words (directories)
  (mapcar (lambda (directory)
            (concatenate 'string "-I" directory))
          directories))

(defun request-words (toolchain language requests)
  "Return the words this family spells for the neutral REQUESTS of one step in
LANGUAGE. A request, or a value of one, that the family does not read is an
error naming what was asked for."
  (loop for (request . value) in requests
        append (request-words-of toolchain language request value)))

(defun request-words-of (toolchain language request value)
  (case request
    (:optimisation (optimisation-words toolchain value))
    (:warnings (warning-words toolchain value))
    (:standard (standard-words toolchain language value))
    (t (error "The toolchain ~S reads no request ~S."
              (toolchain-designation toolchain) request))))

(defun optimisation-words (toolchain value)
  (case value
    (:none (list "-O0"))
    (:release (list "-O2"))
    (:size (list "-Os"))
    (t (error "The optimisation ~S is not one the toolchain ~S reads; write :none, :release, or :size."
              value (toolchain-designation toolchain)))))

(defun warning-words (toolchain value)
  (case value
    (:none (list "-w"))
    (:normal (list "-Wall"))
    (:strict (list "-Wall" "-Wextra"))
    (:errors (list "-Wall" "-Wextra" "-Werror"))
    (t (error "The warning policy ~S is not one the toolchain ~S reads; write :none, :normal, :strict, or :errors."
              value (toolchain-designation toolchain)))))

(defun standard-words (toolchain language value)
  "Spell the standard VALUE for LANGUAGE. A standard of the other language is
refused here rather than passed on to a compiler that would also refuse it."
  (let ((spelling (car (rassoc value (standards-of language)))))
    (unless spelling
      (error "The standard ~S is not a standard of the language ~S; the toolchain ~S reads ~{~S~^, ~}."
             value language (toolchain-designation toolchain)
             (mapcar #'cdr (standards-of language))))
    (list (format nil "-std=~A" spelling))))

(defun standards-of (language)
  "Return the standards LANGUAGE has, as an association list of the spelling the
compiler takes and the designation a project writes."
  (case language
    (:c '(("c89" . :c89)
          ("c99" . :c99)
          ("c11" . :c11)
          ("c17" . :c17)
          ("c23" . :c23)))
    (:cxx '(("c++98" . :cxx98)
            ("c++11" . :cxx11)
            ("c++14" . :cxx14)
            ("c++17" . :cxx17)
            ("c++20" . :cxx20)
            ("c++23" . :cxx23)))))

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

(defun shared-library-words (step)
  (when (eq (link-step-kind step) :shared-library)
    (list "-shared")))

(defun import-library-words (step)
  "Ask the linker to write the import library that consumers link against."
  (let ((import-library (link-step-import-library step)))
    (when import-library
      (list (format nil "-Wl,--out-implib,~A" import-library)))))
