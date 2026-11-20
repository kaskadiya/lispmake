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

(defgeneric executable-suffix (platform)
  (:documentation
   "The file name suffix PLATFORM gives to an executable, possibly empty."))

(defgeneric quote-command-word (platform word)
  (:documentation
   "Render WORD so that the command parser of PLATFORM receives it verbatim.
A word that requires no quoting is returned unchanged."))

(defun host-platform ()
  "Return the platform the running image belongs to."
  #+win32 (make-instance 'lispmake.platform.windows:windows-platform)
  #-win32 (error "lispmake has no platform module for this host."))
