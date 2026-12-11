"""Inline shell steps of mobile.yml, run against fakes of gh and git."""

import json
import os
import re
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
WORKFLOWS = ROOT / ".github/workflows"


def text(name):
    return (WORKFLOWS / name).read_text()


def jobs(source):
    body = source.split("\njobs:\n", 1)[1]
    names = re.findall(r"(?m)^  ([a-z][a-z0-9-]*):\n", body)
    blocks = re.split(r"(?m)^  [a-z][a-z0-9-]*:\n", body)[1:]
    return dict(zip(names, blocks, strict=True))


def step_run(job, step_name):
    step = job.split(f"      - name: {step_name}\n", 1)[1].split("\n      - name:", 1)[0]
    block = step.split("        run: |\n", 1)[1]
    return "\n".join(line[10:] for line in block.splitlines())


class BundleReleaseNotesStepTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.asset = self.root / "apps/mobile/assets/release_notes/release_notes.json"
        self.asset.parent.mkdir(parents=True)
        self.asset.write_text("{}\n")
        self.script = step_run(jobs(text("mobile.yml"))["signed-ipa"], "Bundle release notes")

    def bundle(self, notes, version="0.3.0"):
        result = subprocess.run(
            ["bash", "--noprofile", "--norc", "-c", self.script],
            cwd=self.root,
            text=True,
            capture_output=True,
            env=dict(os.environ, RELEASE_NOTES=notes, APP_MARKETING_VERSION=version),
            check=False,
        )
        return result.returncode, self.asset.read_text(), result.stdout + result.stderr

    def test_valid_notes_are_written(self):
        notes = '{"version":"0.3.0","sections":[{"title":"Neu und verbessert","items":["Heatmap $(id) `x`"]}]}'
        code, asset, out = self.bundle(notes)
        self.assertEqual(0, code, out)
        self.assertEqual(json.loads(notes), json.loads(asset))

    def test_invalid_json_fails(self):
        code, asset, out = self.bundle("{nope")
        self.assertNotEqual(0, code)
        self.assertIn("not valid JSON", out)
        self.assertEqual("{}\n", asset)

    def test_other_version_fails(self):
        code, asset, out = self.bundle('{"version":"0.2.0","sections":[]}')
        self.assertNotEqual(0, code)
        self.assertIn("another version", out)
        self.assertEqual("{}\n", asset)


class RefGuardStepTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        root = Path(self.temp.name)
        gh = root / "gh"
        gh.write_text(
            f"#!{sys.executable}\nimport os, sys\n"
            "assert sys.argv[1:3] == ['api', 'repos/PlaySkyHD/Gainer/compare/main...' + os.environ['REQUESTED_REF']], sys.argv\n"
            "print(os.environ['STATUS'])\nsys.exit(int(os.environ.get('GH_EXIT', '0')))\n"
        )
        gh.chmod(0o700)
        self.env = dict(
            os.environ, PATH=str(root) + os.pathsep + os.environ["PATH"], GITHUB_REPOSITORY="PlaySkyHD/Gainer"
        )
        self.script = step_run(jobs(text("mobile.yml"))["flutter-checks"], "Require the requested commit on main")

    def guard(self, ref, status="behind", gh_exit="0"):
        return subprocess.run(
            ["bash", "--noprofile", "--norc", "-c", self.script],
            text=True,
            capture_output=True,
            env=dict(self.env, REQUESTED_REF=ref, STATUS=status, GH_EXIT=gh_exit),
            check=False,
        ).returncode

    def test_commit_on_main_passes(self):
        self.assertEqual(0, self.guard("a" * 40, "behind"))
        self.assertEqual(0, self.guard("a" * 40, "identical"))

    def test_commit_off_main_fails(self):
        self.assertEqual(1, self.guard("a" * 40, "diverged"))
        self.assertEqual(1, self.guard("a" * 40, "ahead"))

    def test_branch_name_fails(self):
        self.assertEqual(1, self.guard("refs/pull/1/head"))

    def test_api_failure_fails(self):
        self.assertNotEqual(0, self.guard("a" * 40, "behind", gh_exit="1"))


class MarketingVersionStepTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        (self.root / "apps/mobile").mkdir(parents=True)
        (self.root / "apps/mobile/pubspec.yaml").write_text("name: gainer\nversion: 0.1.0+1\n")
        bin_path = self.root / "bin"
        bin_path.mkdir()
        git = bin_path / "git"
        git.write_text(
            f"#!{sys.executable}\nimport os, sys\n"
            "assert sys.argv[1:] == ['ls-remote', '--tags', '--refs', 'origin', 'refs/tags/v*'], sys.argv\n"
            "sys.stdout.write(os.environ.get('TAGS', ''))\n"
            "sys.exit(int(os.environ.get('GIT_EXIT', '0')))\n"
        )
        git.chmod(0o700)
        self.output = self.root / "output"
        self.env = dict(
            os.environ, PATH=str(bin_path) + os.pathsep + os.environ["PATH"], GITHUB_OUTPUT=str(self.output)
        )
        self.script = step_run(jobs(text("mobile.yml"))["signed-ipa"], "Resolve marketing version")

    def resolve(self, **env):
        result = subprocess.run(
            ["bash", "--noprofile", "--norc", "-c", self.script],
            cwd=self.root,
            env=dict(self.env, **env),
            text=True,
            capture_output=True,
            check=False,
        )
        version = self.output.read_text().strip() if self.output.exists() else ""
        return result.returncode, version, result.stdout + result.stderr

    def test_input_wins(self):
        self.assertEqual((0, "version=0.4.0"), self.resolve(MARKETING_VERSION_INPUT="0.4.0", GIT_EXIT="9")[:2])

    def test_invalid_input_fails(self):
        code, version, out = self.resolve(MARKETING_VERSION_INPUT="1.2")
        self.assertEqual((1, ""), (code, version))
        self.assertIn("::error::marketing_version", out)

    def test_highest_semver_tag_without_input(self):
        tags = "".join(f"{'a' * 40}\trefs/tags/{tag}\n" for tag in ("v0.9.0", "v0.10.0", "v1.0.0-rc1", "vx"))
        self.assertEqual((0, "version=0.10.0"), self.resolve(MARKETING_VERSION_INPUT="", TAGS=tags)[:2])

    def test_pubspec_without_tags(self):
        self.assertEqual((0, "version=0.1.0"), self.resolve(MARKETING_VERSION_INPUT="")[:2])

    def test_tag_query_failure_fails(self):
        code, version, _ = self.resolve(MARKETING_VERSION_INPUT="", GIT_EXIT="128")
        self.assertEqual((128, ""), (code, version))


if __name__ == "__main__":
    unittest.main()
