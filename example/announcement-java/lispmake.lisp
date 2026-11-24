;;; Build description for the Java demonstration project.
;;;
;;; A Java source is not compiled alone: the compiler writes classes at the
;;; paths their packages declare, and one source may yield classes it does not
;;; name. So a build target is compiled in one pass and packaged as one jar.
;;; The program is a jar carrying the class it starts at.
;;;
;;; The program depends on the library, which reaches it as a class path rather
;;; than as something to link: the project states the dependency by name, and
;;; resolution turns it into the jars the compiler is given.

(declare-project "announcement-java"
  :version "0.2.0"
  :platform :windows
  :toolchains (list :jdk)
  :build-targets
  (list
   (declare-static-library "greeting"
     :language :java
     :sources (list "source/greeting/Greeting.java")
     :standard :java17
     :warnings :normal)
   (declare-executable "announce"
     :language :java
     :sources (list "source/announcement/Announcement.java"
                    "source/announcement/Main.java")
     :entry-point "announcement.Main"
     :dependencies (list "greeting")
     :standard :java17
     :warnings :normal)))
