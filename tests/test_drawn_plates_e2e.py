# ABOUTME: End-to-end check of PA Pattern, Flow Ratio and Retraction: slices the GUI-made
# ABOUTME: fixture projects and checks the plate's layers, its place on the bed and its tool.
import functools
import os
import unittest

import plate_gcode
import slicer

HERE = os.path.dirname(os.path.abspath(__file__))

# plugin folder -> the marker its blocks start with, and how many layers it draws at
# each layer height [mm]: the retraction tower is as tall whatever the layers are
PLATES = {
    "pa_pattern": ("; PA_PATTERN layer ", {0.2: 4, 0.3: 4}),
    "flow_ratio": ("; FLOW_RATIO layer ", {0.2: 10, 0.3: 10}),
    "retraction": ("; RETRACTION layer ", {0.2: 106, 0.3: 71}),
}
# fixture -> the centre of that printer's bed [mm], the tool (0-based) it was made for,
# and the layer height [mm] the plate is sliced at on that printer's nozzle
PRINTERS = {
    "coreone.3mf": ((125.0, 110.0), 0, 0.2),    # 250 x 220, single tool, 0.4 nozzle
    "indx_t3.3mf": ((124.0, 102.5), 2, 0.2),    # 248 x 205, run with Tool/Extruder 3
    "xlp_1t.3mf": ((180.0, 180.0), 0, 0.3),     # 360 x 360, single tool, 0.6 nozzle
}


@functools.lru_cache(maxsize=None)
def sliced(plate, fixture):
    project = os.path.join(HERE, "fixtures", plate, fixture)
    assert os.path.exists(project), "fixture missing; produce it per tests/e2e/%s.md" % plate
    return slicer.export_gcode(project)


class DrawnPlatesE2ETest(unittest.TestCase):
    def check_each(self, check):
        """Run check(plate, fixture, gcode lines) on every plate of every printer."""
        for plate in PLATES:
            for fixture in PRINTERS:
                with self.subTest(plate=plate, fixture=fixture):
                    check(plate, fixture, sliced(plate, fixture))

    def test_every_layer_of_the_plate_is_printed_at_its_height(self):
        def check(plate, fixture, g):
            marker, counts = PLATES[plate]
            height = PRINTERS[fixture][2]
            found = plate_gcode.marker_heights(g, marker)
            self.assertEqual([n for n, _ in found], list(range(1, counts[height] + 1)))
            for n, z in found:
                self.assertAlmostEqual(z, n * height, delta=1e-3, msg="layer %d" % n)
        self.check_each(check)

    def test_the_plate_is_drawn_around_the_handle(self):
        def check(plate, fixture, g):
            centre = PRINTERS[fixture][0]
            for x, y in plate_gcode.park_points(g):
                self.assertAlmostEqual(x, centre[0], delta=1e-3)
                self.assertAlmostEqual(y, centre[1], delta=1e-3)
            hx, hy = plate_gcode.handle_centre(g)
            self.assertAlmostEqual(hx, centre[0], delta=0.3)
            self.assertAlmostEqual(hy, centre[1], delta=0.3)
        self.check_each(check)

    def test_the_plate_prints_with_the_tool_it_was_run_for(self):
        def check(plate, fixture, g):
            tool = PRINTERS[fixture][1]
            # a single-tool printer's G-code may select no tool at all
            self.assertEqual(plate_gcode.tools(g) or {0}, {tool})
        self.check_each(check)

    def test_the_plate_retracts_at_the_speed_the_slicer_retracts_at(self):
        def check(plate, fixture, g):
            own = plate_gcode.retract_speeds(plate_gcode.slicer_lines(g))
            self.assertTrue(own, "the slicer made no retraction to compare with")
            usual = own.most_common(1)[0][0]
            drawn = plate_gcode.retract_speeds(
                [line for block in plate_gcode.blocks(g) for line in block])
            self.assertEqual(set(drawn), {usual})
        self.check_each(check)


if __name__ == "__main__":
    unittest.main()
