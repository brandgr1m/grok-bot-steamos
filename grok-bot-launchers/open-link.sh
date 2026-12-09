#!/bin/bash
# http/https handler. In Desktop Mode it runs the browser directly. In Game
# Mode it hands the URL to the browser's Steam shortcut so gamescope focuses
# it. browser-launch.sh, browser-gameid, browser-appid, browser-class and
# browser-pgrep are written by the installer.
set -euo pipefail
D="$(dirname "$(readlink -f "$0")")"
URL="${1:-}"

read_file() {
  local path="$1"
  [[ -f "$path" ]] || return 0
  tr -d '[:space:]' < "$path"
}

launch_browser() {
  if [[ ! -x "$D/browser-launch.sh" ]]; then
    echo "No browser launcher at $D/browser-launch.sh" >&2
    exit 1
  fi
  if [[ -n "$URL" ]]; then
    exec "$D/browser-launch.sh" "$URL"
  fi
  exec "$D/browser-launch.sh"
}

GAME=0
if [[ "${XDG_CURRENT_DESKTOP:-}" == gamescope || -n "${GAMESCOPE_WAYLAND_DISPLAY:-}" ]] || pgrep -u "$(id -u)" -f start-gamescope-session >/dev/null 2>&1; then
  GAME=1
fi

ID64="$(read_file "$D/browser-gameid")"
APPID="$(read_file "$D/browser-appid")"
PATTERN=""
if [[ -f "$D/browser-pgrep" ]]; then
  PATTERN="$(tr -d '\n' < "$D/browser-pgrep")"
fi

browser_up() {
  [[ -n "$PATTERN" ]] || return 1
  pgrep -u "$(id -u)" -f "$PATTERN" >/dev/null 2>&1
}

if [[ "$GAME" -eq 0 || -z "$ID64" ]] || ! pgrep -x steam >/dev/null 2>&1; then
  launch_browser
fi

if browser_up; then
  if [[ -n "$URL" ]]; then
    "$D/browser-launch.sh" "$URL" >/dev/null 2>&1 &
  else
    "$D/browser-launch.sh" >/dev/null 2>&1 &
  fi
  NODE="$(command -v node || true)"
  if [[ -n "$NODE" && "$APPID" =~ ^[0-9]+$ && -f "$D/cdp.mjs" ]]; then
    tmp="$(mktemp)"
    cat > "$tmp" <<EOF
(() => { const ID = ${APPID}; const S = SteamUIStore; S.SetRunningApp(ID); S.NavigateToRunningApp(); return true; })()
EOF
    if TO=8000 "$NODE" "$D/cdp.mjs" SharedJSContext "$tmp" >/dev/null 2>&1; then
      rm -f "$tmp"
      exit 0
    fi
    rm -f "$tmp"
  fi
  exec steam -ifrunning "steam://rungameid/$ID64"
fi

if [[ -n "$URL" ]]; then
  printf '%s' "$URL" > "$D/pending-url"
fi
exec steam -ifrunning "steam://rungameid/$ID64"
