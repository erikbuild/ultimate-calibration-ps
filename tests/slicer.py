# ABOUTME: Names the PrusaSlicer app the end-to-end tests drive, and slices a project
# ABOUTME: with it headlessly in a throwaway data directory, returning the G-code.
import os
import subprocess
import tempfile

APP = "/Applications/PrusaSlicer-3.0.0-beta1.app/Contents/MacOS/PrusaSlicer"


def export_gcode(project, app=APP):
    """Lines of the G-code the slicer exports for a project file. A slicer that
    produces no G-code raises AssertionError with the end of its output.

    The data directory is a throwaway, but the slicer's log is not: 3.0.0-beta1
    appends to log.txt in the user's own data folder whatever --datadir says."""
    with tempfile.TemporaryDirectory() as tmp:
        out = os.path.join(tmp, "out.gcode")
        r = subprocess.run([app, "--datadir", os.path.join(tmp, "datadir"), "--no-single-instance",
                            "--export-gcode", project, "--output", out],
                           capture_output=True, text=True, timeout=300)
        if not os.path.exists(out):
            raise AssertionError(r.stdout[-2000:] + r.stderr[-2000:])
        with open(out, errors="replace") as f:
            return f.read().splitlines()
