#!/bin/bash
# Steam shortcut target for the link browser. Runs the browser under Steam so
# Game Mode gives it focus, Steam Input, and the Steam button. A pending URL
# left by open-link.sh is opened once. If the browser is already running, its
# windows are tagged with this shortcut's app id so Steam treats it as the
# running app. This script never stops or signals the browser or Grok Bot.
set -euo pipefail
D="$(dirname "$(readlink -f "$0")")"
URL=""
if [[ -f "$D/pending-url" ]]; then
  URL="$(cat "$D/pending-url")"
  rm -f "$D/pending-url"
fi

read_trim() {
  local path="$1"
  [[ -f "$path" ]] || return 0
  tr -d '[:space:]' < "$path"
}

ID="$(read_trim "$D/browser-appid")"
CLASS="$(read_trim "$D/browser-class")"
PATTERN=""
if [[ -f "$D/browser-pgrep" ]]; then
  PATTERN="$(tr -d '\n' < "$D/browser-pgrep")"
fi

browser_up() {
  [[ -n "$PATTERN" ]] || return 1
  pgrep -u "$(id -u)" -f "$PATTERN" >/dev/null 2>&1
}

if [[ ! -x "$D/browser-launch.sh" ]]; then
  echo "No browser launcher at $D/browser-launch.sh" >&2
  exit 1
fi

if [[ -n "$URL" ]] || ! browser_up; then
  if [[ -n "$URL" ]]; then
    "$D/browser-launch.sh" "$URL" >/dev/null 2>&1 &
  else
    "$D/browser-launch.sh" >/dev/null 2>&1 &
  fi
fi

tag() {
  [[ -n "$ID" && -n "$CLASS" ]] || return 0
  local w cur
  for w in $(xdotool search --class "$CLASS" 2>/dev/null || true); do
    cur="$(xprop -id "$w" STEAM_GAME 2>/dev/null || true)"
    case "$cur" in
      *"= $ID") ;;
      *) xprop -id "$w" -f STEAM_GAME 32c -set STEAM_GAME "$ID" >/dev/null 2>&1 || true ;;
    esac
  done
}

sleep 1
for _ in $(seq 1 30); do
  browser_up && break
  sleep 0.5
done
while browser_up; do
  tag
  sleep 2
done
