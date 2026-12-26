;;; Build description for the AIX 4.3 announcement demonstration project.
;;;
;;; The same five build targets as example/announcement, targeting AIX 4.3
;;; with the IBM XL C / VisualAge C++ family (:xlc) and the C89 / C++98
;;; standards that AIX 4.3 expresses.

(declare-project "announcement-aix"
  :version "0.4.0"
  :platform :aix
  :toolchains (list :xlc)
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
     :standard :c89)
   (declare-static-library "greeting"
     :language :c
     :sources (list "source/greeting.c")
     :definitions (list (definition "GREETING_REPETITIONS" "3"))
     :public-include-directories (list "source")
     :dependencies (list "message")
     :optimisation :release
     :warnings :strict
     :standard :c89)
   (declare-executable "greet"
     :language :c
     :sources (list "source/main.c")
     :dependencies (list "greeting")
     :optimisation :release
     :warnings :strict
     :standard :c89)
   (declare-shared-library "farewell"
     :language :cxx
     :sources (list "source/farewell.cpp")
     :public-include-directories (list "source")
     :version "1"
     :optimisation :release
     :warnings :strict
     :standard :cxx98)
   (declare-executable "depart"
     :language :cxx
     :sources (list "source/farewell_main.cpp")
     :dependencies (list "farewell")
     :optimisation :release
     :warnings :strict
     :standard :cxx98)))
