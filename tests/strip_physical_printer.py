# ABOUTME: Removes the physical printer's name and Prusa Connect id from saved PrusaSlicer
# ABOUTME: projects, so a fixture made in the GUI can be committed. Usage: strip_physical_printer.py FILE...
import io
import json
import sys
import zipfile

PROJECT = "Metadata/PrusaSlicer3_project.json"


def without_physical_printer(node):
    """A copy of a JSON value with every physical_printer entry left out."""
    if isinstance(node, dict):
        return {key: without_physical_printer(value) for key, value in node.items() if key != "physical_printer"}
    if isinstance(node, list):
        return [without_physical_printer(value) for value in node]
    return node


def strip(path):
    """Rewrite the project file at path without its physical printer. A project
    that names none is left as it is."""
    with zipfile.ZipFile(path) as z:
        entries = [(info, z.read(info)) for info in z.infolist()]
    project = json.loads(next(data for info, data in entries if info.filename == PROJECT))
    stripped = without_physical_printer(project)
    if stripped == project:
        return
    archive = io.BytesIO()
    with zipfile.ZipFile(archive, "w") as z:
        for info, data in entries:
            if info.filename == PROJECT:
                data = json.dumps(stripped, indent=2, ensure_ascii=False).encode("utf-8")
            z.writestr(info, data)
    with open(path, "wb") as f:
        f.write(archive.getvalue())


if __name__ == "__main__":
    for project_file in sys.argv[1:]:
        strip(project_file)
