#!/usr/bin/env bash
set -Eeuo pipefail
BASE="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
for f in shell.qml services/Bt.qml services/NotifKind.qml services/NotifHistory.qml services/Prefs.qml overlays/NotificationCard.qml overlays/Island.qml overlays/cards/NotifCard.qml panels/Settings.qml panels/SettingsHealth.qml panels/SettingsAction.qml panels/CursorSettings.qml panels/HubPanel.qml lang/en.json lang/uz.json scripts/bt_audio.py scripts/audio_output.py scripts/cursor_theme.py scripts/hypr_integration.py scripts/power_action.py services/Bye.qml; do
  test -s "$BASE/$f" || { echo "FAIL: $f missing"; exit 1; }
done
python3 - "$BASE" <<'PY'
import json,re,sys,pathlib
p=pathlib.Path(sys.argv[1])
e=json.loads((p/'lang/en.json').read_text())
u=json.loads((p/'lang/uz.json').read_text())
assert e.keys()==u.keys(), 'Languages missing keys'
files=[str(f.relative_to(p)) for f in sorted(p.rglob('*.qml'))]
for f in files:
    src=(p/f).read_text()
    for key in re.findall(r'I18n\.t\("([^"\\]+)"\)',src):
        assert key in e and key in u, (f,key)
    # Scan QML braces/brackets; ignore quoted strings and comments.
    stack=[]; idx=0; mode=None; escaped=False
    pairs={')':'(', ']':'[', '}':'{'}
    while idx<len(src):
        c=src[idx]; nxt=src[idx+1] if idx+1<len(src) else ''
        if mode=='line':
            if c=='\n': mode=None
        elif mode=='block':
            if c=='*' and nxt=='/': mode=None; idx+=1
        elif mode in ('"',"'",'`','regex'):
            if escaped: escaped=False
            elif c=='\\': escaped=True
            elif c==('/' if mode=='regex' else mode): mode=None
        elif c=='/' and nxt=='/': mode='line';idx+=1
        elif c=='/' and nxt=='*': mode='block';idx+=1
        elif c=='/' and src[:idx].rstrip()[-1:] in ('(', '=', ':', ',', '!', '?'):
            mode='regex'
        elif c in ('"',"'",'`'): mode=c
        elif c in '([{': stack.append((c,idx))
        elif c in ')]}':
            assert stack and stack[-1][0]==pairs[c], (f,idx,c,stack[-1] if stack else None)
            stack.pop()
        idx+=1
    assert not stack and mode not in ('"',"'",'`','block'),(f,stack,mode)
assert 'SettingsAction SettingsAction.qml' in (p/'panels/qmldir').read_text()
assert 'CursorSettings CursorSettings.qml' in (p/'panels/qmldir').read_text()
assert 'target: "hyprhubSettings"' in (p/'shell.qml').read_text()
assert 'pactl' in (p/'scripts/bt_audio.py').read_text()
# Two independent immutable-edge surfaces (top and bottom), never retarget the same layer window.
bar=(p/'bar/Bar.qml').read_text()
shell=(p/'shell.qml').read_text()
assert 'model: (Prefs.barAtTop !== root.bottom) ? Quickshell.screens : []' in bar
assert 'top: !root.bottom' in bar and 'bottom: root.bottom' in bar
assert 'Bar { bottom: false; panels: root.barPanels }' in shell
assert 'Bar { bottom: true; panels: root.barPanels }' in shell
assert 'hl.dsp.exit()' in (p/'scripts/power_action.py').read_text()
assert 'watchdog' in (p/'services/Bye.qml').read_text()

print('PASS:',len(files),'QML files token balanced,',len(e),'translated keys aligned')
PY
python3 - "$BASE" <<'PYCODE'
from pathlib import Path
import sys
base=Path(sys.argv[1])
for f in base.rglob('*.py'):
    compile(f.read_bytes(),str(f),'exec')
PYCODE
while IFS= read -r -d '' file; do bash -n "$file"; done < <(find "$BASE" -name '*.sh' -print0)
bash -n "$BASE/scripts/hyprhub-shell"
echo 'PASS: all Python compile + Bash syntax'
