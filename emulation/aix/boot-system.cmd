@rem Boot an installed AIX 4.3 disk image on an emulated IBM RS/6000 7020 (40p)
@rem with FirmWorks Open Firmware, a serial console, and SSH on host port 2222.
@rem Usage: boot-system.cmd [DISK-IMAGE] [FIRMWARE-ROM]
@echo off
setlocal
set "DISK=%~1"
if "%DISK%"=="" set "DISK=%~dp0aix-4.3.qcow2"
set "BIOS=%~2"
if "%BIOS%"=="" set "BIOS=%~dp0q40pofw-serial.rom"

qemu-system-ppc ^
    -M 40p ^
    -bios "%BIOS%" ^
    -m 128 ^
    -vga none ^
    -nographic ^
    -serial mon:stdio ^
    -drive file="%DISK%",if=scsi,bus=0,unit=0,format=qcow2 ^
    -nic user,model=pcnet,hostfwd=tcp::2222-:22
exit /b %ERRORLEVEL%
