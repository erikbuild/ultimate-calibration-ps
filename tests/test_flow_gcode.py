# ABOUTME: Tests for the G-code flow checker: per-layer extrusion length and flow,
# ABOUTME: arc lengths, role tracking, header and tool parsing, and ramp checks.
import math
import unittest

import flow_gcode

FIL_AREA = math.pi * (1.75 / 2) ** 2


class FlowGcodeTest(unittest.TestCase):
    def test_straight_extrusion_flow_and_length(self):
        e = 10.0 * 100 / (100 * FIL_AREA)              # 10 mm³/s at 100 mm/s over 100 mm
        g = [";Z:0.64", ";TYPE:External perimeter", "G1 X0 Y0 F6000",
             "G1 X100 Y0 E%.5f" % e]
        s = flow_gcode.layer_stats(g)[0].roles["External perimeter"]
        self.assertAlmostEqual(s.length, 100.0, places=3)
        self.assertAlmostEqual(s.flow, 10.0, places=2)

    def test_segments_report_layer_role_position_and_flow(self):
        e = 10.0 * 100 / (100 * FIL_AREA)              # 10 mm³/s at 100 mm/s over 100 mm
        g = ["G1 X5 Y5 E1 F6000",                          # before the first layer: ignored
             ";Z:0.64", ";TYPE:External perimeter", "G1 X0 Y0 F6000",
             "G1 X100 Y0 E%.5f" % e, "G1 X100 Y20 F21000", "G1 E-0.8"]
        segs = list(flow_gcode.segments(g))
        self.assertEqual(len(segs), 1)
        s = segs[0]
        self.assertEqual((s.z, s.role), (0.64, "External perimeter"))
        self.assertEqual((s.x0, s.y0, s.x1, s.y1), (0.0, 0.0, 100.0, 0.0))
        self.assertAlmostEqual(s.length, 100.0, places=3)
        self.assertAlmostEqual(s.flow, 10.0, places=2)

    def test_min_max_ignore_segments_shorter_than_half_a_millimetre(self):
        e_per_mm = 10.0 / (100 * FIL_AREA)               # 10 mm³/s at 100 mm/s
        g = [";Z:0.64", ";TYPE:External perimeter", "G1 X0 Y0 F6000",
             "G1 X0.02 Y0 E%.5f" % (0.02 * e_per_mm * 1.2),   # seam sliver, rounded 20% high
             "G1 X100.02 Y0 E%.5f" % (100 * e_per_mm),
             "G1 X101.02 Y0 E%.5f" % (1 * e_per_mm * 0.8)]    # a real 1 mm slowdown still counts
        s = flow_gcode.layer_stats(g)[0].roles["External perimeter"]
        self.assertAlmostEqual(s.length, 101.02, places=3)
        self.assertAlmostEqual(s.max_flow, 10.0, places=2)
        self.assertAlmostEqual(s.min_flow, 8.0, places=1)

    def test_min_max_fall_back_to_the_mean_when_every_segment_is_short(self):
        g = [";Z:0.64", ";TYPE:External perimeter", "G1 X0 Y0 F6000", "G1 X0.2 Y0 E0.001"]
        s = flow_gcode.layer_stats(g)[0].roles["External perimeter"]
        self.assertEqual((s.min_flow, s.max_flow), (s.flow, s.flow))

    def test_arc_length_quarter_circle_both_directions(self):
        for cmd, end in (("G3", "X0 Y10 I-10 J0"), ("G2", "X0 Y-10 I-10 J0")):
            g = [";Z:1", ";TYPE:External perimeter", "G1 X10 Y0 F3000", "%s %s E1" % (cmd, end)]
            s = flow_gcode.layer_stats(g)[0].roles["External perimeter"]
            self.assertAlmostEqual(s.length, 10 * math.pi / 2, places=2)

    def test_travels_retracts_and_roles(self):
        g = [";Z:0.32", ";TYPE:Skirt/Brim", "G1 X0 Y0 F6000", "G1 X10 Y0 E0.5",
             "G1 E-0.8 F2700", "G1 X50 Y0 F21000", ";TYPE:External perimeter", "G1 X60 Y0 E0.5 F3000",
             ";Z:0.64", "G1 X70 Y0 E0.5"]
        layers = flow_gcode.layer_stats(g)
        self.assertEqual([round(L.z, 2) for L in layers], [0.32, 0.64])
        self.assertEqual(set(layers[0].roles), {"Skirt/Brim", "External perimeter"})
        self.assertAlmostEqual(layers[0].roles["External perimeter"].length, 10.0, places=3)
        self.assertIn("External perimeter", layers[1].roles)       # role persists across ;Z:

    def test_header_and_used_tools(self):
        g = ["M862.1 T0 P0.4 A0 F1", "M862.1 T2 P0.4 A0 F1", "; slowdown_below_layer_time = 0,8,8",
             "; layer_height = 0.32"]
        self.assertEqual(flow_gcode.header(g)["slowdown_below_layer_time"], ["0", "8", "8"])
        self.assertEqual(flow_gcode.header(g)["layer_height"], ["0.32"])
        self.assertEqual(flow_gcode.used_tools(g), [0, 2])

    def test_ramp_failures_pass_and_plateau(self):
        def layer(z, flow):
            return flow_gcode.LayerStats(z, {"External perimeter": flow_gcode.RoleStats(1140, flow, flow, flow)})
        good = [layer(0.32 * k, 5 + 0.32 * k * 0.5) for k in range(5, 20)]
        self.assertEqual(flow_gcode.ramp_failures(good, 5, 0.5, 0.12, 1.29), [])
        flat = good[:5] + [layer(L.z, good[4].roles["External perimeter"].flow) for L in good[5:]]
        fails = flow_gcode.ramp_failures(flat, 5, 0.5, 0.12, 1.29)
        self.assertTrue(fails and "%.2f" % flat[5].z in fails[0])


if __name__ == "__main__":
    unittest.main()
