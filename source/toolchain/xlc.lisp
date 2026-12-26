;;;; The toolchain layer: the IBM XL C / VisualAge C++ family on AIX.
;;;;
;;;; On AIX 4.3, IBM's compiler drivers are xlc for C and xlC for C++, and the
;;;; system archiver is ar. AIX XCOFF code is position-independent by default,
;;;; and shared libraries are created with -qmkshrobj so that C++ static
;;;; initialisation is handled by the driver.
;;;;
;;;; AIX 4.3 XL C predates -qmakedep=gcc and provides no option to direct a
;;;; make-syntax dependency file to an arbitrary path, so header dependency
;;;; discovery is reported as :none rather than emitting an option the compiler
;;;; would reject.

(in-package #:lispmake.toolchain.xlc)

(defclass xlc-toolchain (toolchain)
  ((drivers :initarg :drivers :reader toolchain-drivers)
   (archiver :initarg :archiver :reader archiver-program)
   (identifications :initarg :identifications
                    :reader toolchain-identifications))
  (:documentation
   "One interrogated installation of IBM XL C and VisualAge C++ (xlc, xlC,
and ar)."))

(defmethod discover-toolchain ((designation (eql :xlc)))
  (interrogate))

(defmethod toolchain-designation ((toolchain xlc-toolchain))
  :xlc)

(defmethod toolchain-languages ((toolchain xlc-toolchain))
  (mapcar #'car (toolchain-drivers toolchain)))

(defmethod dependency-strategy ((toolchain xlc-toolchain) language)
  (declare (ignore language))
  :none)

(defmethod compile-driver ((toolchain xlc-toolchain) language)
  (or (cdr (assoc language (toolchain-drivers toolchain)))
      (error "The toolchain ~S compiles no language ~S."
             (toolchain-designation toolchain) language)))

(defmethod link-driver ((toolchain xlc-toolchain) language)
  (compile-driver toolchain language))

(defmethod archive-driver ((toolchain xlc-toolchain))
  (archiver-program toolchain))

(defun interrogate ()
  "Run the XL C driver, the optional XL C++ driver, and the archiver once each
and record their self-description. A machine with C for AIX installed but no
VisualAge C++ still serves :c."
  (let* ((c-version (compiler-version-line "xlc"))
         (cxx-version (optional-compiler-version-line "xlC"))
         (drivers (if cxx-version
                      '((:c . "xlc") (:cxx . "xlC"))
                      '((:c . "xlc"))))
         (archiver "ar")
         (identifications
           (append (list (cons :c c-version))
                   (when cxx-version
                     (list (cons :cxx cxx-version)))
                   (list (cons :archive (archiver-identification archiver))))))
    (make-instance 'xlc-toolchain
                   :drivers drivers
                   :archiver archiver
                   :identifications identifications)))

(defun optional-compiler-version-line (driver)
  (handler-case
      (compiler-version-line driver)
    (error () nil)))

(defun driver-output (program &rest arguments)
  (handler-case
      (uiop:run-program (cons program arguments)
                        :output :string
                        :error-output :output
                        :ignore-error-status t)
    (error (condition)
      (error "The toolchain driver ~S could not be run: ~A" program condition))))

(defun compiler-version-line (driver)
  (first-nonblank-line (driver-output driver "-qversion")))

(defun archiver-identification (archiver)
  "Verify that ARCHIVER is runnable. AIX ar does not accept --version, so we
record its name once confirmed."
  (handler-case
      (progn
        (uiop:run-program (list archiver)
                          :output :string
                          :error-output :output
                          :ignore-error-status t)
        archiver)
    (error (condition)
      (error "The toolchain archiver ~S could not be run: ~A"
             archiver condition))))

(defun first-nonblank-line (text)
  (with-input-from-string (stream text)
    (loop for line = (read-line stream nil)
          while line
          for trimmed = (string-trim '(#\Space #\Tab #\Return) line)
          when (plusp (length trimmed))
            return trimmed
          finally (return ""))))

(defmethod render-compile-step ((toolchain xlc-toolchain) (step compile-step))
  (list
   (append (list (compile-driver toolchain (compile-step-language step)))
           (request-words toolchain (compile-step-language step)
                          (compile-step-requests step))
           (list "-c"
                 (compile-step-source step))
           (include-directory-words (compile-step-include-directories step))
           (definition-words (compile-step-definitions step))
           (list "-o" (compile-step-output step)))))

(defmethod render-archive-step ((toolchain xlc-toolchain) (step archive-step))
  (list
   (append (list (archive-driver toolchain)
                 "rcs"
                 (archive-step-output step))
           (archive-step-objects step))))

(defmethod render-link-step ((toolchain xlc-toolchain) (step link-step))
  "Link one artifact with IBM C and C++ Compilers on AIX 4.3. C++ shared
libraries use makeC++SharedLib -p 0 (since xlC 3.6 rejects -G directly); C
shared libraries use ld -G -bexpall -bnoentry -lc. Executables linking libraries
pass -brtl and -blibpath:.:/usr/ibmcxx/lib:/usr/lib:/lib so AIX's runtime linker
resolves sibling .so shared objects."
  (case (link-step-kind step)
    (:shared-library
     (if (eq (link-step-language step) :cxx)
         (list (append (list "makeC++SharedLib" "-p" "0"
                             "-o" (link-step-output step))
                       (link-step-objects step)
                       (link-step-libraries step)))
         (list (append (list "ld" "-G" "-bexpall" "-bnoentry" "-lc"
                             "-o" (link-step-output step))
                       (link-step-objects step)
                       (link-step-libraries step)))))
    (t
     (list
      (append (list (link-driver toolchain (link-step-language step)))
              (when (link-step-libraries step)
                (list "-brtl" "-blibpath:.:/usr/ibmcxx/lib:/usr/lib:/lib"))
              (link-step-objects step)
              (link-step-libraries step)
              (list "-o" (link-step-output step)))))))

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

(defun request-words (toolchain language requests)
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
    (:none (list "-qnoopt"))
    (:release (list "-O2"))
    (:size (list "-O2" "-qcompact"))
    (t (error "The optimisation ~S is not one the toolchain ~S reads; write :none, :release, or :size."
              value (toolchain-designation toolchain)))))

(defun warning-words (toolchain value)
  (case value
    (:none (list "-w"))
    (:normal nil)
    (:strict (list "-qinfo=all"))
    (:errors (list "-qinfo=all" "-qhalt=w"))
    (t (error "The warning policy ~S is not one the toolchain ~S reads; write :none, :normal, :strict, or :errors."
              value (toolchain-designation toolchain)))))

(defun standard-words (toolchain language value)
  (let ((word (car (rassoc value (standards-of language)))))
    (unless word
      (error "The standard ~S is not one the toolchain ~S expresses for the language ~S; it reads ~{~S~^, ~}."
             value (toolchain-designation toolchain) language
             (mapcar #'cdr (standards-of language))))
    (list word)))

(defun standards-of (language)
  "Return the standards of LANGUAGE that AIX 4.3 XL C / VisualAge C++ expresses."
  (case language
    (:c '(("-qlanglvl=ansi" . :c89)
          ("-qlanglvl=stdc99" . :c99)))
    (:cxx '(("-qlanglvl=ansi" . :cxx98)))))
