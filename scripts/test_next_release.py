#!/usr/bin/env python3
"""Isolated regression checks for the five maintenance stages."""
from pathlib import Path
import importlib.util
import json
import os
import signal
import subprocess
import shutil
import struct
import zlib
import sys
import tempfile
import unittest
from unittest.mock import patch,Mock

HERE=Path(__file__).resolve().parent
sys.path.insert(0,str(HERE))
import desktop_tools as tools
import settings_backup as backup
import rollback
import recorder
import runtime_probe
import printing_backend as printer

class BackupTests(unittest.TestCase):
    def payload(self,files): return {'format':backup.FORMAT,'version':1,'files':files}
    def test_real_layout_schema_roundtrip_and_undo(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp)
            (root/'config.json').write_text('{"design":"apple","uiScale":1.25,"backgroundGrid":true}')
            (root/'bar.json').write_text('{"cfgs":{},"perScreen":true,"zones":{},"style":{}}')
            (root/'notifications.json').write_text('{"secret":"not exported"}')
            exported=backup.export_data(root)
            self.assertNotIn('notifications.json',exported['files'])
            backup.import_data(root,self.payload({'config.json':{'design':'native'},'desk.json':{'items':[]}}))
            self.assertEqual(json.loads((root/'config.json').read_text())['design'],'native')
            backup.undo(root)
            self.assertEqual(json.loads((root/'config.json').read_text())['design'],'apple')
            self.assertFalse((root/'desk.json').exists())
            self.assertEqual((root/'notifications.json').read_text(),'{"secret":"not exported"}')
    def test_empty_original_state_can_be_recovered(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp)
            backup.import_data(root,self.payload({'config.json':{'design':'apple'}}))
            backup.undo(root)
            self.assertFalse((root/'config.json').exists())
    def test_rejects_traversal_unknown_values_and_nonfinite(self):
        payloads=[self.payload({'../escape.json':{}}),self.payload({'config.json':{'design':'invalid'}}),
                  self.payload({'config.json':{'uiScale':float('nan')}}),
                  self.payload({'config.json':{'reducedMotion':'false'}}),
                  self.payload({'bar.json':{'cfgs':{'__proto__':{}}}})]
        for payload in payloads:
            with self.subTest(payload=payload),self.assertRaises(ValueError): backup.validate(payload)
    def test_invalid_import_does_not_change_existing_data(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp);(root/'config.json').write_text('{"design":"native"}')
            with self.assertRaises(ValueError): backup.import_data(root,self.payload({'config.json':{'badKey':True}}))
            self.assertEqual((root/'config.json').read_text(),'{"design":"native"}')
            self.assertFalse((root/'hyprhub-backups').exists())
    def test_partial_write_failure_restores_first_file(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp);(root/'config.json').write_text('{"design":"native"}')
            atomic=backup.atomic_text
            def fail(path,text):
                if Path(path)==root/'desk.json': raise OSError('simulated disk full')
                atomic(path,text)
            with patch.object(backup,'atomic_text',side_effect=fail),self.assertRaises(OSError):
                backup.import_data(root,self.payload({'config.json':{'design':'apple'},'desk.json':{'items':[]}}))
            self.assertEqual((root/'config.json').read_text(),'{"design":"native"}')
            self.assertFalse((root/'desk.json').exists())
    def test_symlink_destination_is_not_followed(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp); other=root/'other';other.write_text('original')
            (root/'config.json').symlink_to(other)
            with self.assertRaises(ValueError): backup.import_data(root,self.payload({'config.json':{'design':'apple'}}))
            self.assertEqual(other.read_text(),'original')
    def test_local_file_urls_decode_and_remote_urls_rejected(self):
        self.assertEqual(backup.local_path('file:///tmp/my%20settings.json'),Path('/tmp/my settings.json'))
        with self.assertRaises(ValueError): backup.local_path('https://example.com/config.json')

class RollbackTests(unittest.TestCase):
    def test_exact_backup_restored_current_kept(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp); config=root/'quickshell';config.mkdir();(config/'shell.qml').write_text('new')
            older=root/'quickshell.hyprhub-backup-20260101';older.mkdir();(older/'shell.qml').write_text('old')
            result=rollback.restore(config,older)
            self.assertEqual((config/'shell.qml').read_text(),'old')
            self.assertEqual((Path(result['backup'])/'shell.qml').read_text(),'new')
    def test_unrelated_folder_is_never_restored(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp);config=root/'quickshell';config.mkdir();other=root/'unrelated';other.mkdir();(other/'shell.qml').touch()
            with self.assertRaises(ValueError):rollback.restore(config,other)

class DesktopTests(unittest.TestCase):
    def test_wallpaper_path_never_interpolated_into_shell(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp);image=root/"image ' $(touch BAD).png";image.touch()
            with patch.object(tools.shutil,'which',return_value='/usr/bin/swww'),patch.object(tools,'run',return_value='') as run,patch.dict(os.environ,{'XDG_CONFIG_HOME':str(root/'cfg')}):
                tools.wallpaper_set(image,True)
                self.assertEqual(run.call_args.args[0],['swww','img',str(image),'--transition-type','none'])
            self.assertFalse((root/'BAD').exists())
    def test_wallpapers_missing_folder_and_filters(self):
        self.assertEqual(tools.wallpaper_list('/nonexistent/hyprhub-wallpapers'),[])
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp);(root/'a.png').touch();(root/'b.txt').touch()
            self.assertEqual(tools.wallpaper_list(root),[str(root/'a.png')])
    def test_passive_ipv4_ipv6_and_process_parsing(self):
        data='ESTAB 0 0 127.0.0.1:4000 192.0.2.1:443 users:(("app",pid=5,fd=1))\nESTAB 0 0 [::1]:4001 [2001:db8::1]:443\n'
        self.assertEqual(tools.parse_outbound(data),[('app','192.0.2.1','443'),('?','2001:db8::1','443')])
    def test_clipboard_preview_does_not_store_plain_text(self):
        result=tools.clipboard(b'hello\nworld\tvalue')
        self.assertTrue(result.startswith('txt\t'));self.assertTrue(result.endswith('hello world value'))
        with patch.dict(os.environ,{'CLIPBOARD_STATE':'sensitive'}): self.assertTrue(tools.clipboard(b'password').startswith('secret\t'))
    def test_wallpaper_history_is_bounded(self):
        with tempfile.TemporaryDirectory() as tmp:
            path=Path(tmp)/'history'
            for i in range(65):tools.history(path,str(i))
            self.assertEqual(len(path.read_text().splitlines()),60)
            self.assertEqual(path.read_text().splitlines()[0],'5')

class RealConverterTests(unittest.TestCase):
    @unittest.skipUnless(shutil.which('ffmpeg'),'ffmpeg not installed')
    def test_real_thumbnail_with_quoted_filename(self):
        def chunk(kind,data):
            return struct.pack('>I',len(data))+kind+data+struct.pack('>I',zlib.crc32(kind+data)&0xffffffff)
        png=b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',2,2,8,2,0,0,0))+chunk(b'IDAT',zlib.compress((b'\0'+b'\xff\0\0'*2)*2))+chunk(b'IEND',b'')
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp);source=root/'source';source.mkdir();name="red ' $(touch BAD).png"
            (source/name).write_bytes(png)
            result=tools.thumbnails(source,root/'thumbs')
            self.assertTrue(result['ok'],result)
            self.assertEqual(result['indexed'],1)
            self.assertTrue((root/'thumbs'/name).is_file())
            self.assertIn(name+'\t#',(root/'thumbs/colors.tsv').read_text())
            self.assertFalse((root/'BAD').exists())
    @unittest.skipUnless(shutil.which('pdfinfo') and shutil.which('pdftoppm'),'Poppler not installed')
    def test_real_pdf_preview(self):
        objects=[b'<< /Type /Catalog /Pages 2 0 R >>',b'<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
                 b'<< /Type /Page /Parent 2 0 R /MediaBox [0 0 300 200] /Resources << >> /Contents 4 0 R >>',
                 b'<< /Length 29 >>\nstream\n1 0 0 rg 10 10 100 100 re f\nendstream']
        data=b'%PDF-1.4\n'; offsets=[0]
        for i,obj in enumerate(objects,1):
            offsets.append(len(data));data+=str(i).encode()+b' 0 obj\n'+obj+b'\nendobj\n'
        start=len(data);data+=b'xref\n0 5\n0000000000 65535 f \n'+b''.join(f'{x:010} 00000 n \n'.encode() for x in offsets[1:])
        data+=b'trailer\n<< /Size 5 /Root 1 0 R >>\nstartxref\n'+str(start).encode()+b'\n%%EOF\n'
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp);source=root/'fixture.pdf';source.write_bytes(data)
            with patch.object(printer.Path,'home',return_value=root): result=printer.prepare(source)
            self.assertEqual(result['pages'],1)
            self.assertEqual(result['wpt'],300)
            self.assertEqual(len(result['thumbs']),1)
            self.assertTrue(Path(result['thumbs'][0]).is_file())


class RecorderTests(unittest.TestCase):
    def test_stale_pid_never_signalled(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp);(root/'session.json').write_text('{"pid":123,"ticks":"1","file":"/tmp/out.mkv"}')
            (root/'recording.state').write_text('1')
            with patch.object(recorder,'belongs',return_value=False),patch.object(recorder.os,'kill') as kill:
                result=recorder.execute('stop',root)
            self.assertFalse(result['active']);kill.assert_not_called()
            self.assertFalse((root/'recording.state').exists())
    def test_only_owned_recorder_receives_sigint(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp); data={'pid':123,'ticks':'1','file':'/tmp/out.mkv'}
            (root/'session.json').write_text(json.dumps(data))
            with patch.object(recorder,'belongs',return_value=True),patch.object(recorder.os,'kill') as kill:
                result=recorder.execute('stop',root)
            self.assertTrue(result['stopping']);kill.assert_called_once_with(123,signal.SIGINT)
    def test_identity_requires_program_output_and_start_ticks(self):
        data={'pid':10,'ticks':'123','file':'/tmp/a.mkv'}
        with patch.object(recorder,'proc_identity',return_value={'ticks':'123','argv':['/usr/bin/wf-recorder','-f','/tmp/a.mkv']}):self.assertTrue(recorder.belongs(data))
        with patch.object(recorder,'proc_identity',return_value={'ticks':'999','argv':['/usr/bin/wf-recorder','-f','/tmp/a.mkv']}):self.assertFalse(recorder.belongs(data))
        with patch.object(recorder,'proc_identity',return_value={'ticks':'123','argv':['other','/tmp/a.mkv']}):self.assertFalse(recorder.belongs(data))

class DiagnosticsTests(unittest.TestCase):
    def test_missing_tools_and_timeouts_are_reported(self):
        self.assertEqual(runtime_probe.probe(['none'],find=lambda _:None)['status'],'missing')
        def timeout(*a,**k):raise subprocess.TimeoutExpired(a[0],6)
        self.assertEqual(runtime_probe.probe(['tool'],run=timeout,find=lambda _:True)['status'],'error')
    def test_nonempty_hyprland_configerrors_is_failure(self):
        def run(argv,**kwargs):return Mock(returncode=0,stdout='bad config' if argv[-1]=='configerrors' else '',stderr='')
        result=runtime_probe.collect(Path('/tmp/config'),run=run,find=lambda x:'/usr/bin/'+x)
        self.assertEqual(result['checks']['config_errors']['status'],'error')

class PrinterTests(unittest.TestCase):
    def test_caps_preserves_advertised_values(self):
        with patch.object(printer,'run',return_value='PageSize/Page Size: *A4 Letter\nDuplex/Sides: *None DuplexNoTumble\n'):
            result=printer.caps('device')
        self.assertEqual(result['options']['PageSize']['current'],'A4')
        self.assertEqual(result['options']['PageSize']['values'],['A4','Letter'])
    def test_no_printers_is_not_a_stopped_cups_server(self):
        def run(argv,**kwargs):
            if argv[-1]=='-r':return 'scheduler is running'
            raise RuntimeError('lpstat: No destinations added.')
        with patch.object(printer.shutil,'which',return_value=True),patch.object(printer,'run',side_effect=run):
            result=printer.printers()
        self.assertTrue(result['cups']);self.assertFalse(result['printers'])

if __name__=='__main__':unittest.main(verbosity=2)
