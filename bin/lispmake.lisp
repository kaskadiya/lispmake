;;;; Launcher for the command line interface.
;;;;
;;;; This file is loaded by the host's shell wrapper, which passes the
;;;; repository root as the first argument and the tool's own arguments after it.
;;;; It uses only ANSI Common Lisp and UIOP so that it runs on SBCL, ECL, and
;;;; CLISP without modification.
;;;;
;;;; Each step is a top-level form of its own: the reader resolves the packages
;;;; of one form before it is evaluated, so a form may refer only to packages
;;;; that earlier forms have already established.

(require :asdf)

(defun lispmake-launcher-arguments ()
  "Return the command-line arguments passed after the script name, stripping a
leading '--' separator where an implementation preserves it."
  (let ((arguments (uiop:command-line-arguments)))
    (if (and arguments (string= (first arguments) "--"))
        (rest arguments)
        arguments)))

(let* ((arguments (lispmake-launcher-arguments))
       (root (truename (concatenate 'string (first arguments) "/"))))
  (let ((*standard-output* (make-broadcast-stream)))
    (pushnew root asdf:*central-registry* :test #'equal)
    (asdf:load-system :lispmake)))

(let ((tool-arguments (rest (lispmake-launcher-arguments))))
  (uiop:quit (lispmake.command-line:main tool-arguments)))
