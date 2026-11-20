;;; Build description for the announcement demonstration project.
;;;
;;; Two build targets, one in each supported language, so that one project
;;; exercises two language modules, two drivers, and two dependency files.

(declare-project "announcement"
  :version "0.2.0"
  :toolchain :gcc
  :build-targets
  (list
   (declare-executable "greeting"
     :language :c
     :sources (list "source/main.c" "source/greeting.c")
     :include-directories (list "source")
     :definitions (list (definition "GREETING_REPETITIONS" "3")))
   (declare-executable "farewell"
     :language :cxx
     :sources (list "source/farewell_main.cpp" "source/farewell.cpp")
     :include-directories (list "source"))))
