#!/bin/bash
# Start Grok Bot in Game Mode OUTSIDE Steam, so Steam does not list it as a running game.
# It runs on gamescope's second Xwayland server (:1, where games run) in its own transient
# user unit (grok-bot-app). gamescope gives it app id 0, so it never takes focus by itself;
# the "Grok Bot Top Bar" Decky plugin shows it on demand via GAMESCOPECTRL_BASELAYER_WINDOW.
# Args are passed through (e.g. --opened-at-login to start hidden).
D="$(dirname "$(readlink -f "$0")")"
U=$(id -u)
export DISPLAY="${GROKBOT_DISPLAY:-:1}" XDG_CURRENT_DESKTOP=gamescope XDG_SESSION_DESKTOP=gamescope \
       XDG_RUNTIME_DIR="/run/user/$U" DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$U/bus" HOME="${HOME:-/home/deck}"
systemctl --user reset-failed grok-bot-app.service 2>/dev/null
exec systemd-run --user --quiet --collect --unit=grok-bot-app -p KillMode=mixed \
  --setenv=DISPLAY --setenv=XDG_CURRENT_DESKTOP --setenv=XDG_SESSION_DESKTOP --setenv=XDG_RUNTIME_DIR \
  --setenv=DBUS_SESSION_BUS_ADDRESS --setenv=HOME --setenv=PATH=/usr/local/bin:/usr/bin:/bin --setenv=LANG="${LANG:-en_US.UTF-8}" \
  "$D/appimage" "$@"
