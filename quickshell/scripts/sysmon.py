#!/usr/bin/env python3
"""Low-overhead Linux metrics, JSON lines each second; unavailable GPU = null."""
import json
import time
from pathlib import Path

def cpu_ticks(proc=Path('/proc')):
    values = [int(x) for x in (proc/'stat').read_text().splitlines()[0].split()[1:9]]
    return sum(values), values[3] + values[4]

def memory(proc=Path('/proc')):
    fields = {}
    for line in (proc/'meminfo').read_text().splitlines():
        key, val = line.split(':', 1)
        fields[key] = int(val.split()[0])
    total = fields['MemTotal']
    available = fields.get('MemAvailable', fields.get('MemFree', 0))
    return (100 * (total-available)/total if total else None), f'{(total-available)/1048576:.1f} / {total/1048576:.1f} GiB'

def temperature(base=Path('/sys/class/thermal')):
    values=[]
    for zone in base.glob('thermal_zone*'):
        try:
            kind=(zone/'type').read_text().strip().lower()
            value=int((zone/'temp').read_text())/1000
            if 0 < value < 150:
                values.append((0 if any(k in kind for k in ('pkg','cpu','x86')) else 1, value))
        except (OSError, ValueError):
            continue
    return sorted(values)[0][1] if values else None

_LAST_RC6 = None

def intel_rc6_ms(drm=Path('/sys/class/drm')):
    """Find Intel i915 RC6 sleep-residency counter in ms (non-root, real busy %)."""
    if not drm.exists():
        return None
    for card in sorted(p for p in drm.glob('card*') if p.name[4:].isdigit()):
        for rel in ('gt/gt0/rc6_residency_ms', 'power/rc6_residency_ms'):
            cand = card / rel
            try:
                if cand.exists():
                    return int(cand.read_text().strip())
            except (OSError, ValueError):
                continue
    return None

def intel_gpu(drm=Path('/sys/class/drm'), now_ms=None, prev_rc6=None):
    """Compute real Intel GPU active % from RC6 sleep residency delta."""
    global _LAST_RC6
    rc6 = intel_rc6_ms(drm)
    if rc6 is None:
        return None, None
    t_ms = time.monotonic() * 1000.0 if now_ms is None else now_ms
    prev = _LAST_RC6 if prev_rc6 is None else prev_rc6
    _LAST_RC6 = (rc6, t_ms)
    if prev is None:
        return None, None
    dt = t_ms - prev[1]
    dr = rc6 - prev[0]
    if dt <= 0 or dr < 0:
        return None, None
    busy = max(0.0, min(100.0, 100.0 * (1.0 - (dr / dt))))
    return busy, f'{busy:.0f}%'

def snapshot(previous=None):
    current=cpu_ticks()
    cpu=None
    if previous and current[0] > previous[0]:
        cpu=max(0, min(100, 100*(1-(current[1]-previous[1])/(current[0]-previous[0]))))
    mem, label=memory()
    temp=temperature()
    gpu, gpu_label = intel_gpu()
    return {'cpu':cpu/100 if cpu is not None else None, 'mem':mem/100 if mem is not None else None, 'temp':temp/100 if temp is not None else None,
            'gpu':gpu/100 if gpu is not None else None, 'vram':None,
            'gputemp':None, 'cpu_label':f'{cpu:.0f}%' if cpu is not None else '…',
            'mem_label':label, 'temp_label':f'{temp:.0f} °C' if temp is not None else '—',
            'gpu_label':gpu_label if gpu_label else '—'}, current

if __name__ == '__main__':
    previous=None
    try:
        while True:
            data, previous=snapshot(previous)
            print(json.dumps(data), flush=True)
            time.sleep(1)
    except (BrokenPipeError, KeyboardInterrupt):
        pass
