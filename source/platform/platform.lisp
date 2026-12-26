;;;; The platform layer: the conventions of one operating system.

(in-package #:lispmake.platform)

(defclass platform ()
  ()
  (:documentation
   "The conventions of one operating system. One subclass per system."))

(defgeneric platform-designation (platform)
  (:documentation
   "The keyword naming PLATFORM, for messages and for inspection."))

(defgeneric executable-file-name (platform name)
  (:documentation
   "The file name PLATFORM gives to the executable called NAME. A system states
this itself, and no compiler family overrides it: what an operating system will
run is the operating system's to say."))

(defgeneric conventional-object-suffix (platform)
  (:documentation
   "The file name suffix PLATFORM gives to an object file in its own tradition.
This is the convention a compiler family inherits, and the one it overrides
where its tradition names objects differently on the same system."))

(defgeneric conventional-static-library-file-name (platform name)
  (:documentation
   "The file name PLATFORM gives to the static library called NAME in its own
tradition."))

(defgeneric conventional-shared-library-file-name (platform name)
  (:documentation
   "The file name PLATFORM gives to the shared library called NAME in its own
tradition."))

(defgeneric conventional-versioned-shared-library-file-name (platform name version)
  (:documentation
   "The file name PLATFORM gives to the shared library called NAME at VERSION in
its own tradition. A consumer still links the unversioned name, so this is how a
system shows a version without changing what anything links against."))

(defgeneric conventional-import-library-file-name (platform name)
  (:documentation
   "The file name PLATFORM gives, in its own tradition, to the library an
executable links against in order to use the shared library called NAME, or nil
where PLATFORM links against the shared library directly."))

(defgeneric position-independent-code-required-p (platform)
  (:documentation
   "Whether objects compiled for a shared library on PLATFORM must be compiled
as position-independent code.")
  (:method ((platform platform))
    nil))

(defgeneric shared-library-soname (platform name version)
  (:documentation
   "The shared object name recorded inside a shared library called NAME at
VERSION on PLATFORM, or nil where the system records no soname.")
  (:method ((platform platform) name version)
    (declare (ignore name version))
    nil))

(defgeneric shared-library-rpath (platform)
  (:documentation
   "The runtime library search path recorded in artifacts that link against a
shared library on PLATFORM so that they resolve siblings in the build directory,
or nil where the system requires none.")
  (:method ((platform platform))
    nil))

(defgeneric quote-command-word (platform word)
  (:documentation
   "Render WORD so that the command parser of PLATFORM receives it verbatim.
A word that requires no quoting is returned unchanged."))

(defgeneric copy-command-words (platform source destination)
  (:documentation
   "Return the command words that copy SOURCE to DESTINATION. The paths arrive in
the form the emitters write, which is the forward solidus throughout; a system
whose own command reads another form converts them here."))

(defgeneric path-separator (platform)
  (:documentation
   "The character that separates the entries of a search path on PLATFORM, where
a compiler is given several directories or archives as one word."))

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

(defgeneric make-platform (designation)
  (:documentation
   "Return the platform module DESIGNATION names, which is the platform the
artifacts are built for. A designation no module names is an error rather than a
silent fallback to the host.")
  (:method (designation)
    (error "No platform module names ~S." designation)))

(defun host-platform ()
  "Return the platform the running image belongs to."
  #+win32 (make-platform :windows)
  #+linux (make-platform :linux)
  #+netbsd (make-platform :netbsd)
  #+sunos (make-platform :solaris)
  #+aix (make-platform :aix)
  #-(or win32 linux netbsd sunos aix)
  (host-platform-from-uname))

#-(or win32 linux netbsd sunos aix)
(defun host-platform-from-uname ()
  "Identify a POSIX host via uname -s where the Lisp implementation does not
expose a standard OS keyword in *features* (for example, ECL on AIX 4.3.3
exposes :AIX4.3.3.0 rather than :AIX or :UNIX)."
  (let ((system (string-trim '(#\Space #\Tab #\Return #\Newline)
                             (uiop:run-program '("uname" "-s")
                                               :output :string))))
    (cond ((string= system "Linux") (make-platform :linux))
          ((string= system "NetBSD") (make-platform :netbsd))
          ((string= system "SunOS") (make-platform :solaris))
          ((string= system "AIX") (make-platform :aix))
          (t (error "lispmake has no platform module for this host (~A)."
                    system)))))
