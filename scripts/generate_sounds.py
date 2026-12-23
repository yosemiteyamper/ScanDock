"""Generate ScanDock's original scanner tones using only the standard library."""
from io import BytesIO
from math import cos, exp, sin, tau
from pathlib import Path
import struct
import wave

RATE = 44100
# Start (ms), length (ms), frequency (Hz), amplitude, second harmonic.
CUES = {
    "scan-success": [(0, 76, 1040, 0.81, 0.10), (62, 128, 1560, 1, 0.07)],
    "scan-failure": [(0, 103, 670, 0.87, 0.24), (116, 164, 430, 1, 0.31)],
}


def render(name):
    notes = CUES[name]
    count = max(round((start + span) * RATE / 1000) for start, span, *_ in notes)
    samples = [0.0] * count
    for start, span, freq, level, color in notes:
        offset = round(start * RATE / 1000)
        length = round((start + span) * RATE / 1000) - offset
        for i in range(length):
            t = i / RATE
            # Rounded attack and release avoid clicks on the phone speaker.
            edge = min(1.0, t / .004, (length - 1 - i) / (RATE * .026))
            envelope = .5 * (1 - cos(tau * .5 * edge)) * exp(-1.6 * i / length)
            phase = tau * freq * t
            samples[offset + i] += level * envelope * (sin(phase) + color * sin(2 * phase))
    scale = 11520 / max(map(abs, samples))
    result = BytesIO()
    with wave.open(result, "wb") as stream:
        stream.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
        stream.writeframes(b"".join(struct.pack("<h", round(value * scale)) for value in samples))
    return result.getvalue()


if __name__ == "__main__":
    for name in CUES:
        path = Path(__file__).resolve().parents[1] / "assets" / (name + ".wav")
        path.write_bytes(render(name))
        print(path.name)
