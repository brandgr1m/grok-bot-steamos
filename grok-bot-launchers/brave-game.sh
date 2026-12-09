#!/bin/bash
# Steam shortcut target "Brave": runs Brave under Steam so Game Mode gives it focus, Steam Input
# (trackpad mouse, Steam+X keyboard) and the Steam button. Reads a pending URL left by open-link.sh.
# If a Brave instance is already running (started outside Steam) the new run only forwards the URL,
# so we tag that instance's windows with this shortcut's app id and keep running until Brave exits,
# which makes Steam treat it as the running app. Never kills anything.
D="$(dirname "$(readlink -f "$0")")"
URL=""
if [ -f "$D/pending-url" ]; then URL="$(cat "$D/pending-url")"; rm -f "$D/pending-url"; fi
ID="$(cat "$D/brave-appid" 2>/dev/null)"
brave_up() { pgrep -u "$(id -u)" -f '^/app/brave/brave( |$)' >/dev/null; }
# Already running and nothing to open: don't spawn an extra empty window.
if [ -n "$URL" ] || ! brave_up; then
  flatpak run --branch=stable --arch=x86_64 --command=brave com.brave.Browser --no-default-browser-check ${URL:+"$URL"} >/dev/null 2>&1 &
fi
tag() {
  [ -n "$ID" ] || return
  for w in $(xdotool search --class 'brave-browser' 2>/dev/null); do
    cur=$(xprop -id "$w" STEAM_GAME 2>/dev/null)
    case "$cur" in *"= $ID") ;; *) xprop -id "$w" -f STEAM_GAME 32c -set STEAM_GAME "$ID" 2>/dev/null ;; esac
  done
}
sleep 1
for i in $(seq 1 30); do brave_up && break; sleep 0.5; done
while brave_up; do tag; sleep 2; done
