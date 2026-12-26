;;;; The resolution stage: from a project value to a resolved graph.
;;;;
;;;; This is the only stage that may inspect the machine, and it inspects it
;;;; through the platform and toolchain layers, whose answers become part of the
;;;; graph rather than ambient knowledge.

(in-package #:lispmake.resolution)

(defun resolve (project environment)
  "Return the resolved graph for PROJECT under ENVIRONMENT."
  (let ((build-targets (project-build-targets project)))
    (unless build-targets
      (error "The project ~S declares no build target." (project-name project)))
    (let* ((platform (environment-platform environment))
           (table (target-table build-targets))
           (ordered (progn
                      (check-dependencies build-targets table)
                      (order-build-targets build-targets table)))
           (toolchains (toolchains-for ordered environment))
           (source-prefix (source-path-prefix environment))
           (produced (make-hash-table :test #'equal))
           (edges '()))
      (dolist (build-target ordered)
        (let ((target-edges (resolve-build-target build-target environment
                                                  platform toolchains
                                                  source-prefix table produced)))
          (setf (gethash (build-target-name build-target) produced)
                (loop for edge in target-edges
                      append (edge-outputs edge)))
          (setf edges (append edges target-edges))))
      (check-output-collisions edges)
      (make-resolved-graph
       :rules (rule-names edges)
       :edges (append edges (list (aggregate-edge edges)))
       :default-outputs (list "all")
       :toolchain-identifications
       (loop for toolchain in toolchains
             append (toolchain-identifications toolchain))))))

(defun toolchains-for (build-targets environment)
  "Interrogate every declared toolchain when some build target produces by means
other than staging, and not otherwise: a project of staged sources asks no
compiler for anything."
  (when (some (lambda (build-target) (asks-for-toolchain-p build-target))
              build-targets)
    (let ((designations (environment-toolchain-designations environment)))
      (unless designations
        (error "The project builds artifacts by translation but declares no toolchain."))
      (mapcar #'discover-toolchain designations))))

(defun asks-for-toolchain-p (build-target)
  (not (eq (production-form
            (make-language (build-target-language build-target))
            (build-target-kind build-target))
           :staging)))

(defun toolchain-serving (toolchains language)
  "Return the declared family that serves LANGUAGE. A language present in a
project is served by exactly one family: none is an error, and two is an error
that names both."
  (let ((serving (remove-if-not
                  (lambda (toolchain)
                    (member (language-designation language)
                            (toolchain-languages toolchain)))
                  toolchains)))
    (case (length serving)
      (0 (error "No declared toolchain serves the language ~S."
                (language-designation language)))
      (1 (first serving))
      (t (error "The toolchains ~{~S~^ and ~} both serve the language ~S; declare one."
                (mapcar #'toolchain-designation serving)
                (language-designation language))))))

(defun rule-names (edges)
  "Return the distinct rules of EDGES, in the order they are first used."
  (let ((names '()))
    (dolist (edge edges)
      (unless (eq (edge-rule edge) :aggregate)
        (pushnew (edge-rule edge) names)))
    (nreverse names)))

(defun aggregate-edge (edges)
  "Return the edge that builds everything. Its inputs are the outputs no other
edge consumes, so that the aggregate names the end of the graph rather than
guessing it from the rule a step was given."
  (let ((consumed (make-hash-table :test #'equal)))
    (dolist (edge edges)
      (dolist (input (edge-inputs edge))
        (setf (gethash input consumed) t)))
    (make-edge :rule :aggregate
               :outputs (list "all")
               :inputs (loop for edge in edges
                             append (remove-if (lambda (output)
                                                 (gethash output consumed))
                                               (edge-outputs edge)))
               :commands nil)))

(defun target-table (build-targets)
  "Return the build targets of a project, keyed by name."
  (let ((table (make-hash-table :test #'equal)))
    (dolist (build-target build-targets)
      (let ((name (build-target-name build-target)))
        (when (gethash name table)
          (error "Two build targets are named ~A." name))
        (setf (gethash name table) build-target)))
    table))

(defun dependency-target (build-target dependency table)
  "Return the build target BUILD-TARGET names as DEPENDENCY."
  (or (gethash dependency table)
      (error "Build target ~A depends on ~A, which is not declared."
             (build-target-name build-target) dependency)))

(defun check-dependencies (build-targets table)
  "Signal an error unless every dependency of every build target is declared, is
a library, and is one the depending language can consume at all."
  (dolist (build-target build-targets)
    (let ((dependencies (build-target-dependencies build-target)))
      (when dependencies
        (let ((form (dependency-form (make-language
                                      (build-target-language build-target)))))
          (when (eq form :none)
            (error "Build target ~A depends on ~{~A~^, ~}, but the language ~S consumes no dependency."
                   (build-target-name build-target)
                   dependencies
                   (build-target-language build-target)))))
      (dolist (dependency dependencies)
        (let ((dependency-target (dependency-target build-target dependency table)))
          (when (eq (build-target-kind dependency-target) :executable)
            (error "Build target ~A depends on the executable ~A; a build target may depend only on a library."
                   (build-target-name build-target)
                   dependency))
          (unless (eq (dependency-form (make-language
                                        (build-target-language dependency-target)))
                      (dependency-form (make-language
                                        (build-target-language build-target))))
            (error "Build target ~A is built from ~S and depends on ~A, which is built from ~S; a dependency is consumed the same way on both sides."
                   (build-target-name build-target)
                   (build-target-language build-target)
                   dependency
                   (build-target-language dependency-target))))))))

(defun order-build-targets (build-targets table)
  "Return BUILD-TARGETS ordered so that no build target precedes one it depends
on. Signal an error naming the cycle."
  (let ((states (make-hash-table :test #'equal))
        (ordered '()))
    (labels ((visit (build-target trail)
               (let ((name (build-target-name build-target)))
                 (case (gethash name states)
                   (:ordered nil)
                   (:visiting
                    (error "The build targets form a dependency cycle: ~{~A~^ -> ~}."
                           (reverse (cons name trail))))
                   (t
                    (setf (gethash name states) :visiting)
                    (dolist (dependency (build-target-dependencies build-target))
                      (visit (dependency-target build-target dependency table)
                             (cons name trail)))
                    (setf (gethash name states) :ordered)
                    (push build-target ordered))))))
      (dolist (build-target build-targets)
        (visit build-target '())))
    (nreverse ordered)))

(defun resolve-build-target (build-target environment platform toolchains
                             source-prefix table produced)
  "Return the edges that produce BUILD-TARGET, according to what its language
does with the sources of its kind. PRODUCED holds the outputs of every build
target resolved before this one, which is what a search path is made of."
  (let* ((language (make-language (build-target-language build-target)))
         (kind (build-target-kind build-target))
         (form (production-form language kind)))
    (unless (build-target-sources build-target)
      (error "The build target ~A declares no source." (build-target-name build-target)))
    (dolist (source (build-target-sources build-target))
      (validate-source source language build-target environment))
    (check-entry-point build-target language kind)
    (check-compiler-requests build-target language)
    (dolist (directory (build-target-include-directories build-target))
      (path-components directory))
    (dolist (directory (build-target-public-include-directories build-target))
      (path-components directory))
    (check-requests build-target language)
    (case form
      (:staging
       (staged-edges build-target language platform source-prefix))
      ((:compile-and-link :compile-and-archive)
       (translated-edges build-target language platform
                         (toolchain-serving toolchains language)
                         toolchains
                         source-prefix table produced))
      (:compile-files
       (compiled-file-edges build-target language platform
                            (toolchain-serving toolchains language)
                            source-prefix table produced))
      (:compile-and-package
       (packaging-edges build-target language platform
                        (toolchain-serving toolchains language)
                        source-prefix table produced))
      (:compile-and-image
       (image-edges build-target language platform
                    (toolchain-serving toolchains language)
                    source-prefix table produced))
      (t
       (error "The language ~S states no production form for the kind ~S."
              (language-designation language) kind)))))

(defun check-entry-point (build-target language kind)
  "Signal an error where the entry point a build target declares disagrees with
what its language takes."
  (let ((entry-point (build-target-entry-point build-target))
        (name (build-target-name build-target))
        (designation (language-designation language)))
    (case (entry-point-policy language)
      (:forbidden
       (when entry-point
         (error "Build target ~A declares the entry point ~S, but the language ~S starts its artifacts where the system starts them."
                name entry-point designation)))
      (:required-of-programs
       (cond ((and (eq kind :executable) (null entry-point))
              (error "Build target ~A is a program in ~S, and names no entry point."
                     name designation))
             ((and (not (eq kind :executable)) entry-point)
              (error "Build target ~A is a library, and declares the entry point ~S; only a program starts somewhere."
                     name entry-point)))))))

(defun check-compiler-requests (build-target language)
  "Signal an error where a build target declares a compiler request that its
language does not read. A request accepted in silence would be a default the
project cannot see."
  (let ((name (build-target-name build-target))
        (designation (language-designation language)))
    (when (and (build-target-include-directories build-target)
               (not (accepts-include-directories-p language)))
      (error "Build target ~A declares include directories, but the language ~S reads none."
             name designation))
    (when (and (build-target-public-include-directories build-target)
               (not (accepts-include-directories-p language)))
      (error "Build target ~A declares public include directories, but the language ~S reads none."
             name designation))
    (when (and (build-target-definitions build-target)
               (not (accepts-definitions-p language)))
      (error "Build target ~A declares definitions, but the language ~S reads none."
             name designation))
    (when (and (build-target-public-definitions build-target)
               (not (accepts-definitions-p language)))
      (error "Build target ~A declares public definitions, but the language ~S reads none."
             name designation))))

(defun check-requests (build-target language)
  "Signal an error where a build target asks for an effect its language does not
implement. The value of a request the language does take is the toolchain's to
spell, and its to refuse."
  (dolist (request (build-target-requests build-target))
    (unless (accepts-request-p language (car request))
      (error "Build target ~A asks for ~S, but the language ~S reads no such request."
             (build-target-name build-target)
             (car request)
             (language-designation language)))))

(defun public-directories (build-target table)
  "Return the include directories the dependencies of BUILD-TARGET require of it,
transitively, in dependency order and without repetition. A build target's own
directories are not among them: it always sees those."
  (let ((directories '())
        (visited (make-hash-table :test #'equal)))
    (labels ((walk (target)
               (dolist (dependency (build-target-dependencies target))
                 (unless (gethash dependency visited)
                   (setf (gethash dependency visited) t)
                   (let ((dependency-target (dependency-target target dependency table)))
                     (dolist (directory (build-target-public-include-directories
                                         dependency-target))
                       (unless (member directory directories :test #'string=)
                         (setf directories (append directories (list directory)))))
                     (walk dependency-target))))))
      (walk build-target))
    directories))

(defun public-definition-list (build-target table)
  "Return the definitions the dependencies of BUILD-TARGET require of it, in the
same order and without repetition."
  (let ((definitions '())
        (visited (make-hash-table :test #'equal)))
    (labels ((walk (target)
               (dolist (dependency (build-target-dependencies target))
                 (unless (gethash dependency visited)
                   (setf (gethash dependency visited) t)
                   (let ((dependency-target (dependency-target target dependency table)))
                     (dolist (definition (build-target-public-definitions
                                          dependency-target))
                       (unless (member definition definitions :test #'equal)
                         (setf definitions (append definitions (list definition)))))
                     (walk dependency-target))))))
      (walk build-target))
    definitions))

(defun effective-directories (build-target table)
  "Return the include directories a compile step of BUILD-TARGET is given."
  (let ((directories (build-target-include-directories build-target)))
    (append directories
            (remove-if (lambda (directory)
                         (member directory directories :test #'string=))
                       (public-directories build-target table)))))

(defun effective-definitions (build-target table)
  "Return the definitions a compile step of BUILD-TARGET is given."
  (let ((definitions (build-target-definitions build-target)))
    (append definitions
            (remove-if (lambda (definition)
                         (member definition definitions :test #'equal))
                       (public-definition-list build-target table)))))

(defun search-path (build-target table produced)
  "Return the files of the build targets BUILD-TARGET depends on, transitively,
in post-order (dependencies before dependents): the outputs those build targets
produce, which is a class path for one language and a load path for another.
Nothing is named here by a language's convention, because the files were named
when they were resolved."
  (let ((files '())
        (visited (make-hash-table :test #'equal)))
    (labels ((walk (target)
               (dolist (dependency (build-target-dependencies target))
                 (unless (gethash dependency visited)
                   (setf (gethash dependency visited) t)
                   (walk (dependency-target target dependency table))
                   (dolist (file (gethash dependency produced))
                     (unless (member file files :test #'string=)
                       (setf files (append files (list file)))))))))
      (walk build-target))
    files))

(defun join-search-path (platform files)
  "Join FILES into the one word that names a search path on PLATFORM, or nil
where there is nothing to name."
  (when files
    (with-output-to-string (stream)
      (loop for file in files
            for first = t then nil
            do (unless first
                 (write-string (path-separator platform) stream))
               (write-string file stream)))))

(defun translated-edges (build-target language platform toolchain toolchains
                         source-prefix table produced)
  "Return the edges that translate the sources of BUILD-TARGET and collect the
results into one artifact."
  (let ((objects (loop for source in (build-target-sources build-target)
                       collect (object-path source language toolchain platform))))
    (append
     (compiled-file-edges build-target language platform toolchain source-prefix
                          table produced)
     (list (final-edge build-target objects language platform toolchain toolchains
                       table)))))

(defun compiled-file-edges (build-target language platform toolchain source-prefix
                            table produced)
  "Return one edge per source of BUILD-TARGET, each producing one file. Where a
language consumes dependencies as a search path, each source in the build target
also receives the outputs of earlier sources in the same build target so that
later files may read definitions established by earlier ones."
  (let* ((uses-search-path (eq (dependency-form language) :search-path))
         (base-search-path (when uses-search-path
                             (search-path build-target table produced)))
         (prior-outputs '()))
    (loop for source in (build-target-sources build-target)
          for output = (object-path source language toolchain platform)
          for effective-search-path = (if uses-search-path
                                          (append base-search-path prior-outputs)
                                          nil)
          collect (compile-edge build-target source output language platform
                                toolchain source-prefix table
                                effective-search-path)
          when uses-search-path
            do (setf prior-outputs (append prior-outputs (list output))))))

(defun packaging-edges (build-target language platform toolchain source-prefix
                        table produced)
  "Return the edge that translates every source of BUILD-TARGET in one pass and
packages the result. The class root the translation passes through is named
here, and is no artifact of its own."
  (let* ((name (build-target-name build-target))
         (sources (mapcar (lambda (source) (prefix-path source source-prefix))
                          (build-target-sources build-target)))
         (artifact (artifact-file-name language toolchain platform name
                                      (build-target-kind build-target)))
         (search-path (search-path build-target table produced))
         (step (make-packaging-step
                :sources sources
                :class-root (concatenate 'string "classes/" name)
                :output artifact
                :entry-point (build-target-entry-point build-target)
                :requests (build-target-requests build-target)
                :search-path search-path
                :class-path (join-search-path platform search-path)))
         (support-files (packaging-support-files toolchain step)))
    (list (make-edge :rule :package
                     :outputs (list artifact)
                     :inputs (append sources
                                     search-path
                                     (mapcar #'support-file-path support-files))
                     :commands (render-packaging-step toolchain step)
                     :support-files support-files))))

(defun image-edges (build-target language platform toolchain source-prefix
                    table produced)
  "Return the edge that translates every source of BUILD-TARGET, loads it, and
writes one executable image. The translation of each source is written down as
an output of the same edge, because the step writes it and must have a directory
to write it in."
  (let* ((name (build-target-name build-target))
         (declared (build-target-sources build-target))
         (sources (mapcar (lambda (source) (prefix-path source source-prefix))
                          declared))
         (intermediates (mapcar (lambda (source)
                                  (object-path source language toolchain platform))
                                declared))
         (artifact (artifact-file-name language toolchain platform name
                                      (build-target-kind build-target)))
         (search-path (search-path build-target table produced))
         (step (make-image-step
                :sources sources
                :intermediates intermediates
                :output artifact
                :entry-point (build-target-entry-point build-target)
                :requests (build-target-requests build-target)
                :search-path search-path)))
    (list (make-edge :rule :image
                     :outputs (append (list artifact) intermediates)
                     :inputs (append sources search-path)
                     :commands (render-image-step toolchain step)))))

(defun staged-edges (build-target language platform source-prefix)
  "Return the edges that copy the sources of BUILD-TARGET beneath the build
directory, each at the path it already carries."
  (unless (eq (build-target-kind build-target) :staged)
    (error "Build target ~A has the kind ~S, but the language ~S stages its sources as they stand."
           (build-target-name build-target)
           (build-target-kind build-target)
           (language-designation language)))
  (loop for source in (build-target-sources build-target)
        collect (staged-edge source platform source-prefix)))

(defun staged-edge (source platform source-prefix)
  "Return the edge that copies SOURCE to the same path beneath the build
directory."
  (let ((relative-source (prefix-path source source-prefix)))
    (make-edge :rule :copy
               :outputs (list source)
               :inputs (list relative-source)
               :commands (list (copy-command-words platform relative-source source)))))

(defun final-edge (build-target objects language platform toolchain toolchains table)
  "Return the edge that collects or links BUILD-TARGET from its OBJECTS. The
family of the build target names its own artifact; the families of the libraries
it consumes name the files it links against, which is why every declared family
is passed and not only the one that serves this build target."
  (let ((artifact (final-artifact-name build-target language toolchain platform))
        (libraries (link-libraries build-target platform toolchains table))
        (rpath (when (depends-on-shared-library-p build-target table)
                 (shared-library-rpath platform))))
    (case (build-target-kind build-target)
      (:static-library
       (archive-edge objects artifact toolchain))
      (:executable
       (link-edge objects libraries nil nil rpath artifact :executable language
                  toolchain))
      (:shared-library
       (link-edge objects
                  libraries
                  (import-library-file-name toolchain platform
                                            (build-target-name build-target))
                  (shared-library-soname platform
                                         (build-target-name build-target)
                                         (build-target-version build-target))
                  rpath
                  artifact
                  :shared-library
                  language
                  toolchain))
      (t
       (error "Build target ~A has the unknown kind ~S."
              (build-target-name build-target)
              (build-target-kind build-target))))))

(defun depends-on-shared-library-p (build-target table)
  "Whether BUILD-TARGET depends, directly or transitively, on any shared library."
  (let ((visited (make-hash-table :test #'equal)))
    (labels ((walk (target)
               (dolist (dependency (build-target-dependencies target))
                 (unless (gethash dependency visited)
                   (setf (gethash dependency visited) t)
                   (let ((dependency-target (dependency-target target
                                                                dependency
                                                                table)))
                     (when (or (eq (build-target-kind dependency-target)
                                   :shared-library)
                               (walk dependency-target))
                       (return-from walk t)))))))
      (walk build-target))))

(defun final-artifact-name (build-target language toolchain platform)
  "Return the name of the artifact BUILD-TARGET produces, which carries the
version of a shared library where the system has a way to show one."
  (let ((name (build-target-name build-target))
        (kind (build-target-kind build-target))
        (version (build-target-version build-target)))
    (if (and version (eq kind :shared-library))
        (versioned-shared-library-file-name toolchain platform name version)
        (artifact-file-name language toolchain platform name kind))))

(defun link-libraries (build-target platform toolchains table)
  "Return the libraries BUILD-TARGET links against, directly and transitively,
in topological link order (reverse post-order): every library precedes all of
the libraries it depends on, including across diamond dependencies. Each library
is named by the family that serves the language it was built from, so a project
that mixes languages links each against its own tradition."
  (let ((libraries '())
        (visited (make-hash-table :test #'equal)))
    (labels ((walk (target)
               (dolist (dependency (reverse (build-target-dependencies target)))
                 (unless (gethash dependency visited)
                   (setf (gethash dependency visited) t)
                   (let ((dependency-target (dependency-target target
                                                                dependency
                                                                table)))
                     (walk dependency-target)
                     (push (link-file-name dependency-target
                                           (toolchain-serving
                                            toolchains
                                            (make-language
                                             (build-target-language dependency-target)))
                                           platform)
                           libraries))))))
      (walk build-target))
    libraries))

(defun link-file-name (build-target toolchain platform)
  "Return the file of BUILD-TARGET that a consumer links against, which is the
import library where the family keeps one apart from the shared library, and the
shared library artifact itself otherwise."
  (let ((name (build-target-name build-target)))
    (case (build-target-kind build-target)
      (:static-library (static-library-file-name toolchain platform name))
      (:shared-library
       (or (import-library-file-name toolchain platform name)
           (final-artifact-name build-target
                                (make-language (build-target-language build-target))
                                toolchain
                                platform)))
      (t (error "Build target ~A does not produce a library." name)))))

(defun compile-edge (build-target source object language platform toolchain
                     source-prefix table search-path)
  "Return the edge that translates SOURCE into OBJECT. The family states how its
compiler discovers the headers the source includes, and that answer becomes part
of the edge, because an executor must know which report it is being asked to
read."
  (let* ((relative-source (prefix-path source source-prefix))
         (strategy (dependency-strategy toolchain (language-designation language)))
         (depfile (dependency-file-path strategy source))
         (step (make-compile-step
                :source relative-source
                :output object
                :language (language-designation language)
                :include-directories
                (mapcar (lambda (directory)
                          (prefix-path directory source-prefix))
                        (effective-directories build-target table))
                :definitions (effective-definitions build-target table)
                :depfile depfile
                :requests (build-target-requests build-target)
                :search-path search-path
                :position-independent
                (and (eq (build-target-kind build-target) :shared-library)
                     (position-independent-code-required-p platform)))))
    (make-edge :rule :compile
               :outputs (list object)
               :inputs (append (list relative-source) search-path)
               :commands (render-compile-step toolchain step)
               :depfile depfile
               :dependency-strategy strategy)))

(defun archive-edge (objects artifact toolchain)
  "Return the edge that collects OBJECTS into the static library ARTIFACT."
  (make-edge :rule :archive
             :outputs (list artifact)
             :inputs objects
             :commands (render-archive-step
                        toolchain
                        (make-archive-step :objects objects :output artifact))))

(defun link-edge (objects libraries import-library soname rpath artifact kind
                  language toolchain)
  "Return the edge that links OBJECTS and LIBRARIES into ARTIFACT."
  (let ((step (make-link-step :objects objects
                              :libraries libraries
                              :output artifact
                              :language (language-designation language)
                              :kind kind
                              :import-library import-library
                              :soname soname
                              :rpath rpath)))
    (make-edge :rule :link
               :outputs (if import-library
                            (list artifact import-library)
                            (list artifact))
               :inputs (append objects libraries)
               :commands (render-link-step toolchain step))))

(defun validate-source (source language build-target environment)
  "Signal an error unless SOURCE is a source file of LANGUAGE that exists."
  (path-components source)
  (unless (probe-file (merge-pathnames source (environment-project-root environment)))
    (error "The source ~S of build target ~A does not exist."
           source (build-target-name build-target)))
  (case (source-kind language source)
    (:source nil)
    (:header
     (error "The header ~S is listed among the sources of build target ~A."
            source (build-target-name build-target)))
    (t
     (error "The language ~S does not recognise ~S among the sources of build target ~A."
            (language-designation language) source (build-target-name build-target)))))

(defun check-output-collisions (edges)
  "Signal an error when two edges write the same file. Distinct sources of one
name in one directory would otherwise share an object, and two build targets of
one name would share an artifact."
  (let ((producers (make-hash-table :test #'equal)))
    (dolist (edge edges)
      (dolist (output (edge-outputs edge))
        (when (gethash output producers)
          (error "Two edges produce the same file ~A." output))
        (setf (gethash output producers) t)))))

(defun object-path (source language toolchain platform)
  "Return the file name of the file SOURCE is translated to."
  (object-file-name source (translation-suffix language toolchain platform)))

(defun dependency-file-path (strategy source)
  "Return the file name of the dependency file a compiler that writes one records
for SOURCE, or nil where the family discovers dependencies by another means."
  (when (eq strategy :makefile-depfile)
    (object-file-name source ".d")))

(defun object-file-name (source suffix)
  "Return a path beneath obj/ that names SOURCE with SUFFIX. The source's own
subdirectories are kept, so that two sources of one name cannot collide."
  (let* ((components (path-components source))
         (file (car (last components)))
         (dot (position #\. file :from-end t))
         (stem (subseq file 0 (or dot (length file)))))
    (with-output-to-string (stream)
      (write-string "obj/" stream)
      (dolist (component (butlast components))
        (write-string component stream)
        (write-char #\/ stream))
      (write-string stem stream)
      (write-string suffix stream))))

(defun source-path-prefix (environment)
  "Return the prefix that turns a project-relative path into a path relative to
the build directory, which is where the emitter writes its file."
  (let ((depth (length (path-components (environment-build-directory environment)))))
    (if (zerop depth)
        ""
        (with-output-to-string (stream)
          (loop repeat depth
                do (write-string "../" stream))))))

(defun prefix-path (path prefix)
  (if (string= prefix "")
      path
      (concatenate 'string prefix path)))

(defun path-components (path)
  "Return the components of a plain relative PATH, rejecting an absolute path
or one that climbs out of its directory."
  (check-type path string)
  (when (zerop (length path))
    (error "A path is empty."))
  (when (or (find #\: path)
            (member (char path 0) '(#\/ #\\)))
    (error "The path ~S is absolute; write paths relative to the project root." path))
  (let ((components '())
        (start 0)
        (size (length path)))
    (loop for index from 0 to size
          when (or (= index size)
                   (member (char path index) '(#\/ #\\)))
            do (let ((component (subseq path start index)))
                 (cond ((string= component ""))
                       ((string= component "."))
                       ((string= component "..")
                        (error "The path ~S climbs out of its directory; write a plain relative path."
                               path))
                       (t (push component components)))
                 (setf start (1+ index))))
    (nreverse components)))

(defun write-resolved-graph (graph stream)
  "Write GRAPH to STREAM as Lisp, for inspection without an emitter."
  (format stream "(resolved-graph~%")
  (format stream "  :toolchain-identifications ~S~%"
          (resolved-graph-toolchain-identifications graph))
  (format stream "  :rules (~{~S~^ ~})~%" (resolved-graph-rules graph))
  (format stream "  :edges~%  (")
  (loop for edge in (resolved-graph-edges graph)
        for first = t then nil
        do (unless first (format stream "~%   "))
           (format stream "(edge :rule ~S :outputs (~{~S~^ ~}) :inputs (~{~S~^ ~})~@[ :dependency-strategy ~S~]~@[ :depfile ~S~]~@[ :commands (~{(~{~S~^ ~})~^ ~})~])"
                   (edge-rule edge)
                   (edge-outputs edge)
                   (edge-inputs edge)
                   (edge-dependency-strategy edge)
                   (edge-depfile edge)
                   (edge-commands edge)))
  (format stream ")~%")
  (format stream "  :default-outputs (~{~S~^ ~}))~%"
          (resolved-graph-default-outputs graph)))
