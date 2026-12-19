#!/usr/bin/env python3
"""Read-only privacy activity. Never requests coordinates, capture, or permissions.
PipeWire: running capture streams; V4L2: same-user open device descriptors.
GeoClue: existing service InUse/Active/DesktopId only, without D-Bus activation.
"""
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import time


def clean(value):
    return ''.join(c for c in str(value or '') if c.isprintable())[:120]


def entry(kind, app, pid='', source=''):
    return {'kind': kind, 'app': clean(app) or 'Unknown application', 'pid': str(pid) if str(pid).isdigit() else '', 'source': source}


def _safe_dict(value):
    return value if isinstance(value, dict) else {}


def _safe_str(value):
    return value if isinstance(value, str) else ''


def pipewire(data):
    if not isinstance(data, list):
        return []
    nodes = {}
    clients = {}
    devices = {}
    links = []
    for item in data:
        if not isinstance(item, dict):
            continue
        item_type = _safe_str(item.get('type'))
        info = _safe_dict(item.get('info'))
        props = _safe_dict(info.get('props'))
        if item_type.endswith(':Node') and 'id' in item:
            nodes[str(item['id'])] = item
        elif item_type.endswith(':Client') and 'id' in item:
            clients[str(item['id'])] = props
        elif item_type.endswith(':Device') and 'id' in item:
            devices[str(item['id'])] = props
        elif item_type.endswith(':Link'):
            links.append(info)

    def source_props(node):
        props = _safe_dict(_safe_dict(_safe_dict(node).get('info')).get('props'))
        device_props = _safe_dict(devices.get(str(props.get('device.id'))))
        return dict(device_props, **props)

    rows = []
    for ident, node in nodes.items():
        info = _safe_dict(node.get('info'))
        props = _safe_dict(info.get('props'))
        media = _safe_str(props.get('media.class'))
        if info.get('state') != 'running' or media not in ('Stream/Input/Audio', 'Stream/Input/Video'):
            continue
        inputs = [
            source_props(nodes.get(str(link.get('output-node-id'))))
            for link in links
            if str(link.get('input-node-id')) == ident and link.get('state') == 'active'
        ]
        if not inputs:
            continue
        # An output monitor is desktop audio capture, not microphone use.
        if media.endswith('/Audio'):
            if props.get('stream.capture.sink') in (True, 'true') or not any(
                _safe_str(x.get('media.class')).startswith('Audio/Source')
                and not _safe_str(x.get('node.name')).endswith('.monitor')
                for x in inputs
            ):
                continue
            kind = 'mic'
        else:
            # Screen sharing is not a camera: require a camera/V4L2 source.
            if not any(
                x.get('media.role') == 'Camera'
                or x.get('api.v4l2.path')
                or x.get('device.api') in ('v4l2', 'libcamera')
                for x in inputs
            ):
                continue
            kind = 'camera'
        client = _safe_dict(clients.get(str(props.get('client.id'))))
        merged = dict(client, **props)
        rows.append(
            entry(
                kind,
                merged.get('application.name')
                or merged.get('application.process.binary')
                or merged.get('node.description')
                or merged.get('node.name'),
                merged.get('application.process.id', ''),
                'pipewire',
            )
        )
    return rows


def camera_fds(proc=Path('/proc'), uid=None, budget=1):
    uid = os.getuid() if uid is None else uid
    rows = []
    partial = False
    deadline = time.monotonic() + budget
    try:
        processes = list(proc.iterdir())
    except OSError:
        return [], 'unavailable'
    for process in processes:
        if time.monotonic() > deadline:
            partial = True
            break
        if not process.name.isdigit():
            continue
        try:
            if process.stat().st_uid != uid:
                continue
            files = (process / 'fd').iterdir()
            for fd in files:
                if time.monotonic() > deadline:
                    partial = True
                    break
                try:
                    target = os.readlink(fd)
                except FileNotFoundError:
                    continue
                except (PermissionError, OSError):
                    partial = True
                    continue
                if re.fullmatch(r'/dev/video\d+', target):
                    try:
                        comm = (process / 'comm').read_text(encoding='utf-8', errors='replace').strip()
                    except (OSError, UnicodeDecodeError):
                        comm = ''
                    rows.append(entry('camera', comm, process.name, 'v4l2-open'))
                    break
        except FileNotFoundError:
            continue  # Process exited during snapshot.
        except (PermissionError, OSError):
            partial = True
    return rows, 'partial' if partial else 'ok'


def command(argv, timeout=.6):
    result = subprocess.run(argv, capture_output=True, text=True, timeout=timeout, check=False)
    if result.returncode:
        raise RuntimeError('Probe unavailable')
    if len(result.stdout) > 8 * 1024 * 1024:
        raise ValueError('Probe output too large')
    return result.stdout


def location(run=command, find=shutil.which):
    if not find('busctl'):
        return [], 'unavailable'
    base = ['busctl', '--system', '--auto-start=no', '--timeout=500ms', '--json=short']

    def first_data(raw_text):
        raw = json.loads(raw_text)
        data = raw.get('data') if isinstance(raw, dict) else None
        if not isinstance(data, list) or not data:
            raise ValueError('Invalid DBus response')
        return data[0]

    def get(path, interface, name):
        return first_data(run(base + ['get-property', 'org.freedesktop.GeoClue2', path, interface, name]))

    try:
        names = first_data(run(base + ['call', 'org.freedesktop.DBus', '/org/freedesktop/DBus', 'org.freedesktop.DBus', 'ListNames']))
        if not isinstance(names, list) or 'org.freedesktop.GeoClue2' not in names:
            return [], 'not-running'
        active = get('/org/freedesktop/GeoClue2/Manager', 'org.freedesktop.GeoClue2.Manager', 'InUse')
        if not active:
            return [], 'ok'
        rows = []
        try:
            paths = run(['busctl', '--system', '--auto-start=no', '--timeout=500ms', '--list', 'tree', 'org.freedesktop.GeoClue2']).splitlines()
            deadline = time.monotonic() + 2
            for path in [p.strip() for p in paths if re.fullmatch(r'/org/freedesktop/GeoClue2/Client/\d+', p.strip())][:8]:
                if time.monotonic() > deadline:
                    break
                try:
                    if get(path, 'org.freedesktop.GeoClue2.Client', 'Active'):
                        rows.append(entry('location', get(path, 'org.freedesktop.GeoClue2.Client', 'DesktopId'), source='geoclue'))
                except (OSError, ValueError, KeyError, RuntimeError, subprocess.SubprocessError):
                    continue
        except (OSError, ValueError, RuntimeError, subprocess.SubprocessError):
            pass
        return (rows or [entry('location', 'GeoClue — application unavailable', source='geoclue')]), ('ok' if rows else 'partial')
    except (OSError, ValueError, KeyError, IndexError, RuntimeError, subprocess.SubprocessError):
        return [], 'unavailable'


def deduplicate(rows):
    result = []
    seen = set()
    # Prefer human-readable PipeWire attribution over a duplicated kernel FD row.
    pw_pids = {x['pid'] for x in rows if x['kind'] == 'camera' and x['source'] == 'pipewire' and x['pid']}
    for row in rows:
        if row['source'] == 'v4l2-open' and row['pid'] in pw_pids:
            continue
        key = (row['kind'], row['app'], row['pid'])
        if key not in seen:
            result.append(row)
            seen.add(key)
    return result


def collect():
    rows = []
    statuses = {}
    try:
        if not shutil.which('pw-dump'):
            raise RuntimeError('Missing pw-dump')
        rows = pipewire(json.loads(command(['pw-dump'], 1.5)))
        statuses['mic'] = 'ok'
        statuses['pipewire'] = 'ok'
    except (OSError, ValueError, KeyError, TypeError, RuntimeError, subprocess.SubprocessError):
        statuses['mic'] = 'unavailable'
        statuses['pipewire'] = 'unavailable'
    cameras, statuses['camera'] = camera_fds()
    # PipeWire may retain a camera FD while all client streams are idle.
    # Its graph, when readable, gives the actual consumer rather than the broker.
    if statuses['pipewire'] == 'ok':
        cameras = [x for x in cameras if x['app'] not in ('pipewire', 'wireplumber')]
    rows += cameras
    places, statuses['location'] = location()
    rows += places
    return {'schema': 1, 'entries': deduplicate(rows), 'status': statuses, 'sampledAt': round(time.time() * 1000)}


if __name__ == '__main__':
    print(json.dumps(collect(), ensure_ascii=False, separators=(',', ':')))
