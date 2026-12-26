@rem Create a 4 GiB qcow2 disk image for the AIX 4.3 QEMU guest.
@rem Usage: create-disk.cmd [IMAGE-PATH]
@echo off
setlocal
set "IMAGE=%~1"
if "%IMAGE%"=="" set "IMAGE=%~dp0aix-4.3.qcow2"
qemu-img create -f qcow2 "%IMAGE%" 4G
exit /b %ERRORLEVEL%
