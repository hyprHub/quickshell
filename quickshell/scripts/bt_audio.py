#!/usr/bin/env python3
"""Route playback to a connected BlueZ audio sink. No elevated privileges.

Matches *the selected MAC address* (never sends playback to an unrelated
Bluetooth device) and transfers existing streams as well as new playback.
"""
import argparse
import json
import re
import shutil
import subprocess
import sys
import time


def run(*args, timeout=5):
    return subprocess.run(args, check=True, text=True, capture_output=True, timeout=timeout).stdout


def pactl_list(name):
    try:
        value = json.loads(run('pactl', '-f', 'json', 'list', name))
        return value if isinstance(value, list) else []
    except (ValueError, subprocess.SubprocessError, OSError):
        return []


def mac_key(mac):
    if not re.fullmatch(r'(?:[0-9a-fA-F]{2}:){5}[0-9a-fA-F]{2}', mac):
        raise ValueError('Invalid Bluetooth MAC address')
    return mac.replace(':', '_').lower()


def find_sink(mac):
    key = mac_key(mac)
    found = []
    for sink in pactl_list('sinks'):
        name = str(sink.get('name', ''))
        props = sink.get('properties') or {}
        device = str(props.get('api.bluez5.address', '')).replace(':', '_').lower()
        normalized = name.lower()
        if not normalized.startswith('bluez_') and not normalized.startswith('bluez_output.'):
            continue
        if key not in normalized and key != device:
            continue
        if sink.get('state') == 'SUSPENDED':
            pass  # Suspended sinks are normal until playback begins.
        score = 20 if 'a2dp' in normalized else 0
        score += 1 if sink.get('state') == 'RUNNING' else 0
        found.append((score, sink))
    return max(found, key=lambda p: p[0])[1] if found else None


def enable_a2dp(mac):
    """Select hi-fi playback profile only when a card explicitly exposes it."""
    key = mac_key(mac)
    for card in pactl_list('cards'):
        name = str(card.get('name', ''))
        props = card.get('properties') or {}
        device = str(props.get('api.bluez5.address', '')).replace(':', '_').lower()
        if key not in name.lower() and key != device:
            continue
        profiles = card.get('profiles') or []
        if isinstance(profiles, dict):
            profiles = [dict(v, name=k) for k, v in profiles.items()]
        active = card.get('active_profile') or ''
        if isinstance(active, dict):
            active = active.get('name', '')
        if 'a2dp' in str(active).lower():
            return
        available = [p for p in profiles if 'a2dp' in str(p.get('name', '')).lower()
                     and p.get('available', 'yes') not in ('no', False)]
        if available:
            def _prio(p):
                raw = p.get('priority', 0)
                try:
                    return int(raw) if raw is not None else 0
                except (TypeError, ValueError):
                    return 0
            available.sort(key=lambda p: (_prio(p), 'sbc' not in str(p.get('name') or '')),
                           reverse=True)
            try:
                run('pactl', 'set-card-profile', name, available[0]['name'])
            except (subprocess.SubprocessError, OSError):
                pass


def route(mac, retries=12):
    if not shutil.which('pactl'):
        raise RuntimeError('pactl missing (install pipewire-pulse and libpulse)')
    mac_key(mac)
    # BlueZ reports Connected before PipeWire has published the audio node.
    sink = None
    for i in range(retries):
        sink = find_sink(mac)
        if sink:
            break
        if i == 1:
            enable_a2dp(mac)
        if i < retries - 1:
            time.sleep(0.6)
    if not sink:
        raise RuntimeError('Device is connected, but no BlueZ audio sink exists. Check wireplumber and A2DP profile.')
    name = str(sink['name'])
    run('pactl', 'set-default-sink', name)
    moved = 0
    failures = 0
    for stream in pactl_list('sink-inputs'):
        idx = stream.get('index')
        if idx is None:
            continue
        try:
            run('pactl', 'move-sink-input', str(idx), name)
            moved += 1
        except (OSError, subprocess.SubprocessError):
            failures += 1
    print(json.dumps({'ok': True, 'sink': name, 'label': sink.get('description') or name, 'moved': moved, 'failed': failures}))


def main(argv=None):
    parser = argparse.ArgumentParser()
    parser.add_argument('mac')
    args = parser.parse_args(argv)
    try:
        route(args.mac)
        return 0
    except (ValueError, RuntimeError, subprocess.SubprocessError, OSError) as e:
        print(json.dumps({'ok': False, 'error': str(e)}))
        return 1


if __name__ == '__main__':
    sys.exit(main())
