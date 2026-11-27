#!/usr/bin/env python3
"""Desktop profile recovery and shipped audio integrity regression tests."""
import json
from pathlib import Path
import struct
import tempfile
import unittest
from unittest.mock import patch
import wave
import system_appearance as look
class VisualTests(unittest.TestCase):
    def test_profile_roundtrip_preserves_original_and_absent_files(self):
        with tempfile.TemporaryDirectory() as tmp:
            base=Path(tmp);config=base/'config';target=config/'gtk-3.0/settings.ini';target.parent.mkdir(parents=True)
            original='# User settings\n[Settings]\ngtk-theme-name=MyTheme\ngtk-font-name=Old 12\n[Other]\nvalue=1\n'
            target.write_text(original)
            result=look.apply(config,base/'data',base/'state',refresh=False)
            text=target.read_text();self.assertIn('gtk-theme-name=MyTheme',text);self.assertIn('[Other]\nvalue=1',text);self.assertIn('gtk-font-name=HyprHub Sans 10',text)
            self.assertEqual(len(list((base/'data/fonts/HyprHub').glob('*.ttf'))),9)
            look.restore(config,Path(result['backup']));self.assertEqual(target.read_text(),original)
            self.assertFalse((config/'qt6ct/qt6ct.conf').exists())
    def test_failure_rolls_back_configuration(self):
        with tempfile.TemporaryDirectory() as tmp:
            base=Path(tmp);config=base/'config';target=config/'gtk-3.0/settings.ini';target.parent.mkdir(parents=True);target.write_text('original\n')
            with patch.object(look.shutil,'copytree',side_effect=OSError('disk full')),self.assertRaises(OSError):look.apply(config,base/'data',base/'state',False)
            self.assertEqual(target.read_text(),'original\n')
    def test_config_symlink_rejected(self):
        with tempfile.TemporaryDirectory() as tmp:
            base=Path(tmp);target=base/'config/gtk-3.0/settings.ini';target.parent.mkdir(parents=True);outside=base/'outside';outside.write_text('private');target.symlink_to(outside)
            with self.assertRaises(ValueError):look.apply(base/'config',base/'data',base/'state',False)
            self.assertEqual(outside.read_text(),'private')
    def test_shipped_sounds_are_short_audible_pcm(self):
        sounds=list((look.ROOT/'assets/sounds').glob('*.wav'));self.assertEqual(len(sounds),18)
        for path in sounds:
            with wave.open(str(path)) as audio:
                self.assertEqual((audio.getnchannels(),audio.getsampwidth(),audio.getframerate()),(1,2,24000))
                self.assertLess(audio.getnframes()/24000,1.5)
                raw=audio.readframes(audio.getnframes());samples=struct.unpack('<'+'h'*(len(raw)//2),raw)
                self.assertGreater(max(samples),1000);self.assertLess(max(abs(x) for x in samples),20000)
                self.assertLess(abs(samples[0]),10);self.assertLess(abs(samples[-1]),100)
    def test_ini_without_final_newline(self):
        text=look.update_ini('[Settings]\nexisting=value','Settings',{'new':'yes'})
        self.assertIn('existing=value\nnew=yes\n',text)
if __name__=='__main__':unittest.main()
