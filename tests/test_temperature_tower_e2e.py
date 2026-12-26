# ABOUTME: End-to-end check of Temperature Tower: slices the GUI-made fixture projects with
# ABOUTME: the slicer's command line and checks every layer's temperature against its block's.
import os
import re
import unittest

import slicer
import temp_gcode

HERE = os.path.dirname(os.path.abspath(__file__))
FIXTURES = os.path.join(HERE, "fixtures", "temperature_tower")

H = 0.2
BASE_TOP = 1.0                      # 5 base layers at 0.4 nozzle / 2
ASA = list(range(270, 229, -5))     # the auto range for ASA, hot at the bottom
TEMP_CMD = re.compile(r"^M10[49]\b(.*)")


def temperature_tools(lines):
    """Tools that M104/M109 commands set between the first layer change and the
    last extrusion, following the active tool for commands without T."""
    first = next(i for i, line in enumerate(lines) if line.startswith(";Z:"))
    last = max(i for i, line in enumerate(lines)
               if line.startswith("G1") and re.search(r"\bE\d*\.?\d*[1-9]", line))
    active, tools = 0, set()
    for i, line in enumerate(lines[:last + 1]):
        code = line.split(";", 1)[0].strip()
        m = re.match(r"^T(\d+)\b", code)
        if m:
            active = int(m.group(1))
            continue
        t = TEMP_CMD.match(code)
        if t and i > first:
            words = dict(re.findall(r"([TSR])(\d+)", t.group(1)))
            tools.add(int(words["T"]) if "T" in words else active)
    return tools


class TemperatureTowerE2ETest(unittest.TestCase):
    def slice(self, fixture):
        project = os.path.join(FIXTURES, fixture)
        self.assertTrue(os.path.exists(project), "fixture missing; produce it per tests/e2e/temperature_tower.md")
        return slicer.export_gcode(project)

    def check_tower(self, g, tool, temps):
        layers = temp_gcode.layer_temperatures(g, tool)
        self.assertEqual(temp_gcode.tower_failures(layers, BASE_TOP, 10, temps), [])
        for z, height, _ in layers[1:]:
            self.assertAlmostEqual(height, H, delta=1e-4, msg="z %.2f" % z)
        # the slicer stretches the tower by the filament's Z shrinkage compensation
        top = (BASE_TOP + 10 * len(temps)) * temp_gcode.shrinkage_z(g, tool)
        self.assertAlmostEqual(layers[-1][0], top, delta=H)
        # one schedule: a re-run on the same bed must not leave the old one behind
        self.assertEqual(sum(1 for line in g if line == ";CUSTOM_GCODE"), len(temps))
        self.assertEqual(temperature_tools(g), {tool})

    def test_indx_tool1_auto_range(self):
        self.check_tower(self.slice("indx_t1.3mf"), 0, ASA)

    def test_indx_tool3_typed_range(self):
        self.check_tower(self.slice("indx_t3.3mf"), 2, [250, 245, 240, 235, 230])

    def test_coreone_single_tool(self):
        self.check_tower(self.slice("coreone.3mf"), 0, ASA)


if __name__ == "__main__":
    unittest.main()
