#!/usr/bin/env bash
# Install Grok Bot on a Steam Deck or Steam Machine.
# The script never prompts and never signals Grok Bot. Flags are the desired
# setup: pass the matching --no-* flag to turn a piece off. Optional pieces
# that you do not mention are left as they are.
set -euo pipefail

ROOT="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
# shellcheck source=lib/common.sh
source "$ROOT/lib/common.sh"

DRY_RUN=0
PREFLIGHT_ONLY=0
TARGET_HOME="${HOME}"
LAUNCHERS=on
GTK_FIX=on
SHORTCUT=on
ART=ensure
DESKTOP_AUTOSTART=keep
GAMEMODE_AUTOSTART=keep
FOCUS_AT_BOOT=keep
PLUGIN=keep
LINKS=keep
DO_DOWNLOAD=0
BUILD_PLUGIN=0
PLUGIN_LIVE=0
RELOAD_DECKY=1
FORCE_VDF=0
APPIMAGE_ARG=""
APPIMAGE_DIR=""
ART_DIR=""
STEAM_USER_ARG=""
BACKUP_DIR_ARG=""
BROWSER_CMD=""
BROWSER_CLASS=""
BROWSER_PGREP=""
BROWSER_NAME=""
APPIMAGE_PATH=""
SHORTCUT_APPID=""
SHORTCUT_GAMEID=""
BROWSER_APPID=""
BROWSER_GAMEID=""
STEAM_ACCOUNT=""
SHORTCUTS_VDF=""
GRID_DIR=""
SUMMARY_OK=()
SUMMARY_SKIP=()
SUMMARY_FAIL=()

usage() {
  cat <<'EOF'
Usage: install.sh [options]

Sets up Grok Bot for SteamOS Game Mode. Nothing is asked interactively.
The script does not stop or signal Grok Bot.

Core pieces default to on. Optional pieces stay as they are unless a flag
turns them on or off. Running the same command again is safe.

Presets (applied first, then individual flags override them):
  --preset owner     launchers, shortcut, art if missing, both autostarts,
                     no focus steal, top bar plugin, Brave links
  --preset minimal   launchers, shortcut, art if missing; autostart, plugin,
                     and links off

AppImage:
  --appimage PATH    use this AppImage
  --download         download the current stable AppImage when none is found
  --no-download      do not download (default)
  --appimage-dir DIR directory for a download (default: ~/Applications)

Pieces:
  --launchers / --no-launchers
  --gtk-fix / --no-gtk-fix          Game Mode double-typing fix (default on)
  --shortcut / --no-shortcut
  --art / --no-art                  --art replaces grid images; the default
                                    fills them in only when they are missing
  --art-dir DIR                     grid.png, wide.png, hero.png, logo.png, icon.png
  --desktop-autostart / --no-desktop-autostart
  --gamemode-autostart / --no-gamemode-autostart
  --focus-at-boot / --no-focus-at-boot
  --plugin / --no-plugin
  --build-plugin                    npm install && npm run build first
  --plugin-live                     also install through Decky's UI debugger
  --no-reload-decky
  --links MODE                      none, brave, firefox, chromium, or custom
  --no-links                        same as --links none
  --browser-cmd CMD                 required for --links custom
  --browser-class CLASS             xdotool window class
  --browser-pgrep REGEX             process match for an already-open browser
  --browser-name NAME               Steam shortcut name

Steam:
  --steam-user ID                   userdata id, or the 64-bit Steam id
  --force-shortcut-file             write shortcuts.vdf even if Steam is running
                                    (Steam will overwrite it when it quits)

Other:
  --home PATH                       install under this home (default: $HOME)
  --backup-dir PATH
  --dry-run                         print what would change
  --preflight                       print checks and exit
  --help
EOF
}

apply_preset() {
  case "$1" in
    owner)
      LAUNCHERS=on
      GTK_FIX=on
      SHORTCUT=on
      ART=ensure
      DESKTOP_AUTOSTART=on
      GAMEMODE_AUTOSTART=on
      FOCUS_AT_BOOT=off
      PLUGIN=on
      LINKS=brave
      ;;
    minimal)
      LAUNCHERS=on
      GTK_FIX=on
      SHORTCUT=on
      ART=ensure
      DESKTOP_AUTOSTART=off
      GAMEMODE_AUTOSTART=off
      FOCUS_AT_BOOT=off
      PLUGIN=off
      LINKS=none
      ;;
    *)
      die "unknown preset: $1 (use owner or minimal)"
      ;;
  esac
}

parse_args() {
  local preset="" prev="" arg
  for arg in "$@"; do
    if [[ "$prev" == "--preset" ]]; then
      preset="$arg"
    fi
    prev="$arg"
  done
  if [[ -n "$preset" ]]; then
    apply_preset "$preset"
  fi
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --help|-h) usage; exit 0 ;;
      --dry-run) DRY_RUN=1; shift ;;
      --preflight) PREFLIGHT_ONLY=1; shift ;;
      --home) [[ $# -ge 2 ]] || die "--home needs a path"; TARGET_HOME="$2"; shift 2 ;;
      --backup-dir) [[ $# -ge 2 ]] || die "--backup-dir needs a path"; BACKUP_DIR_ARG="$2"; shift 2 ;;
      --steam-user) [[ $# -ge 2 ]] || die "--steam-user needs an id"; STEAM_USER_ARG="$2"; shift 2 ;;
      --preset)
        [[ $# -ge 2 ]] || die "--preset needs owner or minimal"
        shift 2
        ;;
      --appimage) [[ $# -ge 2 ]] || die "--appimage needs a path"; APPIMAGE_ARG="$2"; shift 2 ;;
      --appimage-dir) [[ $# -ge 2 ]] || die "--appimage-dir needs a path"; APPIMAGE_DIR="$2"; shift 2 ;;
      --download) DO_DOWNLOAD=1; shift ;;
      --no-download) DO_DOWNLOAD=0; shift ;;
      --launchers) LAUNCHERS=on; shift ;;
      --no-launchers) LAUNCHERS=off; shift ;;
      --gtk-fix) GTK_FIX=on; shift ;;
      --no-gtk-fix) GTK_FIX=off; shift ;;
      --shortcut) SHORTCUT=on; shift ;;
      --no-shortcut) SHORTCUT=off; shift ;;
      --art) ART=on; shift ;;
      --no-art) ART=off; shift ;;
      --art-dir) [[ $# -ge 2 ]] || die "--art-dir needs a path"; ART_DIR="$2"; shift 2 ;;
      --desktop-autostart) DESKTOP_AUTOSTART=on; shift ;;
      --no-desktop-autostart) DESKTOP_AUTOSTART=off; shift ;;
      --gamemode-autostart) GAMEMODE_AUTOSTART=on; shift ;;
      --no-gamemode-autostart) GAMEMODE_AUTOSTART=off; shift ;;
      --focus-at-boot) FOCUS_AT_BOOT=on; shift ;;
      --no-focus-at-boot) FOCUS_AT_BOOT=off; shift ;;
      --plugin) PLUGIN=on; shift ;;
      --no-plugin) PLUGIN=off; shift ;;
      --build-plugin) BUILD_PLUGIN=1; PLUGIN=on; shift ;;
      --plugin-live) PLUGIN_LIVE=1; PLUGIN=on; shift ;;
      --no-reload-decky) RELOAD_DECKY=0; shift ;;
      --links) [[ $# -ge 2 ]] || die "--links needs a mode"; LINKS="$2"; shift 2 ;;
      --no-links) LINKS=none; shift ;;
      --browser-cmd) [[ $# -ge 2 ]] || die "--browser-cmd needs a command"; BROWSER_CMD="$2"; shift 2 ;;
      --browser-class) [[ $# -ge 2 ]] || die "--browser-class needs a class"; BROWSER_CLASS="$2"; shift 2 ;;
      --browser-pgrep) [[ $# -ge 2 ]] || die "--browser-pgrep needs a regex"; BROWSER_PGREP="$2"; shift 2 ;;
      --browser-name) [[ $# -ge 2 ]] || die "--browser-name needs a name"; BROWSER_NAME="$2"; shift 2 ;;
      --force-shortcut-file) FORCE_VDF=1; shift ;;
      --) shift; break ;;
      *) die "unknown option: $1 (see --help)" ;;
    esac
  done
  case "$LINKS" in
    keep|none|brave|firefox|chromium|custom) ;;
    *) die "--links must be none, brave, firefox, chromium, or custom" ;;
  esac
  if [[ "$LINKS" == custom && -z "$BROWSER_CMD" ]]; then
    die "--links custom needs --browser-cmd"
  fi
}

steam_is_running() {
  pgrep -x steam >/dev/null 2>&1 && return 0
  pgrep -x steamwebhelper >/dev/null 2>&1 && return 0
  return 1
}

decky_installed() {
  [[ -e "$TARGET_HOME/homebrew/services/PluginLoader" ]] && return 0
  if is_live_home; then
    systemctl --user cat plugin_loader.service >/dev/null 2>&1 && return 0
    systemctl cat plugin_loader.service >/dev/null 2>&1 && return 0
  fi
  return 1
}

grok_in_front() {
  command -v xprop >/dev/null 2>&1 || return 1
  local foc aid
  foc="$(DISPLAY="${DISPLAY:-:0}" xprop -root GAMESCOPE_FOCUSED_APP 2>/dev/null | awk -F'= ' '{print $2}' || true)"
  [[ -n "$foc" ]] || return 1
  [[ "$foc" == "1999999999" ]] && return 0
  aid="${SHORTCUT_APPID:-${MANIFEST_shortcut_appid:-}}"
  [[ -n "$aid" && "$foc" == "$aid" ]]
}

session_kind() {
  if [[ "${XDG_CURRENT_DESKTOP:-}" == gamescope || "${XDG_SESSION_DESKTOP:-}" == gamescope || -n "${GAMESCOPE_WAYLAND_DISPLAY:-}" ]]; then
    printf 'gamescope\n'
    return
  fi
  if pgrep -x gamescope >/dev/null 2>&1; then
    printf 'gamescope\n'
    return
  fi
  if [[ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]]; then
    printf 'desktop\n'
    return
  fi
  printf 'unknown\n'
}

os_pretty() {
  if [[ -r /etc/os-release ]]; then
    awk -F= '/^PRETTY_NAME=/{gsub(/"/,"",$2); print $2; exit}' /etc/os-release
  else
    printf 'unknown\n'
  fi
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
    "shortcuts_vdf", "grid_dir", "appimage", "plugin_dir", "links",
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

preflight() {
  local app="not found"
  if [[ -n "$APPIMAGE_ARG" && -f "$APPIMAGE_ARG" ]]; then
    app="$APPIMAGE_ARG"
  elif [[ -e "$GROK_DIR/appimage-real" ]]; then
    app="$(readlink -f "$GROK_DIR/appimage-real" || true)"
  fi
  log "user: $(id -un)"
  log "home: $TARGET_HOME"
  log "os: $(os_pretty)"
  log "session: $(session_kind)"
  if decky_installed; then
    log "decky: installed"
  else
    log "decky: not installed"
  fi
  log "appimage: ${app:-not found}"
  log "steam_account: ${MANIFEST_steam_user:-unknown}"
  if steam_is_running; then
    log "steam_running: yes"
  else
    log "steam_running: no"
  fi
  if pgrep -x grok-bot >/dev/null 2>&1; then
    log "grok_running: yes"
  else
    log "grok_running: no"
  fi
  log "python3: $(command -v python3 || echo missing)"
  log "node: $(command -v node || echo missing)"
  log "curl: $(command -v curl || echo missing)"
  log "xprop: $(command -v xprop || echo missing)"
  log "xdotool: $(command -v xdotool || echo missing)"
}

render_template() {
  local src="$1"
  local dest="$2"
  local mode="$3"
  python3 - "$src" "$GROK_DIR" <<'PY' | write_if_changed "$dest" "$mode"
import pathlib
import sys
src, grok = sys.argv[1:]
sys.stdout.write(pathlib.Path(src).read_text(encoding="utf-8").replace("@GROK_DIR@", grok))
PY
}

art_file() {
  local name="$1"
  if [[ -n "$ART_DIR" && -f "$ART_DIR/$name" ]]; then
    printf '%s\n' "$ART_DIR/$name"
    return
  fi
  printf '%s\n' "$ROOT/assets/library/$name"
}

copy_art_file() {
  local src="$1"
  local dest="$2"
  [[ -f "$src" ]] || return 0
  if [[ "$ART" == off ]]; then
    return 0
  fi
  if [[ "$ART" == ensure && -f "$dest" ]]; then
    log "kept $dest"
    return 0
  fi
  install_file "$src" "$dest" 644
}

remove_grid_art() {
  local appid="$1"
  local grid="$2"
  [[ -n "$appid" && -n "$grid" && "$appid" != "None" ]] || return 0
  remove_path "$grid/${appid}p.png"
  remove_path "$grid/${appid}.png"
  remove_path "$grid/${appid}_hero.png"
  remove_path "$grid/${appid}_logo.png"
  remove_path "$grid/${appid}_icon.png"
  remove_path "$grid/${appid}_icon.jpg"
}

place_art() {
  local appid="$1"
  local grid="$2"
  [[ "$ART" == off ]] && return 0
  [[ -n "$grid" ]] || return 0
  if [[ "$DRY_RUN" == 0 ]]; then
    mkdir -p "$grid"
  fi
  copy_art_file "$(art_file grid.png)" "$grid/${appid}p.png"
  copy_art_file "$(art_file wide.png)" "$grid/${appid}.png"
  copy_art_file "$(art_file hero.png)" "$grid/${appid}_hero.png"
  copy_art_file "$(art_file logo.png)" "$grid/${appid}_logo.png"
  copy_art_file "$(art_file icon.png)" "$grid/${appid}_icon.png"
}

lookup_steam() {
  local -a args=(steam-user --home "$TARGET_HOME")
  local err info ok
  if [[ -n "$STEAM_USER_ARG" ]]; then
    args+=(--steam-user "$STEAM_USER_ARG")
  fi
  err="$WORKDIR/steam-user.err"
  set +e
  info="$(python3 "$ROOT/scripts/steam_shortcut.py" "${args[@]}" 2>"$err")"
  set -e
  ok="$(json_get ok <<<"$info" 2>/dev/null || true)"
  if [[ "$ok" != "True" ]]; then
    log "Could not find a Steam user under $TARGET_HOME."
    if [[ -s "$err" ]]; then
      cat "$err" >&2
    fi
    local message
    message="$(json_get error <<<"$info" 2>/dev/null || true)"
    [[ -n "$message" ]] && log "$message"
    return 2
  fi
  STEAM_ACCOUNT="$(json_get account_id <<<"$info")"
  SHORTCUTS_VDF="$(json_get shortcuts <<<"$info")"
  GRID_DIR="$(json_get grid <<<"$info")"
  remember STEAM_ACCOUNT "$STEAM_ACCOUNT"
  remember SHORTCUTS_VDF "$SHORTCUTS_VDF"
  remember GRID_DIR "$GRID_DIR"
  local exists
  exists="$(json_get userdata_exists <<<"$info")"
  if [[ "$exists" != "True" ]]; then
    log "Steam user $STEAM_ACCOUNT has no userdata folder yet."
    log "Sign in to Steam once, then run this again."
    return 2
  fi
}

try_cdp_shortcut() {
  local name="$1" exe="$2" startdir="$3" icon="$4"
  local node js out
  node="$(command -v node || true)"
  [[ -n "$node" ]] || return 1
  curl -fsS --max-time 2 http://127.0.0.1:8080/json >/dev/null 2>&1 || return 1
  js="$(mktemp)"
  python3 - "$name" "$exe" "$startdir" "$icon" > "$js" <<'PY'
import json
import sys
name, exe, startdir, icon = sys.argv[1:5]
print(
    "(async () => {\n"
    "  const id = await SteamClient.Apps.AddShortcut(%s, %s, %s, \"\");\n"
    "  const icon = %s;\n"
    "  if (icon) { try { await SteamClient.Apps.SetShortcutIcon(id, icon); } catch (e) {} }\n"
    "  return {id: id};\n"
    "})()\n" % (json.dumps(name), json.dumps(exe), json.dumps(startdir), json.dumps(icon))
)
PY
  set +e
  out="$(TO=20000 "$node" "$ROOT/scripts/cdp.mjs" SharedJSContext "$js" 2>/dev/null)"
  set -e
  rm -f "$js"
  python3 -c 'import json,sys
raw=sys.stdin.read().strip()
if not raw:
    sys.exit(1)
data=json.loads(raw)
if isinstance(data, dict):
    data=data.get("id", data.get("value"))
if isinstance(data, dict):
    data=data.get("id")
if not isinstance(data, int) or data < 100000:
    sys.exit(1)
print(data)' <<<"$out"
}

ensure_shortcut() {
  local prefix="$1" name="$2" exe="$3" startdir="$4" icon="$5" id_file="$6" game_file="$7"
  lookup_steam || return 2
  local found_json="" existing_id="" existing_exe="" appid="" gameid="" prev=""
  if [[ -f "$SHORTCUTS_VDF" ]]; then
    set +e
    found_json="$(python3 "$ROOT/scripts/steam_shortcut.py" find --vdf "$SHORTCUTS_VDF" --name "$name" --exe "$exe" 2>/dev/null)"
    local found_rc=$?
    set -e
    if [[ "$found_rc" -eq 0 ]]; then
      existing_id="$(json_get appid <<<"$found_json")"
      existing_exe="$(json_get exe <<<"$found_json")"
    elif [[ "$found_rc" -eq 2 ]]; then
      log "Could not read $SHORTCUTS_VDF. It was not modified."
      return 2
    fi
  fi
  if steam_is_running && [[ "$FORCE_VDF" != 1 ]]; then
    if [[ -n "$existing_id" ]]; then
      appid="$existing_id"
      if [[ -n "$existing_exe" && "$existing_exe" != "$exe" ]]; then
        log "Steam is running. The $name shortcut still points at $existing_exe."
        log "Quit Steam completely, then run this again to point it at $exe."
      else
        log "Steam is running. Kept the existing $name shortcut (app id $appid)."
      fi
    else
      local cdp_id=""
      set +e
      cdp_id="$(try_cdp_shortcut "$name" "$exe" "$startdir" "$icon")"
      set -e
      if [[ "$cdp_id" =~ ^[0-9]+$ ]]; then
        appid="$cdp_id"
        log "Added the $name shortcut through Steam (app id $appid)."
      else
        log "Steam is running, so shortcuts.vdf cannot be edited safely."
        log "Quit Steam completely (Desktop Mode: Steam menu, Exit) and run this again."
        log "A Game Mode session can add the shortcut only when Steam's debugger is open on 127.0.0.1:8080."
        return 2
      fi
    fi
    gameid="$(python3 "$ROOT/scripts/steam_shortcut.py" gameid --appid "$appid")"
  else
    if steam_is_running; then
      warn "writing shortcuts.vdf while Steam is running. Steam will overwrite this file when it quits."
    fi
    local err up rc
    err="$WORKDIR/upsert.err"
    local -a icon_args=()
    if [[ -n "$icon" ]]; then
      icon_args=(--icon "$icon")
    fi
    local -a backup_args=()
    if [[ "$DRY_RUN" == 1 ]]; then
      backup_args=(--dry-run)
    elif [[ -n "${BACKUP_DIR:-}" ]]; then
      backup_args=(--backup "$BACKUP_DIR/shortcuts-${prefix}.vdf")
    fi
    set +e
    up="$(python3 "$ROOT/scripts/steam_shortcut.py" upsert --vdf "$SHORTCUTS_VDF" --name "$name" --exe "$exe" --startdir "$startdir" "${icon_args[@]}" "${backup_args[@]}" 2>"$err")"
    rc=$?
    set -e
    if [[ "$rc" -ne 0 ]]; then
      log "Could not update $SHORTCUTS_VDF."
      [[ -s "$err" ]] && cat "$err" >&2
      return 2
    fi
    appid="$(json_get appid <<<"$up")"
    gameid="$(json_get gameid <<<"$up")"
    prev="$(json_get previous_appid <<<"$up")"
    local action verb
    action="$(json_get action <<<"$up")"
    if [[ "$DRY_RUN" == 1 && "$action" != unchanged ]]; then
      case "$action" in
        created) verb="create" ;;
        updated) verb="update" ;;
        *) verb="$action" ;;
      esac
      log "would $verb the $name shortcut (app id $appid)."
    else
      log "$action $name shortcut (app id $appid)."
    fi
  fi
  printf '%s\n' "$appid" | write_if_changed "$id_file" 644
  printf '%s\n' "$gameid" | write_if_changed "$game_file" 644
  case "$prefix" in
    SHORTCUT)
      SHORTCUT_APPID="$appid"
      SHORTCUT_GAMEID="$gameid"
      SHORTCUT_PREVIOUS="${prev:-}"
      ;;
    BROWSER)
      BROWSER_APPID="$appid"
      BROWSER_GAMEID="$gameid"
      ;;
  esac
  remember "${prefix}_APPID" "$appid"
  remember "${prefix}_GAMEID" "$gameid"
  remember "${prefix}_PREVIOUS" "${prev:-}"
}

remove_shortcut() {
  local name="$1" exe="$2" appid="$3"
  lookup_steam || return 2
  if steam_is_running && [[ "$FORCE_VDF" != 1 ]]; then
    log "Steam is running, so the $name shortcut was left in place."
    log "Quit Steam, then run this again to remove it."
    return 2
  fi
  if [[ ! -f "$SHORTCUTS_VDF" ]]; then
    log "no shortcuts.vdf to edit"
    return 0
  fi
  local -a args=(remove --vdf "$SHORTCUTS_VDF" --name "$name" --exe "$exe")
  if [[ -n "$appid" ]]; then
    args+=(--appid "$appid")
  fi
  if [[ "$DRY_RUN" == 1 ]]; then
    args+=(--dry-run)
  elif [[ -n "${BACKUP_DIR:-}" ]]; then
    args+=(--backup "$BACKUP_DIR/shortcuts-remove-${name}.vdf")
  fi
  python3 "$ROOT/scripts/steam_shortcut.py" "${args[@]}"
}

step_launchers() {
  local file
  if [[ "$LAUNCHERS" == off ]]; then
    for file in appimage gamemode-launch.sh gamemode-direct.sh gamemode-autostart.sh open-link.sh browser-game.sh cdp.mjs browser-launch.sh; do
      remove_path "$GROK_DIR/$file"
    done
    log "launcher scripts removed; the AppImage itself was kept"
    return 0
  fi
  if [[ "$DRY_RUN" == 0 ]]; then
    mkdir -p "$GROK_DIR/library"
  fi
  for file in appimage gamemode-launch.sh gamemode-direct.sh gamemode-autostart.sh open-link.sh browser-game.sh; do
    install_file "$ROOT/grok-bot-launchers/$file" "$GROK_DIR/$file" 755
  done
  install_file "$ROOT/scripts/cdp.mjs" "$GROK_DIR/cdp.mjs" 644
  if [[ -f "$(art_file icon.png)" ]]; then
    install_file "$(art_file icon.png)" "$GROK_DIR/library/icon.png" 644
  fi
  if [[ "$GTK_FIX" == off ]]; then
    printf '' | write_if_changed "$GROK_DIR/gtk-fix-off" 644
  else
    remove_path "$GROK_DIR/gtk-fix-off"
  fi
  case "$FOCUS_AT_BOOT" in
    on) printf '' | write_if_changed "$GROK_DIR/focus-at-boot" 644 ;;
    off) remove_path "$GROK_DIR/focus-at-boot" ;;
    keep) log "focus-at-boot unchanged" ;;
  esac
}

find_existing_appimage() {
  local dir target item
  local -a found=()
  local -a real=()
  APPIMAGE_FOUND=""
  if [[ -e "$GROK_DIR/appimage-real" ]]; then
    target="$(readlink -f "$GROK_DIR/appimage-real" || true)"
    if [[ -n "$target" && -f "$target" ]]; then
      APPIMAGE_FOUND="$target"
      return 0
    fi
  fi
  shopt -s nullglob
  for dir in "$APPIMAGE_DIR" "$TARGET_HOME/Downloads" "$TARGET_HOME/.local/bin"; do
    [[ -d "$dir" ]] || continue
    found+=("$dir"/Grok_Bot_*.AppImage "$dir"/Grok_Bot_*.appimage "$dir"/grok-bot*.AppImage)
  done
  shopt -u nullglob
  for item in "${found[@]}"; do
    [[ -f "$item" ]] && real+=("$item")
  done
  [[ ${#real[@]} -gt 0 ]] || return 1
  APPIMAGE_FOUND="$(printf '%s\n' "${real[@]}" | sort -V | tail -n 1)"
}

download_appimage() {
  local plat feed meta url version dest
  case "$(uname -m)" in
    x86_64) plat="linux-x64" ;;
    aarch64|arm64) plat="linux-arm64" ;;
    *)
      log "No Grok Bot AppImage feed for $(uname -m)."
      return 2
      ;;
  esac
  command -v curl >/dev/null 2>&1 || { log "curl is required to download the AppImage."; return 2; }
  feed="https://api2.cursor.sh/updates/api/download/stable/${plat}/sand"
  meta="$(curl -fsSL --retry 3 --max-time 60 "$feed")" || { log "Could not read the Grok Bot release feed."; return 2; }
  url="$(python3 -c 'import json,sys; print(json.load(sys.stdin)["downloadUrl"])' <<<"$meta")"
  version="$(python3 -c 'import json,sys; print(json.load(sys.stdin)["version"])' <<<"$meta")"
  dest="$APPIMAGE_DIR/Grok_Bot_${version}.AppImage"
  APPIMAGE_FOUND="$dest"
  if [[ -f "$dest" ]]; then
    log "already have $dest"
    return 0
  fi
  if [[ "$DRY_RUN" == 1 ]]; then
    log "would download Grok Bot $version to $dest"
    return 0
  fi
  mkdir -p "$APPIMAGE_DIR"
  if ! curl -fL --retry 3 --max-time 600 -o "$dest.partial" "$url"; then
    rm -f "$dest.partial"
    log "The AppImage download failed."
    return 2
  fi
  mv "$dest.partial" "$dest"
  chmod +x "$dest"
  log "downloaded $dest"
}

step_appimage() {
  APPIMAGE_FOUND=""
  if [[ -n "$APPIMAGE_ARG" ]]; then
    if [[ ! -f "$APPIMAGE_ARG" ]]; then
      log "AppImage not found: $APPIMAGE_ARG"
      return 2
    fi
    APPIMAGE_FOUND="$APPIMAGE_ARG"
  else
    find_existing_appimage || true
  fi
  if [[ -z "$APPIMAGE_FOUND" ]]; then
    if [[ "$DO_DOWNLOAD" == 1 ]]; then
      download_appimage || return 2
    else
      log "No Grok Bot AppImage found."
      log "Pass --appimage /path/to/Grok_Bot.appimage, or --download to fetch the current stable build."
      return 2
    fi
  fi
  if [[ ! -f "$APPIMAGE_FOUND" && "$DRY_RUN" == 0 ]]; then
    log "AppImage path is not a file: $APPIMAGE_FOUND"
    return 2
  fi
  remember APPIMAGE_PATH "$APPIMAGE_FOUND"
  if [[ "$DRY_RUN" == 0 && -f "$APPIMAGE_FOUND" ]]; then
    mkdir -p "$GROK_DIR"
    if ! python3 -c 'import sys; sys.exit(0 if open(sys.argv[1],"rb").read(4)==b"\x7fELF" else 1)' "$APPIMAGE_FOUND"; then
      warn "$APPIMAGE_FOUND does not look like an AppImage executable"
    fi
    chmod +x "$APPIMAGE_FOUND" || true
    ln -sfn "$APPIMAGE_FOUND" "$GROK_DIR/appimage-real"
    log "linked $GROK_DIR/appimage-real -> $APPIMAGE_FOUND"
  else
    log "would link $GROK_DIR/appimage-real -> $APPIMAGE_FOUND"
  fi
}

step_shortcut() {
  local exe="$GROK_DIR/appimage" icon="$GROK_DIR/library/icon.png"
  if [[ "$SHORTCUT" == off ]]; then
    remove_shortcut "Grok Bot" "$exe" "${MANIFEST_shortcut_appid:-}" || return 2
    remove_path "$GROK_DIR/shortcut-appid"
    remove_path "$GROK_DIR/shortcut-gameid"
    if [[ -n "${GRID_DIR:-}" ]]; then
      remove_grid_art "${MANIFEST_shortcut_appid:-}" "$GRID_DIR"
    fi
    remember SHORTCUT_CLEARED 1
    return 0
  fi
  ensure_shortcut SHORTCUT "Grok Bot" "$exe" "$GROK_DIR" "$icon" \
    "$GROK_DIR/shortcut-appid" "$GROK_DIR/shortcut-gameid" || return 2
  if [[ "$ART" == off ]]; then
    remove_grid_art "${SHORTCUT_APPID:-${MANIFEST_shortcut_appid:-}}" "${GRID_DIR:-}"
    return 0
  fi
  place_art "${SHORTCUT_APPID:-}" "${GRID_DIR:-}"
  local prev="${SHORTCUT_PREVIOUS:-}"
  if [[ -n "$prev" && "$prev" != "${SHORTCUT_APPID:-}" && -n "${GRID_DIR:-}" ]]; then
    remove_grid_art "$prev" "$GRID_DIR"
  fi
}

step_desktop() {
  local apps="$TARGET_HOME/.local/share/applications/grok-bot.desktop"
  local auto="$TARGET_HOME/.config/autostart/grok-bot.desktop"
  if [[ "$LAUNCHERS" != off ]]; then
    render_template "$ROOT/autostart/grok-bot.desktop" "$apps" 644
    if is_live_home && [[ "$DRY_RUN" == 0 ]] && command -v xdg-mime >/dev/null 2>&1; then
      xdg-mime default grok-bot.desktop x-scheme-handler/grokbot || true
      xdg-mime default grok-bot.desktop x-scheme-handler/sand || true
    fi
  fi
  case "$DESKTOP_AUTOSTART" in
    keep)
      log "desktop autostart unchanged"
      ;;
    on)
      render_template "$ROOT/autostart/grok-bot.desktop" "$auto" 644
      ;;
    off)
      if ours "$auto"; then
        remove_path "$auto"
      else
        log "no Grok Bot desktop autostart entry"
      fi
      ;;
  esac
}

step_gamemode() {
  local unit="$TARGET_HOME/.config/systemd/user/grok-bot-gamemode.service"
  case "$GAMEMODE_AUTOSTART" in
    keep)
      log "Game Mode autostart unchanged"
      return 10
      ;;
    on)
      render_template "$ROOT/autostart/grok-bot-gamemode.service" "$unit" 644
      if [[ "$DRY_RUN" == 1 ]]; then
        log "would enable grok-bot-gamemode.service for the next Game Mode session"
      elif is_live_home; then
        run systemctl --user daemon-reload
        run systemctl --user enable grok-bot-gamemode.service
        log "enabled grok-bot-gamemode.service for the next Game Mode session"
      else
        log "wrote the user unit; systemctl was skipped because --home is not the live home"
      fi
      ;;
    off)
      if [[ -f "$unit" ]] && ours "$unit"; then
        if is_live_home; then
          systemctl --user disable grok-bot-gamemode.service >/dev/null 2>&1 || true
        fi
        remove_path "$unit"
        if is_live_home; then
          run systemctl --user daemon-reload
        fi
      else
        log "no Grok Bot Game Mode unit"
      fi
      ;;
  esac
}

reload_decky() {
  if [[ "$RELOAD_DECKY" != 1 ]]; then
    log "Decky reload skipped"
    return 0
  fi
  if ! is_live_home; then
    log "Decky reload skipped because --home is not the live home"
    return 0
  fi
  if grok_in_front; then
    log "Grok Bot is in front. Decky was not reloaded. Reload it when Grok Bot is not the focused app."
    remember DECKY_RELOAD deferred
    return 0
  fi
  if [[ "$DRY_RUN" == 1 ]]; then
    log "would reload Decky in a detached user unit"
    return 0
  fi
  if systemctl --user cat plugin_loader.service >/dev/null 2>&1; then
    systemd-run --user --quiet --collect --unit=grokbot-setup-reload -- systemctl --user restart plugin_loader \
      || log "Could not reload Decky. Restart it from Desktop Mode when Grok Bot is not in front."
    return 0
  fi
  if systemctl cat plugin_loader.service >/dev/null 2>&1; then
    log "Decky's loader is a system service. When Grok Bot is not in front, run: sudo systemctl restart plugin_loader"
    return 0
  fi
  log "Plugin files are in place. Restart Decky when Grok Bot is not in front."
}

decky_help() {
  cat <<EOF
Decky Loader is not installed, so the top bar icon cannot load yet.
Plugin files were copied to $PLUGIN_DST for when Decky is there.

Install Decky from Desktop Mode. The current instructions are at
https://github.com/SteamDeckHomebrew/decky-loader
They are usually:

  curl -L https://github.com/SteamDeckHomebrew/decky-installer/releases/latest/download/install_release.sh | sh

Then run this installer again with --plugin.
EOF
}

step_plugin() {
  case "$PLUGIN" in
    keep)
      log "plugin unchanged"
      return 10
      ;;
    off)
      if [[ -d "$PLUGIN_DST" ]]; then
        [[ "$PLUGIN_DST" == */grokbot-topbar ]] || { log "refusing to remove $PLUGIN_DST"; return 2; }
        remove_path "$PLUGIN_DST"
        reload_decky || true
      else
        log "plugin is not installed"
      fi
      remember PLUGIN_CLEARED 1
      ;;
    on)
      if [[ "$BUILD_PLUGIN" == 1 ]]; then
        command -v npm >/dev/null 2>&1 || { log "npm is required for --build-plugin"; return 2; }
        run npm --prefix "$ROOT/grokbot-topbar/plugin" install
        run npm --prefix "$ROOT/grokbot-topbar/plugin" run build
      fi
      if [[ ! -f "$ROOT/grokbot-topbar/plugin/dist/index.js" ]]; then
        log "plugin/dist/index.js is missing. From grokbot-topbar/plugin: npm install && npm run build"
        log "Or pass --build-plugin."
        return 2
      fi
      install_file "$ROOT/grokbot-topbar/plugin/plugin.json" "$PLUGIN_DST/plugin.json" 644
      install_file "$ROOT/grokbot-topbar/plugin/package.json" "$PLUGIN_DST/package.json" 644
      install_file "$ROOT/grokbot-topbar/plugin/main.py" "$PLUGIN_DST/main.py" 644
      install_file "$ROOT/grokbot-topbar/plugin/steam_ids.py" "$PLUGIN_DST/steam_ids.py" 644
      install_file "$ROOT/grokbot-topbar/plugin/dist/index.js" "$PLUGIN_DST/dist/index.js" 644
      remember PLUGIN_DST "$PLUGIN_DST"
      if [[ "$PLUGIN_LIVE" == 1 ]]; then
        if grok_in_front; then
          log "Skipped the live Decky install because Grok Bot is in front."
        else
          run "$ROOT/grokbot-topbar/deploy.sh"
        fi
      else
        reload_decky
      fi
      if ! decky_installed; then
        decky_help
        return 2
      fi
      ;;
  esac
}

resolve_browser() {
  local mode="$1"
  BROWSER_ARGV=()
  case "$mode" in
    brave)
      if command -v flatpak >/dev/null 2>&1 && flatpak info com.brave.Browser >/dev/null 2>&1; then
        BROWSER_ARGV=(flatpak run --command=brave com.brave.Browser --no-default-browser-check)
        [[ -n "$BROWSER_CLASS" ]] || BROWSER_CLASS="brave-browser"
        [[ -n "$BROWSER_PGREP" ]] || BROWSER_PGREP='^/app/brave/brave( |$)'
        [[ -n "$BROWSER_NAME" ]] || BROWSER_NAME="Brave"
      elif command -v brave-browser >/dev/null 2>&1; then
        BROWSER_ARGV=(brave-browser --no-default-browser-check)
        [[ -n "$BROWSER_CLASS" ]] || BROWSER_CLASS="brave-browser"
        [[ -n "$BROWSER_PGREP" ]] || BROWSER_PGREP='(^|/)brave-browser( |$)'
        [[ -n "$BROWSER_NAME" ]] || BROWSER_NAME="Brave"
      elif command -v brave >/dev/null 2>&1; then
        BROWSER_ARGV=(brave --no-default-browser-check)
        [[ -n "$BROWSER_CLASS" ]] || BROWSER_CLASS="brave-browser"
        [[ -n "$BROWSER_PGREP" ]] || BROWSER_PGREP='(^|/)brave( |$)'
        [[ -n "$BROWSER_NAME" ]] || BROWSER_NAME="Brave"
      else
        log "Brave is not installed. Install the Brave Flatpak from Discover, then run this again."
        return 2
      fi
      ;;
    firefox)
      if command -v flatpak >/dev/null 2>&1 && flatpak info org.mozilla.firefox >/dev/null 2>&1; then
        BROWSER_ARGV=(flatpak run org.mozilla.firefox)
        [[ -n "$BROWSER_CLASS" ]] || BROWSER_CLASS="firefox"
        [[ -n "$BROWSER_PGREP" ]] || BROWSER_PGREP='/firefox'
        [[ -n "$BROWSER_NAME" ]] || BROWSER_NAME="Firefox"
      elif command -v firefox >/dev/null 2>&1; then
        BROWSER_ARGV=(firefox)
        [[ -n "$BROWSER_CLASS" ]] || BROWSER_CLASS="firefox"
        [[ -n "$BROWSER_PGREP" ]] || BROWSER_PGREP='(^|/)firefox( |$)'
        [[ -n "$BROWSER_NAME" ]] || BROWSER_NAME="Firefox"
      else
        log "Firefox is not installed."
        return 2
      fi
      ;;
    chromium)
      if command -v flatpak >/dev/null 2>&1 && flatpak info org.chromium.Chromium >/dev/null 2>&1; then
        BROWSER_ARGV=(flatpak run org.chromium.Chromium)
        [[ -n "$BROWSER_CLASS" ]] || BROWSER_CLASS="chromium-browser"
        [[ -n "$BROWSER_PGREP" ]] || BROWSER_PGREP='/chromium'
        [[ -n "$BROWSER_NAME" ]] || BROWSER_NAME="Chromium"
      elif command -v chromium >/dev/null 2>&1; then
        BROWSER_ARGV=(chromium)
        [[ -n "$BROWSER_CLASS" ]] || BROWSER_CLASS="chromium-browser"
        [[ -n "$BROWSER_PGREP" ]] || BROWSER_PGREP='(^|/)chromium( |$)'
        [[ -n "$BROWSER_NAME" ]] || BROWSER_NAME="Chromium"
      elif command -v chromium-browser >/dev/null 2>&1; then
        BROWSER_ARGV=(chromium-browser)
        [[ -n "$BROWSER_CLASS" ]] || BROWSER_CLASS="chromium-browser"
        [[ -n "$BROWSER_PGREP" ]] || BROWSER_PGREP='(^|/)chromium-browser( |$)'
        [[ -n "$BROWSER_NAME" ]] || BROWSER_NAME="Chromium"
      else
        log "Chromium is not installed."
        return 2
      fi
      ;;
    custom)
      local first
      mapfile -t BROWSER_ARGV < <(python3 -c 'import shlex,sys; print("\n".join(shlex.split(sys.argv[1])))' "$BROWSER_CMD")
      [[ ${#BROWSER_ARGV[@]} -gt 0 ]] || { log "--browser-cmd was empty"; return 2; }
      first="${BROWSER_ARGV[0]}"
      if [[ ! -x "$first" ]] && ! command -v "$first" >/dev/null 2>&1; then
        log "Browser command not found: $first"
        return 2
      fi
      [[ -n "$BROWSER_CLASS" ]] || { log "--links custom needs --browser-class"; return 2; }
      [[ -n "$BROWSER_PGREP" ]] || BROWSER_PGREP=""
      [[ -n "$BROWSER_NAME" ]] || BROWSER_NAME="Browser"
      ;;
    *)
      log "unknown browser mode: $mode"
      return 2
      ;;
  esac
}

write_browser_launcher() {
  python3 - "$GROK_DIR/browser-launch.sh" "${BROWSER_ARGV[@]}" <<'PY' | write_if_changed "$GROK_DIR/browser-launch.sh" 755
import shlex
import sys
argv = sys.argv[2:]
sys.stdout.write("#!/bin/bash\nset -euo pipefail\nexec " + " ".join(shlex.quote(a) for a in argv) + ' "$@"\n')
PY
}

step_links() {
  local desktop="$TARGET_HOME/.local/share/applications/grokbot-open-link.desktop"
  if [[ "$LINKS" == keep ]]; then
    log "link handler unchanged"
    return 10
  fi
  if [[ "$LINKS" == none ]]; then
    if ours "$desktop"; then
      if is_live_home && command -v xdg-mime >/dev/null 2>&1; then
        local current
        current="$(xdg-mime query default x-scheme-handler/http || true)"
        if [[ "$current" == grokbot-open-link.desktop && -n "${MANIFEST_previous_http:-}" ]]; then
          run xdg-mime default "$MANIFEST_previous_http" x-scheme-handler/http || true
        fi
        current="$(xdg-mime query default x-scheme-handler/https || true)"
        if [[ "$current" == grokbot-open-link.desktop && -n "${MANIFEST_previous_https:-}" ]]; then
          run xdg-mime default "$MANIFEST_previous_https" x-scheme-handler/https || true
        fi
      fi
      remove_path "$desktop"
    fi
    if [[ -n "${MANIFEST_browser_appid:-}" || -f "$GROK_DIR/browser-appid" ]]; then
      remove_shortcut "${MANIFEST_browser_name:-Brave}" "$GROK_DIR/browser-game.sh" "${MANIFEST_browser_appid:-}" || return 2
    fi
    remove_path "$GROK_DIR/browser-launch.sh"
    remove_path "$GROK_DIR/browser-appid"
    remove_path "$GROK_DIR/browser-gameid"
    remove_path "$GROK_DIR/browser-class"
    remove_path "$GROK_DIR/browser-pgrep"
    remember LINKS_APPLIED none
    remember LINKS_CLEARED 1
    return 0
  fi
  resolve_browser "$LINKS" || return 2
  write_browser_launcher
  printf '%s\n' "$BROWSER_CLASS" | write_if_changed "$GROK_DIR/browser-class" 644
  printf '%s\n' "$BROWSER_PGREP" | write_if_changed "$GROK_DIR/browser-pgrep" 644
  ensure_shortcut BROWSER "$BROWSER_NAME" "$GROK_DIR/browser-game.sh" "$GROK_DIR" "" \
    "$GROK_DIR/browser-appid" "$GROK_DIR/browser-gameid" || return 2
  cat <<EOF | write_if_changed "$desktop" 644
[Desktop Entry]
Type=Application
Name=Grok Bot Open Link
Exec=$GROK_DIR/open-link.sh %u
NoDisplay=true
Terminal=false
MimeType=x-scheme-handler/http;x-scheme-handler/https;
X-GrokBot-Setup=1
EOF
  if is_live_home && command -v xdg-mime >/dev/null 2>&1; then
    local current
    current="$(xdg-mime query default x-scheme-handler/http || true)"
    if [[ "$current" != grokbot-open-link.desktop && -z "${MANIFEST_previous_http:-}" ]]; then
      remember PREV_HTTP "$current"
    fi
    current="$(xdg-mime query default x-scheme-handler/https || true)"
    if [[ "$current" != grokbot-open-link.desktop && -z "${MANIFEST_previous_https:-}" ]]; then
      remember PREV_HTTPS "$current"
    fi
    if [[ "$DRY_RUN" == 0 ]]; then
      xdg-mime default grokbot-open-link.desktop x-scheme-handler/http || true
      xdg-mime default grokbot-open-link.desktop x-scheme-handler/https || true
      if command -v update-desktop-database >/dev/null 2>&1; then
        update-desktop-database "$TARGET_HOME/.local/share/applications" || true
      fi
    else
      log "would set grokbot-open-link.desktop as the http and https handler"
    fi
  elif [[ "$DRY_RUN" == 0 ]]; then
    log "xdg-mime is not available, or this is not the live home. The desktop file was written but not set as the default."
  fi
  remember LINKS_APPLIED "$LINKS"
  remember BROWSER_NAME "$BROWSER_NAME"
}

write_manifest() {
  if [[ "$DRY_RUN" == 1 ]]; then
    log "would write $GROK_DIR/install-manifest.json"
    return 0
  fi
  python3 - <<'PY'
import json
import os
import time
from pathlib import Path

grok = Path(os.environ["GROK_DIR"])
path = grok / "install-manifest.json"
old = {}
if path.exists():
    try:
        old = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError):
        old = {}

def pick(env_key, old_key, clear_env):
    if os.environ.get(clear_env) == "1":
        return ""
    value = os.environ.get(env_key, "")
    if value == "":
        return old.get(old_key, "")
    return value

data = {
    "version": 1,
    "installed_at": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
    "home": os.environ.get("TARGET_HOME", ""),
    "grok_dir": str(grok),
    "appimage": pick("APPIMAGE_PATH", "appimage", ""),
    "shortcut_appid": pick("SHORTCUT_APPID", "shortcut_appid", "SHORTCUT_CLEARED"),
    "shortcut_gameid": pick("SHORTCUT_GAMEID", "shortcut_gameid", "SHORTCUT_CLEARED"),
    "shortcuts_vdf": pick("SHORTCUTS_VDF", "shortcuts_vdf", ""),
    "grid_dir": pick("GRID_DIR", "grid_dir", ""),
    "steam_user": pick("STEAM_ACCOUNT", "steam_user", ""),
    "browser_name": pick("BROWSER_NAME", "browser_name", "LINKS_CLEARED"),
    "browser_appid": pick("BROWSER_APPID", "browser_appid", "LINKS_CLEARED"),
    "browser_gameid": pick("BROWSER_GAMEID", "browser_gameid", "LINKS_CLEARED"),
    "previous_http": pick("PREV_HTTP", "previous_http", ""),
    "previous_https": pick("PREV_HTTPS", "previous_https", ""),
    "plugin_dir": pick("PLUGIN_DST", "plugin_dir", "PLUGIN_CLEARED"),
    "links": pick("LINKS_APPLIED", "links", "LINKS_CLEARED"),
    "backup_dir": os.environ.get("BACKUP_DIR", ""),
}
path.parent.mkdir(parents=True, exist_ok=True)
path.write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")
PY
}

print_summary() {
  log ""
  log "Summary"
  log "  ok: ${SUMMARY_OK[*]:-none}"
  log "  unchanged: ${SUMMARY_SKIP[*]:-none}"
  log "  failed: ${SUMMARY_FAIL[*]:-none}"
  log "  home: $TARGET_HOME"
  log "  AppImage: ${APPIMAGE_PATH:-not set}"
  log "  shortcut app id: ${SHORTCUT_APPID:-not set}"
  log "  shortcut game id: ${SHORTCUT_GAMEID:-not set}"
  log "  browser app id: ${BROWSER_APPID:-not set}"
  log "  browser game id: ${BROWSER_GAMEID:-not set}"
  log "  links: ${LINKS_APPLIED:-unchanged}"
  log "  backup: $BACKUP_DIR"
  log "  dry-run: $DRY_RUN"
  if [[ ${#SUMMARY_FAIL[@]} -gt 0 ]]; then
    log "One or more pieces did not finish. The lines above say which, and why."
    return 2
  fi
}

main() {
  parse_args "$@"
  if [[ ! -d "$TARGET_HOME" ]]; then
    if [[ "$DRY_RUN" == 1 || "$PREFLIGHT_ONLY" == 1 ]]; then
      die "home does not exist: $TARGET_HOME"
    fi
    mkdir -p "$TARGET_HOME"
  fi
  TARGET_HOME="$(cd "$TARGET_HOME" && pwd)"
  GROK_DIR="$TARGET_HOME/.local/share/grok-bot"
  PLUGIN_DST="$TARGET_HOME/homebrew/plugins/grokbot-topbar"
  if [[ -z "$APPIMAGE_DIR" ]]; then
    APPIMAGE_DIR="$TARGET_HOME/Applications"
  fi
  local stamp
  stamp="$(date +%Y%m%d-%H%M%S)"
  BACKUP_DIR="${BACKUP_DIR_ARG:-$GROK_DIR/backups/$stamp}"
  WORKDIR="$(mktemp -d)"
  # shellcheck disable=SC2064
  trap 'rm -rf "$WORKDIR"' EXIT
  export DRY_RUN TARGET_HOME GROK_DIR ROOT BACKUP_DIR WORKDIR PLUGIN_DST APPIMAGE_DIR
  export LAUNCHERS GTK_FIX SHORTCUT ART DESKTOP_AUTOSTART GAMEMODE_AUTOSTART FOCUS_AT_BOOT
  export PLUGIN LINKS DO_DOWNLOAD BUILD_PLUGIN PLUGIN_LIVE RELOAD_DECKY FORCE_VDF
  export APPIMAGE_ARG ART_DIR STEAM_USER_ARG BROWSER_CMD BROWSER_CLASS BROWSER_PGREP BROWSER_NAME
  command -v python3 >/dev/null 2>&1 || die "python3 is required"
  load_manifest
  log "Grok Bot SteamOS setup"
  preflight
  if [[ "$PREFLIGHT_ONLY" == 1 ]]; then
    exit 0
  fi
  if [[ "$DRY_RUN" == 1 ]]; then
    log "dry-run: no files will be changed"
  fi
  run_step "Launchers" step_launchers
  run_step "AppImage" step_appimage
  run_step "Shortcut" step_shortcut
  run_step "Desktop autostart" step_desktop
  run_step "Game Mode autostart" step_gamemode
  run_step "Plugin" step_plugin
  run_step "Links" step_links
  write_manifest || true
  print_summary
}

main "$@"
