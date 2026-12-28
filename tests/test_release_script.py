# ABOUTME: Runs release.sh in a throwaway repository with a stand-in for the gh command and
# ABOUTME: checks the tag it cuts, the text it gives the release and whether it is a pre-release.
import collections
import json
import os
import shutil
import subprocess
import tempfile
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BUNDLE = "build.erik.ultimate-calibration"
GH = """#!/bin/sh
printf '%s\\n' "$@" > "$GH_ARGS"
"""


Release = collections.namedtuple("Release", "status output gh_args notes tags local_tags")


def release(version, notes="What changed.\n"):
    """Cut a release of a copy of the bundle at the given version, with the given text
    as that version's release notes (None: no notes file). Returns how the script
    ended, the arguments gh was called with (None: gh was not called), the text of the
    notes file gh was pointed at, and the tags on the remote and in the repository."""
    with tempfile.TemporaryDirectory() as tmp:
        work, origin, bin_dir = (os.path.join(tmp, name) for name in ("work", "origin.git", "bin"))
        os.makedirs(work)
        os.makedirs(bin_dir)
        shutil.copy(os.path.join(ROOT, "release.sh"), work)
        shutil.copytree(os.path.join(ROOT, BUNDLE), os.path.join(work, BUNDLE))
        manifest_path = os.path.join(work, BUNDLE, "manifest.json")
        with open(manifest_path) as f:
            manifest = json.load(f)
        manifest["version"] = version
        with open(manifest_path, "w") as f:
            json.dump(manifest, f)
        if notes is not None:
            os.makedirs(os.path.join(work, "release-notes"))
            with open(os.path.join(work, "release-notes", "v%s.md" % version), "w") as f:
                f.write(notes)
        gh = os.path.join(bin_dir, "gh")
        with open(gh, "w") as f:
            f.write(GH)
        os.chmod(gh, 0o755)
        env = dict(os.environ, PATH=bin_dir + os.pathsep + os.environ["PATH"],
                   GH_ARGS=os.path.join(tmp, "gh-args"), GIT_CONFIG_GLOBAL=os.devnull,
                   GIT_AUTHOR_NAME="t", GIT_AUTHOR_EMAIL="t@example.invalid",
                   GIT_COMMITTER_NAME="t", GIT_COMMITTER_EMAIL="t@example.invalid")

        def git(*args, cwd=work):
            return subprocess.run(["git", *args], cwd=cwd, env=env, check=True,
                                  capture_output=True, text=True).stdout

        git("init", "--quiet", "--bare", origin, cwd=tmp)
        git("init", "--quiet", "-b", "main")
        git("add", "-A")
        git("commit", "--quiet", "-m", "bundle")
        git("remote", "add", "origin", origin)
        run = subprocess.run(["sh", "release.sh"], cwd=work, env=env, capture_output=True, text=True)
        gh_args = gh_notes = None
        if os.path.exists(env["GH_ARGS"]):
            with open(env["GH_ARGS"]) as f:
                gh_args = f.read().splitlines()
        if gh_args and "--notes-file" in gh_args:
            with open(os.path.join(work, gh_args[gh_args.index("--notes-file") + 1])) as f:
                gh_notes = f.read()
        return Release(run.returncode, run.stdout + run.stderr, gh_args, gh_notes,
                       git("tag", "--list", cwd=origin).split(), git("tag", "--list").split())


class ReleaseScriptTest(unittest.TestCase):
    def released(self, version, notes="What changed.\n"):
        cut = release(version, notes)
        self.assertEqual(cut.status, 0, cut.output)
        return cut

    def test_a_release_is_tagged_with_the_manifests_version(self):
        cut = self.released("2.0.0")
        self.assertEqual(cut.tags, ["v2.0.0"])
        self.assertEqual(cut.gh_args[:3], ["release", "create", "v2.0.0"])

    def test_a_plain_version_is_a_full_release(self):
        self.assertNotIn("--prerelease", self.released("2.0.0").gh_args)

    def test_a_version_with_a_pre_release_part_is_a_pre_release(self):
        cut = self.released("2.0.0-beta.1")
        self.assertEqual(cut.tags, ["v2.0.0-beta.1"])
        self.assertIn("--prerelease", cut.gh_args)

    def test_the_release_gets_the_notes_of_its_version(self):
        cut = self.released("2.0.0-beta.1", notes="- New: Temp Tower.\n")
        self.assertEqual(cut.notes, "- New: Temp Tower.\n")
        self.assertNotIn("--notes", cut.gh_args)

    def test_a_version_without_notes_is_neither_tagged_nor_released(self):
        cut = release("2.0.0", notes=None)
        self.assertNotEqual(cut.status, 0)
        self.assertIn("release-notes/v2.0.0.md", cut.output)
        self.assertEqual((cut.gh_args, cut.tags, cut.local_tags), (None, [], []))

    def test_empty_notes_count_as_no_notes(self):
        cut = release("2.0.0", notes="")
        self.assertNotEqual(cut.status, 0)
        self.assertEqual((cut.gh_args, cut.tags, cut.local_tags), (None, [], []))


if __name__ == "__main__":
    unittest.main()
