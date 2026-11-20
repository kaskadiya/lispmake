;;;; The resolution stage: from a project value to a resolved graph.
;;;;
;;;; This is the only stage that may inspect the machine, and it inspects it
;;;; through the platform and toolchain layers, whose answers become part of the
;;;; graph rather than ambient knowledge.

(in-package #:lispmake.resolution)

(defun resolve (project environment)
  "Return the resolved graph for PROJECT under ENVIRONMENT."
  (unless (project-build-targets project)
    (error "The project ~S declares no build target." (project-name project)))
  (let ((platform (environment-platform environment))
        (toolchain (environment-toolchain environment))
        (source-prefix (source-path-prefix environment)))
    (let ((edges (resolve-build-targets project environment platform toolchain
                                        source-prefix)))
      (check-output-collisions edges)
      (make-resolved-graph
       :rules '(:compile :link)
       :edges (append edges
                      (list (make-edge :rule :aggregate
                                       :outputs (list "all")
                                       :inputs (loop for edge in edges
                                                     when (eq (edge-rule edge) :link)
                                                       append (edge-outputs edge))
                                       :command nil)))
       :default-outputs (list "all")
       :toolchain-identifications (toolchain-identifications toolchain)))))

(defun resolve-build-targets (project environment platform toolchain source-prefix)
  "Return the edges of every build target of PROJECT, in declaration order."
  (loop for build-target in (project-build-targets project)
        append (resolve-build-target build-target environment platform toolchain
                                     source-prefix)))

(defun resolve-build-target (build-target environment platform toolchain source-prefix)
  "Return the edges for BUILD-TARGET."
  (let* ((language (make-language (build-target-language build-target)))
         (artifact (artifact-path build-target platform)))
    (unless (build-target-sources build-target)
      (error "The build target ~A declares no source."
             (build-target-name build-target)))
    (let ((objects
            (loop for source in (build-target-sources build-target)
                  do (validate-source source language build-target environment)
                  collect (object-path source platform))))
      (append
       (loop for source in (build-target-sources build-target)
             for object in objects
             collect (compile-edge build-target source object language toolchain
                                   source-prefix))
       (list (link-edge objects artifact language toolchain))))))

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

(defun link-edge (objects artifact language toolchain)
  "Return the edge that links OBJECTS into ARTIFACT."
  (make-edge :rule :link
             :outputs (list artifact)
             :inputs objects
             :command (render-link-step
                       toolchain
                       (make-link-step :objects objects
                                       :output artifact
                                       :language (language-designation language)))))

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

(defun artifact-path (build-target platform)
  "Return the file name of the artifact BUILD-TARGET produces."
  (case (build-target-kind build-target)
    (:executable
     (concatenate 'string (build-target-name build-target)
                  (executable-suffix platform)))
    (t
     (error "Build target ~A has the kind ~S. This milestone emits executable build targets only."
            (build-target-name build-target)
            (build-target-kind build-target)))))

(defun object-path (source platform)
  "Return the file name of the object SOURCE compiles to."
  (object-file-name source (object-suffix platform)))

(defun dependency-file-path (language source)
  "Return the file name of the dependency file LANGUAGE writes for SOURCE, or
nil where the language discovers dependencies no such way."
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
