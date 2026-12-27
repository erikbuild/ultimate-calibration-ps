# ABOUTME: Tests the Voron Test Cube plugin's bundled asset (the unmodified Voron Design
# ABOUTME: cube STL with its GPL-3.0 text and notice) and slices the GUI-made fixture.
import hashlib
import os
import struct
import unittest

import flow_gcode
import slicer

HERE = os.path.dirname(os.path.abspath(__file__))
BUNDLE = os.path.join(HERE, "..", "build.erik.ultimate-calibration")
STL = os.path.join(BUNDLE, "Voron_Design_Cube_v7.stl")
LICENSE = os.path.join(BUNDLE, "Voron_Design_Cube_v7-LICENSE.txt")
NOTICE = os.path.join(BUNDLE, "Voron_Design_Cube_v7-NOTICE.txt")
FIXTURE = os.path.join(HERE, "fixtures", "voron_cube", "voron_cube.3mf")

# VoronDesign/Voron-2, branch Voron2.4, STLs/Test_Prints/, at this commit.
SOURCE_COMMIT = "3b4c0e4a4e88086b04474fec28a54ab82917fc8a"
STL_SHA256 = "e30c299b773bd1e1134c40edda44683ed7d35c6d12c7e9470891d94d354729ab"
GPL3_SHA256 = "3972dc9744f6499f0f9b2dbf76696f2ae7ad8af9b23dde66d6af86c9dfb36986"


def sha256(path):
    with open(path, "rb") as f:
        return hashlib.sha256(f.read()).hexdigest()


def stl_box(path):
    """Triangle count and (min, max) corners of a binary STL."""
    with open(path, "rb") as f:
        data = f.read()
    count = struct.unpack_from("<I", data, 80)[0]
    lo, hi = [float("inf")] * 3, [float("-inf")] * 3
    for i in range(count):
        for v in range(3):
            p = struct.unpack_from("<3f", data, 84 + 50 * i + 12 + 12 * v)
            for a in range(3):
                lo[a], hi[a] = min(lo[a], p[a]), max(hi[a], p[a])
    return count, lo, hi


class VoronCubeAssetTest(unittest.TestCase):
    def test_stl_is_the_unmodified_upstream_file(self):
        self.assertEqual(sha256(STL), STL_SHA256)

    def test_stl_is_a_30_mm_cube(self):
        count, lo, hi = stl_box(STL)
        self.assertEqual(count, 3414)
        for a in range(3):
            self.assertAlmostEqual(hi[a] - lo[a], 30.0, places=3)

    def test_license_is_the_gpl3_text(self):
        self.assertEqual(sha256(LICENSE), GPL3_SHA256)

    def test_notice_credits_voron_design_and_points_at_the_source(self):
        with open(NOTICE) as f:
            notice = f.read()
        self.assertIn("Voron Design", notice)
        self.assertIn("https://github.com/VoronDesign/Voron-2/blob/%s/STLs/Test_Prints/"
                      "Voron_Design_Cube_v7.stl" % SOURCE_COMMIT, notice)
        self.assertIn("Voron_Design_Cube_v7-LICENSE.txt", notice)
        self.assertIn(STL_SHA256, notice)


class VoronCubeE2ETest(unittest.TestCase):
    def test_fixture_prints_a_30_mm_cube(self):
        self.assertTrue(os.path.exists(FIXTURE), "fixture missing; produce it per tests/e2e/voron_cube.md")
        g = slicer.export_gcode(FIXTURE)
        stats = flow_gcode.layer_stats(g)
        self.assertAlmostEqual(stats[-1].z, 30.0, delta=0.3)       # within one layer
        # Walls above the first layer (skirt and brim stay on layer 1).
        walls = [s for s in flow_gcode.segments(g) if s.z > stats[0].z + 1e-6]
        xs = [x for s in walls for x in (s.x0, s.x1)]
        ys = [y for s in walls for y in (s.y0, s.y1)]
        self.assertAlmostEqual(max(xs) - min(xs), 30.0, delta=1.0)  # bead centerlines sit inside
        self.assertAlmostEqual(max(ys) - min(ys), 30.0, delta=1.0)


if __name__ == "__main__":
    unittest.main()
