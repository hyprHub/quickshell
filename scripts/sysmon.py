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

def intel_gpu():
    """Read Intel GPU usage from i915 sysfs (Iris Xe / Alder Lake)"""
    # Try multiple paths for Intel GPU
    for card in ['card1', 'card0']:
        gt_path = Path(f'/sys/class/drm/{card}/gt')
        if not gt_path.exists():
            continue
        try:
            # Read ACT freq vs MAX freq as a proxy for GPU load
            act_freq = int((gt_path / 'gt_act_freq_mhz').read_text().strip())
            max_freq = int((gt_path / 'gt_max_freq_mhz').read_text().strip())
            if max_freq > 0:
                gpu = min(100, (act_freq / max_freq) * 100)
                return gpu, f'{gpu:.0f}%'
        except (OSError, ValueError, FileNotFoundError):
            continue
    return None, None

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
