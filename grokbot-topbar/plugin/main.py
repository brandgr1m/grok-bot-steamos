"""Grok Bot Top Bar backend (runs as the logged-in user, read-only except `reveal`).

status(): reads Grok Bot's own local roster cache (sand-client-persistence/*roster.last-roster)
          for the most recently active bot's avatar shape/colour and the unread count.
show():   makes Grok Bot's window visible (second-instance trick if it's hidden, or a direct start if
          it isn't running) and gives it gamescope focus via GAMESCOPECTRL_BASELAYER_WINDOW on :0.
hide():   clears that override so Steam's own focus (library or game) comes back. Never kills anything.
"""
import base64
import glob
import json
import os
import subprocess
import time
import asyncio

import decky

import steam_ids

HOME = decky.DECKY_USER_HOME
PERSIST = os.path.join(HOME, ".config", "Grok Bot", "sand-client-persistence")
LAUNCHER = os.path.join(HOME, ".local", "share", "grok-bot", "appimage")
ENV_KEEP = ("DISPLAY", "WAYLAND_DISPLAY", "XDG_RUNTIME_DIR", "DBUS_SESSION_BUS_ADDRESS", "XAUTHORITY",
            "XDG_SESSION_DESKTOP", "XDG_CURRENT_DESKTOP", "GAMESCOPE_WAYLAND_DISPLAY", "SteamAppId",
            "SteamGameId", "STEAM_COMPAT_APP_ID", "LANG", "PATH", "HOME", "USER")


def _decode(name):
    n = name[:-5].upper() if name.endswith(".blob") else name.upper()
    n += "=" * (-len(n) % 8)
    try:
        return base64.b32decode(n).decode("utf-8", "replace")
    except Exception:
        return ""


def _roster_path():
    best = None
    for p in glob.glob(os.path.join(PERSIST, "*.blob")):
        if _decode(os.path.basename(p)).endswith(".roster.last-roster"):
            m = os.path.getmtime(p)
            if best is None or m > best[0]:
                best = (m, p)
    return best[1] if best else None


def _grok_pid():
    for pid in os.listdir("/proc"):
        if not pid.isdigit():
            continue
        try:
            with open(f"/proc/{pid}/cmdline", "rb") as f:
                cmd = f.read().split(b"\0")
            with open(f"/proc/{pid}/comm") as f:
                comm = f.read().strip()
        except OSError:
            continue
        if comm == "grok-bot" and not any(a.startswith(b"--type=") for a in cmd):
            return int(pid)
    return None


GROK_DIR = os.path.join(HOME, ".local", "share", "grok-bot")
DIRECT = os.path.join(GROK_DIR, "gamemode-direct.sh")
PROP = "GAMESCOPECTRL_BASELAYER_WINDOW"
# gamescope only focuses windows that carry an app id. Grok Bot runs outside Steam, so we tag its
# window with a private id Steam doesn't know (Steam ignores it, so it isn't listed as running).
# Don't use the shortcut's own id here: Steam would list it as a running game again.
GROKBOT_APPID = steam_ids.PRIVATE_APPID


def _shortcut_appid():
    """App id of the Grok Bot non-Steam shortcut on this machine.

    The installer records the id Steam actually stored. If that file is missing,
    compute it from the stable launcher path and the name "Grok Bot".
    """
    return steam_ids.resolve_appid(LAUNCHER, "Grok Bot", os.path.join(GROK_DIR, "shortcut-appid"))


def _ids():
    appid = _shortcut_appid()
    # String, not a number: the 64-bit game id does not fit in a JavaScript number.
    return {"shortcut_appid": appid, "game_id": str(steam_ids.game_id(appid))}


def _env(display=":0"):
    uid = os.getuid()
    return {"DISPLAY": display, "HOME": HOME, "PATH": "/usr/local/bin:/usr/bin:/bin",
            "XDG_RUNTIME_DIR": f"/run/user/{uid}", "DBUS_SESSION_BUS_ADDRESS": f"unix:path=/run/user/{uid}/bus",
            "XDG_CURRENT_DESKTOP": "gamescope", "XDG_SESSION_DESKTOP": "gamescope", "LANG": "en_US.UTF-8"}


def _run(args, display=":0", timeout=5):
    try:
        r = subprocess.run(args, env=_env(display), capture_output=True, text=True, timeout=timeout)
        return r.stdout
    except Exception as e:
        decky.logger.warning(f"run {args[0]}: {e}")
        return ""


def _override():
    out = _run(["xprop", "-root", PROP])
    try:
        return int(out.split("=")[1].split(",")[0].strip())
    except Exception:
        return 0


APPLIST = "GAMESCOPECTRL_BASELAYER_APPID"


def _applist():
    out = _run(["xprop", "-root", APPLIST])
    try:
        return [int(x) for x in out.split("=", 1)[1].replace(" ", "").split(",") if x.strip()]
    except Exception:
        return []


def _set_applist(ids):
    if ids:
        _run(["xprop", "-root", "-f", APPLIST, "32c", "-set", APPLIST, ",".join(str(i) for i in ids)])


def _focused_app():
    out = _run(["xprop", "-root", "GAMESCOPE_FOCUSED_APP"])
    try:
        return int(out.split("=")[1].strip())
    except Exception:
        return 0


def _front(on):
    """Put Grok Bot's app id first in gamescope's focus list (or take it out). This is the same path
    Steam uses for games, so gamescope also moves X keyboard focus, which the window override did not."""
    ids = [i for i in _applist() if i != GROKBOT_APPID]
    _set_applist([GROKBOT_APPID] + ids if on else ids)


def _grok_window(pid):
    """Largest viewable top-level window of Grok Bot's main process, on :1 (games) or :0."""
    best = None
    for disp in (":1", ":0"):
        for w in _run(["xdotool", "search", "--onlyvisible", "--pid", str(pid)], disp).split():
            info = _run(["xwininfo", "-id", w], disp)
            try:
                wd = int(info.split("Width:")[1].split()[0]); ht = int(info.split("Height:")[1].split()[0])
            except Exception:
                continue
            if wd * ht > 100 * 100 and (best is None or wd * ht > best[0]):
                best = (wd * ht, int(w), disp)
    return best


def _tag(win, appid):
    _run(["xprop", "-id", str(win[1]), "-f", "STEAM_GAME", "32c", "-set", "STEAM_GAME", str(appid)], win[2])


def _get_tag(win):
    out = _run(["xprop", "-id", str(win[1]), "STEAM_GAME"], win[2])
    try:
        return int(out.split("=")[1].strip())
    except Exception:
        return 0


def _spawn(args):
    subprocess.Popen(args, env=_env(":1"), cwd=HOME, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                     stderr=subprocess.DEVNULL, start_new_session=True)


class Plugin:
    async def status(self):
        pid = _grok_pid()
        out = {"running": pid is not None, "shown": False, "agent": None, "unread": 0, "active_ago": None}
        out.update(_ids())
        try:
            fa = _focused_app()
            out["focused_app"] = fa
            if fa in (GROKBOT_APPID, _shortcut_appid()):
                out["shown"] = True
            elif GROKBOT_APPID in _applist():
                out["shown"] = False
                if not out["shown"] and not (pid and _grok_window(pid)):
                    _front(False)  # Grok Bot closed/hid its window: drop it from the focus list
        except Exception:
            pass
        try:
            p = _roster_path()
            if not p:
                return out
            with open(p) as f:
                rows = json.load(f).get("value", {}).get("rows", [])
            now = time.time() * 1000
            visible = [r for r in rows if not r.get("isHiddenFromSidebar") and not r.get("isRemovedFromSidebar")]
            out["unread"] = sum(1 for r in visible if (r.get("hasUnread") or (r.get("unreadThreadCount") or 0) > 0)
                                and r.get("notifyOnUpdatesEnabled", True))
            act = lambda r: max(r.get("localActivityAt") or 0, r.get("lastActivityAt") or 0)
            ranked = sorted(visible, key=act, reverse=True)
            if ranked:
                out["active_ago"] = max(0, int((now - act(ranked[0])) / 1000))
                withshape = next((r for r in ranked if r.get("avatarShape")), None)
                if withshape:
                    out["agent"] = {"name": withshape.get("name", ""), "shape": withshape["avatarShape"],
                                    "color": withshape.get("avatarColor") or "black"}
        except Exception as e:  # never fail the UI
            decky.logger.warning(f"status: {e}")
        return out

    async def show(self, mode="steam"):
        """Bring Grok Bot to the front. mode "steam": tag it with the shortcut id and let the frontend
        ask Steam to switch to it (Steam Input works). mode "private": front it ourselves under the
        private id (typing works, no Steam Input). Returns {ok, how}."""
        pid = _grok_pid()
        how = "existing"
        if pid is None:
            how = "started"
            _spawn([DIRECT])
            for _ in range(60):
                await asyncio.sleep(0.5)
                pid = _grok_pid()
                if pid:
                    break
            if pid is None:
                return {"ok": False, "how": "start failed", **_ids()}
        win = _grok_window(pid)
        if win is None:
            if how == "existing":
                how = "unhidden"
                _spawn([os.path.join(GROK_DIR, "appimage")])  # second instance -> Grok Bot shows its window
            for _ in range(40):
                await asyncio.sleep(0.25)
                win = _grok_window(pid)
                if win:
                    break
        if win is None:
            return {"ok": False, "how": how + ", no window", **_ids()}
        if _override() == win[1]:
            _run(["xprop", "-root", "-f", PROP, "32c", "-set", PROP, "0"])  # clear v0.2.1 window override
        if mode == "private":
            _tag(win, GROKBOT_APPID)
            _front(True)
        else:
            _front(False)
            _tag(win, _shortcut_appid())
        decky.logger.info(f"show[{mode}]: {how}, window {win[1]} on {win[2]}")
        return {"ok": True, "how": how, **_ids()}

    async def hide(self):
        pid = _grok_pid()
        win = _grok_window(pid) if pid else None
        if win and _get_tag(win) == _shortcut_appid():
            _tag(win, GROKBOT_APPID)  # Steam drops it from the running list again
            decky.logger.info("hide: retagged private")
        if GROKBOT_APPID in _applist():
            _front(False)
            decky.logger.info("hide: focus back to Steam")
        return True

    async def reveal(self):  # v0.1 name, kept for compatibility
        return (await self.show())["ok"]

    async def _main(self):
        decky.logger.info("Grok Bot Top Bar backend up")

    async def _unload(self):
        try:
            await self.hide()
        except Exception:
            pass
