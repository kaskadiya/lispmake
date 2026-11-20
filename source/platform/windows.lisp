;;;; The platform layer: Microsoft Windows.

(in-package #:lispmake.platform.windows)

(defclass windows-platform (platform)
  ()
  (:documentation "The conventions of Microsoft Windows."))

(defmethod platform-designation ((platform windows-platform))
  :windows)

(defmethod object-suffix ((platform windows-platform))
  ".o")

(defmethod executable-suffix ((platform windows-platform))
  ".exe")

(defmethod quote-command-word ((platform windows-platform) word)
  "Enclose WORD in quotation marks where it contains a character the command
parser would otherwise act upon, escaping any embedded quotation mark with a
reverse solidus. A word of ordinary characters is returned unchanged."
  (if (find-if (lambda (character)
                 (member character
                         '(#\Space #\Tab #\" #\& #\| #\< #\> #\^)))
               word)
      (with-output-to-string (stream)
        (write-char #\" stream)
        (loop for character across word
              do (when (char= character #\")
                   (write-char #\\ stream))
                 (write-char character stream))
        (write-char #\" stream))
      word))
