#!/usr/bin/env bash
# Package the plugin and install it through Decky's own installer UI.
# Build first (cd plugin && npm install && npm run build). This talks to
# Steam's UI, so it refuses to run while Grok Bot is the focused app.
set -euo pipefail

ROOT="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
cd "$ROOT"

FORCE=0
if [[ "${1:-}" == "--force" ]]; then
  FORCE=1
elif [[ -n "${1:-}" ]]; then
  echo "usage: deploy.sh [--force]" >&2
  exit 1
fi

if [[ ! -f plugin/dist/index.js ]]; then
  echo "plugin/dist/index.js is missing. From plugin/: npm install && npm run build" >&2
  exit 1
fi
if [[ ! -f plugin/steam_ids.py ]]; then
  echo "plugin/steam_ids.py is missing." >&2
  exit 1
fi
if ! command -v node >/dev/null 2>&1; then
  echo "node is required to drive Steam's debugger on 127.0.0.1:8080." >&2
  exit 1
fi
if ! command -v python3 >/dev/null 2>&1; then
  echo "python3 is required." >&2
  exit 1
fi

grok_focused() {
  command -v xprop >/dev/null 2>&1 || return 1
  local foc aid_file aid
  foc="$(DISPLAY="${DISPLAY:-:0}" xprop -root GAMESCOPE_FOCUSED_APP 2>/dev/null | awk -F'= ' '{print $2}' || true)"
  [[ -n "$foc" ]] || return 1
  if [[ "$foc" == "1999999999" ]]; then
    return 0
  fi
  aid_file="${HOME:-}/.local/share/grok-bot/shortcut-appid"
  [[ -f "$aid_file" ]] || return 1
  aid="$(tr -d '[:space:]' < "$aid_file")"
  [[ -n "$aid" && "$foc" == "$aid" ]]
}

if [[ "$FORCE" -eq 0 ]] && grok_focused; then
  echo "Grok Bot is in front. Deploy when it is not, or pass --force." >&2
  exit 1
fi

VER="$(python3 -c "import json; print(json.load(open('plugin/package.json'))['version'])")"
rm -rf pkg
mkdir -p pkg/grokbot-topbar/dist
cp plugin/plugin.json plugin/package.json plugin/main.py plugin/steam_ids.py pkg/grokbot-topbar/
cp plugin/dist/index.js pkg/grokbot-topbar/dist/
python3 - <<'PY'
import os
import zipfile
root = "pkg/grokbot-topbar"
with zipfile.ZipFile("grokbot-topbar.zip", "w", zipfile.ZIP_DEFLATED) as archive:
    for dirpath, _, files in os.walk(root):
        for name in files:
            full = os.path.join(dirpath, name)
            archive.write(full, os.path.relpath(full, "pkg"))
PY
SHA="$(sha256sum grokbot-topbar.zip | awk '{print $1}')"

python3 -m http.server 18765 --bind 127.0.0.1 >http.log 2>&1 &
HP=$!
cleanup() { kill "$HP" 2>/dev/null || true; }
trap cleanup EXIT
sleep 1

python3 - "$VER" "$SHA" > deploy.js <<'PY'
import json
import sys

ver, sha = sys.argv[1], sys.argv[2]
print(
    """
(async () => {
  const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
  const L = DeckyPluginLoader;
  const log = [];
  const d = SteamUIStore.WindowStore.GamepadUIMainWindowInstance.BrowserWindow.document;
  const ver = %s;
  const sha = %s;
  DeckyBackend.call('utilities/install_plugin', 'http://127.0.0.1:18765/grokbot-topbar.zip', 'Grok Bot Top Bar', ver, sha, 4).catch((e) => log.push('err ' + e));
  let clicked = false;
  for (let i = 0; i < 60; i++) {
    await sleep(500);
    const p = L.plugins.find((item) => item.name === 'Grok Bot Top Bar');
    if (p && p.version === ver) { log.push('loaded ' + p.version); break; }
    if (!clicked) {
      const mod = [...d.querySelectorAll('.ModalOverlayContent.active')].find((el) => el.textContent.includes('Grok Bot Top Bar'));
      if (mod) {
        const b = [...mod.querySelectorAll('button,.DialogButton')].find((el) => /^(Overwrite|Install|Update|Reinstall)$/.test(el.textContent.trim()));
        if (b) { b.click(); clicked = true; log.push('confirmed ' + b.textContent.trim()); }
      }
    }
  }
  log.push('modals left ' + [...d.querySelectorAll('.ModalOverlayContent.active')].filter((el) => el.textContent.includes('Grok Bot Top Bar')).length);
  return log;
})()
"""
    % (json.dumps(ver), json.dumps(sha))
)
PY

TO=40000 node "$ROOT/../scripts/cdp.mjs" SharedJSContext "$ROOT/deploy.js"
