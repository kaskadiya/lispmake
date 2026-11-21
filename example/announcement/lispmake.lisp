;;; Build description for the announcement demonstration project.
;;;
;;; Four library build targets and two programs. The greet program depends on
;;; the greeting library, which depends on the message library, so the link line
;;; must reach the second library through the first. The depart program links
;;; against a shared library through its import library.

(declare-project "announcement"
  :version "0.3.0"
  :toolchains (list :gcc)
  :build-targets
  (list
   (declare-static-library "message"
     :language :c
     :sources (list "source/message.c")
     :include-directories (list "source"))
   (declare-static-library "greeting"
     :language :c
     :sources (list "source/greeting.c")
     :include-directories (list "source")
     :definitions (list (definition "GREETING_REPETITIONS" "3"))
     :dependencies (list "message"))
   (declare-executable "greet"
     :language :c
     :sources (list "source/main.c")
     :include-directories (list "source")
     :dependencies (list "greeting"))
   (declare-shared-library "farewell"
     :language :cxx
     :sources (list "source/farewell.cpp")
     :include-directories (list "source"))
   (declare-executable "depart"
     :language :cxx
     :sources (list "source/farewell_main.cpp")
     :include-directories (list "source")
     :dependencies (list "farewell"))))
