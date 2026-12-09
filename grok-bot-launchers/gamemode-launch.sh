#!/bin/bash
# Game Mode launcher. GTK_IM_MODULE=simple stops the on-screen keyboard typing
# every key twice. Touch gtk-fix-off to skip that. A hidden-once file starts
# Grok Bot with its window hidden (--opened-at-login) for one launch.
set -euo pipefail
D="$(dirname "$(readlink -f "$0")")"
if [[ ! -e "$D/gtk-fix-off" ]]; then
  export GTK_IM_MODULE=simple
  unset XMODIFIERS QT_IM_MODULE
fi
EXTRA=()
if [[ -e "$D/hidden-once" ]]; then
  rm -f "$D/hidden-once"
  EXTRA+=(--opened-at-login)
fi
if [[ ! -e "$D/appimage-real" ]]; then
  echo "Grok Bot AppImage is not linked at $D/appimage-real" >&2
  exit 1
fi
exec "$D/appimage-real" "${EXTRA[@]}" "$@"
