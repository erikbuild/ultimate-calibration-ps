# ABOUTME: Checks that no fixture project names a physical printer, and that
# ABOUTME: strip_physical_printer removes that entry and leaves the rest of a project alone.
import json
import os
import tempfile
import unittest
import zipfile

import strip_physical_printer

HERE = os.path.dirname(os.path.abspath(__file__))
FIXTURES = os.path.join(HERE, "fixtures")
PROJECT = "Metadata/PrusaSlicer3_project.json"


def keys(node):
    """Every dictionary key anywhere in a JSON value."""
    if isinstance(node, dict):
        for key, value in node.items():
            yield key
            yield from keys(value)
    elif isinstance(node, list):
        for value in node:
            yield from keys(value)


def fixture_projects():
    for folder, _, names in sorted(os.walk(FIXTURES)):
        for name in sorted(names):
            if name.endswith(".3mf"):
                yield os.path.join(folder, name)


class FixtureProjectsTest(unittest.TestCase):
    # A project saved by the GUI names the printer it was made for, with the
    # printer's Prusa Connect id.
    def test_no_fixture_names_a_physical_printer(self):
        paths = list(fixture_projects())
        self.assertTrue(paths, "no fixture projects under " + FIXTURES)
        named = []
        for path in paths:
            with zipfile.ZipFile(path) as z:
                project = json.loads(z.read(PROJECT))
            if "physical_printer" in keys(project):
                named.append(os.path.relpath(path, HERE))
        self.assertEqual(named, [], "run tests/strip_physical_printer.py on these")


class StripPhysicalPrinterTest(unittest.TestCase):
    def archive(self, folder, project):
        path = os.path.join(folder, "project.3mf")
        with zipfile.ZipFile(path, "w", zipfile.ZIP_DEFLATED) as z:
            z.writestr("3D/3dmodel.model", "<model/>" * 50)
            z.writestr(PROJECT, json.dumps(project))
            z.writestr("Metadata/thumbnail.png", bytes(range(256)))
        return path

    def entries(self, path):
        with zipfile.ZipFile(path) as z:
            return [(info.filename, z.read(info)) for info in z.infolist()]

    def test_strip_removes_the_printer_and_keeps_everything_else(self):
        project = {"config_containers": [{"beds": [{"custom_gcode": {"gcodes": [1.5]}}],
                                          "physical_printer": {"name": "Name", "uuid": "id"},
                                          "preset": {"name": "0.20mm Balanced \u2605"}}],
                   "objects": [], "project": {}}
        with tempfile.TemporaryDirectory() as tmp:
            path = self.archive(tmp, project)
            before = self.entries(path)
            strip_physical_printer.strip(path)
            after = self.entries(path)
        del project["config_containers"][0]["physical_printer"]
        self.assertEqual([name for name, _ in after], [name for name, _ in before])
        for (name, was), (_, now) in zip(before, after):
            if name == PROJECT:
                self.assertEqual(json.loads(now), project)
            else:
                self.assertEqual(now, was, name)

    def test_strip_leaves_a_project_that_names_no_printer_byte_for_byte(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = self.archive(tmp, {"config_containers": [{"beds": []}], "objects": []})
            with open(path, "rb") as f:
                before = f.read()
            strip_physical_printer.strip(path)
            with open(path, "rb") as f:
                after = f.read()
        self.assertEqual(after, before)


if __name__ == "__main__":
    unittest.main()
