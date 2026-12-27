#!/usr/bin/env python3
"""Show how the tests of one backend class ended in the CI run of a pull request's head.

  python3 scripts/ci_test_results.py <pr> <class>

<class> is the class name, alone or with its namespace; a nested class is Inner or Outer+Inner. The job log only
has totals per project, so this reads the TRX files of the artifact test-reports, which CI keeps for 14 days.
The run is looked up by the head SHA of the PR, so its results belong to that head. A rerun without the backend
job keeps the artifact of the earlier attempt. The files are data: only class, test name and outcome are printed,
as JSON strings of limited length, never messages or output of a test.
Exit 0: at least one result and all Passed. Exit 1: another outcome, or no result for the class.
Exit 2: not read (no run, no artifact yet or any more, unreadable file), or the name fits several classes.
"""

import argparse
import io
import json
import subprocess
import sys
import xml.etree.ElementTree as ET
import zipfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import pr_wait

REPO = f"repos/{pr_wait.DEFAULT_REPO}"
ARTIFACT = "test-reports"
NAMESPACE = "{http://microsoft.com/schemas/VisualStudio/TeamTest/2010}"
MAX_BYTES = 200_000_000
PASSED = "Passed"
MAX_NAME = 300
MAX_ERROR = 1000


class NoDoctype(ET.TreeBuilder):
    """A TRX file has no DOCTYPE; refusing it rules out entities."""

    def doctype(self, _name, _pubid, _system):
        raise ValueError("DOCTYPE in a test report")


def quoted(text):
    """Text from the files, cut and as a JSON string."""
    return json.dumps(text[:MAX_NAME])


def newest(items, missing):
    if not items:
        raise ValueError(missing)
    return max(items, key=lambda item: item["id"])


def find_artifact(number):
    """(head SHA, run, artifact) of the newest CI run of the PR head."""
    head = pr_wait.gh_items(f"{REPO}/pulls/{number}", "tojson")[0]["head"]["sha"]
    runs = pr_wait.gh_items(
        f"{REPO}/actions/workflows/ci.yml/runs?event=pull_request&head_sha={head}&{pr_wait.PER_PAGE}",
        ".workflow_runs[] | {id, head_sha, run_attempt, html_url} | tojson",
    )
    run = newest([run for run in runs if run["head_sha"] == head], f"no CI run for head {head}")
    artifacts = pr_wait.gh_items(
        f"{REPO}/actions/runs/{run['id']}/artifacts?name={ARTIFACT}&{pr_wait.PER_PAGE}",
        ".artifacts[] | {id, expired, created_at} | tojson",
    )
    usable = [artifact for artifact in artifacts if not artifact["expired"]]
    missing = f"{run['html_url']} has no {ARTIFACT}: backend tests not finished, not needed, or older than 14 days"
    return head, run, newest(usable, missing)


def download(artifact):
    args = ["gh", "api", f"{REPO}/actions/artifacts/{artifact['id']}/zip"]
    return subprocess.run(args, check=True, capture_output=True, timeout=120).stdout


def read_results(archive):
    """(class, test name, outcome) of every result. The result only names its method; the class is in the
    definition with the same id, which a data-driven test may share between its rows."""
    results = []
    with zipfile.ZipFile(io.BytesIO(archive)) as reports:
        files = [info for info in reports.infolist() if info.filename.endswith(".trx")]
        if not files or sum(info.file_size for info in files) > MAX_BYTES:
            raise ValueError(f"{ARTIFACT} has no TRX file or is too large")
        for info in files:
            parser = ET.XMLParser(target=NoDoctype())  # noqa: S314 (DOCTYPE refused)
            root = ET.fromstring(reports.read(info), parser)  # noqa: S314 (DOCTYPE refused)
            classes = {
                test.attrib["id"]: method.attrib["className"]
                for test in root.iter(f"{NAMESPACE}UnitTest")
                for method in test.iter(f"{NAMESPACE}TestMethod")
            }
            results += [
                (classes[result.attrib["testId"]], result.attrib["testName"], result.attrib["outcome"])
                for result in root.iter(f"{NAMESPACE}UnitTestResult")
            ]
    return results


def of_class(results, name):
    found = [result for result in results if result[0] == name or result[0].endswith((f".{name}", f"+{name}"))]
    classes = sorted({result[0] for result in found})
    if len(classes) > 1:
        raise ValueError(f"several classes, pass the full name: {', '.join(map(quoted, classes))}")
    return sorted(found)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("pr", type=int, help="pull request number")
    parser.add_argument("name", metavar="class", help="test class, for example NutritionApiControllerTests")
    args = parser.parse_args(argv)
    try:
        head, run, artifact = find_artifact(args.pr)
        found = of_class(read_results(download(artifact)), args.name)
    except Exception as error:  # any failure means unknown; a traceback would exit with 1, a finding
        print(f"test results not read: {type(error).__name__}: {str(error)[:MAX_ERROR]}", file=sys.stderr)
        return pr_wait.READ_ERROR
    print(f"head {head}, {run['html_url']} attempt {run['run_attempt']}, {ARTIFACT} of {artifact['created_at']}")
    for _class, test, outcome in found:
        print(quoted(outcome), quoted(test))
    passed = sum(outcome == PASSED for _class, _test, outcome in found)
    print(f"{passed} of {len(found)} results {PASSED} in {quoted(found[0][0] if found else args.name)}")
    return 0 if found and passed == len(found) else 1


if __name__ == "__main__":
    sys.exit(main())
