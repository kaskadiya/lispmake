;;; Build description for the Microsoft family's demonstration project.
;;;
;;; The same project as the announcement example, built by a second family on the
;;; same system. Two differences belong to the family rather than to the project:
;;; objects are named .obj and libraries .lib with no prefix, and a shared library
;;; is linked against a library carrying the artifact's own name.
;;;
;;; One difference belongs to the language. The Microsoft linker exports a symbol
;;; only where a source declares it, while the GNU linker on this system exports
;;; every symbol of a shared library. The header of the farewell library therefore
;;; states what it exports, which is what a project built by either family should
;;; carry.

(declare-project "announcement-msvc"
  :version "0.5.0"
  :platform :windows
  :toolchains (list :msvc)
  :build-targets
  (list
   (declare-static-library "message"
     :language :c
     :sources (list "source/message.c")
     :include-directories (list "source")
     :public-include-directories (list "source")
     :public-definitions (list (definition "ANNOUNCEMENT_GREETING"))
     :optimisation :release
     :warnings :strict
     :standard :c17)
   (declare-static-library "greeting"
     :language :c
     :sources (list "source/greeting.c")
     :definitions (list (definition "GREETING_REPETITIONS" "3"))
     :public-include-directories (list "source")
     :dependencies (list "message")
     :optimisation :release
     :warnings :strict
     :standard :c17)
   (declare-executable "greet"
     :language :c
     :sources (list "source/main.c")
     :dependencies (list "greeting")
     :optimisation :release
     :warnings :strict
     :standard :c17)
   (declare-shared-library "farewell"
     :language :cxx
     :sources (list "source/farewell.cpp")
     :public-include-directories (list "source")
     :version "1"
     :optimisation :release
     :warnings :strict
     :standard :cxx20)
   (declare-executable "depart"
     :language :cxx
     :sources (list "source/farewell_main.cpp")
     :dependencies (list "farewell")
     :optimisation :release
     :warnings :strict
     :standard :cxx20)))
