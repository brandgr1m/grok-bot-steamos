"""Round-trip shortcuts.vdf and the Steam user lookup. Needs no Steam install."""

from __future__ import annotations

import json
import struct
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

import vdf

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
sys.path.insert(0, str(ROOT / "grokbot-topbar" / "plugin"))

import steam_ids  # noqa: E402
import steam_shortcut  # noqa: E402

TOOL = ROOT / "scripts" / "steam_shortcut.py"
EXE = "/tmp/example/.local/share/grok-bot/appimage"
NAME = "Grok Bot"


def run(*args: str) -> subprocess.CompletedProcess[str]:
    return subprocess.run([sys.executable, str(TOOL), *args], check=False, capture_output=True, text=True)


class ShortcutVdfTest(unittest.TestCase):
    def test_library_reads_our_file(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "shortcuts.vdf"
            result = run("upsert", "--vdf", str(path), "--name", NAME, "--exe", EXE, "--startdir", "/tmp/example")
            self.assertEqual(result.returncode, 0, result.stderr)
            loaded = vdf.binary_load(path.open("rb"))
            entry = loaded["shortcuts"]["0"]
            self.assertEqual(entry["AppName"], NAME)
            self.assertEqual(entry["Exe"], f'"{EXE}"')
            appid = steam_ids.shortcut_appid(EXE, NAME)
            self.assertEqual(entry["appid"] & 0xFFFFFFFF, appid)

    def test_we_read_a_library_file_and_keep_a_neighbor(self) -> None:
        other = {
            "appid": 42,
            "AppName": "Something Else",
            "Exe": '"/usr/bin/other"',
            "StartDir": '"/usr/bin"',
            "LaunchOptions": "--keep",
            "IsHidden": 0,
            "tags": {"0": "favorite"},
        }
        payload = {"shortcuts": {"0": other}}
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "shortcuts.vdf"
            with path.open("wb") as handle:
                vdf.binary_dump(payload, handle)
            created = run(
                "upsert", "--vdf", str(path), "--name", NAME, "--exe", EXE,
                "--startdir", "/tmp/example", "--icon", "/tmp/example/icon.png",
            )
            self.assertEqual(created.returncode, 0, created.stderr)
            body = json.loads(created.stdout)
            self.assertEqual(body["action"], "created")
            again = run(
                "upsert", "--vdf", str(path), "--name", NAME, "--exe", EXE,
                "--startdir", "/tmp/example", "--icon", "/tmp/example/icon.png",
            )
            self.assertEqual(again.returncode, 0, again.stderr)
            self.assertEqual(json.loads(again.stdout)["action"], "unchanged")
            loaded = vdf.binary_load(path.open("rb"))
            names = [item["AppName"] for item in loaded["shortcuts"].values()]
            self.assertEqual(names, ["Something Else", NAME])
            self.assertEqual(loaded["shortcuts"]["0"]["tags"]["0"], "favorite")
            self.assertEqual(loaded["shortcuts"]["0"]["LaunchOptions"], "--keep")

    def test_corrupt_file_is_not_rewritten(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "shortcuts.vdf"
            path.write_bytes(b"\x00shortcuts\x00\xffbad")
            before = path.read_bytes()
            result = run("upsert", "--vdf", str(path), "--name", NAME, "--exe", EXE, "--startdir", "/tmp")
            self.assertEqual(result.returncode, 2)
            self.assertEqual(path.read_bytes(), before)

    def test_remove_keeps_the_neighbor(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "shortcuts.vdf"
            run("upsert", "--vdf", str(path), "--name", "Other", "--exe", "/usr/bin/other", "--startdir", "/usr/bin")
            run("upsert", "--vdf", str(path), "--name", NAME, "--exe", EXE, "--startdir", "/tmp/example")
            removed = run("remove", "--vdf", str(path), "--name", NAME, "--exe", EXE)
            self.assertEqual(removed.returncode, 0, removed.stderr)
            self.assertEqual(json.loads(removed.stdout)["removed"], 1)
            loaded = vdf.binary_load(path.open("rb"))
            names = [item["AppName"] for item in loaded["shortcuts"].values()]
            self.assertEqual(names, ["Other"])

    def test_uint64_roundtrip(self) -> None:
        raw = bytearray()
        raw += b"\x00shortcuts\x00"
        raw += b"\x00" + b"0\x00"
        raw += b"\x07" + b"big\x00" + struct.pack("<Q", 0x100000001)
        raw += b"\x08\x08\x08"
        items = steam_shortcut.parse_bytes(bytes(raw))
        self.assertEqual(steam_shortcut.dump_bytes(items), bytes(raw))

    def test_steam_user_most_recent(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            home = Path(tmp)
            root = home / ".local/share/Steam"
            (root / "config").mkdir(parents=True)
            account = 42
            steam64 = steam_shortcut.STEAM_ID64_BASE + account
            (root / "config/loginusers.vdf").write_text(
                f'''
"users"
{{
  "{steam64}"
  {{
    "AccountName" "tester"
    "PersonaName" "Tester"
    "MostRecent" "1"
  }}
  "{steam_shortcut.STEAM_ID64_BASE + 7}"
  {{
    "AccountName" "other"
    "PersonaName" "Other"
    "MostRecent" "0"
  }}
}}
''',
                encoding="utf-8",
            )
            (root / "userdata" / str(account)).mkdir(parents=True)
            result = run("steam-user", "--home", str(home))
            self.assertEqual(result.returncode, 0, result.stderr)
            body = json.loads(result.stdout)
            self.assertTrue(body["ok"])
            self.assertEqual(body["account_id"], "42")
            self.assertTrue(body["shortcuts"].endswith("/userdata/42/config/shortcuts.vdf"))


if __name__ == "__main__":
    unittest.main()
