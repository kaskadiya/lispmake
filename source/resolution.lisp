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
           (toolchain (environment-toolchain environment))
           (source-prefix (source-path-prefix environment))
           (table (target-table build-targets))
           (ordered (progn
                      (check-dependencies build-targets table)
                      (order-build-targets build-targets table))))
      (let ((edges
              (loop for build-target in ordered
                    append (resolve-build-target build-target environment platform
                                                 toolchain source-prefix table))))
        (check-output-collisions edges)
        (make-resolved-graph
         :rules '(:compile :archive :link)
         :edges (append edges
                        (list (make-edge
                               :rule :aggregate
                               :outputs (list "all")
                               :inputs (loop for edge in edges
                                             unless (eq (edge-rule edge) :compile)
                                               append (edge-outputs edge))
                               :command nil)))
         :default-outputs (list "all")
         :toolchain-identifications (toolchain-identifications toolchain))))))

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
  "Signal an error unless every dependency of every build target is declared,
and is a library. A dependency on a program would say nothing a link could use."
  (dolist (build-target build-targets)
    (dolist (dependency (build-target-dependencies build-target))
      (let ((dependency-target (dependency-target build-target dependency table)))
        (when (eq (build-target-kind dependency-target) :executable)
          (error "Build target ~A depends on the executable ~A; a build target may depend only on a library."
                 (build-target-name build-target)
                 dependency))))))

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

(defun resolve-build-target (build-target environment platform toolchain
                             source-prefix table)
  "Return the edges that produce BUILD-TARGET."
  (let* ((name (build-target-name build-target))
         (language (make-language (build-target-language build-target)))
         (artifact (artifact-file-name build-target platform)))
    (unless (build-target-sources build-target)
      (error "The build target ~A declares no source." name))
    (let ((objects
            (loop for source in (build-target-sources build-target)
                  do (validate-source source language build-target environment)
                  collect (object-path source platform))))
      (append
       (loop for source in (build-target-sources build-target)
             for object in objects
             collect (compile-edge build-target source object language toolchain
                                   source-prefix))
       (list (final-edge build-target objects artifact language platform toolchain
                         table))))))

(defun final-edge (build-target objects artifact language platform toolchain table)
  "Return the edge that collects or links BUILD-TARGET from its OBJECTS."
  (case (build-target-kind build-target)
    (:static-library
     (archive-edge objects artifact toolchain))
    (:executable
     (link-edge objects
                (link-libraries build-target platform table)
                nil
                artifact
                :executable
                language
                toolchain))
    (:shared-library
     (link-edge objects
                (link-libraries build-target platform table)
                (import-library-file-name platform (build-target-name build-target))
                artifact
                :shared-library
                language
                toolchain))
    (t
     (error "Build target ~A has the unknown kind ~S."
            (build-target-name build-target)
            (build-target-kind build-target)))))

(defun link-libraries (build-target platform table)
  "Return the libraries BUILD-TARGET links against, directly and transitively,
in link order: a dependent's library before the libraries it depends on."
  (let ((libraries '())
        (visited (make-hash-table :test #'equal)))
    (labels ((walk (build-target)
               (dolist (dependency (build-target-dependencies build-target))
                 (unless (gethash dependency visited)
                   (setf (gethash dependency visited) t)
                   (let ((dependency-target (dependency-target build-target
                                                                dependency
                                                                table)))
                     (push (link-file-name dependency-target platform) libraries)
                     (walk dependency-target))))))
      (walk build-target))
    (nreverse libraries)))

(defun link-file-name (build-target platform)
  "Return the file of BUILD-TARGET that a consumer links against."
  (let ((name (build-target-name build-target)))
    (case (build-target-kind build-target)
      (:static-library (static-library-file-name platform name))
      (:shared-library (import-library-file-name platform name))
      (t (error "Build target ~A does not produce a library." name)))))

(defun compile-edge (build-target source object language toolchain source-prefix)
  "Return the edge that compiles SOURCE into OBJECT."
  (let* ((relative-source (prefix-path source source-prefix))
         (depfile (dependency-file-path language source))
         (step (make-compile-step
                :source relative-source
                :output object
                :language (language-designation language)
                :include-directories
                (mapcar (lambda (directory)
                          (prefix-path directory source-prefix))
                        (build-target-include-directories build-target))
                :definitions (build-target-definitions build-target)
                :depfile depfile)))
    (make-edge :rule :compile
               :outputs (list object)
               :inputs (list relative-source)
               :command (render-compile-step toolchain step)
               :depfile depfile)))

(defun archive-edge (objects artifact toolchain)
  "Return the edge that collects OBJECTS into the static library ARTIFACT."
  (make-edge :rule :archive
             :outputs (list artifact)
             :inputs objects
             :command (render-archive-step
                       toolchain
                       (make-archive-step :objects objects :output artifact))))

(defun link-edge (objects libraries import-library artifact kind language toolchain)
  "Return the edge that links OBJECTS and LIBRARIES into ARTIFACT."
  (let ((step (make-link-step :objects objects
                              :libraries libraries
                              :output artifact
                              :language (language-designation language)
                              :kind kind
                              :import-library import-library)))
    (make-edge :rule :link
               :outputs (if import-library
                            (list artifact import-library)
                            (list artifact))
               :inputs (append objects libraries)
               :command (render-link-step toolchain step))))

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

(defun artifact-file-name (build-target platform)
  "Return the file name of the primary artifact BUILD-TARGET produces."
  (let ((name (build-target-name build-target)))
    (case (build-target-kind build-target)
      (:executable (executable-file-name platform name))
      (:static-library (static-library-file-name platform name))
      (:shared-library (shared-library-file-name platform name))
      (t
       (error "Build target ~A has the unknown kind ~S."
              name (build-target-kind build-target))))))

(defun object-path (source platform)
  "Return the file name of the object SOURCE compiles to."
  (object-file-name source (object-suffix platform)))

(defun dependency-file-path (language source)
  "Return the file name of the dependency file LANGUAGE writes for SOURCE, or
nil where the language discovers dependencies by no such means."
  (when (eq (dependency-strategy language) :compiler-depfile)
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
           (format stream "(edge :rule ~S :outputs (~{~S~^ ~}) :inputs (~{~S~^ ~})~@[ :depfile ~S~]~@[ :command (~{~S~^ ~})~])"
                   (edge-rule edge)
                   (edge-outputs edge)
                   (edge-inputs edge)
                   (edge-depfile edge)
                   (edge-command edge)))
  (format stream ")~%")
  (format stream "  :default-outputs (~{~S~^ ~}))~%"
          (resolved-graph-default-outputs graph)))
