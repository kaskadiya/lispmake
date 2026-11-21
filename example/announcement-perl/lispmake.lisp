;;; Build description for the Perl demonstration project.
;;;
;;; Nothing is compiled, and no toolchain is named, because there is none to
;;; name. Each source is staged beneath the build directory at the path it
;;; already carries, so the staged module tree is what PERL5LIB must name.

(declare-project "announcement-perl"
  :version "0.1.0"
  :build-targets
  (list
   (declare-staged-target "announcement"
     :language :perl
     :sources (list "lib/Announcement.pm" "bin/announce.pl"))))
