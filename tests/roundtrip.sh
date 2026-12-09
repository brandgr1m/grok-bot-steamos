#!/usr/bin/env bash
# Installs into a fake home and checks the result. Does not touch the real home.
set -euo pipefail

ROOT="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"
HOME_FAKE="$(mktemp -d)"
trap 'rm -rf "$HOME_FAKE"' EXIT

mkdir -p "$HOME_FAKE/Applications"
printf '#!/bin/sh\nexit 0\n' > "$HOME_FAKE/Applications/Grok_Bot_test.AppImage"
chmod +x "$HOME_FAKE/Applications/Grok_Bot_test.AppImage"

python3 - "$HOME_FAKE" <<'PY'
import sys
from pathlib import Path
home = Path(sys.argv[1])
base = 76561197960265728
account = 42
root = home / ".local/share/Steam"
(root / "config").mkdir(parents=True)
(root / "userdata" / str(account)).mkdir(parents=True)
(root / "config/loginusers.vdf").write_text(
    f'''"users"
{{
  "{base + account}"
  {{
    "AccountName" "tester"
    "PersonaName" "Tester"
    "MostRecent" "1"
  }}
}}
''',
    encoding="utf-8",
)
PY

mkdir -p "$HOME_FAKE/homebrew/services"
touch "$HOME_FAKE/homebrew/services/PluginLoader"

APP="$HOME_FAKE/Applications/Grok_Bot_test.AppImage"
common=(
  --home "$HOME_FAKE"
  --appimage "$APP"
  --no-focus-at-boot
  --links custom
  --browser-cmd /bin/true
  --browser-class truebin
  --browser-pgrep '^/bin/true$'
  --browser-name TrueBrowser
)

"$ROOT/install.sh" --dry-run "${common[@]}" --plugin --desktop-autostart --gamemode-autostart
if [[ -d "$HOME_FAKE/.local/share/grok-bot" ]]; then
  echo "dry-run created $HOME_FAKE/.local/share/grok-bot" >&2
  exit 1
fi
if find "$HOME_FAKE/.local/share/Steam" -name shortcuts.vdf | grep -q .; then
  echo "dry-run wrote shortcuts.vdf" >&2
  exit 1
fi

"$ROOT/install.sh" "${common[@]}" --plugin --desktop-autostart --gamemode-autostart

GROK="$HOME_FAKE/.local/share/grok-bot"
test -x "$GROK/appimage"
test -L "$GROK/appimage-real"
test "$(readlink -f "$GROK/appimage-real")" = "$APP"
test -x "$GROK/gamemode-launch.sh"
test ! -e "$GROK/gtk-fix-off"
test ! -e "$GROK/focus-at-boot"
test -f "$GROK/shortcut-appid"
test -f "$GROK/shortcut-gameid"
test -f "$GROK/browser-appid"
test -x "$GROK/browser-launch.sh"
grep -q '/bin/true' "$GROK/browser-launch.sh"
test -f "$HOME_FAKE/.config/autostart/grok-bot.desktop"
test -f "$HOME_FAKE/.config/systemd/user/grok-bot-gamemode.service"
grep -q "$GROK/gamemode-autostart.sh" "$HOME_FAKE/.config/systemd/user/grok-bot-gamemode.service"
test -f "$HOME_FAKE/homebrew/plugins/grokbot-topbar/main.py"
test -f "$HOME_FAKE/homebrew/plugins/grokbot-topbar/dist/index.js"
test -f "$HOME_FAKE/.local/share/applications/grokbot-open-link.desktop"

VDF="$(find "$HOME_FAKE/.local/share/Steam/userdata" -name shortcuts.vdf)"
python3 - "$ROOT" "$VDF" "$GROK" <<'PY'
import sys
from pathlib import Path
root, vdf, grok = sys.argv[1:]
sys.path.insert(0, str(Path(root) / "scripts"))
sys.path.insert(0, str(Path(root) / "grokbot-topbar/plugin"))
import steam_ids
import steam_shortcut
entries = steam_shortcut.shortcuts_map(steam_shortcut.parse_bytes(Path(vdf).read_bytes()))
maps = [item for item in entries if item[0] == "map"]
names = sorted(steam_shortcut.entry_name(item[2]) for item in maps)
assert names == ["Grok Bot", "TrueBrowser"], names
exe = str(Path(grok) / "appimage")
expect = steam_ids.shortcut_appid(exe, "Grok Bot")
got = int(Path(grok, "shortcut-appid").read_text().strip())
assert got == expect, (got, expect)
game = int(Path(grok, "shortcut-gameid").read_text().strip())
assert game == steam_ids.game_id(expect)
PY

GRID="$(find "$HOME_FAKE/.local/share/Steam/userdata" -type d -name grid)"
APPID="$(tr -d '[:space:]' < "$GROK/shortcut-appid")"
test -f "$GRID/${APPID}p.png"
test -f "$GRID/${APPID}_hero.png"
test -f "$GRID/${APPID}_logo.png"
test -f "$GRID/${APPID}_icon.png"

if grep -R -n '/home/deck' "$GROK" "$HOME_FAKE/.config" "$HOME_FAKE/.local/share/applications" >/dev/null; then
  echo "installed files still mention /home/deck" >&2
  exit 1
fi

hash1="$(sha256sum "$VDF" | awk '{print $1}')"
"$ROOT/install.sh" "${common[@]}" --plugin --desktop-autostart --gamemode-autostart
hash2="$(sha256sum "$VDF" | awk '{print $1}')"
test "$hash1" = "$hash2"

# Turning desktop autostart off removes only that entry.
"$ROOT/install.sh" --home "$HOME_FAKE" --appimage "$APP" --no-desktop-autostart
test ! -e "$HOME_FAKE/.config/autostart/grok-bot.desktop"
test -f "$HOME_FAKE/.config/systemd/user/grok-bot-gamemode.service"

# Dry-run uninstall must not delete the shortcut or the AppImage.
"$ROOT/uninstall.sh" --dry-run --home "$HOME_FAKE"
test -f "$VDF"
test -x "$GROK/appimage"
test -f "$APP"

"$ROOT/uninstall.sh" --home "$HOME_FAKE"
test -f "$APP"
test ! -e "$GROK/appimage"
test ! -e "$GROK/gamemode-launch.sh"
test ! -e "$HOME_FAKE/homebrew/plugins/grokbot-topbar"
test ! -e "$HOME_FAKE/.config/systemd/user/grok-bot-gamemode.service"
test ! -e "$HOME_FAKE/.local/share/applications/grok-bot.desktop"
test ! -e "$HOME_FAKE/.local/share/applications/grokbot-open-link.desktop"
test ! -e "$GRID/${APPID}p.png"
test ! -e "$GRID/${APPID}_hero.png"

python3 - "$ROOT" "$VDF" <<'PY'
import sys
from pathlib import Path
root, vdf = sys.argv[1:]
sys.path.insert(0, str(Path(root) / "scripts"))
import steam_shortcut
entries = steam_shortcut.shortcuts_map(steam_shortcut.parse_bytes(Path(vdf).read_bytes()))
names = [steam_shortcut.entry_name(item[2]) for item in entries if item[0] == "map"]
assert names == [], names
PY

# A second run has nothing left to remove.
"$ROOT/uninstall.sh" --home "$HOME_FAKE"
echo "roundtrip ok"
