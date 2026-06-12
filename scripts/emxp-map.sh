#!/usr/bin/env bash
#
# emxp-map — EXPERIMENTAL: expose a physical device directly to EMXP inside Wine.
#
# The vendor documents only the disk-image workflow (see 'emxp-image') because
# macOS Wine cannot pass raw sampler disks through. On *Linux*, Wine can back a
# drive letter with a real device node via dosdevices symlinks, so direct access
# *may* work here. It is unsupported and hardware-dependent — if EMXP's Disk
# Manager doesn't list the drive, fall back to 'emxp-image'.
#
# Usage:
#   emxp-map   <device> [letter]     # default letter: g
#   emxp-unmap [letter]              # (run this script as 'emxp-map unmap ...')
#
# Example:
#   emxp-map /dev/sdb g       # EMXP then sees drive G: backed by /dev/sdb
#   emxp-map unmap g
#
# Needs 'disk' group membership so Wine can open the
# device. Run EMXP with the same EMXP_WINEPREFIX so it sees the mapping.
set -euo pipefail

EMXP_HOME="${EMXP_HOME:-${XDG_DATA_HOME:-$HOME/.local/share}/emxp}"
WINEPREFIX="${EMXP_WINEPREFIX:-$EMXP_HOME/prefix}"
DOSDEV="$WINEPREFIX/dosdevices"

log() { printf '\033[1;36m[emxp-map]\033[0m %s\n' "$*" >&2; }
die() { printf '\033[1;31m[emxp-map] error:\033[0m %s\n' "$*" >&2; exit 1; }

[ -d "$WINEPREFIX" ] || die "wine prefix $WINEPREFIX not found — run 'emxp' once first"
mkdir -p "$DOSDEV"

sub="${1:-}"
if [ "$sub" = unmap ]; then
  letter="$(printf '%s' "${2:-g}" | tr '[:upper:]' '[:lower:]')"
  rm -f "$DOSDEV/${letter}:" "$DOSDEV/${letter}::" "$EMXP_HOME/mnt/$letter" 2>/dev/null || true
  rmdir "$EMXP_HOME/mnt/$letter" 2>/dev/null || true
  log "Unmapped drive ${letter^^}:"
  exit 0
fi

dev="$sub"
letter="$(printf '%s' "${2:-g}" | tr '[:upper:]' '[:lower:]')"
[ -n "$dev" ] || die "usage: emxp-map <device> [letter]   (or: emxp-map unmap [letter])"
[ -b "$dev" ] || die "$dev is not a block device"

mountpoint="$EMXP_HOME/mnt/$letter"
mkdir -p "$mountpoint"
# <letter>:  -> drive root (an empty dir; raw media has no Linux-mountable FS)
# <letter>:: -> the backing device node Wine opens for raw I/O
ln -sfn "$mountpoint" "$DOSDEV/${letter}:"
ln -sfn "$dev"        "$DOSDEV/${letter}::"

log "Mapped $dev -> Wine drive ${letter^^}:  (prefix: $WINEPREFIX)"
if [ ! -r "$dev" ] || [ ! -w "$dev" ]; then
  log "WARNING: you lack rw on $dev — add yourself to the 'disk' group, or EMXP can't open it."
fi
log "Launch EMXP and check the Disk Manager. If ${letter^^}: is absent, use 'emxp-image' instead."
