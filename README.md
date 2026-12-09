# Grok Bot on SteamOS

This installs Grok Bot on a Steam Deck or Steam Machine the way a working Game Mode setup does: a stable launcher, a non-Steam shortcut with library art, a keyboard fix so the on-screen keyboard does not type twice, optional autostart, an optional Decky top bar icon, and optional link handling.

![Steam Big Picture library with the Grok Bot shortcut's custom art and the blue Grok Bot icon in the top bar](docs/images/big-picture-library.png)

## Quick start

On the SteamOS device, in Desktop Mode, clone this repository and run:

```bash
./install.sh --help
./install.sh --dry-run --download --preset owner
./install.sh --download --preset owner
```

`--preset owner` installs the launcher, the library shortcut, both autostart entries (Grok Bot stays hidden at boot), the top bar plugin, and Brave link handling. `--download` fetches the current stable AppImage when one is not already on the machine. Pass `--appimage /path/to/Grok_Bot.appimage` to use a file you already have.

The script does not ask questions. A Grok Bot that is already connected to the machine can ask what you want and pass the flags. That conversation is described in `skills/steamos-grok-bot-setup/SKILL.md`.

If Steam is running, quit it before the shortcut can be written to `shortcuts.vdf`, unless Steam's debugger on `127.0.0.1:8080` is available. The installer says which case it hit. It never stops Grok Bot.

## Top bar

The Decky plugin adds a blue Grok Bot icon to the Big Picture top bar, between the Wi-Fi icon and the clock. The D-pad can select it, and A opens Grok Bot.

![Big Picture top bar: search, battery, Wi-Fi, the blue Grok Bot icon, and the clock](docs/images/top-bar.png)

The icon needs [Decky Loader](https://github.com/SteamDeckHomebrew/decky-loader). If Decky is missing, the installer copies the plugin and prints how to install Decky. Run `./install.sh --plugin` again after that.

## Build the top bar plugin

The plugin ships with a built frontend. To build it yourself, from `grokbot-topbar/plugin`:

```bash
npm install
npm run build
```

That writes `dist/index.js`. `./install.sh --build-plugin` runs the same commands before copying the plugin into `~/homebrew/plugins/grokbot-topbar`. See `SETUP.md` for how the icon, focus, and launchers fit together.

## Revert

```bash
./uninstall.sh --dry-run
./uninstall.sh
```

This removes the launchers, autostart, plugin, link handler, and non-Steam shortcut. The AppImage and the backups under `~/.local/share/grok-bot/backups/` stay. Grok Bot is left running; quit it from its window when you want it closed. If Steam is running, the shortcut is left in place until you quit Steam and run `uninstall.sh` again. `--remove-appimage` also deletes the AppImage file.
