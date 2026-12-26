#!/bin/sh
# Boot the AIX 4.3 installer on an emulated IBM RS/6000 7020 (40p) with
# FirmWorks Open Firmware, a serial console, and no display.
# Usage: boot-installer.sh INSTALLATION-ISO [DISK-IMAGE] [FIRMWARE-ROM]
set -eu
if [ $# -lt 1 ]; then
    printf 'Usage: %s INSTALLATION-ISO [DISK-IMAGE] [FIRMWARE-ROM]\n' "$(basename "$0")" >&2
    exit 1
fi
script_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
iso="$1"
disk="${2:-$script_dir/aix-4.3.qcow2}"
bios="${3:-$script_dir/q40pofw-serial.rom}"

qemu="${QEMU_PPC:-}"
if [ -z "$qemu" ]; then
    if command -v qemu-system-ppc-aix >/dev/null 2>&1; then
        qemu=qemu-system-ppc-aix
    else
        qemu=qemu-system-ppc
    fi
fi

exec "$qemu" \
    -M 40p \
    -bios "$bios" \
    -m 128 \
    -vga none \
    -nographic \
    -serial mon:stdio \
    -drive "file=$disk,if=scsi,bus=0,unit=0,format=qcow2" \
    -drive "file=$iso,if=scsi,bus=0,unit=2,media=cdrom,readonly=on" \
    -nic user,model=pcnet,hostfwd=tcp::2222-:22
