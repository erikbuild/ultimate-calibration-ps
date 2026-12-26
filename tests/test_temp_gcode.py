# ABOUTME: Tests for the temperature-tower G-code checker: which temperature each layer
# ABOUTME: prints at for one tool, and whether every layer matches its block's schedule.
import unittest

import temp_gcode

TEMPS = [270, 265, 260]


def tower_gcode(changes, top=31.0, h=0.2, start=270):
    """Single-tool G-code with one extrusion per layer from z = h to `top`. Each
    (z, line) in `changes` lands before the extrusion of the first layer whose
    print_z is at least z, as PrusaSlicer places layer custom G-code."""
    g = ["M109 S%d" % start]
    pending = sorted(changes)
    k = 1
    while k * h <= top + 1e-9:
        z = round(k * h, 2)
        g += [";Z:%g" % z, ";HEIGHT:%g" % h]
        while pending and pending[0][0] <= z + 1e-9:
            g.append(pending.pop(0)[1])
        g.append("G1 X%d Y0 E0.1 F1200" % (k % 2))
        k += 1
    return g


SCHEDULE = [(0.3, "M104 T0 S270"), (11.1, "M104 T0 S265"), (21.1, "M104 T0 S260")]


class TempGcodeTest(unittest.TestCase):
    def test_m104_with_t_targets_that_tool(self):
        g = ["T0", ";Z:0.2", ";HEIGHT:0.2", "M104 T2 S250", "G1 X1 Y0 E0.1 F600"]
        self.assertEqual(temp_gcode.layer_temperatures(g, 2), [(0.2, 0.2, 250)])
        self.assertEqual(temp_gcode.layer_temperatures(g, 0), [(0.2, 0.2, None)])

    def test_m104_without_t_follows_the_active_tool(self):
        g = ["T1", ";Z:0.2", ";HEIGHT:0.2", "M104 S240", "G1 X1 Y0 E0.1 F600"]
        self.assertEqual(temp_gcode.layer_temperatures(g, 1), [(0.2, 0.2, 240)])
        self.assertEqual(temp_gcode.layer_temperatures(g, 0), [(0.2, 0.2, None)])

    def test_temperature_is_read_at_the_first_extrusion(self):
        g = ["M109 S270", ";Z:0.2", ";HEIGHT:0.2", "G1 X1 Y0 E0.1 F600", "M104 S260",
             ";Z:0.4", ";HEIGHT:0.2", "G1 X0 Y0 E0.1"]
        self.assertEqual(temp_gcode.layer_temperatures(g, 0), [(0.2, 0.2, 270), (0.4, 0.2, 260)])

    def test_tower_passes_on_schedule(self):
        layers = temp_gcode.layer_temperatures(tower_gcode(SCHEDULE), 0)
        self.assertEqual(temp_gcode.tower_failures(layers, 1.0, 10, TEMPS), [])

    def test_base_layers_are_not_checked(self):
        # The base prints at the profile's temperature until block 0's change
        # on its top layer (z 0.9 lands on layer 1.0).
        schedule = [(0.9, "M104 T0 S270")] + SCHEDULE[1:]
        layers = temp_gcode.layer_temperatures(tower_gcode(schedule, start=250), 0)
        self.assertEqual(temp_gcode.tower_failures(layers, 1.0, 10, TEMPS), [])

    def test_change_one_layer_late_fails(self):
        late = [SCHEDULE[0], (11.3, "M104 T0 S265"), SCHEDULE[2]]
        fails = temp_gcode.tower_failures(temp_gcode.layer_temperatures(tower_gcode(late), 0), 1.0, 10, TEMPS)
        self.assertEqual(len(fails), 1)
        self.assertIn("z 11.20", fails[0])

    def test_shrinkage_z_is_the_slots_scale_factor(self):
        g = ["G1 X1 Y0 E0.1", "; filament_shrinkage_compensation_z = 0.22%,0%,1.5%"]
        self.assertAlmostEqual(temp_gcode.shrinkage_z(g, 0), 1.0022)
        self.assertAlmostEqual(temp_gcode.shrinkage_z(g, 1), 1.0)
        self.assertAlmostEqual(temp_gcode.shrinkage_z(g, 2), 1.015)

    def test_shrinkage_z_without_the_setting_is_no_scaling(self):
        self.assertEqual(temp_gcode.shrinkage_z(["G1 X1 Y0 E0.1"], 0), 1.0)

    def test_stray_change_for_the_tower_tool_fails(self):
        stray = SCHEDULE + [(15.0, "M104 T0 S230")]
        fails = temp_gcode.tower_failures(temp_gcode.layer_temperatures(tower_gcode(stray), 0), 1.0, 10, TEMPS)
        self.assertEqual(len(fails), 31)                    # z 15.0 .. 21.0
        self.assertIn("z 15.00", fails[0])
        self.assertIn("z 21.00", fails[-1])


if __name__ == "__main__":
    unittest.main()
