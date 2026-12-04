"""Variable checkout refs in workflows with main-cache context are checked against main first.

Rule: .agents/instructions/repository.instructions.md, section "Workflows". Workflows are read
as text without PyYAML, relying on the repository's 2/4/6-space indentation.
"""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]
WORKFLOWS = ROOT / ".github/workflows"

EXAMPLE = "example.yml"
MAIN_CACHE_TRIGGERS = {"workflow_dispatch", "schedule", "repository_dispatch", "workflow_call"}


MAIN_CHECK = re.compile(r"compare/main\.\.\.|merge-base --is-ancestor")
EXPRESSION = re.compile(r"^\$\{\{(.*)\}\}$")
CHECKOUT = re.compile(r"(?m)^\s+(?:- )?uses: actions/checkout@")


def top_level_block(source, key):
    match = re.search(rf"(?m)^{key}:(.*)\n((?:(?: .*)?\n)*)", source)
    return (match.group(1).strip(), match.group(2)) if match else ("", "")


def blocks(body, indent):
    """Split a block into its keys at exactly `indent` spaces."""
    pattern = rf"(?m)^ {{{indent}}}([A-Za-z_][\w-]*):(.*)\n"
    parts = re.split(pattern, body)
    return {parts[i]: (parts[i + 1].strip(), parts[i + 2]) for i in range(1, len(parts) - 2, 3)}


def flow_list(value, body=""):
    if value.startswith("["):
        return [item.strip().strip("'\"") for item in value.strip("[]").split(",") if item.strip()]
    if value:
        return [value.strip("'\"")]
    return [item.strip().strip("'\"") for item in re.findall(r"(?m)^\s+- (.*)$", body)]


def has_main_cache_context(source):
    value, body = top_level_block(source, "on")
    if value:
        return bool({"push", *MAIN_CACHE_TRIGGERS} & set(flow_list(value)))
    triggers = blocks(body, 2)
    if MAIN_CACHE_TRIGGERS & set(triggers):
        return True
    if "push" not in triggers:
        return False
    filters = blocks(triggers["push"][1], 4)
    if "branches" in filters:
        return "main" in flow_list(*filters["branches"])
    if "branches-ignore" in filters:
        return "main" not in flow_list(*filters["branches-ignore"])
    return "tags" not in filters


def steps(job_body):
    match = re.search(r"(?m)^    steps:\n", job_body)
    if not match:
        return []
    body = job_body[match.end():]
    body = re.split(r"(?m)^    \S", body, maxsplit=1)[0]
    return ["        " + part for part in re.split(r"(?m)^      - ", body)[1:]]


def step_field(step, key):
    match = re.search(rf"(?m)^        {key}:(.*)$", step)
    return match.group(1).strip() if match else None


def step_label(step):
    return (step_field(step, "name") or step_field(step, "uses") or "?").strip("'\"")


def normalize(expression):
    match = EXPRESSION.match(expression.strip().strip("'\""))
    return match.group(1).strip() if match else None


def checks_main(step, expression=None):
    if not MAIN_CHECK.search(step):
        return False
    if expression is None:
        return True
    env = blocks(step, 8).get("env")
    values = re.findall(r"(?m)^          [A-Za-z_]\w*:(.*)$", env[1]) if env else []
    return any(normalize(value) == expression for value in values)


def resolver_checks_main(jobs, job_body, expression):
    match = re.fullmatch(r"needs\.([\w-]+)\.outputs\.([\w-]+)", expression)
    if not match or match.group(1) not in jobs:
        return False
    resolver, output = match.groups()
    job_keys = blocks(job_body, 4)
    if resolver not in flow_list(*job_keys.get("needs", ("", ""))):
        return False
    outputs = blocks(blocks(jobs[resolver], 4).get("outputs", ("", ""))[1], 6)
    produced = normalize(outputs.get(output, ("", ""))[0]) or ""
    step_id = re.fullmatch(r"steps\.([\w-]+)\.outputs\.[\w-]+", produced)
    if not step_id:
        return False
    return any(step_field(step, "id") == step_id.group(1) and checks_main(step) for step in steps(jobs[resolver]))


def violations(source, workflow):
    _, jobs_body = top_level_block(source, "jobs")
    jobs = {name: body for name, (_, body) in blocks(jobs_body, 2).items()}
    checkouts = [(name, index, step) for name, body in jobs.items()
                 for index, step in enumerate(steps(body)) if re.search(r"(?m)^        uses: actions/checkout@", step)]
    if len(checkouts) != len(CHECKOUT.findall(source)):
        return [f"{workflow}: could not attribute every actions/checkout step to a job; check the indentation"]
    if not has_main_cache_context(source):
        return []
    found = []
    for name, index, step in checkouts:
        with_block = blocks(step, 8).get("with", ("", ""))[1]
        ref = re.search(r"(?m)^          ref:(.*)$", with_block)
        expression = normalize(ref.group(1)) if ref else None
        if expression is None:
            continue
        earlier = steps(jobs[name])[:index]
        if any(checks_main(previous, expression) for previous in earlier):
            continue
        if resolver_checks_main(jobs, jobs[name], expression):
            continue
        found.append(f"{workflow}: job {name}, step {step_label(step)!r} checks out ${{{{ {expression} }}}} "
                     "without a prior main check (compare/main... or merge-base --is-ancestor)")
    return found

CHECK_SAME_JOB = """name: Same job
on:
  workflow_dispatch:
    inputs:
      ref:
        type: string
jobs:
  build:
    runs-on: ubuntu-latest
    steps:
      - name: Require the requested commit on main
        env:
          REQUESTED_REF: ${{ inputs.ref }}
        run: |
          status="$(gh api "repos/$GITHUB_REPOSITORY/compare/main...$REQUESTED_REF" --jq .status)"
      - name: Check out repository
        uses: actions/checkout@v7
        with:
          # comment between keys
          ref: ${{ inputs.ref }}
      - uses: actions/cache/save@v4
"""

CHECK_AFTER_CHECKOUT = """name: Check after checkout
on:
  workflow_dispatch:
jobs:
  build:
    runs-on: ubuntu-latest
    steps:
      - name: Check out repository
        uses: actions/checkout@v7
        with:
          ref: ${{ inputs.ref }}
      - name: Require the requested commit on main
        env:
          REQUESTED_REF: ${{ inputs.ref }}
        run: |
          gh api "repos/$GITHUB_REPOSITORY/compare/main...$REQUESTED_REF"
"""

UNCHECKED_INPUT = """name: Unchecked
on:
  push:
    branches: [main]
jobs:
  build:
    runs-on: ubuntu-latest
    steps:
      - name: Check out repository
        uses: actions/checkout@v7
        with:
          ref: ${{ inputs.ref }}
"""

CHECK_OTHER_VALUE = """name: Other value
on:
  workflow_call:
jobs:
  build:
    runs-on: ubuntu-latest
    steps:
      - name: Require main
        env:
          REQUESTED_REF: ${{ inputs.other }}
        run: git merge-base --is-ancestor "$REQUESTED_REF" origin/main
      - name: Check out repository
        uses: actions/checkout@v7
        with:
          ref: ${{ inputs.ref }}
"""

RESOLVER_JOB = """name: Resolver job
on:
  workflow_dispatch:
jobs:
  resolve-ref:
    runs-on: ubuntu-latest
    outputs:
      sha: ${{ steps.revision.outputs.sha }}
    steps:
      - name: Check out trusted main history
        uses: actions/checkout@v7
        with:
          ref: main
      - name: Resolve and validate requested commit
        id: revision
        env:
          REQUESTED_REF: ${{ inputs.ref }}
        run: |
          {check}
          printf 'sha=%s\\n' "$sha" >> "$GITHUB_OUTPUT"
  build:
    needs: {needs}
    runs-on: ubuntu-latest
    steps:
      - name: Check out validated immutable revision
        uses: actions/checkout@v7
        with:
          ref: ${{ needs.resolve-ref.outputs.sha }}
"""

PULL_REQUEST_ONLY = """name: PR only
on:
  pull_request:
    branches: [main]
jobs:
  lockfiles:
    runs-on: ubuntu-latest
    steps:
      - name: Check out PR branch
        uses: actions/checkout@v7
        with:
          ref: ${{ github.head_ref }}
"""

CONSTANT_REF = """name: Constant
on:
  schedule:
    - cron: '0 3 * * *'
jobs:
  build:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v7
        with:
          ref: main
"""

PUSH_TAGS_ONLY = """name: Tags
on:
  push:
    tags: ['v*']
jobs:
  build:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v7
        with:
          ref: ${{ inputs.ref }}
"""


class ExampleWorkflowTests(unittest.TestCase):
    def assertFails(self, source, *fragments):
        found = violations(source, EXAMPLE)
        self.assertTrue(found, "expected a violation")
        for fragment in fragments:
            self.assertIn(fragment, found[0])

    def test_unchecked_input_ref_fails_with_location(self):
        self.assertFails(UNCHECKED_INPUT, EXAMPLE, "build", "Check out repository")

    def test_check_after_checkout_fails(self):
        self.assertFails(CHECK_AFTER_CHECKOUT, "Check out repository")

    def test_check_of_another_value_fails(self):
        self.assertFails(CHECK_OTHER_VALUE, "Check out repository")

    def test_resolver_job_without_main_check_fails(self):
        source = RESOLVER_JOB.replace("{check}", "sha=\"$(git rev-parse \"$REQUESTED_REF\")\"")
        self.assertFails(source.replace("{needs}", "resolve-ref"), "build", "Check out validated immutable revision")

    def test_resolver_job_not_in_needs_fails(self):
        source = RESOLVER_JOB.replace("{check}", "git merge-base --is-ancestor \"$sha\" origin/main")
        self.assertFails(source.replace("{needs}", "[other]"), "build")

    def test_same_job_pattern_passes(self):
        self.assertEqual([], violations(CHECK_SAME_JOB, EXAMPLE))

    def test_resolver_job_pattern_passes(self):
        source = RESOLVER_JOB.replace("{check}", "git merge-base --is-ancestor \"$sha\" origin/main")
        self.assertEqual([], violations(source.replace("{needs}", "resolve-ref"), EXAMPLE))
        self.assertEqual([], violations(source.replace("{needs}", "[resolve-ref]"), EXAMPLE))

    def test_pull_request_only_workflow_is_ignored(self):
        self.assertEqual([], violations(PULL_REQUEST_ONLY, EXAMPLE))

    def test_constant_ref_is_ignored(self):
        self.assertEqual([], violations(CONSTANT_REF, EXAMPLE))

    def test_push_only_for_tags_is_ignored(self):
        self.assertEqual([], violations(PUSH_TAGS_ONLY, EXAMPLE))

    def test_push_ignoring_other_branches_counts(self):
        source = UNCHECKED_INPUT.replace("branches: [main]", "branches-ignore: [gh-pages]")
        self.assertFails(source, "build")
        self.assertEqual([], violations(UNCHECKED_INPUT.replace("branches: [main]", "branches-ignore: [main]"), "x.yml"))

    def test_push_without_branch_filter_counts(self):
        source = UNCHECKED_INPUT.replace("  push:\n    branches: [main]\n", "  push:\n")
        self.assertFails(source, "build")


class RepositoryWorkflowTests(unittest.TestCase):
    def test_all_workflows_check_variable_refs_against_main(self):
        paths = sorted(WORKFLOWS.glob("*.yml"))
        self.assertTrue(paths)
        found = [v for path in paths for v in violations(path.read_text(), path.name)]
        self.assertEqual([], found)

    def test_removing_the_main_check_from_mobile_fails(self):
        source = (WORKFLOWS / "mobile.yml").read_text()
        broken = source.replace("compare/main...", "compare/other...")
        self.assertNotEqual(source, broken)
        self.assertTrue(violations(broken, "mobile.yml"))

    def test_removing_the_main_check_from_deploy_fails(self):
        source = (WORKFLOWS / "deploy.yml").read_text()
        broken = source.replace("merge-base --is-ancestor", "merge-base")
        self.assertNotEqual(source, broken)
        self.assertTrue(violations(broken, "deploy.yml"))


if __name__ == "__main__":
    unittest.main()
