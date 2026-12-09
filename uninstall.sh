#!/usr/bin/env bash
# Remove the Grok Bot SteamOS setup. The AppImage file and backups are kept.
# This script does not stop or signal Grok Bot.
set -euo pipefail

ROOT="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
# shellcheck source=lib/common.sh
source "$ROOT/lib/common.sh"

DRY_RUN=0
TARGET_HOME="${HOME}"
REMOVE_APPIMAGE=0
FORCE_VDF=0
DO_SHORTCUT=1
DO_PLUGIN=1
DO_LAUNCHERS=1
DO_AUTOSTART=1
DO_LINKS=1
SUMMARY_OK=()
SUMMARY_SKIP=()
SUMMARY_FAIL=()

usage() {
  cat <<'EOF'
Usage: uninstall.sh [options]

Removes the Grok Bot SteamOS setup installed by install.sh.
The AppImage file and the backups directory are kept.
Grok Bot is not stopped or signaled. Quit it from its own window.

  --dry-run                 print what would be removed
  --home PATH               home directory to clean (default: $HOME)
  --remove-appimage         also delete the AppImage file recorded by the installer
  --force-shortcut-file     edit shortcuts.vdf even if Steam is running
  --no-shortcut             leave the non-Steam shortcut and its art
  --no-plugin               leave the Decky plugin
  --no-launchers            leave the launcher scripts
  --no-autostart            leave Desktop and Game Mode autostart
  --no-links                leave the http/https handler
  --help
EOF
}

parse_args() {
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --help|-h) usage; exit 0 ;;
      --dry-run) DRY_RUN=1; shift ;;
      --home) [[ $# -ge 2 ]] || die "--home needs a path"; TARGET_HOME="$2"; shift 2 ;;
      --remove-appimage) REMOVE_APPIMAGE=1; shift ;;
      --keep-appimage) REMOVE_APPIMAGE=0; shift ;;
      --force-shortcut-file) FORCE_VDF=1; shift ;;
      --no-shortcut) DO_SHORTCUT=0; shift ;;
      --no-plugin) DO_PLUGIN=0; shift ;;
      --no-launchers) DO_LAUNCHERS=0; shift ;;
      --no-autostart) DO_AUTOSTART=0; shift ;;
      --no-links) DO_LINKS=0; shift ;;
      *) die "unknown option: $1 (see --help)" ;;
    esac
  done
}

steam_is_running() {
  pgrep -x steam >/dev/null 2>&1 && return 0
  pgrep -x steamwebhelper >/dev/null 2>&1 && return 0
  return 1
}

grok_in_front() {
  command -v xprop >/dev/null 2>&1 || return 1
  local foc aid
  foc="$(DISPLAY="${DISPLAY:-:0}" xprop -root GAMESCOPE_FOCUSED_APP 2>/dev/null | awk -F'= ' '{print $2}' || true)"
  [[ -n "$foc" ]] || return 1
  [[ "$foc" == "1999999999" ]] && return 0
  aid="${MANIFEST_shortcut_appid:-}"
  [[ -n "$aid" && "$foc" == "$aid" ]]
}

load_manifest() {
  local manifest="$GROK_DIR/install-manifest.json"
  [[ -f "$manifest" ]] || return 0
  python3 - "$manifest" > "$WORKDIR/manifest.env" <<'PY'
import json
import shlex
import sys
from pathlib import Path
data = json.loads(Path(sys.argv[1]).read_text(encoding="utf-8"))
keys = (
    "shortcut_appid", "shortcut_gameid", "browser_name", "browser_appid",
    "browser_gameid", "previous_http", "previous_https", "steam_user",
    "shortcuts_vdf", "grid_dir", "appimage", "plugin_dir", "links", "grok_dir",
)
for key in keys:
    value = data.get(key)
    if value not in ("", None):
        print(f"MANIFEST_{key}={shlex.quote(str(value))}")
PY
  set -a
  # shellcheck disable=SC1091
  source "$WORKDIR/manifest.env"
  set +a
}

lookup_steam() {
  local -a args=(steam-user --home "$TARGET_HOME")
  if [[ -n "${MANIFEST_steam_user:-}" ]]; then
    args+=(--steam-user "${MANIFEST_steam_user}")
  fi
  local info ok
  set +e
  info="$(python3 "$ROOT/scripts/steam_shortcut.py" "${args[@]}" 2>"$WORKDIR/steam-user.err")"
  set -e
  ok="$(json_get ok <<<"$info" 2>/dev/null || true)"
  if [[ "$ok" != "True" ]]; then
    log "Steam user data was not found. The shortcut file was left as it is."
    return 2
  fi
  SHORTCUTS_VDF="$(json_get shortcuts <<<"$info")"
  GRID_DIR="$(json_get grid <<<"$info")"
  local exists
  exists="$(json_get userdata_exists <<<"$info")"
  if [[ "$exists" != "True" || ! -f "$SHORTCUTS_VDF" ]]; then
    log "No shortcuts.vdf to edit."
    SHORTCUTS_VDF=""
    return 0
  fi
}

remove_grid() {
  local appid="$1"
  [[ -n "$appid" && -n "${GRID_DIR:-}" ]] || return 0
  local name
  for name in "${appid}p.png" "${appid}.png" "${appid}_hero.png" "${appid}_logo.png" "${appid}_icon.png" "${appid}_icon.jpg"; do
    remove_path "$GRID_DIR/$name"
  done
}

remove_vdf_entry() {
  local name="$1" exe="$2" appid="$3"
  [[ -n "$SHORTCUTS_VDF" && -f "$SHORTCUTS_VDF" ]] || return 0
  local -a args=(remove --vdf "$SHORTCUTS_VDF" --name "$name" --exe "$exe")
  if [[ "$appid" =~ ^[0-9]+$ ]]; then
    args+=(--appid "$appid")
  fi
  if [[ "$DRY_RUN" == 1 ]]; then
    args+=(--dry-run)
  else
    backup_file "$SHORTCUTS_VDF"
  fi
  local out removed
  out="$(python3 "$ROOT/scripts/steam_shortcut.py" "${args[@]}")"
  removed="$(json_get removed <<<"$out")"
  if [[ -n "$name" ]]; then
    log "shortcuts.vdf: removed ${removed:-0} ${name} shortcut(s)"
  else
    log "shortcuts.vdf: removed ${removed:-0} shortcut(s)"
  fi
}

step_links() {
  [[ "$DO_LINKS" == 1 ]] || { log "link handler left in place"; return 10; }
  local desktop="$TARGET_HOME/.local/share/applications/grokbot-open-link.desktop"
  if is_live_home && command -v xdg-mime >/dev/null 2>&1 && ours "$desktop"; then
    local current
    current="$(xdg-mime query default x-scheme-handler/http || true)"
    if [[ "$current" == grokbot-open-link.desktop && -n "${MANIFEST_previous_http:-}" ]]; then
      run xdg-mime default "${MANIFEST_previous_http}" x-scheme-handler/http || true
    fi
    current="$(xdg-mime query default x-scheme-handler/https || true)"
    if [[ "$current" == grokbot-open-link.desktop && -n "${MANIFEST_previous_https:-}" ]]; then
      run xdg-mime default "${MANIFEST_previous_https}" x-scheme-handler/https || true
    fi
  fi
  if ours "$desktop"; then
    remove_path "$desktop"
  else
    log "no link handler desktop file"
  fi
}

step_autostart() {
  [[ "$DO_AUTOSTART" == 1 ]] || { log "autostart left in place"; return 10; }
  local auto="$TARGET_HOME/.config/autostart/grok-bot.desktop"
  local unit="$TARGET_HOME/.config/systemd/user/grok-bot-gamemode.service"
  local apps="$TARGET_HOME/.local/share/applications/grok-bot.desktop"
  if [[ -f "$unit" ]] && ours "$unit"; then
    if is_live_home; then
      # Disable only. Do not stop the unit: a running start script must not
      # take Grok Bot down with it.
      systemctl --user disable grok-bot-gamemode.service >/dev/null 2>&1 || true
      run systemctl --user daemon-reload
    fi
    remove_path "$unit"
  else
    log "no Game Mode unit"
  fi
  if ours "$auto"; then
    remove_path "$auto"
  else
    log "no desktop autostart entry"
  fi
  if ours "$apps"; then
    remove_path "$apps"
  fi
}

step_plugin() {
  [[ "$DO_PLUGIN" == 1 ]] || { log "plugin left in place"; return 10; }
  local dest="${MANIFEST_plugin_dir:-$TARGET_HOME/homebrew/plugins/grokbot-topbar}"
  if [[ ! -d "$dest" ]]; then
    log "plugin is not installed"
    return 0
  fi
  [[ "$dest" == */grokbot-topbar ]] || { log "refusing to remove $dest"; return 2; }
  remove_path "$dest"
  if [[ "$DRY_RUN" == 1 ]]; then
    log "would reload Decky when Grok Bot is not in front"
    return 0
  fi
  if ! is_live_home; then
    log "Decky reload skipped because --home is not the live home"
    return 0
  fi
  if grok_in_front; then
    log "Grok Bot is in front. Decky was not reloaded. Restart it when Grok Bot is not the focused app."
    return 0
  fi
  if systemctl --user cat plugin_loader.service >/dev/null 2>&1; then
    systemd-run --user --quiet --collect --unit=grokbot-setup-reload -- systemctl --user restart plugin_loader \
      || log "Could not reload Decky. Restart it when Grok Bot is not in front."
  fi
}

step_shortcut() {
  [[ "$DO_SHORTCUT" == 1 ]] || { log "shortcut left in place"; return 10; }
  lookup_steam || return 2
  if [[ -n "${SHORTCUTS_VDF:-}" ]] && steam_is_running && [[ "$FORCE_VDF" != 1 ]]; then
    log "Steam is running, so the non-Steam shortcut was left in place."
    log "Quit Steam completely, then run uninstall.sh again to remove it."
    return 2
  fi
  if [[ -n "${SHORTCUTS_VDF:-}" ]]; then
    remove_vdf_entry "Grok Bot" "$GROK_DIR/appimage" "${MANIFEST_shortcut_appid:-}"
    remove_vdf_entry "${MANIFEST_browser_name:-}" "$GROK_DIR/browser-game.sh" "${MANIFEST_browser_appid:-}"
  fi
  remove_grid "${MANIFEST_shortcut_appid:-}"
  remove_grid "${MANIFEST_browser_appid:-}"
}

step_launchers() {
  [[ "$DO_LAUNCHERS" == 1 ]] || { log "launchers left in place"; return 10; }
  local file target
  if [[ "$REMOVE_APPIMAGE" == 1 ]]; then
    target="${MANIFEST_appimage:-}"
    if [[ -z "$target" && -L "$GROK_DIR/appimage-real" ]]; then
      target="$(readlink -f "$GROK_DIR/appimage-real" || true)"
    fi
    if [[ -n "$target" && -f "$target" ]]; then
      remove_path "$target"
    else
      log "no AppImage file recorded"
    fi
  else
    log "kept the AppImage file"
  fi
  if [[ -L "$GROK_DIR/appimage-real" || -e "$GROK_DIR/appimage-real" ]]; then
    remove_path "$GROK_DIR/appimage-real"
  fi
  for file in appimage gamemode-launch.sh gamemode-direct.sh gamemode-autostart.sh open-link.sh browser-game.sh browser-launch.sh cdp.mjs \
    shortcut-appid shortcut-gameid browser-appid browser-gameid browser-class browser-pgrep browser-cmd.json \
    gtk-fix-off focus-at-boot hidden-once pending-url autostart.log; do
    remove_path "$GROK_DIR/$file"
  done
  remove_path "$GROK_DIR/library"
}

print_summary() {
  log ""
  log "Summary"
  log "  removed: ${SUMMARY_OK[*]:-none}"
  log "  unchanged: ${SUMMARY_SKIP[*]:-none}"
  log "  failed: ${SUMMARY_FAIL[*]:-none}"
  log "  backup: $BACKUP_DIR"
  log "  dry-run: $DRY_RUN"
  if pgrep -x grok-bot >/dev/null 2>&1; then
    log "Grok Bot is still running. Quit it from its window when you want it closed."
  fi
  if [[ ${#SUMMARY_FAIL[@]} -gt 0 ]]; then
    log "One or more pieces are still in place. The lines above say which."
    return 2
  fi
}

main() {
  parse_args "$@"
  [[ -d "$TARGET_HOME" ]] || die "home does not exist: $TARGET_HOME"
  TARGET_HOME="$(cd "$TARGET_HOME" && pwd)"
  GROK_DIR="$TARGET_HOME/.local/share/grok-bot"
  local stamp
  stamp="$(date +%Y%m%d-%H%M%S)"
  BACKUP_DIR="$GROK_DIR/backups/uninstall-$stamp"
  WORKDIR="$(mktemp -d)"
  # shellcheck disable=SC2064
  trap 'rm -rf "$WORKDIR"' EXIT
  export DRY_RUN TARGET_HOME GROK_DIR ROOT BACKUP_DIR WORKDIR
  command -v python3 >/dev/null 2>&1 || die "python3 is required"
  load_manifest
  if [[ "${MANIFEST_grok_dir:-}" != "" && "${MANIFEST_grok_dir}" != "$GROK_DIR" ]]; then
    log "Manifest home differs from --home. Cleaning $GROK_DIR."
  fi
  log "Remove Grok Bot SteamOS setup"
  if [[ "$DRY_RUN" == 1 ]]; then
    log "dry-run: no files will be changed"
  fi
  run_step "Links" step_links
  run_step "Autostart" step_autostart
  run_step "Plugin" step_plugin
  run_step "Shortcut" step_shortcut
  run_step "Launchers" step_launchers
  if [[ " ${SUMMARY_FAIL[*]:-} " == *" Shortcut "* ]]; then
    log "left $GROK_DIR/install-manifest.json so a later run can remove the shortcut"
  else
    remove_path "$GROK_DIR/install-manifest.json"
  fi
  print_summary
}

main "$@"
