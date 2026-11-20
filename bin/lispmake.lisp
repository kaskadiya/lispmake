;;;; Launcher for the command line interface.
;;;;
;;;; This file is loaded by the host's shell wrapper, which passes the
;;;; repository root as the first argument and the tool's own arguments after it.
;;;;
;;;; Each step is a top-level form of its own: the reader resolves the packages
;;;; of one form before it is evaluated, so a form may refer only to packages
;;;; that earlier forms have already established.

(require :asdf)

(let* ((arguments (rest sb-ext:*posix-argv*))
       (root (truename (concatenate 'string (first arguments) "/"))))
  (let ((*standard-output* (make-broadcast-stream)))
    (asdf:load-asd (merge-pathnames "lispmake.asd" root))
    (asdf:load-system :lispmake)))

(let ((tool-arguments (rest (rest sb-ext:*posix-argv*))))
  (sb-ext:exit :code (lispmake.command-line:main tool-arguments)))
