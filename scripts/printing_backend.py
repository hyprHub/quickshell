#!/usr/bin/env python3
"""Standard CUPS helpers. No sudo, service restarts, or fabricated printer status."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import sys
import subprocess
from desktop_tools import run


def printers():
    if not shutil.which('lpstat'): return {'cups':False,'printers':[],'jobs':[],'capt':{'needed':False}}
    try: running=run(['lpstat','-r'])
    except RuntimeError: return {'cups':False,'printers':[],'jobs':[],'capt':{'needed':False}}
    if 'not running' in running: return {'cups':False,'printers':[],'jobs':[],'capt':{'needed':False}}
    values=[]
    try: listing=run(['lpstat','-p'])
    except RuntimeError as exc:
        if 'No destinations' in str(exc): return {'cups':True,'printers':[],'jobs':[],'default':'','capt':{'needed':False}}
        raise
    for line in listing.splitlines():
        m=re.match(r'printer (\S+) (.+)',line)
        if m:
            name,description=m.groups()
            values.append({'name':name,'state':'stopped' if 'disabled' in description else ('printing' if 'printing' in description else 'idle'),
                           'accepting':True,'description':description})
    accepting=run(['lpstat','-a'])
    for printer in values:
        line=next((x for x in accepting.splitlines() if x.startswith(printer['name']+' ')),'')
        printer['accepting']='not accepting' not in line
    try: default=run(['lpstat','-d']).strip().split(': ',1)[-1]
    except RuntimeError: default=''
    jobs=[]
    for line in run(['lpstat','-o']).splitlines():
        parts=line.split()
        if len(parts)>=3: jobs.append({'id':parts[0],'printer':parts[0].rsplit('-',1)[0],'user':parts[1],'size':parts[2]})
    return {'cups':True,'printers':values,'jobs':jobs,'default':default,'capt':{'needed':False}}


def caps(name):
    result={}
    for line in run(['lpoptions','-p',name,'-l']).splitlines():
        head,sep,values=line.partition(':')
        if not sep: continue
        key,_,label=head.partition('/')
        choices=values.split(); current=next((x[1:] for x in choices if x.startswith('*')),'')
        result[key]={'label':label or key,'values':[x.lstrip('*') for x in choices],'current':current}
    return {'ok':True,'options':result}


def prepare(path):
    path=Path(path).expanduser().resolve(strict=True)
    if not path.is_file(): raise ValueError('Not a file')
    digest=hashlib.sha256((str(path)+str(path.stat().st_mtime_ns)).encode()).hexdigest()[:24]
    folder=Path.home()/'.cache/hyprhub/print'/digest; folder.mkdir(parents=True,exist_ok=True)
    pdf=path; kind='pdf'
    if path.suffix.lower() in {'.png','.jpg','.jpeg','.webp','.tiff','.bmp'}:
        if not shutil.which('img2pdf'): raise ValueError('Install img2pdf for image printing, or choose a PDF')
        pdf=folder/'document.pdf';kind='image'
        if not pdf.is_file(): run(['img2pdf',str(path),'-o',str(pdf)],timeout=45)
    elif path.suffix.lower() in {'.doc','.docx','.odt','.rtf','.ppt','.pptx','.odp','.xls','.xlsx','.ods'}:
        if not shutil.which('libreoffice'): raise ValueError('Install LibreOffice to convert office documents, or choose a PDF')
        pdf=folder/(path.stem+'.pdf');kind='word'
        if not pdf.is_file():
            run(['libreoffice','-env:UserInstallation='+(folder/'lo-profile').as_uri(),'--headless','--convert-to','pdf','--outdir',str(folder),str(path)],timeout=55)
        if not pdf.is_file(): raise ValueError('Office conversion did not produce a PDF')
    elif path.suffix.lower()!='.pdf': raise ValueError('Unsupported document; choose PDF, an image or an office document')
    info=run(['pdfinfo',str(pdf)])
    pages=int(re.search(r'^Pages:\s+(\d+)',info,re.M).group(1))
    size=re.search(r'^Page size:\s+([\d.]+) x ([\d.]+)',info,re.M)
    if shutil.which('pdftoppm') and not list(folder.glob('page-*.png')):
        run(['pdftoppm','-f','1','-l',str(min(12,pages)),'-scale-to','600','-png',str(pdf),str(folder/'page')],timeout=45)
    thumbs=[str(x) for x in sorted(folder.glob('page-*.png'))]
    return {'ok':True,'pdf':str(pdf),'name':path.name,'kind':kind,'pages':pages,'thumbs':thumbs,
            'wpt':float(size[1]) if size else 0,'hpt':float(size[2]) if size else 0,'paper':''}


def send(values):
    if len(values)<5: raise ValueError('Missing print arguments')
    path,printer,copies,pages,title,*options=values
    if not 1<=int(copies)<=999: raise ValueError('Invalid copy count')
    if pages and not re.fullmatch(r'\d+(?:-\d+)?(?:,\d+(?:-\d+)?)*',pages): raise ValueError('Invalid page range')
    doc=Path(path).resolve(strict=True)
    cmd=['lp','-d',printer,'-n',str(int(copies)),'-t',title]
    if pages: cmd+=['-P',pages]
    for opt in options:
        if not re.fullmatch(r'[A-Za-z][\w-]*=[A-Za-z0-9_.-]+',opt): raise ValueError('Invalid printer option')
        cmd+=['-o',opt]
    output=run(cmd+['--',str(doc)])
    match=re.search(r'request id is (\S+)',output)
    return {'ok':True,'id':match[1] if match else ''}


def main():
    parser=argparse.ArgumentParser();parser.add_argument('action',choices=['status','caps','prepare','send','doctor']);parser.add_argument('args',nargs='*')
    args=parser.parse_args()
    legacy={'status':'print-status.sh','caps':'print-caps.sh','prepare':'print-prepare.sh','send':'print-send.sh','doctor':'print-doctor.sh'}
    original=Path.home()/'.config/hypr/scripts'/legacy[args.action]
    if original.is_file() and os.access(original,os.X_OK):
        print(run([str(original)]+(['--quiet'] if args.action=='doctor' else args.args),timeout=55).strip());return
    result=printers() if args.action in ('status','doctor') else caps(args.args[0]) if args.action=='caps' else prepare(args.args[0]) if args.action=='prepare' else send(args.args)
    print(json.dumps(result))

if __name__=='__main__':
    try:main()
    except (OSError,ValueError,RuntimeError,IndexError,AttributeError,subprocess.SubprocessError) as exc:
        print(json.dumps({'ok':False,'error':str(exc)}));sys.exit(1)
