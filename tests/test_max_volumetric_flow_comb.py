# ABOUTME: Tests the Max Volumetric Flow comb outline SVG: page size, a closed path inside
# ABOUTME: the 180 x 100 mm box, and Orca's 1,139.9 mm loop length.
import math
import os
import re
import unittest
import xml.etree.ElementTree as ET

HERE = os.path.dirname(os.path.abspath(__file__))
SVG = os.path.join(HERE, "..", "build.erik.ultimate-calibration", "max_volumetric_flow_comb.svg")
NS = "{http://www.w3.org/2000/svg}"


def walk_path(d):
    """Walks an absolute M/H/V/A/Z path; returns (endpoints, length)."""
    tokens = re.findall(r"[MHVAZ]|-?\d*\.?\d+", d)
    points, length, i = [], 0.0, 0
    x = y = 0.0
    while i < len(tokens):
        cmd = tokens[i]
        i += 1
        if cmd == "M":
            x, y = float(tokens[i]), float(tokens[i + 1])
            i += 2
        elif cmd == "H":
            nx = float(tokens[i])
            i += 1
            length += abs(nx - x)
            x = nx
        elif cmd == "V":
            ny = float(tokens[i])
            i += 1
            length += abs(ny - y)
            y = ny
        elif cmd == "A":
            r = float(tokens[i])
            nx, ny = float(tokens[i + 5]), float(tokens[i + 6])
            i += 7
            chord = math.hypot(nx - x, ny - y)
            length += r * 2 * math.asin(min(1.0, chord / (2 * r)))
            x, y = nx, ny
        elif cmd == "Z":
            continue
        points.append((x, y))
    return points, length


class CombSvgTest(unittest.TestCase):
    def test_comb_outline_matches_orca_dimensions(self):
        root = ET.parse(SVG).getroot()
        self.assertEqual((root.get("width"), root.get("height"), root.get("viewBox")),
                         ("180mm", "100mm", "0 0 180 100"))
        points, length = walk_path(root.find(NS + "path").get("d"))
        self.assertAlmostEqual(length, 920 + 5 * math.pi * 10 + 2 * math.pi * 20 / 2, places=1)   # 1139.9
        self.assertTrue(all(0 <= x <= 180 and 0 <= y <= 100 for x, y in points))
        self.assertEqual(points[0], points[-1])                                                # closed


if __name__ == "__main__":
    unittest.main()
