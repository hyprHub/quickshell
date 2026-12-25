#!/usr/bin/env python3
"""Offline mocked checks of routing and cursor backends: python3 scripts/test_backends.py"""
import importlib.util
from pathlib import Path
import json
import os
import subprocess
import tempfile
import unittest
from unittest.mock import patch

BASE = Path(__file__).resolve().parent


def load(name):
    spec = importlib.util.spec_from_file_location(name, BASE / (name + '.py'))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod

bt = load('bt_audio')
cur = load('cursor_theme')
output = load('audio_output')
hypr = load('hypr_integration')
power = load('power_action')
MAC = 'AA:BB:CC:DD:EE:FF'
BT = 'bluez_output.AA_BB_CC_DD_EE_FF.1'
OTHER = 'bluez_output.11_22_33_44_55_66.1'


class BluetoothTests(unittest.TestCase):
    def test_match_only_connected_mac(self):
        sinks = [{'name': OTHER, 'state': 'RUNNING'}, {'name': BT, 'state': 'SUSPENDED'}]
        with patch.object(bt, 'pactl_list', return_value=sinks):
            self.assertEqual(bt.find_sink(MAC)['name'], BT)
            self.assertIsNone(bt.find_sink('00:00:00:00:00:00'))

    def test_route_moves_live_apps(self):
        def lookup(group):
            if group == 'sinks': return [{'name': BT}]
            if group == 'sink-inputs': return [{'index': 11}, {'index': 12}]
            return []
        calls = []
        with patch.object(bt, 'pactl_list', side_effect=lookup), \
             patch.object(bt, 'run', side_effect=lambda *a: calls.append(a) or ''), \
             patch.object(bt.shutil, 'which', return_value='/usr/bin/pactl'):
            bt.route(MAC, retries=1)
        self.assertIn(('pactl', 'set-default-sink', BT), calls)
        self.assertIn(('pactl', 'move-sink-input', '11', BT), calls)
        self.assertIn(('pactl', 'move-sink-input', '12', BT), calls)

    def test_absent_sink_is_reported(self):
        with patch.object(bt, 'pactl_list', return_value=[]), \
             patch.object(bt.shutil, 'which', return_value='/usr/bin/pactl'):
            with self.assertRaisesRegex(RuntimeError, 'no BlueZ audio sink'):
                bt.route(MAC, retries=1)

    def test_reject_invalid_address(self):
        with self.assertRaises(ValueError):
            bt.mac_key('AA; echo BAD')


class OutputSelectionTests(unittest.TestCase):
    def test_manual_sink_select_moves_live_streams(self):
        calls = []
        def fake_run(*cmd):
            calls.append(cmd)
            if cmd[-2:] == ('list', 'sinks'):
                return json.dumps([{'name': 'alsa_output.pci-0000.00.1f.3'}])
            if cmd[-2:] == ('list', 'sink-inputs'):
                return json.dumps([{'index': 8}])
            return ''
        with patch.object(output.shutil, 'which', return_value='/usr/bin/pactl'), \
             patch.object(output, 'run', side_effect=fake_run):
            output.switch_sink('alsa_output.pci-0000.00.1f.3')
        self.assertIn(('pactl', 'set-default-sink', 'alsa_output.pci-0000.00.1f.3'), calls)
        self.assertIn(('pactl', 'move-sink-input', '8', 'alsa_output.pci-0000.00.1f.3'), calls)

    def test_manual_sink_rejects_nonexistent_node(self):
        with patch.object(output.shutil, 'which', return_value='/usr/bin/pactl'), \
             patch.object(output, 'run', return_value='[]'):
            with self.assertRaisesRegex(RuntimeError, 'no longer available'):
                output.switch_sink('nonexistent')


class PowerTests(unittest.TestCase):
    def test_new_hyprland_lua_logout_dispatcher(self):
        calls = []
        def fake_run(argv, **kwargs):
            calls.append(list(argv))
            return subprocess.CompletedProcess(argv, 0, 'ok', '')
        result = power.execute('logout', run=fake_run, locate=lambda n: '/usr/bin/'+n)
        self.assertTrue(result['ok'])
        self.assertEqual(calls, [['hyprctl', 'dispatch', 'hl.dsp.exit()']])

    def test_reboot_and_poweroff_are_exact_allowlisted_commands(self):
        calls = []
        def fake_run(argv, **kwargs):
            calls.append(list(argv))
            return subprocess.CompletedProcess(argv, 0, '', '')
        for op in ('reboot','poweroff'):
            self.assertTrue(power.execute(op, run=fake_run, locate=lambda n: '/usr/bin/'+n)['ok'])
        self.assertEqual(calls, [['systemctl','reboot'], ['systemctl','poweroff']])

    def test_power_errors_return_without_freeze(self):
        def denied(argv, **kwargs):
            return subprocess.CompletedProcess(argv, 1, '', 'Authentication denied')
        with self.assertRaisesRegex(RuntimeError, 'Authentication denied'):
            power.execute('reboot', run=denied, locate=lambda n: '/usr/bin/'+n)
        with self.assertRaisesRegex(ValueError, 'Unsupported'):
            power.execute('anything', run=denied)

    def test_power_timeout_bounded(self):
        def hung(argv, **kwargs):
            raise subprocess.TimeoutExpired(argv, 8)
        with self.assertRaisesRegex(RuntimeError, 'timed out'):
            power.execute('poweroff', run=hung, locate=lambda n: '/usr/bin/'+n)


class CursorTests(unittest.TestCase):
    def test_xcursor_save_with_backup_without_hyprcursor_call(self):
        with tempfile.TemporaryDirectory() as tmp:
            base = Path(tmp)
            cfg = base / '.config' / 'hypr'
            cfg.mkdir(parents=True)
            conf = cfg / 'hyprland.conf'
            conf.write_text('general {\n gaps_in = 5\n}\n')
            theme = base / '.icons' / 'Test-Cursor'
            (theme / 'cursors').mkdir(parents=True)
            calls = []
            with patch.dict(os.environ, {'XDG_CONFIG_HOME': str(base / '.config')}), \
                 patch.object(cur, 'theme_roots', return_value=[base / '.icons']), \
                 patch.object(cur.shutil, 'which', side_effect=lambda c: '/usr/bin/' + c if c == 'hyprctl' else None), \
                 patch.object(cur.subprocess, 'run', side_effect=lambda *a, **k: calls.append(a[0]) or subprocess.CompletedProcess(a[0], 0, 'ok', '')):
                cur.apply('Test-Cursor', 24)
            self.assertEqual(calls, [['hyprctl', 'setcursor', 'Test-Cursor', '24']])
            self.assertEqual(len(list(cfg.glob('hyprland.conf.before-hyprhub-cursor-*'))), 1)
            config = (cfg / 'hyprhub-cursor.conf').read_text()
            self.assertIn('XCURSOR_THEME,Test-Cursor', config)
            self.assertNotIn('exec-once = hyprctl', config)
            self.assertIn('source = ~/.config/hypr/hyprhub-cursor.conf', conf.read_text())

    def test_symlink_main_config_is_protected(self):
        with tempfile.TemporaryDirectory() as tmp:
            base = Path(tmp)
            cfg = base / '.config' / 'hypr'
            cfg.mkdir(parents=True)
            dest = base / 'original.conf'
            dest.write_text('a=1')
            (cfg / 'hyprland.conf').symlink_to(dest)
            theme = base / '.icons' / 'Test-Cursor'
            (theme / 'cursors').mkdir(parents=True)
            with patch.dict(os.environ, {'XDG_CONFIG_HOME': str(base / '.config')}), \
                 patch.object(cur, 'theme_roots', return_value=[base / '.icons']):
                with self.assertRaisesRegex(RuntimeError, 'symlink'):
                    cur.apply('Test-Cursor', 24)
            self.assertEqual(dest.read_text(), 'a=1')



class HyprlandIntegrationTests(unittest.TestCase):
    def test_lua_shortcuts_skips_existing_and_is_idempotent(self):
        with tempfile.TemporaryDirectory() as tmp:
            cfg = Path(tmp) / 'hypr'
            cfg.mkdir()
            main = cfg / 'hyprland.lua'
            main.write_text('hl.bind("SUPER + A", hl.dsp.exec_cmd("pavucontrol"))\n')
            first = hypr.install(cfg, live={hypr.canonical('SUPER + TAB')})
            self.assertEqual(first['format'], 'lua')
            self.assertTrue(first['main_updated'])
            self.assertIn(('SUPER + A','audioPanel'), first['skipped'])
            self.assertIn(('SUPER + TAB','overview'), first['skipped'])
            generated = (cfg / 'hyprhub' / 'shortcuts.lua').read_text()
            self.assertIn('hl.dsp.global("quickshell:settings")', generated)
            self.assertNotIn('quickshell:audioPanel', generated)
            second = hypr.install(cfg, live={hypr.canonical('SUPER + TAB')})
            self.assertFalse(second['main_updated'])
            self.assertEqual(main.read_text().count('require("hyprhub.shortcuts")'), 1)
            self.assertEqual(len(list(cfg.glob('hyprland.lua.before-hyprhub-*'))), 1)

    def test_legacy_shortcuts_keep_existing_bindings(self):
        with tempfile.TemporaryDirectory() as tmp:
            cfg = Path(tmp) / 'hypr'
            cfg.mkdir()
            main = cfg / 'hyprland.conf'
            main.write_text('bind = SUPER, D, exec, rofi\n')
            result = hypr.install(cfg, live=set())
            self.assertEqual(result['format'], 'conf')
            self.assertNotIn('quickshell:launcher', (cfg / 'hyprhub-shortcuts.conf').read_text())
            self.assertIn('source = ~/.config/hypr/hyprhub-shortcuts.conf', main.read_text())

    def test_lua_cursor_apply_and_live_hyprcursor(self):
        with tempfile.TemporaryDirectory() as tmp:
            base = Path(tmp)
            cfg = base / '.config' / 'hypr'
            cfg.mkdir(parents=True)
            main = cfg / 'hyprland.lua'
            main.write_text('hl.env("XCURSOR_SIZE", "22")\n')
            cursor = base / '.icons' / 'TestHypr'
            cursor.mkdir(parents=True)
            (cursor / 'manifest.hl').write_text('name=TestHypr')
            with patch.dict(os.environ, {'XDG_CONFIG_HOME': str(base / '.config')}), \
                 patch.object(cur, 'theme_roots', return_value=[base / '.icons']), \
                 patch.object(cur.shutil, 'which', side_effect=lambda c: '/usr/bin/hyprctl' if c=='hyprctl' else None), \
                 patch.object(cur.subprocess, 'run', return_value=subprocess.CompletedProcess(['hyprctl'],0,'ok','')):
                cur.apply('TestHypr', 32)
                self.assertEqual(cur.current_theme(),'TestHypr')
                self.assertEqual(cur.state()['size'],32)
            self.assertIn('require("hyprhub.cursor")', main.read_text())
            self.assertIn('hl.env("HYPRCURSOR_THEME", "TestHypr")', (cfg/'hyprhub'/'cursor.lua').read_text())
            self.assertEqual(len(list(cfg.glob('hyprland.lua.before-hyprhub-cursor-*'))),1)

    def test_hypr_config_symlink_never_edited(self):
        with tempfile.TemporaryDirectory() as tmp:
            cfg=Path(tmp)/'hypr'; cfg.mkdir()
            dest=Path(tmp)/'actual.lua'; dest.write_text('hl={}')
            (cfg/'hyprland.lua').symlink_to(dest)
            with self.assertRaisesRegex(RuntimeError,'symlink'):
                hypr.install(cfg,live=set())
            self.assertEqual(dest.read_text(),'hl={}')

if __name__ == '__main__':
    unittest.main(verbosity=2)
