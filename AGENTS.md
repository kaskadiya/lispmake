# Agent instructions

The governing specification for this repository is `agents.org`, at the repository
root. Read it in full before planning or editing anything here. It overrides any
default convention an agent would otherwise apply, including its own habits about
language choice, version control, documentation format, and naming.

This file exists only because the agent harness discovers `AGENTS.md` and does not
discover `agents.org`. It is a loader shim, not project documentation. Do not add
project documentation to it, and do not let it drift away from `agents.org`: when
the specification changes, this file follows, and `agents.org` remains the authority.

## Binding rules, restated

- The implementation language is Common Lisp, and Lisp only. Python is prohibited.
  Work that belongs in the shell is written in the shell's own language.
- Version control is Jujutsu. `main` receives milestone commits only. In-between
  work is committed on its own branch and merged into `main` afterwards.
- Documentation is org-mode. `README.org` is a readme and holds nothing else.
  Progress notes, rewrite history, and status belong in `AI.org`.
- The destination platforms are Windows, Void Linux, AIX 4.3, Solaris 2.6, and
  NetBSD. The platform layer is what makes each of them a module; no other layer
  names one.
- The license is BSD.
- Every name chosen — file, directory, script, function, variable, class, commit,
  branch — uses precise professional vocabulary, in the register of written
  specification. No slang, no casual shorthand, no clever or cute names.
- lispmake is a metabuild system. Do not reproduce the design errors of CMake.
  Lisp is the build description language; `lispmake.lisp` is the build file of a
  project, as a Makefile or justfile is. Ninja is the default generator; Makefile
  generation is also supported. The generator layer, the platform layer, and the
  language layer are each modular and independently extensible. The supported
  languages are C, C++, Perl, Java, and Lisp.
- External libraries are a last resort. Reimplement rather than depend unless no
  alternative exists.
- Design questions are put to the operator. Ask rather than assume, now and
  throughout the work.
