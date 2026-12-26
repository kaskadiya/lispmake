;;;; The toolchain layer: the GNU family.
;;;;
;;;; The GNU Compiler Collection and LLVM clang accept the same option words for
;;;; the purposes of the current milestone, so one class serves both. The
;;;; designation selects the family, and the language selects the driver within
;;;; it, which is why a C++ build asks for g++ and not gcc.
;;;;
;;;; One driver may target more than one ABI, and clang does: the same clang
;;;; compiles for a GNU system or for the Microsoft one, depending on how it was
;;;; built. The ABI decides what the artifacts are called and how an import
;;;; library is asked for, so the family asks each driver for its target triple
;;;; and states its conventions from the answer.

(in-package #:lispmake.toolchain.gnu)

(defclass gnu-toolchain (toolchain)
  ((designation :initarg :designation :reader toolchain-designation)
   (drivers :initarg :drivers :reader toolchain-drivers)
   (archiver :initarg :archiver :reader archiver-program)
   (triple :initarg :triple :reader toolchain-triple)
   (abi :initarg :abi :reader toolchain-abi)
   (identifications :initarg :identifications
                    :reader toolchain-identifications))
  (:documentation
   "One interrogated family of the GNU tradition, with the ABI its drivers
target: :gnu or :microsoft."))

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
  "Run every program DESIGNATION may call once, and record what each said. The
target triple the compiler reports is recorded with them, because the ABI it
names decides what the artifacts are called."
  (let ((drivers (drivers-of-designation designation))
        (archiver (archiver-of-designation designation)))
    (unless drivers
      (error "The toolchain ~S names no driver." designation))
    (let ((triple (target-triple (cdr (first drivers)))))
      (make-instance 'gnu-toolchain
                     :designation designation
                     :drivers drivers
                     :archiver archiver
                     :triple triple
                     :abi (abi-of-triple triple)
                     :identifications
                     (append
                      (loop for (language . driver) in drivers
                            collect (cons language (version-line driver)))
                      (list (cons :target triple)
                            (cons :archive (version-line archiver))))))))

(defun driver-output (driver &rest arguments)
  "Run DRIVER with ARGUMENTS, and return everything it wrote, its two streams
together, because a driver may report itself on either."
  (handler-case
      (uiop:run-program (cons driver arguments)
                        :output :string
                        :error-output :output
                        :ignore-error-status t)
    (error (condition)
      (error "The toolchain driver ~S could not be run: ~A" driver condition))))

(defun version-line (driver)
  "Return the first line of DRIVER's self-description."
  (first-line (driver-output driver "--version")))

(defun target-triple (driver)
  "Return the target triple DRIVER compiles for, which is the ABI its artifacts
belong to and therefore what they are named."
  (let ((triple (string-downcase (first-line (driver-output driver "-dumpmachine")))))
    (when (zerop (length triple))
      (error "The toolchain driver ~S reports no target triple, so the ABI of its artifacts cannot be known."
             driver))
    triple))

(defun abi-of-triple (triple)
  "Return the ABI TRIPLE names: :microsoft where its last component is msvc, and
:gnu otherwise. The ABI, and not the program's name, decides the conventions of a
compiler's artifacts, because one program may target either."
  (if (string= (car (last (uiop:split-string triple :separator "-"))) "msvc")
      :microsoft
      :gnu))

(defun microsoft-abi-p (toolchain)
  "Whether TOOLCHAIN's drivers target the Microsoft ABI, whose tradition names
artifacts differently from the convention of the system they run on."
  (eq (toolchain-abi toolchain) :microsoft))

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

(defmethod object-suffix ((toolchain gnu-toolchain) platform)
  (if (microsoft-abi-p toolchain)
      (microsoft-object-suffix)
      (conventional-object-suffix platform)))

(defmethod static-library-file-name ((toolchain gnu-toolchain) platform name)
  (if (microsoft-abi-p toolchain)
      (microsoft-static-library-file-name name)
      (conventional-static-library-file-name platform name)))

(defmethod shared-library-file-name ((toolchain gnu-toolchain) platform name)
  (if (microsoft-abi-p toolchain)
      (microsoft-shared-library-file-name name)
      (conventional-shared-library-file-name platform name)))

(defmethod versioned-shared-library-file-name ((toolchain gnu-toolchain) platform
                                               name version)
  (if (microsoft-abi-p toolchain)
      (microsoft-versioned-shared-library-file-name name version)
      (conventional-versioned-shared-library-file-name platform name version)))

(defmethod import-library-file-name ((toolchain gnu-toolchain) platform name)
  (if (microsoft-abi-p toolchain)
      (microsoft-import-library-file-name name)
      (conventional-import-library-file-name platform name)))

(defmethod render-compile-step ((toolchain gnu-toolchain) (step compile-step))
  (list
   (append (list (compile-driver toolchain (compile-step-language step)))
           (request-words toolchain (compile-step-language step)
                          (compile-step-requests step))
           (when (compile-step-position-independent step)
             (list "-fPIC"))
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
           (soname-words step)
           (rpath-words step)
           (import-library-words toolchain step)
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

(defun soname-words (step)
  (let ((soname (link-step-soname step)))
    (when soname
      (list (format nil "-Wl,-soname,~A" soname)))))

(defun rpath-words (step)
  (let ((rpath (link-step-rpath step)))
    (when rpath
      (list (format nil "-Wl,-rpath,~A" rpath)))))

(defun import-library-words (toolchain step)
  "Ask the linker to write the import library that consumers link against, in the
word the linker TOOLCHAIN drives reads: the Microsoft tradition states it as
/implib:, and the linker of the GNU tradition as --out-implib."
  (let ((import-library (link-step-import-library step)))
    (when import-library
      (if (microsoft-abi-p toolchain)
          (list (format nil "-Wl,/implib:~A" import-library))
          (list (format nil "-Wl,--out-implib,~A" import-library))))))
