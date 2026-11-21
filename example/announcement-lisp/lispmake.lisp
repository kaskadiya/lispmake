;;; Build description for the Lisp demonstration project.
;;;
;;; Two build targets of one language, produced two ways. The library is the set
;;; of fasls its sources compile to, and nothing collects them. The program is
;;; those fasls loaded and dumped as an executable image, so the language is told
;;; the function the image starts at.
;;;
;;; A program's sources are compiled and loaded in the order they are listed,
;;; because a source that defines a package must be read before a later source
;;; can be read in that package.

(declare-project "announcement-lisp"
  :version "0.1.0"
  :toolchains (list :sbcl)
  :build-targets
  (list
   (declare-static-library "rendering"
     :language :lisp
     :sources (list "source/rendering.lisp"))
   (declare-executable "announce"
     :language :lisp
     :sources (list "source/package.lisp"
                    "source/main.lisp")
     :entry-point "announcement:main")))
