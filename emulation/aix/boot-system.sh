#!/bin/sh
# Boot an installed AIX 4.3 disk image on an emulated IBM RS/6000 7020 (40p)
# with FirmWorks Open Firmware, a serial console, and SSH on host port 2222.
# Usage: boot-system.sh [DISK-IMAGE] [FIRMWARE-ROM]
set -eu
script_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
disk="${1:-$script_dir/aix-4.3.qcow2}"
bios="${2:-$script_dir/q40pofw-serial.rom}"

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
    -nic user,model=pcnet,hostfwd=tcp::2222-:22
