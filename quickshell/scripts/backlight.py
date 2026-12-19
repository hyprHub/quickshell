#!/usr/bin/env python3
"""brightnessctl machine output -> name,current,max,percent (no shell)."""
import argparse
import csv
import io
import subprocess
import sys

def normalize(text):
    for row in csv.reader(io.StringIO(text)):
        # brightnessctl -m: device,class,current,percent,max
        if len(row) != 5 or row[1] != 'backlight':
            continue
        current, maximum = int(row[2]), int(row[4])
        if maximum <= 0 or not 0 <= current <= maximum:
            continue
        return f'{row[0]},{current},{maximum},{100 * current / maximum:.2f}%'
    raise ValueError('No usable backlight device')

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('action', choices=['status', 'set'])
    parser.add_argument('percent', nargs='?', type=int)
    args = parser.parse_args()
    cmd = ['brightnessctl', '--class=backlight', '--machine-readable']
    if args.action == 'set':
        if args.percent is None or not 1 <= args.percent <= 100:
            parser.error('percent must be 1..100')
        cmd += ['set', str(args.percent) + '%']
    result = subprocess.run(cmd, text=True, capture_output=True, timeout=4, check=True)
    print(normalize(result.stdout))

if __name__ == '__main__':
    try:
        main()
    except (OSError, ValueError, subprocess.SubprocessError) as exc:
        print(str(exc), file=sys.stderr)
        sys.exit(1)
