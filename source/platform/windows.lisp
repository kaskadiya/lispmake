;;;; The platform layer: Microsoft Windows.

(in-package #:lispmake.platform.windows)

(defclass windows-platform (platform)
  ()
  (:documentation "The conventions of Microsoft Windows."))

(defmethod platform-designation ((platform windows-platform))
  :windows)

(defmethod make-platform ((designation (eql :windows)))
  (make-instance 'windows-platform))

(defmethod conventional-object-suffix ((platform windows-platform))
  ".o")

(defmethod executable-file-name ((platform windows-platform) name)
  (concatenate 'string name ".exe"))

(defmethod conventional-static-library-file-name ((platform windows-platform) name)
  (concatenate 'string "lib" name ".a"))

(defmethod conventional-shared-library-file-name ((platform windows-platform) name)
  (concatenate 'string "lib" name ".dll"))

(defmethod conventional-versioned-shared-library-file-name ((platform windows-platform)
                                                            name version)
  "Windows records no soname, so a version is shown in the file name alone, and
the import library keeps its unversioned name."
  (concatenate 'string "lib" name "-" version ".dll"))

(defmethod conventional-import-library-file-name ((platform windows-platform) name)
  "A shared library on Windows is linked against a separate import library, and
the pair must be named so that the two are never confused."
  (concatenate 'string "lib" name ".dll.a"))

(defmethod path-separator ((platform windows-platform))
  ";")

(defmethod quote-command-word ((platform windows-platform) word)
  "Enclose WORD in quotation marks where it is empty or contains a character the
command parser would otherwise act upon, following the Windows argument-splitting
rules: reverse solidi immediately before a quotation mark or the closing
quotation mark are doubled, and an embedded quotation mark is preceded by a
reverse solidus. A word of ordinary characters is returned unchanged."
  (if (or (zerop (length word))
          (find-if (lambda (character)
                     (member character
                             '(#\Space #\Tab #\" #\& #\| #\< #\> #\^)))
                   word))
      (with-output-to-string (stream)
        (write-char #\" stream)
        (let ((backslashes 0))
          (loop for character across word
                do (cond ((char= character #\\)
                          (incf backslashes))
                         ((char= character #\")
                          (loop repeat (1+ (* 2 backslashes))
                                do (write-char #\\ stream))
                          (write-char #\" stream)
                          (setf backslashes 0))
                         (t
                          (loop repeat backslashes
                                do (write-char #\\ stream))
                          (write-char character stream)
                          (setf backslashes 0))))
          (loop repeat (* 2 backslashes)
                do (write-char #\\ stream)))
        (write-char #\" stream))
      word))

(defmethod command-separator ((platform windows-platform))
  "&&")

(defmethod chain-command ((platform windows-platform) commands
                          &key through-interpreter)
  "A program started on Windows receives its arguments array, not a line, so a
chain of commands needs the system's own interpreter to read and run it. The
chained line is enclosed in an outer pair of quotation marks so that cmd /c
strips only that pair and preserves quotation marks around individual words. A
single command needs none, and an executor that already runs a recipe through a
shell needs no help either."
  (let ((line (call-next-method platform commands :through-interpreter nil)))
    (if (and through-interpreter (rest commands))
        (format nil "cmd /c \"~A\"" line)
        line)))

(defmethod copy-command-words ((platform windows-platform) source destination)
  "Copy with the system's own command. That command reads the reverse solidus as
the directory separator, so the forward solidus the emitters write is converted
here, and the overwrite is asserted so that a staging step never waits for an
answer."
  (list "cmd"
        "/c"
        "copy"
        "/Y"
        (native-path source)
        (native-path destination)))

(defun native-path (path)
  (substitute #\\ #\/ path))
