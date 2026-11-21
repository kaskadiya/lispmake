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

(defun host-platform ()
  "Return the platform the running image belongs to."
  #+win32 (make-instance 'lispmake.platform.windows:windows-platform)
  #-win32 (error "lispmake has no platform module for this host."))
