#!/usr/bin/env python3
"""Generate original, short PCM interface tones. No external audio downloads."""
import math
from pathlib import Path
import struct
import wave
ROOT=Path(__file__).resolve().parent.parent/'assets/sounds'
TONES={'tap':([880],.055),'tick':([1200],.03),'toggle':([620,930],.12),'open':([440,660],.16),'close':([660,440],.16),'connect':([523,659,784],.36),'disconnect':([660,523,392],.36),'notify':([784,1046],.32),'Sine':([659,880],.36),'Botanica':([523,784,1046],.48),'Progress':([440,554,659],.42),'critical':([660,440,660],.65),'chime':([784,988,1175],.95),'bell':([880,1320],1.1),'gong':([196,294],1.35),'arp':([523,659,784,1046],.85),'wood':([440,660],.36),'dawn':([392,494,587],1.2)}
def build():
    ROOT.mkdir(parents=True,exist_ok=True)
    for name,(notes,duration) in TONES.items():
        rate=24000; samples=[]
        for i in range(round(rate*duration)):
            t=i/rate; segment=duration/len(notes); n=min(int(t/segment),len(notes)-1); local=t-n*segment
            envelope=min(1,local/.008)*math.exp(-5*local/segment)*min(1,(duration-t)/.02)
            value=math.sin(2*math.pi*notes[n]*local)*envelope*.45
            samples.append(struct.pack('<h',round(32767*value)))
        with wave.open(str(ROOT/(name+'.wav')),'wb') as out:
            out.setparams((1,2,rate,0,'NONE','not compressed'));out.writeframes(b''.join(samples))
    (ROOT/'LICENSE.txt').write_text('Original HyprHub synthetic interface sounds. Released under the project GPL-3.0 license. Regenerate with scripts/build_sounds.py.\n')
if __name__=='__main__':build()
