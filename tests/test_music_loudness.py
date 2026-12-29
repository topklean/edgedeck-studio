import tempfile
import unittest
from pathlib import Path
from unittest import mock

from backend import music_loudness as ml


class MusicLoudnessTests(unittest.TestCase):
    def test_parse_replaygain_and_r128_tags(self):
        tags = {
            "REPLAYGAIN_TRACK_GAIN": "-6.42 dB",
            "REPLAYGAIN_TRACK_PEAK": "0.9854",
            "REPLAYGAIN_ALBUM_GAIN": "-5.10 dB",
            "REPLAYGAIN_ALBUM_PEAK": "1.0000",
        }
        rg = ml.extract_replaygain_from_tags(tags)
        self.assertEqual(rg["rgTrackGain"], -6.42)
        self.assertEqual(rg["rgTrackPeak"], 0.9854)
        self.assertEqual(rg["rgAlbumGain"], -5.1)
        self.assertEqual(rg["rgAlbumPeak"], 1.0)

        # Opus R128 Q7.8 integer (-256 = -1.0 dB at -23 LUFS -> +4.0 dB at -18 LUFS)
        rg_opus = ml.extract_replaygain_from_tags({"R128_TRACK_GAIN": "-256"})
        self.assertEqual(rg_opus["rgTrackGain"], 4.0)

    def test_parse_ebur128_summary(self):
        sample_stderr = """
[Parsed_ebur128_0 @ 0x55] Summary:

  Integrated loudness:
    I:         -10.4 LUFS
    Threshold: -20.8 LUFS

  Loudness range:
    LRA:         6.2 LU

  True peak:
    Peak:       -0.3 dBFS
"""
        lufs, peak = ml.parse_ebur128_summary(sample_stderr)
        self.assertEqual(lufs, -10.4)
        self.assertEqual(peak, -0.3)

    def test_sqlite_cache_hit_and_read_only(self):
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            db_path = tmp_path / "index.db"
            audio = tmp_path / "song.flac"
            audio.write_bytes(b"fake-audio-content")

            with mock.patch.object(ml, "_probe_tags_ffprobe", return_value={}), \
                 mock.patch.object(ml, "_measure_ebur128_ffmpeg", return_value=(-12.5, -0.8)) as m_ebur:
                res1 = ml.analyze_track_loudness(str(audio), db_path=db_path, measure_if_missing=True)
                self.assertTrue(res1["ok"])
                self.assertFalse(res1["cached"])
                self.assertEqual(res1["lufsIntegrated"], -12.5)
                self.assertEqual(res1["lufsTruePeak"], -0.8)
                self.assertEqual(m_ebur.call_count, 1)

                # Second call must hit SQLite cache without invoking ffmpeg again
                res2 = ml.analyze_track_loudness(str(audio), db_path=db_path, measure_if_missing=True)
                self.assertTrue(res2["ok"])
                self.assertTrue(res2["cached"])
                self.assertEqual(res2["lufsIntegrated"], -12.5)
                self.assertEqual(m_ebur.call_count, 1)


if __name__ == "__main__":
    unittest.main()
