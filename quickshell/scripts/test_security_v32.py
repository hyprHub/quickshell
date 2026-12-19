#!/usr/bin/env python3
"""Security & portability regression tests for HyprHub Quickshell v3.2.0."""
import json
import os
import re
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


class SetCursorSecurityTests(unittest.TestCase):
    def setUp(self):
        self.script = ROOT / "bin/set-cursor.sh"

    def run_cursor(self, *args, env_extra=None):
        env = os.environ.copy()
        if env_extra:
            env.update(env_extra)
        return subprocess.run(
            ["bash", str(self.script), *args],
            env=env,
            capture_output=True,
            text=True,
            timeout=10,
        )

    def test_no_hardcoded_home_grid(self):
        txt = self.script.read_text(encoding="utf-8")
        self.assertNotIn("/home/grid", txt)

    def test_rejects_lua_and_shell_injection_themes(self):
        for bad in (
            'x"); os.execute("id"); --',
            "../evil",
            "theme/slash",
            "theme&amp",
            "bad theme",
            "$(id)",
        ):
            res = self.run_cursor(bad, "24")
            self.assertNotEqual(res.returncode, 0, f"Accepted unsafe theme: {bad!r}")

    def test_rejects_non_numeric_and_out_of_range_sizes(self):
        for bad in ("abc", "a[$(id)]", "10", "128", "-5", "24;id"):
            res = self.run_cursor("Bibata-Modern-Ice", bad)
            self.assertNotEqual(res.returncode, 0, f"Accepted unsafe size: {bad!r}")

    def test_valid_apply_uses_xdg_and_does_not_touch_main_lua(self):
        with tempfile.TemporaryDirectory() as tmp:
            home = Path(tmp)
            cfg = home / ".config"
            main_lua = cfg / "hypr/hyprland.lua"
            main_lua.parent.mkdir(parents=True, exist_ok=True)
            main_lua.write_text("-- original main config\n", encoding="utf-8")
            fake_bin = home / "bin"
            fake_bin.mkdir()
            env = {
                "HOME": str(home),
                "XDG_CONFIG_HOME": str(cfg),
                "PATH": f"{fake_bin}:{os.environ.get('PATH', '')}",
            }
            res = self.run_cursor("Bibata-Modern-Ice", "28", env_extra=env)
            self.assertEqual(res.returncode, 0, res.stderr)
            payload = json.loads(res.stdout)
            self.assertTrue(payload["ok"])
            self.assertEqual(payload["theme"], "Bibata-Modern-Ice")
            self.assertEqual(payload["size"], 28)
            self.assertEqual(main_lua.read_text(encoding="utf-8"), "-- original main config\n")
            cursor_lua = (cfg / "hypr/hyprhub/cursor.lua").read_text(encoding="utf-8")
            self.assertIn('hl.env("XCURSOR_THEME", "Bibata-Modern-Ice")', cursor_lua)


class QmlSecurityStaticTests(unittest.TestCase):
    def test_clipboard_uses_positional_args_and_digit_filter(self):
        txt = (ROOT / "panels/Clipboard.qml").read_text(encoding="utf-8")
        self.assertIn("safeImageIds", txt)
        self.assertRegex(txt, r"cliphist decode .+?\$1.+? \| wl-copy")
        self.assertNotIn('cliphist decode " + entry.id', txt)

    def test_notification_card_uses_positional_arg(self):
        txt = (ROOT / "overlays/NotificationCard.qml").read_text(encoding="utf-8")
        self.assertRegex(txt, r"wl-copy --type image/png < .+?\$1")

    def test_dnd_avoids_shell(self):
        txt = (ROOT / "services/Dnd.qml").read_text(encoding="utf-8")
        self.assertNotIn("sh", re.findall(r'"(sh|bash)"', txt))
        self.assertIn('["touch", root.statePath]', txt)
        self.assertIn('["rm", "-f", root.statePath]', txt)

    def test_curl_enforces_https_and_url_encoding(self):
        vpn = (ROOT / "services/Vpn.qml").read_text(encoding="utf-8")
        wx = (ROOT / "services/Weather.qml").read_text(encoding="utf-8")
        self.assertIn('"--proto", "=https"', vpn)
        self.assertIn('"--proto", "=https"', wx)
        self.assertIn("encodeURIComponent", wx)

    def test_cursor_settings_has_no_hardcoded_home(self):
        txt = (ROOT / "panels/CursorSettings.qml").read_text(encoding="utf-8")
        self.assertNotIn("/home/grid", txt)
        self.assertIn('["python3", root.script, "apply"', txt)

    def test_language_files_free_of_middle_dot_and_aligned(self):
        en = json.loads((ROOT / "lang/en.json").read_text(encoding="utf-8"))
        uz = json.loads((ROOT / "lang/uz.json").read_text(encoding="utf-8"))
        self.assertEqual(set(en.keys()), set(uz.keys()))
        for name, data in (("en.json", en), ("uz.json", uz)):
            for k, v in data.items():
                if isinstance(v, str):
                    self.assertNotIn("·", v, f"{name}:{k} still contains middle dot")


if __name__ == "__main__":
    unittest.main(verbosity=2)
