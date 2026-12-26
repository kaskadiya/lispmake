;;;; The platform layer: conventions common to POSIX operating systems.

(in-package #:lispmake.platform.posix)

(defclass posix-platform (platform)
  ()
  (:documentation
   "The conventions common to POSIX operating systems. Each system subclasses
this class and overrides only what differs on that system."))

(defmethod executable-file-name ((platform posix-platform) name)
  name)

(defmethod conventional-object-suffix ((platform posix-platform))
  ".o")

(defmethod conventional-static-library-file-name ((platform posix-platform) name)
  (concatenate 'string "lib" name ".a"))

(defmethod conventional-shared-library-file-name ((platform posix-platform) name)
  (concatenate 'string "lib" name ".so"))

(defmethod conventional-versioned-shared-library-file-name ((platform posix-platform)
                                                            name version)
  (concatenate 'string "lib" name ".so." version))

(defmethod conventional-import-library-file-name ((platform posix-platform) name)
  "POSIX systems link directly against the shared library and maintain no
separate import library."
  (declare (ignore name))
  nil)

(defmethod position-independent-code-required-p ((platform posix-platform))
  t)

(defmethod shared-library-soname ((platform posix-platform) name version)
  "ELF POSIX systems record the soname inside the shared library so that the
dynamic loader resolves the library by its versioned name."
  (if version
      (conventional-versioned-shared-library-file-name platform name version)
      (conventional-shared-library-file-name platform name)))

(defmethod shared-library-rpath ((platform posix-platform))
  "$ORIGIN")

(defmethod path-separator ((platform posix-platform))
  ":")

(defmethod command-separator ((platform posix-platform))
  "&&")

(defmethod quote-command-word ((platform posix-platform) word)
  "Enclose WORD in single quotation marks for the POSIX Bourne shell where it is
empty or contains a character the shell would otherwise act upon, escaping each
embedded single quotation mark as '\\''. An ordinary word is returned unchanged."
  (if (or (zerop (length word))
          (find-if (lambda (character)
                     (member character
                             '(#\Space #\Tab #\Newline #\' #\" #\\ #\$ #\`
                               #\& #\| #\; #\< #\> #\( #\) #\* #\? #\[ #\]
                               #\# #\~ #\! #\=)))
                   word))
      (with-output-to-string (stream)
        (write-char #\' stream)
        (loop for character across word
              do (if (char= character #\')
                     (write-string "'\\''" stream)
                     (write-char character stream)))
        (write-char #\' stream))
      word))

(defmethod copy-command-words ((platform posix-platform) source destination)
  (list "cp" source destination))
