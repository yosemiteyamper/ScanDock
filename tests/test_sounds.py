"""Check the offline iPhone audio assets without playing on the test machine."""
import array
from pathlib import Path
import unittest
import wave
from scripts.generate_sounds import render


class SoundTests(unittest.TestCase):
    def test_scanner_cues(self):
        assets = Path(__file__).resolve().parents[1] / "assets"
        self.assertFalse((assets / "scan.wav").exists())
        for name, duration in (("scan-success", .190), ("scan-failure", .280)):
            with self.subTest(name=name), wave.open(str(assets / (name + ".wav"))) as cue:
                self.assertEqual((assets / (name + ".wav")).read_bytes(), render(name))
                self.assertEqual(cue.getparams()[:3], (1, 2, 44100))
                self.assertEqual(cue.getcomptype(), "NONE")
                self.assertAlmostEqual(cue.getnframes() / 44100, duration, delta=.01)
                samples = array.array("h", cue.readframes(cue.getnframes()))
                self.assertEqual(len(samples), cue.getnframes())
                self.assertEqual((samples[0], samples[-1]), (0, 0))
                self.assertEqual(max(map(abs, samples)), 11520)
                self.assertGreater(max(map(abs, samples[:882])), 32)
