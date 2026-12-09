"""Lock the shortcut id formula. Run from the repo root: python3 scripts/test_steam_ids.py"""

from __future__ import annotations

import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "grokbot-topbar" / "plugin"))

import steam_ids  # noqa: E402


class SteamIdsTest(unittest.TestCase):
    def test_frozen_vector(self) -> None:
        exe = "/tmp/example/.local/share/grok-bot/appimage"
        appid = steam_ids.shortcut_appid(exe, "Grok Bot")
        self.assertEqual(appid, 3126840606)
        self.assertEqual(steam_ids.game_id(appid), 13429678142608375808)

    def test_quotes_are_part_of_the_input(self) -> None:
        exe = "/tmp/example/.local/share/grok-bot/appimage"
        quoted = steam_ids.shortcut_appid(exe, "Grok Bot")
        already = steam_ids.shortcut_appid(f'"{exe}"', "Grok Bot")
        self.assertEqual(quoted, already)
        bare_key = (exe + "Grok Bot").encode()
        import binascii

        bare = (binascii.crc32(bare_key) & 0xFFFFFFFF) | 0x80000000
        self.assertNotEqual(quoted, bare)

    def test_high_bit_is_set(self) -> None:
        appid = steam_ids.shortcut_appid("/opt/grok/appimage", "Grok Bot")
        self.assertGreaterEqual(appid, 0x80000000)
        self.assertLessEqual(appid, 0xFFFFFFFF)

    def test_game_id_does_not_fit_in_a_js_number(self) -> None:
        # Callers that hand this to JavaScript must send it as a decimal string.
        gid = steam_ids.game_id(steam_ids.shortcut_appid("/opt/grok/appimage", "Grok Bot"))
        self.assertGreater(gid, 2**53)

    def test_read_u32_and_override(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            path = str(Path(tmp) / "shortcut-appid")
            self.assertIsNone(steam_ids.read_u32(path))
            Path(path).write_text("4000000001\n", encoding="utf-8")
            self.assertEqual(steam_ids.read_u32(path), 4000000001)
            Path(path).write_text("nope", encoding="utf-8")
            self.assertIsNone(steam_ids.read_u32(path))
            Path(path).write_text("42\n", encoding="utf-8")
            resolved = steam_ids.resolve_appid("/anywhere/appimage", "Grok Bot", path)
            self.assertEqual(resolved, 42)


if __name__ == "__main__":
    unittest.main()
