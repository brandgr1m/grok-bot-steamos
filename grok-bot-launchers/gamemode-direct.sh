#!/bin/bash
# Start Grok Bot in Game Mode outside Steam, so Steam does not list it as a
# running game. It runs on gamescope's game display (GROKBOT_DISPLAY, default :1)
# in its own transient user unit. gamescope gives that window app id 0, so it
# does not take focus by itself. Args are passed through, including
# --opened-at-login to start hidden.
set -euo pipefail
D="$(dirname "$(readlink -f "$0")")"
U="$(id -u)"
: "${HOME:?HOME is not set}"
export DISPLAY="${GROKBOT_DISPLAY:-:1}"
export XDG_CURRENT_DESKTOP=gamescope
export XDG_SESSION_DESKTOP=gamescope
export XDG_RUNTIME_DIR="/run/user/$U"
export DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$U/bus"
export HOME
systemctl --user reset-failed grok-bot-app.service 2>/dev/null || true
exec systemd-run --user --quiet --collect --unit=grok-bot-app -p KillMode=mixed \
  --setenv=DISPLAY --setenv=XDG_CURRENT_DESKTOP --setenv=XDG_SESSION_DESKTOP \
  --setenv=XDG_RUNTIME_DIR --setenv=DBUS_SESSION_BUS_ADDRESS --setenv=HOME \
  --setenv=PATH=/usr/local/bin:/usr/bin:/bin \
  --setenv=LANG="${LANG:-en_US.UTF-8}" \
  "$D/appimage" "$@"
