#!/usr/bin/env python3
"""Read and write Steam shortcuts.vdf, and find the Steam userdata directory.

The shortcut app id formula lives in grokbot-topbar/plugin/steam_ids.py.
This tool shells out to nothing and does not signal any process.
"""

from __future__ import annotations

import argparse
import json
import shutil
import struct
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "grokbot-topbar" / "plugin"))

import steam_ids  # noqa: E402

STEAM_ID64_BASE = 76561197960265728

# Binary KeyValues types used by shortcuts.vdf.
T_MAP, T_STR, T_INT, T_FLOAT = "map", "str", "int", "float"
T_PTR, T_WSTR, T_COLOR, T_U64, T_I64 = "ptr", "wstr", "color", "u64", "i64"
_TYPE_BYTE = {
    T_MAP: 0x00,
    T_STR: 0x01,
    T_INT: 0x02,
    T_FLOAT: 0x03,
    T_PTR: 0x04,
    T_WSTR: 0x05,
    T_COLOR: 0x06,
    T_U64: 0x07,
    T_I64: 0x0A,
}
_BYTE_TYPE = {value: key for key, value in _TYPE_BYTE.items()}


class VdfError(Exception):
    """shortcuts.vdf could not be parsed. The file is left untouched."""


def quote_exe(path: str) -> str:
    if '"' in path:
        raise VdfError("a shortcut path cannot contain a double quote")
    return steam_ids.quoted_exe(path)


def unquote(value: str) -> str:
    if len(value) >= 2 and value[0] == '"' and value[-1] == '"':
        return value[1:-1]
    return value


def unsigned32(value: int) -> int:
    return value & 0xFFFFFFFF


def signed32(value: int) -> int:
    value = unsigned32(value)
    if value >= 0x80000000:
        return value - 0x100000000
    return value


def parse_bytes(data: bytes) -> list:
    if not data:
        raise VdfError("shortcuts.vdf is empty")
    pos = 0

    def need(n: int) -> None:
        if pos + n > len(data):
            raise VdfError("shortcuts.vdf ended early")

    def read_cstr() -> str:
        nonlocal pos
        end = data.find(b"\x00", pos)
        if end < 0:
            raise VdfError("unterminated string in shortcuts.vdf")
        text = data[pos:end].decode("utf-8", "replace")
        pos = end + 1
        return text

    def read_wstr() -> str:
        nonlocal pos
        end = pos
        while end + 1 < len(data):
            if data[end] == 0 and data[end + 1] == 0:
                raw = data[pos:end]
                pos = end + 2
                return raw.decode("utf-16-le", "replace")
            end += 2
        raise VdfError("unterminated wide string in shortcuts.vdf")

    def read_map() -> list:
        nonlocal pos
        items: list = []
        while True:
            need(1)
            kind_b = data[pos]
            pos += 1
            if kind_b in (0x08, 0x0B):
                return items
            kind = _BYTE_TYPE.get(kind_b)
            if kind is None:
                raise VdfError(f"unknown shortcuts.vdf type {kind_b:#x}")
            key = read_cstr()
            if kind == T_MAP:
                items.append((kind, key, read_map()))
            elif kind == T_STR:
                items.append((kind, key, read_cstr()))
            elif kind == T_WSTR:
                items.append((kind, key, read_wstr()))
            elif kind in (T_INT, T_PTR, T_COLOR):
                need(4)
                value = struct.unpack_from("<i", data, pos)[0]
                pos += 4
                items.append((kind, key, value))
            elif kind == T_FLOAT:
                need(4)
                value = struct.unpack_from("<f", data, pos)[0]
                pos += 4
                items.append((kind, key, value))
            elif kind == T_U64:
                need(8)
                value = struct.unpack_from("<Q", data, pos)[0]
                pos += 8
                items.append((kind, key, value))
            elif kind == T_I64:
                need(8)
                value = struct.unpack_from("<q", data, pos)[0]
                pos += 8
                items.append((kind, key, value))
            else:
                raise VdfError(f"unhandled shortcuts.vdf type {kind}")

    items = read_map()
    if pos != len(data):
        raise VdfError("shortcuts.vdf has trailing data")
    return items


def _pack_int(value: int) -> bytes:
    if value >= 0x80000000 or value < -0x80000000:
        value = signed32(value)
    return struct.pack("<i", int(value))


def dump_bytes(items: list) -> bytes:
    out = bytearray()

    def emit(nodes: list) -> None:
        nonlocal out
        for kind, key, value in nodes:
            out.append(_TYPE_BYTE[kind])
            out += key.encode("utf-8") + b"\x00"
            if kind == T_MAP:
                emit(value)
                out.append(0x08)
            elif kind == T_STR:
                if "\x00" in value:
                    raise VdfError("string field contains a null")
                out += value.encode("utf-8") + b"\x00"
            elif kind == T_WSTR:
                out += value.encode("utf-16-le") + b"\x00\x00"
            elif kind in (T_INT, T_PTR, T_COLOR):
                out += _pack_int(int(value))
            elif kind == T_FLOAT:
                out += struct.pack("<f", float(value))
            elif kind == T_U64:
                out += struct.pack("<Q", int(value) & 0xFFFFFFFFFFFFFFFF)
            elif kind == T_I64:
                out += struct.pack("<q", int(value))
            else:
                raise VdfError(f"cannot write type {kind}")

    emit(items)
    out.append(0x08)
    return bytes(out)


def shortcuts_map(root: list) -> list:
    for kind, key, value in root:
        if kind == T_MAP and key == "shortcuts":
            return value
    raise VdfError("shortcuts.vdf has no shortcuts object")


def field(entry: list, name: str):
    for kind, key, value in entry:
        if key == name:
            return kind, value
    return None, None


def set_field(entry: list, kind: str, name: str, value) -> None:
    for index, (cur_kind, key, _) in enumerate(entry):
        if key == name:
            entry[index] = (kind, name, value)
            return
    entry.append((kind, name, value))


def entry_name(entry: list) -> str:
    kind, value = field(entry, "AppName")
    if kind == T_STR:
        return value
    kind, value = field(entry, "appname")
    return value if kind == T_STR else ""


def entry_exe(entry: list) -> str:
    kind, value = field(entry, "Exe")
    if kind != T_STR:
        kind, value = field(entry, "exe")
    if kind != T_STR:
        return ""
    return unquote(value)


def entry_appid(entry: list) -> int | None:
    kind, value = field(entry, "appid")
    if kind != T_INT:
        return None
    return unsigned32(int(value))


def same_path(left: str, right: str) -> bool:
    return str(Path(left)) == str(Path(right))


def match_index(entries: list, name: str, exe: str) -> int | None:
    exe_hit = None
    name_hit = None
    for index, item in enumerate(entries):
        kind, key, value = item
        if kind != T_MAP:
            continue
        if same_path(entry_exe(value), exe):
            exe_hit = index
            break
        if name and entry_name(value) == name and name_hit is None:
            name_hit = index
    if exe_hit is not None:
        return exe_hit
    return name_hit


def blank_entry(name: str, exe: str, startdir: str, icon: str, launch_options: str) -> list:
    appid = steam_ids.shortcut_appid(exe, name)
    return [
        (T_INT, "appid", signed32(appid)),
        (T_STR, "AppName", name),
        (T_STR, "Exe", quote_exe(exe)),
        (T_STR, "StartDir", quote_exe(startdir)),
        (T_STR, "icon", icon),
        (T_STR, "ShortcutPath", ""),
        (T_STR, "LaunchOptions", launch_options),
        (T_INT, "IsHidden", 0),
        (T_INT, "AllowDesktopConfig", 1),
        (T_INT, "AllowOverlay", 1),
        (T_INT, "OpenVR", 0),
        (T_INT, "Devkit", 0),
        (T_STR, "DevkitGameID", ""),
        (T_INT, "DevkitOverrideAppID", 0),
        (T_INT, "LastPlayTime", 0),
        (T_STR, "FlatpakAppID", ""),
        (T_MAP, "tags", []),
    ]


def renumber(entries: list) -> list:
    maps = [item for item in entries if item[0] == T_MAP]
    others = [item for item in entries if item[0] != T_MAP]
    numbered = [(T_MAP, str(index), item[2]) for index, item in enumerate(maps)]
    return numbered + others


def describe(entry: list, index: str) -> dict:
    appid = entry_appid(entry)
    return {
        "found": True,
        "index": index,
        "name": entry_name(entry),
        "exe": entry_exe(entry),
        "appid": appid,
        "gameid": str(steam_ids.game_id(appid)) if appid is not None else "",
    }


def upsert(path: Path, name: str, exe: str, startdir: str, icon: str | None, launch_options: str | None,
           dry_run: bool, backup: Path | None) -> dict:
    if path.exists():
        root = parse_bytes(path.read_bytes())
    else:
        root = [(T_MAP, "shortcuts", [])]
    entries = shortcuts_map(root)
    index = match_index(entries, name, exe)
    previous = None
    if index is None:
        entry = blank_entry(name, exe, startdir, icon or "", launch_options or "")
        entries.append((T_MAP, str(len([e for e in entries if e[0] == T_MAP])), entry))
        action = "created"
        appid = entry_appid(entry)
    else:
        kind, key, entry = entries[index]
        previous = entry_appid(entry)
        old_exe = entry_exe(entry)
        old_name = entry_name(entry)
        set_field(entry, T_STR, "AppName", name)
        set_field(entry, T_STR, "Exe", quote_exe(exe))
        set_field(entry, T_STR, "StartDir", quote_exe(startdir))
        if icon is not None:
            set_field(entry, T_STR, "icon", icon)
        if launch_options is not None:
            set_field(entry, T_STR, "LaunchOptions", launch_options)
        if same_path(old_exe, exe) and old_name == name and previous is not None:
            appid = previous
            set_field(entry, T_INT, "appid", signed32(appid))
        else:
            appid = steam_ids.shortcut_appid(exe, name)
            set_field(entry, T_INT, "appid", signed32(appid))
        entries[index] = (kind, key, entry)
        action = "updated"
    # Re-read the shortcuts list in case we appended, and write it back into root.
    for item_index, (kind, key, _) in enumerate(root):
        if kind == T_MAP and key == "shortcuts":
            root[item_index] = (kind, key, entries)
            break
    payload = dump_bytes(root)
    changed = not path.exists() or path.read_bytes() != payload
    if not changed:
        action = "unchanged"
    elif not dry_run:
        if path.exists() and backup is not None:
            backup.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(path, backup)
        path.parent.mkdir(parents=True, exist_ok=True)
        tmp = path.with_suffix(path.suffix + ".tmp")
        tmp.write_bytes(payload)
        tmp.replace(path)
    return {
        "action": action,
        "appid": appid,
        "gameid": str(steam_ids.game_id(appid)),
        "previous_appid": previous,
        "exe": exe,
        "name": name,
    }


def remove(path: Path, name: str, exe: str, appid: int | None, dry_run: bool, backup: Path | None) -> dict:
    if not path.exists():
        return {"removed": 0, "appids": []}
    root = parse_bytes(path.read_bytes())
    entries = shortcuts_map(root)
    kept = []
    removed_ids = []
    for item in entries:
        kind, key, value = item
        if kind != T_MAP:
            kept.append(item)
            continue
        current = entry_appid(value)
        hit = False
        if appid is not None and current == appid:
            hit = True
        elif exe and same_path(entry_exe(value), exe):
            hit = True
        if hit:
            if current is not None:
                removed_ids.append(current)
            continue
        kept.append(item)
    for item_index, (kind, key, _) in enumerate(root):
        if kind == T_MAP and key == "shortcuts":
            root[item_index] = (kind, key, renumber(kept))
            break
    payload = dump_bytes(root)
    changed = path.read_bytes() != payload
    if changed and not dry_run:
        if backup is not None:
            backup.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(path, backup)
        tmp = path.with_suffix(path.suffix + ".tmp")
        tmp.write_bytes(payload)
        tmp.replace(path)
    return {"removed": len(removed_ids), "appids": removed_ids}


def tokenize_text(text: str) -> list[str]:
    tokens: list[str] = []
    i = 0
    n = len(text)
    while i < n:
        ch = text[i]
        if ch.isspace():
            i += 1
            continue
        if text.startswith("//", i):
            nl = text.find("\n", i)
            i = n if nl < 0 else nl + 1
            continue
        if ch in "{}":
            tokens.append(ch)
            i += 1
            continue
        if ch == '"':
            i += 1
            buf: list[str] = []
            while i < n:
                if text[i] == "\\" and i + 1 < n:
                    buf.append(text[i + 1])
                    i += 2
                    continue
                if text[i] == '"':
                    i += 1
                    break
                buf.append(text[i])
                i += 1
            tokens.append("".join(buf))
            continue
        start = i
        while i < n and not text[i].isspace() and text[i] not in '{}"':
            i += 1
        tokens.append(text[start:i])
    return tokens


def parse_text(text: str) -> list:
    tokens = tokenize_text(text)
    pos = 0

    def parse_object() -> list:
        nonlocal pos
        items = []
        while pos < len(tokens):
            tok = tokens[pos]
            if tok == "}":
                pos += 1
                return items
            if tok == "{":
                raise VdfError("unexpected '{' in text vdf")
            pos += 1
            if pos >= len(tokens):
                raise VdfError("truncated text vdf")
            if tokens[pos] == "{":
                pos += 1
                items.append((tok, parse_object()))
            else:
                items.append((tok, tokens[pos]))
                pos += 1
        return items

    return parse_object()


def text_get(items: list, key: str):
    for name, value in items:
        if name == key:
            return value
    return None


def steam_roots(home: Path) -> list[Path]:
    found = []
    seen = set()
    for candidate in (
        home / ".local/share/Steam",
        home / ".steam/steam",
        home / ".steam/root",
    ):
        try:
            key = str(candidate.resolve()) if candidate.exists() else str(candidate)
        except OSError:
            key = str(candidate)
        if key in seen:
            continue
        seen.add(key)
        found.append(candidate)
    return found


def pick_steam_root(home: Path) -> Path | None:
    roots = steam_roots(home)
    for root in roots:
        if (root / "config/loginusers.vdf").is_file():
            return root
    for root in roots:
        if (root / "userdata").is_dir():
            return root
    for root in roots:
        if root.exists():
            return root
    return None


def account_id_from_steam64(value: int) -> int:
    if value >= STEAM_ID64_BASE:
        return value - STEAM_ID64_BASE
    return value


def most_recent_account(loginusers: Path) -> tuple[int, str] | None:
    items = parse_text(loginusers.read_text(encoding="utf-8", errors="replace"))
    users = text_get(items, "users")
    if not isinstance(users, list):
        return None
    fallback = None
    for steamid, body in users:
        if not isinstance(body, list) or not str(steamid).isdigit():
            continue
        persona = text_get(body, "PersonaName")
        if not isinstance(persona, str):
            persona = text_get(body, "AccountName")
        if not isinstance(persona, str):
            persona = ""
        account = account_id_from_steam64(int(steamid))
        recent = text_get(body, "MostRecent")
        if fallback is None:
            fallback = (account, persona)
        if str(recent) == "1":
            return account, persona
    return fallback


def userdata_accounts(userdata: Path) -> list[str]:
    if not userdata.is_dir():
        return []
    names = []
    for child in userdata.iterdir():
        if child.is_dir() and child.name.isdigit() and child.name != "0":
            names.append(child.name)
    return sorted(names, key=int)


def steam_user(home: Path, requested: str | None) -> dict:
    root = pick_steam_root(home)
    if root is None:
        return {"ok": False, "error": f"Steam was not found under {home}"}
    persona = ""
    account: int | None = None
    if requested:
        if not requested.isdigit():
            return {"ok": False, "error": "--steam-user must be digits"}
        account = account_id_from_steam64(int(requested))
    loginusers = root / "config/loginusers.vdf"
    if account is None and loginusers.is_file():
        try:
            picked = most_recent_account(loginusers)
        except VdfError as exc:
            return {"ok": False, "error": str(exc)}
        if picked:
            account, persona = picked
    folders = userdata_accounts(root / "userdata")
    if account is None:
        if len(folders) == 1:
            account = int(folders[0])
        elif len(folders) == 0:
            return {"ok": False, "error": "Steam has no signed-in user yet. Sign in once, then run this again."}
        else:
            return {"ok": False, "error": "several Steam users found; pass --steam-user with the userdata id"}
    user_dir = root / "userdata" / str(account)
    return {
        "ok": True,
        "steam_root": str(root),
        "account_id": str(account),
        "persona": persona,
        "userdata": str(user_dir),
        "shortcuts": str(user_dir / "config/shortcuts.vdf"),
        "grid": str(user_dir / "config/grid"),
        "userdata_exists": user_dir.is_dir(),
    }


def emit(payload: dict, code: int = 0) -> int:
    json.dump(payload, sys.stdout)
    sys.stdout.write("\n")
    return code


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Steam shortcut ids and shortcuts.vdf")
    sub = parser.add_subparsers(dest="cmd", required=True)

    appid = sub.add_parser("appid")
    appid.add_argument("--exe", required=True)
    appid.add_argument("--name", required=True)

    gameid = sub.add_parser("gameid")
    gameid.add_argument("--appid", type=int)
    gameid.add_argument("--exe")
    gameid.add_argument("--name")

    find = sub.add_parser("find")
    find.add_argument("--vdf", type=Path, required=True)
    find.add_argument("--name", default="")
    find.add_argument("--exe", default="")

    upsert_p = sub.add_parser("upsert")
    upsert_p.add_argument("--vdf", type=Path, required=True)
    upsert_p.add_argument("--name", required=True)
    upsert_p.add_argument("--exe", required=True)
    upsert_p.add_argument("--startdir", required=True)
    upsert_p.add_argument("--icon")
    upsert_p.add_argument("--launch-options")
    upsert_p.add_argument("--dry-run", action="store_true")
    upsert_p.add_argument("--backup", type=Path)

    remove_p = sub.add_parser("remove")
    remove_p.add_argument("--vdf", type=Path, required=True)
    remove_p.add_argument("--name", default="")
    remove_p.add_argument("--exe", default="")
    remove_p.add_argument("--appid", type=int)
    remove_p.add_argument("--dry-run", action="store_true")
    remove_p.add_argument("--backup", type=Path)

    user = sub.add_parser("steam-user")
    user.add_argument("--home", type=Path, required=True)
    user.add_argument("--steam-user", default="")

    args = parser.parse_args(argv)
    try:
        if args.cmd == "appid":
            print(steam_ids.shortcut_appid(args.exe, args.name))
            return 0
        if args.cmd == "gameid":
            if args.appid is not None:
                print(steam_ids.game_id(args.appid))
                return 0
            if not args.exe or not args.name:
                parser.error("gameid needs --appid or both --exe and --name")
            print(steam_ids.game_id(steam_ids.shortcut_appid(args.exe, args.name)))
            return 0
        if args.cmd == "find":
            if not args.vdf.exists():
                return emit({"found": False}, 1)
            root = parse_bytes(args.vdf.read_bytes())
            entries = shortcuts_map(root)
            index = match_index(entries, args.name, args.exe)
            if index is None:
                return emit({"found": False}, 1)
            _kind, key, entry = entries[index]
            return emit(describe(entry, key), 0)
        if args.cmd == "upsert":
            result = upsert(
                args.vdf, args.name, args.exe, args.startdir, args.icon, args.launch_options,
                args.dry_run, None if args.dry_run else args.backup,
            )
            return emit(result, 0)
        if args.cmd == "remove":
            result = remove(args.vdf, args.name, args.exe, args.appid, args.dry_run, None if args.dry_run else args.backup)
            return emit(result, 0)
        if args.cmd == "steam-user":
            result = steam_user(args.home, args.steam_user or None)
            return emit(result, 0 if result.get("ok") else 1)
    except VdfError as exc:
        print(str(exc), file=sys.stderr)
        return 2
    return 2


if __name__ == "__main__":
    sys.exit(main())
