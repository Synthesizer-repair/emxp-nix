#!/usr/bin/env bash
#
# emxp — run EMXP (emxpn.exe) by E-Synthesist under Wine, the way it expects.
#
# emxpn.exe is a 32-bit *Windows console* program (PE32/i386), not real DOS.
# Run it attached to a Linux terminal and ESC arrives as an escape sequence;
# run it in Wine's own console window and ESC arrives as VK_ESCAPE, the way
# it does on the Windows machines it was written for. This launcher forces
# the second mode.
#
# The proprietary emxpn.exe is NOT bundled. Get it from http://www.emxp.net
# and either run `emxp` from the directory containing it, or set EMXP_EXE.
#
# Env overrides:
#   EMXP_EXE          path to emxpn.exe   (default: search, see find_exe)
#   EMXP_HOME         state dir           (default: $XDG_DATA_HOME/emxp)
#   EMXP_WINEPREFIX   wine prefix         (default: $EMXP_HOME/prefix)
#   EMXP_WINEARCH     win32|win64         (default: win32 — matches the binary)
#   EMXP_REINSTALL=1  re-copy emxpn.exe into the prefix
#   EMXP_NO_NEWCONSOLE=1  run "wine emxpn.exe" directly (no fresh console window)
#
# Extra args pass through to EMXP, e.g.:
#   emxp -NOSIZING -SCREENREFRESH      (basic console mode, per vendor readme)
set -euo pipefail

EMXP_HOME="${EMXP_HOME:-${XDG_DATA_HOME:-$HOME/.local/share}/emxp}"
export WINEPREFIX="${EMXP_WINEPREFIX:-$EMXP_HOME/prefix}"
export WINEARCH="${EMXP_WINEARCH:-win32}"
export WINEDEBUG="${WINEDEBUG:--all}"
# EMXP needs neither Gecko nor Mono — don't nag, don't download.
export WINEDLLOVERRIDES="${WINEDLLOVERRIDES:-mscoree=d;mshtml=d}"

log()  { printf '\033[1;36m[emxp]\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31m[emxp] error:\033[0m %s\n' "$*" >&2; exit 1; }

find_exe() {
  if [ -n "${EMXP_EXE:-}" ]; then
    [ -f "$EMXP_EXE" ] && { printf '%s' "$EMXP_EXE"; return 0; }
    die "EMXP_EXE=$EMXP_EXE does not exist"
  fi
  local c
  for c in \
      "$PWD/emxpn.exe" \
      "$EMXP_HOME/emxpn.exe" \
      "$WINEPREFIX/drive_c/EMXP/emxpn.exe" \
      "$HOME/Documents/EMXP/emxpn.exe" \
      "$HOME/EMXP/emxpn.exe"; do
    [ -f "$c" ] && { printf '%s' "$c"; return 0; }
  done
  return 1
}

if [ -z "${DISPLAY:-}" ] && [ -z "${WAYLAND_DISPLAY:-}" ]; then
  die "no graphical session; EMXP needs a desktop to open its console window"
fi

# --- create the wine prefix on first run ---
if [ ! -f "$WINEPREFIX/system.reg" ]; then
  log "Creating Wine prefix at $WINEPREFIX (arch=$WINEARCH) ..."
  mkdir -p "$EMXP_HOME"
  wineboot --init >/dev/null 2>&1 || true
  wineserver -w 2>/dev/null || true
fi

# --- install emxpn.exe into the prefix so its config/working files persist ---
DEST_DIR="$WINEPREFIX/drive_c/EMXP"
mkdir -p "$DEST_DIR"
if [ ! -f "$DEST_DIR/emxpn.exe" ] || [ "${EMXP_REINSTALL:-0}" = 1 ]; then
  src="$(find_exe)" || die "emxpn.exe not found — download it from http://www.emxp.net, then run emxp from its directory or set EMXP_EXE=/path/to/emxpn.exe"
  log "Installing $(basename "$src") into prefix: $DEST_DIR"
  cp -f "$src" "$DEST_DIR/emxpn.exe"
fi

cd "$DEST_DIR"

# Host filesystem is reachable inside EMXP via the Z: drive (Wine maps Z:\ -> /),
# so disk images made with 'emxp-image' anywhere on disk are browsable there.
log "EMXP prefix : $WINEPREFIX"
log "Working dir : drive_c\\EMXP   (host files via Z:)"

if [ "${EMXP_NO_NEWCONSOLE:-0}" = 1 ]; then
  log "Starting EMXP (direct) ..."
  exec wine "$DEST_DIR/emxpn.exe" "$@"
fi

# 'start /wait /unix' makes Wine allocate a *new* console (a graphical conhost
# window), detached from this tty. That window delivers real Windows key
# events — VK_ESCAPE for ESC — instead of terminal escape sequences. /wait
# keeps this process alive until EMXP exits.
log "Starting EMXP in a Windows console window ..."
exec wine start /wait /unix "$DEST_DIR/emxpn.exe" "$@"
