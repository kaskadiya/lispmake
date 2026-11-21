;;; Build description for the Java demonstration project.
;;;
;;; A Java source is not compiled alone: the compiler writes classes at the
;;; paths their packages declare, and one source may yield classes it does not
;;; name. So a build target is compiled in one pass and packaged as one jar.
;;; The program is a jar carrying the class it starts at.
;;;
;;; The library below is packaged and nothing consumes it yet: a Java
;;; dependency is a class path, which waits for a ruling of its own.

(declare-project "announcement-java"
  :version "0.1.0"
  :toolchains (list :jdk)
  :build-targets
  (list
   (declare-static-library "greeting"
     :language :java
     :sources (list "source/greeting/Greeting.java"))
   (declare-executable "announce"
     :language :java
     :sources (list "source/announcement/Announcement.java"
                    "source/announcement/Main.java")
     :entry-point "announcement.Main")))
