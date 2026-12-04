import importlib.util
import unittest
from pathlib import Path
from unittest.mock import patch
from urllib.error import URLError


SCRIPT = Path(__file__).resolve().parents[1] / "scripts" / "check-driver-pins.py"
spec = importlib.util.spec_from_file_location("check_driver_pins", SCRIPT)
checker = importlib.util.module_from_spec(spec)
spec.loader.exec_module(checker)

PACKAGE = "nvidia-l4t-cuda"
OLD = "36.5.0-20260115194252"
NEW = "36.5.2-20260716114719"


def index(version):
    return f"Package: {PACKAGE}\nVersion: {version}\n\n"


class JetsonPackageIndexesTest(unittest.TestCase):
    def test_uses_newest_version_from_successful_indexes(self):
        with patch.object(checker, "fetch", side_effect=[index(NEW), index(OLD)]):
            self.assertEqual(checker.newest_l4t_version(PACKAGE, "r36.5"), NEW)

    def test_failed_index_stops_resolution_even_if_other_index_has_a_match(self):
        for source, responses in (
            ("t234", [URLError("timed out"), index(OLD)]),
            ("common", [index(OLD), URLError("timed out")]),
        ):
            with self.subTest(source=source), patch.object(
                checker, "fetch", side_effect=responses
            ):
                with self.assertRaisesRegex(SystemExit, f"/{source}/.*timed out"):
                    checker.newest_l4t_version(PACKAGE, "r36.5")
