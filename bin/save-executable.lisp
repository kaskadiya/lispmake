;;;; Save a standalone executable image of the command line interface.
;;;;
;;;; The shell wrapper passes the repository root and the path of the image to
;;;; write. The saved image contains the compiled system, so it needs neither
;;;; SBCL, nor ASDF, nor this repository at run time.
;;;;
;;;; Each step is a top-level form of its own: the reader resolves the packages
;;;; of one form before it is evaluated.

(require :asdf)

(let* ((arguments (rest sb-ext:*posix-argv*))
       (root (truename (concatenate 'string (first arguments) "/"))))
  (let ((*standard-output* (make-broadcast-stream)))
    (asdf:load-asd (merge-pathnames "lispmake.asd" root))
    (asdf:load-system :lispmake)))

(let* ((arguments (rest sb-ext:*posix-argv*))
       (image (second arguments)))
  (sb-ext:save-lisp-and-die image
                            :executable t
                            :toplevel 'lispmake.command-line:start-executable))
