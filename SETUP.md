# How the SteamOS Grok Bot setup works

This repository is a generic setup for Grok Bot on a Steam Deck or Steam Machine (SteamOS, gamescope Game Mode). Paths and non-Steam shortcut ids are computed on the machine where it runs. Nothing here is tied to one home directory or one Steam account.

`install.sh` applies it. It does not prompt, and it does not stop or signal Grok Bot. `install.sh --help` lists every flag. Optional pieces stay as they are unless a flag turns them on or off. `./install.sh --dry-run` prints the plan. Anything it changes is copied under `~/.local/share/grok-bot/backups/` first.

## What the top bar plugin does

The Decky Loader plugin "Grok Bot Top Bar" puts an animated Grok Bot face in Big Picture's top bar, next to the Wi-Fi icon and just left of the clock. The face is the avatar of the bot that was active most recently, in that bot's colour. It blinks and glances on the same timing as Grok Bot's own tray icon. If Grok Bot is not running, it shows the Grok Bot logo, dimmed.

A red badge shows how many bots have unread messages ("9+" above 9). The icon is a real Steam `Focusable` item, so the D-pad can select it. A, click, or tap opens Grok Bot.

While Grok Bot is in front, Steam treats it as the running app, so Steam Input works: Steam+X brings up the on-screen keyboard and the trackpad acts as a mouse. The Steam button hands focus back to Steam. The Quick Access menu can stay open on top of Grok Bot.

The plugin's Quick Access panel has a status line, a **Show icon in top bar** toggle (saved in `localStorage` under `grokbot-topbar-enabled`), and **Open Grok Bot** and **Back to Steam** buttons.

## How focus works

Grok Bot runs outside Steam. In Game Mode, `gamemode-direct.sh` starts it with `systemd-run --user --unit=grok-bot-app` on gamescope's game display (`GROKBOT_DISPLAY`, default `:1`). Because Steam did not launch it, gamescope gives the window app id 0. It does not take focus on its own, and Steam does not list it as a running game.

The plugin backend (`grokbot-topbar/plugin/main.py`) brings it forward by tagging the window:

- `status()` checks for a `grok-bot` main process and reads Grok Bot's local roster cache (`~/.config/Grok Bot/sand-client-persistence/*.blob`, the file whose name decodes to something ending in `.roster.last-roster`) for the latest bot's avatar and the unread count. It also reports this machine's shortcut app id and game id.
- `show("steam")` is the normal open. If Grok Bot is not running, it starts `gamemode-direct.sh`. If the window is hidden, it runs the stable `appimage` launcher again so the running copy shows its window. It then sets the window's `STEAM_GAME` property to the Grok Bot shortcut's app id. The frontend waits until Steam lists that app as running, then calls `SteamUIStore.SetRunningApp` and `NavigateToRunningApp()`.
- `show("private")` is the fallback. It tags the window with `1999999999` (an id Steam does not know) and puts that id first in gamescope's `GAMESCOPECTRL_BASELAYER_APPID` list. Typing works. Steam Input does not. The shortcut's own id is not used here, or Steam would list Grok Bot as a running game.
- If that still fails, the frontend can call `SteamClient.Apps.RunGame` with the shortcut's 64-bit game id.
- `hide()` puts the private id back and takes `1999999999` out of the focus list. Nothing is killed.

### Shortcut ids

Steam's app id for a non-Steam shortcut is `crc32` of the quoted executable path plus the shortcut name, with the high bit set. For this setup the executable is the stable launcher (`~/.local/share/grok-bot/appimage`) and the name is `Grok Bot`. The value in `steam://rungameid/` is that 32-bit id shifted left by 32 bits, with `0x02000000` in the low half. That 64-bit value does not fit in a JavaScript number, so it is always passed as a decimal string.

`scripts/test_steam_ids.py` locks the formula. When `~/.local/share/grok-bot/shortcut-appid` exists, the plugin uses that recorded id so it matches the shortcut Steam actually stored. Otherwise it computes the id from the stable launcher path.

## Launchers

Installed under `~/.local/share/grok-bot/`:

| File | Role |
|---|---|
| `appimage` | Stable launcher. In a gamescope session it runs `gamemode-launch.sh`. Otherwise it runs `appimage-real`. |
| `appimage-real` | Symlink to the AppImage. |
| `gamemode-launch.sh` | Sets `GTK_IM_MODULE=simple` and unsets `XMODIFIERS` and `QT_IM_MODULE`, unless `gtk-fix-off` exists. Honors a one-shot `hidden-once` file. |
| `gamemode-direct.sh` | Starts Grok Bot outside Steam on the game display, in transient unit `grok-bot-app`, passing `DISPLAY` and the session environment in. |
| `gamemode-autostart.sh` | Waits for gamescope, then starts Grok Bot hidden. If that fails, launches the Steam shortcut and sends focus back to the library. `focus-at-boot` skips the hide and the return to the library. |
| `open-link.sh` | Optional http/https handler. Game Mode opens the link through the browser's Steam shortcut. |
| `browser-game.sh` | Steam shortcut target for that browser. Tags the browser's windows with the shortcut app id. |

## Autostart

Templates in `autostart/` use `@GROK_DIR@`. Substitute the directory the launchers were copied to before installing the files.

- `grok-bot.desktop` registers the app (and, when asked, Desktop Mode autostart).
- `grok-bot-gamemode.service` is a user unit on `gamescope-session.target`. It does not hold Grok Bot open. The autostart script exits after the detached start.

## Build the plugin

From `grokbot-topbar/plugin`:

```bash
npm install
npm run build
```

That writes `plugin/dist/index.js`. The frontend is TypeScript and React, bundled with rollup and `@decky/rollup` (`rollup.config.js`). Decky needs `dist/index.js`, `main.py`, `steam_ids.py`, `plugin.json`, and `package.json`.

`grokbot-topbar/deploy.sh` packages those files and installs them through Decky's UI over Steam's debugger at `127.0.0.1:8080`. It does not build. It refuses to run while Grok Bot is the focused app, because the deploy talks to Steam's UI and can raise a Decky prompt. Pass `--force` only when you mean to.

Copy `dist/index.js`, `main.py`, `steam_ids.py`, `plugin.json`, and `package.json` into `~/homebrew/plugins/grokbot-topbar` to install without the debugger. Reload Decky only when Grok Bot is not in front.

## Gotchas

- **Doubled typing.** In Game Mode the on-screen keyboard types every key twice unless `GTK_IM_MODULE=simple` is set and `XMODIFIERS` and `QT_IM_MODULE` are unset. `gamemode-launch.sh` does that.
- **No DISPLAY from a user service.** A user unit does not get the gamescope display on its own. `gamemode-direct.sh` passes `DISPLAY` and the session variables with `--setenv`. The autostart script waits for gamescope and Steam before starting Grok Bot.
- **Never kill Grok Bot** while a remote session is using it. Killing it drops that connection for several minutes. The plugin, the launchers, and the installer do not signal it. A restart, if you ever need one, has to be a detached job (`systemd-run --user` or `setsid`) so the session is not the thing that gets torn down.
- **Do not tag the window with the shortcut id unless Grok Bot is in front.** Steam would list it as a running game. That is what the private id is for.
- **Steam UI internals.** The header patch looks for minified Steam exports (`hB` and `quickAccessHeader`). A Steam update can break the match. The patch does nothing when it does not match, and a DOM icon just left of the clock is the fallback.
- **shortcuts.vdf while Steam is running.** Steam rewrites that file from memory when it exits. Add or edit a non-Steam shortcut through Steam's UI (or its debugger) while Steam is running. Write `shortcuts.vdf` only after Steam has quit.
- **Decky.** The top bar icon needs Decky Loader (`~/homebrew/services/PluginLoader`). Without it, copying the plugin files does nothing until Decky is installed.

## File map

```
install.sh                        apply the setup
uninstall.sh                      remove it; keeps the AppImage and does not stop Grok Bot
lib/common.sh                     shared installer helpers
scripts/steam_shortcut.py         shortcut ids and shortcuts.vdf
scripts/cdp.mjs                   run a snippet in Steam's UI debugger
scripts/test_steam_ids.py        shortcut id formula
tests/roundtrip.sh                fake-home install check
grok-bot-launchers/               scripts copied to ~/.local/share/grok-bot/
autostart/                        desktop and systemd templates (@GROK_DIR@)
assets/library/                   default grid, hero, logo, and icon
grokbot-topbar/plugin/            Decky plugin source
grokbot-topbar/deploy.sh          live Decky install
```
