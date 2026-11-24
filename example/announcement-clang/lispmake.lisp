;;; Build description for the clang demonstration project.
;;;
;;; The same project as the Microsoft example, built by LLVM's compiler instead.
;;; Nothing here says which ABI that compiler targets: the family interrogates the
;;; triple its driver reports, and the triple decides what the artifacts are
;;; called and how an import library is asked for. This clang targets the Microsoft
;;; ABI, so the artifacts carry the Microsoft names, and the declaration below is
;;; identical to the one a project would write for the Microsoft compiler itself.
;;;
;;; A clang built for a GNU system would answer with the GNU conventions from the
;;; same declaration, which is the point of asking rather than assuming.

(declare-project "announcement-clang"
  :version "0.6.0"
  :platform :windows
  :toolchains (list :clang)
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
