;;; Build description for the announcement demonstration project.
;;;
;;; Four library build targets and two programs. The greet program depends on
;;; the greeting library, which depends on the message library, so the link line
;;; must reach the second library through the first. The depart program links
;;; against a versioned shared library through its import library.
;;;
;;; No consumer lists an include directory, and no consumer repeats the message
;;; library's definition: both travel as public requirements of the libraries
;;; that state them. The project names its destination platform rather than
;;; taking the host's, and asks for effects rather than for flags.

(declare-project "announcement"
  :version "0.4.0"
  :platform :windows
  :toolchains (list :gcc)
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
