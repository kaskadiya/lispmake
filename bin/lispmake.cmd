@rem Launch lispmake with the SBCL implementation, without the user's init file
@rem and without a prompt for the debugger. Arguments are passed through.
@echo off
sbcl --noinform --no-userinit --script "%~dp0lispmake.lisp" "%~dp0.." %*
exit /b %ERRORLEVEL%
