;;;; The platform layer: the conventions of one operating system.

(in-package #:lispmake.platform)

(defclass platform ()
  ()
  (:documentation
   "The conventions of one operating system. One subclass per system."))

(defgeneric platform-designation (platform)
  (:documentation
   "The keyword naming PLATFORM, for messages and for inspection."))

(defgeneric object-suffix (platform)
  (:documentation
   "The file name suffix PLATFORM gives to an object file."))

(defgeneric executable-file-name (platform name)
  (:documentation
   "The file name PLATFORM gives to the executable called NAME."))

(defgeneric static-library-file-name (platform name)
  (:documentation
   "The file name PLATFORM gives to the static library called NAME."))

(defgeneric shared-library-file-name (platform name)
  (:documentation
   "The file name PLATFORM gives to the shared library called NAME."))

(defgeneric import-library-file-name (platform name)
  (:documentation
   "The file name PLATFORM gives to the library an executable links against in
order to use the shared library called NAME."))

(defgeneric quote-command-word (platform word)
  (:documentation
   "Render WORD so that the command parser of PLATFORM receives it verbatim.
A word that requires no quoting is returned unchanged."))

(defgeneric copy-command-words (platform source destination)
  (:documentation
   "Return the command words that copy SOURCE to DESTINATION. The paths arrive in
the form the emitters write, which is the forward solidus throughout; a system
whose own command reads another form converts them here."))

(defgeneric command-separator (platform)
  (:documentation
   "The word that chains one command to the next for the command parser of
PLATFORM, so that the second runs only if the first succeeds."))

(defgeneric chain-command (platform commands &key through-interpreter)
  (:documentation
   "Return COMMANDS, each a list of unquoted words, as one command line quoted
for the command parser of PLATFORM, so that a command runs only where the one
before it succeeded. Quoting stops here: an emitter applies the escaping of its
own grammar to what this returns, and invents none of the quoting itself.

THROUGH-INTERPRETER says that the executor starts a program directly rather than
handing the line to a shell, so that the system's own interpreter must read it.
Whether that is necessary is the executor's knowledge; whether the system has
such an interpreter, and how it is spelled, is this layer's.")
  (:method ((platform platform) commands &key through-interpreter)
    (declare (ignore through-interpreter))
    (with-output-to-string (stream)
      (loop for command in commands
            for first = t then nil
            do (unless first
                 (format stream " ~A " (command-separator platform)))
               (write-string (render-command-words platform command) stream)))))

(defun render-command-words (platform words)
  "Render WORDS as one command line for the parser of PLATFORM."
  (with-output-to-string (stream)
    (loop for word in words
          for first = t then nil
          do (unless first (write-char #\Space stream))
             (write-string (quote-command-word platform word) stream))))

(defun host-platform ()
  "Return the platform the running image belongs to."
  #+win32 (make-instance 'lispmake.platform.windows:windows-platform)
  #-win32 (error "lispmake has no platform module for this host."))
