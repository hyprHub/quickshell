#!/usr/bin/env python3
"""Reject Qt's duplicate-binding diagnostics, separate from unavailable imports.
This is not a claim that the full Quickshell C++ API has been type-checked.
"""
import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile


def diagnostics(linter, paths):
    result=subprocess.run([linter,'--json','-',*map(str,paths)],capture_output=True,text=True,timeout=40)
    try: data=json.loads(result.stdout)
    except ValueError: raise RuntimeError('qmllint returned no readable JSON: '+result.stderr[:400]) from None
    if not isinstance(data.get('files'),list) or len(data['files'])!=len(paths):
        raise RuntimeError('qmllint did not return a diagnostic record for every input')
    return [(record['filename'],warning) for record in data['files']
            for warning in record.get('warnings',[]) if warning.get('id','').startswith('duplicate')]


def validate(linter,paths):
    duplicates=[]
    for offset in range(0,len(paths),25):duplicates.extend(diagnostics(linter,paths[offset:offset+25]))
    return duplicates


def self_test(linter):
    with tempfile.TemporaryDirectory() as tmp:
        bad=Path(tmp)/'Bad.qml';good=Path(tmp)/'Good.qml'
        bad.write_text('import QtQuick\nRectangle { visible: true; visible: false }\n')
        good.write_text('import QtQuick\nRectangle { visible: true && false }\n')
        if not validate(linter,[bad]) or validate(linter,[good]):
            raise RuntimeError('Duplicate-binding lint self-test failed')


def main():
    parser=argparse.ArgumentParser();parser.add_argument('files',nargs='*');args=parser.parse_args()
    linter=os.environ.get('QMLLINT_BIN') or shutil.which('qmllint')
    if not linter and Path('/usr/lib/qt6/bin/qmllint').is_file():linter='/usr/lib/qt6/bin/qmllint'
    if not linter:
        print('SKIP: qmllint missing; duplicate bindings have NOT been checked.');return 0
    help_res=subprocess.run([linter,'--help'],capture_output=True,text=True)
    if '--json' not in help_res.stdout and '--json' not in help_res.stderr:
        print('SKIP: qmllint does not support --json diagnostics.')
        return 0
    self_test(linter)
    paths=[Path(f) for f in args.files] if args.files else sorted(Path(__file__).resolve().parent.parent.rglob('*.qml'))
    found=validate(linter,paths)
    for path,warning in found:
        print(f"{path}:{warning.get('line',0)}: {warning['message']}",file=sys.stderr)
    print(f'Qt duplicate-binding lint: {len(paths)} files; {len(found)} diagnostics')
    return 1 if found else 0

if __name__=='__main__':
    try:sys.exit(main())
    except (OSError,ValueError,RuntimeError,subprocess.SubprocessError) as exc:
        print('QML binding check failed: '+str(exc),file=sys.stderr);sys.exit(1)
