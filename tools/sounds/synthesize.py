"""Synthesizes Colorino's original sound effects from plain sine waves.

Run from the repository root:  python3 tools/sounds/synthesize.py ios/Colorino/Resources/Sounds
Rules: docs/BRAND.md section 9 (short, soft, loudness-matched, never at launch).
"""
import math
import struct
import sys
import wave
from pathlib import Path

SR = 44100


def write(path: Path, samples, peak: float) -> None:
    m = max(abs(s) for s in samples) or 1
    data = b"".join(struct.pack("<h", int(max(-1, min(1, s / m * peak)) * 32767)) for s in samples)
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data)


def attack(i: int, seconds: float = 0.004) -> float:
    return min(1, i / (seconds * SR))


def main(out: Path) -> None:
    out.mkdir(parents=True, exist_ok=True)

    # Soft "blop" for a fill: pitch falls 620 -> 330 Hz over 140 ms.
    n, ph, s = int(0.14 * SR), 0.0, []
    for i in range(n):
        t = i / SR
        f = 330 + 290 * math.exp(-t * 28)
        ph += 2 * math.pi * f / SR
        s.append(math.sin(ph) * math.exp(-t * 22) * attack(i))
    write(out / "fill.wav", s, 0.32)

    # Light tick for choosing a tool or a color: 35 ms, two soft partials.
    n, s = int(0.035 * SR), []
    for i in range(n):
        t = i / SR
        s.append((math.sin(2 * math.pi * 1450 * t) + 0.4 * math.sin(2 * math.pi * 2900 * t)) * math.exp(-t * 140) * attack(i, 0.001))
    write(out / "tick.wav", s, 0.18)

    # Small chime: C6 then E6, 380 ms.
    n, s = int(0.38 * SR), []
    for i in range(n):
        t = i / SR
        a = math.sin(2 * math.pi * 1046.5 * t) * math.exp(-t * 9)
        b = math.sin(2 * math.pi * 1318.5 * (t - 0.07)) * math.exp(-(t - 0.07) * 9) if t > 0.07 else 0
        s.append((a + b) * attack(i, 0.003))
    write(out / "chime.wav", s, 0.22)

    # Soft swoosh for undo and redo: a short sine glide 420 -> 520 Hz.
    n, ph, s = int(0.09 * SR), 0.0, []
    for i in range(n):
        t = i / SR
        f = 420 + 100 * (t / 0.09)
        ph += 2 * math.pi * f / SR
        s.append(math.sin(ph) * math.sin(math.pi * t / 0.09))
    write(out / "swoosh.wav", s, 0.2)


if __name__ == "__main__":
    main(Path(sys.argv[1] if len(sys.argv) > 1 else "ios/Colorino/Resources/Sounds"))
