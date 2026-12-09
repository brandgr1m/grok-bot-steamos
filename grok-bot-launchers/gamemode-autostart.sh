#!/bin/bash
# Game Mode autostart. Waits until gamescope and Steam are up, then starts
# Grok Bot outside Steam. By default the window stays hidden and, if the Steam
# fallback had to run, focus is sent back to the library.
#
# Touch focus-at-boot to let Grok Bot take focus at startup instead.
# shortcut-gameid (written by the installer) is the steam://rungameid/ value
# for the fallback launch. This script never stops or signals Grok Bot.
set -euo pipefail
D="$(dirname "$(readlink -f "$0")")"
LOG="$D/autostart.log"
# gamescope reports this when the Steam UI itself is focused.
STEAM_UI_APPID=769
if [[ -f "$D/steam-ui-appid" ]]; then
  STEAM_UI_APPID="$(tr -d '[:space:]' < "$D/steam-ui-appid")"
fi

log() { echo "$(date '+%F %T') $*" >> "$LOG"; }

main_running() {
  local pids p cmd
  pids="$(pgrep -x grok-bot || true)"
  [[ -n "$pids" ]] || return 1
  for p in $pids; do
    cmd="$(tr '\0' ' ' < "/proc/$p/cmdline" 2>/dev/null || true)"
    if [[ "$cmd" != *"--type="* ]]; then
      return 0
    fi
  done
  return 1
}

gamescope_ready() {
  [[ -S /tmp/.X11-unix/X1 ]] || return 1
  pgrep -x steamwebhelper >/dev/null || return 1
  DISPLAY=:0 xprop -root GAMESCOPE_FOCUSED_APP >/dev/null 2>&1
}

for _ in $(seq 1 90); do
  gamescope_ready && break
  sleep 2
done
sleep 5

if main_running; then
  log "already running"
  exit 0
fi

log "direct start"
if [[ -e "$D/focus-at-boot" ]]; then
  "$D/gamemode-direct.sh" >> "$LOG" 2>&1 || true
else
  "$D/gamemode-direct.sh" --opened-at-login >> "$LOG" 2>&1 || true
fi

for _ in $(seq 1 25); do
  if main_running; then
    log "direct start ok"
    exit 0
  fi
  sleep 1
done

gid=""
if [[ -f "$D/shortcut-gameid" ]]; then
  gid="$(tr -d '[:space:]' < "$D/shortcut-gameid")"
fi
if [[ -z "$gid" ]]; then
  log "direct start FAILED and shortcut-gameid is missing; not launching through Steam"
  exit 1
fi

log "direct start FAILED; falling back to Steam launch"
if [[ ! -e "$D/focus-at-boot" ]]; then
  touch "$D/hidden-once"
fi
steam -ifrunning "steam://rungameid/$gid" || true
for _ in $(seq 1 40); do
  main_running && break
  sleep 0.5
done

if [[ ! -e "$D/focus-at-boot" ]]; then
  for _ in $(seq 1 20); do
    f="$(DISPLAY=:0 xprop -root GAMESCOPE_FOCUSED_APP 2>/dev/null | awk -F'= ' '{print $2}' || true)"
    if [[ -n "$f" && "$f" != "$STEAM_UI_APPID" ]]; then
      steam -ifrunning steam://open/games || true
      break
    fi
    sleep 0.5
  done
  rm -f "$D/hidden-once"
fi
