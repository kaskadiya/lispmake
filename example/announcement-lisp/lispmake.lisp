;;; Build description for the Lisp demonstration project.
;;;
;;; Two build targets of one language, produced two ways. The library is the set
;;; of fasls its sources compile to, and nothing collects them. The program is
;;; those fasls loaded and dumped as an executable image, so the language is told
;;; the function the image starts at.
;;;
;;; The program depends on the library, which reaches it as a load path: the
;;; fasls are loaded before the program's own sources are compiled, so a source
;;; may use the package the library defines.

(declare-project "announcement-lisp"
  :version "0.2.0"
  :platform :windows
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
     :entry-point "announcement:main"
     :dependencies (list "rendering"))))
