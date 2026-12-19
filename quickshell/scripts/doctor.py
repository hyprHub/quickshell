#!/usr/bin/env python3
"""Read-only dependency and optional dotfile-integration audit."""
import json
import os
from pathlib import Path
import re
import shutil
import sys

BASE=Path(__file__).resolve().parent.parent
REQUIRED={'quickshell':('quickshell','qs'),'Hyprland':('hyprctl',),'PipeWire':('wpctl',),
          'NetworkManager':('nmcli',),'Python':('python3',)}
OPTIONAL={'Privacy audio/camera':('pw-dump',),'Location status':('busctl',),'Sound effects':('pw-play','paplay'),'Brightness':('brightnessctl',),'Bluetooth':('bluetoothctl',),
          'Audio routing':('pactl',),'Lock':('hyprlock',),'Idle':('hypridle',),
          'Visualizer':('cava',),'Wallpaper':('swww',),'Clipboard':('wl-paste',),
          'Notifications test':('notify-send',),'Terminal':('kitty',),
          'Recording':('wf-recorder',),'Thumbnails':('ffmpeg',),'PDF preview':('pdfinfo',),
          'CUPS printing':('lpstat',),'Image printing':('img2pdf',),'Office conversion':('libreoffice',),
          'Passive connections':('ss',),'Git activity':('git',)}

def audit():
    missing=[name for name,choices in REQUIRED.items() if not any(shutil.which(c) for c in choices)]
    optional=[name for name,choices in OPTIONAL.items() if not any(shutil.which(c) for c in choices)]
    integrations=set()
    for file in BASE.rglob('*.qml'):
        text=file.read_text()
        integrations.update(re.findall(r'/\.config/hypr/scripts/([a-zA-Z0-9_.-]+)',text))
    home=Path.home()
    absent=[name for name in sorted(integrations) if not os.access(home/'.config/hypr/scripts'/name,os.X_OK)]
    # Device-specific CAPT helpers are optional extensions, not a standard CUPS dependency.
    legacy_status=home/'.config/hypr/scripts/print-status.sh'
    if os.access(legacy_status,os.X_OK) and not os.access(home/'.config/hypr/scripts/print-capt-status.py',os.X_OK):
        absent.append('CAPT extension: print-capt-status.py (only needed by a legacy CAPT setup)')
    return {'ok':not missing,'version':(BASE/'VERSION').read_text().strip(),
            'missing_required':missing,'missing_optional':optional,
            'missing_dotfile_integrations':absent,
            'wayland_session':bool(os.environ.get('WAYLAND_DISPLAY')),
            'note':'Core integrations are bundled. External binaries and optional device-specific CAPT extensions remain separately installed.'}

if __name__=='__main__':
    result=audit()
    if '--json' in sys.argv: print(json.dumps(result,ensure_ascii=False,indent=2))
    else:
        print('HyprHub Shell '+result['version'])
        print('Required: '+(', '.join(result['missing_required']) or 'OK'))
        print('Optional tools missing: '+(', '.join(result['missing_optional']) or 'none'))
        print('Optional integrations missing: '+(', '.join(result['missing_dotfile_integrations']) or 'none'))
        print('Wayland session: '+str(result['wayland_session']))
    sys.exit(0 if result['ok'] else 1)
