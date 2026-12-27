# ABOUTME: Tests the temperature tower's block profile SVG against the measurements in
# ABOUTME: tests/temperature_tower_block.md: size, closed subpaths, holes inside, label band clear.
import math
import os
import re
import unittest
import xml.etree.ElementTree as ET

HERE = os.path.dirname(os.path.abspath(__file__))
SVG = os.path.join(HERE, "..", "build.erik.ultimate-calibration", "temperature_tower_block.svg")
WEDGE = os.path.join(HERE, "..", "build.erik.ultimate-calibration", "temperature_tower_wedge.svg")
NS = "{http://www.w3.org/2000/svg}"

# From tests/temperature_tower_block.md (x from the left edge, z from the bottom).
BLOCK_W_TOP, BLOCK_W_BOTTOM, BLOCK_H = 44.5, 30.76, 10.0
LABEL_BAND = (9.75, 35.00, 0.0, 4.60)          # x0, x1, z0, z1


def subpaths(d):
    """Splits an absolute M/L/A/Z path into point lists (x, z), z = height - svg y.
    Arcs contribute their endpoints and 16 sampled points along the arc."""
    tokens = re.findall(r"[MLAZ]|-?\d*\.?\d+", d)
    paths, cur, i = [], None, 0
    x = y = 0.0
    while i < len(tokens):
        cmd = tokens[i]
        i += 1
        if cmd == "M":
            x, y = float(tokens[i]), float(tokens[i + 1])
            i += 2
            cur = {"points": [(x, y)], "closed": False}
            paths.append(cur)
        elif cmd == "L":
            x, y = float(tokens[i]), float(tokens[i + 1])
            i += 2
            cur["points"].append((x, y))
        elif cmd == "A":
            r = float(tokens[i])
            large, sweep = int(tokens[i + 3]), int(tokens[i + 4])
            nx, ny = float(tokens[i + 5]), float(tokens[i + 6])
            i += 7
            cur["points"] += arc_points(x, y, nx, ny, r, large, sweep)
            x, y = nx, ny
        elif cmd == "Z":
            cur["closed"] = True
    for p in paths:
        p["points"] = [(px, BLOCK_H - py) for px, py in p["points"]]
    return paths


def arc_points(x0, y0, x1, y1, r, large, sweep, n=16):
    mx, my = (x0 + x1) / 2, (y0 + y1) / 2
    dx, dy = (x1 - x0) / 2, (y1 - y0) / 2
    d = math.hypot(dx, dy)
    h = math.sqrt(max(r * r - d * d, 0.0))
    sign = 1 if large != sweep else -1
    cx, cy = mx - sign * h * dy / d, my + sign * h * dx / d
    a0, a1 = math.atan2(y0 - cy, x0 - cx), math.atan2(y1 - cy, x1 - cx)
    da = a1 - a0
    if sweep and da < 0:
        da += 2 * math.pi
    if not sweep and da > 0:
        da -= 2 * math.pi
    return [(cx + r * math.cos(a0 + da * k / n), cy + r * math.sin(a0 + da * k / n)) for k in range(1, n + 1)]


def inside(pt, poly):
    x, z = pt
    hit = False
    for (x0, z0), (x1, z1) in zip(poly, poly[1:] + poly[:1]):
        if (z0 > z) != (z1 > z) and x < x0 + (z - z0) * (x1 - x0) / (z1 - z0):
            hit = not hit
    return hit


class BlockProfileTest(unittest.TestCase):
    def setUp(self):
        root = ET.parse(SVG).getroot()
        self.root = root
        self.paths = [p for el in root.iter(NS + "path") for p in subpaths(el.get("d"))]
        self.outer = max(self.paths, key=lambda p: len(p["points"]))
        self.holes = [p for p in self.paths if p is not self.outer]

    def test_page_is_the_block_in_mm(self):
        self.assertEqual(self.root.get("width"), "44.5mm")
        self.assertEqual(self.root.get("height"), "10mm")

    def test_outline_size(self):
        xs = [x for x, _ in self.outer["points"]]
        zs = [z for _, z in self.outer["points"]]
        self.assertAlmostEqual(max(xs) - min(xs), BLOCK_W_TOP, delta=0.2)
        self.assertAlmostEqual(max(zs) - min(zs), BLOCK_H, delta=0.2)
        bottom = [x for x, z in self.outer["points"] if abs(z) < 1e-6]
        self.assertAlmostEqual(max(bottom) - min(bottom), BLOCK_W_BOTTOM, delta=0.5)

    def test_every_subpath_is_closed(self):
        self.assertTrue(all(p["closed"] for p in self.paths))

    def test_window_and_keyhole_lie_inside_the_outline(self):
        self.assertEqual(len(self.holes), 2)
        for hole in self.holes:
            for pt in hole["points"]:
                self.assertTrue(inside(pt, self.outer["points"]), pt)

    def test_label_band_is_solid(self):
        x0, x1, z0, z1 = LABEL_BAND
        for hole in self.holes:
            for x, z in hole["points"]:
                self.assertFalse(x0 < x < x1 and z0 < z < z1 - 1e-6, (x, z))
        for x, z in self.outer["points"]:
            self.assertFalse(x0 < x < x1 and z0 < z < z1 - 1e-6, (x, z))


class WedgeTest(unittest.TestCase):
    """The plan-view triangle that narrows the bridge window toward the back:
    corners (7.25, 2.4) (7.25, 10) (18.55, 10) in block x, y (tests/temperature_tower_block.md)."""

    def test_wedge_is_the_measured_triangle(self):
        root = ET.parse(WEDGE).getroot()
        self.assertEqual((root.get("width"), root.get("height")), ("11.3mm", "7.6mm"))
        (path,) = [p for el in root.iter(NS + "path") for p in subpaths(el.get("d"))]
        self.assertTrue(path["closed"])
        self.assertEqual(len(path["points"]), 3)
        xs = [x for x, _ in path["points"]]
        self.assertAlmostEqual(max(xs) - min(xs), 11.3, places=6)


if __name__ == "__main__":
    unittest.main()
