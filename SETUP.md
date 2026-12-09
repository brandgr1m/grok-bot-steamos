# Grok Bot Top Bar: Decky plugin setup on the Steam Machine

This is a copy of how the "Grok Bot Top Bar" Decky plugin (v0.3.2) is set up on Anthony's Steam Machine
(SteamOS, gamescope Game Mode). It was copied on December 9, 2026. The source is on the Steam Machine in
`~/grokbot-topbar`, the installed plugin is in `~/homebrew/plugins/grokbot-topbar`, and the Grok Bot launch
scripts are in `~/.local/share/grok-bot/`.

## What the plugin does

- It puts an animated Grok Bot face in Big Picture's top bar, right next to the Wi-Fi icon and just left of the clock.
  The face is the avatar of the bot that was active most recently, in that bot's colour. It blinks and glances around
  on the same timing as Grok Bot's own menu-bar tray icon. If Grok Bot isn't running, it shows the Grok Bot logo,
  dimmed.
- A red badge on the face shows how many bots have unread messages ("9+" above 9).
- You can select it with the D-pad, because it's a real Steam `Focusable` item. Pressing A (or clicking or tapping it)
  opens Grok Bot.
- While Grok Bot is in front, Steam treats it as the running app, so Steam Input works: Steam+X brings up the
  on-screen keyboard and the trackpad acts as a mouse.
- Pressing the Steam button (the main menu) hands focus back to Steam. The Quick Access menu can stay open on top
  of Grok Bot.
- The plugin's Quick Access panel has a status line ("Running · showing <bot>" or "Not running"), a
  **Show icon in top bar** toggle, and **Open Grok Bot** and **Back to Steam** buttons. The toggle is saved in
  `localStorage` under `grokbot-topbar-enabled`.

## How it works

**Grok Bot runs outside Steam.** In Game Mode, Grok Bot is started directly by `gamemode-direct.sh`. That script uses
`systemd-run --user --unit=grok-bot-app` and puts Grok Bot on gamescope's second Xwayland display (`:1`, where games
run). Because Steam didn't launch it, gamescope gives its window app id 0, so it never takes focus on its own and
Steam doesn't list it as a running game.

**The plugin brings it forward by tagging its window.** The backend (`plugin/main.py`) does this:

- `status()` checks whether a `grok-bot` main process exists. It also reads Grok Bot's local roster cache
  (`~/.config/Grok Bot/sand-client-persistence/*.blob`, the file ending in `.roster.last-roster`) to get the latest
  bot's avatar shape and colour and the unread count.
- `show("steam")` is the normal tap. If Grok Bot isn't running, it starts it with `gamemode-direct.sh`. If it's
  running but its window is hidden, it runs the `appimage` launcher again. Grok Bot passes that second start to the
  running copy, which shows its window. Then it finds Grok Bot's largest visible window and sets its `STEAM_GAME`
  property to the Grok Bot non-Steam shortcut's id, **4093080514**. The frontend waits until Steam lists that app as
  running, then calls `SteamUIStore.SetRunningApp(4093080514)` and `NavigateToRunningApp()`. Steam now treats Grok Bot
  as the running app, which is what turns on Steam Input.
- `show("private")` is the fallback for when Steam doesn't pick it up. It tags the window with the private id
  **1999999999**, an id Steam doesn't know, and puts that id first in gamescope's `GAMESCOPECTRL_BASELAYER_APPID`
  list. gamescope then focuses the window the same way it focuses games. Typing works this way, but Steam Input
  doesn't. The code avoids using 4093080514 here so Steam doesn't list Grok Bot as running.
- If everything else fails, the frontend falls back to the old Steam launch:
  `SteamClient.Apps.RunGame("17579646947558424576", ...)`.
- `hide()` ("Back to Steam", the Steam button, or plugin unload) sets the window tag back to 1999999999 and takes
  1999999999 out of the focus list, so Steam gets focus back and drops Grok Bot from its running list. **Nothing is
  ever killed.**

**Putting the icon in the top bar.** The frontend (`plugin/src/index.tsx`) finds Steam's header module (the one with
`Header`, `Clock`, `WirelessIcon`, `HeaderItem`). It patches Steam's gamepad header component (the memo export `hB`)
to add a `Focusable` `GrokItem` right after the Wi-Fi icon, both in the main header and in the Quick Access header.
The Quick Access copy is a synced mirror. If the patch doesn't match, it falls back to inserting a plain DOM icon
just left of the clock. The icon is rebuilt every second in case Steam redraws the header, and the status is polled
every 5 seconds.

## How it's built and deployed

- The frontend is TypeScript/React, built with rollup and `@decky/rollup` (`plugin/rollup.config.js`). The build
  dependencies live in `plugin/node_modules`, which on the Steam Machine is a symlink to
  `/home/deck/r4clip/decky-plugin/node_modules`. That symlink wasn't copied.
- Build: `cd ~/grokbot-topbar/plugin && npm run build` writes `plugin/dist/index.js`.
- Deploy: `~/grokbot-topbar/deploy.sh`
  1. Copies `plugin.json`, `package.json`, `main.py`, `dist/index.js` and `src/` (as `src-ref/`) into
     `pkg/grokbot-topbar/` and zips it into `grokbot-topbar.zip`.
  2. Serves that folder with `python3 -m http.server 18765`, bound to 127.0.0.1 only.
  3. Uses `cdp.mjs` (Chrome DevTools Protocol on 127.0.0.1:8080) to run `deploy.js` inside Steam's
     `SharedJSContext`. That calls Decky's `utilities/install_plugin` with the zip URL, version and sha256.
  4. Clicks Decky's own "Overwrite/Install/Update" prompt for this plugin once, waits for the new version to load,
     and stops the http server.
- `deploy.sh` doesn't build, so run `npm run build` first if you changed `src/`.
- **Only deploy when Grok Bot isn't in front.** The deploy talks to Steam's UI and can pop up a Decky prompt. The
  `pkg/` folder and the zip in this copy are identical to `plugin/`, and so are the installed copy's manifests.

## Autostart pieces

| Where on the Steam Machine | What it does |
|---|---|
| `~/.config/autostart/grok-bot.desktop` | Desktop Mode autostart. Runs `~/.local/share/grok-bot/appimage`. |
| `~/.config/systemd/user/grok-bot-gamemode.service` | Game Mode autostart. `WantedBy=gamescope-session.target`, `After=gamescope-session.service`, `ExecStartPre=sleep 5`, runs `gamemode-autostart.sh`. |
| `~/.local/share/grok-bot/appimage` | Stable launcher. In a gamescope session it hands off to `gamemode-launch.sh`. In Desktop Mode it runs `appimage-real`, a symlink to `~/Applications/Grok_Bot_1.7.0.appimage`. |
| `gamemode-launch.sh` | Sets `GTK_IM_MODULE=simple` and unsets `XMODIFIERS` and `QT_IM_MODULE`. Adds `--opened-at-login` (start hidden) if the one-shot `hidden-once` flag exists. |
| `gamemode-direct.sh` | Starts Grok Bot outside Steam in its own transient user unit `grok-bot-app` on `DISPLAY=:1`. |
| `gamemode-autostart.sh` | Waits up to about 3 minutes for gamescope (`/tmp/.X11-unix/X1`), steamwebhelper and the gamescope focus atom, then 5 more seconds. Then it starts Grok Bot hidden with the direct script. If that fails, it falls back to the Steam shortcut launch with `hidden-once`. |

## Gotchas

- **Doubled typing on the on-screen keyboard.** In Game Mode, every key typed on the Steam on-screen keyboard came
  out twice. Setting `GTK_IM_MODULE=simple` (and unsetting `XMODIFIERS` and `QT_IM_MODULE`) in `gamemode-launch.sh`
  fixed it.
- **A direct systemd launch failed with no DISPLAY.** A user service doesn't get the gamescope display or session
  environment on its own. `gamemode-direct.sh` passes `DISPLAY=:1` and the session variables in with
  `--setenv=...`. `gamemode-autostart.sh` also waits for gamescope and Steam to be ready before starting Grok Bot.
- **Never kill Grok Bot while working on the Steam Machine remotely.** Killing it, or a `pkill -f` that matches it,
  cuts the remote agent connection for several minutes. `restart-job.sh` in this folder is an old helper that
  **does kill and restart Grok Bot**. Don't run it during a remote session. The plugin itself never kills anything.
- **Don't tag Grok Bot's window with 4093080514 when it isn't in front.** Steam would list it as a running game.
  That's why the private id 1999999999 exists.
- **Steam UI internals.** The header patch depends on minified Steam module names (`hB`, `quickAccessHeader`). A
  Steam update could break it. It's written to do nothing if the match fails, and the DOM fallback icon still works.

## File map

```
grok-bot-decky-plugin/
├── SETUP.md                         this file
├── grokbot-topbar/                  copy of ~/grokbot-topbar on the Steam Machine (source project)
│   ├── plugin/                      the plugin source
│   │   ├── plugin.json              Decky manifest ("Grok Bot Top Bar")
│   │   ├── package.json             v0.3.2, build script "rollup -c"
│   │   ├── rollup.config.js, tsconfig.json
│   │   ├── main.py                  Python backend: status / show / hide, window tagging
│   │   ├── src/index.tsx            frontend: top-bar icon, D-pad item, badge, animation, tap handling
│   │   ├── src/assets.ts            face animation frames + brand mark (base64 PNGs from Grok Bot 1.7.0)
│   │   └── dist/index.js (+ .map)   built frontend
│   ├── deploy.sh, deploy.js         deploy through Decky (see above)
│   ├── cdp.mjs                      helper that runs JS inside Steam's UI over CDP
│   ├── pkg/grokbot-topbar/, grokbot-topbar.zip   packaged plugin as deployed (same as plugin/)
│   ├── install*.js, show.js, hide.js, q1-q48.js/.out, hdr*.txt, focus-trace.txt,
│   │   addbrave.js, icon.js, nav*.js, one.js, http.log, http.pid, decky-index.js
│   │                                one-off probe and dev scripts and notes from building the plugin
│   └── restart-job.sh, restart-job.log   old restart helper (KILLS Grok Bot; see Gotchas) and its log
├── installed-reference/             plugin.json + package.json from ~/homebrew/plugins/grokbot-topbar
├── grok-bot-launchers/              from ~/.local/share/grok-bot/
│   ├── appimage                     stable launcher script (not the AppImage binary)
│   ├── gamemode-launch.sh           double-typing fix (GTK_IM_MODULE=simple)
│   ├── gamemode-direct.sh           start outside Steam on :1 via systemd-run
│   ├── gamemode-autostart.sh        Game Mode autostart logic
│   ├── open-link.sh                 default browser handler (links open in Brave)
│   └── brave-game.sh                Brave Steam-shortcut target (tags Brave windows with its app id)
└── autostart/
    ├── grok-bot.desktop             ~/.config/autostart/ (Desktop Mode)
    └── grok-bot-gamemode.service    ~/.config/systemd/user/ (Game Mode)
```

## Left out of this copy

- `plugin/node_modules` (a symlink to the r4clip plugin's node_modules).
- Screenshots in `~/grokbot-topbar` (`shot1-3.png`, `dpad-focus*.png`, `type-0/1/2.png`).
- `chunk-main.js`, a 332 KB piece of Decky's own bundled frontend.
- The Grok Bot AppImage binary itself, backups folders and logs.
- Secret scan: no tokens, API keys, cookies or passwords were found, so nothing was redacted. `decky-index.js`
  only has Decky's code that fetches its local auth token at runtime. No token value is stored in it.
