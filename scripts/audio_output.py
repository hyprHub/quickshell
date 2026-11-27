#!/usr/bin/env python3
"""Select a specific PulseAudio-compatible output sink and move live streams."""
import json
import re
import shutil
import subprocess
import sys


def run(*args):
    return subprocess.run(args, capture_output=True, text=True, check=True, timeout=5).stdout


def switch_sink(name):
    if not name or '\n' in name or '\r' in name or len(name) > 250:
        raise ValueError('Invalid sink name')
    if not shutil.which('pactl'):
        raise RuntimeError('pactl is not installed')
    sinks = json.loads(run('pactl', '-f', 'json', 'list', 'sinks'))
    # Exact selection only. No shell interpolation and no substring routing.
    names = {x['name'] for x in sinks if x.get('name')}
    if name not in names:
        raise RuntimeError('Selected output sink is no longer available')
    run('pactl', 'set-default-sink', name)
    streams = json.loads(run('pactl', '-f', 'json', 'list', 'sink-inputs'))
    count = 0
    for x in streams:
        idx = x.get('index')
        if idx is None:
            continue
        try:
            run('pactl', 'move-sink-input', str(idx), name)
            count += 1
        except subprocess.SubprocessError:
            continue
    print(json.dumps({'ok': True, 'moved': count}))


if __name__ == '__main__':
    try:
        switch_sink(sys.argv[1] if len(sys.argv) == 2 else '')
    except (OSError, ValueError, RuntimeError, subprocess.SubprocessError) as error:
        print(json.dumps({'ok': False, 'error': str(error)}))
        sys.exit(1)
