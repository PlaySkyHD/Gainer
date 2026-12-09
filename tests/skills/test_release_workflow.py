"""Structure of release.yml and the reusable deploy.yml/mobile.yml, read as text without PyYAML."""
import json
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


READ_CONTENTS_AND_ACTIONS = {"contents": "read", "actions": "read"}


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
        self.assertEqual(["validate", "backend", "ios", "testflight-notes", "testflight-external", "publish"],
                         list(self.jobs))
        self.assertNotIn("needs:", self.jobs["validate"])
        self.assertIn("    needs: validate\n", self.jobs["backend"])
        self.assertIn("    needs: [validate, backend]\n", self.jobs["ios"])
        self.assertIn("    needs: [validate, backend, ios]\n", self.jobs["publish"])

    def test_only_validate_and_publish_write_contents(self):
        writers = [name for name, job in self.jobs.items() if (permissions(job) or {}).get("contents") == "write"]
        self.assertEqual(["validate", "publish"], writers)
        self.assertEqual({"contents": "read", "packages": "write"}, permissions(self.jobs["backend"]))
        self.assertEqual(READ_CONTENTS_AND_ACTIONS, permissions(self.jobs["ios"]))
        self.assertEqual({"contents": "read"}, permissions(self.jobs["testflight-notes"]))
        self.assertEqual({"contents": "read"}, permissions(self.jobs["testflight-external"]))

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

    def test_validate_exposes_app_notes(self):
        validate = self.jobs["validate"]
        self.assertIn("      app_notes: ${{ steps.guard.outputs.app_notes }}\n", validate)
        self.assertIn("      has_app_notes: ${{ steps.guard.outputs.has_app_notes }}\n", validate)
        self.assertIn("      release_notes: ${{ needs.validate.outputs.app_notes }}\n", self.jobs["ios"])

    def test_testflight_notes_job(self):
        job = self.jobs["testflight-notes"]
        self.assertIn("    needs: [validate, ios]\n", job)
        self.assertIn("    if: ${{ needs.validate.outputs.has_app_notes == 'true' }}\n", job)
        self.assertIn("    environment: ios-beta\n", job)
        self.assertIn("    runs-on: ubuntu-latest\n", job)
        self.assertIn("    timeout-minutes: 60\n", job)
        self.assertIn("          ref: main\n          fetch-depth: 1\n", job)
        self.assertIn("      APP_BUILD_NUMBER: ${{ needs.ios.outputs.build_number }}\n".replace("      ", "          ", 1), job)
        self.assertIn("        run: python3 scripts/testflight_whats_new.py\n", job)

    def test_publish_does_not_wait_for_testflight_notes(self):
        self.assertNotIn("testflight-notes", self.jobs["publish"])

    def test_testflight_external_job_follows_notes_and_never_blocks_publish(self):
        # #652: every release build reaches the external group, also without app notes.
        job = self.jobs["testflight-external"]
        self.assertIn("    needs: [validate, ios, testflight-notes]\n", job)
        self.assertIn("    if: ${{ always() && needs.ios.result == 'success' }}\n", job)
        self.assertIn("    environment: ios-beta\n", job)
        self.assertIn("    runs-on: ubuntu-latest\n", job)
        self.assertIn("    timeout-minutes: 60\n", job)
        self.assertIn("          ref: main\n          fetch-depth: 1\n", job)
        self.assertIn("          TESTFLIGHT_EXTERNAL_GROUP: ${{ vars.TESTFLIGHT_EXTERNAL_GROUP }}\n", job)
        self.assertIn("          APP_MARKETING_VERSION: ${{ needs.validate.outputs.marketing_version }}\n", job)
        self.assertIn("          APP_BUILD_NUMBER: ${{ needs.ios.outputs.build_number }}\n", job)
        self.assertIn('        run: python3 scripts/testflight_refresh.py assign --version "$APP_MARKETING_VERSION" '
                      '--build-number "$APP_BUILD_NUMBER"\n', job)
        self.assertNotIn("testflight-external", self.jobs["publish"])
        for line in job.splitlines():
            if "secrets." in line:
                self.assertRegex(line, r"^          [A-Z_]+: \$\{\{ secrets\.[A-Z_]+ \}\}$")

    def test_secrets_and_notes_only_in_env(self):
        for name, job in self.jobs.items():
            for run in re.findall(r"(?ms)^        run: (.*?)(?=^      - name:|\Z)", job):
                self.assertNotIn("${{", run, name)

    def test_publish_uses_guard_publish_mode(self):
        self.assertIn("--publish --release-id", self.jobs["publish"])


class ReusableWorkflowTests(unittest.TestCase):
    def test_deploy_is_callable_with_ref(self):
        triggers = section(text("deploy.yml"), "\non:\n", "\npermissions:")
        call = triggers.split("  workflow_call:\n", 1)[1]
        self.assertIn("      ref:\n", call)
        self.assertIn("        required: true\n", call)
        self.assertIn("  workflow_dispatch:\n", triggers)

    def test_manual_deploy_compares_with_latest_release(self):
        resolve = jobs(text("deploy.yml"))["resolve-ref"]
        step = resolve.split("      - name: Compare with the latest release\n", 1)[1].split("\n      - name:", 1)[0]
        self.assertIn("if: ${{ contains(github.workflow_ref, '/.github/workflows/deploy.yml@') }}", step)
        self.assertIn("continue-on-error: true", step)
        self.assertIn("SHA: ${{ steps.revision.outputs.sha }}", step)
        self.assertIn('python3 scripts/deploy_release_hint.py --repo "$REPOSITORY" --sha "$SHA" >> "$GITHUB_STEP_SUMMARY"', step)
        self.assertLess(resolve.index("name: Resolve and validate requested commit"), resolve.index("name: Compare with the latest release"))

    def test_mobile_is_callable_with_dispatch_input_names(self):
        triggers = section(text("mobile.yml"), "\non:\n", "\npermissions:")
        dispatch = section(triggers, "  workflow_dispatch:\n", "  workflow_call:\n")
        call = triggers.split("  workflow_call:\n", 1)[1]
        for name in ("build_signed_ipa", "upload_testflight", "build_number", "marketing_version"):
            self.assertIn(f"      {name}:\n", dispatch)
            self.assertIn(f"      {name}:\n", call)
        # Only the release call passes notes; manual runs bundle the checked-in {}.
        self.assertIn("      release_notes:\n", call)
        self.assertNotIn("release_notes", dispatch)
        # A manual run cannot name a commit: only the release call passes its validated SHA.
        self.assertIn("      ref:\n", call)
        self.assertNotIn("      ref:\n", dispatch)

    def test_mobile_concurrency_separates_callers(self):
        self.assertRegex(text("mobile.yml"), r"\nconcurrency:\n  group: mobile-\$\{\{ github\.workflow \}\}-")

    def test_gate_jobs_and_signed_ipa_check_out_requested_ref_after_main_guard(self):
        mobile = jobs(text("mobile.yml"))
        for name in ("flutter-checks", "flutter-tests", "ios-build", "ios-simulator", "signed-ipa"):
            checkout = mobile[name].split("uses: actions/checkout@", 1)[1].split("\n      - name:", 1)[0]
            self.assertIn("ref: ${{ inputs.ref }}", checkout, name)
            steps = re.findall(r"(?m)^      - name: (.+)$", mobile[name])
            self.assertEqual(["Require the requested commit on main", "Check out repository"], steps[:2], name)
        self.assertEqual(["ios-build", "ios-simulator", "flutter-checks", "flutter-tests"],
                         re.search(r"needs: \[([^\]]+)\]", mobile["signed-ipa"]).group(1).split(", "))
        self.assertIn('--is-ancestor "$(git rev-parse HEAD)" FETCH_HEAD', mobile["signed-ipa"])


    def test_xctest_job_reads_the_build_job_and_its_artifact(self):
        mobile = jobs(text("mobile.yml"))
        self.assertEqual(READ_CONTENTS_AND_ACTIONS, permissions(mobile["ios-simulator"]))
        self.assertIn("          retention-days: 3\n", mobile["ios-build"])

    def test_mobile_returns_build_number_of_signed_ipa(self):
        source = text("mobile.yml")
        call = section(source, "\n  workflow_call:\n", "\npermissions:")
        self.assertIn("    outputs:\n      build_number:\n", call)
        self.assertIn("value: ${{ jobs.signed-ipa.outputs.build_number }}", call)
        self.assertIn("    outputs:\n      build_number: ${{ steps.build-version.outputs.build_number }}\n",
                      jobs(source)["signed-ipa"])

    def test_release_notes_bundled_before_build_and_only_via_env(self):
        signed = jobs(text("mobile.yml"))["signed-ipa"]
        steps = re.findall(r"(?m)^      - name: (.+)$", signed)
        self.assertEqual(steps.index("Build and export signed IPA") - 1, steps.index("Bundle release notes"))
        step = signed.split("      - name: Bundle release notes\n", 1)[1].split("\n      - name:", 1)[0]
        self.assertIn("        if: ${{ inputs.release_notes }}\n", step)
        self.assertIn("          RELEASE_NOTES: ${{ inputs.release_notes }}\n", step)
        self.assertNotIn("${{", step.split("        run: |\n", 1)[1])
        self.assertNotIn("${{ inputs.release_notes }}", step_run(jobs(text("mobile.yml"))["signed-ipa"],
                                                                 "Build and export signed IPA"))

    def test_checked_in_asset_is_empty_and_bundled(self):
        mobile = ROOT / "apps/mobile"
        self.assertEqual("{}", (mobile / "assets/release_notes/release_notes.json").read_text().strip())
        self.assertIn("    - assets/release_notes/\n", (mobile / "pubspec.yaml").read_text())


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
        result = subprocess.run(["bash", "--noprofile", "--norc", "-c", self.script], cwd=self.root, text=True,
                                capture_output=True,
                                env=dict(os.environ, RELEASE_NOTES=notes, APP_MARKETING_VERSION=version))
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


class ReleaseRecoveryDocsTests(unittest.TestCase):
    """Skill release and the runbook name the same two recovery paths before publish."""

    RERUN = "gh run rerun <run-id> --failed"

    def test_skill_step_7_reruns_runner_failures_and_dispatches_after_fix(self):
        step = section((ROOT / ".agents/skills/release/SKILL.md").read_text(), "\n7. ", "\n8. ")
        self.assertIn(self.RERUN, step)
        self.assertIn("erneuter Dispatch mit denselben Werten", step.split(self.RERUN, 1)[1])
        self.assertIn("neuen `targetSha`", step)

    def test_runbook_publish_paragraph_names_both_paths(self):
        runbook = (ROOT / "deploy/RUNBOOK.md").read_text()
        paragraph = runbook.split("`publish` creates the tag", 1)[1].split("\n\n", 1)[0]
        self.assertIn("dispatch `Release` again with the same version and SHA", paragraph)
        self.assertIn(self.RERUN, paragraph)
        self.assertIn("a fix in the released code needs a new commit", paragraph)


if __name__ == "__main__":
    unittest.main()
