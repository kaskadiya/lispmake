@rem Save a standalone executable image of lispmake into the build directory.
@rem The image is self-contained: it needs neither SBCL nor this repository to run.
@echo off
if not exist "%~dp0..\build" mkdir "%~dp0..\build"
sbcl --noinform --no-userinit --script "%~dp0save-executable.lisp" "%~dp0.." "%~dp0..\build\lispmake.exe"
exit /b %ERRORLEVEL%
