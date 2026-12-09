#!/bin/bash
export GTK_IM_MODULE=simple
unset XMODIFIERS QT_IM_MODULE
# One-shot flag written by gamemode-autostart.sh: start with the window hidden
# (Grok Bot's built-in --opened-at-login flag) so Game Mode focus never leaves Steam.
D="$(dirname "$(readlink -f "$0")")"
EXTRA=()
if [ -e "$D/hidden-once" ]; then
  rm -f "$D/hidden-once"
  EXTRA=(--opened-at-login)
fi
exec "$D/appimage-real" "${EXTRA[@]}" "$@"
