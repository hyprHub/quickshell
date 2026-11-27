#!/usr/bin/env python3
"""Use Qt's real QML parser when qmlformat is available; never rewrite files."""
import os
from pathlib import Path
import shutil
import subprocess
import sys

base=Path(__file__).resolve().parent.parent
parser=os.environ.get('QMLFORMAT_BIN') or shutil.which('qmlformat')
if not parser:
    candidate=Path('/usr/lib/qt6/bin/qmlformat')
    if candidate.is_file(): parser=str(candidate)
if not parser:
    print('SKIP: Qt QML parser not installed (delimiter checks still run).')
    sys.exit(0)
files=sorted(base.rglob('*.qml'))
failed=[]
for file in files:
    try:
        result=subprocess.run([parser,str(file)],stdout=subprocess.DEVNULL,
                              stderr=subprocess.PIPE,text=True,timeout=15)
        if result.returncode: failed.append((file,result.stderr))
    except (OSError,subprocess.SubprocessError) as error:
        failed.append((file,str(error)))
for file,message in failed:
    print(str(file.relative_to(base))+': '+message,file=sys.stderr)
print(f'Qt QML parser: {len(files)} files; {len(failed)} failures')
sys.exit(1 if failed else 0)
