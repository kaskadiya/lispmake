;;;; The toolchain layer: the Java Development Kit.
;;;;
;;;; A Java source is not compiled alone, so this family renders no per-source
;;;; compile step. It renders two commands that together produce one artifact:
;;;; the compiler translates every source of a build target in one pass into a
;;;; class root, and the kit's archive tool packages that root. The commands run
;;;; in that order, and the platform layer supplies the word that chains them.
;;;;
;;;; The kit's programs are the ones the system's path provides. A launcher
;;;; installed on the path may expose the compiler and not the archive tool, so
;;;; where the path provides nothing this module asks the kit itself, through
;;;; the directory its launcher reports, and names the program there.

(in-package #:lispmake.toolchain.jdk)

(defclass jdk-toolchain (toolchain)
  ((compiler :initarg :compiler :reader jdk-compiler)
   (archiver :initarg :archiver :reader jdk-archiver)
   (identifications :initarg :identifications
                    :reader toolchain-identifications))
  (:documentation
   "One interrogated Java Development Kit: its compiler and its archive tool."))

(defmethod discover-toolchain ((designation (eql :jdk)))
  (interrogate))

(defmethod toolchain-designation ((toolchain jdk-toolchain))
  :jdk)

(defmethod toolchain-languages ((toolchain jdk-toolchain))
  '(:java))

(defmethod compile-driver ((toolchain jdk-toolchain) language)
  (if (eq language :java)
      (jdk-compiler toolchain)
      (error "The toolchain ~S compiles no language ~S."
             (toolchain-designation toolchain) language)))

(defun interrogate ()
  "Run the kit's compiler and archive tool once each, and record what each
said. Neither can be run, and there is no kit to interrogate."
  (multiple-value-bind (compiler compiler-line) (locate "javac")
    (multiple-value-bind (archiver archiver-line) (locate "jar")
      (make-instance 'jdk-toolchain
                     :compiler compiler
                     :archiver archiver
                     :identifications (list (cons :java compiler-line)
                                            (cons :archive archiver-line))))))

(defmethod render-packaging-step ((toolchain jdk-toolchain) (step packaging-step))
  (list
   (append (list (jdk-compiler toolchain))
           (class-path-words step)
           (request-words toolchain (packaging-step-requests step))
           (list "-d"
                 (packaging-step-class-root step))
           (packaging-step-sources step))
   (append (list (jdk-archiver toolchain)
                 "--create"
                 "--file"
                 (packaging-step-output step))
           (main-class-words step)
           (list "-C" (packaging-step-class-root step) "."))))

(defun class-path-words (step)
  "Name the jars this build target depends on, already joined by the platform."
  (let ((class-path (packaging-step-class-path step)))
    (when class-path
      (list "--class-path" class-path))))

(defun request-words (toolchain requests)
  (loop for (request . value) in requests
        append (request-words-of toolchain request value)))

(defun request-words-of (toolchain request value)
  (case request
    (:warnings (warning-words toolchain value))
    (:standard (release-words toolchain value))
    (t (error "The toolchain ~S reads no request ~S."
              (toolchain-designation toolchain) request))))

(defun warning-words (toolchain value)
  (case value
    (:none nil)
    (:normal (list "-Xlint:all"))
    (:strict (list "-Xlint:all" "-Xlint:-serial"))
    (:errors (list "-Xlint:all" "-Werror"))
    (t (error "The warning policy ~S is not one the toolchain ~S reads; write :none, :normal, :strict, or :errors."
              value (toolchain-designation toolchain)))))

(defun release-words (toolchain value)
  "Ask the compiler for the release VALUE. The kit optimises and packages with
the release it was asked for, so a standard is a release rather than a dialect."
  (let ((number (case value
                  (:java8 "8")
                  (:java11 "11")
                  (:java17 "17")
                  (:java21 "21")
                  (:java25 "25"))))
    (unless number
      (error "The standard ~S is not one the toolchain ~S reads; write :java8, :java11, :java17, :java21, or :java25."
             value (toolchain-designation toolchain)))
    (list "--release" number)))

(defun main-class-words (step)
  "Name the class the packaged program starts at, where the build target is a
program."
  (let ((entry-point (packaging-step-entry-point step)))
    (when entry-point
      (list "--main-class" entry-point))))

(defun locate (name)
  "Return the program this toolchain calls for NAME, and its self-description.
The system's path is consulted first, and the kit's own directory afterwards."
  (multiple-value-bind (program line) (describe-program name)
    (cond (program (values program line))
          (t
           (let ((in-kit (program-in-kit name)))
             (multiple-value-bind (found line) (describe-program in-kit)
               (unless found
                 (error "The program ~S, which the toolchain :jdk requires, could not be run."
                        in-kit))
               (values found line)))))))

(defun describe-program (program)
  "Return PROGRAM and the first line it says about itself, or nothing when it
cannot be run."
  (let ((output (capture program '("--version"))))
    (when output
      (values program (first-line output)))))

(defun capture (program arguments)
  "Return what PROGRAM says when run with ARGUMENTS, or nil when it cannot be
run. The kit's tools report themselves on either stream, so both are read."
  (handler-case
      (uiop:run-program (cons program arguments)
                        :output :string
                        :error-output :output
                        :ignore-error-status t)
    (error () nil)))

(defun program-in-kit (name)
  "Return the program NAME inside the kit's own directory. The kit is asked for
that directory rather than guessed at."
  (let ((home (kit-directory)))
    (let ((base (format nil "~A/bin/~A" (string-right-trim "/\\" home) name)))
      (or (existing-file (concatenate 'string base ".exe"))
          (existing-file base)
          (error "The Java Development Kit at ~A supplies no ~A." home name)))))

(defun kit-directory ()
  "Return the directory the Java launcher reports as its home."
  (let ((output (capture "java" '("-XshowSettings:properties" "-version"))))
    (unless output
      (error "The Java launcher could not be run, so no kit's directory is known."))
    (or (reported-home output)
        (error "The Java launcher reported no java.home."))))

(defun reported-home (output)
  (let ((marker "java.home = "))
    (with-input-from-string (stream output)
      (loop for line = (read-line stream nil)
            while line
            do (let ((start (search marker line)))
                 (when start
                   (return (string-trim '(#\Return #\Space)
                                        (subseq line (+ start (length marker)))))))))))

(defun existing-file (path)
  (let ((file (probe-file path)))
    (when file
      (namestring file))))

(defun first-line (text)
  (let ((end (or (position #\Newline text) (length text))))
    (string-trim '(#\Return #\Space)
                 (subseq text 0 end))))
