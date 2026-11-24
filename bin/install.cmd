@rem Install the standalone image for the current user: save it from the current
@rem source, then copy it to a directory on the path. The image is self-contained,
@rem so the installed copy needs neither SBCL nor this repository to run.
@rem
@rem An optional argument names another destination; without one the image goes
@rem to the user's own bin directory, which this host already has on the path.
@echo off
setlocal
set "DESTINATION=%~1"
if "%DESTINATION%"=="" set "DESTINATION=%USERPROFILE%\.local\bin"

call "%~dp0save-executable.cmd"
if errorlevel 1 exit /b %ERRORLEVEL%

if not exist "%DESTINATION%" mkdir "%DESTINATION%"
if errorlevel 1 exit /b %ERRORLEVEL%

copy /Y "%~dp0..\build\lispmake.exe" "%DESTINATION%\lispmake.exe" >nul
if errorlevel 1 exit /b %ERRORLEVEL%

echo Installed %DESTINATION%\lispmake.exe
where lispmake >nul 2>&1
if errorlevel 1 echo Notice: %DESTINATION% is not on the path, so the name lispmake will not resolve.
exit /b 0
