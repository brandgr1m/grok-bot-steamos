#!/bin/bash
# Game Mode autostart for Grok Bot (run by grok-bot-gamemode.service).
# Starts Grok Bot hidden and OUTSIDE Steam (gamemode-direct.sh) so it isn't shown as a running
# game; the Grok Bot Top Bar Decky plugin is the indicator and opens it.
# Fallback: if the direct start fails, launch it through Steam the old way (hidden-once flag).
D="$(dirname "$(readlink -f "$0")")"
LOG="$D/autostart.log"
log() { echo "$(date '+%F %T') $*" >> "$LOG"; }
main_running() {
  for p in $(pgrep -x grok-bot); do
    tr '\0' ' ' < /proc/$p/cmdline 2>/dev/null | grep -q -- '--type=' || return 0
  done
  return 1
}
for i in $(seq 1 90); do
  [ -S /tmp/.X11-unix/X1 ] && pgrep -x steamwebhelper >/dev/null && DISPLAY=:0 xprop -root GAMESCOPE_FOCUSED_APP >/dev/null 2>&1 && break
  sleep 2
done
sleep 5
main_running && { log "already running"; exit 0; }
log "direct start"
"$D/gamemode-direct.sh" --opened-at-login >> "$LOG" 2>&1
for i in $(seq 1 25); do
  main_running && { log "direct start ok"; exit 0; }
  sleep 1
done
log "direct start FAILED; falling back to Steam launch"
touch "$D/hidden-once"
steam -ifrunning "steam://rungameid/17579646947558424576"
for i in $(seq 1 40); do main_running && break; sleep 0.5; done
for i in $(seq 1 20); do
  f=$(DISPLAY=:0 xprop -root GAMESCOPE_FOCUSED_APP 2>/dev/null | awk -F'= ' '{print $2}')
  if [ -n "$f" ] && [ "$f" != "769" ]; then steam -ifrunning steam://open/games; break; fi
  sleep 0.5
done
rm -f "$D/hidden-once"
