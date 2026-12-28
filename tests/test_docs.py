# ABOUTME: Keeps the per-tool pages in docs/ in step with the bundle: a page per menu tool,
# ABOUTME: each dialog's fields and defaults in its page, and no link to a missing file.
import glob
import json
import os
import re
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BUNDLE = os.path.join(ROOT, "build.erik.ultimate-calibration")
DOCS = os.path.join(ROOT, "docs")
PAGES_URL = "https://github.com/erikbuild/ultimate-calibration-ps/blob/main/docs/"


def read(path):
    with open(path, encoding="utf-8") as f:
        return f.read()


def tools():
    """Each tool's menu entry ("run PA Pattern") with its dialog's (label, default)
    pairs, read from the bundle's Lua files."""
    found = {}
    for path in glob.glob(os.path.join(BUNDLE, "*.lua")):
        text = read(path)
        entry = re.search(r'menu = "Ultimate Calibration/([^"]+)"', text)
        if not entry:
            continue
        info = text[text.index("info = {"):]
        info = info[:info.index("\n}\n")]
        fields = re.findall(r'label\s*=\s*"([^"]*)".*?default\s*=\s*("[^"]*"|[\w.]+)', info, re.S)
        found[entry.group(1)] = [(label, default.strip('"')) for label, default in fields]
    return found


def page_name(entry):
    """The page of a menu entry: "run PA Pattern" -> "pa-pattern.md"."""
    return entry.split(" ", 1)[1].lower().replace(" ", "-") + ".md"


def field_rows(text):
    """The (field, default) cells of a page's table of fields. A pipe inside a cell is
    written as a backslash and a pipe."""
    rows = []
    for line in text.splitlines():
        if line.startswith("| ") and not line.startswith(("| ---", "| Field")):
            cells = [cell.strip().replace("\\|", "|") for cell in re.split(r"(?<!\\)\|", line)[1:-1]]
            rows.append((cells[0], cells[1]))
    return rows


def relative_links(text):
    return [target for target in re.findall(r"\]\(([^)\s]+)\)", text)
            if not target.startswith(("http://", "https://", "#"))]


class ToolPagesTest(unittest.TestCase):
    def test_the_bundle_has_six_tools(self):
        self.assertEqual(len(tools()), 6)

    def test_every_tool_has_a_page_that_names_its_menu_entry(self):
        for entry in sorted(tools()):
            path = os.path.join(DOCS, page_name(entry))
            self.assertTrue(os.path.isfile(path), "no page " + path)
            self.assertIn("**Menu:** Plugins > Ultimate Calibration > " + entry, read(path))

    def test_every_page_lists_its_dialogs_fields_and_defaults(self):
        for entry, fields in sorted(tools().items()):
            expected = [(label, default or "blank") for label, default in fields]
            self.assertEqual(field_rows(read(os.path.join(DOCS, page_name(entry)))), expected, entry)

    def test_docs_holds_no_page_without_a_tool(self):
        pages = sorted(os.path.basename(path) for path in glob.glob(os.path.join(DOCS, "*.md")))
        self.assertEqual(pages, sorted(page_name(entry) for entry in tools()))


class LinksTest(unittest.TestCase):
    def test_every_relative_link_points_at_a_file(self):
        missing = []
        for path in [os.path.join(ROOT, "README.md")] + glob.glob(os.path.join(DOCS, "*.md")):
            for target in relative_links(read(path)):
                file_part = target.split("#")[0]
                if not os.path.exists(os.path.join(os.path.dirname(path), file_part)):
                    missing.append(os.path.relpath(path, ROOT) + " -> " + target)
        self.assertEqual(missing, [])

    def test_the_readme_links_every_page(self):
        readme = read(os.path.join(ROOT, "README.md"))
        self.assertEqual([entry for entry in sorted(tools())
                          if "(docs/" + page_name(entry) + ")" not in readme], [])

    def test_the_listing_description_links_every_page(self):
        description = json.loads(read(os.path.join(BUNDLE, "manifest.json")))["description"]
        self.assertEqual([entry for entry in sorted(tools())
                          if "(" + PAGES_URL + page_name(entry) + ")" not in description], [])


if __name__ == "__main__":
    unittest.main()
