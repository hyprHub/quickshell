#!/usr/bin/env python3
"""Nonrecursive browser listing, including thumbnail paths for common images."""
import json
from pathlib import Path
import sys

def listing(folder):
    folder=Path(folder).expanduser().resolve(strict=True)
    if not folder.is_dir(): raise ValueError('Not a directory')
    entries=[]
    for item in folder.iterdir():
        if item.name.startswith('.'): continue
        try:
            directory=item.is_dir()
            image=item.suffix.lower() in {'.png','.jpg','.jpeg','.webp','.gif','.bmp'}
            entries.append({'name':item.name,'path':str(item),'type':'dir' if directory else 'file',
                            'thumb':str(item) if image else ''})
        except OSError: continue
    entries.sort(key=lambda x:(x['type']!='dir',x['name'].casefold()))
    return {'dir':str(folder),'parent':str(folder.parent),'entries':entries}

if __name__=='__main__':
    try: print(json.dumps(listing(sys.argv[1] if len(sys.argv)>1 else Path.home())))
    except (OSError,ValueError) as exc:
        print(json.dumps({'error':str(exc),'entries':[]})); sys.exit(1)
