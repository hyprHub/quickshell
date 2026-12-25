#!/usr/bin/env python3
"""No graphical session needed; tests are read-only or use mocked dependencies."""
import importlib.util
from pathlib import Path
import subprocess
import sys
import unittest
from unittest.mock import Mock

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import settings_health as health


def mocked_run(outputs):
    def run(cmd, **kwargs):
        if cmd[0] == 'hyprctl':
            return Mock(returncode=0, stdout=outputs)
        if cmd[0] == 'pgrep':
            return Mock(returncode=1, stdout='')
        raise AssertionError('Unexpected external call: ' + str(cmd))
    return run


class SettingsHealthTests(unittest.TestCase):
    def test_all_expected_shortcuts_bound(self):
        import hypr_integration as integration
        entries=[]
        for chord, name, _ in integration.SHORTCUTS:
            mods, key = integration.canonical(chord)
            mask=sum(integration.MASKS[m] for m in mods)
            entries.append({'modmask':mask, 'key':key, 'dispatcher':'global','arg':'quickshell:'+name})
        r=health.evaluate_shortcuts(entries)
        self.assertEqual(r['total'], len(integration.SHORTCUTS))
        self.assertEqual(r['active'], len(integration.SHORTCUTS))
        self.assertFalse(r['conflicts'])
        self.assertFalse(r['unbound'])

    def test_existing_user_bind_detected_as_conflict_without_replacement(self):
        r=health.evaluate_shortcuts([{'modmask':64, 'key':'A', 'dispatcher':'exec', 'arg':'my audio'}])
        self.assertEqual(r['active'], 0)
        self.assertIn('SUPER + A', r['conflicts'][0])
        self.assertEqual(len(r['unbound']), 9)

    def test_unavailable_hyprland_is_not_misreported_as_zero_shortcuts(self):
        r=health.evaluate_shortcuts(None)
        self.assertEqual(r['status'], 'unknown')

    def test_report_readonly_and_missing_dependencies(self):
        run=mocked_run('[]')
        r=health.report(find=lambda cmd: '/usr/bin/'+cmd if cmd in ('pgrep','hyprctl') else None, run=run)
        self.assertTrue(r['ok'])
        self.assertTrue(r['missing'])
        self.assertEqual(r['shortcuts']['status'],'ok')

    def test_bar_user_customizations_not_deleted_on_read(self):
        text=(HERE.parent/'services/BarConfig.qml').read_text()
        start=text.index('    function readZones(raw) {')
        end=text.index('    function readStyle(raw) {',start)
        segment=text[start:end]
        self.assertIn('return zones;', segment)
        self.assertNotIn('return bad ? root.defaults()',segment)
        self.assertNotIn('readZones(store',segment)

    def test_bar_custom_styles_not_replaced_with_empty_defaults(self):
        text=(HERE.parent/'services/BarConfig.qml').read_text()
        start=text.index('    function readStyle(raw) {')
        end=text.index('    FileView {',start)
        segment=text[start:end]
        self.assertIn('out[key] = v;',segment)
        self.assertNotIn('raw.barStyle !== "modular"',segment)

    def test_no_missing_minimal_mode_binary_reference(self):
        settings=(HERE.parent/'panels/Settings.qml').read_text()
        self.assertNotIn('.local/bin/minimal-mode', settings)
        shell=(HERE.parent/'shell.qml').read_text()
        for key in ('widgetsEnabled', 'dockEnabled', 'drawEnabled', 'quickActionsEnabled'):
            self.assertIn('Prefs.'+key+' && !Prefs.minimalMode',shell)


if __name__ == '__main__':
    unittest.main(verbosity=2)
