# ABOUTME: Checks that the bundle and its release workflow meet what the Prusa Plugin
# ABOUTME: Marketplace asks of an upload: file types, manifest fields and the publishing run.
import glob
import json
import os
import re
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BUNDLE = os.path.join(ROOT, "build.erik.ultimate-calibration")
WORKFLOW = os.path.join(ROOT, ".github", "workflows", "release.yml")

# https://plugin-marketplace.prusa3d.com/docs/bundle
ALLOWED_TYPES = {".lua", ".json", ".stl", ".svg", ".png", ".md", ".txt"}
SIZE_LIMIT = 32 * 1024 * 1024
REQUIRED_FIELDS = ["id", "name", "version", "author", "license", "min_slicer_version", "required_apis"]
SEMANTIC_VERSION = re.compile(
    r"^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)(-[0-9A-Za-z-]+(\.[0-9A-Za-z-]+)*)?$")
# The id the Marketplace's Profile page shows for an author.
AUTHOR_ID = re.compile(r"^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$")


def bundle_files():
    return [os.path.join(folder, name) for folder, _, names in os.walk(BUNDLE) for name in names]


def manifest():
    with open(os.path.join(BUNDLE, "manifest.json")) as f:
        return json.load(f)


class BundleTest(unittest.TestCase):
    def test_the_bundle_holds_only_file_types_the_marketplace_takes(self):
        refused = [os.path.relpath(path, BUNDLE) for path in bundle_files()
                   if os.path.splitext(path)[1].lower() not in ALLOWED_TYPES]
        self.assertEqual(refused, [])

    def test_the_bundle_holds_no_symbolic_link(self):
        links = [os.path.relpath(path, BUNDLE) for path in bundle_files() if os.path.islink(path)]
        self.assertEqual(links, [])

    def test_the_bundle_is_under_the_upload_limit(self):
        self.assertLess(sum(os.path.getsize(path) for path in bundle_files()), SIZE_LIMIT)


class ManifestTest(unittest.TestCase):
    def test_every_required_field_is_filled_in(self):
        m = manifest()
        self.assertEqual([field for field in REQUIRED_FIELDS if not m.get(field)], [])

    def test_the_name_fits_the_catalogue(self):
        self.assertLessEqual(len(manifest()["name"]), 160)

    def test_the_version_is_a_semantic_version(self):
        self.assertRegex(manifest()["version"], SEMANTIC_VERSION)

    def test_the_id_is_lower_case_reverse_dns_outside_prusas_names(self):
        plugin_id = manifest()["id"]
        self.assertRegex(plugin_id, r"^[a-z0-9]+(\.[a-z0-9-]+)+$")
        self.assertNotIn("prusa", plugin_id)

    def test_the_author_is_a_marketplace_author_id_not_a_display_name(self):
        self.assertRegex(manifest()["author"], AUTHOR_ID)

    def test_the_manifest_points_at_this_repository(self):
        self.assertEqual(manifest().get("repo"), "https://github.com/erikbuild/ultimate-calibration-ps")

    def test_the_description_says_to_slice_and_explains_the_handle(self):
        # After Run, a drawn tool shows only its handle; the pattern appears on slicing.
        description = manifest()["description"]
        self.assertIn("**Slice**", description)
        self.assertIn("handle", description)

    def test_the_description_names_every_tool_in_the_menu(self):
        description = manifest()["description"]
        tools = []
        for path in glob.glob(os.path.join(BUNDLE, "*.lua")):
            with open(path) as f:
                entry = re.search(r'menu = "Ultimate Calibration/\w+ ([^"]+)"', f.read())
            if entry:
                tools.append(entry.group(1))
        self.assertEqual(len(tools), 6)
        self.assertEqual([tool for tool in sorted(tools) if tool not in description], [])


class ReleaseNotesTest(unittest.TestCase):
    # The workflow passes no changelog, so the Marketplace shows the release's text.
    def test_the_version_to_publish_has_release_notes(self):
        notes = os.path.join(ROOT, "release-notes", "v%s.md" % manifest()["version"])
        self.assertTrue(os.path.isfile(notes) and os.path.getsize(notes) > 0, "no notes in " + notes)


class ReleaseWorkflowTest(unittest.TestCase):
    def workflow(self):
        self.assertTrue(os.path.exists(WORKFLOW), "no .github/workflows/release.yml")
        with open(WORKFLOW) as f:
            return f.read()

    def test_a_published_release_starts_it(self):
        self.assertRegex(self.workflow(), r"(?m)^  release:\n    types: \[published\]$")

    def test_it_publishes_the_bundles_folder_with_prusas_action(self):
        text = self.workflow()
        self.assertIn("uses: prusa3d/plugin-marketplace-publish@v1", text)
        self.assertEqual(re.findall(r"(?m)^ +path: (.+)$", text), [manifest()["id"]])
        self.assertTrue(os.path.isdir(os.path.join(ROOT, manifest()["id"])))

    def test_it_runs_in_the_release_environment(self):
        self.assertRegex(self.workflow(), r"(?m)^    environment: release\b")

    def test_it_may_ask_for_an_identity_token_and_only_read_the_repository(self):
        text = self.workflow()
        self.assertRegex(text, r"(?m)^  id-token: write\b")
        self.assertRegex(text, r"(?m)^  contents: read\b")

    def test_it_signs_with_the_marketplace_secret(self):
        self.assertIn("private-key: ${{ secrets.PRUSA_SLICER_PLUGIN_MARKETPLACE_SIGNING_KEY }}",
                      self.workflow())

    def test_a_run_started_by_hand_uploads_nothing(self):
        text = self.workflow()
        self.assertRegex(text, r"(?m)^  workflow_dispatch:")
        self.assertIn("dry-run: ${{ github.event_name == 'workflow_dispatch' }}", text)


if __name__ == "__main__":
    unittest.main()
