# ABOUTME: Tests the slicer helper the end-to-end tests share: a slicer app that is not
# ABOUTME: installed must end the run in an error, never let it pass unnoticed.
import os
import unittest

import slicer

HERE = os.path.dirname(os.path.abspath(__file__))
FIXTURE = os.path.join(HERE, "fixtures", "voron_cube", "voron_cube.3mf")


class SlicerTest(unittest.TestCase):
    def test_a_missing_app_is_an_error_that_names_its_path(self):
        missing = "/nonexistent/PrusaSlicer"
        with self.assertRaises(FileNotFoundError) as caught:
            slicer.export_gcode(FIXTURE, app=missing)
        self.assertIn(missing, str(caught.exception))


if __name__ == "__main__":
    unittest.main()
