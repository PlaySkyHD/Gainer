"""Structure of testflight-refresh.yml and the mobile.yml upload conditions (#635, #652), read as text."""
from pathlib import Path
import re
import sys
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(Path(__file__).resolve().parent))
from test_release_workflow import READ_CONTENTS_AND_ACTIONS, jobs, permissions, section, text  # noqa: E402

SECRET_IN_ENV = r"^          [A-Z_]+: \$\{\{ secrets\.[A-Z_]+ \}\}$"
JOB_IF = r"(?m)^    if: \$\{\{ (.*) \}\}$"
UPLOAD_EVENTS = "(github.event_name == 'workflow_dispatch' || github.event_name == 'schedule')"


class RefreshWorkflowTests(unittest.TestCase):
    def setUp(self):
        self.source = text("testflight-refresh.yml")
        self.jobs = jobs(self.source)

    def test_weekly_cron_and_dry_run_dispatch(self):
        triggers = section(self.source, "\non:\n", "\npermissions:")
        self.assertEqual(["schedule", "workflow_dispatch"], re.findall(r"(?m)^  ([a-z_]+):", triggers))
        self.assertIn('    - cron: "23 5 * * 1"\n', triggers)
        dry_run = triggers.split("      dry_run:\n", 1)[1]
        self.assertIn("        type: boolean\n", dry_run)
        self.assertIn("        default: true\n", dry_run)

    def test_read_only_token_and_serial_concurrency(self):
        self.assertIn("\npermissions:\n  contents: read\n", self.source)
        self.assertIn("\nconcurrency:\n  group: testflight-refresh\n  cancel-in-progress: false\n", self.source)

    def test_job_order_and_timeouts(self):
        self.assertEqual(["decide", "upload", "distribute"], list(self.jobs))
        self.assertIn("    needs: decide\n", self.jobs["upload"])
        self.assertIn("    needs: [decide, upload]\n", self.jobs["distribute"])
        for name in ("decide", "distribute"):
            self.assertRegex(self.jobs[name], r"(?m)^    timeout-minutes: \d+$")
            self.assertIn("    environment: ios-beta\n", self.jobs[name])

    def test_upload_lets_the_xctest_job_read_this_run(self):
        self.assertEqual(READ_CONTENTS_AND_ACTIONS, permissions(self.jobs["upload"]))

    def test_actions_are_pinned_and_checkout_is_main(self):
        for uses in re.findall(r"(?m)^\s+uses: (\S+)", self.source):
            if not uses.startswith("./"):
                self.assertRegex(uses, r"@[0-9a-f]{40}$")
        self.assertEqual(2, self.source.count("          ref: main\n"))

    def test_decide_maps_events_to_modes(self):
        decide = self.jobs["decide"]
        self.assertIn("python3 scripts/testflight_refresh.py decide --mode \"$mode\"", decide)
        self.assertIn("DRY_RUN: ${{ inputs.dry_run }}", decide)
        self.assertIn("\"$EVENT_NAME\" == 'workflow_dispatch' && \"$DRY_RUN\" == 'false'", decide)
        self.assertIn("mode=dry-run", decide)

    def test_upload_only_when_due_and_not_a_dry_run(self):
        upload = self.jobs["upload"]
        condition = re.search(JOB_IF, upload).group(1)
        self.assertEqual("needs.decide.outputs.upload == 'true' && github.ref == 'refs/heads/main' && "
                         "(github.event_name == 'schedule' || (github.event_name == 'workflow_dispatch' && "
                         "inputs.dry_run == false))", condition)
        self.assertIn("    uses: ./.github/workflows/mobile.yml\n", upload)
        self.assertIn("    secrets: inherit\n", upload)
        self.assertIn("      upload_testflight: true\n", upload)
        self.assertIn("      build_number: ${{ needs.decide.outputs.build_number }}\n", upload)
        self.assertIn("      ref: ${{ github.sha }}\n", upload)
        self.assertNotIn("marketing_version", upload)

    def test_distribute_uses_uploaded_build(self):
        distribute = self.jobs["distribute"]
        self.assertIn("APP_BUILD_NUMBER: ${{ needs.upload.outputs.build_number }}", distribute)
        self.assertIn("TESTFLIGHT_EXTERNAL_GROUP: ${{ vars.TESTFLIGHT_EXTERNAL_GROUP }}", distribute)
        self.assertIn("python3 scripts/testflight_refresh.py distribute", distribute)

    def test_secrets_only_in_env(self):
        for line in self.source.splitlines():
            if "secrets." in line:
                self.assertRegex(line, SECRET_IN_ENV)


class MobileUploadConditionTests(unittest.TestCase):
    def setUp(self):
        self.mobile = jobs(text("mobile.yml"))

    def condition(self, job):
        return re.search(JOB_IF, self.mobile[job]).group(1)

    def test_signed_ipa_only_from_dispatch_or_schedule_on_main(self):
        self.assertEqual(f"{UPLOAD_EVENTS} && (inputs.build_signed_ipa || inputs.upload_testflight) && "
                         "github.ref == 'refs/heads/main'", self.condition("signed-ipa"))

    def test_dispatch_guard_covers_the_same_events_outside_main(self):
        self.assertEqual(f"{UPLOAD_EVENTS} && (inputs.build_signed_ipa || inputs.upload_testflight) && "
                         "github.ref != 'refs/heads/main'", self.condition("dispatch-guard"))

    def test_push_and_pull_request_never_reach_the_upload(self):
        for job in ("signed-ipa", "dispatch-guard", "testflight-external"):
            self.assertNotIn("push", self.condition(job))
            self.assertNotIn("pull_request", self.condition(job))


class MobileExternalGroupTests(unittest.TestCase):
    """#652: a manual upload reaches the external group; callers and push/PR never do here."""

    def setUp(self):
        self.source = text("mobile.yml")
        self.mobile = jobs(self.source)
        self.job = self.mobile["testflight-external"]
        triggers = section(self.source, "\non:\n", "\npermissions:")
        self.dispatch = section(triggers, "  workflow_dispatch:\n", "  workflow_call:\n")
        self.call = triggers.split("  workflow_call:\n", 1)[1]

    def default(self, block):
        body = block.split("      distribute_external:\n", 1)[1]
        lines = []
        for line in body.splitlines():
            if not line.startswith("        "):
                break
            lines.append(line)
        self.assertIn("        type: boolean", lines)
        return next(line.split(": ", 1)[1] for line in lines if line.startswith("        default:"))

    def test_input_defaults(self):
        self.assertEqual("true", self.default(self.dispatch))
        self.assertEqual("false", self.default(self.call))
        self.assertIn("Add the uploaded build to TESTFLIGHT_EXTERNAL_GROUP and submit it for beta review",
                      self.dispatch)

    def test_signed_ipa_exposes_marketing_version(self):
        self.assertIn("    outputs:\n      build_number: ${{ steps.build-version.outputs.build_number }}\n"
                      "      marketing_version: ${{ steps.build-version.outputs.marketing_version }}\n",
                      self.mobile["signed-ipa"])

    def test_condition_only_manual_upload_on_main(self):
        condition = re.search(JOB_IF, self.job).group(1)
        self.assertEqual("github.event_name == 'workflow_dispatch' && inputs.upload_testflight && "
                         "inputs.distribute_external && github.ref == 'refs/heads/main' && "
                         "needs.signed-ipa.result == 'success'", condition)
        self.assertIn("    needs: signed-ipa\n", self.job)

    def test_callers_do_not_set_the_input(self):
        # Release and refresh assign in their own jobs; the call default false keeps this job off.
        for name in ("release.yml", "testflight-refresh.yml"):
            self.assertNotIn("distribute_external", text(name), name)

    def test_job_settings_and_assign_call(self):
        for needle in ("    runs-on: ubuntu-latest\n", "    timeout-minutes: 60\n", "    environment: ios-beta\n",
                       "    permissions:\n      contents: read\n", "          ref: main\n          fetch-depth: 1\n",
                       "          TESTFLIGHT_EXTERNAL_GROUP: ${{ vars.TESTFLIGHT_EXTERNAL_GROUP }}\n",
                       "          APP_MARKETING_VERSION: ${{ needs.signed-ipa.outputs.marketing_version }}\n",
                       "          APP_BUILD_NUMBER: ${{ needs.signed-ipa.outputs.build_number }}\n",
                       'python3 scripts/testflight_refresh.py assign --version "$APP_MARKETING_VERSION" '
                       '--build-number "$APP_BUILD_NUMBER"\n'):
            self.assertIn(needle, self.job)

    def test_secrets_only_in_env_and_actions_pinned(self):
        for line in self.job.splitlines():
            if "secrets." in line:
                self.assertRegex(line, SECRET_IN_ENV)
        for uses in re.findall(r"(?m)^\s+uses: (\S+)", self.job):
            self.assertRegex(uses, r"@[0-9a-f]{40}$")


class RunbookTests(unittest.TestCase):
    def test_runbook_documents_the_refresh_after_release(self):
        runbook = (ROOT / "deploy/RUNBOOK.md").read_text(encoding="utf-8")
        release = runbook.index("\n### Release\n")
        refresh = runbook.index("\n### Automatic TestFlight refresh\n")
        self.assertLess(release, refresh)
        body = runbook[refresh:].split("\n### ", 2)[1]
        for needle in ("23 5 * * 1", "60 days", "TESTFLIGHT_EXTERNAL_GROUP", "dry_run", "Disable workflow",
                       "60 days without repository activity", "Enable workflow", "build number"):
            self.assertIn(needle, body)

    def test_runbook_has_no_manual_group_step_after_uploads(self):
        # #652: release and manual uploads assign the external group themselves.
        runbook = (ROOT / "deploy/RUNBOOK.md").read_text(encoding="utf-8")
        release = runbook.split("\n### Release\n", 1)[1].split("\n### ", 1)[0]
        self.assertIn("testflight-external", release)
        self.assertIn("distribute_external", runbook)
        self.assertNotIn("add it there by hand", runbook)


if __name__ == "__main__":
    unittest.main()
