"""A read-only settings snapshot must not decode wallpapers for fixed palettes."""
import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
sys.path[:0] = [str(ROOT / "linux"), str(ROOT / "linux/tools")]
from appearance import editor
from appearance.generate import decode_image

class SettingsReadTests(unittest.TestCase):
    def test_fixed_snapshot_matches_full_validation(self):
        with tempfile.TemporaryDirectory() as directory:
            home = Path(directory)
            state = editor.deploy.state_path(home)
            state.mkdir(mode=0o700)
            (state / "state.json").write_text(json.dumps({
                "profile": "vm", "theme": "f40", "palette": "fixed"
            }))
            decode_image.cache_clear()
            config, _, source, sha, _, appearance = editor.prepare(ROOT, home)
            expected = editor.response(ROOT, config, source, sha, appearance)
            with patch("appearance.generate.decode_image", side_effect=AssertionError("read decoded image")):
                self.assertEqual(editor.read_snapshot(ROOT, home), expected)

if __name__ == "__main__":
    unittest.main()
