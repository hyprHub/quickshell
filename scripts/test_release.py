#!/usr/bin/env python3
"""Regression tests for release changes; isolated files and mocked commands only."""
import importlib.util
import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

HERE=Path(__file__).resolve().parent

def load(name):
    spec=importlib.util.spec_from_file_location('release_'+name,HERE/(name+'.py'))
    module=importlib.util.module_from_spec(spec); spec.loader.exec_module(module)
    return module

backlight=load('backlight'); sysmon=load('sysmon'); calc=load('calc')
files=load('files-list'); installer=load('install'); integration=load('hypr_integration')

class BacklightTests(unittest.TestCase):
    def test_machine_columns_not_maximum_or_percentage(self):
        self.assertEqual(backlight.normalize('intel_backlight,backlight,480,40%,1200\n'),
                         'intel_backlight,480,1200,40.00%')
    def test_leds_are_not_laptop_backlight(self):
        with self.assertRaises(ValueError): backlight.normalize('caps,leds,1,100%,1')
    def test_missing_or_invalid_device(self):
        for data in ('','intel,backlight,0,0%,0','intel,backlight,20,20%,10'):
            with self.subTest(data=data), self.assertRaises(ValueError): backlight.normalize(data)

class MetricsTests(unittest.TestCase):
    def test_memory_reports_available_memory(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp); (root/'meminfo').write_text('MemTotal: 1048576 kB\nMemAvailable: 262144 kB\nMemFree: 1 kB\n')
            percent,label=sysmon.memory(root)
            self.assertEqual(percent,75); self.assertEqual(label,'0.8 / 1.0 GiB')
    def test_cpu_guest_not_double_counted(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp); (root/'stat').write_text('cpu 100 0 50 300 25 0 5 0 100 0\n')
            self.assertEqual(sysmon.cpu_ticks(root),(480,325))
    def test_metrics_follow_qml_fraction_contract(self):
        with patch.object(sysmon,'cpu_ticks',return_value=(200,75)), \
             patch.object(sysmon,'memory',return_value=(50,'half')), \
             patch.object(sysmon,'temperature',return_value=60):
            data,_=sysmon.snapshot((100,50))
        self.assertEqual(data['cpu'],.75)
        self.assertEqual(data['mem'],.5)
        self.assertEqual(data['temp'],.6)
        self.assertIsNone(data['gpu'])
    def test_cpu_initial_read_is_unknown(self):
        with patch.object(sysmon,'cpu_ticks',return_value=(100,50)), \
             patch.object(sysmon,'memory',return_value=(50,'half')), \
             patch.object(sysmon,'temperature',return_value=None):
            data,_=sysmon.snapshot()
        self.assertIsNone(data['cpu']); self.assertIsNone(data['temp'])

class CalculatorTests(unittest.TestCase):
    def test_arithmetic_and_precedence(self):
        self.assertEqual(calc.calculate('2+3*4'),'14')
        self.assertEqual(calc.calculate('(2+3)^2'),'25')
        self.assertEqual(calc.calculate('-10 / 4'),'-2.5')
    def test_rejects_code_and_resource_exhaustion(self):
        for expression in ("__import__('os').getcwd()",'9**999999','9**9**9','1/0','(-1)**0.5','1'*300):
            with self.subTest(expression=expression), self.assertRaises((ValueError,SyntaxError,ArithmeticError)):
                calc.calculate(expression)

class FilesTests(unittest.TestCase):
    def test_sorting_hidden_files_and_special_characters(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp); (root/'Folder').mkdir()
            (root/'photo "x".png').touch(); (root/'.private').touch(); (root/'notes.txt').touch()
            data=json.loads(json.dumps(files.listing(root)))
            self.assertEqual(data['entries'][0]['type'],'dir')
            self.assertEqual(len(data['entries']),3)
            self.assertTrue(data['entries'][2]['thumb'].endswith('.png'))
    def test_missing_directory_is_error(self):
        with self.assertRaises(OSError): files.listing('/path-does-not-exist-hyprhub')

class InstallerTests(unittest.TestCase):
    def test_repeated_install_preserves_backups_fonts_and_state(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp); config=root/'config'; bins=root/'bin'
            old=config/'quickshell'; (old/'assets/fonts').mkdir(parents=True)
            (old/'assets/fonts/custom.ttf').write_bytes(b'user font')
            (old/'shell.qml').write_text('original shell')
            state=root/'state'; state.mkdir(); (state/'config.json').write_text('{"uiScale":1.2}')
            for _ in range(2): installer.install(config,bins,shortcuts=False)
            backups=list(config.glob('quickshell.hyprhub-backup-*'))
            self.assertEqual(len(backups),2)
            self.assertTrue(any((b/'shell.qml').read_text()=='original shell' for b in backups))
            self.assertEqual((old/'assets/fonts/custom.ttf').read_bytes(),b'user font')
            self.assertEqual((state/'config.json').read_text(),'{"uiScale":1.2}')
            self.assertTrue(os.access(bins/'hyprhub-shell',os.X_OK))
            self.assertFalse(list(config.glob('.hyprhub-stage-*')))
    def test_failed_launcher_write_restores_existing_shell(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp); config=root/'config'; old=config/'quickshell'; old.mkdir(parents=True)
            (old/'shell.qml').write_text('original')
            bins=root/'bin'; bins.mkdir(); (bins/'hyprhub-shell').write_text('old launcher')
            copy=installer.shutil.copy2
            def failing_copy(src,dst,*args,**kwargs):
                if Path(dst)==bins/'hyprhub-shell': raise OSError('simulated disk failure')
                return copy(src,dst,*args,**kwargs)
            with patch.object(installer.shutil,'copy2',side_effect=failing_copy):
                with self.assertRaises(OSError): installer.install(config,bins,False)
            self.assertEqual((old/'shell.qml').read_text(),'original')
            self.assertEqual((bins/'hyprhub-shell').read_text(),'old launcher')
    def test_failed_fresh_install_leaves_no_half_install(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp); config=root/'config'; bins=root/'bin'
            copy=installer.shutil.copy2
            def failing_copy(src,dst,*args,**kwargs):
                if Path(dst)==bins/'hyprhub-shell': raise OSError('simulated disk failure')
                return copy(src,dst,*args,**kwargs)
            with patch.object(installer.shutil,'copy2',side_effect=failing_copy):
                with self.assertRaises(OSError): installer.install(config,bins,False)
            self.assertFalse((config/'quickshell').exists())
            self.assertFalse((bins/'hyprhub-shell').exists())
    def test_shortcut_conf_second_install_keeps_managed_binds(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp); (root/'hyprland.conf').write_text('bind = SUPER, D, exec, kitty\n')
            integration.install(root,live=set())
            first=(root/'hyprhub-shortcuts.conf').read_text()
            integration.install(root,live=set())
            self.assertEqual((root/'hyprhub-shortcuts.conf').read_text(),first)
            self.assertIn('quickshell:settings',first)
    def test_missing_config_does_not_mutate_hyprland(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp)
            with self.assertRaises(RuntimeError): integration.install(root,live=set())
            self.assertFalse(list(root.iterdir()))

class LauncherTests(unittest.TestCase):
    def test_paths_with_spaces_and_scoped_actions(self):
        with tempfile.TemporaryDirectory(prefix='hyprhub test ') as tmp:
            root=Path(tmp); binary=root/'bin'; binary.mkdir(); config=root/'my config'
            (config/'quickshell').mkdir(parents=True); (config/'quickshell/shell.qml').touch()
            executable=binary/'quickshell'
            log=root/'calls.jsonl'
            executable.write_text('#!/usr/bin/env python3\nimport os,sys,json\nwith open(os.environ["TEST_LOG"],"a") as f: f.write(json.dumps(sys.argv[1:])+"\\n")\n')
            executable.chmod(0o755)
            env=dict(os.environ,PATH=str(binary)+':'+os.environ['PATH'],XDG_CONFIG_HOME=str(config),TEST_LOG=str(log))
            subprocess.run(['bash',str(HERE/'hyprhub-shell'),'restart'],env=env,check=True)
            calls=[json.loads(line) for line in log.read_text().splitlines()]
            self.assertEqual(calls[0],['kill','-p',str(config/'quickshell')])
            self.assertEqual(calls[1],['-p',str(config/'quickshell'),'--no-duplicate','--daemonize'])
            self.assertNotIn('pkill',str(calls))

if __name__=='__main__': unittest.main(verbosity=2)
