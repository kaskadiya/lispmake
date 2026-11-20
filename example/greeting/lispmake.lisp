;;; Build description for the greeting demonstration project.

(declare-project "greeting"
  :version "0.1.0"
  :toolchain :gcc
  :build-targets
  (list
   (declare-executable "greeting"
     :language :c
     :sources (list "source/main.c" "source/greeting.c")
     :include-directories (list "source")
     :definitions (list (definition "GREETING_REPETITIONS" "3")))))
