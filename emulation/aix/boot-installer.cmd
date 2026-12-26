@rem Boot the AIX 4.3 installer on an emulated IBM RS/6000 7020 (40p) with
@rem FirmWorks Open Firmware, a serial console, and no display.
@rem Usage: boot-installer.cmd INSTALLATION-ISO [DISK-IMAGE] [FIRMWARE-ROM]
@echo off
setlocal
set "ISO=%~1"
if "%ISO%"=="" (
    echo Usage: %~nx0 INSTALLATION-ISO [DISK-IMAGE] [FIRMWARE-ROM] >&2
    exit /b 1
)
set "DISK=%~2"
if "%DISK%"=="" set "DISK=%~dp0aix-4.3.qcow2"
set "BIOS=%~3"
if "%BIOS%"=="" set "BIOS=%~dp0q40pofw-serial.rom"

qemu-system-ppc ^
    -M 40p ^
    -bios "%BIOS%" ^
    -m 128 ^
    -vga none ^
    -nographic ^
    -serial mon:stdio ^
    -drive file="%DISK%",if=scsi,bus=0,unit=0,format=qcow2 ^
    -drive file="%ISO%",if=scsi,bus=0,unit=2,media=cdrom,readonly=on ^
    -nic user,model=pcnet,hostfwd=tcp::2222-:22
exit /b %ERRORLEVEL%
