"""Structure of release.yml and the reusable deploy.yml/mobile.yml, read as text without PyYAML."""
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
WORKFLOWS = ROOT / ".github/workflows"


def text(name):
    return (WORKFLOWS / name).read_text()


def section(source, start, end):
    return source.split(start, 1)[1].split(end, 1)[0]


def jobs(source):
    body = source.split("\njobs:\n", 1)[1]
    names = re.findall(r"(?m)^  ([a-z][a-z0-9-]*):\n", body)
    blocks = re.split(r"(?m)^  [a-z][a-z0-9-]*:\n", body)[1:]
    return dict(zip(names, blocks))


def step_run(job, step_name):
    step = job.split(f"      - name: {step_name}\n", 1)[1].split("\n      - name:", 1)[0]
    block = step.split("        run: |\n", 1)[1]
    return "\n".join(line[10:] for line in block.splitlines())


def permissions(job):
    match = re.search(r"(?m)^    permissions:\n((?:      .*\n)+)", job)
    return dict(re.findall(r"(?m)^      ([a-z-]+): ([a-z]+)$", match.group(1))) if match else None


class ReleaseWorkflowTests(unittest.TestCase):
    def setUp(self):
        self.source = text("release.yml")
        self.jobs = jobs(self.source)

    def test_only_manual_dispatch_with_version_and_sha(self):
        triggers = section(self.source, "\non:\n", "\npermissions:")
        self.assertEqual(["workflow_dispatch"], re.findall(r"(?m)^  ([a-z_]+):", triggers))
        self.assertIn("      version:", triggers)
        self.assertIn("      sha:", triggers)

    def test_default_read_and_serial_concurrency(self):
        self.assertIn("\npermissions:\n  contents: read\n", self.source)
        self.assertIn("\nconcurrency:\n  group: release\n  cancel-in-progress: false\n", self.source)

    def test_job_order(self):
        self.assertEqual(["validate", "backend", "ios", "publish"], list(self.jobs))
        self.assertNotIn("needs:", self.jobs["validate"])
        self.assertIn("    needs: validate\n", self.jobs["backend"])
        self.assertIn("    needs: [validate, backend]\n", self.jobs["ios"])
        self.assertIn("    needs: [validate, backend, ios]\n", self.jobs["publish"])

    def test_only_validate_and_publish_write_contents(self):
        writers = [name for name, job in self.jobs.items() if (permissions(job) or {}).get("contents") == "write"]
        self.assertEqual(["validate", "publish"], writers)
        self.assertEqual({"contents": "read", "packages": "write"}, permissions(self.jobs["backend"]))
        self.assertEqual({"contents": "read"}, permissions(self.jobs["ios"]))

    def test_validate_requires_main_and_runs_guard(self):
        validate = self.jobs["validate"]
        self.assertNotIn("    if:", validate)
        self.assertIn("'refs/heads/main'", validate)
        self.assertIn("git merge-base --is-ancestor", validate)
        self.assertIn("python3 scripts/release_guard.py --repo", validate)

    def test_backend_calls_production_deploy_with_validated_sha(self):
        backend = self.jobs["backend"]
        self.assertIn("    uses: ./.github/workflows/deploy.yml\n", backend)
        self.assertIn("      ref: ${{ needs.validate.outputs.sha }}\n", backend)
        self.assertIn("    secrets: inherit\n", backend)
        self.assertNotIn("environment:", backend)

    def test_ios_uploads_with_release_version_and_sha(self):
        ios = self.jobs["ios"]
        self.assertIn("    uses: ./.github/workflows/mobile.yml\n", ios)
        self.assertIn("      upload_testflight: true\n", ios)
        self.assertIn("      marketing_version: ${{ needs.validate.outputs.marketing_version }}\n", ios)
        self.assertIn("      ref: ${{ needs.validate.outputs.sha }}\n", ios)
        self.assertNotIn("build_number", ios)
        self.assertNotIn("environment:", ios)

    def test_publish_uses_guard_publish_mode(self):
        self.assertIn("--publish --release-id", self.jobs["publish"])


class ReusableWorkflowTests(unittest.TestCase):
    def test_deploy_is_callable_with_ref(self):
        triggers = section(text("deploy.yml"), "\non:\n", "\npermissions:")
        call = triggers.split("  workflow_call:\n", 1)[1]
        self.assertIn("      ref:\n", call)
        self.assertIn("        required: true\n", call)
        self.assertIn("  workflow_dispatch:\n", triggers)

    def test_mobile_is_callable_with_dispatch_input_names(self):
        triggers = section(text("mobile.yml"), "\non:\n", "\npermissions:")
        dispatch = section(triggers, "  workflow_dispatch:\n", "  workflow_call:\n")
        call = triggers.split("  workflow_call:\n", 1)[1]
        for name in ("build_signed_ipa", "upload_testflight", "build_number", "marketing_version"):
            self.assertIn(f"      {name}:\n", dispatch)
            self.assertIn(f"      {name}:\n", call)
        # A manual run cannot name a commit: only the release call passes its validated SHA.
        self.assertIn("      ref:\n", call)
        self.assertNotIn("      ref:\n", dispatch)

    def test_mobile_concurrency_separates_callers(self):
        self.assertRegex(text("mobile.yml"), r"\nconcurrency:\n  group: mobile-\$\{\{ github\.workflow \}\}-")

    def test_gate_jobs_and_signed_ipa_check_out_requested_ref_after_main_guard(self):
        mobile = jobs(text("mobile.yml"))
        for name in ("flutter-checks", "flutter-tests", "ios-simulator", "signed-ipa"):
            checkout = mobile[name].split("uses: actions/checkout@", 1)[1].split("\n      - name:", 1)[0]
            self.assertIn("ref: ${{ inputs.ref }}", checkout, name)
            steps = re.findall(r"(?m)^      - name: (.+)$", mobile[name])
            self.assertEqual(["Require the requested commit on main", "Check out repository"], steps[:2], name)
        self.assertEqual(["ios-simulator", "flutter-checks", "flutter-tests"],
                         re.search(r"needs: \[([^\]]+)\]", mobile["signed-ipa"]).group(1).split(", "))
        self.assertIn('--is-ancestor "$(git rev-parse HEAD)" FETCH_HEAD', mobile["signed-ipa"])


class RefGuardStepTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        root = Path(self.temp.name)
        gh = root / "gh"
        gh.write_text(f"#!{sys.executable}\nimport os, sys\n"
                      "assert sys.argv[1:3] == ['api', 'repos/PlaySkyHD/Gainer/compare/main...' + os.environ['REQUESTED_REF']], sys.argv\n"
                      "print(os.environ['STATUS'])\nsys.exit(int(os.environ.get('GH_EXIT', '0')))\n")
        gh.chmod(0o700)
        self.env = dict(os.environ, PATH=str(root) + os.pathsep + os.environ["PATH"], GITHUB_REPOSITORY="PlaySkyHD/Gainer")
        self.script = step_run(jobs(text("mobile.yml"))["flutter-checks"], "Require the requested commit on main")

    def guard(self, ref, status="behind", gh_exit="0"):
        return subprocess.run(["bash", "--noprofile", "--norc", "-c", self.script], text=True, capture_output=True,
                              env=dict(self.env, REQUESTED_REF=ref, STATUS=status, GH_EXIT=gh_exit)).returncode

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
        git.write_text(f"#!{sys.executable}\nimport os, sys\n"
                       "assert sys.argv[1:] == ['ls-remote', '--tags', '--refs', 'origin', 'refs/tags/v*'], sys.argv\n"
                       "sys.stdout.write(os.environ.get('TAGS', ''))\n"
                       "sys.exit(int(os.environ.get('GIT_EXIT', '0')))\n")
        git.chmod(0o700)
        self.output = self.root / "output"
        self.env = dict(os.environ, PATH=str(bin_path) + os.pathsep + os.environ["PATH"], GITHUB_OUTPUT=str(self.output))
        self.script = step_run(jobs(text("mobile.yml"))["signed-ipa"], "Resolve marketing version")

    def resolve(self, **env):
        result = subprocess.run(["bash", "--noprofile", "--norc", "-c", self.script], cwd=self.root,
                                env=dict(self.env, **env), text=True, capture_output=True)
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
