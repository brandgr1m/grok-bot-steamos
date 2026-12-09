"""Steam non-Steam shortcut ids.

Steam's id for a shortcut is crc32 of the quoted executable path plus the
shortcut name, with the high bit set. The id used in steam://rungameid/ is
that 32-bit value shifted up, with the non-Steam marker in the low half.

Keep this module free of other dependencies. The Decky plugin imports it, and
the installer imports it too.
"""

from __future__ import annotations

import binascii

# gamescope focuses a window only when it carries some app id. This one is not a
# real Steam app, so tagging a window with it does not put that window in
# Steam's running list.
PRIVATE_APPID = 1999999999

# Low half of a non-Steam shortcut's 64-bit game id.
NONSTEAM_GAME_FLAG = 0x02000000


def quoted_exe(path: str) -> str:
    """Return path the way Steam stores a shortcut executable."""
    if len(path) >= 2 and path[0] == '"' and path[-1] == '"':
        return path
    return f'"{path}"'


def shortcut_appid(exe: str, name: str) -> int:
    """Unsigned 32-bit shortcut app id for an executable path and shortcut name."""
    key = quoted_exe(exe) + name
    return (binascii.crc32(key.encode("utf-8")) & 0xFFFFFFFF) | 0x80000000


def game_id(appid: int) -> int:
    """64-bit id used by steam://rungameid/ and Apps.RunGame."""
    return (appid << 32) | NONSTEAM_GAME_FLAG


def read_u32(path: str) -> int | None:
    """Read a positive 32-bit id from a file, or None when it is missing or bad."""
    try:
        with open(path, encoding="utf-8") as handle:
            text = handle.read().strip()
    except OSError:
        return None
    if not text or not text.isdigit():
        return None
    value = int(text)
    if value <= 0 or value > 0xFFFFFFFF:
        return None
    return value


def resolve_appid(exe: str, name: str, override_path: str | None = None) -> int:
    """Prefer a recorded shortcut id, otherwise compute one from exe and name.

    ``exe`` is used as given. Callers pass the absolute path Steam was given,
    because a different spelling is a different id.
    """
    if override_path:
        recorded = read_u32(override_path)
        if recorded is not None:
            return recorded
    return shortcut_appid(exe, name)
