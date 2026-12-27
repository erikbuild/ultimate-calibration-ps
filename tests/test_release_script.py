# ABOUTME: Runs release.sh in a throwaway repository with a stand-in for the gh command
# ABOUTME: and checks the tag it cuts and whether it marks the release a pre-release.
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


def release(version):
    """Cut a release of a copy of the bundle at the given version. Returns the
    arguments gh was called with and the tags that reached the remote."""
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
        subprocess.run(["sh", "release.sh"], cwd=work, env=env, check=True, capture_output=True)
        with open(env["GH_ARGS"]) as f:
            gh_args = f.read().splitlines()
        return gh_args, git("tag", "--list", cwd=origin).split()


class ReleaseScriptTest(unittest.TestCase):
    def test_a_release_is_tagged_with_the_manifests_version(self):
        gh_args, tags = release("2.0.0")
        self.assertEqual(tags, ["v2.0.0"])
        self.assertEqual(gh_args[:3], ["release", "create", "v2.0.0"])

    def test_a_plain_version_is_a_full_release(self):
        gh_args, _ = release("2.0.0")
        self.assertNotIn("--prerelease", gh_args)

    def test_a_version_with_a_pre_release_part_is_a_pre_release(self):
        gh_args, tags = release("2.0.0-beta.1")
        self.assertEqual(tags, ["v2.0.0-beta.1"])
        self.assertIn("--prerelease", gh_args)


if __name__ == "__main__":
    unittest.main()
