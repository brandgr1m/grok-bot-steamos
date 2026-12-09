#!/bin/bash
# Default http/https handler (grokbot-open-link.desktop). Desktop Mode: plain Brave.
# Game Mode (gamescope): hand the URL to the Brave Steam shortcut so Steam brings it to the front.
D="$(dirname "$(readlink -f "$0")")"
URL="$1"
BRAVE=(flatpak run --branch=stable --arch=x86_64 --command=brave com.brave.Browser --no-default-browser-check)
if [ "$XDG_CURRENT_DESKTOP" = "gamescope" ] || pgrep -u "$(id -u)" -f start-gamescope-session >/dev/null 2>&1; then GAME=1; fi
ID64="$(cat "$D/brave-gameid" 2>/dev/null)"
if [ -z "$GAME" ] || [ -z "$ID64" ] || ! pgrep -x steam >/dev/null; then
  exec "${BRAVE[@]}" ${URL:+"$URL"}
fi
if pgrep -u "$(id -u)" -f '^/app/brave/brave( |$)' >/dev/null; then
  "${BRAVE[@]}" ${URL:+"$URL"} >/dev/null 2>&1 &   # running: forward the URL to it
  # Steam's rungameid on an already-running app only opens its library page, so ask Steam's UI to
  # switch to the running app instead (same call the Grok Bot Top Bar plugin uses).
  NODE="$(command -v node || ls /home/deck/.nvm/versions/node/*/bin/node 2>/dev/null | tail -1)"
  sleep 0.7
  if [ -n "$NODE" ] && TO=8000 "$NODE" "$D/brave-cdp.mjs" SharedJSContext "$D/brave-front.js" >/dev/null 2>&1; then exit 0; fi
  exec steam -ifrunning "steam://rungameid/$ID64"
fi
[ -n "$URL" ] && printf '%s' "$URL" > "$D/pending-url"
exec steam -ifrunning "steam://rungameid/$ID64"
