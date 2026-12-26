#!/bin/sh
# Create a 4 GiB qcow2 disk image for the AIX 4.3 QEMU guest.
# Usage: create-disk.sh [IMAGE-PATH]
set -eu
script_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
image="${1:-$script_dir/aix-4.3.qcow2}"
exec qemu-img create -f qcow2 "$image" 4G
