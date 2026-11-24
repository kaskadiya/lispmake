;;;; The toolchain layer: the Microsoft family.
;;;;
;;;; Microsoft's compiler infers nothing from its surroundings. Asked to compile
;;;; a source that includes a system header without an include directory, it
;;;; reports that no include path is set. The installation must therefore be
;;;; found, and every directory the compiler, the linker, and the librarian
;;;; require must be passed to them on every command. That is what interrogation
;;;; means for this family: it asks the installation query where Visual Studio
;;;; is, reads the toolset version that installation designates and the version
;;;; of the Windows kit, and records the directories that follow.
;;;;
;;;; The family names its products in the Microsoft tradition, which differs from
;;;; the convention of the system it runs on: an object is .obj, and a library of
;;;; either kind is .lib, with no prefix on an artifact's name.

(in-package #:lispmake.toolchain.msvc)

(defclass msvc-toolchain (toolchain)
  ((designation :initarg :designation :reader toolchain-designation)
   (installation :initarg :installation :reader toolchain-installation)
   (toolset :initarg :toolset :reader toolchain-toolset)
   (directory :initarg :directory :reader program-directory)
   (include-directories :initarg :include-directories
                        :reader toolchain-include-directories)
   (library-directories :initarg :library-directories
                        :reader toolchain-library-directories)
   (identifications :initarg :identifications
                    :reader toolchain-identifications))
  (:documentation
   "One interrogated installation of the Microsoft compiler, its linker, and its
librarian, with the directories they require from the installation and from the
Windows kit."))

(defmethod discover-toolchain ((designation (eql :msvc)))
  (interrogate))

(defmethod toolchain-languages ((toolchain msvc-toolchain))
  '(:c :cxx))

(defmethod dependency-strategy ((toolchain msvc-toolchain) language)
  "The compiler reports each file it includes on its standard output as it
compiles, and writes no dependency file. An executor reads those notes only when
it is told the prefix they carry, which the emitter states."
  (case language
    ((:c :cxx) :include-notes)
    (t (call-next-method))))

(defmethod object-suffix ((toolchain msvc-toolchain) platform)
  (declare (ignore platform))
  ".obj")

(defmethod static-library-file-name ((toolchain msvc-toolchain) platform name)
  (declare (ignore platform))
  (concatenate 'string name ".lib"))

(defmethod shared-library-file-name ((toolchain msvc-toolchain) platform name)
  (declare (ignore platform))
  (concatenate 'string name ".dll"))

(defmethod versioned-shared-library-file-name ((toolchain msvc-toolchain) platform
                                               name version)
  "This tradition records no soname either, and adds no prefix, so a version is
shown in the file name alone."
  (declare (ignore platform))
  (concatenate 'string name "-" version ".dll"))

(defmethod import-library-file-name ((toolchain msvc-toolchain) platform name)
  "The library an executable links against carries the artifact's name with the
suffix of a static library, because the linker produces both. A project that was
to declare a static library and a shared library of one name would collide here,
and resolution refuses two edges that write one file rather than choosing."
  (declare (ignore platform))
  (concatenate 'string name ".lib"))

(defmethod compile-driver ((toolchain msvc-toolchain) language)
  (served-language toolchain language)
  (program-path toolchain "cl.exe"))

(defmethod link-driver ((toolchain msvc-toolchain) language)
  (served-language toolchain language)
  (program-path toolchain "link.exe"))

(defmethod archive-driver ((toolchain msvc-toolchain))
  (program-path toolchain "lib.exe"))

(defun served-language (toolchain language)
  "Signal an error unless TOOLCHAIN compiles LANGUAGE."
  (unless (member language (toolchain-languages toolchain))
    (error "The toolchain ~S compiles no language ~S."
           (toolchain-designation toolchain) language)))

(defmethod render-compile-step ((toolchain msvc-toolchain) (step compile-step))
  "Compile one source. The project's own include directories come first and the
installation's after, so that a project may shadow a system header and cannot be
shadowed by one, which is the order the GNU tradition also gives. The compiler is
asked to report what it includes, because that report is the only description of
a source's dependencies this family can produce."
  (list
   (append (list (compile-driver toolchain (compile-step-language step))
                 "/nologo" "/c")
           (language-words (compile-step-language step))
           (request-words toolchain (compile-step-language step)
                          (compile-step-requests step))
           (list "/showIncludes")
           (include-directory-words
            (append (compile-step-include-directories step)
                    (toolchain-include-directories toolchain)))
           (definition-words (compile-step-definitions step))
           (list (format nil "/Fo~A" (compile-step-output step))
                 (compile-step-source step)))))

(defmethod render-archive-step ((toolchain msvc-toolchain) (step archive-step))
  (list
   (append (list (archive-driver toolchain)
                 "/nologo"
                 (format nil "/OUT:~A" (archive-step-output step)))
           (archive-step-objects step))))

(defmethod render-link-step ((toolchain msvc-toolchain) (step link-step))
  "Link one artifact. The library directories of the installation are passed
here rather than at the point of compiling, because it is the linker that reads
the C runtime and the system libraries of a Windows kit."
  (list
   (append (list (link-driver toolchain (link-step-language step)) "/nologo")
           (when (eq (link-step-kind step) :shared-library)
             (list "/DLL"))
           (library-directory-words (toolchain-library-directories toolchain))
           (list (format nil "/OUT:~A" (link-step-output step)))
           (import-library-words step)
           (link-step-objects step)
           (link-step-libraries step))))

(defun language-words (language)
  "Return the words this family passes for LANGUAGE before any request. C++ is
compiled with exception handling enabled, which ordinary library code requires
and which Microsoft enables in a project of its own making; leaving it unstated
would have the toolset warn about code it compiled correctly."
  (case language
    (:cxx (list "/EHsc"))
    (t nil)))

(defun import-library-words (step)
  "Ask the linker to write the import library that consumers link against."
  (let ((import-library (link-step-import-library step)))
    (when import-library
      (list (format nil "/IMPLIB:~A" import-library)))))

(defun include-directory-words (directories)
  (mapcar (lambda (directory)
            (concatenate 'string "/I" directory))
          directories))

(defun library-directory-words (directories)
  (mapcar (lambda (directory)
            (concatenate 'string "/LIBPATH:" directory))
          directories))

(defun definition-words (definitions)
  (mapcar (lambda (definition)
            (if (cdr definition)
                (format nil "/D~A=~A" (car definition) (cdr definition))
                (format nil "/D~A" (car definition))))
          definitions))

(defun request-words (toolchain language requests)
  "Return the words this family spells for the neutral REQUESTS of one step in
LANGUAGE. A request, or a value of one, that the family does not read is an
error naming what was asked for."
  (loop for (request . value) in requests
        append (request-words-of toolchain language request value)))

(defun request-words-of (toolchain language request value)
  (case request
    (:optimisation (optimisation-words toolchain value))
    (:warnings (warning-words toolchain value))
    (:standard (standard-words toolchain language value))
    (t (error "The toolchain ~S reads no request ~S."
              (toolchain-designation toolchain) request))))

(defun optimisation-words (toolchain value)
  (case value
    (:none (list "/Od"))
    (:release (list "/O2"))
    (:size (list "/O1"))
    (t (error "The optimisation ~S is not one the toolchain ~S reads; write :none, :release, or :size."
              value (toolchain-designation toolchain)))))

(defun warning-words (toolchain value)
  (case value
    (:none (list "/w"))
    (:normal (list "/W3"))
    (:strict (list "/W4"))
    (:errors (list "/W4" "/WX"))
    (t (error "The warning policy ~S is not one the toolchain ~S reads; write :none, :normal, :strict, or :errors."
              value (toolchain-designation toolchain)))))

(defun standard-words (toolchain language value)
  "Spell the standard VALUE for LANGUAGE. A standard of this language that this
toolset cannot express is refused here, naming what it does read, rather than
passed on to a compiler that would only warn that it is ignoring the word."
  (let ((word (car (rassoc value (standards-of language)))))
    (unless word
      (error "The standard ~S is not one the toolchain ~S expresses for the language ~S; it reads ~{~S~^, ~}."
             value (toolchain-designation toolchain) language
             (mapcar #'cdr (standards-of language))))
    (list word)))

(defun standards-of (language)
  "Return the standards of LANGUAGE this toolset expresses, as an association
list of the word the compiler takes and the designation a project writes. The
oldest standards of each language are absent because this toolset rejects them
outright: it compiles C as C11 at the earliest and C++ as C++14 at the earliest."
  (case language
    (:c '(("/std:c11" . :c11)
          ("/std:c17" . :c17)
          ("/std:clatest" . :c23)))
    (:cxx '(("/std:c++14" . :cxx14)
            ("/std:c++17" . :cxx17)
            ("/std:c++20" . :cxx20)
            ("/std:c++23" . :cxx23)))))

;;; Interrogation.

(defun interrogate ()
  "Locate a Visual Studio installation that carries a C++ toolset, read the
toolset and Windows kit versions it designates, and record the directories the
programs require."
  (let* ((installation (visual-studio-installation))
         (toolset (toolset-version installation))
         (kit (windows-kit-directory))
         (kit-version (windows-kit-version kit))
         (toolset-directory (merge-pathnames
                             (format nil "VC/Tools/MSVC/~A/" toolset)
                             installation))
         (directory (merge-pathnames "bin/Hostx64/x64/" toolset-directory))
         (include-directories
           (existing-directories
            (list (merge-pathnames "include" toolset-directory)
                  (merge-pathnames (format nil "Include/~A/ucrt" kit-version) kit)
                  (merge-pathnames (format nil "Include/~A/shared" kit-version) kit)
                  (merge-pathnames (format nil "Include/~A/um" kit-version) kit))))
         (library-directories
           (existing-directories
            (list (merge-pathnames "lib/x64" toolset-directory)
                  (merge-pathnames (format nil "Lib/~A/ucrt/x64" kit-version) kit)
                  (merge-pathnames (format nil "Lib/~A/um/x64" kit-version) kit)))))
    (dolist (program '("cl.exe" "link.exe" "lib.exe"))
      (unless (probe-file (merge-pathnames program directory))
        (error "The Microsoft toolset at ~A has no ~A."
               (path-string directory) program)))
    (make-instance 'msvc-toolchain
                   :designation :msvc
                   :installation installation
                   :toolset toolset
                   :directory directory
                   :include-directories include-directories
                   :library-directories library-directories
                   :identifications
                   (list (cons :c (version-line (program-in directory "cl.exe")))
                         (cons :cxx (version-line (program-in directory "cl.exe")))
                         (cons :link (version-line (program-in directory "link.exe")))
                         (cons :archive
                               (version-line (program-in directory "lib.exe")))))))

(defun visual-studio-installation ()
  "Return the installation directory of the newest Visual Studio that carries a
C++ toolset, as the installation query reports it. The query is the mechanism
Microsoft documents for this question, and running it is interrogation of the
machine rather than a default assumed about it."
  (let* ((query (merge-pathnames "Microsoft Visual Studio/Installer/vswhere.exe"
                                 (environment-directory "ProgramFiles(x86)")))
         (answer (command-output
                  (list (path-string query)
                        "-latest"
                        "-products" "*"
                        "-requires" "Microsoft.VisualStudio.Component.VC.Tools.x86.x64"
                        "-property" "installationPath")))
         (line (first-nonblank-line answer)))
    (unless line
      (error "The installation query at ~A named no Visual Studio with a C++ toolset."
             (path-string query)))
    (unless (uiop:directory-exists-p line)
      (error "The installation query named ~A, which is not a directory." line))
    (directory-pathname line)))

(defun toolset-version (installation)
  "Return the toolset version the installation designates as its default. The
installation records it in a file of its own, so no version is chosen here by
comparing the ones present."
  (let ((file (merge-pathnames
               "VC/Auxiliary/Build/Microsoft.VCToolsVersion.default.txt"
               installation)))
    (unless (probe-file file)
      (error "The Visual Studio installation at ~A designates no default toolset."
             (path-string installation)))
    (or (first-nonblank-line (uiop:read-file-string file))
        (error "The installation at ~A designates an empty toolset version."
               (path-string installation)))))

(defun windows-kit-directory ()
  "Return the directory of the Windows kit."
  (merge-pathnames "Windows Kits/10/" (environment-directory "ProgramFiles(x86)")))

(defun windows-kit-version (kit)
  "Return the newest version of the Windows kit present, chosen by numeric order
of the version components rather than by the order the system lists them."
  (let* ((include (merge-pathnames "Include/" kit))
         (versions (when (uiop:directory-exists-p include)
                     (remove-if-not #'version-name-p
                                    (mapcar #'last-component
                                            (uiop:subdirectories include))))))
    (unless versions
      (error "The Windows kit at ~A has no version directory under Include."
             (path-string kit)))
    (first (sort versions #'version-greater-p))))

(defun environment-directory (name)
  "Return the directory the system records under NAME. A system that records
none makes the family unable to say where its programs are, which is an error
rather than a search of guesses."
  (let ((value (uiop:getenv name)))
    (unless value
      (error "The system records no directory under the name ~A." name))
    (directory-pathname value)))

(defun existing-directories (pathnames)
  "Return PATHNAMES as the path strings the emitters write, refusing one that is
not a directory: a search path in a build file that names a directory no system
has would be a default this layer invented."
  (loop for pathname in pathnames
        collect (progn
                  (unless (uiop:directory-exists-p pathname)
                    (error "The Microsoft installation has no directory at ~A."
                           (path-string pathname)))
                  (path-string pathname))))

(defun command-output (words)
  "Run WORDS and return everything the program wrote, its two streams together,
because a Microsoft program reports its identity on one and its usage on the
other."
  (handler-case
      (uiop:run-program words
                        :output :string
                        :error-output :output
                        :ignore-error-status t)
    (error (condition)
      (error "The program ~S could not be run: ~A" (first words) condition))))

(defun version-line (program)
  "Return the line in which PROGRAM names its own version, whichever stream it
writes it to. Every program of this family writes such a line, and a program that
does not is reported rather than recorded as an empty identification."
  (let ((lines (nonblank-lines (command-output (list program)))))
    (or (find-if (lambda (line) (search "Version" line)) lines)
        (first lines)
        (error "The program ~A said nothing about itself." program))))

;;; Paths and versions.

(defun program-in (directory name)
  "Return the path of the program NAME in DIRECTORY."
  (path-string (merge-pathnames name directory)))

(defun program-path (toolchain name)
  (program-in (program-directory toolchain) name))

(defun forward-path (path)
  "Return PATH with the directory separator the emitters write, so that one form
of a path reaches every executor."
  (substitute #\/ #\\ path))

(defun path-string (path)
  "Return PATH as the emitters write paths: forward solidus throughout, and no
trailing separator."
  (let ((text (forward-path (namestring path))))
    (if (and (> (length text) 1)
             (member (char text (1- (length text))) '(#\/ #\\)))
        (subseq text 0 (1- (length text)))
        text)))

(defun directory-pathname (path)
  "Return PATH as a directory pathname carrying one trailing separator."
  (let ((text (forward-path (string-trim '(#\Space #\Tab #\Return #\Newline)
                                         path))))
    (when (zerop (length text))
      (error "A directory is empty."))
    (pathname (if (member (char text (1- (length text))) '(#\/ #\\))
                  text
                  (concatenate 'string text "/")))))

(defun last-component (directory)
  "Return the name of the last component of DIRECTORY."
  (let ((components (pathname-directory directory)))
    (and components (car (last components)))))

(defun version-name-p (name)
  "Whether NAME is a version: components of digits separated by full stops."
  (and (stringp name)
       (plusp (length name))
       (every (lambda (character)
                (or (digit-char-p character) (char= character #\.)))
              name)))

(defun version-parts (name)
  "Return the numeric components of the version NAME."
  (mapcar #'parse-integer (uiop:split-string name :separator ".")))

(defun version-greater-p (left right)
  "Compare two version names by their components, numerically and from the left,
so that 10.0.26100.0 follows 10.0.22621.0."
  (let ((left-parts (version-parts left))
        (right-parts (version-parts right)))
    (loop for left-part in left-parts
          for right-part in right-parts
          when (/= left-part right-part)
            return (> left-part right-part)
          finally (return (> (length left-parts) (length right-parts))))))

(defun nonblank-lines (text)
  (remove-if (lambda (line) (zerop (length line))) (lines-of text)))

(defun first-nonblank-line (text)
  (first (nonblank-lines text)))

(defun lines-of (text)
  "Return the lines of TEXT, each without its terminator or surrounding space."
  (loop for start = 0 then (1+ end)
        for end = (position #\Newline text :start start)
        collect (string-trim '(#\Space #\Tab #\Return)
                             (subseq text start (or end (length text))))
        while end))
