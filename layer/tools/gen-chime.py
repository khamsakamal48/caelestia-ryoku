#!/usr/bin/env python3
"""Write layer/qml/kamal/breaks/chime.wav: a soft singing-bowl chime for the
end of a break. Stdlib only; re-run after changing the partials.

  python3 -I layer/tools/gen-chime.py
"""
import math
import struct
import wave
from pathlib import Path

RATE = 22050
SECONDS = 4.5
PEAK = 0.32  # well below full scale: a calm bell, not an alarm
# (frequency ratio, level, decay time constant in s): a bowl's inharmonic partials.
BASE = 523.25
PARTIALS = [(1.0, 1.0, 1.6), (2.76, 0.42, 0.9), (5.40, 0.16, 0.5), (8.93, 0.06, 0.3)]
BEAT = 1.6  # Hz: the slow shimmer of a struck bowl

out = Path(__file__).resolve().parent.parent / "qml" / "kamal" / "breaks" / "chime.wav"
n = int(RATE * SECONDS)
samples = []
for i in range(n):
    t = i / RATE
    attack = min(1.0, t / 0.012)  # no click at the strike
    v = 0.0
    for ratio, level, tau in PARTIALS:
        f = BASE * ratio
        v += level * math.exp(-t / tau) * (math.sin(2 * math.pi * f * t) + 0.5 * math.sin(2 * math.pi * (f + BEAT) * t))
    fade = min(1.0, (SECONDS - t) / 0.3)  # end on silence
    samples.append(v * attack * fade)

scale = PEAK / max(abs(s) for s in samples)
with wave.open(str(out), "wb") as w:
    w.setnchannels(1)
    w.setsampwidth(2)
    w.setframerate(RATE)
    w.writeframes(b"".join(struct.pack("<h", int(s * scale * 32767)) for s in samples))
print(out)
