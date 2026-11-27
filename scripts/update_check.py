#!/usr/bin/env python3
"""Local-only git status; no fetch, pull or remote code execution."""
import json
from pathlib import Path
import subprocess
root=Path(__file__).resolve().parent.parent
if not (root/'.git').exists():
    print(json.dumps({'available':False,'reason':'Installed release; use a reviewed release archive to update.'}))
else:
    result=subprocess.run(['git','-C',str(root),'rev-list','--count','HEAD..@{upstream}'],capture_output=True,text=True,timeout=5)
    count=int(result.stdout.strip()) if result.returncode==0 and result.stdout.strip().isdigit() else 0
    print(json.dumps({'available':count>0,'commits':count,'files':0,'bytes':0,'local_refs_only':True}))
