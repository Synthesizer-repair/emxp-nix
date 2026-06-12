#!/usr/bin/env bash
#
# emxp-image — image physical E-mu sampler media to/from a disk-image file.
#
# This is the vendor-recommended way to read & write sampler disks under Wine
# (see EMXPv311_macOSWine_manual.pdf, "READING AND WRITING SAMPLER HARD DISKS"):
# make a raw image of the physical media, edit that image inside EMXP, then
# write the image back. EMXP reads/writes ISO/IMG (hard-disk) and IMG/HFE
# (floppy) images directly. Works for USB floppy drives, SCSI2SD/CF/SD cards,
# Emulator-III CD-ROMs, etc.
#
# Usage:
#   emxp-image read  <device> <image-out>     # physical media  -> image file
#   emxp-image write <image-in> <device>      # image file -> physical media  (DESTRUCTIVE)
#   emxp-image list                           # show candidate removable devices
#
# Examples:
#   emxp-image read  /dev/sdb ~/EMXP/emax2_hd.iso
#   emxp-image write ~/EMXP/emax2_hd.iso /dev/sdb
#
# Reading/writing raw block devices needs membership of the 'disk' group
# or sudo. ddrescue never writes to the source on read.
set -euo pipefail

log()  { printf '\033[1;36m[emxp-image]\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31m[emxp-image] error:\033[0m %s\n' "$*" >&2; exit 1; }

# Prefix with sudo only when we lack direct access to the device.
as_root() {
  local dev="$1"; shift
  if [ -r "$dev" ] && [ -w "$dev" ]; then
    "$@"
  elif command -v sudo >/dev/null 2>&1; then
    log "no direct access to $dev — using sudo"
    sudo "$@"
  else
    die "no access to $dev and sudo not available; add yourself to the 'disk' group"
  fi
}

cmd="${1:-}"
case "$cmd" in
  list)
    log "Removable / non-system block devices:"
    lsblk -o NAME,SIZE,TYPE,RM,TRAN,MODEL,MOUNTPOINTS
    ;;

  read)
    dev="${2:-}"; out="${3:-}"
    [ -n "$dev" ] && [ -n "$out" ] || die "usage: emxp-image read <device> <image-out>"
    [ -b "$dev" ] || die "$dev is not a block device"
    mkdir -p "$(dirname "$out")"
    log "Imaging $dev -> $out  (read-only on source, with retries)"
    as_root "$dev" ddrescue --idirect --retry-passes=3 "$dev" "$out" "$out.mapfile"
    log "Done. Open '$out' in EMXP (browse via Z: to $(realpath "$out"))."
    ;;

  write)
    img="${2:-}"; dev="${3:-}"
    [ -n "$img" ] && [ -n "$dev" ] || die "usage: emxp-image write <image-in> <device>"
    [ -f "$img" ] || die "no such image: $img"
    [ -b "$dev" ] || die "$dev is not a block device"
    log "About to OVERWRITE this device:"
    lsblk -o NAME,SIZE,TYPE,RM,TRAN,MODEL,MOUNTPOINTS "$dev" >&2
    printf '\033[1;31mType the device path again to confirm write to %s: \033[0m' "$dev" >&2
    read -r confirm
    [ "$confirm" = "$dev" ] || die "confirmation did not match — aborted"
    log "Writing $img -> $dev ..."
    as_root "$dev" ddrescue --idirect --force "$img" "$dev"
    sync
    log "Done. You may unplug the media."
    ;;

  ""|-h|--help|help)
    sed -n '2,30p' "$0" | sed 's/^# \{0,1\}//'
    ;;

  *)
    die "unknown command '$cmd' (try: read | write | list)"
    ;;
esac
