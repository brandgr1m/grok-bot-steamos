---
name: steamos-grok-bot-setup
description: Set up or remove Grok Bot on a Steam Deck or Steam Machine. Use when the person wants Grok Bot in SteamOS Game Mode, a top bar icon, autostart, or links that open in Game Mode.
---

# SteamOS Grok Bot setup

Ask the questions below, run the checks, then run `install.sh` with the flags that match the answers. Do the work in Desktop Mode when you can. The installer does not prompt, and it never stops or signals Grok Bot.

Killing Grok Bot drops the remote session. Do not `kill`, `pkill`, or `systemctl stop` anything that is Grok Bot. If a restart is ever required, start it detached (`systemd-run --user` or `setsid`) so this session is not the process that gets torn down.

## Questions

Ask these before changing the machine. Steam Deck and Steam Machine use the same installer.

1. Steam Deck or Steam Machine? Use the answer in how you talk about controls. The flags are the same.
2. Which pieces do they want?
   - The stable launcher and the non-Steam shortcut (the usual base).
   - The animated top bar icon (needs Decky Loader).
   - Desktop Mode autostart.
   - Game Mode autostart.
   - Links opening in a browser inside Game Mode.
3. If Game Mode autostart is on: should Grok Bot take focus at boot, or stay hidden and leave them in the library? Hidden is the usual choice.
4. Which browser should open links? Brave, Firefox, Chromium, another command, or none.
5. If they want the top bar icon: is Decky Loader already installed?

## Preflight

Run `./install.sh --preflight` and read it. Also check, if you need to look yourself:

- SteamOS: `awk -F= '/^PRETTY_NAME=/{gsub(/"/,"",$2); print $2}' /etc/os-release`
- User and home: `id -un` and `$HOME`. Do not hardcode a home directory.
- Game Mode or Desktop Mode: `gamescope` in `XDG_CURRENT_DESKTOP` or a `gamescope` process means Game Mode. A normal `DISPLAY` without that means Desktop Mode.
- Decky: `~/homebrew/services/PluginLoader` exists, or the `plugin_loader` service is installed.
- AppImage: `~/Applications/Grok_Bot_*.AppImage`, or `~/.local/share/grok-bot/appimage-real`. If neither exists, ask before downloading.

If this is not SteamOS, say so and stop. Do not invent a different install path.

## Flags

Run from the repo root. Pass `--download` or `--appimage /path` whenever the AppImage is not already on the machine. A later flag overrides `--preset`.

| Answer | Flags |
|---|---|
| Same pieces as a full Game Mode setup (launcher, shortcut, art, both autostarts, no focus steal, top bar, Brave links) | `--preset owner` |
| Launcher and shortcut only | `--preset minimal` |
| Top bar icon | `--plugin` |
| Build the plugin before installing it | `--build-plugin` |
| No top bar icon | `--no-plugin` |
| Desktop autostart | `--desktop-autostart` |
| Game Mode autostart, hidden, library keeps focus | `--gamemode-autostart --no-focus-at-boot` |
| Game Mode autostart, Grok Bot may take focus | `--gamemode-autostart --focus-at-boot` |
| Brave / Firefox / Chromium links | `--links brave` or `firefox` or `chromium` |
| Some other browser | `--links custom --browser-cmd '…' --browser-class CLASS --browser-pgrep 'REGEX' --browser-name NAME` |
| No link handler | `--links none` |
| See the plan first | `--dry-run` |

The keyboard fix is on by default. Pass `--no-gtk-fix` only if they explicitly do not want it.

Optional pieces you do not mention stay as they are. To turn one off later, pass its `--no-*` flag.

If Steam is running, the shortcut is added through Steam's debugger when that port is open (`127.0.0.1:8080`). Otherwise the installer refuses to write `shortcuts.vdf` and tells you to quit Steam completely, then run it again. Do not pass `--force-shortcut-file` unless they understand Steam will overwrite that file when it quits.

If they want the icon and Decky is missing, the installer copies the plugin and prints how to install Decky. Send them that. Decky's own instructions are at `https://github.com/SteamDeckHomebrew/decky-loader`. After Decky is installed, run `./install.sh --plugin` again.

## Verify

- Launcher: `~/.local/share/grok-bot/appimage` is executable and `appimage-real` points at the AppImage.
- Keyboard fix: `gamemode-launch.sh` sets `GTK_IM_MODULE=simple` unless `gtk-fix-off` exists.
- Shortcut: `shortcut-appid` matches `python3 scripts/steam_shortcut.py appid --exe ~/.local/share/grok-bot/appimage --name "Grok Bot"`. In Desktop Mode, Grok Bot appears in the Steam library.
- Art: files named with that app id (`<id>p.png`, `<id>.png`, `<id>_hero.png`, `<id>_logo.png`, `<id>_icon.png`) are in Steam's `userdata/<id>/config/grid/`.
- Desktop autostart: `~/.config/autostart/grok-bot.desktop` exists.
- Game Mode autostart: `systemctl --user is-enabled grok-bot-gamemode.service` prints `enabled`. `focus-at-boot` exists only if they asked Grok Bot to take focus.
- Plugin: `~/homebrew/plugins/grokbot-topbar/main.py` and `dist/index.js` exist. In Game Mode the face is in the top bar, the D-pad can select it, and A opens Grok Bot. The Quick Access panel shows a status line.
- Links: `xdg-mime query default x-scheme-handler/https` prints `grokbot-open-link.desktop`.

In Game Mode, confirm Steam+X types each key once, and the trackpad moves the pointer while Grok Bot is in front.

## Gotchas

- **Doubled typing.** Without `GTK_IM_MODULE=simple` (and with `XMODIFIERS` or `QT_IM_MODULE` set), the on-screen keyboard types every key twice. The Game Mode launcher sets this. Do not remove it to "simplify" the script.
- **No display from systemd.** A user service does not get the gamescope display. Grok Bot has to be started by `gamemode-direct.sh`, which passes `DISPLAY` in. The autostart script waits until gamescope and Steam are up.
- **Never kill Grok Bot** during a remote session. The plugin and both scripts are written not to.
- **Redeploy the plugin only when Grok Bot is not in front.** `deploy.sh` and a Decky reload talk to Steam's UI. If Grok Bot is the focused app, leave the files in place and reload later.
- **Do not tag Grok Bot's window with its shortcut id unless it is in front.** Steam would list it as a running game. The private id `1999999999` is only for the fallback focus path.
- **Quit Steam before editing `shortcuts.vdf` by hand.** Steam rewrites that file from memory on exit.

## Revert

`./uninstall.sh` removes the launchers, autostart, plugin, link handler, and shortcut. It keeps the AppImage and the backups under `~/.local/share/grok-bot/backups/`. It does not stop Grok Bot. If Steam is running it leaves the shortcut in place; quit Steam and run it again.

`./uninstall.sh --dry-run` prints the plan. `--remove-appimage` also deletes the AppImage file.
