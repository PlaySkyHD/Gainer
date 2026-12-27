#!/usr/bin/env python3
"""Watch one pull request until it is ready to merge or needs action.

  scripts/pr_wait.py <pr> [--once] [--since <UTC time>] [--timeout <minutes>]
                     [--interval <seconds>] [--repo <owner/name>]

Reads every check on the PR head (CI and Sonar), the Sonar quality gate with
its open issues and hotspots for exactly that head, mergeability (conflicts,
behind, draft), change requests, and comments from people and review bots.
A workflow that runs on every PR (PULL_REQUEST_WORKFLOWS) but has no
pull_request run on the head keeps the PR pending: within 5 minutes of its
creation as a wait, later with the repair from create-pull-request.
A running check or unfinished suite of Gitar's app never keeps the PR pending;
a running one is info, a failed one is action.

--once prints one report. Without it, the script polls until the PR is ready,
merged, or needs action, and prints the report once at the end, so a
background run wakes the agent once.

--timeout bounds the waiting, not each read: no pause runs past the deadline,
so the last pause is cut to the time left. The snapshot read after that pause,
or one still running when the deadline passes, is the last attempt: pending
ends with 3, a read error with 2, a fresh ready or action keeps 0 or 1. That
closing read can take as long as its GitHub and Sonar calls need, so a wait
may end somewhat after --timeout.

Comments count when they were written or last edited after --since. The
default is the head commit's time with --once and the start time while
waiting. A review bot comment that still shows its progress spinner is
pending, not action: the bot writes its result into it later. The merge never
waits for Gitar, so a spinner in its top-level comment is info, unless a
section below the spinner shows an open finding or is unknown: then it is
action. After a fix push the spinner may still stand above the old finding;
once that is fixed or judged at the new head, recheck with the named --since
instead of waiting for Gitar. A finished top-level gitar-bot[bot] comment whose
every section is known and harmless (a CI analysis while no check failed, an
approval without open findings, its verification and options boilerplate,
including dependencies it lists as not checked, and its usage and trial
notices) is info, not action. So is one that holds only its free plan or
monthly review limit notice and such boilerplate; that notice is no review. The
report names the --since value that hides the comments it lists as action, so a
recheck after handling them wakes only on new comments or new edits.

Exit codes: 0 ready or merged, 1 action needed, 2 bad input or GitHub not
readable, 3 still pending (with --once, or when --timeout ends the wait).
"""

import argparse
import importlib.util
import json
import re
import subprocess
import sys
import time
from dataclasses import dataclass, field
from datetime import UTC, datetime
from html.parser import HTMLParser
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DEFAULT_REPO = "PlaySkyHD/Gainer"
# The ci.yml job that ends in each Sonar analysis. A skipped job analyses nothing: no token or no change.
SONAR_JOBS = {
    "playskyhd_gainer_backend": "Backend build and test",
    "playskyhd_gainer_app": "Mobile / App analysis",
}
SONAR_CHECK = "[{key}] SonarCloud Code Analysis"
# Jobs each Sonar job needs, directly or through its caller, as starts of their check names. When one of them does
# not succeed, GitHub skips the Sonar job, which says nothing about whether the project is affected.
SONAR_NEEDS = {
    "playskyhd_gainer_backend": ("Changed areas",),
    "playskyhd_gainer_app": ("Changed areas", "Mobile / Flutter tests (shard "),
}
# ci.yml, job backend: the job also runs without the Sonar token (fork and Dependabot pull requests) and then skips
# this step, so a running job alone does not mean an analysis will come.
SONAR_BEGIN_STEP = "Begin SonarQube Cloud analysis"
ISSUE_LINKAGE_WORKFLOW = ".github/workflows/issue-linkage.yml"
ISSUE_LINKAGE_CHECK = "Issue linkage"
# Workflows whose pull_request trigger has no paths filter: each PR head against main gets one run of every one
# (test_pr_wait checks this list).
PULL_REQUEST_WORKFLOWS = (".github/workflows/ci.yml", ISSUE_LINKAGE_WORKFLOW)
PULL_REQUEST_EVENT = "pull_request"
PULL_REQUEST_BASE = "main"
# GitHub may create the runs of a new PR minutes late; until then missing runs are waited for, not repaired.
NEW_PR_SECONDS = 5 * 60
FAILED = frozenset({"failure", "timed_out", "cancelled", "action_required", "startup_failure", "stale"})
COMPLETED = "completed"
CHANGES_REQUESTED = "CHANGES_REQUESTED"
# Sonar's summary comment is covered by the Sonar API, Actions by the checks.
QUIET_BOTS = ("sonarqubecloud", "github-actions")
# Review bots that post a placeholder first and edit their result into it.
WORKING_MARKERS = ("gitar-spin.svg",)
# Gitar's summary comment: known <details> sections that may need no action (see gitar_reason).
GITAR_BOT = "gitar-bot[bot]"
# The app slug of its check runs and suites; the merge never waits for them.
GITAR_APP = "gitar-bot"
APPROVED_BADGE = "✅ Approved"
CLOSED_MARK = "✅"
# Gitar's newer summary prefix for a resolved finding (#1045), exact case and space.
CLOSED_PREFIX = "Closed: "
RISK_SUFFIX = " risk"
FINDINGS_COUNTER = re.compile(r"(\d+) closed / (\d+) findings")
# "genehmigt" or "freigegeben", alone or as a clause about the change, before or after the German core (#854, #1240).
GERMAN_APPROVAL = r"(?:(?:die änderung|der pr|der change|der review) (?:ist|wurde) )?(?:genehmigt|freigegeben)"
# Before adding a text, list every unrecognized one: python3 scripts/gitar_unrecognized.py
# The closing formula of a clean review, as its own sentence or paragraph or as the last ", and" clause (#782).
# A sentence or paragraph must start with a capital N, K, E, G, A, D or F (English and German formulas, #854);
# any qualifier or further text keeps the comment as action.
CLEAN_REVIEW = re.compile(
    r"(?:^|(?:\.\s+|\n[ \t]*\n)(?=(?-i:[NKEGADF]))|, and )"
    r"(?:(?:approved; )?no (?:open )?(?:issues|findings) (?:were )?found|no open findings; approved"
    r"|(?:approved(?:;| with) )?no open findings"
    rf"|(?:{GERMAN_APPROVAL}; )?(?:keine offenen (?:befunde|findings|punkte|probleme)(?: gefunden)?"
    r"|es wurden keine (?:offenen )?(?:befunde|findings|punkte|probleme) (?:festgestellt|gefunden))"
    rf"(?:; {GERMAN_APPROVAL})?)\.$",
    re.IGNORECASE,
)
NEUTRAL_VERIFICATION = frozenset({"No rules evaluated", "Not enabled"})
VERIFICATION_PARTS = frozenset({"Functional validation", "Auto-approval"})
VERIFICATION_LINES = frozenset(
    {
        "Rules No rules evaluated",
        "For more verification details, comment `gitar display:verbose`.",
        "[Set up](https://docs.gitar.ai/features/functional-validation)",
        "[Set up](https://docs.gitar.ai/features/code-review/auto-approve)",
    }
)
# Verification may list dependencies Gitar checked none of, or all of without an advisory (#891);
# these forms count only inside its Dependencies block.
DEPENDENCIES_PART = "Dependencies"
UNCHECKED_DEPENDENCY = "Not checked"
CLEAN_DEPENDENCY = "No advisories"
CLEAN_DEPENDENCIES = "No known advisories"
DEPENDENCY_COUNTER = re.compile(r"(\d+)/(\d+) checked", re.ASCII)
PARENT_DEPENDENCY_COUNTER = re.compile(r"Dependencies (\d+)/(\d+) checked", re.ASCII)
DEPENDENCY_LINE = {
    UNCHECKED_DEPENDENCY: re.compile(r"⬜ `([^\s`]+)` Not checked"),
    CLEAN_DEPENDENCY: re.compile(r"✅ `([^\s`]+)` No advisories"),
}
MORE_DEPENDENCIES = re.compile(r"\d+ more dependencies", re.ASCII)
GITAR_BOILERPLATE = frozenset(
    {
        "> [!TIP]",
        "> Comment Gitar fix CI or enable auto-apply: gitar auto-apply:on",
        "Was this helpful? React with 👍 / 👎 | [Gitar](https://gitar.ai)",
        "Was this helpful? React with 👍 / 👎 | Powered by [Gitar](https://gitar.ai) — free for open source",
        "[Gitar](https://gitar.ai)",
        "> [!NOTE]",
        "> [!IMPORTANT]",
        "---",
    }
)
# Before adding a text, list every unrecognized one: python3 scripts/gitar_unrecognized.py
# Usage and trial notices Gitar puts outside its blocks; only the date, day count and link parameters vary.
GITAR_NOTICES = (
    re.compile(
        r"> This author is opening PRs at a high volume, so reviews run on a faster model until the pace drops, "
        r"or by \*\*[A-Z][a-z]+ \d{1,2}\*\* at the latest\.",
        re.ASCII,
    ),
    re.compile(
        r"> Your trial ends in \d+ days? — \[upgrade now\]\(https://app\.gitar\.ai/upgrade\?[^)\s]*\) "
        r"to keep code review, CI analysis, auto-apply, custom automations, and more\.",
        re.ASCII,
    ),
)
# Notices that explain why Gitar posted no review (#1158); only the link parameters and the date vary.
NO_REVIEW_NOTICES = {
    "free plan notice, no review": re.compile(
        r"> You are using the Gitar free plan\. \[Upgrade\]\(https://app\.gitar\.ai/upgrade\?[^)\s]*\) "
        r"to unlock code review, CI analysis, auto-apply, custom automations, and more\.",
        re.ASCII,
    ),
    "monthly review limit notice, no review": re.compile(
        r"> This author is close to the monthly PR review limit, which resets on \*\*[A-Z][a-z]+ \d{1,2}\*\*\. "
        r"\[Contact sales\]\(mailto:support@gitar\.ai\) for a higher limit\.",
        re.ASCII,
    ),
    "monthly review limit reached, no review": re.compile(
        r"Monthly PR review limit reached for this author, resets [A-Z][a-z]+ \d{1,2}\. "
        r"PRs already reviewed this month keep their reviews\. "
        r"\[Contact sales\]\(mailto:support@gitar\.ai\) for a higher limit\.",
        re.ASCII,
    ),
}
ACTIONS_APP = "github-actions"
# GitHub's code scanning check. While an analysis is missing, its title names only that; new alerts then stand in
# this section of its summary.
CODE_SCANNING_APP = "github-advanced-security"
NEW_ALERTS_HEADING = "### New alerts in code changed by this pull request\n"
ALERT_COUNT = re.compile(r"^ \* (\d+ [a-z]+)$", re.ASCII | re.MULTILINE)
READY, MERGED, ACTION, PENDING = "ready", "merged", "action needed", "pending"
EXIT_CODES = {READY: 0, MERGED: 0, ACTION: 1, PENDING: 3}
READ_ERROR = 2
MAX_FAILED_POLLS = 5
TIME_FORMAT = "%Y-%m-%dT%H:%M:%SZ"
TIME_PATTERN = re.compile(r"\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ")
PR_URL = re.compile(r"https://github\.com/([\w.-]+/[\w.-]+)/pull/(\d+)/?")
REPO_NAME = re.compile(r"[\w.-]+/[\w.-]+")
API_PATH = re.compile(r"user|repos/[\w./?&=+@#%:,-]+")
EACH_AS_JSON = ".[] | tojson"
PER_PAGE = "per_page=100"
READ_FAILURES = (subprocess.CalledProcessError, subprocess.TimeoutExpired, OSError, ValueError, KeyError)


def load_sonar_reader():
    sys.dont_write_bytecode = True  # keep the skill folder free of __pycache__
    path = ROOT / ".agents/skills/read-sonar-issues/scripts/read_sonar.py"
    spec = importlib.util.spec_from_file_location("read_sonar", path)
    if spec is None or spec.loader is None:
        raise ImportError(f"cannot load {path}")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


sonar_reader = load_sonar_reader()


@dataclass
class SonarState:
    analysis: dict | None = None
    gate: dict | None = None
    issues: list = field(default_factory=list)
    hotspots: list = field(default_factory=list)
    error: str | None = None


@dataclass
class Snapshot:
    number: int
    pr: dict
    checks: list = field(default_factory=list)
    suites: list = field(default_factory=list)
    reviews: list = field(default_factory=list)
    comments: list = field(default_factory=list)
    viewer: str = ""
    since: str = ""
    sonar: dict = field(default_factory=dict)
    runs: list = field(default_factory=list)
    behind: int | None = None
    overlap: list = field(default_factory=list)
    read_at: str = ""

    @property
    def head(self):
        return self.pr["head"]["sha"]

    @property
    def base(self):
        return self.pr["base"]["ref"]


@dataclass
class Report:
    blockers: list = field(default_factory=list)
    pending: list = field(default_factory=list)
    info: list = field(default_factory=list)


def log(message):
    print(f"pr_wait: {message}", file=sys.stderr, flush=True)


def gh_api(path, jq=None, paginate=False):
    """The path may carry CLI values of every caller, so only plain API paths reach the gh command line."""
    if not API_PATH.fullmatch(path):
        raise ValueError(f"{path!r} is not an allowed API path")
    args = ["gh", "api", path]
    if paginate:
        args.append("--paginate")
    if jq:
        args += ["--jq", jq]
    return subprocess.run(args, check=True, capture_output=True, text=True, timeout=60).stdout


def gh_items(path, jq=EACH_AS_JSON):
    """Every item of a paginated list. The jq filter emits one JSON value per line."""
    return [json.loads(line) for line in gh_api(path, jq, paginate=True).splitlines() if line.strip()]


def gh_text(path, jq):
    return gh_api(path, jq).strip()


def login_of(item):
    return item["user"]["login"]


def state_of(item):
    return item["state"]


def status_of(item):
    return item.get("status")


def url_of(item):
    return item.get("html_url") or ""


def is_merged(pr):
    return bool(pr.get("merged"))


def is_open(pr):
    return not is_merged(pr) and state_of(pr) == "open"


def read_sonar(key, number, head):
    """The Sonar state of one project, read in full only when its latest analysis is the head."""
    try:
        analysis = sonar_reader.pull_request_analysis(key, number)
        if sonar_reader.analysed_sha(analysis) != head:
            return SonarState(analysis=analysis)
        scope = {"pullRequest": number}
        gate = sonar_reader.request("qualitygates/project_status", dict(scope, projectKey=key))
        issues = sonar_reader.pages("issues/search", dict(scope, componentKeys=key, resolved="false"), "issues")
        hotspots = sonar_reader.pages("hotspots/search", dict(scope, projectKey=key, status="TO_REVIEW"), "hotspots")
    except (OSError, ValueError, KeyError) as error:
        return SonarState(error=str(error))
    return SonarState(analysis, gate["projectStatus"], issues, hotspots)


def expected_sonar(checks, sonar_skipped=None):
    """Sonar projects that analyse this head: their check exists, or their CI job runs or ran without skipping
    its Sonar step (sonar_skipped(check), see skips_sonar)."""
    ran = {check["name"]: check for check in latest_checks(checks) if check.get("conclusion") != "skipped"}
    return sorted(
        key
        for key, job in SONAR_JOBS.items()
        if SONAR_CHECK.format(key=key) in ran or (job in ran and not (sonar_skipped and sonar_skipped(ran[job])))
    )


def skips_sonar(repo, check):
    """The CI job behind this check skipped its Sonar step. Undecided or unreadable counts as not skipped, so the
    PR waits for the analysis rather than passing without it."""
    try:
        steps = gh_items(f"repos/{repo}/actions/jobs/{check['id']}", ".steps[]? | tojson")
    except READ_FAILURES as error:
        log(f"could not read the steps of {check['name']}: {error}")
        return False
    return any(step.get("name") == SONAR_BEGIN_STEP and step.get("conclusion") == "skipped" for step in steps)


def read_base_drift(repo, number, head, base):
    """Commits on the base that the head lacks, and which of this PR's files they touch."""
    try:
        behind = int(gh_text(f"repos/{repo}/compare/{base}...{head}", ".behind_by"))
        if not behind:
            return 0, []
        moved = set(gh_items(f"repos/{repo}/compare/{head}...{base}", ".files[]? | .filename | tojson"))
        own = set(gh_items(f"repos/{repo}/pulls/{number}/files?{PER_PAGE}", ".[] | .filename | tojson"))
    except READ_FAILURES as error:
        log(f"could not compare with {base}: {error}")
        return None, []
    return behind, sorted(moved & own)


def read_runs(base, head):
    """Workflow runs of the head, plus unfinished Issue linkage dispatches: those run on main, not on the head.
    The dispatches count whether or not the head has a pull_request run of issue-linkage.yml (see missing_run_line)."""
    fields = "{id, path, event, status, conclusion} | tojson"
    runs = gh_items(f"{base}/actions/runs?head_sha={head}&{PER_PAGE}", f".workflow_runs[] | {fields}")
    for status in ("queued", "in_progress"):
        runs += gh_items(
            f"{base}/actions/workflows/{Path(ISSUE_LINKAGE_WORKFLOW).name}/runs"
            f"?event=workflow_dispatch&status={status}&per_page=20",
            f".workflow_runs[] | {fields}",
        )
    return runs


def fetch_snapshot(repo, number, since=None):
    read_at = datetime.now(UTC).strftime(TIME_FORMAT)
    snapshot = Snapshot(number, gh_items(f"repos/{repo}/pulls/{number}", "tojson")[0], read_at=read_at)
    if not is_open(snapshot.pr):
        return snapshot
    head = snapshot.head
    base = f"repos/{repo}"
    snapshot.checks = gh_items(f"{base}/commits/{head}/check-runs?{PER_PAGE}", ".check_runs[] | tojson")
    snapshot.suites = gh_items(f"{base}/commits/{head}/check-suites?{PER_PAGE}", ".check_suites[] | tojson")
    snapshot.reviews = gh_items(f"{base}/pulls/{number}/reviews?{PER_PAGE}")
    snapshot.comments = gh_items(f"{base}/issues/{number}/comments?{PER_PAGE}") + gh_items(
        f"{base}/pulls/{number}/comments?{PER_PAGE}"
    )
    snapshot.viewer = gh_text("user", ".login")
    snapshot.since = since or gh_text(f"{base}/commits/{head}", ".commit.committer.date")
    snapshot.runs = read_runs(base, head)
    expected = expected_sonar(snapshot.checks, lambda check: skips_sonar(repo, check))
    snapshot.sonar = {key: read_sonar(key, number, head) for key in expected}
    snapshot.behind, snapshot.overlap = read_base_drift(repo, number, head, snapshot.base)
    return snapshot


def app_of(item):
    return (item.get("app") or {}).get("slug")


def latest_checks(checks):
    """The newest run of every check; a rerun replaces the run it repeats."""
    latest: dict[tuple, dict] = {}
    for check in checks:
        key = (app_of(check), check["name"])
        if key not in latest or check["id"] > latest[key]["id"]:
            latest[key] = check
    return sorted(latest.values(), key=lambda check: check["name"])


def is_unfinished_suite(suite):
    has_runs = suite.get("latest_check_runs_count") or app_of(suite) == ACTIONS_APP
    return bool(has_runs) and status_of(suite) != COMPLETED


def failed_checks(checks):
    """The newest runs that finished without success."""
    return [
        check for check in latest_checks(checks) if status_of(check) == COMPLETED and check.get("conclusion") in FAILED
    ]


def failure_text(check):
    """The title of a failed check, else its conclusion; for code scanning with the new alerts per severity."""
    output = check.get("output") or {}
    title = output.get("title") or check["conclusion"]
    if app_of(check) != CODE_SCANNING_APP:
        return title
    section = (output.get("summary") or "").partition(NEW_ALERTS_HEADING)[2].partition("\n#")[0]
    alerts = ALERT_COUNT.findall(section)
    return f"{title}; new alerts: {', '.join(alerts)}" if alerts else title


def check_lines(snapshot, report):
    """Failed, running and missing checks. Gitar's own running checks and suites are never awaited, and its checks
    alone do not show that the head was tested."""
    checks = latest_checks(snapshot.checks)
    if all(app_of(check) == GITAR_APP for check in checks):
        report.pending.append("no checks reported on the head yet")
    unfinished = [check for check in checks if status_of(check) != COMPLETED]
    running = [check["name"] for check in unfinished if app_of(check) != GITAR_APP]
    gitar_running = [check["name"] for check in unfinished if app_of(check) == GITAR_APP]
    if gitar_running:
        report.info.append("Gitar check still running, not awaited: " + ", ".join(gitar_running))
    for check in failed_checks(checks):
        report.blockers.append(f"failed check: {check['name']} ({failure_text(check)}) {url_of(check)}".rstrip())
    if running:
        report.pending.append("checks running: " + ", ".join(running))
    starting = sum(is_unfinished_suite(suite) for suite in snapshot.suites if app_of(suite) != GITAR_APP)
    if starting and not running:
        report.pending.append(f"{starting} check suite(s) not started or not finished")
    missing = missing_run_line(snapshot, checks)
    if missing:
        report.pending.append(missing)
    issue_linkage_line(snapshot, checks, report)


def newest_id(runs):
    return max(run.get("id") or 0 for run in runs)


def repo_of(snapshot):
    match = PR_URL.match(url_of(snapshot.pr))
    return match.group(1) if match else DEFAULT_REPO


def is_new_pr(snapshot):
    """Whether the PR was created less than NEW_PR_SECONDS before the snapshot; without both times it is not."""
    created = snapshot.pr.get("created_at") or ""
    if not (TIME_PATTERN.fullmatch(created) and TIME_PATTERN.fullmatch(snapshot.read_at)):
        return False
    age = datetime.strptime(snapshot.read_at, TIME_FORMAT).replace(tzinfo=UTC) - datetime.strptime(
        created, TIME_FORMAT
    ).replace(tzinfo=UTC)
    return age.total_seconds() < NEW_PR_SECONDS


def missing_run_line(snapshot, checks):
    """A workflow that runs on every PR against main but has no pull_request run on the head: wait on a new PR,
    else name the repair from create-pull-request. Close and reopen restarts them all; a lone missing Issue linkage run is
    dispatched, unless its check already exists or a dispatch still runs. None when nothing is missing."""
    ran = {run.get("path") for run in snapshot.runs if run.get("event") == PULL_REQUEST_EVENT}
    # The workflows filter on branches: [main]; a stacked PR gets no runs until it targets main.
    expected = PULL_REQUEST_WORKFLOWS if snapshot.base == PULL_REQUEST_BASE else ()
    missing = [path for path in expected if path not in ran]
    names = ", ".join(Path(path).name for path in missing)
    dispatches = [
        run
        for run in snapshot.runs
        if run.get("path") == ISSUE_LINKAGE_WORKFLOW
        and run.get("event") != PULL_REQUEST_EVENT
        and status_of(run) != COMPLETED
    ]
    linked = any(check["name"] == ISSUE_LINKAGE_CHECK for check in checks)
    line = None
    if missing and is_new_pr(snapshot):
        line = f"pull_request runs not created yet: {names}; wait"
    elif missing and missing != [ISSUE_LINKAGE_WORKFLOW]:
        line = f"pull_request runs missing on the head: {names}; close and reopen the PR via REST (create-pull-request)"
    elif missing and dispatches and not linked:
        line = f"{names} run missing on the head; dispatched run {newest_id(dispatches)} still running, wait for it"
    elif missing and not linked:
        line = (
            f"{names} run missing on the head; dispatch per create-pull-request step 4: gh workflow run {names}"
            f" --repo {repo_of(snapshot)} --ref main -f pr_number={snapshot.number}"
        )
    return line


def issue_linkage_line(snapshot, checks, report):
    """A missing Issue linkage check after a pull_request run of issue-linkage.yml names its repair: wait, rerun
    the PR run, or dispatch (create-pull-request). Without such a run missing_run_line reports it."""
    runs = [run for run in snapshot.runs if run.get("path") == ISSUE_LINKAGE_WORKFLOW]
    pull_request_ran = any(run.get("event") == PULL_REQUEST_EVENT for run in runs)
    if not pull_request_ran or any(check["name"] == ISSUE_LINKAGE_CHECK for check in checks):
        return
    repo = repo_of(snapshot)
    missing = f"{ISSUE_LINKAGE_CHECK} missing on the head"
    unfinished = [run for run in runs if status_of(run) != COMPLETED]
    started = [run for run in runs if run.get("conclusion") != "startup_failure"]
    if unfinished:
        report.pending.append(
            f"{missing}; issue-linkage.yml run {newest_id(unfinished)} still running, wait for it, do not dispatch"
        )
    elif started:
        report.pending.append(f"{missing}; {started_run_repair(started, repo)}")
    else:
        report.pending.append(
            f"{missing}; run gh workflow run issue-linkage.yml --repo {repo} --ref main"
            f" -f pr_number={snapshot.number} (PR run did not start)"
        )


def started_run_repair(started, repo):
    """A run ends with success only after issue_linkage.py published the check on this head, so after success the
    check is just not visible yet and a rerun would only start the run again (#983)."""
    newest = max(started, key=lambda run: run.get("id") or 0)
    run_id = newest.get("id") or 0
    if newest.get("conclusion") == "success":
        return f"issue-linkage.yml run {run_id} succeeded, check not visible yet, wait, do not rerun"
    return f"run gh run rerun {run_id} --repo {repo}"


def location(finding):
    path = finding.get("component", "").split(":", 1)[-1]
    line = finding.get("line")
    return f"{path}:{line}" if line else path


def sonar_findings(key, state):
    prefix = f"Sonar {key}:"
    lines = [
        f"{prefix} gate condition {condition['metricKey']} is {condition.get('actualValue')}"
        f" (threshold {condition.get('errorThreshold')})"
        for condition in state.gate.get("conditions", [])
        if status_of(condition) == "ERROR"
    ]
    lines += [f"{prefix} {issue['rule']} {location(issue)} {issue['message']}" for issue in state.issues]
    lines += [
        f"{prefix} hotspot to review {hotspot.get('ruleKey', '')} {location(hotspot)} {hotspot['message']}"
        for hotspot in state.hotspots
    ]
    return lines


def unexpected_sonar_lines(snapshot):
    """Why the projects outside snapshot.sonar have no analysis: not expected, or unknown because a job their
    Sonar job needs did not succeed (failed_checks, so that job blocks the PR as well)."""
    sha = snapshot.head[:7]
    names = [check["name"] for check in failed_checks(snapshot.checks)]
    absent = sorted(SONAR_JOBS.keys() - snapshot.sonar.keys())
    causes = {key: [name for name in names if name.startswith(SONAR_NEEDS[key])] for key in absent}
    if not snapshot.sonar and not any(causes.values()):
        return [f"Sonar: not expected, no Sonar job or check on {sha}"]
    return [
        f"Sonar {key}: unknown, not analysed on {sha} because a needed job did not succeed: {', '.join(failed)}"
        if failed
        else f"Sonar {key}: not expected, no Sonar job or check on {sha}"
        for key, failed in causes.items()
    ]


def sonar_lines(snapshot, report):
    """Sonar state per expected project, and once every check is done a line for the projects without one:
    scripts/ci_changes.py runs the backend job for every indexed file. A project with a read error or no analysis
    of the head stays in snapshot.sonar. Runs after check_lines, which fills pending."""
    if not report.pending:
        report.info += unexpected_sonar_lines(snapshot)
    for key, state in sorted(snapshot.sonar.items()):
        if state.error:
            report.pending.append(f"Sonar {key}: not readable ({state.error})")
        elif state.gate is None:
            analysed = (sonar_reader.analysed_sha(state.analysis) or "none")[:7]
            report.pending.append(f"Sonar {key}: no analysis of {snapshot.head[:7]} yet (latest: {analysed})")
        else:
            findings = sonar_findings(key, state)
            report.blockers += findings
            report.info.append(
                f"Sonar {key}: https://sonarcloud.io/summary/new_code?id={key}&pullRequest={snapshot.number}"
                if findings
                else f"Sonar {key}: gate {status_of(state.gate)}, no open issues or hotspots"
            )


def merge_lines(snapshot, report):
    base = snapshot.base
    state = snapshot.pr.get("mergeable_state") or "unknown"
    messages = {
        "dirty": f"merge conflict with {base}: merge origin/{base} into the branch, resolve it, push",
        "behind": f"branch is behind {base}: merge origin/{base} into the branch and push",
        "draft": "the PR is a draft",
    }
    if state == "unknown":
        report.pending.append("GitHub is still computing mergeability")
    elif state in messages:
        report.blockers.append(messages[state])
    elif state == "blocked" and not report.blockers and not report.pending:
        report.blockers.append("GitHub blocks the merge: a required approval or rule is not met")
    if snapshot.behind:
        report.info.append(f"{snapshot.behind} commit(s) behind {base}")
    if snapshot.overlap:
        report.info.append(f"{base} changed files of this PR since it branched: " + ", ".join(snapshot.overlap))


def snippet(body, limit=120):
    text = " ".join(re.sub(r"<!--.*?-->", " ", body or "", flags=re.DOTALL).split())
    return text if len(text) <= limit else text[: limit - 3] + "..."


def comment_line(comment):
    where = ""
    if comment.get("path"):
        where = f" on {comment['path']}:{comment.get('line') or comment.get('original_line')}"
    return f"comment from {login_of(comment)}{where}: {snippet(comment['body'])} {url_of(comment)}"


def written_at(comment):
    """When the comment got its current text: its last edit, or its creation."""
    return max(comment["created_at"], comment.get("updated_at") or "")


def is_being_written(comment):
    return any(marker in (comment.get("body") or "") for marker in WORKING_MARKERS)


@dataclass
class Section:
    """One <details> block: the bold title and badges of its summary, its own text and nested blocks."""

    title: str = ""
    summary: str = ""
    badges: list = field(default_factory=list)
    text: str = ""
    body_badges: list = field(default_factory=list)
    children: list = field(default_factory=list)


BACKTICK_RUN = re.compile(r"(`+)")


def escape_line(line):
    """Escape `<` in the line's Markdown code spans: text between two backtick runs of equal length."""
    parts = BACKTICK_RUN.split(line)  # text, run, text, run, ..., text
    start = 1
    while start < len(parts):
        try:
            end = parts.index(parts[start], start + 2)
        except ValueError:  # no closing run: the backticks are text
            end = start
        for inside in range(start + 1, end):
            parts[inside] = parts[inside].replace("<", "&lt;")
        start = end + 2
    return "".join(parts)


def escape_code_spans(body):
    """Keep HTMLParser from reading inline code such as `<body` as a tag. Lines that start with a tag or an HTML
    comment stay as they are: they may open an HTML block, where Markdown knows no code spans."""
    return "\n".join(line if line.lstrip(" >").startswith("<") else escape_line(line) for line in body.split("\n"))


class SectionParser(HTMLParser):
    """Splits a bot comment into its nested <details> blocks; text outside them stays on the root."""

    def __init__(self):
        super().__init__()
        self.root = Section()
        self.stack = [self.root]
        self.in_summary = False
        self.capture = None
        self.buffer = []
        self.broken = False

    def handle_starttag(self, tag, _attrs):
        if tag == "details":
            section = Section()
            self.stack[-1].children.append(section)
            self.stack.append(section)
        elif tag == "summary":
            self.in_summary = True
        elif tag in ("b", "kbd"):
            self.broken = self.broken or self.capture is not None  # a badge inside a badge is not a known form
            self.capture, self.buffer = tag, []

    def handle_endtag(self, tag):
        if tag == "details":
            self.broken = self.broken or len(self.stack) == 1
            if len(self.stack) > 1:
                self.stack.pop()
        elif tag == "summary":
            self.in_summary = False
        elif tag == self.capture:
            self.capture = None
            self.add_inline(tag, " ".join("".join(self.buffer).split()))

    def add_inline(self, tag, text):
        section = self.stack[-1]
        if tag == "kbd":
            (section.badges if self.in_summary else section.body_badges).append(text)
        elif self.in_summary and not section.title:
            section.title = text

    def handle_data(self, data):
        if self.capture:
            self.buffer.append(data)
        section = self.stack[-1]
        if self.in_summary:
            section.summary += data
        else:
            section.text += data


def parse_sections(body):
    """The comment's block tree, or None when its <details> tags do not pair up."""
    parser = SectionParser()
    parser.feed(escape_code_spans(body))
    parser.close()
    return None if parser.broken or len(parser.stack) > 1 else parser.root


def nested_blocks(section):
    """Every block below this one, at any depth."""
    found, waiting = [], list(section.children)
    while waiting:
        block = waiting.pop()
        found.append(block)
        waiting += block.children
    return found


def all_badges(section):
    return [badge for block in [section, *nested_blocks(section)] for badge in block.badges + block.body_badges]


def text_lines(section, nested=False):
    """The non-empty text lines of a block, with those of its nested blocks when asked."""
    blocks = [section, *nested_blocks(section)] if nested else [section]
    return [line.strip() for block in blocks for line in block.text.splitlines() if line.strip()]


def all_closed(section):
    return all(block.summary.strip().startswith((CLOSED_MARK, CLOSED_PREFIX)) for block in nested_blocks(section))


def ci_reason(section, checks_failed):
    """A CI analysis is history once no newest check run on the head has failed."""
    if checks_failed or section.children:
        return None
    return "CI analysis, no check on the head failed"


def review_reason(section, _checks_failed):
    """An approval counts only when it shows no open finding."""
    counters = [match for badge in section.badges if (match := FINDINGS_COUNTER.fullmatch(badge))]
    others = [
        badge
        for badge in section.badges
        if badge != APPROVED_BADGE and not badge.endswith(RISK_SUFFIX) and not FINDINGS_COUNTER.fullmatch(badge)
    ]
    if APPROVED_BADGE not in section.badges or others or len(counters) > 1:
        return None
    if counters:
        closed, total = map(int, counters[0].groups())
        clean = 0 < total == closed and all_closed(section)
        return f"Code Review approved, all {total} findings closed" if clean else None
    clean = not section.children and CLEAN_REVIEW.search(section.text.strip())
    return "Code Review approved, no issues found" if clean else None


def plain_summary(section):
    """Whether the summary holds nothing but the bold title and the badges."""
    return " ".join(section.summary.split()) == " ".join([section.title, *section.badges])


def is_dependency_line(line, status):
    """A package line `<name>@<version>` with the given status; scoped names may contain @ themselves."""
    match = DEPENDENCY_LINE[status].fullmatch(line)
    name, _, version = match.group(1).rpartition("@") if match else ("", "", "")
    return bool(name and version)


def dependency_total(section):
    """(checked, total) of a Dependencies block that checked none of them, or all of them without an advisory;
    None when it shows anything else."""
    counters = [counter for counter in map(DEPENDENCY_COUNTER.fullmatch, section.badges) if counter]
    if section.children or len(counters) != 1 or not plain_summary(section):
        return None
    checked, total = counters[0].groups()
    status, extra = (UNCHECKED_DEPENDENCY, []) if checked == "0" else (CLEAN_DEPENDENCY, [CLEAN_DEPENDENCIES])
    if checked not in ("0", total) or section.badges != [counters[0].group(0), *extra]:
        return None
    lines = text_lines(section)
    packages = [line for line in lines if is_dependency_line(line, status)]
    known = all(is_dependency_line(line, status) or MORE_DEPENDENCIES.fullmatch(line) for line in lines)
    statuses = section.body_badges == [status] * len(packages)
    return (checked, total) if known and statuses else None


def verification_reason(section, _checks_failed):
    """Neutral only when every badge says that nothing was checked and all else is known text. One Dependencies
    block may list dependencies that were all unchecked, or all checked without an advisory; every dependency
    counter must then show the same count, and a checked block needs the parent counter."""
    parts = [child for child in section.children if child.title == DEPENDENCIES_PART]
    totals = {dependency_total(part) for part in parts}
    parent = {counter.groups() for counter in map(PARENT_DEPENDENCY_COUNTER.fullmatch, section.badges) if counter}
    counts = totals | parent
    if None in counts or len(counts) > 1 or len(parts) != len(counts) or not plain_summary(section):
        return None
    if not parent and any(checked != "0" for checked, _total in totals):
        return None
    rest = Section(
        badges=[badge for badge in section.badges if not PARENT_DEPENDENCY_COUNTER.fullmatch(badge)],
        text=section.text,
        body_badges=section.body_badges,
        children=[child for child in section.children if child.title != DEPENDENCIES_PART],
    )
    badges = set(all_badges(rest))
    known = set(text_lines(rest, nested=True)) <= VERIFICATION_LINES and all(
        child.title in VERIFICATION_PARTS for child in rest.children
    )
    return "" if known and (badges or parts) and badges <= NEUTRAL_VERIFICATION else None


GITAR_SECTIONS = {
    "CI failed": ci_reason,
    "Code Review": review_reason,
    "Verification": verification_reason,
    "Options": lambda _section, _checks_failed: "",
}


def is_gitar_boilerplate(line):
    notices = (*GITAR_NOTICES, *NO_REVIEW_NOTICES.values())
    return line in GITAR_BOILERPLATE or any(notice.fullmatch(line) for notice in notices)


def section_reasons(root, checks_failed):
    """Per top-level block why it needs no action ("" when it has nothing to say), None for an unknown or open one."""
    return [GITAR_SECTIONS.get(section.title, lambda *_: None)(section, checks_failed) for section in root.children]


def gitar_reason(body, checks_failed):
    """Why a finished Gitar summary needs no action, or None. Every block must be known and harmless, and the
    loose text only Gitar's tip, footer, and usage and trial notices. The reason comes from a CI analysis or a
    review, else from a notice that explains the missing review; without any of them there is none."""
    root = parse_sections(body)
    if root is None:
        return None
    lines = text_lines(root)
    if not all(map(is_gitar_boilerplate, lines)):
        return None
    reasons = section_reasons(root, checks_failed)
    if None in reasons:
        return None
    notices = [reason for reason, notice in NO_REVIEW_NOTICES.items() if any(map(notice.fullmatch, lines))]
    return "; ".join([reason for reason in reasons if reason] or notices) or None


def is_gitar_summary(comment):
    return login_of(comment) == GITAR_BOT and not comment.get("path")


def is_awaited(comment):
    """Whether to wait for a result: the comment shows its progress spinner and is not Gitar's summary, which the
    merge never waits for. A result Gitar writes into it later is a new edit and counts as usual."""
    return is_being_written(comment) and not is_gitar_summary(comment)


def spinner_reason(body, checks_failed):
    """Gitar puts the spinner above its last review, so an open or unknown block below it still counts."""
    root = parse_sections(body)
    if root is None or None in section_reasons(root, checks_failed):
        return None
    return "progress spinner, no review result"


def harmless_reason(comment, checks_failed):
    """Only Gitar's top-level summary comment can need no action; inline comments and other authors always do."""
    if not is_gitar_summary(comment):
        return None
    reason = spinner_reason if is_being_written(comment) else gitar_reason
    return reason(comment.get("body") or "", checks_failed)


def comment_lines(snapshot, report, own):
    fresh = [
        comment
        for comment in snapshot.comments
        if login_of(comment) not in own
        and not login_of(comment).startswith(QUIET_BOTS)
        and written_at(comment) > snapshot.since
    ]
    report.pending += [
        f"comment from {login_of(comment)} is still being written {url_of(comment)}".rstrip()
        for comment in fresh
        if is_awaited(comment)
    ]
    checks_failed = bool(failed_checks(snapshot.checks))
    actionable = []
    for comment in (comment for comment in fresh if not is_awaited(comment)):
        reason = harmless_reason(comment, checks_failed)
        if reason:
            report.info.append(f"comment from {login_of(comment)} needs no action ({reason}) {url_of(comment)}")
        else:
            actionable.append(comment)
    report.blockers += [comment_line(comment) for comment in actionable]
    if actionable:
        newest = max(map(written_at, actionable))
        report.info.append(f"once these comments are handled, recheck with --since {newest}")


def review_lines(snapshot, report):
    own = {snapshot.viewer, login_of(snapshot.pr)}
    verdicts = {}
    for review in snapshot.reviews:
        if login_of(review) not in own and state_of(review) in ("APPROVED", CHANGES_REQUESTED, "DISMISSED"):
            verdicts[login_of(review)] = review
    report.blockers += [
        f"changes requested by {login}: {snippet(review['body'])} {url_of(review)}"
        for login, review in sorted(verdicts.items())
        if state_of(review) == CHANGES_REQUESTED
    ]
    comment_lines(snapshot, report, own)


def evaluate(snapshot):
    """Sort everything the snapshot shows into blockers, pending work and context."""
    report = Report()
    if is_merged(snapshot.pr):
        return MERGED, report
    if not is_open(snapshot.pr):
        report.blockers.append("the PR was closed without merging")
        return ACTION, report
    check_lines(snapshot, report)
    sonar_lines(snapshot, report)
    review_lines(snapshot, report)
    merge_lines(snapshot, report)
    if report.blockers:
        return ACTION, report
    return (PENDING if report.pending else READY), report


def render(snapshot, verdict, report):
    lines = [f"#{snapshot.number} {verdict} (head {snapshot.head[:7]}, {url_of(snapshot.pr)})"]
    for label, items in (("action", report.blockers), (PENDING, report.pending), ("info", report.info)):
        lines += [f"{label}: {item}" for item in items]
    return "\n".join(lines)


def pause(deadline, interval):
    """Sleep one interval, but never past the deadline."""
    remaining = min(interval, max(0, deadline - time.monotonic()))
    if remaining > 0:
        time.sleep(remaining)


def watch(args):
    since = args.since or datetime.now(UTC).strftime(TIME_FORMAT)
    deadline = time.monotonic() + args.timeout * 60
    failures = 0
    last = None
    while True:
        try:
            snapshot = fetch_snapshot(args.repo, args.pr, since)
        except READ_FAILURES as error:
            failures += 1
            log(f"read failed ({failures}/{MAX_FAILED_POLLS}): {error}")
            if failures >= MAX_FAILED_POLLS or time.monotonic() >= deadline:
                print(f"#{args.pr} not readable: {error}", flush=True)
                return READ_ERROR
            pause(deadline, args.interval)
            continue
        failures = 0
        verdict, report = evaluate(snapshot)
        if verdict != PENDING or time.monotonic() >= deadline:
            print(render(snapshot, verdict, report), flush=True)
            return EXIT_CODES[verdict]
        progress = "; ".join(report.pending)
        if progress != last:
            log(f"#{args.pr} waiting: {progress}")
            last = progress
        pause(deadline, args.interval)


def parse_target(raw, repo):
    url = PR_URL.fullmatch(raw.strip())
    if url:
        return url.group(1), int(url.group(2))
    number = raw.strip().lstrip("#")
    if not number.isdigit() or int(number) < 1:
        raise ValueError(f"{raw!r} is not a PR number or PR URL")
    if not REPO_NAME.fullmatch(repo):
        raise ValueError(f"{repo!r} is not owner/name")
    return repo, int(number)


def parse_args(argv):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("pr", help="PR number or URL")
    parser.add_argument("--repo", default=DEFAULT_REPO, help=f"owner/name (default {DEFAULT_REPO})")
    parser.add_argument("--once", action="store_true", help="print one report and exit")
    parser.add_argument(
        "--since", help="count comments written or edited after this UTC time, e.g. 2026-12-01T12:00:00Z"
    )
    parser.add_argument(
        "--timeout",
        type=int,
        default=110,
        help="minutes to wait; pauses stop at this deadline, one closing read may follow (default 110)",
    )
    parser.add_argument("--interval", type=int, default=60, help="seconds between polls (default 60, min 10)")
    args = parser.parse_args(argv)
    try:
        args.repo, args.pr = parse_target(args.pr, args.repo)
    except ValueError as error:
        parser.error(str(error))
    if args.since and not TIME_PATTERN.fullmatch(args.since):
        parser.error("--since must look like 2026-12-01T12:00:00Z")
    if args.timeout < 1 or args.interval < 10:
        parser.error("--timeout must be at least 1 and --interval at least 10")
    return args


def main(argv=None):
    args = parse_args(sys.argv[1:] if argv is None else argv)
    if not args.once:
        return watch(args)
    try:
        snapshot = fetch_snapshot(args.repo, args.pr, args.since)
    except READ_FAILURES as error:
        print(f"#{args.pr} not readable: {error}", flush=True)
        return READ_ERROR
    verdict, report = evaluate(snapshot)
    print(render(snapshot, verdict, report), flush=True)
    return EXIT_CODES[verdict]


if __name__ == "__main__":
    sys.exit(main())
