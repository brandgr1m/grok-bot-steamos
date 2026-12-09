#!/bin/bash
# Detached: restart Grok Bot outside Steam (direct launch), with fallback to the old Steam launch.
G=/home/deck/.local/share/grok-bot
LOG=/home/deck/grokbot-topbar/restart-job.log
log() { echo "$(date '+%T.%3N') $*" >> "$LOG"; }
export XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus
main_pid() {
  for p in $(pgrep -x grok-bot); do
    tr '\0' ' ' < /proc/$p/cmdline 2>/dev/null | grep -q -- '--type=' || { echo $p; return 0; }
  done
  return 1
}
foc() { DISPLAY=:0 xprop -root GAMESCOPE_FOCUSED_APP GAMESCOPE_FOCUSABLE_APPS GAMESCOPECTRL_BASELAYER_APPID 2>/dev/null | tr '\n' ' '; }
log "=== start; focus: $(foc)"
OLD=$(main_pid); log "old main pid=$OLD"
if [ -n "$OLD" ]; then
  kill "$OLD"
  for i in $(seq 1 30); do kill -0 "$OLD" 2>/dev/null || break; sleep 0.5; done
  if kill -0 "$OLD" 2>/dev/null; then log "old pid still alive after 15s; aborting (nothing changed)"; exit 1; fi
  log "old exited"
fi
sleep 2
log "direct launch"
"$G/gamemode-direct.sh" --opened-at-login >> "$LOG" 2>&1
OK=""
for i in $(seq 1 20); do NEW=$(main_pid) && { OK=1; break; }; sleep 1; done
if [ -z "$OK" ]; then
  log "DIRECT FAILED -> fallback steam launch"
  journalctl --user -u grok-bot-app --no-pager -n 30 >> "$LOG" 2>&1
  touch "$G/hidden-once"
  steam -ifrunning "steam://rungameid/17579646947558424576"
  for i in $(seq 1 40); do main_pid >/dev/null && break; sleep 0.5; done
  log "fallback main pid=$(main_pid)"
  rm -f "$G/hidden-once"
  exit 2
fi
log "direct ok: new main pid=$NEW unit=$(systemctl --user is-active grok-bot-app)"
for i in $(seq 1 12); do log "focus: $(foc)"; sleep 1; done
for d in :1 :0; do for w in $(DISPLAY=$d xdotool search --pid "$NEW" 2>/dev/null); do
  log "win $d $w $(DISPLAY=$d xwininfo -id $w | grep -E 'Map State|geometry' | tr -s ' ' | tr '\n' ' ')"; done; done
cp "$G/gamemode-autostart.new.sh" "$G/gamemode-autostart.sh" && log "installed new gamemode-autostart.sh"
log "=== done"
