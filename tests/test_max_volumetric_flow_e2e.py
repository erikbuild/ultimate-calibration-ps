# ABOUTME: End-to-end check of Max Volumetric Flow: slices the GUI-produced fixture projects
# ABOUTME: with the slicer's command line and checks every layer's flow, the zeroed limits, and the tool.
import os
import re
import unittest
import zipfile

import flow_gcode
import slicer

HERE = os.path.dirname(os.path.abspath(__file__))
FIXTURES = os.path.join(HERE, "fixtures", "max_volumetric_flow")

# The fixtures are the plugin's defaults on a 0.4 nozzle: 5 -> 20 mm³/s, 0.5 per mm.
H = 0.32
TOL = 0.5 * 0.202025 + 0.02         # half a mm/s of speed rounding, plus G-code precision
MIN_Z = 4 * H + 0.01                # above layer 1 (first-layer speed) and the 4-layer badge


def badge_text_pieces(project):
    """XY boxes (min_x, max_x, min_y, max_y) of each connected piece of the badge
    text mesh, in the mesh's own coordinates. The text is the project's only mesh
    that is neither a cube (8 vertices) nor the 30 mm comb."""
    with zipfile.ZipFile(project) as z:
        xml = z.read("3D/3dmodel.model").decode()
    for body in re.findall(r'<object id="\d+"[^>]*>(.*?)</object>', xml, re.S):
        verts = [tuple(map(float, v)) for v in
                 re.findall(r'<vertex x="([^"]+)" y="([^"]+)" z="([^"]+)"', body)]
        zs = [v[2] for v in verts]
        if len(verts) <= 8 or max(zs) - min(zs) > 1:
            continue
        parent = list(range(len(verts)))

        def root(i):
            while parent[i] != i:
                parent[i] = parent[parent[i]]
                i = parent[i]
            return i
        for tri in re.findall(r'<triangle v1="(\d+)" v2="(\d+)" v3="(\d+)"', body):
            a, b, c = (int(t) for t in tri)
            parent[root(a)] = root(b)
            parent[root(b)] = root(c)
        pieces = {}
        for i, (x, y, _) in enumerate(verts):
            pieces.setdefault(root(i), []).append((x, y))
        return [(min(x for x, _ in p), max(x for x, _ in p), min(y for _, y in p), max(y for _, y in p))
                for p in pieces.values()]
    raise AssertionError("no badge text mesh in " + project)


def extrusion_points(lines, z):
    """End points of the extruding moves on the layer at height z."""
    return [(s.x1, s.y1) for s in flow_gcode.segments(lines) if abs(s.z - z) < 1e-6]


class MaxVolumetricFlowE2ETest(unittest.TestCase):
    def slice(self, fixture):
        project = os.path.join(FIXTURES, fixture)
        self.assertTrue(os.path.exists(project), "fixture missing; produce it per tests/e2e/max_volumetric_flow.md")
        return slicer.export_gcode(project)

    def test_defaults_t1(self):
        g = self.slice("defaults_t1.3mf")
        hd = flow_gcode.header(g)
        stats = flow_gcode.layer_stats(g)
        self.assertEqual(hd["layer_height"], ["0.32"])
        # the header's first_layer_height is resolved across all tools; the used tool's is what prints
        self.assertAlmostEqual(stats[0].z, H, places=3)
        self.assertEqual(hd["slowdown_below_layer_time"][0], "0")
        self.assertEqual(hd["filament_max_volumetric_speed"][0], "0")
        self.assertEqual(hd["filament_shrinkage_compensation_z"][0], "0%")
        self.assertEqual(flow_gcode.used_tools(g), [0])
        self.assertFalse(any(line.startswith(";CUSTOM_GCODE") for line in g))   # leftover blobs cleared
        self.assertEqual(flow_gcode.ramp_failures(stats, 5, 0.5, TOL, MIN_Z), [])
        tower = [L for L in stats if L.z > MIN_Z]
        self.assertAlmostEqual(tower[-1].z, 30.08, places=2)          # 94 layers: stops at end
        self.assertAlmostEqual(tower[-1].roles["External perimeter"].flow, 20.04, delta=TOL)
        for L in tower:
            self.assertEqual(set(L.roles), {"External perimeter"}, L.z)
            self.assertAlmostEqual(L.roles["External perimeter"].length, 1140, delta=1140 * 0.02)

    def test_defaults_t1_badge_prints_every_glyph_piece(self):
        # Pieces too small for the nozzle (a 0.5 mm period) slice to nothing.
        project = os.path.join(FIXTURES, "defaults_t1.3mf")
        g = self.slice("defaults_t1.3mf")
        pieces = badge_text_pieces(project)
        wall_min_y = min(y for _, y in extrusion_points(g, 10 * H))
        text = [(x, y) for x, y in extrusion_points(g, 3 * H) if y < wall_min_y - 1]
        # Align mesh and print by their lower-left corners; the bead inset (half a
        # wall) is covered by the margin.
        dx = min(x for x, _ in text) - min(p[0] for p in pieces)
        dy = min(y for _, y in text) - min(p[2] for p in pieces)
        margin = 0.3
        missing = [p for p in pieces
                   if not any(p[0] + dx - margin <= x <= p[1] + dx + margin and
                              p[2] + dy - margin <= y <= p[3] + dy + margin for x, y in text)]
        self.assertEqual(missing, [], "%d of %d glyph pieces print nothing" % (len(missing), len(pieces)))

    def test_defaults_t1_badge_stays_under_the_tower_start_flow(self):
        # The plugin zeroes the volumetric caps, so the badge carries its own
        # speeds. Layer 1 runs at the profile's first-layer speeds, as the tower does.
        g = self.slice("defaults_t1.3mf")
        segs = list(flow_gcode.segments(g))
        wall_min_y = min(s.y1 for s in segs if abs(s.z - 10 * H) < 1e-6)
        badge = [s for s in segs if H + 1e-6 < s.z <= 4 * H + 1e-6 and s.y1 < wall_min_y - 1
                 and s.role != "Skirt/Brim" and s.length >= flow_gcode.MIN_CHECKED_SEGMENT]
        self.assertTrue(badge)
        worst = max(badge, key=lambda s: s.flow)
        self.assertLessEqual(worst.flow, 5 + H * 0.5 + TOL, worst)

    def test_coreone_single_tool_slices_on_the_ramp(self):
        # A single-tool printer refuses to slice with any tool-preset override,
        # so there the plugin writes the print preset only.
        g = self.slice("coreone_t1.3mf")
        hd = flow_gcode.header(g)
        stats = flow_gcode.layer_stats(g)
        self.assertEqual(hd["layer_height"], ["0.32"])
        self.assertAlmostEqual(stats[0].z, H, places=3)
        self.assertEqual(hd["slowdown_below_layer_time"][0], "0")
        self.assertEqual(hd["filament_max_volumetric_speed"][0], "0")
        self.assertEqual(hd["filament_shrinkage_compensation_z"][0], "0%")
        self.assertEqual(flow_gcode.ramp_failures(stats, 5, 0.5, TOL, MIN_Z), [])
        self.assertAlmostEqual(stats[-1].z, 30.08, places=2)

    def test_extruder3_targets_its_own_slot(self):
        g = self.slice("extruder3.3mf")
        hd = flow_gcode.header(g)
        stats = flow_gcode.layer_stats(g)
        self.assertEqual(flow_gcode.used_tools(g), [2])
        self.assertAlmostEqual(stats[0].z, H, places=3)
        self.assertEqual(hd["slowdown_below_layer_time"][2], "0")
        self.assertEqual(hd["filament_max_volumetric_speed"][2], "0")
        self.assertEqual(hd["filament_shrinkage_compensation_z"][2], "0%")
        self.assertNotEqual(hd["slowdown_below_layer_time"][0], "0")       # T1's filament untouched
        self.assertNotEqual(hd["filament_max_volumetric_speed"][0], "0")
        self.assertEqual(flow_gcode.ramp_failures(stats, 5, 0.5, TOL, MIN_Z), [])
        self.assertAlmostEqual(stats[-1].z, 30.08, places=2)          # made at the defaults


if __name__ == "__main__":
    unittest.main()
